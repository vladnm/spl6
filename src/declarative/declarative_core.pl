% declarative_core.pl — model counting: how determined is a process by what we declared?
%
% Phase XIX / D-1 (W5-O); docs/sempl_next_steps.md "Phase XIX — Declarative
% Discovery Core"; ../AIFramework/5-Work5_Directions.md §4F item 1.
%
% Prolog's resolution makes implicit knowledge explicit (the zebra puzzle's answer
% is entailed by constraints that never state it). This module poses a process's
% DECLARED ordering knowledge as constraints and asks how many orderings
% ("models") it admits:
%
%   exactly 1  -> the declarations determine the process;
%   > 1        -> a constraint is missing; the step pairs whose relative order
%                 varies across models name exactly WHERE (computed exactly, in
%                 polynomial time, from the transitive closure);
%   0          -> the declarations contradict each other (a cycle) — hand-off to
%                 assumption revision (W5-B).
%
% log2(#models) is the residual ordering entropy of the declared model — the
% quantity behind Work 1's "~169 bits -> 0", computed from declarations instead of
% measured after the repair algorithm runs.
%
% CONSTRAINT SOURCES (each constraint carries its source, so every count names them):
%   step_precedes        process_step_precedes/3,4 facts of the domain (L2)
%   object_sequence      object_sequence/3,4 facts whose BOTH objects occur in the
%                        domain: every step on object A precedes every step on
%                        object B (the engine's own semantics; same scoping as
%                        free_energy.pl) (L2)
%   creation_before_use  the L3 lifecycle: for an object with exactly ONE creation
%                        step (object_lifecycle_pattern/3 stage `creation`), that
%                        step precedes every other step using the object as Object
%                        or AuxObject (L3)
%   custody_handover     a unique send of O from Y to X precedes X's unique receive
%                        of O from Y (L3 movement semantics)
%   custody_before_use   X's unique receive of O precedes every other step in which
%                        X uses O, unless X created O (L3 agent-memory semantics)
%
% COUNTING. Exact: memoised recursion over the set of not-yet-placed steps (a step
% is placeable when none of its predecessors remains); the number of memo states
% is bounded and hitting the bound is reported, never silent. Bounded: CLP(FD)
% positions with all_distinct and Pa #< Pb, labelled up to a bound — it
% cross-checks the exact count whenever both are available. Additive and
% read-only: repair_process/2 and every locked result are untouched; this module
% asserts nothing.
%
% Exported predicates:
%   ordering_constraints/3     +Domain, -StepIds, -Constraints   c(From, To, Source)
%   determinacy/3              +Domain, +Options, -Report
%   determinacy_corpus/2       +Options, -Reports
%   count_extensions/4         +N, +PredMasks, +MaxStates, -Count   exact(C) | bound_hit
%   clp_count/4                +N, +Edges, +Bound, -Count           exact(C) | at_least(B)
%   print_determinacy/1        +Reports

:- module(declarative_core, [
    ordering_constraints/3,
    ordering_constraints_from/4,
    determinacy/3,
    determinacy_actions/4,
    determinacy_corpus/2,
    count_extensions/4,
    clp_count/4,
    print_determinacy/1
]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_library_registry), [process_actions/2, available_process/1]).
:- use_module(sempl(process_model), [repair_process/2, object_lifecycle_pattern/3]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(outcome_space), [receiving_pattern/1]).
:- use_module(library(clpfd)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs)).
:- use_module(library(random), [random_permutation/2]).
:- use_module(library(hashtable)).
:- use_module(library(assoc)).
:- use_module(library(aggregate), [aggregate_all/3]).

default_option(max_states(200000)).
default_option(clp_bound(1000)).
default_option(seeds([1, 2, 3])).

option_value(Options, Opt) :-
    (   memberchk(Opt, Options) -> true
    ;   functor(Opt, N, 1), functor(D, N, 1), default_option(D), D = Opt
    ).

% ===========================================================================
% 1. Constraints from declarations
% ===========================================================================

%! ordering_constraints(+Domain, -StepIds, -Constraints) is det.
%  StepIds in ground-truth order; Constraints = sorted c(From, To, Source).
ordering_constraints(Domain, Ids, Constraints) :-
    once(process_actions(Domain, GT0)),
    ordering_constraints_from(Domain, GT0, Ids, Constraints).

%! ordering_constraints_from(+Domain, +Actions, -StepIds, -Constraints) is det.
%  As ordering_constraints/3 for an explicit action list (a workspace process that
%  is not in the library). Domain only scopes process_step_precedes facts; a name
%  with no such facts contributes none.
ordering_constraints_from(Domain, GT0, Ids, Constraints) :-
    dedupe_steps(GT0, GT),
    findall(Id, member(action(Id, _, _, _, _, _, _), GT), Ids),
    findall(C, constraint(Domain, GT, Ids, C), Cs0),
    exclude([c(F, F, _)]>>true, Cs0, Cs1),
    sort(Cs1, Constraints).

dedupe_steps(Acts, Out) :- dedupe_steps(Acts, [], Out).
dedupe_steps([], _, []).
dedupe_steps([A | As], Seen, Out) :-
    A = action(Id, _, _, _, _, _, _),
    (   memberchk(Id, Seen) -> Out = Rest ; Out = [A | Rest] ),
    dedupe_steps(As, [Id | Seen], Rest).

constraint(Domain, _GT, Ids, c(F, T, step_precedes)) :-
    (   process_model:process_step_precedes(Domain, F, T)
    ;   process_model:process_step_precedes(Domain, F, T, _)
    ),
    memberchk(F, Ids), memberchk(T, Ids).
constraint(_Domain, GT, _Ids, c(F, T, object_sequence)) :-
    findall(O, member(action(_, _, _, _, O, _, _), GT), Os0), sort(Os0, Objs),
    (   process_model:object_sequence(A, before, B)
    ;   process_model:object_sequence(A, before, B, _)
    ),
    memberchk(A, Objs), memberchk(B, Objs),
    member(action(F, _, _, _, A, _, _), GT),
    member(action(T, _, _, _, B, _, _), GT).
constraint(_Domain, GT, _Ids, c(F, T, creation_before_use)) :-
    creation_steps(GT, Creators),
    member(O-F, Creators),
    member(action(T, _, _, _, Obj, Aux, _), GT),
    T \== F,
    ( Obj == O ; Aux == O ).

%  Custody (L3 movement + agent-memory semantics): an actor must hold an object
%  before acting on it, and a receive follows its send.
%    custody_handover   send of O by Y to X  precedes  X's receive of O from Y
%                       (when that send/receive pair is unique)
%    custody_before_use X's unique receive of O precedes every other step in which
%                       X uses O (Object or AuxObject), unless X created O itself
constraint(_Domain, GT, _Ids, c(F, T, custody_handover)) :-
    member(action(T, RP, X, _, O, Y, _), GT), receiving_pattern(RP),
    findall(S, ( member(action(S, SP, Y, _, O, X, _), GT),
                 verb_pattern(SP, movement), \+ receiving_pattern(SP) ), [F]),
    findall(R, ( member(action(R, RP2, X, _, O, Y, _), GT), receiving_pattern(RP2) ), [T]).
constraint(_Domain, GT, _Ids, c(R, T, custody_before_use)) :-
    member(action(T, P, X, _, Obj, Aux, _), GT),
    % Work 6 S4 (human-approved 2026-11-16): an UNREGISTERED verb is not read as "not a
    % receive" (it could be one): no custody-before-use constraint is derived for it.
    verb_pattern(P, _),
    \+ receiving_pattern(P),
    member(O, [Obj, Aux]), atom(O),
    findall(R0, ( member(action(R0, RP, X, _, O, _, _), GT), receiving_pattern(RP) ), [R]),
    R \== T,
    \+ ( member(action(_, CP, X, _, O, _, _), GT), once(object_lifecycle_pattern(CP, creation, _)) ).

%  Objects with exactly one creation step, paired with that step.
creation_steps(GT, Pairs) :-
    findall(O-Id, ( member(action(Id, P, _, _, O, _, _), GT),
                    once(object_lifecycle_pattern(P, creation, _)) ), All),
    findall(O-Id, ( member(O-Id, All), \+ ( member(O-Id2, All), Id2 \== Id ) ), Pairs).


% ===========================================================================
% 2. Graph: index, predecessor masks, cycle check, closure
% ===========================================================================

index_constraints(Ids, Constraints, N, Edges) :-
    length(Ids, N),
    findall(I-J, ( member(c(F, T, _), Constraints),
                   nth0(I, Ids, F), nth0(J, Ids, T) ), E0),
    sort(E0, Edges).

pred_masks(N, Edges, Masks) :-
    numlist0(N, Is),
    maplist(pred_mask(Edges), Is, Masks).
pred_mask(Edges, J, M) :-
    foldl(add_pred(J), Edges, 0, M).
add_pred(J, I-J0, M0, M1) :- ( J0 == J -> M1 is M0 \/ (1 << I) ; M1 = M0 ).

numlist0(0, []) :- !.
numlist0(N, L) :- N1 is N - 1, numlist(0, N1, L).

%! topo_order(+N, +Edges, -Order) is semidet.  Fails iff the graph has a cycle.
topo_order(N, Edges, Order) :-
    numlist0(N, Is),
    pred_masks(N, Edges, PM),
    topo_(Is, PM, 0, Order).
topo_([], _, _, []) :- !.
topo_(Remaining, PM, Done, [I | Order]) :-
    select(I, Remaining, Rest),
    nth0(I, PM, M), M /\ \Done =:= 0, !,
    Done1 is Done \/ (1 << I),
    topo_(Rest, PM, Done1, Order).

%  Successor reach masks (transitive closure), by reverse topological order.
reach_masks(N, Edges, Order, Reach) :-
    numlist0(N, Is),
    findall(I-0, member(I, Is), R0), list_to_assoc_(R0, A0),
    reverse(Order, Rev),
    foldl(reach_step(Edges), Rev, A0, A),
    findall(M, ( member(I, Is), get_assoc_(I, A, M) ), Reach).
reach_step(Edges, I, A0, A) :-
    findall(J, member(I-J, Edges), Js),
    foldl(add_reach(A0), Js, 0, M),
    put_assoc_(I, A0, M, A).
add_reach(A0, J, M0, M1) :- get_assoc_(J, A0, MJ), M1 is M0 \/ (1 << J) \/ MJ.

list_to_assoc_(L, A) :- list_to_assoc(L, A).
get_assoc_(K, A, V) :- get_assoc(K, A, V).
put_assoc_(K, A, V, A1) :- put_assoc(K, A, V, A1).

%  A cycle witness: the constraints among steps that are on some cycle.
cycle_constraints(Ids, Constraints, Witness) :-
    index_constraints(Ids, Constraints, N, Edges),
    findall(c(F, T, S),
            ( member(c(F, T, S), Constraints), nth0(I, Ids, F), nth0(J, Ids, T),
              reaches(Edges, J, I, N) ),
            Witness0),
    sort(Witness0, Witness).

reaches(Edges, From, To, N) :- reach_bfs([From], [From], Edges, To, N).
reach_bfs([X | _], _, _, X, _) :- !.
reach_bfs([X | Q], Seen, Edges, To, N) :-
    findall(Y, ( member(X-Y, Edges), \+ memberchk(Y, Seen) ), Ys0), sort(Ys0, Ys),
    append(Seen, Ys, Seen1), append(Q, Ys, Q1),
    Q1 \== [],
    reach_bfs(Q1, Seen1, Edges, To, N).

% ===========================================================================
% 3. Counting models
% ===========================================================================

%! count_extensions(+N, +PredMasks, +MaxStates, -Count) is det.
%  Exact number of orderings consistent with the predecessor masks, by memoised
%  recursion over the remaining set. Count = exact(C) | bound_hit.
count_extensions(N, PM, MaxStates, Count) :-
    ht_new(Memo),
    nb_setval(dc_states, 0),
    All is (1 << N) - 1,
    catch(( ext_count(All, PM, N, Memo, MaxStates, C), Count = exact(C) ),
          dc_bound, Count = bound_hit).

ext_count(0, _, _, _, _, 1) :- !.
ext_count(R, _, _, Memo, _, C) :- ht_get(Memo, R, C), !.
ext_count(R, PM, N, Memo, Max, C) :-
    nb_getval(dc_states, S0), S1 is S0 + 1,
    ( S1 > Max -> throw(dc_bound) ; nb_setval(dc_states, S1) ),
    N1 is N - 1,
    aggregate_all(sum(Ci),
                  ( between(0, N1, I),
                    R /\ (1 << I) =\= 0,
                    nth0(I, PM, M), M /\ R =:= 0,
                    R1 is R /\ \ (1 << I),
                    ext_count(R1, PM, N, Memo, Max, Ci) ),
                  C),
    ht_put(Memo, R, C).

%! clp_count(+N, +Edges, +Bound, -Count) is det.
%  CLP(FD): positions 1..N, all_distinct, Pi #< Pj per edge; count labelled
%  solutions up to Bound. Count = exact(C) (C < Bound) | at_least(Bound).
clp_count(N, Edges, Bound, Count) :-
    length(Ps, N),
    Ps ins 1..N,
    all_distinct(Ps),
    maplist(post_before(Ps), Edges),
    aggregate_all(count, limit(Bound, label(Ps)), C),
    (   C >= Bound -> Count = at_least(Bound) ; Count = exact(C) ).

post_before(Ps, I-J) :- nth0(I, Ps, PI), nth0(J, Ps, PJ), PI #< PJ.

log2_count(exact(0), none) :- !.
log2_count(exact(C), L) :- !,
    (   C < 2 ** 1000 -> L is log(C) / log(2) ; L is msb(C) ).
log2_count(_, unknown).

% ===========================================================================
% 4. The determinacy report
% ===========================================================================

%! determinacy(+Domain, +Options, -Report) is det.
%  Report = determinacy(Domain, steps(N), constraints(NC, BySource),
%            ground_truth(violations(GTV)), cycle(Witness), open_pairs(K, P, Pairs),
%            models(Exact, CLP), log2(L), repair(Agreement)).
determinacy(Domain, Options, Report) :-
    once(process_actions(Domain, GT)),
    determinacy_actions(Domain, GT, Options, Report).

%! determinacy_actions(+Name, +Actions, +Options, -Report) is det.
%  determinacy/3 for an explicit action list; the list order is the reference
%  ("ground truth") that the soundness check and repair agreement compare against.
determinacy_actions(Domain, GT, Options, determinacy(Domain, steps(N), constraints(NC, BySource),
                                         ground_truth(violations(GTV)), cycle(Cycle),
                                         open_pairs(K, P, OpenPairs),
                                         models(Exact, CLP), log2(L), repair(Agree))) :-
    ordering_constraints_from(Domain, GT, Ids, Cs),
    length(Cs, NC),
    findall(S, member(c(_, _, S), Cs), Ss0), msort(Ss0, Ss), clumped(Ss, BySource),
    % soundness: the ground-truth order against every constraint
    findall(c(F, T, S), ( member(c(F, T, S), Cs), nth0(I, Ids, F), nth0(J, Ids, T), I > J ), GTV),
    index_constraints(Ids, Cs, N, Edges),
    P is N * (N - 1) // 2,
    (   topo_order(N, Edges, Order)
    ->  Cycle = none,
        reach_masks(N, Edges, Order, Reach),
        findall(A-B, ( nth0(I, Ids, A), nth0(J, Ids, B), I < J,
                       nth0(I, Reach, RI), RI /\ (1 << J) =:= 0,
                       nth0(J, Reach, RJ), RJ /\ (1 << I) =:= 0 ),
                OpenPairs),
        length(OpenPairs, K),
        option_value(Options, max_states(MaxS)),
        pred_masks(N, Edges, PM),
        count_extensions(N, PM, MaxS, Exact),
        option_value(Options, clp_bound(B)),
        clp_count(N, Edges, B, CLP),
        log2_count(Exact, L),
        option_value(Options, seeds(Seeds)),
        repair_agreement(GT, Ids, Cs, OpenPairs, Seeds, Agree)
    ;   cycle_constraints(Ids, Cs, Cycle),
        OpenPairs = [], K = 0, Exact = exact(0), CLP = exact(0), L = none,
        Agree = n_a
    ).

%! repair_agreement(+Domain, +Ids, +Cs, +OpenPairs, +Seeds, -Agreement) is det.
%  On seeded shuffles of the ground truth, does the repair ALGORITHM respect the
%  declared/derived constraints (it should: a violation is a disagreement between
%  algorithm and declarations), and how often does it order the OPEN pairs as the
%  ground truth does (what its heuristics supply beyond the declarations)?
%  Agreement = agreement(Violations, OpenAgree, OpenTotal, ViolationsBySource),
%  summed over seeds.
repair_agreement(GT, Ids, Cs, OpenPairs, Seeds, agreement(CV, OA, OT, BySource)) :-
    foldl(seed_agreement(GT, Ids, Cs, OpenPairs), Seeds, a(0, 0, 0, []), a(CV, OA, OT, Srcs)),
    msort(Srcs, SS), clumped(SS, BySource).

seed_agreement(GT, Ids, Cs, OpenPairs, Seed, a(V0, A0, T0, S0), a(V, A, T, S)) :-
    set_random(seed(Seed)),
    random_permutation(GT, Shuffled),
    repair_process(Shuffled, Repaired),
    findall(Id, ( member(action(Id, _, _, _, _, _, _), Repaired), memberchk(Id, Ids) ), Ord0),
    dedupe_ids(Ord0, Ord),
    findall(Src, ( member(c(F, To, Src), Cs), before_in(To, F, Ord) ), Srcs1),
    length(Srcs1, V1), append(S0, Srcs1, S),
    aggregate_all(count, ( member(X-Y, OpenPairs), before_in(X, Y, Ord) ), A1),
    aggregate_all(count, ( member(X-Y, OpenPairs), memberchk(X, Ord), memberchk(Y, Ord) ), T1),
    V is V0 + V1, A is A0 + A1, T is T0 + T1.

dedupe_ids(L, Out) :- dedupe_ids(L, [], Out).
dedupe_ids([], _, []).
dedupe_ids([X | Xs], S, Out) :-
    ( memberchk(X, S) -> Out = R ; Out = [X | R] ), dedupe_ids(Xs, [X | S], R).

before_in(X, Y, Ord) :- nth0(I, Ord, X), nth0(J, Ord, Y), !, I < J.

%! determinacy_corpus(+Options, -Reports) is det.
determinacy_corpus(Options, Reports) :-
    findall(D, available_process(D), Ds0), sort(Ds0, Ds),
    findall(R, ( member(D, Ds), determinacy(D, Options, R) ), Reports).

%! print_determinacy(+Reports) is det.
print_determinacy(Reports) :-
    format("DETERMINACY — how far declared knowledge fixes each process's order~n"),
    format("~w~t~28| ~w~t~35| ~w~t~44| ~w~t~58| ~w~t~74| ~w~t~86| ~w~n",
           [domain, steps, constr, 'open pairs', '#models', log2, 'repair open-agree']),
    forall(member(determinacy(D, steps(N), constraints(NC, _), ground_truth(violations(GTV)),
                              cycle(Cy), open_pairs(K, P, _), models(E, CL), log2(L),
                              repair(Ag)), Reports),
           ( fmt_models_clp(E, CL, MS), fmt_log_clp(L, CL, LS), fmt_agree(Ag, AS),
             ( GTV == [] -> Flag = '' ; length(GTV, NV), format(atom(Flag), '  GT-violations=~w', [NV]) ),
             ( Cy == none -> Flag2 = '' ; Flag2 = '  CYCLE' ),
             format("~w~t~28| ~w~t~35| ~w~t~44| ~w/~w~t~58| ~w~t~74| ~w~t~86| ~w~w~w~n",
                    [D, N, NC, K, P, MS, LS, AS, Flag, Flag2]) )).

fmt_models(exact(C), S) :- !, ( C < 10 ** 9 -> format(atom(S), '~d', [C]) ; format(atom(S), '~e', [C]) ).
fmt_models(bound_hit, '>states').
fmt_models_clp(exact(C), _, S) :- !, fmt_models(exact(C), S).
fmt_models_clp(bound_hit, at_least(B), S) :- !, format(atom(S), '>=~w', [B]).
fmt_models_clp(E, _, S) :- fmt_models(E, S).
fmt_log_clp(unknown, at_least(B), S) :- !, L is log(B) / log(2), format(atom(S), '>=~2f', [L]).
fmt_log_clp(L, _, S) :- fmt_log(L, S).
fmt_log(none, '-') :- !.
fmt_log(unknown, '?') :- !.
fmt_log(L, S) :- format(atom(S), '~2f', [L]).
fmt_agree(agreement(V, A, T, _), S) :- !,
    ( T > 0 -> R is A / T, format(atom(S), '~3f (viol ~w)', [R, V]) ; format(atom(S), '- (viol ~w)', [V]) ).
fmt_agree(n_a, 'n/a').

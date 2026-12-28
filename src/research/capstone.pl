% capstone.pl — Phase XX: every discovery method turned on the engine's own self-models
%
% docs/sempl_next_steps.md "Phase XX" (C4 of the Work 5 completion list, run with the
% SYMBOLIC methods only: no live model call). Read-only and deterministic; asserts
% nothing. Each method runs on each self-model and reports what it finds, null results
% included:
%
%   C-1 custody      custody_families:custody_gaps/2 and copy_transfer_gaps/2, on the
%                    model as authored AND on a normalised view (below)
%   C-2 analogy      every decision-gate step checked as the accounting class layer
%                    checks an approval: who prepared the object, did the approver
%                    hold it (custody_families' own preparer/held_before rules); and
%                    the nearest accounting relatives by L3 similarity
%   C-3 outcomes     the registry outcome space (outcome_symmetry, symbolic; the live
%                    route of P14-B2 is not used): surface, coverage, unhandled facets
%   C-4 Semantic Top how much of each self-model is expressed in L3 coordinates,
%                    against the corpus mean
%   C-5 declarative  declarative_core:determinacy/3 (#models, open pairs, the repair
%                    algorithm against the declarations)
%
% The normalised view. The four self-models (and sales/shuffle_test) write a step's
% input as at(Holder, Location); the rest of the corpus writes the holder atom. The
% custody rules compare the input slot with an object, so on the authored self-models
% most "orphans" are an encoding artefact. normalised_actions/2 projects at(H, _) to
% H; both views are reported.
%
% Exported predicates:
%   self_model/1           ?Domain
%   normalised_actions/2   +Domain, -Actions
%   c1_custody/2           +Domain, -c1(raw(Gaps), normalised(Gaps), copy(Gaps))
%   c2_analogy/2           +Domain, -c2(approvals(Gs), nearest(Top3))
%   c3_outcomes/2          +Domain, -c3(fs(V, S, Q), coverage(H, P), unhandled(N))
%   c4_l3/2                +Domain, -l3(fundamental(F), actor(A), counterpart(C), typed(T))
%   corpus_l3_mean/1       -l3(...)  over the non-self processes
%   c5_declarative/2       +Domain, -c5(models(M), open(K, Pairs), breaks(V, BySource))
%   capstone_report/1      -[method(Method, Domain, Result)]

:- module(capstone, [self_model/1, normalised_actions/2, c1_custody/2, c2_analogy/2,
                     c3_outcomes/2, c4_l3/2, corpus_l3_mean/1, c5_declarative/2,
                     capstone_report/1]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_library_registry), [process_actions/2, process_structured_actions/2,
                                         available_process/1]).
:- use_module(sempl(custody_families), [custody_gaps/2, copy_transfer_gaps/2]).
:- use_module(sempl(fragility_surface), [fragility_surface/2, outcome_coverage/2]).
:- use_module(sempl(outcome_symmetry), [unhandled_outcomes/2]).
:- use_module(sempl(declarative_core), [determinacy/3]).
:- use_module(sempl(l3_signature), [l3_signature/2, l3_similarity/3, step_fundamental/2]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(agent_classes), [agent_class/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate), [aggregate_all/3]).

self_model(engine_execution).
self_model(engine_maintenance).
self_model(engine_source).
self_model(discovery_process).

acts(D, A) :- once(process_actions(D, A)).

%! normalised_actions(+Domain, -Actions) is det.
normalised_actions(D, N) :- acts(D, A), maplist(norm, A, N).

norm(action(I, P, Ac, T, O, X0, R), action(I, P, Ac, T, O, X, R)) :-
    ( compound(X0), X0 = at(H, _) -> X = H ; X = X0 ).

% --- C-1 -------------------------------------------------------------------------

c1_custody(D, c1(raw(G0), normalised(G1), copy(C))) :-
    acts(D, A), custody_gaps(A, G0),
    normalised_actions(D, N), custody_gaps(N, G1), copy_transfer_gaps(N, C).

% --- C-2 -------------------------------------------------------------------------

c2_analogy(D, c2(approvals(Gs), nearest(Top))) :-
    normalised_actions(D, A),
    findall(gate(Id, Ctl, O, prepared_by(Prep), Held),
            ( nth1(K, A, action(Id, V, Ctl, _, O, _, _)), verb_pattern(V, decision_gate),
              ( custody_families:preparer(A, K, O, Prep) -> true ; Prep = none ),
              ( custody_families:held_before(A, K, Ctl, O) -> Held = held ; Held = not_held ) ),
            Gs),
    l3_signature(actions(A), Sig),
    findall(S-E, ( available_process(E), \+ self_model(E),
                   l3_signature(domain(E), SE), l3_similarity(Sig, SE, S0), S is round(S0 * 1000) / 1000 ),
            Ss0),
    sort(0, @>=, Ss0, Ss), length(Top, 3), append(Top, _, Ss).

% --- C-3 -------------------------------------------------------------------------

c3_outcomes(D, c3(fs(V, S, Q), coverage(H, P), unhandled(N))) :-
    once(process_structured_actions(D, St)),
    fragility_surface(St, fs(V, S, Q0)), Q is round(Q0 * 1000) / 1000,
    outcome_coverage(St, coverage(H, P, _)),
    unhandled_outcomes(St, U), length(U, N).

% --- C-4 -------------------------------------------------------------------------

c4_l3(D, L) :- normalised_actions(D, A), l3_coverage(A, L).

l3_coverage(A, l3(fundamental(F), actor(Ac), counterpart(Cn), typed(Ty))) :-
    length(A, N),
    aggregate_all(count, ( member(S, A), step_fundamental(S, Fu), Fu \== unregistered ), F1),
    aggregate_all(count, ( member(action(_, _, Y, _, _, _, _), A), classed(Y) ), A1),
    aggregate_all(count, ( member(action(_, _, _, _, _, X, _), A), classed(X) ), C1),
    l3_signature(actions(A), l3(_, _, _, conditions(Cs))), length(Cs, NC),
    aggregate_all(count, member(untyped, Cs), U),
    F is round(F1 / N * 1000) / 1000, Ac is round(A1 / N * 1000) / 1000,
    Cn is round(C1 / N * 1000) / 1000,
    ( NC =:= 0 -> Ty = 1 ; Ty is round((1 - U / NC) * 1000) / 1000 ).

classed(X) :- atom(X), agent_class(X, _).

%! corpus_l3_mean(-L) is det.  The mean over the non-self processes.
corpus_l3_mean(l3(fundamental(F), actor(Ac), counterpart(Cn), typed(Ty))) :-
    findall(L, ( available_process(E), \+ self_model(E), acts(E, A0), maplist(norm, A0, A),
                 l3_coverage(A, L) ), Ls),
    length(Ls, N),
    mean_arg(1, Ls, N, F), mean_arg(2, Ls, N, Ac), mean_arg(3, Ls, N, Cn), mean_arg(4, Ls, N, Ty).

mean_arg(I, Ls, N, M) :-
    findall(V, ( member(L, Ls), arg(I, L, T), arg(1, T, V) ), Vs),
    sum_list(Vs, S), M is round(S / N * 1000) / 1000.

% --- C-5 -------------------------------------------------------------------------

c5_declarative(D, c5(models(M), open(K, T), breaks(V, By))) :-
    determinacy(D, [], R),
    R = determinacy(D, steps(_), _, _, _, open_pairs(K, T, _), models(M, _), _,
                    repair(agreement(V, _, _, By))).

% --- Report ------------------------------------------------------------------------

capstone_report(Rows) :-
    findall(method(M, D, R),
            ( member(M-G, [c1-c1_custody, c2-c2_analogy, c3-c3_outcomes, c4-c4_l3,
                           c5-c5_declarative]),
              self_model(D), call(G, D, R) ),
            Rows).

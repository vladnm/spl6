% b1b.pl — Work 7 B1b: do the two convergent candidates earn a place in L3?
%   swipl scripts/work7/b1b.pl  -> records/work7/b1b/results.md (+ .tsv)
%
% Pre-registered in docs/sempl_next_steps.md, "Work 7 step 3". A SANDBOX experiment:
% nothing is asserted into the live L3; acts_for/3 lives only in this script's module,
% and every seeded variant runs through control_audit's action override.
:- use_module('../../src/sempl_paths').
:- use_module(sempl(slot_types), [entity_class/3]).
:- use_module(sempl(process_library_registry), [available_processes/1, process_actions/2, process_module/2]).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(custody_families), [authority_gaps/3]).
:- use_module(sempl(control_audit), [with_actions_override/3]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).

:- dynamic acts_for/3.            % acts_for(Delegate, Principal, Fundamental): sandbox only

classes([disbursement, master_data, verification, reporting_reconciliation]).

% --- Delegation: the no_principal kind --------------------------------------------

%  Route 1: over the registry's actions.
no_principal(D, Acts, Gs) :-
    findall(gap(no_principal, Id, A, O),
            ( member(action(Id, V, A, _, O, _, _), Acts), verb_pattern(V, decision_gate),
              entity_class(D, A, system_component),
              \+ ( acts_for(A, P, decision_gate), entity_class(D, P, C), memberchk(C, [individual_person, organization]) ) ),
            G0), sort(G0, Gs).

%  Route 2: a direct query over the process module's normalized_step/7 facts and its
%  declared classes, not the registry and not entity_class/3.
route2(D, Ids) :-
    process_module(D, M),
    findall(Id, ( catch(M:normalized_step(Id, V, A, _, _, _, _), _, fail),
                  verb_pattern(V, decision_gate),
                  ( catch(M:process_entity(A, system_component), _, fail)
                  ; \+ catch(M:process_entity(A, _), _, fail), agent_classes:agent_class(A, system_component) ) ),
            I0), sort(I0, Ids).

auth_all(D, Acts, G) :-
    classes(Cs),
    with_actions_override(D, Acts,
        findall(C-X, ( member(C, Cs), catch(authority_gaps(D, C, Xs), _, Xs = []), member(X, Xs) ), G0)),
    sort(G0, G).

entities(D, C, Es) :- process_module(D, M), findall(E, catch(M:process_entity(E, C), _, fail), E0), sort(E0, Es).

seed(D, Row) :-
    once(process_actions(D, Acts)),
    (   nth1(I, Acts, action(Id, V, H, T, O, X, R)), verb_pattern(V, decision_gate),
        entity_class(D, H, individual_person),
        entities(D, system_component, [S|_]), !,
        nth1(I, Acts, _, Rest), nth1(I, Acts2, action(Id, V, S, T, O, X, R), Rest),
        no_principal(D, Acts, N0), no_principal(D, Acts2, N1), subtract(N1, N0, New),
        auth_all(D, Acts, A0), auth_all(D, Acts2, A1),
        ( A0 == A1 -> AuthSame = true ; subtract(A1, A0, Ad), subtract(A0, A1, Rm), AuthSame = changed(Ad, Rm) ),
        setup_call_cleanup(assertz(acts_for(S, H, decision_gate)),
                           ( no_principal(D, Acts2, N2), subtract(N2, N0, AfterCure) ),
                           retractall(acts_for(S, H, decision_gate))),
        Row = seeded(D, Id, S, H, New, AuthSame, AfterCure)
    ;   Row = ineligible(D)
    ).

% --- Execution status: the magnet share -------------------------------------------

status_states([pending, not_started, aborted, failed, not_completed]).   % potential, active, failed
in_list(L, X) :- memberchk(X, L).
%  Exploratory, beside the pre-registered exact list: a state whose name says the act is
%  pending, held, delayed, not started, failed or aborted.
status_stem(X) :- member(St, [pending, held, delayed, not_started, failed, abort, timeout, expired, unacknowledged, unresponsive]),
    sub_atom(X, _, _, _, St), !.

absorbed_states(States) :-
    findall(St, ( accounting_domain(D),
                  format(atom(Rel), 'records/believable/~w.pl', [D]), sempl_path(Rel, F), exists_file(F),
                  setup_call_cleanup(open(F, read, S), read_absorbed(S, L), close(S)), member(St, L) ), States).

read_absorbed(S, L) :-
    read_term(S, T, []),
    (   T == end_of_file -> L = []
    ;   T = proposed_amendment(_, outcome_condition, add_outcome_condition(_, _, _, St, _), provenance(_, _, absorbed))
    ->  L = [St|L1], read_absorbed(S, L1)
    ;   read_absorbed(S, L)
    ).

main :-
    available_processes(Ds),
    % natural yield and route agreement
    findall(D-G, ( member(D, Ds), once(process_actions(D, A)), no_principal(D, A, G), G \== [] ), Nat),
    findall(D-Ids1-Ids2, ( member(D, Ds), once(process_actions(D, A)), no_principal(D, A, G),
                           findall(I, member(gap(_, I, _, _), G), Ids1), route2(D, Ids2) ), Rt),
    include([_-X-Y]>>(X \== Y), Rt, Disagree),
    aggregate_all(count, ( member(_-G, Nat), member(_, G) ), NNat),
    % cure on the natural findings: a principal declared for each automated decider
    % (the first person or organisation of the process), sandboxed
    % seeded
    findall(D, accounting_domain(D), Acc0), sort(Acc0, Acc),
    findall(Row, ( member(D, Acc), seed(D, Row) ), Rows),
    include([R]>>(R = seeded(_, _, _, _, _, _, _)), Rows, Sd), length(Sd, NS),
    include([seeded(_, Id, S, _, New, _, _)]>>(New == [gap(no_principal, Id, S, _)] ; New = [gap(no_principal, Id, S, _)]), Sd, Hit), length(Hit, NH),
    include([seeded(_, _, _, _, _, true, _)]>>true, Sd, AuthOk), length(AuthOk, NA),
    include([seeded(_, _, _, _, _, _, [])]>>true, Sd, Cured), length(Cured, NC),
    findall(D, member(ineligible(D), Rows), Inel), length(Inel, NI),
    % execution status
    absorbed_states(Abs), length(Abs, NAbs), status_states(SS),
    include(in_list(SS), Abs, InS), length(InS, NIn),     % a named helper: a lambda would copy SS
    include(status_stem, Abs, InStem), length(InStem, NStem), msort(InStem, IS1), clumped(IS1, ISC),
    msort(InS, InS1), clumped(InS1, InSC),
    length(Ds, NDs),
    findall(D-A, ( member(D, Ds), once(process_actions(D, A)) ), DAs),
    findall(D-G, ( member(D-A, DAs), auth_all(D, A, G) ), M0),
    findall(acts_for(S, P, decision_gate),
            ( member(D-G, Nat), member(gap(_, _, S, _), G),
              once(( member(C, [individual_person, organization]), entities(D, C, [P|_]) )) ), Cures0), sort(Cures0, Cures),
    setup_call_cleanup(forall(member(Cu, Cures), assertz(Cu)),
        ( findall(D-G, ( member(D-A, DAs), auth_all(D, A, G) ), M1),
          aggregate_all(count, ( member(D-A, DAs), no_principal(D, A, G1), member(_, G1) ), NAfter) ),
        retractall(acts_for(_, _, _))),
    ( M0 == M1 -> MagnetSame = 'identical' ; MagnetSame = 'CHANGED' ),
    sempl_path('records/work7/b1b', Dir), make_directory_path(Dir),
    sempl_path('records/work7/b1b/results.md', F),
    setup_call_cleanup(open(F, write, O),
      ( format(O, "# B1b results (generated by scripts/work7/b1b.pl)~n~n## Delegation (no_principal)~n~n", []),
        length(Nat, NP), format(O, "Natural yield: **~w** automated decisions with no declared principal, in ~w processes:~n~n", [NNat, NP]),
        forall(member(D-G, Nat), ( ( accounting_domain(D) -> T = ' (accounting)' ; T = '' ),
               format(O, "- ~w~w: ~w~n", [D, T, G]) )),
        ( Disagree == [] -> length(Rt, NR), format(O, "~nSecond route (normalized_step facts): agrees on all ~w processes.~n", [NR])
        ; format(O, "~nSecond route DISAGREES: ~w~n", [Disagree]) ),
        format(O, "~nSeeded (accounting processes, a person's decision step given to a system component): ~w seeded, ~w ineligible ~w.~n", [NS, NI, Inel]),
        format(O, "- the seeded no_principal finding, and only it: **~w/~w**~n", [NH, NS]),
        format(O, "- the authority family (self_approval, no_custody) unchanged: ~w/~w~n", [NA, NS]),
        format(O, "- closed by acts_for(System, Person, decision_gate) (the cure): **~w/~w**~n", [NC, NS]),
        forall(( member(seeded(D, Id, _, _, _, Au, _), Sd), Au \== true ), format(O, "  - authority family moved in ~w ~w: ~w~n", [D, Id, Au])),
        format(O, "~n## Execution status (magnet)~n~nAbsorbed outcomes recorded for the accounting processes: ~w. Carrying exactly a state an occurrence status would absorb (~w, pre-registered): **~w** (~w).~n",
               [NAbs, SS, NIn, InSC]),
        format(O, "Exploratory, by stem (pending, held, delayed, timeout, expired, ...): ~w (~w).~n", [NStem, ISC]),
        % the extension's own magnet: no existing route reads acts_for/3
        format(O, "~n## Delegation magnet~n~nThe authority family (all ~w processes, 4 classes) with the natural findings cured (acts_for asserted for each automated decider, principal = the process's first person or organisation) against without: ~w. Natural no_principal findings after the cure: ~w.~n", [NDs, MagnetSame, NAfter]) ),
      close(O)),
    read_file_to_string(F, Txt, []), write(Txt).
:- initialization(main, main).

% test_custody_families.pl — Phase XV P15-C–P15-F and Phase XIX D-4
%
% Seeded benchmarks, ground truth by construction (independent of the detector):
%   P15-C  delete an object's only fate step (its consumer, hand-off or disposal):
%          the object must become an orphan / dead end;
%   P15-D  make the controller the object's preparer (self_approval), or remove
%          the controller's receipt of it (no_custody);
%   P15-E  let the sender act on an object right after sending it;
%   P15-F  add an attribution step before the sensitive consumer (no gap), and add
%          a custody change after it (gap again).
% Floors: recall and precision >= 0.95 each (Phase XV acceptance 2).
% D-4: the tabled derivation relation answers exactly as the procedural BFS on every
% library domain, and terminates on a seeded cycle.
% Standalone:
%   swipl -q -g "consult('tests/test_custody_families'),(run_custody_families_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_custody_families, [run_custody_families_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(custody_families)).
:- use_module(sempl(control_audit), [class_members/2, with_actions_override/3, sensitive_output/3]).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(process_model), [object_lifecycle_pattern/3]).
:- use_module(sempl(l3_signature), [step_fundamental/2]).

acts(D, A) :- once(process_actions(D, A)).
domains(Ds) :- findall(D, available_process(D), Ds0), sort(Ds0, Ds).
creation(P) :- once(object_lifecycle_pattern(P, creation, _)).
classes([disbursement, master_data, verification, reporting_reconciliation]).

%  Named helpers, not yall lambdas: a lambda in a compiled clause copies the outer
%  variable it mentions, so the filter would match nothing (the project skill's trap).
in_list(T, Z) :- memberchk(Z, T).
gap_at(Id, gap(_, I, _, _)) :- I == Id.
seeded_use_of(O, gap(_, Z, _, U)) :- Z == O, sub_atom(U, 0, _, _, seed_use).

rate(K, N, R) :- ( N =:= 0 -> R = 1.0 ; R is K / N ).

% --- P15-C seeds -------------------------------------------------------------------
%  The fate steps of an object created at position K (as custody_families defines a
%  fate). A seed deletes the single fate step of an object that has exactly one.
fate_steps(Acts, K, O, Ids) :-
    findall(Id, ( nth1(J, Acts, A), J > K, A = action(Id, P, _, _, O2, X, _),
                  ( X == O, creation(P), O2 \== O
                  ; O2 == O, step_fundamental(A, F), memberchk(F, [movement, destruction]) ) ), Ids0),
    sort(Ids0, Ids).

c_seed(D, O, Abl, Truth) :-
    domains(Ds), member(D, Ds), acts(D, A), last(A, action(_, _, _, _, Final, _, _)),
    nth1(K, A, action(_, P, _, _, O, _, _)), creation(P), O \== Final,
    \+ ( nth1(K0, A, action(_, P0, _, _, O, _, _)), K0 < K, creation(P0) ),
    fate_steps(A, K, O, [F]),
    exclude(id_is(F), A, Abl),
    % ground truth: every object (created before F, not final) whose fates were only F
    findall(Z, ( nth1(KZ, A, action(_, PZ, _, _, Z, _, _)), creation(PZ), Z \== Final,
                 \+ ( nth1(K1, A, action(_, P1, _, _, Z, _, _)), K1 < KZ, creation(P1) ),
                 fate_steps(A, KZ, Z, Fs), Fs \== [], subtract(Fs, [F], []) ), T0),
    sort(T0, Truth).

id_is(Id, action(Id, _, _, _, _, _, _)).

% --- P15-D seeds -------------------------------------------------------------------
d_case(D, C, Id, V, Ctl, Oc, Prep, A) :-
    classes(Cs), member(C, Cs), class_members(C, Ms), member(D, Ms), acts(D, A),
    control_audit:controls_gating(D, C, Verbs),
    ( sensitive_output(D, C, S), nth1(KS, A, action(_, _, _, _, S, _, _)) -> true ; KS = 0 ),
    nth1(KC, A, action(Id, V, Ctl, _, Oc, _, _)), memberchk(V, Verbs), KC < KS,
    findall(X, ( nth1(J, A, action(_, P, X, _, Oc, _, _)), J < KC, creation(P) ), Xs), last(Xs, Prep).

d_seed(D, C, self_approval, Id, Abl) :-
    d_case(D, C, Id, _, Ctl, _, Prep, A), Ctl \== Prep,
    maplist(set_actor(Id, Prep), A, Abl).
d_seed(D, C, no_custody, Id, Abl) :-
    d_case(D, C, Id, _, Ctl, Oc, Prep, A), Ctl \== Prep,
    nth1(KC, A, action(Id, _, _, _, _, _, _)),
    findall(R, ( nth1(J, A, R), J < KC, R = action(_, RP, Ctl, _, Oc, _, _),
                 ( outcome_space:receiving_pattern(RP) ; creation(RP) ) ), Rs), Rs \== [],
    subtract(A, Rs, Abl).

set_actor(Id, X, action(Id, V, _, T, O, Y, R), action(Id, V, X, T, O, Y, R)) :- !.
set_actor(_, _, A, A).

% --- P15-E seeds -------------------------------------------------------------------
e_seed(D, O, Kind0, Abl) :-
    domains(Ds), member(D, Ds), acts(D, A),
    nth1(KS, A, action(SId, SP, Y, T, O, To, _)), custody_families:outbound(SP), To \== Y,
    custody_families:entity_kind(O, Kind0),
    atomic_list_concat([seed_use, SId], '_', UId), atomic_list_concat([O, ':reviewed_after_send'], R),
    length(Pre, KS), append(Pre, Post, A),
    append(Pre, [action(UId, review, Y, T, O, Y, R) | Post], Abl).

run_custody_families_tests :- run_tests(custody_families).

:- begin_tests(custody_families).

% P15-C -------------------------------------------------------------------------------

test(orphan_seeds_meet_the_floors) :-
    findall(s(D, O, Abl, T), c_seed(D, O, Abl, T), Ss), length(Ss, N), N >= 50,
    aggregate_all(count, ( member(s(_, O, Abl, _), Ss), custody_gaps(Abl, G), memberchk(gap(_, O, _), G) ), Rec),
    findall(P-Q, ( member(s(D, _, Abl, T), Ss), acts(D, A), custody_gaps(A, G0), custody_gaps(Abl, G1),
                   subtract(G1, G0, New), findall(Z, member(gap(_, Z, _), New), Zs),
                   length(Zs, Q), include(in_list(T), Zs, Ok), length(Ok, P) ), PQ),
    aggregate_all(sum(P), member(P-_, PQ), TP), aggregate_all(sum(Q), member(_-Q, PQ), TQ),
    rate(Rec, N, R), rate(TP, TQ, Pr),
    format(user_error, "~n  P15-C: ~w seeds, recall ~3f, precision ~3f~n", [N, R, Pr]),
    R >= 0.95, Pr >= 0.95.

test(natural_orphans_include_the_unused_cash_disbursement_journal) :-
    acts(procure_to_pay_2, A), custody_gaps(A, G),
    memberchk(gap(orphan, cash_disbursement_journal, tb46), G).

% P15-D -------------------------------------------------------------------------------

test(authority_seeds_meet_the_floors) :-
    findall(s(D, C, K, Id, Abl), d_seed(D, C, K, Id, Abl), Ss), length(Ss, N), N >= 15,
    aggregate_all(count, ( member(s(D, C, K, Id, Abl), Ss),
                           with_actions_override(D, Abl, authority_gaps(D, C, G)),
                           memberchk(gap(K, Id, _, _), G) ), Rec),
    findall(P-Q, ( member(s(D, C, _, Id, Abl), Ss), authority_gaps(D, C, G0),
                   with_actions_override(D, Abl, authority_gaps(D, C, G1)),
                   subtract(G1, G0, New), length(New, Q),
                   include(gap_at(Id), New, Ok), length(Ok, P) ), PQ),
    aggregate_all(sum(P), member(P-_, PQ), TP), aggregate_all(sum(Q), member(_-Q, PQ), TQ),
    rate(Rec, N, R), rate(TP, TQ, Pr),
    format(user_error, "  P15-D: ~w seeds, recall ~3f, precision ~3f~n", [N, R, Pr]),
    R >= 0.95, Pr >= 0.95.

test(month_end_close_self_review_is_a_natural_finding) :-
    authority_gaps(month_end_close, reporting_reconciliation, G),
    G == [gap(self_approval, mc10, accountant, trial_balance), gap(self_approval, mc8, accountant, trial_balance)].

% P15-E -------------------------------------------------------------------------------

test(copy_transfer_seeds_meet_the_floors) :-
    findall(s(D, O, K, Abl), e_seed(D, O, K, Abl), Ss), length(Ss, N), N >= 50,
    aggregate_all(count, ( member(s(_, O, K, Abl), Ss), copy_transfer_gaps(Abl, G),
                           once(( member(gap(K, O, _, U), G), sub_atom(U, 0, _, _, seed_use) )) ), Rec),
    findall(P-Q, ( member(s(D, O, _, Abl), Ss), acts(D, A), copy_transfer_gaps(A, G0), copy_transfer_gaps(Abl, G1),
                   subtract(G1, G0, New), length(New, Q),
                   include(seeded_use_of(O), New, Ok), length(Ok, P) ), PQ),
    aggregate_all(sum(P), member(P-_, PQ), TP), aggregate_all(sum(Q), member(_-Q, PQ), TQ),
    rate(Rec, N, R), rate(TP, TQ, Pr),
    format(user_error, "  P15-E: ~w seeds, recall ~3f, precision ~3f~n", [N, R, Pr]),
    R >= 0.95, Pr >= 0.95.

test(a_physical_object_used_after_sending_is_a_violation) :-
    acts(rna_transport, A), copy_transfer_gaps(A, G),
    memberchk(gap(physical_violation, endocytic_vesicle, rn35, rn38), G).

% P15-F -------------------------------------------------------------------------------

test(provenance_seeds_meet_the_floors) :-
    findall(c(D, C, O, CId, A), ( classes(Cs), member(C, Cs), class_members(C, Ms), member(D, Ms),
                                  acts(D, A), provenance_gaps(D, C, [gap(O, CId, _)]) ), Cases),
    length(Cases, N0), N0 >= 10,
    % seed 1: an attribution step by the last holder just before the consumer -> no gap
    % seed 2: then a fresh custody change after it -> gap again
    findall(t(Exp, Got), ( member(c(D, C, O, CId, A), Cases),
              nth1(KC, A, action(CId, _, _, T, _, _, _)), K1 is KC - 1,
              length(Pre, K1), append(Pre, Post, A),
              With = action(seed_attr, record, seed_recorder, T, O, seed_recorder, 'x:recorded'),
              append(Pre, [With | Post], A1),
              Move = action(seed_recv, receive, seed_other, T, O, seed_recorder, 'x:received'),
              append(Pre, [With, Move | Post], A2),
              member(Exp-Abl, [none-A1, gap-A2]),
              with_actions_override(D, Abl, provenance_gaps(D, C, G)),
              ( G == [] -> Got = none ; Got = gap ) ), Ts),
    length(Ts, N), aggregate_all(count, member(t(X, X), Ts), Ok),
    aggregate_all(count, member(t(gap, gap), Ts), TPos), aggregate_all(count, member(t(gap, _), Ts), Pos),
    aggregate_all(count, member(t(_, gap), Ts), Flagged),
    rate(TPos, Pos, R), rate(TPos, Flagged, Pr),
    format(user_error, "  P15-F: ~w seeds (~w correct), recall ~3f, precision ~3f~n", [N, Ok, R, Pr]),
    R >= 0.95, Pr >= 0.95.

test(every_sensitive_input_lacks_attribution_naturally) :-
    findall(D, ( classes(Cs), member(C, Cs), class_members(C, Ms), member(D, Ms),
                 provenance_gaps(D, C, [_]) ), Flagged),
    length(Flagged, 15).

% D-4 ---------------------------------------------------------------------------------

test(tabled_derivation_matches_the_procedural_version_everywhere) :-
    domains(Ds),
    forall(( member(D, Ds), acts(D, A) ),
           forall(member(action(_, _, _, _, O, _, _), A),
                  ( derived_from_bfs(A, O, B),
                    with_derivation_table(A, findall(X, derived_from(current, O, X), T0)),
                    sort(T0, T), T == B ))).

test(tabled_derivation_terminates_on_a_cycle) :-
    A = [action(c1, generate, x, t, a, b, 'a:generated'),
         action(c2, generate, x, t, b, c, 'b:generated'),
         action(c3, generate, x, t, c, a, 'c:generated')],
    with_derivation_table(A, findall(X, derived_from(current, a, X), T0)), sort(T0, T),
    T == [a, b, c],
    derived_from_bfs(A, a, B), B == [a, b, c].

test(the_derivation_table_is_left_empty) :-
    acts(payroll, A), with_derivation_table(A, true),
    \+ custody_families:derivation_edge(_, _, _).

:- end_tests(custody_families).

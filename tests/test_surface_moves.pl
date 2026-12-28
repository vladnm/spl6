% test_surface_moves.pl — Phase XXI W5-F: the coverage surface and surface-lowering moves
%
% The coverage surface (V_c, S_c edge boundary, Q_c, d = 2) is deterministic on the
% guardrail domains and the accounting suite. The move rule (accept iff Q falls and
% V does not) is checked on the outcome surface with the competence measure:
%   smoothing  merging the checks an extension put before one step     -> accepted
%   shrinking  deleting a step (Q falls, competence falls)               -> rejected
%   filling    absorbing an outcome (adds a check and a handler step)    -> Q RISES:
%              recorded as the measured negative it is (the Phase XIII drop-law
%              finding, seen as a move)
% And the finding that bounds filling on the coverage surface: its failing states
% are gap-invisible disorders (a swap the repair keeps), which no data-level
% declaration moves.
% Standalone:
%   swipl -q -g "consult('tests/test_surface_moves'),(run_surface_moves_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_surface_moves, [run_surface_moves_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(sempl(fragility_surface)).
:- use_module(sempl(outcome_symmetry), [extend_process/5]).
:- use_module(sempl(continual), [with_object_sequence/3]).
:- use_module(sempl(process_model), [flatten_process_actions/2, repair_process/2]).

email([action(e1, generate, sender, mail_client, email, sender, 'email:composed'),
       action(e2, send, sender, mail_client, email, recipient, 'email:sent'),
       action(e3, receive, recipient, mail_client, email, sender, 'email:received')]).

two_checks(S2) :-
    email(A),
    extend_process(A, e2, outcome(not_dispatched, channel_available, retry, registry), [], S1),
    extend_process(S1, e2, outcome(lost, transport_reliable, retry, registry), [], S2).

run_surface_moves_tests :- run_tests(surface_moves).

:- begin_tests(surface_moves).

test(the_coverage_surface_is_locked_on_the_guardrail_domains) :-
    coverage_surface(domain(engine_execution), cs(6, 20, _, states(26))),
    % cs(14, 0, 0, states(14)) before Phase XX K1 (2026-11-07) added the guardrail gate:
    % dropping the test step is now outside coverage (ordering_ambiguity), where before
    % a loop with no test was repaired silently
    coverage_surface(domain(engine_maintenance), cs(15, 1, _, states(16))),
    coverage_surface(domain(sales), cs(56, 28, _, states(84))).

test(the_coverage_surface_is_deterministic_over_the_accounting_suite) :-
    findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds), length(Ds, 20),
    forall(member(D, Ds), ( coverage_surface(domain(D), C1), coverage_surface(domain(D), C2), C1 == C2 )).

test(merging_checks_is_an_accepted_smoothing_move) :-
    two_checks(S2), competence_surface([e1, e2, e3], S2, M0),
    merge_checks(S2, e2, M), competence_surface([e1, e2, e3], M, M1),
    surface_move_verdict(M0, M1, accept(q(Q0, Q1), v(5, 5))), Q1 < Q0,
    flatten_process_actions(M, F), once(repair_process(F, R)), length(F, N), length(R, N).

test(deleting_a_step_lowers_q_and_is_rejected) :-
    email(A), competence_surface([e1, e2, e3], A, M0),
    exclude([X]>>(X = action(e3, _, _, _, _, _, _)), A, Shr),
    competence_surface([e1, e2], Shr, M1),
    M0 = ms(_, _, Q0), M1 = ms(_, _, Q1), Q1 < Q0,
    surface_move_verdict(M0, M1, reject(volume_shrinks(3, 2))).

test(absorbing_an_outcome_raises_q_a_measured_negative) :-
    email(A), competence_surface([e1, e2, e3], A, M0),
    extend_process(A, e2, outcome(not_dispatched, channel_available, retry, registry), [], S1),
    competence_surface([e1, e2, e3], S1, M1),
    surface_move_verdict(M0, M1, reject(q_not_lowered(Q0, Q1))), Q1 > Q0.

test(the_coverage_boundary_is_gap_invisible_disorder) :-
    once(process_library_registry:process_actions(general_ledger_posting, GT)),
    once(fragility_surface:swap_at(GT, 2, P)),
    boundary:boundary_reason(general_ledger_posting, P, gap_invisible_disorder),
    coverage_surface(domain(general_ledger_posting), C0),
    with_object_sequence(journal_entry, trial_balance, coverage_surface(domain(general_ledger_posting), C1)),
    C0 == C1.

:- end_tests(surface_moves).

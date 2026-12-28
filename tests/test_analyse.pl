% test_analyse.pl — Phase XVII / R2 + R3 regression suite (src/analyse.pl, src/report.pl)
%
% The one-command pipeline on the worked purchase-to-pay example: at least one
% finding per method, the planted flaws found (missing approval, an order that
% breaks custody, a bank rejection in the event log, an undeclared activity),
% byte-identical reports across runs, nothing asserted. The live path replays
% tests/fixtures/intake/purchase_to_pay_llm_record.pl (claude-sonnet-5, 2026-10-11).
% Standalone:
%   swipl -q -g "consult('tests/test_analyse'),(run_analyse_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_analyse, [run_analyse_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(readutil)).
:- use_module(sempl(intake)).
:- use_module(sempl(analyse)).
:- use_module(sempl(report)).
:- use_module(sempl(outcome_symmetry), [outcome_symmetry_snapshot/1, clear_outcome_oracle/0]).

:- dynamic root_dir/1.
:- ( prolog_load_context(directory, D) -> retractall(root_dir(_)), assertz(root_dir(D)) ; true ).

ex(Name, F) :- root_dir(D), atomic_list_concat([D, '/../examples/intake/', Name], F).
fx(Name, F) :- root_dir(D), atomic_list_concat([D, '/fixtures/intake/', Name], F).

p2p(W, Trace) :-
    ex('purchase_to_pay.csv', F), ex('purchase_to_pay_events.csv', L),
    intake(table(F), W, _), W = workspace(_, A, _),
    intake_events(L, A, Trace, _).

replay_adapter(adapter(replay, R)) :- fx('purchase_to_pay_llm_record.pl', R).

run_p2p(Adapter, Report) :-
    clear_outcome_oracle,
    p2p(W, T), analyse(W, [trace(T), adapter(Adapter)], Report).

section(analysis(_, _, _, Secs, _), S) :- member(S, Secs).

tmp_dir(D) :- tmp_file(sempl_out, D).

run_analyse_tests :- run_tests(analyse).

:- begin_tests(analyse).

test(custody_finds_the_listed_order_that_breaks_custody) :-
    run_p2p(adapter(none), R),
    section(R, custody(_, _, order_violations(OV), _, _)), !,
    OV == [c(r9, r10, custody_before_use)].

test(analogy_finds_the_missing_approval) :-
    run_p2p(adapter(none), R),
    section(R, analogy(Cs)), !,
    memberchk(class(disbursement, slot(_), gaps(G)), Cs),
    memberchk(missing(approve, Sibs), G),
    memberchk(procure_to_pay, Sibs).

test(without_a_model_the_bank_rejection_is_an_anomaly_for_review) :-
    run_p2p(adapter(none), R),
    section(R, outcomes(_, _, observed(outcome_report(_, _, [F], _, _)))), !,
    F = finding(r11, payment, rejected_by_bank, 2, anomaly(unexplained), routed(assumption_audit, _), n_a).

test(with_the_recorded_model_answer_the_bank_rejection_is_adopted) :-
    replay_adapter(A), run_p2p(A, R),
    section(R, outcomes(_, _, observed(outcome_report(_, _, [F], fe(F0, _, _), fe(F1, _, _))))), !,
    F = finding(r11, payment, rejected_by_bank, 2,
                new_symmetry(outcome(rejected_by_bank, compliance_check_failed, escalate, llm)),
                adopted(compliance_check_failed), sibling_free),
    F0 == 2, F1 == 1.

test(every_method_contributes_at_least_one_finding) :-
    replay_adapter(A), run_p2p(A, R),
    R = analysis(_, _, _, _, Ps),
    forall(member(K, [custody_order, control_gap, outcome_condition]),
           memberchk(proposed_amendment(_, K, _, _), Ps)),
    length(Ps, 5).

test(proposal_ids_are_unique_and_stable) :-
    run_p2p(adapter(none), R1), run_p2p(adapter(none), R2),
    analysis_proposals(R1, P1), analysis_proposals(R2, P2),
    P1 == P2,
    findall(Id, member(proposed_amendment(Id, _, _, _), P1), Ids), sort(Ids, S), length(Ids, N), length(S, N).

test(bpmn_input_has_no_order_violation_and_the_same_missing_approval) :-
    clear_outcome_oracle,
    ex('purchase_to_pay.bpmn', F), intake(bpmn(F), W, _),
    analyse(W, [], R),
    section(R, custody(_, _, order_violations([]), _, _)), !,
    section(R, analogy(Cs)), !,
    memberchk(class(disbursement, _, gaps(G)), Cs), memberchk(missing(approve, _), G).

test(reports_are_written_and_byte_identical_across_runs) :-
    p2p(W, T),
    tmp_dir(D1), tmp_dir(D2),
    forall(member(D, [D1, D2]),
           ( clear_outcome_oracle,
             analyse(W, [trace(T)], R),
             write_reports(R, W, meta(none, [], log), D) )),
    forall(member(N, ['report.md', 'report.html', 'proposals.pl', 'analysis.pl']),
           ( atomic_list_concat([D1, '/', N], F1), atomic_list_concat([D2, '/', N], F2),
             read_file_to_string(F1, S1, []), read_file_to_string(F2, S2, []), S1 == S2 )),
    atomic_list_concat([D1, '/report.html'], H), read_file_to_string(H, HS, []),
    once(sub_string(HS, _, _, _, "Analogy")), once(sub_string(HS, _, _, _, "approve")).

test(analysis_asserts_nothing_and_leaves_the_corpus_untouched) :-
    outcome_symmetry_snapshot(S0),
    run_p2p(adapter(none), _),
    outcome_symmetry_snapshot(S1),
    S0 == S1.

:- end_tests(analyse).

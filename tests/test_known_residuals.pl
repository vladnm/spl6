% test_known_residuals.pl
%
% Phase 6A item 3: codify accepted residual limitations as explicit tests.
%
% These tests intentionally lock in current known residual behavior so future
% changes do not "improve" one metric by introducing false bridges.

:- use_module('../src/sempl_paths').
:- use_module(library(plunit)).
:- use_module(library(apply), [exclude/3]).
:- use_module(library(lists), [memberchk/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module('./test_shuffle_harness', [domain_ground_truth/2, seeded_shuffle_trial/4]).
:- use_module('./test_dropout_harness', [diff_dropout/4]).

:- begin_tests(known_residuals).

remove_action_by_id(TargetId, Actions, Kept, Removed) :-
    findall(A, member(A, Actions), All),
    include_action(TargetId, All, Removed),
    exclude_action(TargetId, All, Kept).

include_action(TargetId, Actions, Removed) :-
    include([action(Id, _, _, _, _, _, _)]>>(Id == TargetId), Actions, Removed).

exclude_action(TargetId, Actions, Kept) :-
    exclude([action(Id, _, _, _, _, _, _)]>>(Id == TargetId), Actions, Kept).

% F1 residual: gap-invisible disorder in engine_execution.
% Known failing shuffle seeds should remain ordering_error_only with zero
% phantom bridges and zero missing steps.
test(engine_execution_seed7_gap_invisible_disorder_ordering_only) :-
    once((
        domain_ground_truth(engine_execution, GT),
        seeded_shuffle_trial(GT, 7, 7, trial_result(7, Class, Diff)),
        Class = ordering_error_only(_),
        Diff = diff(bridges(0, []), missing(0, []), phantom(0, []), order_violations(V, _)),
        V > 0
    )).

% F5 residual: engine_maintenance em3 review_decision is carried only by a
% step-precedes relation and remains unrecovered when dropped.
test(engine_maintenance_em3_dropout_unrecovered) :-
    once((
        process_actions(engine_maintenance, GT),
        remove_action_by_id(em3, GT, Kept, Removed),
        Removed = [action(em3, _, _, _, _, _, _)],
        repair_process(Kept, Repaired),
        diff_dropout(Removed, Repaired, GT, Diff),
        Diff = diff_dropout(removed([em3]), bridges(_), grades(Grades), unfilled([em3])),
        memberchk(grade(em3, none), Grades)
    )).

% F5 residual: object-invisible removal in engine_execution (ee6 on
% causal_graph) remains unrecovered and does not trigger bridge insertion.
test(engine_execution_ee6_dropout_unrecovered_no_bridges) :-
    once((
        process_actions(engine_execution, GT),
        remove_action_by_id(ee6, GT, Kept, Removed),
        Removed = [action(ee6, _, _, _, _, _, _)],
        repair_process(Kept, Repaired),
        diff_dropout(Removed, Repaired, GT, Diff),
        Diff = diff_dropout(removed([ee6]), bridges([]), grades(Grades), unfilled([ee6])),
        memberchk(grade(ee6, none), Grades)
    )).

% Engine `authorize` gate coverage (V3, adopted 2026-11-06 by a human decision;
% docs/sempl_next_steps.md, "Measured (2026-11-06): engine `authorize` gate
% coverage"). authorize is a gate, and authorized / authorised / granted are usable
% states. The adoption changed no locked result; it added one violation diagnostic.
gate_violation_ids(Domain, Ids) :-
    once(process_actions(Domain, A)),
    findall(Id, process_model:workflow_gate_violation(A, workflow_gate_violation(Id, _, _, _)), Ids).

test(authorize_is_an_engine_gate) :-
    process_model:workflow_gate_action(
        action(x, authorize, treasurer, bank, payroll_run, officer, 'payroll_run:authorised'),
        payroll_run, authorization_gate, authorised),
    process_model:usable_workflow_gate_state(authorised).

% Locked residual: pt16 sends the payroll run FOR authorisation before it is
% authorised, the same "sent for approval before approval" diagnostic as the
% earlier pt2, pt5, pt11 and pt12. pt19 (after `authorised`) is not flagged.
test(payroll_2_gate_violations_after_authorize_coverage) :-
    gate_violation_ids(payroll_2, Ids),
    Ids == [pt2, pt5, pt11, pt12, pt16].

% V1 alone (authorize as a gate, `authorized` not usable) flagged fd31 falsely.
test(fraud_detection_authorized_use_is_not_a_violation) :-
    gate_violation_ids(fraud_detection, Ids),
    \+ memberchk(fd31, Ids).

:- end_tests(known_residuals).

run_known_residuals_tests :-
    run_tests(known_residuals).

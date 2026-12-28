% Workflow gate recovery regression tests for action/7 process flows.

:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module(sempl(process_model)).

:- begin_tests(workflow_gate_recovery).

test(recoverable_negative_gate_inserts_retry_branch_and_orders) :-
    Actions = [
        action(r1, request, store, system, payment, gateway, 'payment:requested'),
        action(g1, approve, gateway, system, payment, '', 'payment:rejected'),
        action(g2, send, gateway, system, payment, store, 'payment:sent')
    ],
    once(repair_process(Actions, Repaired)),
    once(member(action(_, notify, gateway, system, payment, store, 'payment:rejected'), Repaired)),
    once(member(action(_, review, store, system, payment, '', 'payment:reviewed'), Repaired)),
    once(member(action(_, request, store, system, payment, gateway, 'payment:requested'), Repaired)),
    once(member(action(_, approve, gateway, system, payment, '', 'payment:approved'), Repaired)),
    once(order_process(Repaired, Ordered, Status)),
    Status = success(_),
    once(member(action(g2, send, gateway, system, payment, store, 'payment:sent'), Ordered)).

test(unrecoverable_negative_gate_marks_downstream_action_unreachable) :-
    Actions = [
        action(g1, approve, gateway, system, payment, '', 'payment:rejected'),
        action(g2, send, gateway, system, payment, store, 'payment:sent')
    ],
    once(repair_process(Actions, Repaired)),
    once(detect_unreachable_workflow_gate_actions(Repaired, UnreachableIds)),
    UnreachableIds = [g2].

:- end_tests(workflow_gate_recovery).

run_workflow_gate_recovery_tests :-
    run_tests(workflow_gate_recovery).
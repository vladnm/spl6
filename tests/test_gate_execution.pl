% test_gate_execution.pl — the decision-gate rule (src/gate_execution.pl)
%
% Acceptance of the claim-spec in docs/sempl_next_steps.md, Deferred Backlog →
% "Decision-gate engine behaviour" (2026-11-06):
%   1. backward compatibility: under the default scenario every corpus domain runs
%      exactly its flatten_process_actions/2 steps, in order; only untaken arms are
%      suppressed, nothing is deferred, and the engine reports no unreachable step;
%   2. incident_management: approving or rejecting the change request (im53)
%      activates one arm of change_update_gate and suppresses the other; a rejected
%      object suppresses another actor's later use of it (backlog test 4);
%   3. a cancelled scheduled step is suppressed by the plan, not a missing-context
%      gap; postpone and escalate rewrite the plan (backlog test 5);
%   4. dispositions are never conflated with entity states (backlog test 6);
%   5. every accounting decline gate (RF2 structures) selects its arm by
%      disposition, and its rework loop terminates within the bound;
%   6. nothing is asserted.
% Standalone:
%   swipl -q -g "consult('tests/test_gate_execution'),(run_gate_execution_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_gate_execution, [run_gate_execution_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(gate_execution)).
:- use_module(sempl(process_library_registry), [available_process/1, process_structured_actions/2]).
:- use_module(sempl(process_model), [flatten_process_actions/2, detect_unreachable_workflow_gate_actions/2]).
:- use_module('../scripts/revise_run', [rf2_structure/2]).

ids(Acts, Ids) :- findall(I, member(action(I, _, _, _, _, _, _), Acts), Ids).

run_ids(S, Opts, Ex, Su) :-
    run_gates(S, Opts, run(executed(Ex), suppressed(Su0), _, _, _, _, _)),
    findall(I, member(s(I, _), Su0), Su).

%  Every decline gate of a structure, with its arms.
decline_gates(S, Gs) :-
    findall(G-Arms, gate_execution:sub_item(S, exclusive_branch(decline_gate(G), Arms)), Gs0),
    sort(Gs0, Gs).

arm_ids(Arms, Label, Ids) :-
    ( memberchk(arm(Label, Acts), Arms) -> flatten_process_actions(Acts, F), ids(F, Ids) ; Ids = [] ).

% --- inline processes ----------------------------------------------------------

change_process(Gate, [
    action(c1, generate, problem_support_team, ims, change_request, problem_ticket, 'change_request:generated'),
    action(c2, send,     problem_support_team, ims, change_request, change_manager, 'change_request:sent'),
    action(c3, receive,  change_manager, ims, change_request, problem_support_team, 'change_request:received'),
    action(c4, approve,  change_manager, ims, change_request, problem_ticket, Gate),
    action(c5, deploy,   problem_support_team, ims, change_request, server, 'change_request:deployed')
]).

maintenance_process(Verb, [
    action(m1, generate, planner, scheduler, maintenance_window, server, 'maintenance_window:scheduled'),
    action(m2, Verb,     ops_manager, scheduler, maintenance_window, on_call_engineer, 'maintenance_window:decided'),
    action(m3, modify,   technician, console, server, maintenance_window, 'server:patched'),
    action(m4, record,   technician, console, maintenance_window, server, 'maintenance_window:recorded')
]).

run_gate_execution_tests :- run_tests(gate_execution).

:- begin_tests(gate_execution).

% 1. ------------------------------------------------------------------------------

test(default_scenario_runs_exactly_the_flattened_process_on_every_domain) :-
    findall(D, available_process(D), Ds0), sort(Ds0, Ds), length(Ds, N), N >= 30,
    forall(member(D, Ds),
           ( once(process_structured_actions(D, S)), flatten_process_actions(S, F), ids(F, FI),
             run_gates(S, [], run(executed(Ex), suppressed(Su), deferred([]), _, _, _, bounds([]))),
             Ex == FI,
             forall(member(s(_, Why), Su), Why = branch(_, _)),
             detect_unreachable_workflow_gate_actions(F, []) )).

% 2. ------------------------------------------------------------------------------

test(incident_change_request_approval_activates_its_arm) :-
    once(process_structured_actions(incident_management, S)),
    run_ids(S, [disposition(im53, approved)], Ex, Su),
    memberchk(im53f, Ex),
    forall(member(I, [im53a, im53b, im53c, im53d, im53e]), ( memberchk(I, Su), \+ memberchk(I, Ex) )),
    memberchk(im54, Ex).

test(incident_change_request_rejection_activates_the_rework_arm) :-
    once(process_structured_actions(incident_management, S)),
    run_ids(S, [disposition(im53, rejected)], Ex, Su),
    forall(member(I, [im53a, im53b, im53c, im53d, im53e]), memberchk(I, Ex)),
    memberchk(im53f, Su), \+ memberchk(im53f, Ex).

test(declared_annotated_state_keeps_the_engine_default) :-
    once(process_structured_actions(incident_management, S)),
    once(member(action(im53, _, _, _, _, _, R), S)),
    result_kind(action(im53, approve, x, y, change_request, z, R), annotated(rejected_for_resolution_update)),
    run_ids(S, [], Ex, _), memberchk(im53a, Ex).

test(a_rejected_object_suppresses_another_actors_use) :-
    change_process('change_request:approved', P),
    run_gates(P, [disposition(c4, rejected)], run(executed(Ex), suppressed(Su), _, dispositions(Di), _, _, _)),
    \+ memberchk(c5, Ex),
    memberchk(s(c5, disposition(change_request, rejected, c4)), Su),
    Di == [disp(change_request, rejected, c4)],
    run_ids(P, [], Ex2, []), memberchk(c5, Ex2).

test(a_pending_object_defers_its_use_until_approval) :-
    change_process('change_request:pending', P0),
    append(P0, [action(c6, approve, cab, ims, change_request, problem_ticket, 'change_request:approved')], P),
    run_gates(P, [], run(executed(Ex), _, deferred([]), _, _, _, _)),
    Ex == [c1, c2, c3, c4, c6, c5],
    run_gates(P0, [], run(executed(Ex0), _, deferred([d(c5, pending(change_request, c4))]), _, _, _, _)),
    \+ memberchk(c5, Ex0).

test(a_rejection_suppresses_a_step_deferred_on_pending) :-
    change_process('change_request:pending', P0),
    append(P0, [action(c6, approve, cab, ims, change_request, problem_ticket, 'change_request:rejected')], P),
    run_gates(P, [], run(executed(Ex), suppressed(Su), deferred([]), _, _, _, _)),
    \+ memberchk(c5, Ex), memberchk(s(c5, disposition(change_request, rejected, c6)), Su).

% 3. ------------------------------------------------------------------------------

test(a_cancelled_step_is_suppressed_by_the_plan_not_a_gap) :-
    maintenance_process(cancel, P),
    run_gates(P, [], run(executed(Ex), suppressed(Su), deferred([]), _, _, plan_modifications(Mo), _)),
    Mo == [mod(cancel, m2, m3)],
    memberchk(s(m3, plan(cancel, m2)), Su), \+ memberchk(m3, Ex),
    memberchk(m4, Ex).

test(an_explicit_target_is_cancelled) :-
    maintenance_process(cancel, P),
    run_gates(P, [target(m2, m4)], run(executed(Ex), suppressed(Su), _, _, _, _, _)),
    memberchk(s(m4, plan(cancel, m2)), Su), Ex == [m1, m2, m3].

test(a_postponed_step_runs_at_the_end) :-
    maintenance_process(postpone, P),
    run_gates(P, [target(m2, m3)], run(executed(Ex), suppressed([]), deferred([]), _, _, plan_modifications([mod(postpone, m2, m3)]), _)),
    Ex == [m1, m2, m4, m3].

test(an_escalated_step_is_performed_by_the_counterpart) :-
    maintenance_process(escalate, P),
    run_gates(P, [target(m2, m3)], run(executed(Ex), suppressed([]), _, _, states(St), _, _)),
    Ex == [m1, m2, m3, m4],
    memberchk(state(server, patched, m3), St),
    result_kind(action(m2, escalate, a, b, c, d, e), plan_modification(escalate)).

% 4. ------------------------------------------------------------------------------

test(gate_results_are_dispositions_and_others_entity_states) :-
    result_kind(action(g, approve, a, t, invoice, b, 'invoice:approved'), disposition(approved)),
    result_kind(action(g, authorize, a, t, payment, b, 'payment:authorized'), disposition(approved)),
    result_kind(action(g, confirm, a, t, order, b, 'order:declined'), disposition(rejected)),
    result_kind(action(r, record, a, t, invoice, b, 'invoice:approved'), entity_state(invoice, approved)),
    result_kind(action(r, record, a, t, invoice, b, 'invoice:rejected'), entity_state(invoice, rejected)).

test(an_entity_state_named_rejected_never_blocks) :-
    P = [action(r1, record, clerk, erp, invoice, ledger, 'invoice:rejected'),
         action(r2, pay, clerk, erp, invoice, supplier, 'invoice:paid')],
    run_gates(P, [], run(executed([r1, r2]), suppressed([]), deferred([]), dispositions([]), states(St), _, _)),
    St == [state(invoice, rejected, r1), state(invoice, paid, r2)].

test(a_gate_disposition_is_not_an_entity_state) :-
    change_process('change_request:approved', P),
    run_gates(P, [], run(_, _, _, dispositions(Di), states(St), _, _)),
    Di == [disp(change_request, approved, c4)],
    \+ memberchk(state(change_request, approved, _), St).

test(an_outcome_arm_is_an_entity_state_not_a_disposition) :-
    P = [action(w2, ship, warehouse, courier, parcel, customer, 'parcel:shipped'),
         exclusive_branch(outcome_gate(w2), [arm(intended, []),
             arm(returned, [action(w2h, generate, warehouse, courier, correction, parcel, 'correction:generated')])])],
    run_gates(P, [outcome(w2, returned)], run(executed(Ex), _, _, dispositions([]), states(St), _, _)),
    Ex == [w2, w2h], memberchk(state(outcome_of(w2), returned, w2), St),
    run_gates(P, [], run(executed([w2]), suppressed([s(w2h, branch(outcome_gate(w2), intended))]), _, _, _, _, _)).

% 5. ------------------------------------------------------------------------------

test(accounting_decline_gates_select_their_arm_and_loops_terminate) :-
    revise_run:domains(Ds),
    findall(D-G-Arms, ( member(D, Ds), rf2_structure(D, S), decline_gates(S, Gs), member(G-Arms, Gs) ), Cases),
    length(Cases, N), N >= 30,
    forall(member(D-G-Arms, Cases),
           ( rf2_structure(D, S),
             run_ids(S, [], Ex0, _),
             run_ids(S, [disposition(G, approved)], ExA, _), ExA == Ex0,
             % a rejection: the decline arm where there is one, otherwise rework
             ( memberchk(arm(declined, _), Arms) -> Taken = declined ; Taken = returned_for_correction ),
             arm_ids(Arms, Taken, TakenIds),
             run_gates(S, [disposition(G, [rejected, approved])],
                       run(executed(ExR), suppressed(SuR), _, _, _, _, _)),
             forall(member(I, TakenIds), memberchk(I, ExR)),
             (   member(arm(L, As), Arms), L \== Taken, As \== []
             ->  memberchk(s(_, branch(decline_gate(G), Taken)), SuR)
             ;   true
             ),
             % rework then approval: the gate runs twice and the run completes
             run_gates(S, [disposition(G, [rejected, approved]), rework(G)],
                       run(executed(ExW), _, deferred([]), _, _, _, bounds([]))),
             aggregate_all(count, member(G, ExW), 2),
             % a rejection that never clears hits the bound, reported
             run_gates(S, [disposition(G, rejected), rework(G), loop_bound(2)],
                       run(executed(ExB), _, _, _, _, _, bounds(Bs))),
             memberchk(bound_hit(G), Bs),
             aggregate_all(count, member(G, ExB), 3) )).

test(a_request_decline_suppresses_the_main_path_use) :-
    rf2_structure(expense_reimbursement, S),
    run_gates(S, [disposition(ex6, rejected)], run(executed(Ex), suppressed(Su), _, _, _, _, _)),
    memberchk(s(Later, disposition(expense_claim, rejected, ex6)), Su),
    \+ memberchk(Later, Ex).

% 6. ------------------------------------------------------------------------------

test(running_asserts_nothing) :-
    rf2_structure(expense_reimbursement, S),
    findall(C, clause(process_model:process_step_precedes(_, _, _), C), Before),
    run_gates(S, [disposition(ex6, [rejected, approved]), rework(ex6)], _),
    findall(C, clause(process_model:process_step_precedes(_, _, _), C), After),
    Before == After.

:- end_tests(gate_execution).

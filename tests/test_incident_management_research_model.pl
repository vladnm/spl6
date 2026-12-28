:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module('../process_library/incident_management/incident_management.pl', []).
:- use_module(sempl(process_model), [repair_process/2, flatten_process_actions/2]).
:- consult('./test_helpers.pl').

:- begin_tests(incident_management_research_model).

test(normalized_incident_management_process_repairs_without_new_bridges) :-
    process_library_incident_management:normalized_actions(StructuredActions),
    flatten_process_actions(StructuredActions, FlatActions),
    repair_process(FlatActions, Repaired),
    length(FlatActions, Count),
    length(Repaired, Count).

test(normalized_incident_management_process_has_three_exclusive_branches) :-
    process_library_incident_management:normalized_actions(Actions),
    findall(GateId,
            ( member(exclusive_branch(GateId, _), Actions) ),
            GateIds),
    sort(GateIds, SortedGateIds),
    SortedGateIds = [change_update_gate, level1_fast_resolution_gate, problem_reopen_gate].

test(level1_fast_resolution_gate_has_approved_and_rejected_arms) :-
    process_library_incident_management:normalized_actions(Actions),
    once(member(exclusive_branch(level1_fast_resolution_gate, Arms), Actions)),
    findall(Label, member(arm(Label, _), Arms), Labels),
    sort(Labels, SortedLabels),
    SortedLabels = [approved, rejected].

test(normalized_incident_management_process_includes_exclusive_fast_outcomes_broadcast_reopen_gates_and_final_concurrence) :-
    process_library_incident_management:normalized_actions(Actions),
    once(find_action_in_structured(action(im15h1, approve, client, client, status_update, resolution_notice, 'status_update:approved_fast_resolution'), Actions)),
    once(find_action_in_structured(action(im15h5, generate, level1_consultant, incident_management_system, fast_resolution_record, client_concurrence, 'fast_resolution_record:recorded'), Actions)),
    once(find_action_in_structured(action(im15h6, modify, level1_consultant, incident_management_system, incident_record, fast_resolution_record, 'incident_record:closed_by_level1'), Actions)),
    once(find_action_in_structured(action(im15i, approve, client, client, status_update, resolution_notice, 'status_update:rejected_fast_resolution'), Actions)),
    once(find_action_in_structured(action(im15i1, send, client, client, status_update, level1_consultant, 'status_update:sent_after_fast_rejection'), Actions)),
    once(find_action_in_structured(action(im15k, review, level1_consultant, incident_management_system, status_update, incident_record, 'status_update:reviewed_after_fast_rejection'), Actions)),
    once(member(action(im23a, generate, incident_owner, incident_management_system, major_incident_notice, incident_record, 'major_incident_notice:generated'), Actions)),
    once(member(action(im23f, send, incident_management_coordinator, incident_management_system, major_incident_notice, client, 'major_incident_notice:sent_to_client'), Actions)),
    once(member(action(im23k, send, incident_management_coordinator, incident_management_system, major_incident_notice, affected_client_group, 'major_incident_notice:sent_to_client_group'), Actions)),
    once(member(action(im23m, send, incident_management_coordinator, incident_management_system, major_incident_notice, operations_team, 'major_incident_notice:sent_to_operations'), Actions)),
    once(member(action(im23o, generate, incident_management_coordinator, incident_management_system, service_restoration_notice, major_incident_notice, 'service_restoration_notice:generated'), Actions)),
    once(member(action(im23s, receive, affected_client_group, incident_management_system, service_restoration_notice, incident_management_coordinator, 'service_restoration_notice:received_by_client_group'), Actions)),
    once(member(action(im45, notify, client, client, status_update, incident_owner, 'status_update:rejected'), Actions)),
    once(member(action(im51, modify, incident_owner, incident_management_system, problem_ticket, incident_record, 'problem_ticket:reopened'), Actions)),
    once(member(action(im52, approve, problem_support_team, incident_management_system, problem_ticket, priority_level, 'problem_ticket:rejected_for_change_reopen'), Actions)),
    once(find_action_in_structured(action(im52d, approve, problem_support_team, incident_management_system, problem_ticket, priority_level, 'problem_ticket:approved_for_change_reopen'), Actions)),
    once(find_action_in_structured(action(im52e, generate, problem_support_team, incident_management_system, change_request, problem_ticket, 'change_request:regenerated_after_problem'), Actions)),
    once(member(action(im53, approve, change_manager, incident_management_system, change_request, problem_ticket, 'change_request:rejected_for_resolution_update'), Actions)),
    once(find_action_in_structured(action(im53f, approve, change_manager, incident_management_system, change_request, problem_ticket, 'change_request:approved_for_resolution_update'), Actions)),
    once(member(action(im55b, approve, service_owner, incident_management_system, resolution_plan, incident_owner, 'resolution_plan:approved_after_reopen'), Actions)),
    once(member(action(im60, approve, client, client, status_update, resolution_plan, 'status_update:approved'), Actions)),
    once(member(action(im63, receive, incident_owner, incident_management_system, client_concurrence, client, 'client_concurrence:received'), Actions)).

:- end_tests(incident_management_research_model).

run_incident_management_research_model_tests :-
    run_tests(incident_management_research_model).
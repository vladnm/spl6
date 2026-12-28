:- module(process_library_incident_management, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    process_step/7,
    process_branch/3,
    normalized_step/7,
    normalized_actions/1,
    known_gap/2,
    research_track/2,
    next_modeling_step/2,
    run_incident_management_research_analysis/0,
    run_incident_management_research_session/0
]).
:- use_module('../../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, incident_management).
process_metadata(title, 'Incident management research model').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model a complex incident-management lifecycle with service-desk intake, first-contact resolution attempts, incident ownership, profiling, severity and priority control, dissatisfied-client reopen handling, problem and change routing, client concurrence, closure, and management reporting.').

process_entity(client, individual_person).
process_entity(level1_consultant, individual_person).
process_entity(incident_owner, individual_person).
process_entity(problem_support_team, organization).
process_entity(change_manager, individual_person).
process_entity(service_owner, organization).
process_entity(incident_management_coordinator, individual_person).
process_entity(operations_team, organization).
process_entity(affected_client_group, organization).
process_entity(report_writer, individual_person).
process_entity(incident_management_system, system_component).
process_entity(diagnostic_tool, system_component).
process_entity(client_contact, artifact).
process_entity(incident_record, artifact).
process_entity(client_history, artifact).
process_entity(client_profile, artifact).
process_entity(incident_profile, artifact).
process_entity(severity_level, artifact).
process_entity(priority_level, artifact).
process_entity(diagnostic_information, artifact).
process_entity(problem_ticket, artifact).
process_entity(change_request, artifact).
process_entity(resolution_plan, artifact).
process_entity(resolution_notice, artifact).
process_entity(status_update, artifact).
process_entity(client_concurrence, artifact).
process_entity(fast_resolution_record, artifact).
process_entity(major_incident_notice, artifact).
process_entity(service_restoration_notice, artifact).
process_entity(closed_incident_record, artifact).
process_entity(incident_metrics, artifact).
process_entity(trend_report, artifact).
process_entity(management_report, artifact).

process_entity_context(client_contact, informational).
process_entity_context(incident_record, informational).
process_entity_context(client_history, informational).
process_entity_context(client_profile, informational).
process_entity_context(incident_profile, informational).
process_entity_context(severity_level, informational).
process_entity_context(priority_level, informational).
process_entity_context(diagnostic_information, informational).
process_entity_context(problem_ticket, informational).
process_entity_context(change_request, informational).
process_entity_context(resolution_plan, informational).
process_entity_context(resolution_notice, informational).
process_entity_context(status_update, informational).
process_entity_context(client_concurrence, informational).
process_entity_context(fast_resolution_record, informational).
process_entity_context(major_incident_notice, informational).
process_entity_context(service_restoration_notice, informational).
process_entity_context(closed_incident_record, informational).
process_entity_context(incident_metrics, informational).
process_entity_context(trend_report, informational).
process_entity_context(management_report, informational).

% Rich research view based on the PDF's activity structure.
process_step(imr1,  generate, level1_consultant, incident_management_system, client_contact, client, 'client_contact:generated').
process_step(imr2,  send,     level1_consultant, incident_management_system, client_contact, client, 'client_contact:acknowledged').
process_step(imr3,  receive,  client, client, client_contact, level1_consultant, 'client_contact:received').
process_step(imr4,  generate, level1_consultant, incident_management_system, incident_record, client_contact, 'incident_record:generated').
process_step(imr5,  send,     level1_consultant, incident_management_system, incident_record, incident_management_system, 'incident_record:sent').
process_step(imr6,  receive,  incident_management_system, incident_management_system, incident_record, level1_consultant, 'incident_record:received').
process_step(imr7,  generate, incident_management_system, incident_management_system, client_history, incident_record, 'client_history:generated').
process_step(imr8,  send,     incident_management_system, incident_management_system, client_history, level1_consultant, 'client_history:sent').
process_step(imr9,  receive,  level1_consultant, incident_management_system, client_history, incident_management_system, 'client_history:received').
process_step(imr10, generate, level1_consultant, incident_management_system, client_profile, incident_record, 'client_profile:generated').
process_step(imr11, review,   level1_consultant, incident_management_system, client_profile, client_history, 'client_profile:reviewed').
process_step(imr12, generate, level1_consultant, incident_management_system, incident_profile, incident_record, 'incident_profile:generated').
process_step(imr13, review,   level1_consultant, incident_management_system, incident_profile, client_profile, 'incident_profile:reviewed').
process_step(imr14, generate, level1_consultant, incident_management_system, severity_level, incident_profile, 'severity_level:generated').
process_step(imr15, generate, level1_consultant, incident_management_system, priority_level, severity_level, 'priority_level:generated').
process_step(imr15a, review,   level1_consultant, incident_management_system, incident_record, incident_profile, 'incident_record:reviewed_for_fast_resolution').
process_step(imr15b, generate, level1_consultant, incident_management_system, resolution_notice, incident_record, 'resolution_notice:generated_by_level1').
process_step(imr15c, send,     level1_consultant, incident_management_system, resolution_notice, client, 'resolution_notice:sent_by_level1').
process_step(imr15d, receive,  client, client, resolution_notice, level1_consultant, 'resolution_notice:received_from_level1').
process_step(imr15e, generate, level1_consultant, incident_management_system, status_update, resolution_notice, 'status_update:generated_by_level1').
process_step(imr15f, send,     level1_consultant, incident_management_system, status_update, client, 'status_update:sent_by_level1').
process_step(imr15g, receive,  client, client, status_update, level1_consultant, 'status_update:received_from_level1').
process_step(imr15h, review,   client, client, status_update, resolution_notice, 'status_update:reviewed_for_fast_resolution').
process_step(imr15h1, approve,  client, client, status_update, resolution_notice, 'status_update:approved_fast_resolution').
process_step(imr15h2, generate, client, client, client_concurrence, status_update, 'client_concurrence:generated_for_fast_resolution').
process_step(imr15h3, send,     client, client, client_concurrence, level1_consultant, 'client_concurrence:sent_to_level1').
process_step(imr15h4, receive,  level1_consultant, incident_management_system, client_concurrence, client, 'client_concurrence:received_by_level1').
process_step(imr15h5, generate, level1_consultant, incident_management_system, fast_resolution_record, client_concurrence, 'fast_resolution_record:recorded').
process_step(imr15h6, modify,   level1_consultant, incident_management_system, incident_record, fast_resolution_record, 'incident_record:closed_by_level1').
process_step(imr15i, approve,  client, client, status_update, resolution_notice, 'status_update:rejected_fast_resolution').
process_step(imr15i1, send,     client, client, status_update, level1_consultant, 'status_update:sent_after_fast_rejection').
process_step(imr15j, receive,  level1_consultant, incident_management_system, status_update, client, 'status_update:received_after_fast_rejection').
process_step(imr15k, review,   level1_consultant, incident_management_system, status_update, incident_record, 'status_update:reviewed_after_fast_rejection').
process_step(imr16, send,     level1_consultant, incident_management_system, incident_record, incident_owner, 'incident_record:assigned').
process_step(imr17, receive,  incident_owner, incident_management_system, incident_record, level1_consultant, 'incident_record:received').
process_step(imr18, send,     incident_owner, incident_management_system, incident_record, diagnostic_tool, 'incident_record:sent_for_diagnostics').
process_step(imr19, receive,  diagnostic_tool, diagnostic_tool, incident_record, incident_owner, 'incident_record:received_for_diagnostics').
process_step(imr20, generate, diagnostic_tool, diagnostic_tool, diagnostic_information, incident_record, 'diagnostic_information:generated').
process_step(imr21, send,     diagnostic_tool, diagnostic_tool, diagnostic_information, incident_owner, 'diagnostic_information:sent').
process_step(imr22, receive,  incident_owner, diagnostic_tool, diagnostic_information, diagnostic_tool, 'diagnostic_information:received').
process_step(imr23, review,   incident_owner, incident_management_system, diagnostic_information, incident_record, 'diagnostic_information:reviewed').
process_step(imr23a, generate, incident_owner, incident_management_system, major_incident_notice, incident_record, 'major_incident_notice:generated').
process_step(imr23b, send,     incident_owner, incident_management_system, major_incident_notice, incident_management_coordinator, 'major_incident_notice:sent').
process_step(imr23c, receive,  incident_management_coordinator, incident_management_system, major_incident_notice, incident_owner, 'major_incident_notice:received').
process_step(imr23d, send,     incident_management_coordinator, incident_management_system, major_incident_notice, service_owner, 'major_incident_notice:sent_to_service_owner').
process_step(imr23e, receive,  service_owner, incident_management_system, major_incident_notice, incident_management_coordinator, 'major_incident_notice:received_by_service_owner').
process_step(imr23f, send,     incident_management_coordinator, incident_management_system, major_incident_notice, client, 'major_incident_notice:sent_to_client').
process_step(imr23g, receive,  client, client, major_incident_notice, incident_management_coordinator, 'major_incident_notice:received_by_client').
process_step(imr23h, generate, incident_management_coordinator, incident_management_system, status_update, major_incident_notice, 'status_update:generated_for_major_incident').
process_step(imr23i, send,     incident_management_coordinator, incident_management_system, status_update, client, 'status_update:sent_for_major_incident').
process_step(imr23j, receive,  client, client, status_update, incident_management_coordinator, 'status_update:received_for_major_incident').
process_step(imr23k, send,     incident_management_coordinator, incident_management_system, major_incident_notice, affected_client_group, 'major_incident_notice:sent_to_client_group').
process_step(imr23l, receive,  affected_client_group, incident_management_system, major_incident_notice, incident_management_coordinator, 'major_incident_notice:received_by_client_group').
process_step(imr23m, send,     incident_management_coordinator, incident_management_system, major_incident_notice, operations_team, 'major_incident_notice:sent_to_operations').
process_step(imr23n, receive,  operations_team, incident_management_system, major_incident_notice, incident_management_coordinator, 'major_incident_notice:received_by_operations').
process_step(imr23o, generate, incident_management_coordinator, incident_management_system, service_restoration_notice, major_incident_notice, 'service_restoration_notice:generated').
process_step(imr23p, send,     incident_management_coordinator, incident_management_system, service_restoration_notice, client, 'service_restoration_notice:sent_to_client').
process_step(imr23q, receive,  client, client, service_restoration_notice, incident_management_coordinator, 'service_restoration_notice:received_by_client').
process_step(imr23r, send,     incident_management_coordinator, incident_management_system, service_restoration_notice, affected_client_group, 'service_restoration_notice:sent_to_client_group').
process_step(imr23s, receive,  affected_client_group, incident_management_system, service_restoration_notice, incident_management_coordinator, 'service_restoration_notice:received_by_client_group').
process_step(imr24, generate, incident_owner, incident_management_system, problem_ticket, incident_record, 'problem_ticket:generated').
process_step(imr25, send,     incident_owner, incident_management_system, problem_ticket, problem_support_team, 'problem_ticket:sent').
process_step(imr26, receive,  problem_support_team, incident_management_system, problem_ticket, incident_owner, 'problem_ticket:received').
process_step(imr27, review,   problem_support_team, incident_management_system, problem_ticket, diagnostic_information, 'problem_ticket:reviewed').
process_step(imr28, generate, problem_support_team, incident_management_system, change_request, problem_ticket, 'change_request:generated').
process_step(imr29, send,     problem_support_team, incident_management_system, change_request, change_manager, 'change_request:sent').
process_step(imr30, receive,  change_manager, incident_management_system, change_request, problem_support_team, 'change_request:received').
process_step(imr31, review,   change_manager, incident_management_system, change_request, problem_ticket, 'change_request:reviewed').
process_step(imr32, generate, change_manager, incident_management_system, resolution_plan, change_request, 'resolution_plan:generated').
process_step(imr33, send,     change_manager, incident_management_system, resolution_plan, service_owner, 'resolution_plan:sent').
process_step(imr34, receive,  service_owner, incident_management_system, resolution_plan, change_manager, 'resolution_plan:received').
process_step(imr35, approve,  service_owner, incident_management_system, resolution_plan, incident_owner, 'resolution_plan:approved').
process_step(imr36, send,     service_owner, incident_management_system, resolution_plan, incident_owner, 'resolution_plan:sent').
process_step(imr37, receive,  incident_owner, incident_management_system, resolution_plan, service_owner, 'resolution_plan:received').
process_step(imr38, generate, incident_owner, incident_management_system, resolution_notice, resolution_plan, 'resolution_notice:generated').
process_step(imr39, send,     incident_owner, incident_management_system, resolution_notice, client, 'resolution_notice:sent').
process_step(imr40, receive,  client, client, resolution_notice, incident_owner, 'resolution_notice:received').
process_step(imr41, generate, incident_owner, incident_management_system, status_update, resolution_notice, 'status_update:generated').
process_step(imr42, send,     incident_owner, incident_management_system, status_update, client, 'status_update:sent').
process_step(imr43, receive,  client, client, status_update, incident_owner, 'status_update:received').
process_step(imr44, review,   client, client, status_update, resolution_notice, 'status_update:reviewed').
process_step(imr45, notify,   client, client, status_update, incident_owner, 'status_update:rejected').
process_step(imr46, receive,  incident_owner, incident_management_system, status_update, client, 'status_update:received_after_rejection').
process_step(imr47, review,   incident_owner, incident_management_system, status_update, incident_record, 'status_update:reviewed_after_rejection').
process_step(imr48, request,  incident_owner, incident_management_system, problem_ticket, problem_support_team, 'problem_ticket:rework_requested').
process_step(imr49, receive,  problem_support_team, incident_management_system, problem_ticket, incident_owner, 'problem_ticket:rework_requested').
process_step(imr50, generate, incident_owner, incident_management_system, priority_level, incident_record, 'priority_level:increased').
process_step(imr50a, send,     incident_owner, incident_management_system, priority_level, problem_support_team, 'priority_level:sent_for_reopen').
process_step(imr50b, receive,  problem_support_team, incident_management_system, priority_level, incident_owner, 'priority_level:received_for_reopen').
process_step(imr51, modify,   incident_owner, incident_management_system, problem_ticket, incident_record, 'problem_ticket:reopened').
process_step(imr52, approve,  problem_support_team, incident_management_system, problem_ticket, priority_level, 'problem_ticket:rejected_for_change_reopen').
process_step(imr52a, send,     problem_support_team, incident_management_system, problem_ticket, incident_owner, 'problem_ticket:rejected_for_change_reopen').
process_step(imr52b, receive,  incident_owner, incident_management_system, problem_ticket, problem_support_team, 'problem_ticket:received_after_change_reopen_rejection').
process_step(imr52c, review,   incident_owner, incident_management_system, problem_ticket, priority_level, 'problem_ticket:reviewed_after_change_reopen_rejection').
process_step(imr52d, approve,  problem_support_team, incident_management_system, problem_ticket, priority_level, 'problem_ticket:approved_for_change_reopen').
process_step(imr52e, generate, problem_support_team, incident_management_system, change_request, problem_ticket, 'change_request:regenerated_after_problem').
process_step(imr52f, send,     problem_support_team, incident_management_system, change_request, change_manager, 'change_request:sent_after_problem_reopen').
process_step(imr52g, receive,  change_manager, incident_management_system, change_request, problem_support_team, 'change_request:received_after_problem_reopen').
process_step(imr52h, review,   change_manager, incident_management_system, change_request, problem_ticket, 'change_request:reviewed_after_problem_reopen').
process_step(imr53, approve,  change_manager, incident_management_system, change_request, problem_ticket, 'change_request:rejected_for_resolution_update').
process_step(imr53a, send,     change_manager, incident_management_system, change_request, problem_support_team, 'change_request:rejected_for_resolution_update').
process_step(imr53b, receive,  problem_support_team, incident_management_system, change_request, change_manager, 'change_request:received_after_resolution_update_rejection').
process_step(imr53c, review,   problem_support_team, incident_management_system, change_request, problem_ticket, 'change_request:reviewed_after_resolution_update_rejection').
process_step(imr53d, send,     problem_support_team, incident_management_system, change_request, change_manager, 'change_request:resent_after_problem_rework').
process_step(imr53e, receive,  change_manager, incident_management_system, change_request, problem_support_team, 'change_request:received_after_problem_rework').
process_step(imr53f, approve,  change_manager, incident_management_system, change_request, problem_ticket, 'change_request:approved_for_resolution_update').
process_step(imr54, generate, change_manager, incident_management_system, resolution_plan, change_request, 'resolution_plan:updated_after_change').
process_step(imr55, send,     change_manager, incident_management_system, resolution_plan, service_owner, 'resolution_plan:sent_after_change_reopen').
process_step(imr55a, receive,  service_owner, incident_management_system, resolution_plan, change_manager, 'resolution_plan:received_after_change_reopen').
process_step(imr55b, approve,  service_owner, incident_management_system, resolution_plan, incident_owner, 'resolution_plan:approved_after_reopen').
process_step(imr55c, send,     service_owner, incident_management_system, resolution_plan, incident_owner, 'resolution_plan:sent_after_reopen').
process_step(imr55d, receive,  incident_owner, incident_management_system, resolution_plan, service_owner, 'resolution_plan:received_after_reopen').
process_step(imr56, generate, incident_owner, incident_management_system, status_update, resolution_plan, 'status_update:reissued').
process_step(imr57, send,     incident_owner, incident_management_system, status_update, client, 'status_update:resent').
process_step(imr58, receive,  client, client, status_update, incident_owner, 'status_update:received_after_reopen').
process_step(imr59, review,   client, client, status_update, resolution_plan, 'status_update:reviewed_after_reopen').
process_step(imr60, approve,  client, client, status_update, resolution_plan, 'status_update:approved').
process_step(imr61, generate, client, client, client_concurrence, status_update, 'client_concurrence:generated').
process_step(imr62, send,     client, client, client_concurrence, incident_owner, 'client_concurrence:sent').
process_step(imr63, receive,  incident_owner, incident_management_system, client_concurrence, client, 'client_concurrence:received').
process_step(imr64, modify,   incident_owner, incident_management_system, incident_record, client_concurrence, 'incident_record:closed').
process_step(imr65, generate,   incident_owner, incident_management_system, closed_incident_record, incident_record, 'closed_incident_record:recorded').  % Work 7 B2 T9: verb was record (a neutral verb cannot introduce closed_incident_record)
process_step(imr66, generate, incident_owner, incident_management_system, incident_metrics, closed_incident_record, 'incident_metrics:generated').
process_step(imr67, send,     incident_owner, incident_management_system, incident_metrics, report_writer, 'incident_metrics:sent').
process_step(imr68, receive,  report_writer, incident_management_system, incident_metrics, incident_owner, 'incident_metrics:received').
process_step(imr69, review,   report_writer, incident_management_system, incident_metrics, closed_incident_record, 'incident_metrics:reviewed').
process_step(imr70, generate, report_writer, incident_management_system, trend_report, incident_metrics, 'trend_report:generated').
process_step(imr71, generate, report_writer, incident_management_system, management_report, trend_report, 'management_report:generated').
process_step(imr72, send,     report_writer, incident_management_system, management_report, incident_management_coordinator, 'management_report:sent').
process_step(imr73, receive,  incident_management_coordinator, incident_management_system, management_report, report_writer, 'management_report:received').
process_step(imr74, review,   incident_management_coordinator, incident_management_system, management_report, trend_report, 'management_report:reviewed').

known_gap(major_incident_control, 'The model now includes repeated major-incident and restoration broadcasts to service ownership, operations, the direct client, and an affected-client group, but later passes should separate outage-wide recipient sets and restoration phases into exclusive variants.').

research_track(patterns, 'Incident management pressures the pattern registry around intake, review, assignment, problem routing, change approval, communication, and closure tracking.').
research_track(signatures, 'A complex service workflow with repeated send/receive, generate/review, and review/approve motifs should broaden the comparative basis for slot-flow signatures.').
research_track(engine_math, 'Incident ownership, escalation, concurrence, and reporting add a longer control chain that helps test how the workflow engine scales on operational processes.').

next_modeling_step(1, 'Split the major-incident communication slice into outage-wide versus restoration-phase broadcast variants with different recipient sets.').
next_modeling_step(2, 'Separate direct-client communication from affected-client-group communication so the broadcast layer can compare per-recipient motifs explicitly.').
next_modeling_step(3, 'Use the comparative meta-semantic layer to measure how the explicit gate-style fast outcomes and repeated broadcast motifs change the incident-management signature profile.').

% ---------------------------------------------------------------------------
% Branch structure declaration
% process_branch(BranchId, GateStepId, ArmLabels).
%   BranchId    — unique identifier for the exclusive-choice gate.
%   GateStepId  — the normalized_step that immediately precedes the branch.
%   ArmLabels   — the set of arm labels defined by branch_arm_steps/3.
% ---------------------------------------------------------------------------

process_branch(level1_fast_resolution_gate, im15h, [approved, rejected]).
process_branch(problem_reopen_gate,         im52,  [rejected, approved]).
process_branch(change_update_gate,          im53,  [rejected, approved]).

% ---------------------------------------------------------------------------
% Arm membership: branch_arm_steps(+BranchId, +ArmLabel, -StepIds)
% ---------------------------------------------------------------------------

branch_arm_steps(level1_fast_resolution_gate, approved,
                 [im15h1, im15h2, im15h3, im15h4, im15h5, im15h6]).
branch_arm_steps(level1_fast_resolution_gate, rejected,
                 [im15i, im15i1, im15j, im15k]).

branch_arm_steps(problem_reopen_gate, rejected,
                 [im52a, im52b, im52c]).
branch_arm_steps(problem_reopen_gate, approved,
                 [im52d, im52e, im52f, im52g, im52h]).

branch_arm_steps(change_update_gate, rejected,
                 [im53a, im53b, im53c, im53d, im53e]).
branch_arm_steps(change_update_gate, approved,
                 [im53f]).

% ---------------------------------------------------------------------------
% Main sequence — the backbone step IDs with branch(GateId) placeholders
% where exclusive_branch/2 terms will be emitted in normalized_actions/1.
% ---------------------------------------------------------------------------

main_sequence_ids([
    im1, im2, im3, im4, im5, im6, im7, im8, im9, im10,
    im11, im12, im13, im14, im15, im15a, im15b, im15c, im15d, im15e,
    im15f, im15g, im15h,
    branch(level1_fast_resolution_gate),
    im16, im17, im18, im19, im20, im21, im22, im23,
    im23a, im23b, im23c, im23d, im23e, im23f, im23g, im23h, im23i, im23j,
    im23k, im23l, im23m, im23n, im23o, im23p, im23q, im23r, im23s,
    im24, im25, im26, im27, im28, im29, im30, im31, im32, im33, im34,
    im35, im36, im37, im38, im39, im40, im41, im42, im43, im44, im45,
    im46, im47, im48, im49, im50, im50a, im50b, im51, im52,
    branch(problem_reopen_gate),
    im53,
    branch(change_update_gate),
    im54, im55, im55a, im55b, im55c, im55d,
    im56, im57, im58, im59, im60, im61, im62, im63, im64, im65,
    im66, im67, im68, im69, im70, im71, im72, im73, im74
]).

%! normalized_actions(-Actions:list) is det.
%  Returns the structured action list for the incident management model.
%  The list contains action/7 terms for linear steps and exclusive_branch/2
%  terms at the three gate points, making exclusivity structural.
normalized_actions(Actions) :-
    main_sequence_ids(Ids),
    maplist(expand_sequence_id, Ids, Actions).

%! expand_sequence_id(+Id, -Item) is det.
%  Expands a main-sequence ID into either an action/7 or an exclusive_branch/2.
expand_sequence_id(branch(GateId), exclusive_branch(GateId, Arms)) :-
    !,
    process_branch(GateId, _, ArmLabels),
    findall(arm(Label, ArmActions),
            ( member(Label, ArmLabels),
              branch_arm_steps(GateId, Label, StepIds),
              maplist(step_id_to_action, StepIds, ArmActions)
            ),
            Arms).
expand_sequence_id(Id, action(Id, Pat, A, T, O, Aux, R)) :-
    normalized_step(Id, Pat, A, T, O, Aux, R).

step_id_to_action(Id, action(Id, Pat, A, T, O, Aux, R)) :-
    normalized_step(Id, Pat, A, T, O, Aux, R).

normalized_step(im1,  generate, level1_consultant, incident_management_system, client_contact, client, 'client_contact:generated').
normalized_step(im2,  send,     level1_consultant, incident_management_system, client_contact, client, 'client_contact:acknowledged').
normalized_step(im3,  receive,  client, client, client_contact, level1_consultant, 'client_contact:received').
normalized_step(im4,  generate, level1_consultant, incident_management_system, incident_record, client_contact, 'incident_record:generated').
normalized_step(im5,  send,     level1_consultant, incident_management_system, incident_record, incident_management_system, 'incident_record:sent').
normalized_step(im6,  receive,  incident_management_system, incident_management_system, incident_record, level1_consultant, 'incident_record:received').
normalized_step(im7,  generate, incident_management_system, incident_management_system, client_history, incident_record, 'client_history:generated').
normalized_step(im8,  send,     incident_management_system, incident_management_system, client_history, level1_consultant, 'client_history:sent').
normalized_step(im9,  receive,  level1_consultant, incident_management_system, client_history, incident_management_system, 'client_history:received').
normalized_step(im10, generate, level1_consultant, incident_management_system, client_profile, incident_record, 'client_profile:generated').
normalized_step(im11, review,   level1_consultant, incident_management_system, client_profile, client_history, 'client_profile:reviewed').
normalized_step(im12, generate, level1_consultant, incident_management_system, incident_profile, incident_record, 'incident_profile:generated').
normalized_step(im13, review,   level1_consultant, incident_management_system, incident_profile, client_profile, 'incident_profile:reviewed').
normalized_step(im14, generate, level1_consultant, incident_management_system, severity_level, incident_profile, 'severity_level:generated').
normalized_step(im15, generate, level1_consultant, incident_management_system, priority_level, severity_level, 'priority_level:generated').
normalized_step(im15a, review,   level1_consultant, incident_management_system, incident_record, incident_profile, 'incident_record:reviewed_for_fast_resolution').
normalized_step(im15b, generate, level1_consultant, incident_management_system, resolution_notice, incident_record, 'resolution_notice:generated_by_level1').
normalized_step(im15c, send,     level1_consultant, incident_management_system, resolution_notice, client, 'resolution_notice:sent_by_level1').
normalized_step(im15d, receive,  client, client, resolution_notice, level1_consultant, 'resolution_notice:received_from_level1').
normalized_step(im15e, generate, level1_consultant, incident_management_system, status_update, resolution_notice, 'status_update:generated_by_level1').
normalized_step(im15f, send,     level1_consultant, incident_management_system, status_update, client, 'status_update:sent_by_level1').
normalized_step(im15g, receive,  client, client, status_update, level1_consultant, 'status_update:received_from_level1').
normalized_step(im15h, review,   client, client, status_update, resolution_notice, 'status_update:reviewed_for_fast_resolution').
normalized_step(im15h1, approve,  client, client, status_update, resolution_notice, 'status_update:approved_fast_resolution').
normalized_step(im15h2, generate, client, client, client_concurrence, status_update, 'client_concurrence:generated_for_fast_resolution').
normalized_step(im15h3, send,     client, client, client_concurrence, level1_consultant, 'client_concurrence:sent_to_level1').
normalized_step(im15h4, receive,  level1_consultant, incident_management_system, client_concurrence, client, 'client_concurrence:received_by_level1').
normalized_step(im15h5, generate, level1_consultant, incident_management_system, fast_resolution_record, client_concurrence, 'fast_resolution_record:recorded').
normalized_step(im15h6, modify,   level1_consultant, incident_management_system, incident_record, fast_resolution_record, 'incident_record:closed_by_level1').
normalized_step(im15i, approve,  client, client, status_update, resolution_notice, 'status_update:rejected_fast_resolution').
normalized_step(im15i1, send,     client, client, status_update, level1_consultant, 'status_update:sent_after_fast_rejection').
normalized_step(im15j, receive,  level1_consultant, incident_management_system, status_update, client, 'status_update:received_after_fast_rejection').
normalized_step(im15k, review,   level1_consultant, incident_management_system, status_update, incident_record, 'status_update:reviewed_after_fast_rejection').
normalized_step(im16, send,     level1_consultant, incident_management_system, incident_record, incident_owner, 'incident_record:assigned').
normalized_step(im17, receive,  incident_owner, incident_management_system, incident_record, level1_consultant, 'incident_record:received').
normalized_step(im18, send,     incident_owner, incident_management_system, incident_record, diagnostic_tool, 'incident_record:sent_for_diagnostics').
normalized_step(im19, receive,  diagnostic_tool, diagnostic_tool, incident_record, incident_owner, 'incident_record:received_for_diagnostics').
normalized_step(im20, generate, diagnostic_tool, diagnostic_tool, diagnostic_information, incident_record, 'diagnostic_information:generated').
normalized_step(im21, send,     diagnostic_tool, diagnostic_tool, diagnostic_information, incident_owner, 'diagnostic_information:sent').
normalized_step(im22, receive,  incident_owner, diagnostic_tool, diagnostic_information, diagnostic_tool, 'diagnostic_information:received').
normalized_step(im23, review,   incident_owner, incident_management_system, diagnostic_information, incident_record, 'diagnostic_information:reviewed').
normalized_step(im23a, generate, incident_owner, incident_management_system, major_incident_notice, incident_record, 'major_incident_notice:generated').
normalized_step(im23b, send,     incident_owner, incident_management_system, major_incident_notice, incident_management_coordinator, 'major_incident_notice:sent').
normalized_step(im23c, receive,  incident_management_coordinator, incident_management_system, major_incident_notice, incident_owner, 'major_incident_notice:received').
normalized_step(im23d, send,     incident_management_coordinator, incident_management_system, major_incident_notice, service_owner, 'major_incident_notice:sent_to_service_owner').
normalized_step(im23e, receive,  service_owner, incident_management_system, major_incident_notice, incident_management_coordinator, 'major_incident_notice:received_by_service_owner').
normalized_step(im23f, send,     incident_management_coordinator, incident_management_system, major_incident_notice, client, 'major_incident_notice:sent_to_client').
normalized_step(im23g, receive,  client, client, major_incident_notice, incident_management_coordinator, 'major_incident_notice:received_by_client').
normalized_step(im23h, generate, incident_management_coordinator, incident_management_system, status_update, major_incident_notice, 'status_update:generated_for_major_incident').
normalized_step(im23i, send,     incident_management_coordinator, incident_management_system, status_update, client, 'status_update:sent_for_major_incident').
normalized_step(im23j, receive,  client, client, status_update, incident_management_coordinator, 'status_update:received_for_major_incident').
normalized_step(im23k, send,     incident_management_coordinator, incident_management_system, major_incident_notice, affected_client_group, 'major_incident_notice:sent_to_client_group').
normalized_step(im23l, receive,  affected_client_group, incident_management_system, major_incident_notice, incident_management_coordinator, 'major_incident_notice:received_by_client_group').
normalized_step(im23m, send,     incident_management_coordinator, incident_management_system, major_incident_notice, operations_team, 'major_incident_notice:sent_to_operations').
normalized_step(im23n, receive,  operations_team, incident_management_system, major_incident_notice, incident_management_coordinator, 'major_incident_notice:received_by_operations').
normalized_step(im23o, generate, incident_management_coordinator, incident_management_system, service_restoration_notice, major_incident_notice, 'service_restoration_notice:generated').
normalized_step(im23p, send,     incident_management_coordinator, incident_management_system, service_restoration_notice, client, 'service_restoration_notice:sent_to_client').
normalized_step(im23q, receive,  client, client, service_restoration_notice, incident_management_coordinator, 'service_restoration_notice:received_by_client').
normalized_step(im23r, send,     incident_management_coordinator, incident_management_system, service_restoration_notice, affected_client_group, 'service_restoration_notice:sent_to_client_group').
normalized_step(im23s, receive,  affected_client_group, incident_management_system, service_restoration_notice, incident_management_coordinator, 'service_restoration_notice:received_by_client_group').
normalized_step(im24, generate, incident_owner, incident_management_system, problem_ticket, incident_record, 'problem_ticket:generated').
normalized_step(im25, send,     incident_owner, incident_management_system, problem_ticket, problem_support_team, 'problem_ticket:sent').
normalized_step(im26, receive,  problem_support_team, incident_management_system, problem_ticket, incident_owner, 'problem_ticket:received').
normalized_step(im27, review,   problem_support_team, incident_management_system, problem_ticket, diagnostic_information, 'problem_ticket:reviewed').
normalized_step(im28, generate, problem_support_team, incident_management_system, change_request, problem_ticket, 'change_request:generated').
normalized_step(im29, send,     problem_support_team, incident_management_system, change_request, change_manager, 'change_request:sent').
normalized_step(im30, receive,  change_manager, incident_management_system, change_request, problem_support_team, 'change_request:received').
normalized_step(im31, review,   change_manager, incident_management_system, change_request, problem_ticket, 'change_request:reviewed').
normalized_step(im32, generate, change_manager, incident_management_system, resolution_plan, change_request, 'resolution_plan:generated').
normalized_step(im33, send,     change_manager, incident_management_system, resolution_plan, service_owner, 'resolution_plan:sent').
normalized_step(im34, receive,  service_owner, incident_management_system, resolution_plan, change_manager, 'resolution_plan:received').
normalized_step(im35, approve,  service_owner, incident_management_system, resolution_plan, incident_owner, 'resolution_plan:approved').
normalized_step(im36, send,     service_owner, incident_management_system, resolution_plan, incident_owner, 'resolution_plan:sent').
normalized_step(im37, receive,  incident_owner, incident_management_system, resolution_plan, service_owner, 'resolution_plan:received').
normalized_step(im38, generate, incident_owner, incident_management_system, resolution_notice, resolution_plan, 'resolution_notice:generated').
normalized_step(im39, send,     incident_owner, incident_management_system, resolution_notice, client, 'resolution_notice:sent').
normalized_step(im40, receive,  client, client, resolution_notice, incident_owner, 'resolution_notice:received').
normalized_step(im41, generate, incident_owner, incident_management_system, status_update, resolution_notice, 'status_update:generated').
normalized_step(im42, send,     incident_owner, incident_management_system, status_update, client, 'status_update:sent').
normalized_step(im43, receive,  client, client, status_update, incident_owner, 'status_update:received').
normalized_step(im44, review,   client, client, status_update, resolution_notice, 'status_update:reviewed').
normalized_step(im45, notify,   client, client, status_update, incident_owner, 'status_update:rejected').
normalized_step(im46, receive,  incident_owner, incident_management_system, status_update, client, 'status_update:received_after_rejection').
normalized_step(im47, review,   incident_owner, incident_management_system, status_update, incident_record, 'status_update:reviewed_after_rejection').
normalized_step(im48, request,  incident_owner, incident_management_system, problem_ticket, problem_support_team, 'problem_ticket:rework_requested').
normalized_step(im49, receive,  problem_support_team, incident_management_system, problem_ticket, incident_owner, 'problem_ticket:rework_requested').
normalized_step(im50, generate, incident_owner, incident_management_system, priority_level, incident_record, 'priority_level:increased').
normalized_step(im50a, send,     incident_owner, incident_management_system, priority_level, problem_support_team, 'priority_level:sent_for_reopen').
normalized_step(im50b, receive,  problem_support_team, incident_management_system, priority_level, incident_owner, 'priority_level:received_for_reopen').
normalized_step(im51, modify,   incident_owner, incident_management_system, problem_ticket, incident_record, 'problem_ticket:reopened').
normalized_step(im52, approve,  problem_support_team, incident_management_system, problem_ticket, priority_level, 'problem_ticket:rejected_for_change_reopen').
normalized_step(im52a, send,     problem_support_team, incident_management_system, problem_ticket, incident_owner, 'problem_ticket:rejected_for_change_reopen').
normalized_step(im52b, receive,  incident_owner, incident_management_system, problem_ticket, problem_support_team, 'problem_ticket:received_after_change_reopen_rejection').
normalized_step(im52c, review,   incident_owner, incident_management_system, problem_ticket, priority_level, 'problem_ticket:reviewed_after_change_reopen_rejection').
normalized_step(im52d, approve,  problem_support_team, incident_management_system, problem_ticket, priority_level, 'problem_ticket:approved_for_change_reopen').
normalized_step(im52e, generate, problem_support_team, incident_management_system, change_request, problem_ticket, 'change_request:regenerated_after_problem').
normalized_step(im52f, send,     problem_support_team, incident_management_system, change_request, change_manager, 'change_request:sent_after_problem_reopen').
normalized_step(im52g, receive,  change_manager, incident_management_system, change_request, problem_support_team, 'change_request:received_after_problem_reopen').
normalized_step(im52h, review,   change_manager, incident_management_system, change_request, problem_ticket, 'change_request:reviewed_after_problem_reopen').
normalized_step(im53, approve,  change_manager, incident_management_system, change_request, problem_ticket, 'change_request:rejected_for_resolution_update').
normalized_step(im53a, send,     change_manager, incident_management_system, change_request, problem_support_team, 'change_request:rejected_for_resolution_update').
normalized_step(im53b, receive,  problem_support_team, incident_management_system, change_request, change_manager, 'change_request:received_after_resolution_update_rejection').
normalized_step(im53c, review,   problem_support_team, incident_management_system, change_request, problem_ticket, 'change_request:reviewed_after_resolution_update_rejection').
normalized_step(im53d, send,     problem_support_team, incident_management_system, change_request, change_manager, 'change_request:resent_after_problem_rework').
normalized_step(im53e, receive,  change_manager, incident_management_system, change_request, problem_support_team, 'change_request:received_after_problem_rework').
normalized_step(im53f, approve,  change_manager, incident_management_system, change_request, problem_ticket, 'change_request:approved_for_resolution_update').
normalized_step(im54, generate, change_manager, incident_management_system, resolution_plan, change_request, 'resolution_plan:updated_after_change').
normalized_step(im55, send,     change_manager, incident_management_system, resolution_plan, service_owner, 'resolution_plan:sent_after_change_reopen').
normalized_step(im55a, receive,  service_owner, incident_management_system, resolution_plan, change_manager, 'resolution_plan:received_after_change_reopen').
normalized_step(im55b, approve,  service_owner, incident_management_system, resolution_plan, incident_owner, 'resolution_plan:approved_after_reopen').
normalized_step(im55c, send,     service_owner, incident_management_system, resolution_plan, incident_owner, 'resolution_plan:sent_after_reopen').
normalized_step(im55d, receive,  incident_owner, incident_management_system, resolution_plan, service_owner, 'resolution_plan:received_after_reopen').
normalized_step(im56, generate, incident_owner, incident_management_system, status_update, resolution_plan, 'status_update:reissued').
normalized_step(im57, send,     incident_owner, incident_management_system, status_update, client, 'status_update:resent').
normalized_step(im58, receive,  client, client, status_update, incident_owner, 'status_update:received_after_reopen').
normalized_step(im59, review,   client, client, status_update, resolution_plan, 'status_update:reviewed_after_reopen').
normalized_step(im60, approve,  client, client, status_update, resolution_plan, 'status_update:approved').
normalized_step(im61, generate, client, client, client_concurrence, status_update, 'client_concurrence:generated').
normalized_step(im62, send,     client, client, client_concurrence, incident_owner, 'client_concurrence:sent').
normalized_step(im63, receive,  incident_owner, incident_management_system, client_concurrence, client, 'client_concurrence:received').
normalized_step(im64, modify,   incident_owner, incident_management_system, incident_record, client_concurrence, 'incident_record:closed').
normalized_step(im65, generate,   incident_owner, incident_management_system, closed_incident_record, incident_record, 'closed_incident_record:recorded').  % Work 7 B2 T9: verb was record (a neutral verb cannot introduce closed_incident_record)
normalized_step(im66, generate, incident_owner, incident_management_system, incident_metrics, closed_incident_record, 'incident_metrics:generated').
normalized_step(im67, send,     incident_owner, incident_management_system, incident_metrics, report_writer, 'incident_metrics:sent').
normalized_step(im68, receive,  report_writer, incident_management_system, incident_metrics, incident_owner, 'incident_metrics:received').
normalized_step(im69, review,   report_writer, incident_management_system, incident_metrics, closed_incident_record, 'incident_metrics:reviewed').
normalized_step(im70, generate, report_writer, incident_management_system, trend_report, incident_metrics, 'trend_report:generated').
normalized_step(im71, generate, report_writer, incident_management_system, management_report, trend_report, 'management_report:generated').
normalized_step(im72, send,     report_writer, incident_management_system, management_report, incident_management_coordinator, 'management_report:sent').
normalized_step(im73, receive,  incident_management_coordinator, incident_management_system, management_report, report_writer, 'management_report:received').
normalized_step(im74, review,   incident_management_coordinator, incident_management_system, management_report, trend_report, 'management_report:reviewed').

run_incident_management_research_analysis :-
    normalized_actions(StructuredActions),
    flatten_process_actions(StructuredActions, FlatActions),
    repair_process(FlatActions, Repaired),
    writeln('Incident management research model — normalized executable sequence'),
    print_numbered_process(FlatActions, 1),
    nl,
    writeln('Incident management research model — repaired sequence'),
    print_numbered_process(Repaired, 1).

run_incident_management_research_session :-
    session_open(incident_management, Session),
    normalized_actions(StructuredActions),
    flatten_process_actions(StructuredActions, InputActions),
    repair_process(InputActions, CorrectedActions),
    findall(A, member(action(_, _, A, _, _, _, _), CorrectedActions), RawActors),
    sort(RawActors, Actors),
    findall(O, member(action(_, _, _, _, O, _, _), CorrectedActions), RawObjects),
    sort(RawObjects, Objects),
    session_log(Session, actors, Actors),
    session_log(Session, objects, Objects),
    findall(entity(E, Class), process_entity(E, Class), Ontology),
    session_log(Session, ontology_entities, Ontology),
    session_log(Session, actions('INCIDENT MANAGEMENT INPUT'), InputActions),
    session_log(Session, actions('INCIDENT MANAGEMENT CORRECTED'), CorrectedActions),
    findall(action(Id, Pat, Act, Tool, Obj, Aux, Res),
            ( member(action(Id, Pat, Act, Tool, Obj, Aux, Res), CorrectedActions),
              \+ member(action(Id, Pat, Act, Tool, Obj, Aux, Res), InputActions)
            ),
            DeltaActions),
    session_log(Session, actions('INCIDENT MANAGEMENT DELTA'), DeltaActions),
    length(InputActions, OriginalCount),
    length(CorrectedActions, CorrectedCount),
    AddedCount is CorrectedCount - OriginalCount,
    session_log(Session, repair_summary, summary(OriginalCount, CorrectedCount, AddedCount)),
    create_session_graph(Session, incident_management, InputActions, input),
    create_session_graph(Session, incident_management, CorrectedActions, corrected),
    ( DeltaActions \= [] ->
        create_session_graph(Session, incident_management, DeltaActions, delta)
    ;   session_log(Session, note, 'No inferred bridges were added for the normalized incident management research process.')
    ),
    session_base_name(Session, BaseName),
    atomic_list_concat([BaseName, '-', slotflow], SlotflowStem),
    session_artifact_path(Session, SlotflowStem, dot, SlotflowDot),
    generate_slotflow_dot(incident_management, CorrectedActions, SlotflowDot),
    session_dot_to_png(Session, SlotflowDot, slotflow, _),
    session_close(Session).
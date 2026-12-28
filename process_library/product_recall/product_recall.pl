:- module(process_library_product_recall, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    process_branch/3,
    normalized_step/7,
    normalized_actions/1,
    research_track/2,
    next_modeling_step/2,
    run_product_recall_research_analysis/0,
    run_product_recall_research_session/0
]).
:- use_module('../../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, product_recall).
process_metadata(session, product_recall_research).
process_metadata(title, 'Product safety recall research model').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model a product safety recall workflow with defect detection, legal review, recall decision gate, multi-party broadcast notification, execution, and restoration broadcast.').

% ---------------------------------------------------------------------------
% Entity ontology
% ---------------------------------------------------------------------------

process_entity(quality_team,                organization).
process_entity(recall_coordinator,          individual_person).
process_entity(legal_team,                  organization).
process_entity(regulatory_body,             organization).
process_entity(distributor,                 organization).
process_entity(retailer,                    organization).
process_entity(consumer,                    individual_person).
process_entity(public_communications_team,  organization).
process_entity(recall_management_system,    system_component).
% Work 7 B2 (2026-11-11): entities used in the step slots with no declared class
process_entity(clearance_certificate, artifact).
process_entity(consumer_alert, artifact).
process_entity(defect_report, artifact).
process_entity(distributor_notice, artifact).
process_entity(management_report, artifact).
process_entity(product_batch, artifact).
process_entity(recall_assessment, artifact).
process_entity(recall_completion_report, artifact).
process_entity(recall_decision, artifact).
process_entity(recall_notice, artifact).
process_entity(regulatory_notification, artifact).
process_entity(rejection_notice, artifact).   % Work 7 O-1 T6: used only on the declined arm (pr13r-pr15r), never declared
process_entity(restoration_notice, artifact).
process_entity(retailer_notice, artifact).
process_entity(return_instructions, artifact).
process_entity(return_shipment, artifact).

process_entity_context(defect_report,             artifact).
process_entity_context(recall_assessment,          artifact).
process_entity_context(recall_decision,            artifact).
process_entity_context(rejection_notice,           artifact).
process_entity_context(recall_notice,              artifact).
process_entity_context(regulatory_notification,    artifact).
process_entity_context(distributor_notice,         artifact).
process_entity_context(retailer_notice,            artifact).
process_entity_context(consumer_alert,             artifact).
process_entity_context(return_instructions,        artifact).
process_entity_context(return_shipment,            artifact).
process_entity_context(recall_completion_report,   artifact).
process_entity_context(clearance_certificate,      artifact).
process_entity_context(restoration_notice,         artifact).
process_entity_context(management_report,          artifact).

process_entity_context(defect_report,              informational).
process_entity_context(recall_assessment,          informational).
process_entity_context(recall_decision,            informational).
process_entity_context(rejection_notice,           informational).
process_entity_context(recall_notice,              informational).
process_entity_context(regulatory_notification,    informational).
process_entity_context(distributor_notice,         informational).
process_entity_context(retailer_notice,            informational).
process_entity_context(consumer_alert,             informational).
process_entity_context(return_instructions,        informational).
process_entity_context(return_shipment,            informational).
process_entity_context(recall_completion_report,   informational).
process_entity_context(clearance_certificate,      informational).
process_entity_context(restoration_notice,         informational).
process_entity_context(management_report,          informational).

% ---------------------------------------------------------------------------
% Branch structure declaration
% ---------------------------------------------------------------------------

process_branch(recall_decision_gate, pr11, [approved, rejected]).

branch_arm_steps(recall_decision_gate, rejected,
    [pr12r, pr13r, pr14r, pr15r]).
branch_arm_steps(recall_decision_gate, approved,
    [pr12a]).

% ---------------------------------------------------------------------------
% Normalized step facts
% ---------------------------------------------------------------------------

% --- Defect detection and intake ---
normalized_step(pr1,  generate, quality_team, recall_management_system, defect_report, product_batch, 'defect_report:generated').
normalized_step(pr2,  send,     quality_team, recall_management_system, defect_report, recall_coordinator, 'defect_report:sent').
normalized_step(pr3,  receive,  recall_coordinator, recall_management_system, defect_report, quality_team, 'defect_report:received').
normalized_step(pr4,  review,   recall_coordinator, recall_management_system, defect_report, defect_report, 'defect_report:reviewed').

% --- Legal assessment ---
normalized_step(pr5,  generate, recall_coordinator, recall_management_system, recall_assessment, defect_report, 'recall_assessment:generated').
normalized_step(pr6,  send,     recall_coordinator, recall_management_system, recall_assessment, legal_team, 'recall_assessment:sent').
normalized_step(pr7,  receive,  legal_team, recall_management_system, recall_assessment, recall_coordinator, 'recall_assessment:received').
normalized_step(pr8,  review,   legal_team, recall_management_system, recall_assessment, defect_report, 'recall_assessment:reviewed').
normalized_step(pr9,  generate, legal_team, recall_management_system, recall_decision, recall_assessment, 'recall_decision:generated').
normalized_step(pr10, send,     legal_team, recall_management_system, recall_decision, recall_coordinator, 'recall_decision:sent').
normalized_step(pr11, receive,  recall_coordinator, recall_management_system, recall_decision, legal_team, 'recall_decision:received').

% --- Recall decision gate: rejected arm ---
normalized_step(pr12r, approve,   recall_coordinator, recall_management_system, recall_decision, legal_team, 'recall_decision:rejected').
normalized_step(pr13r, generate,  recall_coordinator, recall_management_system, rejection_notice, recall_decision, 'rejection_notice:generated').
normalized_step(pr14r, send,      recall_coordinator, recall_management_system, rejection_notice, quality_team, 'rejection_notice:sent').
normalized_step(pr15r, receive,   quality_team, recall_management_system, rejection_notice, recall_coordinator, 'rejection_notice:received').

% --- Recall decision gate: approved arm ---
normalized_step(pr12a, approve,   recall_coordinator, recall_management_system, recall_decision, legal_team, 'recall_decision:approved').

% --- Recall notice generation (main sequence after gate) ---
normalized_step(pr13, generate, recall_coordinator, recall_management_system, recall_notice, recall_decision, 'recall_notice:generated').

% --- Broadcast: regulatory body notification ---
normalized_step(pr14, generate, recall_coordinator, recall_management_system, regulatory_notification, recall_notice, 'regulatory_notification:generated').
normalized_step(pr15, send,     recall_coordinator, recall_management_system, regulatory_notification, regulatory_body, 'regulatory_notification:sent').
normalized_step(pr16, receive,  regulatory_body, recall_management_system, regulatory_notification, recall_coordinator, 'regulatory_notification:received_by_regulator').
normalized_step(pr17, generate, regulatory_body, recall_management_system, regulatory_notification, recall_notice, 'regulatory_notification:acknowledgement_generated').
normalized_step(pr18, send,     regulatory_body, recall_management_system, regulatory_notification, recall_coordinator, 'regulatory_notification:acknowledgement_sent').
normalized_step(pr19, receive,  recall_coordinator, recall_management_system, regulatory_notification, regulatory_body, 'regulatory_notification:acknowledgement_received').

% --- Broadcast: distributor notification ---
normalized_step(pr20, generate, recall_coordinator, recall_management_system, distributor_notice, recall_notice, 'distributor_notice:generated').
normalized_step(pr21, send,     recall_coordinator, recall_management_system, distributor_notice, distributor, 'distributor_notice:sent').
normalized_step(pr22, receive,  distributor, recall_management_system, distributor_notice, recall_coordinator, 'distributor_notice:received').

% --- Broadcast: retailer notification ---
normalized_step(pr23, generate, recall_coordinator, recall_management_system, retailer_notice, recall_notice, 'retailer_notice:generated').
normalized_step(pr24, send,     recall_coordinator, recall_management_system, retailer_notice, retailer, 'retailer_notice:sent').
normalized_step(pr25, receive,  retailer, recall_management_system, retailer_notice, recall_coordinator, 'retailer_notice:received').

% --- Broadcast: consumer alert (via public communications) ---
normalized_step(pr26, generate, public_communications_team, recall_management_system, consumer_alert, recall_notice, 'consumer_alert:generated').
normalized_step(pr27, send,     public_communications_team, recall_management_system, consumer_alert, consumer, 'consumer_alert:sent').
normalized_step(pr28, receive,  consumer, recall_management_system, consumer_alert, public_communications_team, 'consumer_alert:received').

% --- Return instructions broadcast ---
normalized_step(pr29, generate, recall_coordinator, recall_management_system, return_instructions, recall_notice, 'return_instructions:generated').
normalized_step(pr30, send,     recall_coordinator, recall_management_system, return_instructions, distributor, 'return_instructions:sent_to_distributor').
normalized_step(pr31, receive,  distributor, recall_management_system, return_instructions, recall_coordinator, 'return_instructions:received_by_distributor').
normalized_step(pr32, send,     recall_coordinator, recall_management_system, return_instructions, retailer, 'return_instructions:sent_to_retailer').
normalized_step(pr33, receive,  retailer, recall_management_system, return_instructions, recall_coordinator, 'return_instructions:received_by_retailer').

% --- Return execution and verification ---
normalized_step(pr34, generate, distributor, recall_management_system, return_shipment, return_instructions, 'return_shipment:generated').
normalized_step(pr35, send,     distributor, recall_management_system, return_shipment, recall_coordinator, 'return_shipment:sent').
normalized_step(pr36, receive,  recall_coordinator, recall_management_system, return_shipment, distributor, 'return_shipment:received').
normalized_step(pr37, review,   recall_coordinator, recall_management_system, return_shipment, return_instructions, 'return_shipment:reviewed').

% --- Clearance and completion ---
normalized_step(pr38, generate, quality_team, recall_management_system, clearance_certificate, return_shipment, 'clearance_certificate:generated').
normalized_step(pr39, send,     quality_team, recall_management_system, clearance_certificate, recall_coordinator, 'clearance_certificate:sent').
normalized_step(pr40, receive,  recall_coordinator, recall_management_system, clearance_certificate, quality_team, 'clearance_certificate:received').
normalized_step(pr41, generate, recall_coordinator, recall_management_system, recall_completion_report, clearance_certificate, 'recall_completion_report:generated').

% --- Restoration broadcast: regulatory body ---
normalized_step(pr42, generate, recall_coordinator, recall_management_system, restoration_notice, recall_completion_report, 'restoration_notice:generated').
normalized_step(pr43, send,     recall_coordinator, recall_management_system, restoration_notice, regulatory_body, 'restoration_notice:sent_to_regulator').
normalized_step(pr44, receive,  regulatory_body, recall_management_system, restoration_notice, recall_coordinator, 'restoration_notice:received_by_regulator').

% --- Restoration broadcast: distributor ---
normalized_step(pr45, send,     recall_coordinator, recall_management_system, restoration_notice, distributor, 'restoration_notice:sent_to_distributor').
normalized_step(pr46, receive,  distributor, recall_management_system, restoration_notice, recall_coordinator, 'restoration_notice:received_by_distributor').

% --- Restoration broadcast: retailer ---
normalized_step(pr47, send,     recall_coordinator, recall_management_system, restoration_notice, retailer, 'restoration_notice:sent_to_retailer').
normalized_step(pr48, receive,  retailer, recall_management_system, restoration_notice, recall_coordinator, 'restoration_notice:received_by_retailer').

% --- Restoration broadcast: consumer (via public_communications_team) ---
normalized_step(pr48b, send,     recall_coordinator, recall_management_system, restoration_notice, public_communications_team, 'restoration_notice:sent_to_public_comms').
normalized_step(pr48c, receive,  public_communications_team, recall_management_system, restoration_notice, recall_coordinator, 'restoration_notice:received_by_public_comms').
normalized_step(pr49, send,     public_communications_team, recall_management_system, restoration_notice, consumer, 'restoration_notice:sent_to_consumer').
normalized_step(pr50, receive,  consumer, recall_management_system, restoration_notice, public_communications_team, 'restoration_notice:received_by_consumer').

% --- Final reporting ---
normalized_step(pr51, generate, recall_coordinator, recall_management_system, management_report, restoration_notice, 'management_report:generated').
normalized_step(pr52, send,     recall_coordinator, recall_management_system, management_report, legal_team, 'management_report:sent_to_legal').
normalized_step(pr53, receive,  legal_team, recall_management_system, management_report, recall_coordinator, 'management_report:received_by_legal').
normalized_step(pr54, review,   legal_team, recall_management_system, management_report, recall_completion_report, 'management_report:reviewed').

% ---------------------------------------------------------------------------
% Structured normalized actions
% ---------------------------------------------------------------------------

main_sequence_ids([
    pr1, pr2, pr3, pr4, pr5, pr6, pr7, pr8, pr9, pr10, pr11,
    branch(recall_decision_gate),
    pr13, pr14, pr15, pr16, pr17, pr18, pr19,
    pr20, pr21, pr22, pr23, pr24, pr25,
    pr26, pr27, pr28,
    pr29, pr30, pr31, pr32, pr33,
    pr34, pr35, pr36, pr37,
    pr38, pr39, pr40, pr41,
    pr42, pr43, pr44, pr45, pr46, pr47, pr48, pr48b, pr48c, pr49, pr50,
    pr51, pr52, pr53, pr54
]).

normalized_actions(Actions) :-
    main_sequence_ids(Ids),
    maplist(expand_sequence_id, Ids, Actions).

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

% ---------------------------------------------------------------------------
% Research metadata
% ---------------------------------------------------------------------------

research_track(patterns, 'Product recall pressures the pattern registry around defect intake, legal review, approval gating, multi-party broadcast notification, return coordination, and restoration.').
research_track(signatures, 'The multi-recipient broadcast fan-out (regulator, distributor, retailer, consumer) with generate-send-receive triples provides a strong second benchmark for broadcast signature frequency comparison.').
research_track(engine_math, 'The recall workflow provides a second broadcast-heavy domain outside incident management, enabling cross-domain comparison of send-receive, generate-send, and receive-generate motif frequencies.').

next_modeling_step(1, 'Add explicit partial-recall variant: some distributor / retailer batches are cleared while others are still under review.').
next_modeling_step(2, 'Model consumer return tracking as a separate sub-process with per-unit confirmation receipts.').
next_modeling_step(3, 'Compare broadcast motif frequencies between product_recall and incident_management using the meta-semantic layer.').

% ---------------------------------------------------------------------------
% Research session runners
% ---------------------------------------------------------------------------

run_product_recall_research_analysis :-
    normalized_actions(StructuredActions),
    flatten_process_actions(StructuredActions, FlatActions),
    repair_process(FlatActions, Repaired),
    writeln('Product recall research model — normalized executable sequence'),
    print_numbered_process(FlatActions, 1),
    nl,
    writeln('Product recall research model — repaired sequence'),
    print_numbered_process(Repaired, 1).

run_product_recall_research_session :-
    session_open(product_recall, Session),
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
    session_log(Session, actions('PRODUCT RECALL INPUT'), InputActions),
    session_log(Session, actions('PRODUCT RECALL CORRECTED'), CorrectedActions),
    findall(action(Id, Pat, Act, Tool, Obj, Aux, Res),
            ( member(action(Id, Pat, Act, Tool, Obj, Aux, Res), CorrectedActions),
              \+ member(action(Id, Pat, Act, Tool, Obj, Aux, Res), InputActions)
            ),
            DeltaActions),
    session_log(Session, actions('PRODUCT RECALL DELTA'), DeltaActions),
    length(InputActions, OriginalCount),
    length(CorrectedActions, CorrectedCount),
    AddedCount is CorrectedCount - OriginalCount,
    session_log(Session, repair_summary, summary(OriginalCount, CorrectedCount, AddedCount)),
    create_session_graph(Session, product_recall, InputActions, input),
    create_session_graph(Session, product_recall, CorrectedActions, corrected),
    ( DeltaActions \= [] ->
        create_session_graph(Session, product_recall, DeltaActions, delta)
    ;   session_log(Session, note, 'No inferred bridges were added for the normalized product recall research process.')
    ),
    session_base_name(Session, BaseName),
    atomic_list_concat([BaseName, '-', slotflow], SlotflowStem),
    session_artifact_path(Session, SlotflowStem, dot, SlotflowDot),
    generate_slotflow_dot(product_recall, CorrectedActions, SlotflowDot),
    session_dot_to_png(Session, SlotflowDot, slotflow, _),
    session_close(Session).

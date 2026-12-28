% clinical_trials.pl
%
% Discovery Phase — D5: a phased, gated drug clinical-trial workflow encoded as a
% SEMPL information process and run through the engine (repair + discovery harness).
%
% The model exercises three things the earlier domains did not stress together:
%   * GATES — two exclusive-choice gates expressed structurally as
%     exclusive_branch/2 terms in normalized_actions/1:
%       - irb_approval_gate      (approved | rejected)
%       - interim_analysis_gate  (continue | stop_for_safety)
%   * CONCURRENCY — independent parallel sub-chains that the partial-order engine
%     may interleave: two enrolment sites (A, B) enrol from one recruitment plan,
%     and a treatment arm and placebo arm are dosed in parallel.
%   * DESTRUCTION — the previously unused `destruction` lifecycle fundamental:
%       - terminate (withdraw protocol on IRB rejection; halt dosing on a safety stop)
%       - discard   (destroy investigational product early on a stop; discard unused
%                     product at close-out)
%       - archive   (move the trial master file to inactive storage at close-out)
%     The close-out destruction steps live on the BACKBONE, so the linear engine
%     (which takes the primary arm of each gate) exercises destruction directly.
%
% Phases (backbone, primary/success path):
%   1. Protocol + IRB approval gate   (ct1-ct6 + approved arm ct6a-ct6d)
%   2. Enrolment, two sites concurrent (ct7-ct14)
%   3. Dosing, treatment + placebo arms concurrent (ct15-ct22)
%   4. Adverse-event reporting         (ct23-ct30)
%   5. Interim analysis + safety gate  (ct31-ct33 + continue arm ct33a-ct33d)
%   6. Regulatory submission + close-out, with destruction (ct34-ct43)
%
% Authored well-ordered: every object that is sent / received / acted-on is
% produced upstream by a source verb (generate/transfer), so the primary path
% repairs with ZERO inferred bridges. It is auto-discovered by the registry glob
% and joins the discovery benchmark corpus as a fresh random-problem source.

:- module(process_library_clinical_trials, [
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
    run_clinical_trials_research_analysis/0,
    run_clinical_trials_research_session/0
]).
:- use_module('../../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, clinical_trials).
process_metadata(title, 'Drug clinical-trial lifecycle as a gated, concurrent information process').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model a phased, gated drug clinical-trial lifecycle - protocol drafting, an IRB approval gate, multi-site concurrent enrolment, concurrent treatment/placebo dosing, adverse-event reporting, an interim-analysis safety gate (continue or stop), regulatory submission, and a close-out that destroys unused investigational product and archives the trial master file - so the SEMPL engine is exercised on workflow gates, concurrency, and the destruction lifecycle fundamental together, and so the trial becomes a fresh random-problem source for the discovery benchmark.').

% --- Ontology entities: agents ---------------------------------------------
process_entity(sponsor, organization).
process_entity(irb, organization).
process_entity(principal_investigator, individual_person).
process_entity(site_a_coordinator, individual_person).
process_entity(site_b_coordinator, individual_person).
process_entity(trial_participant, individual_person).
process_entity(safety_board, organization).
process_entity(data_monitoring_committee, organization).
process_entity(regulator, organization).
process_entity(pharmacy, organization).
process_entity(trial_management_system, system_component).

% --- Ontology entities: artifacts ------------------------------------------
process_entity(trial_protocol, artifact).
process_entity(irb_submission, artifact).
process_entity(irb_approval, artifact).
process_entity(irb_rejection, artifact).
process_entity(recruitment_plan, artifact).
process_entity(enrollment_record_a, artifact).
process_entity(enrollment_record_b, artifact).
process_entity(participant_cohort, artifact).
process_entity(investigational_product, artifact).
process_entity(dosing_schedule, artifact).
process_entity(treatment_dose, artifact).
process_entity(placebo_dose, artifact).
process_entity(adverse_event, artifact).
process_entity(adverse_event_report, artifact).
process_entity(interim_dataset, artifact).
process_entity(interim_analysis_result, artifact).
process_entity(continuation_notice, artifact).
process_entity(stop_order, artifact).
process_entity(regulatory_dossier, artifact).
process_entity(regulatory_decision, artifact).
process_entity(trial_master_file, artifact).

% Records/notices are informational; the drug and doses are physical carriers of
% an informational role (mixed); an adverse event is a physical occurrence with
% an informational report.
process_entity_context(trial_protocol, informational).
process_entity_context(irb_submission, informational).
process_entity_context(irb_approval, informational).
process_entity_context(irb_rejection, informational).
process_entity_context(recruitment_plan, informational).
process_entity_context(enrollment_record_a, informational).
process_entity_context(enrollment_record_b, informational).
process_entity_context(participant_cohort, informational).
process_entity_context(investigational_product, mixed).
process_entity_context(dosing_schedule, informational).
process_entity_context(treatment_dose, mixed).
process_entity_context(placebo_dose, mixed).
process_entity_context(adverse_event, mixed).
process_entity_context(adverse_event_report, informational).
process_entity_context(interim_dataset, informational).
process_entity_context(interim_analysis_result, informational).
process_entity_context(continuation_notice, informational).
process_entity_context(stop_order, informational).
process_entity_context(regulatory_dossier, informational).
process_entity_context(regulatory_decision, informational).
process_entity_context(trial_master_file, informational).

% ---------------------------------------------------------------------------
% Rich research view — a flat listing of every step (backbone + both gate arms)
% for human reading. The executable, gate-structured view is normalized_step/7
% + normalized_actions/1 below.
% ---------------------------------------------------------------------------
% Phase 1: protocol + IRB approval gate
process_step(ctr1,  generate,  sponsor,                    trial_management_system, trial_protocol,          sponsor,                    'trial_protocol:drafted').
process_step(ctr2,  generate,  sponsor,                    trial_management_system, irb_submission,          trial_protocol,             'irb_submission:assembled').
process_step(ctr3,  send,      sponsor,                    trial_management_system, irb_submission,          irb,                        'irb_submission:submitted').
process_step(ctr4,  receive,   irb,                        trial_management_system, irb_submission,          sponsor,                    'irb_submission:received').
process_step(ctr5,  review,    irb,                        trial_management_system, irb_submission,          trial_protocol,             'irb_submission:reviewed').
process_step(ctr6,  approve,   irb,                        trial_management_system, irb_submission,          sponsor,                    'irb_submission:decision_recorded').
process_step(ctr6a, generate,  irb,                        trial_management_system, irb_approval,            irb_submission,             'irb_approval:granted').
process_step(ctr6b, send,      irb,                        trial_management_system, irb_approval,            sponsor,                    'irb_approval:sent').
process_step(ctr6c, receive,   sponsor,                    trial_management_system, irb_approval,            irb,                        'irb_approval:received').
process_step(ctr6d, activate,  sponsor,                    trial_management_system, irb_approval,            trial_management_system,    'trial:activated').
process_step(ctr6e, generate,  irb,                        trial_management_system, irb_rejection,           irb_submission,             'irb_rejection:issued').
process_step(ctr6f, send,      irb,                        trial_management_system, irb_rejection,           sponsor,                    'irb_rejection:sent').
process_step(ctr6g, receive,   sponsor,                    trial_management_system, irb_rejection,           irb,                        'irb_rejection:received').
process_step(ctr6h, terminate, sponsor,                    trial_management_system, trial_protocol,          irb_rejection,              'trial_protocol:withdrawn').
% Phase 2: enrolment (sites A and B concurrent)
process_step(ctr7,  generate,  principal_investigator,     trial_management_system, recruitment_plan,        irb_approval,               'recruitment_plan:created').
process_step(ctr8,  generate,  site_a_coordinator,         trial_management_system, enrollment_record_a,     recruitment_plan,           'site_a:enrolled').
process_step(ctr9,  send,      site_a_coordinator,         trial_management_system, enrollment_record_a,     principal_investigator,     'site_a_enrollment:reported').
process_step(ctr10, receive,   principal_investigator,     trial_management_system, enrollment_record_a,     site_a_coordinator,         'site_a_enrollment:received').
process_step(ctr11, generate,  site_b_coordinator,         trial_management_system, enrollment_record_b,     recruitment_plan,           'site_b:enrolled').
process_step(ctr12, send,      site_b_coordinator,         trial_management_system, enrollment_record_b,     principal_investigator,     'site_b_enrollment:reported').
process_step(ctr13, receive,   principal_investigator,     trial_management_system, enrollment_record_b,     site_b_coordinator,         'site_b_enrollment:received').
process_step(ctr14, generate,  principal_investigator,     trial_management_system, participant_cohort,      enrollment_record_a,        'participant_cohort:pooled').
% Phase 3: dosing (treatment and placebo concurrent)
process_step(ctr15, generate,  pharmacy,                   pharmacy,                investigational_product, recruitment_plan,           'investigational_product:manufactured').
process_step(ctr16, send,      pharmacy,                   pharmacy,                investigational_product, principal_investigator,     'investigational_product:shipped').
process_step(ctr17, receive,   principal_investigator,     principal_investigator,                investigational_product, pharmacy,                   'investigational_product:received').  % Work 7 B2 T3: tool was pharmacy
process_step(ctr18, generate,  principal_investigator,     trial_management_system, dosing_schedule,         participant_cohort,         'dosing_schedule:created').
process_step(ctr19, generate,  principal_investigator,     principal_investigator,                treatment_dose,          investigational_product,    'treatment_dose:prepared').  % Work 7 B2 T3: tool was pharmacy
process_step(ctr20, deliver,   principal_investigator,     trial_management_system, treatment_dose,          trial_participant,          'treatment_dose:administered').
process_step(ctr21, generate,  principal_investigator,     principal_investigator,                placebo_dose,            dosing_schedule,            'placebo_dose:prepared').  % Work 7 B2 T3: tool was pharmacy
process_step(ctr22, deliver,   principal_investigator,     trial_management_system, placebo_dose,            trial_participant,          'placebo_dose:administered').
% Phase 4: adverse-event reporting
process_step(ctr23, monitor,   principal_investigator,     trial_management_system, participant_cohort,      treatment_dose,             'participant_cohort:safety_monitored').
process_step(ctr24, detect,    principal_investigator,     trial_management_system, adverse_event,           participant_cohort,         'adverse_event:detected').
process_step(ctr25, generate,  principal_investigator,     trial_management_system, adverse_event_report,    adverse_event,              'adverse_event_report:filed').
process_step(ctr26, send,      principal_investigator,     trial_management_system, adverse_event_report,    safety_board,               'adverse_event_report:submitted').
process_step(ctr27, receive,   safety_board,               trial_management_system, adverse_event_report,    principal_investigator,     'adverse_event_report:received').
process_step(ctr28, review,    safety_board,               trial_management_system, adverse_event_report,    adverse_event,              'adverse_event_report:assessed').
process_step(ctr29, send,      safety_board,               trial_management_system, adverse_event_report,    data_monitoring_committee,  'adverse_event_report:forwarded').
process_step(ctr30, receive,   data_monitoring_committee,  trial_management_system, adverse_event_report,    safety_board,               'adverse_event_report:received_by_dmc').
% Phase 5: interim analysis + safety gate
process_step(ctr31, generate,  data_monitoring_committee,  trial_management_system, interim_dataset,         adverse_event_report,       'interim_dataset:assembled').
process_step(ctr32, generate,  data_monitoring_committee,  trial_management_system, interim_analysis_result, interim_dataset,            'interim_analysis:computed').
process_step(ctr33, review,    data_monitoring_committee,  trial_management_system, interim_analysis_result, interim_dataset,            'interim_analysis:reviewed').
process_step(ctr33a, approve,  data_monitoring_committee,  trial_management_system, interim_analysis_result, sponsor,                    'interim_analysis:continue_recommended').
process_step(ctr33b, generate, data_monitoring_committee,  trial_management_system, continuation_notice,     interim_analysis_result,    'continuation_notice:issued').
process_step(ctr33c, send,     data_monitoring_committee,  trial_management_system, continuation_notice,     sponsor,                    'continuation_notice:sent').
process_step(ctr33d, receive,  sponsor,                    trial_management_system, continuation_notice,     data_monitoring_committee,  'continuation_notice:received').
process_step(ctr33e, approve,  data_monitoring_committee,  trial_management_system, interim_analysis_result, sponsor,                    'interim_analysis:stop_recommended').
process_step(ctr33f, generate, data_monitoring_committee,  trial_management_system, stop_order,              interim_analysis_result,    'stop_order:issued').
process_step(ctr33g, send,     data_monitoring_committee,  trial_management_system, stop_order,              principal_investigator,     'stop_order:sent').
process_step(ctr33h, receive,  principal_investigator,     trial_management_system, stop_order,              data_monitoring_committee,  'stop_order:received').
process_step(ctr33i, terminate, principal_investigator,    trial_management_system, dosing_schedule,         stop_order,                 'dosing_schedule:terminated').
process_step(ctr33j, discard,  principal_investigator,     principal_investigator,                investigational_product, stop_order,                 'investigational_product:destroyed_early').  % Work 7 B2 T3: tool was pharmacy (a branch arm the checker does not read)
% Phase 6: regulatory submission + close-out (destruction on the backbone)
process_step(ctr34, generate,  sponsor,                    trial_management_system, regulatory_dossier,      continuation_notice,        'regulatory_dossier:compiled').
process_step(ctr35, send,      sponsor,                    trial_management_system, regulatory_dossier,      regulator,                  'regulatory_dossier:submitted').
process_step(ctr36, receive,   regulator,                  trial_management_system, regulatory_dossier,      sponsor,                    'regulatory_dossier:received').
process_step(ctr37, review,    regulator,                  trial_management_system, regulatory_dossier,      interim_analysis_result,    'regulatory_dossier:evaluated').
process_step(ctr38, generate,  regulator,                  trial_management_system, regulatory_decision,     regulatory_dossier,         'marketing_authorization:granted').
process_step(ctr39, send,      regulator,                  trial_management_system, regulatory_decision,     sponsor,                    'regulatory_decision:sent').
process_step(ctr40, receive,   sponsor,                    trial_management_system, regulatory_decision,     regulator,                  'regulatory_decision:received').
process_step(ctr41, discard,   principal_investigator,     principal_investigator,                investigational_product, regulatory_decision,        'unused_investigational_product:discarded').  % Work 7 B2 T3: tool was pharmacy
process_step(ctr42, generate,  sponsor,                    trial_management_system, trial_master_file,       regulatory_decision,        'trial_master_file:compiled').
process_step(ctr43, archive,   sponsor,                    trial_management_system, trial_master_file,       regulatory_decision,        'trial_master_file:archived').

% ---------------------------------------------------------------------------
% Branch structure declaration
%   process_branch(BranchId, GateStepId, ArmLabels)  — first arm is the primary
%   (success) path taken by the linear engine after flatten_process_actions/2.
% ---------------------------------------------------------------------------
process_branch(irb_approval_gate,     ct6,  [approved, rejected]).
process_branch(interim_analysis_gate, ct33, [continue, stop_for_safety]).

%  Work 7 O-7 (human decision 2026-11-15): arms that end the process. A path through a
%  terminal arm ends with its last step (slot_types:process_paths/3). The primary path is
%  never terminal, so process_actions/2 and the ordering engine are unaffected.
%   - rejected: the protocol is withdrawn (ct6h); the trial cannot enrol (ct7 needs irb_approval)
%   - stop_for_safety: dosing is terminated and the product discarded (ct33i, ct33j); the
%     backbone's marketing-authorisation route (ct34-ct38) does not apply after a safety stop.
%     Known cost: that path no longer archives the trial master file (ct43).
terminal_arm(irb_approval_gate,     rejected).
terminal_arm(interim_analysis_gate, stop_for_safety).

branch_arm_steps(irb_approval_gate, approved, [ct6a, ct6b, ct6c, ct6d]).
branch_arm_steps(irb_approval_gate, rejected, [ct6e, ct6f, ct6g, ct6h]).
branch_arm_steps(interim_analysis_gate, continue,
                 [ct33a, ct33b, ct33c, ct33d]).
branch_arm_steps(interim_analysis_gate, stop_for_safety,
                 [ct33e, ct33f, ct33g, ct33h, ct33i, ct33j]).

% ---------------------------------------------------------------------------
% Main sequence — backbone step IDs with branch(GateId) placeholders where
% exclusive_branch/2 terms are emitted in normalized_actions/1.
% ---------------------------------------------------------------------------
main_sequence_ids([
    ct1, ct2, ct3, ct4, ct5, ct6,
    branch(irb_approval_gate),
    ct7, ct8, ct9, ct10, ct11, ct12, ct13, ct14,
    ct15, ct16, ct17, ct18, ct19, ct20, ct21, ct22,
    ct23, ct24, ct25, ct26, ct27, ct28, ct29, ct30,
    ct31, ct32, ct33,
    branch(interim_analysis_gate),
    ct34, ct35, ct36, ct37, ct38, ct39, ct40, ct41, ct42, ct43
]).

%! normalized_actions(-Actions:list) is det.
%  Structured action list: action/7 terms for linear steps and exclusive_branch/2
%  terms at the two gate points, making exclusivity structural.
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
% Executable normalization — backbone + both gate arms.
% ---------------------------------------------------------------------------
% Phase 1: protocol + IRB approval gate
normalized_step(ct1,  generate,  sponsor,                    trial_management_system, trial_protocol,          sponsor,                    'trial_protocol:drafted').
normalized_step(ct2,  generate,  sponsor,                    trial_management_system, irb_submission,          trial_protocol,             'irb_submission:assembled').
normalized_step(ct3,  send,      sponsor,                    trial_management_system, irb_submission,          irb,                        'irb_submission:submitted').
normalized_step(ct4,  receive,   irb,                        trial_management_system, irb_submission,          sponsor,                    'irb_submission:received').
normalized_step(ct5,  review,    irb,                        trial_management_system, irb_submission,          trial_protocol,             'irb_submission:reviewed').
normalized_step(ct6,  approve,   irb,                        trial_management_system, irb_submission,          sponsor,                    'irb_submission:decision_recorded').
% approved arm (primary)
normalized_step(ct6a, generate,  irb,                        trial_management_system, irb_approval,            irb_submission,             'irb_approval:granted').
normalized_step(ct6b, send,      irb,                        trial_management_system, irb_approval,            sponsor,                    'irb_approval:sent').
normalized_step(ct6c, receive,   sponsor,                    trial_management_system, irb_approval,            irb,                        'irb_approval:received').
normalized_step(ct6d, activate,  sponsor,                    trial_management_system, irb_approval,            trial_management_system,    'trial:activated').
% rejected arm (destruction: terminate the protocol)
normalized_step(ct6e, generate,  irb,                        trial_management_system, irb_rejection,           irb_submission,             'irb_rejection:issued').
normalized_step(ct6f, send,      irb,                        trial_management_system, irb_rejection,           sponsor,                    'irb_rejection:sent').
normalized_step(ct6g, receive,   sponsor,                    trial_management_system, irb_rejection,           irb,                        'irb_rejection:received').
normalized_step(ct6h, terminate, sponsor,                    trial_management_system, trial_protocol,          irb_rejection,              'trial_protocol:withdrawn').
% Phase 2: enrolment (sites A and B concurrent)
normalized_step(ct7,  generate,  principal_investigator,     trial_management_system, recruitment_plan,        irb_approval,               'recruitment_plan:created').
normalized_step(ct8,  generate,  site_a_coordinator,         trial_management_system, enrollment_record_a,     recruitment_plan,           'site_a:enrolled').
normalized_step(ct9,  send,      site_a_coordinator,         trial_management_system, enrollment_record_a,     principal_investigator,     'site_a_enrollment:reported').
normalized_step(ct10, receive,   principal_investigator,     trial_management_system, enrollment_record_a,     site_a_coordinator,         'site_a_enrollment:received').
normalized_step(ct11, generate,  site_b_coordinator,         trial_management_system, enrollment_record_b,     recruitment_plan,           'site_b:enrolled').
normalized_step(ct12, send,      site_b_coordinator,         trial_management_system, enrollment_record_b,     principal_investigator,     'site_b_enrollment:reported').
normalized_step(ct13, receive,   principal_investigator,     trial_management_system, enrollment_record_b,     site_b_coordinator,         'site_b_enrollment:received').
normalized_step(ct14, generate,  principal_investigator,     trial_management_system, participant_cohort,      enrollment_record_a,        'participant_cohort:pooled').
% Phase 3: dosing (treatment and placebo concurrent)
normalized_step(ct15, generate,  pharmacy,                   pharmacy,                investigational_product, recruitment_plan,           'investigational_product:manufactured').
normalized_step(ct16, send,      pharmacy,                   pharmacy,                investigational_product, principal_investigator,     'investigational_product:shipped').
normalized_step(ct17, receive,   principal_investigator,     principal_investigator,                investigational_product, pharmacy,                   'investigational_product:received').  % Work 7 B2 T3: tool was pharmacy
normalized_step(ct18, generate,  principal_investigator,     trial_management_system, dosing_schedule,         participant_cohort,         'dosing_schedule:created').
normalized_step(ct19, generate,  principal_investigator,     principal_investigator,                treatment_dose,          investigational_product,    'treatment_dose:prepared').  % Work 7 B2 T3: tool was pharmacy
normalized_step(ct20, deliver,   principal_investigator,     trial_management_system, treatment_dose,          trial_participant,          'treatment_dose:administered').
normalized_step(ct21, generate,  principal_investigator,     principal_investigator,                placebo_dose,            dosing_schedule,            'placebo_dose:prepared').  % Work 7 B2 T3: tool was pharmacy
normalized_step(ct22, deliver,   principal_investigator,     trial_management_system, placebo_dose,            trial_participant,          'placebo_dose:administered').
% Phase 4: adverse-event reporting
normalized_step(ct23, monitor,   principal_investigator,     trial_management_system, participant_cohort,      treatment_dose,             'participant_cohort:safety_monitored').
normalized_step(ct24, detect,    principal_investigator,     trial_management_system, adverse_event,           participant_cohort,         'adverse_event:detected').
normalized_step(ct25, generate,  principal_investigator,     trial_management_system, adverse_event_report,    adverse_event,              'adverse_event_report:filed').
normalized_step(ct26, send,      principal_investigator,     trial_management_system, adverse_event_report,    safety_board,               'adverse_event_report:submitted').
normalized_step(ct27, receive,   safety_board,               trial_management_system, adverse_event_report,    principal_investigator,     'adverse_event_report:received').
normalized_step(ct28, review,    safety_board,               trial_management_system, adverse_event_report,    adverse_event,              'adverse_event_report:assessed').
normalized_step(ct29, send,      safety_board,               trial_management_system, adverse_event_report,    data_monitoring_committee,  'adverse_event_report:forwarded').
normalized_step(ct30, receive,   data_monitoring_committee,  trial_management_system, adverse_event_report,    safety_board,               'adverse_event_report:received_by_dmc').
% Phase 5: interim analysis + safety gate
normalized_step(ct31, generate,  data_monitoring_committee,  trial_management_system, interim_dataset,         adverse_event_report,       'interim_dataset:assembled').
normalized_step(ct32, generate,  data_monitoring_committee,  trial_management_system, interim_analysis_result, interim_dataset,            'interim_analysis:computed').
normalized_step(ct33, review,    data_monitoring_committee,  trial_management_system, interim_analysis_result, interim_dataset,            'interim_analysis:reviewed').
% continue arm (primary)
normalized_step(ct33a, approve,  data_monitoring_committee,  trial_management_system, interim_analysis_result, sponsor,                    'interim_analysis:continue_recommended').
normalized_step(ct33b, generate, data_monitoring_committee,  trial_management_system, continuation_notice,     interim_analysis_result,    'continuation_notice:issued').
normalized_step(ct33c, send,     data_monitoring_committee,  trial_management_system, continuation_notice,     sponsor,                    'continuation_notice:sent').
normalized_step(ct33d, receive,  sponsor,                    trial_management_system, continuation_notice,     data_monitoring_committee,  'continuation_notice:received').
% stop_for_safety arm (destruction: terminate dosing, discard product early)
normalized_step(ct33e, approve,  data_monitoring_committee,  trial_management_system, interim_analysis_result, sponsor,                    'interim_analysis:stop_recommended').
normalized_step(ct33f, generate, data_monitoring_committee,  trial_management_system, stop_order,              interim_analysis_result,    'stop_order:issued').
normalized_step(ct33g, send,     data_monitoring_committee,  trial_management_system, stop_order,              principal_investigator,     'stop_order:sent').
normalized_step(ct33h, receive,  principal_investigator,     trial_management_system, stop_order,              data_monitoring_committee,  'stop_order:received').
normalized_step(ct33i, terminate, principal_investigator,    trial_management_system, dosing_schedule,         stop_order,                 'dosing_schedule:terminated').
normalized_step(ct33j, discard,  principal_investigator,     principal_investigator,                investigational_product, stop_order,                 'investigational_product:destroyed_early').  % Work 7 B2 T3: tool was pharmacy (a branch arm the checker does not read)
% Phase 6: regulatory submission + close-out (destruction on the backbone)
normalized_step(ct34, generate,  sponsor,                    trial_management_system, regulatory_dossier,      continuation_notice,        'regulatory_dossier:compiled').
normalized_step(ct35, send,      sponsor,                    trial_management_system, regulatory_dossier,      regulator,                  'regulatory_dossier:submitted').
normalized_step(ct36, receive,   regulator,                  trial_management_system, regulatory_dossier,      sponsor,                    'regulatory_dossier:received').
normalized_step(ct37, review,    regulator,                  trial_management_system, regulatory_dossier,      interim_analysis_result,    'regulatory_dossier:evaluated').
normalized_step(ct38, generate,  regulator,                  trial_management_system, regulatory_decision,     regulatory_dossier,         'marketing_authorization:granted').
normalized_step(ct39, send,      regulator,                  trial_management_system, regulatory_decision,     sponsor,                    'regulatory_decision:sent').
normalized_step(ct40, receive,   sponsor,                    trial_management_system, regulatory_decision,     regulator,                  'regulatory_decision:received').
normalized_step(ct41, discard,   principal_investigator,     principal_investigator,                investigational_product, regulatory_decision,        'unused_investigational_product:discarded').  % Work 7 B2 T3: tool was pharmacy
normalized_step(ct42, generate,  sponsor,                    trial_management_system, trial_master_file,       regulatory_decision,        'trial_master_file:compiled').
normalized_step(ct43, archive,   sponsor,                    trial_management_system, trial_master_file,       regulatory_decision,        'trial_master_file:archived').

% --- known gaps, research tracks, next steps -------------------------------
known_gap(blinding, 'The model does not represent blinding/unblinding: treatment and placebo arms are explicit, but allocation concealment and the unblinding event are abstracted away.').
known_gap(randomization, 'Allocation to treatment vs placebo is modeled as two parallel arms, not as a randomization step over the pooled cohort; the random-allocation control point is not yet a first-class action.').
known_gap(multi_arm_phases, 'A single interim-analysis gate stands in for the full Phase I/II/III escalation; dose-escalation cohorts and per-phase go/no-go gates are collapsed into one safety gate.').

research_track(gates, 'Two exclusive-choice gates (IRB approval; interim-analysis continue/stop) test whether the structural exclusive_branch/2 mechanism scales to a regulated, multi-phase workflow with destruction in the off-primary arms.').
research_track(concurrency, 'Two concurrent enrolment sites and concurrent treatment/placebo dosing exercise the partial-order engine on independent sub-chains that share an upstream producer but no ordering dependency.').
research_track(destruction, 'terminate / discard / archive bring the previously unused destruction lifecycle fundamental into the corpus, on both the backbone close-out and the gate stop/reject arms - a fresh transition-signature source for the discovery benchmark.').

next_modeling_step(1, 'Promote randomization to a first-class allocation action over the pooled cohort, with a concealment gate, so blinding/unblinding can be modeled explicitly.').
next_modeling_step(2, 'Expand the single safety gate into a per-phase escalation (dose-escalation cohorts with go/no-go gates) to stress nested gates and re-entrant concurrency.').
next_modeling_step(3, 'Run the model through the D2 sandbox proposer and check that destruction steps yield clean transition signatures without lowering the discovery declarative-precision floor.').

% ---------------------------------------------------------------------------
% Research drivers
% ---------------------------------------------------------------------------
run_clinical_trials_research_analysis :-
    normalized_actions(StructuredActions),
    flatten_process_actions(StructuredActions, FlatActions),
    repair_process(FlatActions, Repaired),
    writeln('Clinical trials research model - normalized executable sequence (primary path)'),
    print_numbered_process(FlatActions, 1),
    nl,
    writeln('Clinical trials research model - repaired sequence'),
    print_numbered_process(Repaired, 1).

run_clinical_trials_research_session :-
    session_open(clinical_trials, Session),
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
    session_log(Session, actions('CLINICAL TRIALS INPUT'), InputActions),
    session_log(Session, actions('CLINICAL TRIALS CORRECTED'), CorrectedActions),
    findall(action(Id, Pat, Act, Tool, Obj, Aux, Res),
            ( member(action(Id, Pat, Act, Tool, Obj, Aux, Res), CorrectedActions),
              \+ member(action(Id, Pat, Act, Tool, Obj, Aux, Res), InputActions)
            ),
            DeltaActions),
    session_log(Session, actions('CLINICAL TRIALS DELTA'), DeltaActions),
    length(InputActions, OriginalCount),
    length(CorrectedActions, CorrectedCount),
    AddedCount is CorrectedCount - OriginalCount,
    session_log(Session, repair_summary, summary(OriginalCount, CorrectedCount, AddedCount)),
    create_session_graph(Session, clinical_trials, InputActions, input),
    create_session_graph(Session, clinical_trials, CorrectedActions, corrected),
    ( DeltaActions \= [] ->
        create_session_graph(Session, clinical_trials, DeltaActions, delta)
    ;   session_log(Session, note, 'No inferred bridges were added for the normalized clinical trials primary path.')
    ),
    session_base_name(Session, BaseName),
    atomic_list_concat([BaseName, '-', slotflow], SlotflowStem),
    session_artifact_path(Session, SlotflowStem, dot, SlotflowDot),
    generate_slotflow_dot(clinical_trials, CorrectedActions, SlotflowDot),
    session_dot_to_png(Session, SlotflowDot, slotflow, _),
    session_close(Session).

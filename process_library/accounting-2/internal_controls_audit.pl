:- module(process_library_internal_controls_audit_2, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% accounting-2/internal_controls_audit.pl — WAND-taxonomy-grounded sibling of
% accounting-1/internal_controls_audit.pl (domain internal_controls_audit_2)
% ===========================================================================
% Same target workflow as the accounting-1 "original" but grounded in a SMALL
% slice of the WAND accounting taxonomy vocabulary. See
% accounting-2/procure_to_pay.pl for the permission note (WAND, Inc. — Ross A.
% Leher, CEO). Newly authored (no direct _wand_experiment ancestor) to reach
% 10/10 parity with accounting-1.
%
% Control depth vs the original: adds an INDEPENDENT quality-assurance review
% of the audit finding (audit_manager, distinct from the fieldwork auditor)
% and an audit-committee final approval AFTER finance's management-response
% review — the original has only one reviewer/approver (finance_manager).
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, internal_controls_audit_2).
process_metadata(session, internal_controls_audit_2).
process_metadata(title, 'Internal controls audit workflow (WAND taxonomy-grounded, accounting-2)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the WAND-taxonomy-grounded internal-controls audit: sample the control environment, test the controls, record a finding, have it independently QA-reviewed by the audit manager, issue an audit report, record managements response, and have the audit committee approve it.').

process_model:process_goal(internal_controls_audit_2, agent(audit_committee), object(audit_report), state('audit_report:approved')).
process_model:process_start_step(internal_controls_audit_2, ia1).

% --- Actors ---
process_entity(auditor,          individual_person).
process_entity(audit_manager,    individual_person).
process_entity(finance_manager,  individual_person).
process_entity(audit_committee,  individual_person).
process_entity(erp_system,       system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(control_sample,  artifact).
process_entity(control_test,    artifact).
process_entity(control_finding, artifact).
process_entity(audit_report,    artifact).

process_entity_context(control_sample,  informational).
process_entity_context(control_test,    informational).
process_entity_context(control_finding, informational).
process_entity_context(audit_report,    informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% ---------------------------------------------------------------------------

normalized_step(ia1,  generate, erp_system,      erp_system, control_sample,  auditor,         'control_sample:generated').
normalized_step(ia2,  send,     erp_system,      erp_system, control_sample,  auditor,         'control_sample:sent').
normalized_step(ia3,  receive,  auditor,         erp_system, control_sample,  erp_system,      'control_sample:received').
normalized_step(ia4,  generate, auditor,         erp_system, control_test,    control_sample,  'control_test:generated').
normalized_step(ia5,  compare,  auditor,         erp_system, control_sample,  control_test,    'control_sample:tested').
normalized_step(ia6,  generate, auditor,         erp_system, control_finding, control_test,    'control_finding:generated').
normalized_step(ia7,  send,     auditor,         erp_system, control_finding, audit_manager,   'control_finding:sent_for_qa').
normalized_step(ia8,  receive,  audit_manager,   erp_system, control_finding, auditor,         'control_finding:received').
normalized_step(ia9,  review,   audit_manager,   erp_system, control_finding, auditor,         'control_finding:qa_reviewed').
normalized_step(ia10, send,     audit_manager,   erp_system, control_finding, auditor,         'control_finding:cleared').
normalized_step(ia11, receive,  auditor,         erp_system, control_finding, audit_manager,   'control_finding:received_back').
normalized_step(ia12, generate, auditor,         erp_system, audit_report,    control_finding, 'audit_report:generated').
normalized_step(ia13, send,     auditor,         erp_system, audit_report,    finance_manager, 'audit_report:sent').
normalized_step(ia14, receive,  finance_manager, erp_system, audit_report,    auditor,         'audit_report:received').
normalized_step(ia15, review,   finance_manager, erp_system, audit_report,    auditor,         'audit_report:management_response_recorded').
normalized_step(ia16, send,     finance_manager, erp_system, audit_report,    audit_committee, 'audit_report:sent_for_approval').
normalized_step(ia17, receive,  audit_committee, erp_system, audit_report,    finance_manager, 'audit_report:received').
normalized_step(ia18, approve,  audit_committee, erp_system, audit_report,    finance_manager, 'audit_report:approved').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result), Actions).

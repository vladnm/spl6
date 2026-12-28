:- module(process_library_internal_controls_audit, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% internal_controls_audit.pl — Accounting company suite (V1)
% ===========================================================================
% The internal-controls audit: an auditor samples the company's control
% environment, tests the controls, records findings, and issues an audit report
% reviewed and approved by finance. This is the process whose PURPOSE is to check
% that the payment-bearing processes each carry their expected control — and so
% it is the natural home of the V2a discovery: finding, by cross-process analogy,
% the process (expense_reimbursement) that is MISSING the control its siblings
% have. (The V2a discovery mechanism is built on top of this suite; this process
% models the audit workflow itself.)
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, internal_controls_audit).
process_metadata(session, internal_controls_audit).
process_metadata(title, 'Internal controls audit workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the internal-controls audit: sample the control environment, test the controls, record a finding, and issue an audit report reviewed and approved by finance.').

process_model:process_goal(internal_controls_audit, agent(finance_manager), object(audit_report), state('audit_report:approved')).
process_model:process_start_step(internal_controls_audit, ia1).

process_entity(auditor,         individual_person).
process_entity(finance_manager, individual_person).
process_entity(erp_system,      system_component).
process_entity(control_sample,  artifact).
process_entity(control_test,    artifact).
process_entity(control_finding, artifact).
process_entity(audit_report,    artifact).

process_entity_context(control_sample,  informational).
process_entity_context(control_test,    informational).
process_entity_context(control_finding, informational).
process_entity_context(audit_report,    informational).

normalized_step(ia1,  generate, erp_system,      erp_system, control_sample,  auditor,         'control_sample:generated').
normalized_step(ia2,  send,     erp_system,      erp_system, control_sample,  auditor,         'control_sample:sent').
normalized_step(ia3,  receive,  auditor,         erp_system, control_sample,  erp_system,      'control_sample:received').
normalized_step(ia4,  generate, auditor,         erp_system, control_test,    control_sample,  'control_test:generated').
normalized_step(ia5,  compare,  auditor,         erp_system, control_sample,  control_test,    'control_sample:tested').
normalized_step(ia6,  generate, auditor,         erp_system, control_finding, control_test,    'control_finding:generated').
normalized_step(ia7,  generate, auditor,         erp_system, audit_report,    control_finding, 'audit_report:generated').
normalized_step(ia8,  send,     auditor,         erp_system, audit_report,    finance_manager, 'audit_report:sent').
normalized_step(ia9,  receive,  finance_manager, erp_system, audit_report,    auditor,         'audit_report:received').
normalized_step(ia10, review,   finance_manager, erp_system, audit_report,    auditor,         'audit_report:reviewed').
normalized_step(ia11, approve,  finance_manager, erp_system, audit_report,    auditor,         'audit_report:approved').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

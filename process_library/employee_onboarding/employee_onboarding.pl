:- module(process_library_employee_onboarding, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% employee_onboarding.pl — Accounting company suite (V1)
% ===========================================================================
% A master-data sibling of vendor_onboarding / customer_onboarding: a candidate
% application is VERIFIED (compare) and independently APPROVED before an employee
% master record is generated and activated.
%
% Control signature (master-data class): a `compare` (verification) and an
% `approve` gate the creation of the master record. Added (V2a strengthening) to
% give the master-data class enough controlled siblings for measured
% cross-process anomaly detection. Mirrors vendor_onboarding: repairs bridge-free.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, employee_onboarding).
process_metadata(session, employee_onboarding).
process_metadata(title, 'Employee onboarding workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the employee onboarding workflow: receive a candidate application, verify it, approve it independently, and generate and activate the employee master record.').

process_model:process_goal(employee_onboarding, agent(hr_manager), object(employee_master), state('employee_master:activated')).
process_model:process_start_step(employee_onboarding, eo1).

% --- Actors ---
process_entity(job_candidate, individual_person).
process_entity(hr_officer,    individual_person).
process_entity(hr_manager,    individual_person).
process_entity(hr_system,     system_component).

% --- Objects (all informational master-data artifacts) ---
process_entity(employee_application,  artifact).
process_entity(employee_verification, artifact).
process_entity(employee_master,       artifact).

process_entity_context(employee_application,  informational).
process_entity_context(employee_verification, informational).
process_entity_context(employee_master,       informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 (Id, Pattern, Actor, Tool, Object, Aux, Result)
% The application is verified (compare) and routed to an independent HR manager
% who approves it BEFORE the master record is created (the master-data control).
% ---------------------------------------------------------------------------
normalized_step(eo1,  generate, job_candidate, hr_system, employee_application,  hr_officer,           'employee_application:generated').
normalized_step(eo2,  send,     job_candidate, hr_system, employee_application,  hr_officer,           'employee_application:sent').
normalized_step(eo3,  receive,  hr_officer,    hr_system, employee_application,  job_candidate,        'employee_application:received').
normalized_step(eo4,  generate, hr_officer,    hr_system, employee_verification, employee_application,  'employee_verification:generated').
normalized_step(eo5,  compare,  hr_officer,    hr_system, employee_application,  employee_verification, 'employee_application:verified').
normalized_step(eo6,  send,     hr_officer,    hr_system, employee_application,  hr_manager,           'employee_application:sent_for_approval').
normalized_step(eo7,  receive,  hr_manager,    hr_system, employee_application,  hr_officer,           'employee_application:received_for_approval').
normalized_step(eo8,  approve,  hr_manager,    hr_system, employee_application,  hr_officer,           'employee_application:approved').
normalized_step(eo9,  generate, hr_manager,    hr_system, employee_master,       employee_application,  'employee_master:generated').
normalized_step(eo10, activate, hr_manager,    hr_system, employee_master,       employee_application,  'employee_master:activated').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

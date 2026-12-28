:- module(process_library_gl_account_onboarding, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% gl_account_onboarding.pl — Accounting company suite (V1)
% ===========================================================================
% A master-data sibling of vendor_onboarding / customer_onboarding /
% employee_onboarding: a general-ledger account request is VERIFIED (compare) and
% independently APPROVED before the GL account master record is generated and
% activated.
%
% Control signature (master-data class): a `compare` (verification) and an
% `approve` gate the creation of the master record. Added (V2a strengthening) to
% give the master-data class enough controlled siblings for measured
% cross-process anomaly detection. Mirrors vendor_onboarding: repairs bridge-free.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, gl_account_onboarding).
process_metadata(session, gl_account_onboarding).
process_metadata(title, 'GL account onboarding workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the general-ledger account onboarding workflow: receive an account request, verify it, approve it independently, and generate and activate the GL account master record.').

process_model:process_goal(gl_account_onboarding, agent(finance_manager), object(gl_account_master), state('gl_account_master:activated')).
process_model:process_start_step(gl_account_onboarding, ga1).

% --- Actors ---
process_entity(account_requester, individual_person).
process_entity(accountant,        individual_person).
process_entity(finance_manager,   individual_person).
process_entity(gl_system,         system_component).

% --- Objects (all informational master-data artifacts) ---
process_entity(account_request,      artifact).
process_entity(account_verification, artifact).
process_entity(gl_account_master,    artifact).

process_entity_context(account_request,      informational).
process_entity_context(account_verification, informational).
process_entity_context(gl_account_master,    informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 (Id, Pattern, Actor, Tool, Object, Aux, Result)
% The request is verified (compare) and routed to an independent finance manager
% who approves it BEFORE the master record is created (the master-data control).
% ---------------------------------------------------------------------------
normalized_step(ga1,  generate, account_requester, gl_system, account_request,      accountant,          'account_request:generated').
normalized_step(ga2,  send,     account_requester, gl_system, account_request,      accountant,          'account_request:sent').
normalized_step(ga3,  receive,  accountant,        gl_system, account_request,      account_requester,   'account_request:received').
normalized_step(ga4,  generate, accountant,        gl_system, account_verification, account_request,     'account_verification:generated').
normalized_step(ga5,  compare,  accountant,        gl_system, account_request,      account_verification,'account_request:verified').
normalized_step(ga6,  send,     accountant,        gl_system, account_request,      finance_manager,     'account_request:sent_for_approval').
normalized_step(ga7,  receive,  finance_manager,   gl_system, account_request,      accountant,          'account_request:received_for_approval').
normalized_step(ga8,  approve,  finance_manager,   gl_system, account_request,      accountant,          'account_request:approved').
normalized_step(ga9,  generate, finance_manager,   gl_system, gl_account_master,    account_request,     'gl_account_master:generated').
normalized_step(ga10, activate, finance_manager,   gl_system, gl_account_master,    account_request,     'gl_account_master:activated').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

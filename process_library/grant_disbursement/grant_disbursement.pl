:- module(process_library_grant_disbursement, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% grant_disbursement.pl — Accounting company suite (V1)
% ===========================================================================
% A disbursement sibling of procure_to_pay / payroll / tax_payment: a grant
% application is received, a grant award is generated and APPROVED by an
% independent finance manager before the grant payment is disbursed to the
% grantee, and a journal_entry is posted to the general ledger.
%
% Control signature (disbursement class): an `approve` of the grant_award gates
% the payment. Added (V2a strengthening) to give the disbursement class enough
% controlled siblings for measured cross-process anomaly detection. Mirrors the
% payroll dataflow discipline: repairs bridge-free.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, grant_disbursement).
process_metadata(session, grant_disbursement).
process_metadata(title, 'Grant disbursement workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the grant disbursement workflow: receive a grant application, generate a grant award, approve it independently, disburse the grant payment to the grantee, and post a journal entry to the general ledger.').

process_model:process_goal(grant_disbursement, agent(grant_system), object(journal_entry), state('journal_entry:sent_to_gl')).
process_model:process_start_step(grant_disbursement, gr1).

% --- Actors ---
process_entity(grantee,         organization).
process_entity(grant_officer,   individual_person).
process_entity(finance_manager, individual_person).
process_entity(grant_system,    system_component).
process_entity(ledger_system,   system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(grant_application, artifact).
process_entity(grant_award,       artifact).
process_entity(grant_payment,     artifact).
process_entity(journal_entry,     artifact).

process_entity_context(grant_application, informational).
process_entity_context(grant_award,       informational).
process_entity_context(grant_payment,     informational).
process_entity_context(journal_entry,     informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 (Id, Pattern, Actor, Tool, Object, Aux, Result)
% The grant_award is routed to an independent finance manager who approves it
% BEFORE the grant_system disburses the payment (the disbursement-class control).
% ---------------------------------------------------------------------------
normalized_step(gr1,  generate, grantee,         grant_system, grant_application, grant_officer,   'grant_application:generated').
normalized_step(gr2,  send,     grantee,         grant_system, grant_application, grant_officer,   'grant_application:sent').
normalized_step(gr3,  receive,  grant_officer,   grant_system, grant_application, grantee,         'grant_application:received').
normalized_step(gr4,  generate, grant_officer,   grant_system, grant_award,       grant_application,'grant_award:generated').
normalized_step(gr5,  send,     grant_officer,   grant_system, grant_award,       finance_manager, 'grant_award:sent').
normalized_step(gr6,  receive,  finance_manager, grant_system, grant_award,       grant_officer,   'grant_award:received').
normalized_step(gr7,  approve,  finance_manager, grant_system, grant_award,       grant_system,    'grant_award:approved').
normalized_step(gr8,  send,     finance_manager, grant_system, grant_award,       grant_system,    'grant_award:sent_to_grant_system').
normalized_step(gr9,  receive,  grant_system,    grant_system, grant_award,       finance_manager, 'grant_award:received_for_disbursement').
normalized_step(gr10, generate, grant_system,    grant_system, grant_payment,     grant_award,     'grant_payment:generated').
normalized_step(gr11, send,     grant_system,    grant_system, grant_payment,     grantee,         'grant_payment:sent').
normalized_step(gr12, receive,  grantee,         grant_system, grant_payment,     grant_system,    'grant_payment:received').
normalized_step(gr13, generate, grant_system,    grant_system, journal_entry,     grant_payment,   'journal_entry:generated').
normalized_step(gr14, send,     grant_system,    grant_system, journal_entry,     ledger_system,   'journal_entry:sent_to_gl').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

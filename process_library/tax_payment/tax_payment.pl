:- module(process_library_tax_payment, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% tax_payment.pl — Accounting company suite (V1)
% ===========================================================================
% A disbursement sibling of procure_to_pay / payroll: a tax assessment is
% prepared, a tax return is generated and APPROVED by an independent finance
% manager before the tax payment is disbursed to the tax authority, and a
% journal_entry is posted to the general ledger.
%
% Control signature (disbursement class): an `approve` of the tax_return gates
% the payment — the analogue of payroll's approved payroll_run and P2P's approved
% three_way_match. Added (V2a strengthening) so the disbursement class has enough
% controlled siblings for cross-process anomaly detection to be measured, not
% anecdotal. Mirrors the payroll dataflow discipline: repairs bridge-free.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, tax_payment).
process_metadata(session, tax_payment).
process_metadata(title, 'Tax payment workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the tax payment workflow: prepare a tax assessment, generate a tax return, approve it independently, disburse the tax payment to the tax authority, and post a journal entry to the general ledger.').

process_model:process_goal(tax_payment, agent(tax_system), object(journal_entry), state('journal_entry:sent_to_gl')).
process_model:process_start_step(tax_payment, tx1).

% --- Actors ---
process_entity(tax_officer,     individual_person).
process_entity(accountant,      individual_person).
process_entity(finance_manager, individual_person).
process_entity(tax_system,      system_component).
process_entity(tax_authority,   organization).
process_entity(ledger_system,   system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(tax_assessment, artifact).
process_entity(tax_return,     artifact).
process_entity(tax_payment,    artifact).
process_entity(journal_entry,  artifact).

process_entity_context(tax_assessment, informational).
process_entity_context(tax_return,     informational).
process_entity_context(tax_payment,    informational).
process_entity_context(journal_entry,  informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 (Id, Pattern, Actor, Tool, Object, Aux, Result)
% The tax_return is routed to an independent finance manager who approves it
% BEFORE the tax_system disburses the payment (the disbursement-class control).
% ---------------------------------------------------------------------------
normalized_step(tx1,  generate, tax_officer,     tax_system, tax_assessment, accountant,      'tax_assessment:generated').
normalized_step(tx2,  send,     tax_officer,     tax_system, tax_assessment, accountant,      'tax_assessment:sent').
normalized_step(tx3,  receive,  accountant,      tax_system, tax_assessment, tax_officer,     'tax_assessment:received').
normalized_step(tx4,  generate, accountant,      tax_system, tax_return,     tax_assessment,  'tax_return:generated').
normalized_step(tx5,  send,     accountant,      tax_system, tax_return,     finance_manager, 'tax_return:sent').
normalized_step(tx6,  receive,  finance_manager, tax_system, tax_return,     accountant,      'tax_return:received').
normalized_step(tx7,  approve,  finance_manager, tax_system, tax_return,     tax_system,      'tax_return:approved').
normalized_step(tx8,  send,     finance_manager, tax_system, tax_return,     tax_system,      'tax_return:sent_to_tax_system').
normalized_step(tx9,  receive,  tax_system,      tax_system, tax_return,     finance_manager, 'tax_return:received_for_disbursement').
normalized_step(tx10, generate, tax_system,      tax_system, tax_payment,    tax_return,      'tax_payment:generated').
normalized_step(tx11, send,     tax_system,      tax_system, tax_payment,    tax_authority,   'tax_payment:sent').
normalized_step(tx12, receive,  tax_authority,   tax_system, tax_payment,    tax_system,      'tax_payment:received').
normalized_step(tx13, generate, tax_system,      tax_system, journal_entry,  tax_payment,     'journal_entry:generated').
normalized_step(tx14, send,     tax_system,      tax_system, journal_entry,  ledger_system,   'journal_entry:sent_to_gl').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

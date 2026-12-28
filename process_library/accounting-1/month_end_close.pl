:- module(process_library_month_end_close, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% month_end_close.pl — Accounting company suite (V1), capstone
% ===========================================================================
% The month-end close: the outputs of the sub-ledger processes are rolled up.
% It CONSUMES the shared `journal_entry` (from procure_to_pay / order_to_cash /
% payroll / expense_reimbursement) and the `reconciliation` (from
% bank_reconciliation), builds a trial balance, ties it out against the
% reconciliation (control), posts adjusting entries, and produces a financial
% statement that finance reviews and approves.
%
% This is the family's capstone: it references the sub-ledger + reconciliation
% outputs through the shared object vocabulary — the process-level analogue of a
% composite that invokes its sub-processes. Modelled in isolation it produces its
% own incoming journal_entry and reconciliation (inbound roll-ups), so it repairs
% bridge-free; the shared objects are the cross-process link.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, month_end_close).
process_metadata(session, month_end_close).
process_metadata(title, 'Month-end close workflow (accounting company suite, capstone)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the month-end close: roll up sub-ledger journal entries and the bank reconciliation, build and tie out a trial balance, post adjusting entries, and produce a financial statement reviewed and approved by finance.').

process_model:process_goal(month_end_close, agent(finance_manager), object(financial_statement), state('financial_statement:approved')).
process_model:process_start_step(month_end_close, mc1).

process_entity(accountant,           individual_person).
process_entity(finance_manager,      individual_person).
process_entity(ledger_system,        system_component).
process_entity(gl_system,            system_component).
process_entity(journal_entry,        artifact).
process_entity(reconciliation,       artifact).
process_entity(trial_balance,        artifact).
process_entity(adjusting_entry,      artifact).
process_entity(financial_statement,  artifact).

process_entity_context(journal_entry,       informational).
process_entity_context(reconciliation,      informational).
process_entity_context(trial_balance,       informational).
process_entity_context(adjusting_entry,     informational).
process_entity_context(financial_statement, informational).

normalized_step(mc1,  generate, ledger_system,   gl_system, journal_entry,       accountant,      'journal_entry:generated').
normalized_step(mc2,  send,     ledger_system,   gl_system, journal_entry,       accountant,      'journal_entry:sent').
normalized_step(mc3,  receive,  accountant,      gl_system, journal_entry,       ledger_system,   'journal_entry:received').
normalized_step(mc4,  generate, ledger_system,   gl_system, reconciliation,      accountant,      'reconciliation:generated').
normalized_step(mc5,  send,     ledger_system,   gl_system, reconciliation,      accountant,      'reconciliation:sent').
normalized_step(mc6,  receive,  accountant,      gl_system, reconciliation,      ledger_system,   'reconciliation:received').
normalized_step(mc7,  generate, accountant,      gl_system, trial_balance,       journal_entry,   'trial_balance:generated').
normalized_step(mc8,  compare,  accountant,      gl_system, trial_balance,       reconciliation,  'trial_balance:reconciled').
normalized_step(mc9,  generate, accountant,      gl_system, adjusting_entry,     trial_balance,   'adjusting_entry:generated').
normalized_step(mc10, compare,  accountant,      gl_system, trial_balance,       adjusting_entry, 'trial_balance:adjusted').
normalized_step(mc11, generate, accountant,      gl_system, financial_statement, trial_balance,   'financial_statement:generated').
normalized_step(mc12, send,     accountant,      gl_system, financial_statement, finance_manager, 'financial_statement:sent').
normalized_step(mc13, receive,  finance_manager, gl_system, financial_statement, accountant,      'financial_statement:received').
normalized_step(mc14, review,   finance_manager, gl_system, financial_statement, accountant,      'financial_statement:reviewed').
normalized_step(mc15, approve,  finance_manager, gl_system, financial_statement, accountant,      'financial_statement:approved').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

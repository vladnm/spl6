:- module(process_library_general_ledger_posting, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% general_ledger_posting.pl — Accounting company suite (V1)
% ===========================================================================
% The general-ledger posting workflow: the journal_entries produced by the
% sub-ledger processes (procure_to_pay, order_to_cash, payroll,
% expense_reimbursement) are posted to ledger accounts and rolled into a trial
% balance for review.
%
% Inter-referability: this process is the shared SINK of the family — its input
% object, `journal_entry`, is the terminal output of every transactional process
% in the suite. Modelled in isolation it produces its own incoming journal_entry
% (an inbound posting from a sub-ledger) so it repairs bridge-free; the shared
% `journal_entry` vocabulary is the cross-process link.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, general_ledger_posting).
process_metadata(session, general_ledger_posting).
process_metadata(title, 'General-ledger posting workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the general-ledger posting workflow: receive a journal entry from a sub-ledger, post it to a ledger account, roll it into a trial balance, and review the balance.').

process_model:process_goal(general_ledger_posting, agent(finance_manager), object(trial_balance), state('trial_balance:reviewed')).
process_model:process_start_step(general_ledger_posting, gl1).

process_entity(ledger_system,   system_component).
process_entity(gl_system,       system_component).
process_entity(accountant,      individual_person).
process_entity(finance_manager, individual_person).
process_entity(journal_entry,   artifact).
process_entity(ledger_account,  artifact).
process_entity(trial_balance,   artifact).

process_entity_context(journal_entry,  informational).
process_entity_context(ledger_account, informational).
process_entity_context(trial_balance,  informational).

normalized_step(gl1, generate, ledger_system,   gl_system, journal_entry,  accountant,     'journal_entry:generated').
normalized_step(gl2, send,     ledger_system,   gl_system, journal_entry,  accountant,     'journal_entry:sent').
normalized_step(gl3, receive,  accountant,      gl_system, journal_entry,  ledger_system,  'journal_entry:received').
normalized_step(gl4, generate, accountant,      gl_system, ledger_account, journal_entry,  'ledger_account:generated').
normalized_step(gl5, compare,  accountant,      gl_system, journal_entry,  ledger_account, 'journal_entry:posted').
normalized_step(gl6, generate, accountant,      gl_system, trial_balance,  ledger_account, 'trial_balance:generated').
normalized_step(gl7, send,     accountant,      gl_system, trial_balance,  finance_manager, 'trial_balance:sent').
normalized_step(gl8, receive,  finance_manager, gl_system, trial_balance,  accountant,     'trial_balance:received').
normalized_step(gl9, review,   finance_manager, gl_system, trial_balance,  ledger_account, 'trial_balance:reviewed').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

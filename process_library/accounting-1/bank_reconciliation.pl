:- module(process_library_bank_reconciliation, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% bank_reconciliation.pl — Accounting company suite (V1)
% ===========================================================================
% The bank reconciliation workflow: a bank statement is matched against the
% internal ledger record (the reconciliation control), a reconciliation is
% produced, reviewed, and approved. It closes the loop between the disbursements/
% receipts the sub-ledger processes post and the bank's own record — a
% cross-cutting control the month-end close depends on.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, bank_reconciliation).
process_metadata(session, bank_reconciliation).
process_metadata(title, 'Bank reconciliation workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the bank reconciliation workflow: obtain a bank statement, match it against the internal ledger record, produce a reconciliation, and review and approve it.').

process_model:process_goal(bank_reconciliation, agent(treasurer), object(reconciliation), state('reconciliation:approved')).
process_model:process_start_step(bank_reconciliation, br1).

process_entity(banking_system, system_component).
process_entity(ledger_system,  system_component).
process_entity(accountant,     individual_person).
process_entity(treasurer,      individual_person).
process_entity(bank_statement, artifact).
process_entity(ledger_record,  artifact).
process_entity(reconciliation, artifact).

process_entity_context(bank_statement, informational).
process_entity_context(ledger_record,  informational).
process_entity_context(reconciliation, informational).

normalized_step(br1, generate, banking_system, banking_system, bank_statement, accountant,     'bank_statement:generated').
normalized_step(br2, send,     banking_system, banking_system, bank_statement, accountant,     'bank_statement:sent').
normalized_step(br3, receive,  accountant,     banking_system, bank_statement, banking_system, 'bank_statement:received').
normalized_step(br4, generate, accountant,     ledger_system,  ledger_record,  accountant,     'ledger_record:generated').
normalized_step(br5, compare,  accountant,     ledger_system,  bank_statement, ledger_record,  'bank_statement:compared_to_ledger').
normalized_step(br6, generate, accountant,     ledger_system,  reconciliation, bank_statement, 'reconciliation:generated').
normalized_step(br7, send,     accountant,     ledger_system,  reconciliation, treasurer,      'reconciliation:sent').
normalized_step(br8, receive,  treasurer,      ledger_system,  reconciliation, accountant,     'reconciliation:received').
normalized_step(br9, review,   treasurer,      ledger_system,  reconciliation, accountant,     'reconciliation:reviewed').
normalized_step(br10, approve, treasurer,      ledger_system,  reconciliation, accountant,     'reconciliation:approved').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

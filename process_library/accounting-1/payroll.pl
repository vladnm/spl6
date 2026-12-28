:- module(process_library_payroll, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% payroll.pl — Accounting company suite (V1)
% ===========================================================================
% The payroll workflow: an employee timesheet is collected, a payroll run is
% computed and APPROVED (the control gate), salaries are disbursed, and a
% journal_entry is posted to the general ledger. Like P2P, the approval of the
% payroll run gates disbursement — a payment-bearing process WITH a control.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, payroll).
process_metadata(session, payroll).
process_metadata(title, 'Payroll workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the payroll control workflow: collect a timesheet, compute a payroll run, approve it (control gate), disburse salary payment, and post a journal entry to the general ledger.').

process_model:process_goal(payroll, agent(payroll_system), object(journal_entry), state('journal_entry:sent_to_gl')).
process_model:process_start_step(payroll, pay1).

process_entity(employee,        individual_person).
process_entity(payroll_officer, individual_person).
process_entity(finance_manager, individual_person).
process_entity(payroll_system,  system_component).
process_entity(ledger_system,   system_component).
process_entity(timesheet,       artifact).
process_entity(payroll_run,     artifact).
process_entity(salary_payment,  artifact).
process_entity(journal_entry,   artifact).

process_entity_context(timesheet,      informational).
process_entity_context(payroll_run,    informational).
process_entity_context(salary_payment, informational).
process_entity_context(journal_entry,  informational).

normalized_step(pay1,  generate, employee,        payroll_system, timesheet,      payroll_officer, 'timesheet:generated').
normalized_step(pay2,  send,     employee,        payroll_system, timesheet,      payroll_officer, 'timesheet:sent').
normalized_step(pay3,  receive,  payroll_officer, payroll_system, timesheet,      employee,        'timesheet:received').
normalized_step(pay4,  generate, payroll_officer, payroll_system, payroll_run,    timesheet,       'payroll_run:generated').
normalized_step(pay5,  send,     payroll_officer, payroll_system, payroll_run,    finance_manager, 'payroll_run:sent').
normalized_step(pay6,  receive,  finance_manager, payroll_system, payroll_run,    payroll_officer, 'payroll_run:received').
normalized_step(pay7,  approve,  finance_manager, payroll_system, payroll_run,    payroll_system,  'payroll_run:approved').
normalized_step(pay8,  send,     finance_manager, payroll_system, payroll_run,    payroll_system,  'payroll_run:sent_to_payroll').
normalized_step(pay9,  receive,  payroll_system,  payroll_system, payroll_run,    finance_manager, 'payroll_run:received_for_disbursement').
normalized_step(pay10, generate, payroll_system,  payroll_system, salary_payment, payroll_run,     'salary_payment:generated').
normalized_step(pay11, send,     payroll_system,  payroll_system, salary_payment, employee,        'salary_payment:sent').
normalized_step(pay12, receive,  employee,        payroll_system, salary_payment, payroll_system,  'salary_payment:received').
normalized_step(pay13, generate, payroll_system,  payroll_system, journal_entry,  salary_payment,  'journal_entry:generated').
normalized_step(pay14, send,     payroll_system,  payroll_system, journal_entry,  ledger_system,   'journal_entry:sent_to_gl').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

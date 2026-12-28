:- module(process_library_payroll_2, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% accounting-2/payroll.pl — WAND-taxonomy-grounded sibling of
% accounting-1/payroll.pl (domain payroll_2)
% ===========================================================================
% Same target workflow as the accounting-1 "original" but grounded in a SMALL
% slice of the WAND accounting taxonomy vocabulary (timesheet, payroll
% register, payroll run). See accounting-2/procure_to_pay.pl for the
% permission note (WAND, Inc. — Ross A. Leher, CEO).
%
% Control depth vs the original: adds timekeeping review + timesheet approval
% (hr_clerk / hr_manager), a payroll-register reconciliation + finance
% approval, a treasury authorisation DISTINCT from the disbursing
% treasury_analyst, and a controller review before GL posting.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, payroll_2).
process_metadata(session, payroll_2).
process_metadata(title, 'Payroll workflow (WAND taxonomy-grounded, accounting-2)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the WAND-taxonomy-grounded payroll control workflow: capture and approve a timesheet, generate and reconcile the payroll register, approve it at finance level, authorise the payroll run at treasury level, disburse salary payment, and post a reviewed journal entry to the general ledger.').

process_model:process_goal(payroll_2, agent(controller), object(journal_entry), state('journal_entry:sent_to_gl')).
process_model:process_start_step(payroll_2, pt1).

% --- Actors ---
process_entity(employee,         individual_person).
process_entity(hr_clerk,         individual_person).
process_entity(hr_manager,       individual_person).
process_entity(payroll_officer,  individual_person).
process_entity(finance_manager,  individual_person).
process_entity(treasurer,        individual_person).
process_entity(treasury_analyst, individual_person).
process_entity(controller,       individual_person).
process_entity(hr_system,        system_component).
process_entity(payroll_system,   system_component).
process_entity(banking_system,   system_component).
process_entity(ledger_system,    system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(timesheet,        artifact).
process_entity(payroll_register, artifact).
process_entity(payroll_run,      artifact).
process_entity(salary_payment,   artifact).
process_entity(journal_entry,    artifact).

process_entity_context(timesheet,        informational).
process_entity_context(payroll_register, informational).
process_entity_context(payroll_run,      informational).
process_entity_context(salary_payment,   informational).
process_entity_context(journal_entry,    informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% ---------------------------------------------------------------------------

% --- Timesheet capture + timekeeping review + approval ---
normalized_step(pt1,  generate, employee,         hr_system,      timesheet,        payroll_officer,'timesheet:generated').
normalized_step(pt2,  send,     employee,         hr_system,      timesheet,        hr_clerk,       'timesheet:sent').
normalized_step(pt3,  receive,  hr_clerk,         hr_system,      timesheet,        employee,       'timesheet:received').
normalized_step(pt4,  review,   hr_clerk,         hr_system,      timesheet,        employee,       'timesheet:hours_verified').
normalized_step(pt5,  send,     hr_clerk,         hr_system,      timesheet,        hr_manager,     'timesheet:sent_for_approval').
normalized_step(pt6,  receive,  hr_manager,       hr_system,      timesheet,        hr_clerk,       'timesheet:received_by_manager').
normalized_step(pt7,  approve,  hr_manager,       hr_system,      timesheet,        hr_clerk,       'timesheet:approved').

% --- Payroll register + reconciliation + payroll approval ---
normalized_step(pt8,  send,     hr_manager,       hr_system,      timesheet,        payroll_officer,'timesheet:sent_to_payroll').
normalized_step(pt9,  receive,  payroll_officer,  payroll_system, timesheet,        hr_manager,     'timesheet:received_by_payroll').
normalized_step(pt10, generate, payroll_officer,  payroll_system, payroll_register, timesheet,      'payroll_register:generated').
normalized_step(pt11, compare,  payroll_officer,  payroll_system, payroll_register, timesheet,      'payroll_register:reconciled').
normalized_step(pt12, send,     payroll_officer,  payroll_system, payroll_register, finance_manager,'payroll_register:sent_for_approval').
normalized_step(pt13, receive,  finance_manager,  payroll_system, payroll_register, payroll_officer,'payroll_register:received').
normalized_step(pt14, approve,  finance_manager,  payroll_system, payroll_register, payroll_officer,'payroll_register:approved').

% --- Payroll run + treasury authorisation (authoriser =/= disburser) ---
normalized_step(pt15, generate, payroll_officer,  payroll_system, payroll_run,      payroll_register,'payroll_run:generated').
normalized_step(pt16, send,     payroll_officer,  payroll_system, payroll_run,      treasurer,      'payroll_run:sent_for_authorisation').
normalized_step(pt17, receive,  treasurer,        banking_system, payroll_run,      payroll_officer,'payroll_run:received').
normalized_step(pt18, authorize, treasurer,       banking_system, payroll_run,      payroll_officer,'payroll_run:authorised').
normalized_step(pt19, send,     treasurer,        banking_system, payroll_run,      treasury_analyst,'payroll_run:authorisation_returned').
normalized_step(pt20, receive,  treasury_analyst, banking_system, payroll_run,      treasurer,      'payroll_run:received_authorised').

% --- Disbursement (by treasury analyst, distinct from authoriser) ---
normalized_step(pt21, generate, treasury_analyst, banking_system, salary_payment,   payroll_run,    'salary_payment:generated').
normalized_step(pt22, send,     treasury_analyst, banking_system, salary_payment,   employee,       'salary_payment:disbursed').
normalized_step(pt23, receive,  employee,         banking_system, salary_payment,   treasury_analyst,'salary_payment:received').

% --- Journal entry + controller review ---
normalized_step(pt24, generate, payroll_officer,  ledger_system,  journal_entry,    salary_payment, 'journal_entry:generated').
normalized_step(pt25, send,     payroll_officer,  ledger_system,  journal_entry,    controller,     'journal_entry:sent_for_review').
normalized_step(pt26, receive,  controller,       ledger_system,  journal_entry,    payroll_officer,'journal_entry:received').
normalized_step(pt27, review,   controller,       ledger_system,  journal_entry,    payroll_officer,'journal_entry:reviewed').
normalized_step(pt28, send,     controller,       ledger_system,  journal_entry,    ledger_system,  'journal_entry:sent_to_gl').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result), Actions).

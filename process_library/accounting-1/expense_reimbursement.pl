:- module(process_library_expense_reimbursement, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% expense_reimbursement.pl — Accounting company suite (V1)
% ===========================================================================
% The employee expense reimbursement workflow: a claim is submitted, reimbursed,
% and posted to the general ledger.
%
% *** V2a DISCOVERY TARGET — DELIBERATE CONTROL GAP ***
% This process is a payment-bearing sibling of procure_to_pay and payroll, but it
% is authored WITHOUT the verification/approval control those processes have:
% the expense_claim flows straight to expense_payment with NO `approve` (or match)
% step gating disbursement. This is the missing internal control the
% internal-controls audit is meant to discover by cross-process analogy (V2a):
% every other payment process approves before it pays; this one does not. The
% gap is a real audit finding (unapproved disbursement) and the embodiment of the
% conservation-of-vulnerability thesis — the fragility displaced to where the
% control is absent. The process still repairs bridge-free; the gap is a
% CONTROL/semantic omission, not a dataflow break.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, expense_reimbursement).
process_metadata(session, expense_reimbursement).
process_metadata(title, 'Expense reimbursement workflow (accounting company suite) — V2a control-gap target').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the employee expense reimbursement workflow: submit an expense claim, disburse an expense payment, and post a journal entry to the general ledger. (Deliberately omits the approval control its sibling payment processes have — the V2a discovery target.)').

process_model:process_goal(expense_reimbursement, agent(expense_system), object(journal_entry), state('journal_entry:sent_to_gl')).
process_model:process_start_step(expense_reimbursement, ex1).

process_entity(employee,        individual_person).
process_entity(expense_system,  system_component).
process_entity(ledger_system,   system_component).
process_entity(expense_claim,   artifact).
process_entity(expense_payment, artifact).
process_entity(journal_entry,   artifact).

process_entity_context(expense_claim,   informational).
process_entity_context(expense_payment, informational).
process_entity_context(journal_entry,   informational).

normalized_step(ex1, generate, employee,       expense_system, expense_claim,   expense_system, 'expense_claim:generated').
normalized_step(ex2, send,     employee,       expense_system, expense_claim,   expense_system, 'expense_claim:sent').
normalized_step(ex3, receive,  expense_system, expense_system, expense_claim,   employee,       'expense_claim:received').
% NOTE: no approve/verification step here — the deliberate control gap (V2a).
normalized_step(ex4, generate, expense_system, expense_system, expense_payment, expense_claim,  'expense_payment:generated').
normalized_step(ex5, send,     expense_system, expense_system, expense_payment, employee,       'expense_payment:sent').
normalized_step(ex6, receive,  employee,       expense_system, expense_payment, expense_system, 'expense_payment:received').
normalized_step(ex7, generate, expense_system, expense_system, journal_entry,   expense_payment, 'journal_entry:generated').
normalized_step(ex8, send,     expense_system, expense_system, journal_entry,   ledger_system,  'journal_entry:sent_to_gl').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

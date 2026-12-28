:- module(process_library_expense_reimbursement_2, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% accounting-2/expense_reimbursement.pl — WAND-taxonomy-grounded sibling of
% accounting-1/expense_reimbursement.pl (domain expense_reimbursement_2)
% ===========================================================================
% Same target workflow as the accounting-1 "original" (the V2a-strengthening
% control-gap TARGET — it deliberately has NO approval between claim and
% payment) but grounded in a SMALL slice of the WAND accounting taxonomy
% vocabulary. See accounting-2/procure_to_pay.pl for the permission note
% (WAND, Inc. — Ross A. Leher, CEO).
%
% Control depth vs the original: adds receipt validation, a policy-compliance
% check, a duplicate-claim check, a cost-centre-manager approval DISTINCT from
% the claimant, a finance-manager payment authorisation DISTINCT from the
% approver, and disbursement by AP (a fourth distinct role), plus a controller
% review before GL posting. This is exactly the missing control the V2a
% cross-process control-gap discovery flags in the accounting-1 sibling.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, expense_reimbursement_2).
process_metadata(session, expense_reimbursement_2).
process_metadata(title, 'Expense reimbursement workflow (WAND taxonomy-grounded, accounting-2)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the WAND-taxonomy-grounded expense-reimbursement control workflow: submit an expense report with receipts, validate and policy-check and duplicate-check it, approve it at cost-centre level, authorise it for payment at finance level, disburse via AP, and post a reviewed journal entry to the general ledger.').

process_model:process_goal(expense_reimbursement_2, agent(controller), object(journal_entry), state('journal_entry:sent_to_gl')).
process_model:process_start_step(expense_reimbursement_2, et1).

% --- Actors ---
process_entity(employee,            individual_person).
process_entity(finance_clerk,       individual_person).
process_entity(cost_center_manager, individual_person).
process_entity(finance_manager,     individual_person).
process_entity(ap_clerk,            individual_person).
process_entity(controller,          individual_person).
process_entity(portal,              system_component).
process_entity(erp_system,          system_component).
process_entity(ap_system,           system_component).
process_entity(banking_system,      system_component).
process_entity(ledger_system,       system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(expense_report,  artifact).
process_entity(expense_receipt, artifact).
process_entity(expense_payment, artifact).
process_entity(journal_entry,   artifact).

process_entity_context(expense_report,  informational).
process_entity_context(expense_receipt, informational).
process_entity_context(expense_payment, informational).
process_entity_context(journal_entry,   informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% ---------------------------------------------------------------------------

% --- Claim + receipts ---
normalized_step(et1,  generate, employee,            portal,        expense_report,  finance_clerk, 'expense_report:generated').
normalized_step(et2,  generate, employee,            portal,        expense_receipt, expense_report,'expense_receipt:generated').
normalized_step(et3,  send,     employee,            portal,        expense_report,  finance_clerk, 'expense_report:sent').
normalized_step(et4,  receive,  finance_clerk,       erp_system,    expense_report,  employee,      'expense_report:received').
normalized_step(et5,  send,     employee,            portal,        expense_receipt, finance_clerk, 'expense_receipt:sent').
normalized_step(et6,  receive,  finance_clerk,       erp_system,    expense_receipt, employee,      'expense_receipt:received').

% --- Controls: receipt validation, policy compliance, duplicate check ---
normalized_step(et7,  compare,  finance_clerk,       erp_system,    expense_report,  expense_receipt,'expense_report:receipts_validated').
normalized_step(et8,  review,   finance_clerk,       erp_system,    expense_report,  expense_receipt,'expense_report:policy_checked').
normalized_step(et9,  compare,  finance_clerk,       erp_system,    expense_receipt, expense_report,'expense_receipt:duplicate_checked').

% --- Cost-centre manager approval (distinct) ---
normalized_step(et10, send,     finance_clerk,       erp_system,    expense_report,  cost_center_manager,'expense_report:sent_for_approval').
normalized_step(et11, receive,  cost_center_manager, erp_system,    expense_report,  finance_clerk, 'expense_report:received_by_manager').
normalized_step(et12, approve,  cost_center_manager, erp_system,    expense_report,  finance_clerk, 'expense_report:approved').

% --- Finance authorisation for payment (distinct) ---
normalized_step(et13, send,     cost_center_manager, erp_system,    expense_report,  finance_manager,'expense_report:sent_to_finance').
normalized_step(et14, receive,  finance_manager,     erp_system,    expense_report,  cost_center_manager,'expense_report:received_by_finance').
normalized_step(et15, approve,  finance_manager,     erp_system,    expense_report,  cost_center_manager,'expense_report:authorised_for_payment').

% --- Disbursement by AP (distinct payer) ---
normalized_step(et16, send,     finance_manager,     erp_system,    expense_report,  ap_clerk,      'expense_report:sent_to_ap').
normalized_step(et17, receive,  ap_clerk,            ap_system,     expense_report,  finance_manager,'expense_report:received_by_ap').
normalized_step(et18, generate, ap_clerk,            banking_system,expense_payment, expense_report,'expense_payment:generated').
normalized_step(et19, send,     ap_clerk,            banking_system,expense_payment, employee,      'expense_payment:disbursed').
normalized_step(et20, receive,  employee,            banking_system,expense_payment, ap_clerk,      'expense_payment:received').

% --- Journal entry + controller review ---
normalized_step(et21, generate, ap_clerk,            ledger_system, journal_entry,   expense_payment,'journal_entry:generated').
normalized_step(et22, send,     ap_clerk,            ledger_system, journal_entry,   controller,    'journal_entry:sent_for_review').
normalized_step(et23, receive,  controller,          ledger_system, journal_entry,   ap_clerk,      'journal_entry:received').
normalized_step(et24, review,   controller,          ledger_system, journal_entry,   ap_clerk,      'journal_entry:reviewed').
normalized_step(et25, send,     controller,          ledger_system, journal_entry,   ledger_system, 'journal_entry:sent_to_gl').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result), Actions).

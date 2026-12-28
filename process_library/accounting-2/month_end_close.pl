:- module(process_library_month_end_close_2, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% accounting-2/month_end_close.pl — WAND-taxonomy-grounded sibling of
% accounting-1/month_end_close.pl (domain month_end_close_2)
% ===========================================================================
% Same target workflow as the accounting-1 "original" capstone but grounded in
% a SMALL slice of the WAND accounting taxonomy vocabulary. See
% accounting-2/procure_to_pay.pl for the permission note (WAND, Inc. — Ross A.
% Leher, CEO). Newly authored (no direct _wand_experiment ancestor) to reach
% 10/10 parity with accounting-1.
%
% Control depth vs the original: adds an INDEPENDENT controller review of the
% trial balance BEFORE adjusting entries are posted (segregating preparer from
% reviewer at the trial-balance stage, not just at the financial-statement
% stage), and a CFO final approval after finance's review — the original has
% only one reviewer/approver (finance_manager) at the very end.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, month_end_close_2).
process_metadata(session, month_end_close_2).
process_metadata(title, 'Month-end close workflow (WAND taxonomy-grounded, accounting-2, capstone)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the WAND-taxonomy-grounded month-end close: roll up sub-ledger journal entries and the bank reconciliation, build and tie out a trial balance, have it independently reviewed by the controller, post adjusting entries, produce a financial statement reviewed by finance, and approved by the CFO.').

process_model:process_goal(month_end_close_2, agent(cfo), object(financial_statement), state('financial_statement:approved')).
process_model:process_start_step(month_end_close_2, mc1).

% --- Actors ---
process_entity(accountant,      individual_person).
process_entity(controller,      individual_person).
process_entity(finance_manager, individual_person).
process_entity(cfo,             individual_person).
process_entity(ledger_system,   system_component).
process_entity(gl_system,       system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(journal_entry,       artifact).
process_entity(reconciliation,      artifact).
process_entity(trial_balance,       artifact).
process_entity(adjusting_entry,     artifact).
process_entity(financial_statement, artifact).

process_entity_context(journal_entry,       informational).
process_entity_context(reconciliation,      informational).
process_entity_context(trial_balance,       informational).
process_entity_context(adjusting_entry,     informational).
process_entity_context(financial_statement, informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% ---------------------------------------------------------------------------

normalized_step(mc1,  generate, ledger_system,   gl_system, journal_entry,       accountant,      'journal_entry:generated').
normalized_step(mc2,  send,     ledger_system,   gl_system, journal_entry,       accountant,      'journal_entry:sent').
normalized_step(mc3,  receive,  accountant,      gl_system, journal_entry,       ledger_system,   'journal_entry:received').
normalized_step(mc4,  generate, ledger_system,   gl_system, reconciliation,      accountant,      'reconciliation:generated').
normalized_step(mc5,  send,     ledger_system,   gl_system, reconciliation,      accountant,      'reconciliation:sent').
normalized_step(mc6,  receive,  accountant,      gl_system, reconciliation,      ledger_system,   'reconciliation:received').
normalized_step(mc7,  generate, accountant,      gl_system, trial_balance,       journal_entry,   'trial_balance:generated').
normalized_step(mc8,  compare,  accountant,      gl_system, trial_balance,       reconciliation,  'trial_balance:tied_out').
normalized_step(mc9,  send,     accountant,      gl_system, trial_balance,       controller,      'trial_balance:sent_for_review').
normalized_step(mc10, receive,  controller,      gl_system, trial_balance,       accountant,      'trial_balance:received').
normalized_step(mc11, review,   controller,      gl_system, trial_balance,       accountant,      'trial_balance:reviewed').
normalized_step(mc12, send,     controller,      gl_system, trial_balance,       accountant,      'trial_balance:returned').
normalized_step(mc13, receive,  accountant,      gl_system, trial_balance,       controller,      'trial_balance:received_back').
normalized_step(mc14, generate, accountant,      gl_system, adjusting_entry,     trial_balance,   'adjusting_entry:generated').
normalized_step(mc15, compare,  accountant,      gl_system, trial_balance,       adjusting_entry, 'trial_balance:adjusted').
normalized_step(mc16, generate, accountant,      gl_system, financial_statement, trial_balance,   'financial_statement:generated').
normalized_step(mc17, send,     accountant,      gl_system, financial_statement, finance_manager, 'financial_statement:sent').
normalized_step(mc18, receive,  finance_manager, gl_system, financial_statement, accountant,      'financial_statement:received').
normalized_step(mc19, review,   finance_manager, gl_system, financial_statement, accountant,      'financial_statement:reviewed').
normalized_step(mc20, send,     finance_manager, gl_system, financial_statement, cfo,             'financial_statement:sent_for_approval').
normalized_step(mc21, receive,  cfo,             gl_system, financial_statement, finance_manager, 'financial_statement:received').
normalized_step(mc22, approve,  cfo,             gl_system, financial_statement, finance_manager, 'financial_statement:approved').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result), Actions).

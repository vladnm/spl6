:- module(process_library_general_ledger_posting_2, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% accounting-2/general_ledger_posting.pl — WAND-taxonomy-grounded sibling of
% accounting-1/general_ledger_posting.pl (domain general_ledger_posting_2)
% ===========================================================================
% Same target workflow as the accounting-1 "original" but grounded in a SMALL
% slice of the WAND accounting taxonomy vocabulary (ledger account, trial
% balance). See accounting-2/procure_to_pay.pl for the permission note
% (WAND, Inc. — Ross A. Leher, CEO).
%
% This is the shared SINK of the accounting-2 family: the journal_entry
% produced by procure_to_pay_2 / order_to_cash_2 / expense_reimbursement_2 /
% payroll_2 is the shared object this process consumes (modelled in isolation
% it produces its own inbound journal_entry so it repairs bridge-free).
% Control depth vs the original: adds a distinct posting match, a tie-out
% compare, a controller review, AND a CFO approval before the trial balance is
% closed — a deeper close-control chain than the original's single
% finance-manager review.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, general_ledger_posting_2).
process_metadata(session, general_ledger_posting_2).
process_metadata(title, 'General-ledger posting workflow (WAND taxonomy-grounded, accounting-2)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the WAND-taxonomy-grounded general-ledger posting workflow: consolidate a journal entry from a sub-ledger, post and match it to a ledger account, build and tie out a trial balance, review it at controller level, and close it under CFO approval.').

process_model:process_goal(general_ledger_posting_2, agent(cfo), object(trial_balance), state('trial_balance:closed')).
process_model:process_start_step(general_ledger_posting_2, gl1).

% --- Actors ---
process_entity(gl_accountant, individual_person).
process_entity(controller,    individual_person).
process_entity(cfo,           individual_person).
process_entity(ledger_system, system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(journal_entry,   artifact).
process_entity(ledger_account,  artifact).
process_entity(trial_balance,   artifact).

process_entity_context(journal_entry,  informational).
process_entity_context(ledger_account, informational).
process_entity_context(trial_balance,  informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% gl1-gl3 model the inbound journal_entry as a generate->send->receive hop from
% the ledger system (the accounting-2 sub-ledger family posting into this hub)
% to the gl_accountant — the same shared-object backbone convention as the
% accounting-1 original (general_ledger_posting.pl gl1-gl3).
% ---------------------------------------------------------------------------

normalized_step(gl1,  generate, ledger_system, ledger_system, journal_entry,  gl_accountant,  'journal_entry:posted_by_subledger').
normalized_step(gl2,  send,     ledger_system, ledger_system, journal_entry,  gl_accountant,  'journal_entry:sent_for_consolidation').
normalized_step(gl3,  receive,  gl_accountant, ledger_system, journal_entry,  ledger_system,  'journal_entry:consolidated').
normalized_step(gl4,  generate, gl_accountant, ledger_system, ledger_account, journal_entry,  'ledger_account:posted').
normalized_step(gl5,  compare,  gl_accountant, ledger_system, ledger_account, journal_entry,  'ledger_account:posting_matched').
normalized_step(gl6,  generate, gl_accountant, ledger_system, trial_balance,  ledger_account, 'trial_balance:generated').
normalized_step(gl7,  compare,  gl_accountant, ledger_system, trial_balance,  ledger_account, 'trial_balance:tied_out').
normalized_step(gl8,  send,     gl_accountant, ledger_system, trial_balance,  controller,     'trial_balance:sent_for_review').
normalized_step(gl9,  receive,  controller,    ledger_system, trial_balance,  gl_accountant,  'trial_balance:received').
normalized_step(gl10, review,   controller,    ledger_system, trial_balance,  gl_accountant,  'trial_balance:reviewed').
normalized_step(gl11, send,     controller,    ledger_system, trial_balance,  cfo,            'trial_balance:sent_for_approval').
normalized_step(gl12, receive,  cfo,           ledger_system, trial_balance,  controller,     'trial_balance:received_by_cfo').
normalized_step(gl13, approve,  cfo,           ledger_system, trial_balance,  controller,     'trial_balance:approved').
normalized_step(gl14, send,     cfo,           ledger_system, trial_balance,  gl_accountant,  'trial_balance:closed').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result), Actions).

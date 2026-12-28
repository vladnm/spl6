:- module(process_library_bank_reconciliation_2, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% accounting-2/bank_reconciliation.pl — WAND-taxonomy-grounded sibling of
% accounting-1/bank_reconciliation.pl (domain bank_reconciliation_2)
% ===========================================================================
% Same target workflow as the accounting-1 "original" but grounded in a SMALL
% slice of the WAND accounting taxonomy vocabulary (reconciling items /
% outstanding-item investigation). See accounting-2/procure_to_pay.pl for the
% permission note (WAND, Inc. — Ross A. Leher, CEO). Newly authored (no direct
% _wand_experiment ancestor) to reach 10/10 parity with accounting-1.
%
% Control depth vs the original: adds a dedicated preparer role
% (reconciliation_analyst) distinct from the reviewer, an explicit reconciling-
% item investigation step, and a THIRD independent sign-off (controller) after
% the treasurer's review — the original has only one reviewer (treasurer) who
% both reviews and approves.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, bank_reconciliation_2).
process_metadata(session, bank_reconciliation_2).
process_metadata(title, 'Bank reconciliation workflow (WAND taxonomy-grounded, accounting-2)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the WAND-taxonomy-grounded bank reconciliation workflow: obtain a bank statement, match it against the internal ledger record, investigate reconciling items, produce a reconciliation, have it independently reviewed by treasury, and signed off by the controller.').

process_model:process_goal(bank_reconciliation_2, agent(controller), object(reconciliation), state('reconciliation:approved')).
process_model:process_start_step(bank_reconciliation_2, br1).

% --- Actors ---
process_entity(banking_system,          system_component).
process_entity(ledger_system,           system_component).
process_entity(reconciliation_analyst,  individual_person).
process_entity(treasurer,               individual_person).
process_entity(controller,              individual_person).

% --- Objects (all informational accounting artifacts) ---
process_entity(bank_statement,   artifact).
process_entity(ledger_record,    artifact).
process_entity(reconciling_item, artifact).
process_entity(reconciliation,   artifact).

process_entity_context(bank_statement,   informational).
process_entity_context(ledger_record,    informational).
process_entity_context(reconciling_item, informational).
process_entity_context(reconciliation,   informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% ---------------------------------------------------------------------------

normalized_step(br1,  generate, banking_system,         banking_system, bank_statement,   reconciliation_analyst, 'bank_statement:generated').
normalized_step(br2,  send,     banking_system,         banking_system, bank_statement,   reconciliation_analyst, 'bank_statement:sent').
normalized_step(br3,  receive,  reconciliation_analyst, banking_system, bank_statement,   banking_system,         'bank_statement:received').
normalized_step(br4,  generate, reconciliation_analyst, ledger_system,  ledger_record,    bank_statement,         'ledger_record:generated').
normalized_step(br5,  compare,  reconciliation_analyst, ledger_system,  bank_statement,   ledger_record,          'bank_statement:compared_to_ledger').
normalized_step(br6,  generate, reconciliation_analyst, ledger_system,  reconciling_item, bank_statement,         'reconciling_item:generated').
normalized_step(br7,  compare,  reconciliation_analyst, ledger_system,  reconciling_item, ledger_record,          'reconciling_item:investigated').
normalized_step(br8,  generate, reconciliation_analyst, ledger_system,  reconciliation,   reconciling_item,       'reconciliation:generated').
normalized_step(br9,  send,     reconciliation_analyst, ledger_system,  reconciliation,   treasurer,              'reconciliation:sent').
normalized_step(br10, receive,  treasurer,              ledger_system,  reconciliation,   reconciliation_analyst, 'reconciliation:received').
normalized_step(br11, review,   treasurer,              ledger_system,  reconciliation,   reconciliation_analyst, 'reconciliation:reviewed').
normalized_step(br12, send,     treasurer,              ledger_system,  reconciliation,   controller,             'reconciliation:sent_for_signoff').
normalized_step(br13, receive,  controller,             ledger_system,  reconciliation,   treasurer,              'reconciliation:received').
normalized_step(br14, approve,  controller,             ledger_system,  reconciliation,   treasurer,              'reconciliation:approved').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result), Actions).

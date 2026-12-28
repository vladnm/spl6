:- module(process_library_procure_to_pay, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% procure_to_pay.pl — Accounting company suite (V1), process 1 of the family
% ===========================================================================
% The procure-to-pay (P2P) workflow: a requisition is approved, a purchase order
% is raised to a vendor, goods are received, the vendor invoice is THREE-WAY
% MATCHED against the PO and the goods receipt, payment is APPROVED, disbursed,
% and a journal_entry is posted to the general ledger.
%
% Inter-referability (the V1 thesis): P2P terminates by producing a
% `journal_entry` — the shared object the general_ledger_posting process consumes
% and the month-end close rolls up. The 3-way-match control (a `three_way_match`
% object gating payment) is the control the internal-controls audit checks across
% the payment-bearing processes (V2a: discover a process missing the analogous
% control by cross-process analogy).
%
% Every object is produced upstream by a creation verb before it is consumed, so
% repair inserts ZERO bridges (the generate -> send -> receive dataflow pattern).
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, procure_to_pay).
process_metadata(session, procure_to_pay).
process_metadata(title, 'Procure-to-pay workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the procure-to-pay control workflow: approve a purchase requisition, raise a purchase order, receive goods, three-way match the vendor invoice against the PO and receipt, approve and disburse payment, and post a journal entry to the general ledger.').

process_model:process_goal(procure_to_pay, agent(ap_system), object(journal_entry), state('journal_entry:sent_to_gl')).
process_model:process_start_step(procure_to_pay, pr1).

% --- Actors ---
process_entity(procurement_officer, individual_person).
process_entity(finance_manager,     individual_person).
process_entity(ap_clerk,            individual_person).
process_entity(receiving_clerk,     individual_person).
process_entity(vendor,              organization).
process_entity(ap_system,           system_component).
process_entity(erp_system,          system_component).
process_entity(ledger_system,       system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(purchase_requisition, artifact).
process_entity(purchase_order,       artifact).
process_entity(goods_receipt,        artifact).
process_entity(vendor_invoice,       artifact).
process_entity(three_way_match,      artifact).
process_entity(payment,              artifact).
process_entity(journal_entry,        artifact).
% Work 7 B2 (2026-11-11): entities used in the step slots with no declared class
process_entity(procurement_system, system_component).

process_entity_context(purchase_requisition, informational).
process_entity_context(purchase_order,       informational).
process_entity_context(goods_receipt,        informational).
process_entity_context(vendor_invoice,       informational).
process_entity_context(three_way_match,      informational).
process_entity_context(payment,              informational).
process_entity_context(journal_entry,        informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% The AP clerk is the document hub: the purchase order, goods receipt, and vendor
% invoice are all delivered to (received by) the clerk before the three-way match,
% so every compared object is held by the comparing actor — the repair is a
% bridge-free fixpoint (mirrors the fraud_detection dataflow discipline).
% ---------------------------------------------------------------------------
normalized_step(pr1,  generate, procurement_officer, procurement_system, purchase_requisition, finance_manager,      'purchase_requisition:generated').
normalized_step(pr2,  send,     procurement_officer, procurement_system, purchase_requisition, finance_manager,      'purchase_requisition:sent').
normalized_step(pr3,  receive,  finance_manager,     erp_system,         purchase_requisition, procurement_officer,  'purchase_requisition:received').
normalized_step(pr4,  approve,  finance_manager,     erp_system,         purchase_requisition, procurement_officer,  'purchase_requisition:approved').
normalized_step(pr5,  generate, procurement_officer, procurement_system, purchase_order,       purchase_requisition, 'purchase_order:generated').
normalized_step(pr6,  send,     procurement_officer, procurement_system, purchase_order,       ap_clerk,             'purchase_order:sent').
normalized_step(pr7,  receive,  ap_clerk,            ap_system,          purchase_order,       procurement_officer,  'purchase_order:received').
normalized_step(pr8,  generate, vendor,              vendor,             vendor_invoice,       vendor,               'vendor_invoice:generated').
normalized_step(pr9,  send,     vendor,              vendor,             vendor_invoice,       ap_clerk,             'vendor_invoice:sent').
normalized_step(pr10, receive,  ap_clerk,            ap_system,          vendor_invoice,       vendor,               'vendor_invoice:received').
normalized_step(pr11, generate, receiving_clerk,     erp_system,         goods_receipt,        vendor,               'goods_receipt:generated').
normalized_step(pr12, send,     receiving_clerk,     erp_system,         goods_receipt,        ap_clerk,             'goods_receipt:sent').
normalized_step(pr13, receive,  ap_clerk,            ap_system,          goods_receipt,        receiving_clerk,      'goods_receipt:received').
normalized_step(pr14, compare,  ap_clerk,            ap_system,          purchase_order,       goods_receipt,        'purchase_order:compared_to_receipt').
normalized_step(pr15, compare,  ap_clerk,            ap_system,          vendor_invoice,       purchase_order,       'vendor_invoice:compared_to_order').
normalized_step(pr16, generate, ap_clerk,            ap_system,          three_way_match,      vendor_invoice,       'three_way_match:generated').
normalized_step(pr17, send,     ap_clerk,            ap_system,          three_way_match,      finance_manager,      'three_way_match:sent').
normalized_step(pr18, receive,  finance_manager,     erp_system,         three_way_match,      ap_clerk,             'three_way_match:received').
normalized_step(pr19, approve,  finance_manager,     erp_system,         three_way_match,      ap_system,            'three_way_match:approved_for_payment').
normalized_step(pr20, send,     finance_manager,     erp_system,         three_way_match,      ap_system,            'three_way_match:sent_to_ap').
normalized_step(pr21, receive,  ap_system,           ap_system,          three_way_match,      finance_manager,      'three_way_match:received_by_ap').
normalized_step(pr22, generate, ap_system,           ap_system,          payment,              three_way_match,      'payment:generated').
normalized_step(pr23, send,     ap_system,           ap_system,          payment,              vendor,               'payment:sent').
normalized_step(pr24, receive,  vendor,              vendor,             payment,              ap_system,            'payment:received').
normalized_step(pr25, generate, ap_system,           ap_system,          journal_entry,        payment,              'journal_entry:generated').
normalized_step(pr26, send,     ap_system,           ap_system,          journal_entry,        ledger_system,        'journal_entry:sent_to_gl').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

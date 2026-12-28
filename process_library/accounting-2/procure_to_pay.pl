:- module(process_library_procure_to_pay_2, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% accounting-2/procure_to_pay.pl — WAND-taxonomy-grounded sibling of
% accounting-1/procure_to_pay.pl (domain procure_to_pay_2)
% ===========================================================================
% Same target workflow as the accounting-1 "original" (plain-prompt Copilot-
% authored process) but grounded in a SMALL slice of the WAND accounting
% taxonomy vocabulary (vendor master record, requisition, three-way match,
% payment run, remittance advice, cash disbursement journal). Used by
% GitHub/publication research comparing un-grounded vs taxonomy-grounded
% workflow generation (see docs/wand_taxonomy_grounding.md).
%
% Permission: WAND, Inc. (Ross A. Leher, CEO) gave written permission to publish
% research on the USE of the WAND taxonomy in this application. The taxonomy
% itself is NOT reproduced here or anywhere in this repo — only this small,
% derived object/role vocabulary, exactly as the permission scopes it.
%
% Control depth vs the accounting-1 original: adds an independent vendor-master
% approval, invoice coding + duplicate check, three-way match, a distinct
% payment approver (finance_manager) AND a distinct treasury authoriser+
% disburser (treasurer / treasury_analyst), plus a controller review before GL
% posting. Every object is produced upstream and routed to its comparing/
% approving actor before use, so repair is a bridge-free fixpoint (mirrors the
% accounting-1 sibling).
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, procure_to_pay_2).
process_metadata(session, procure_to_pay_2).
process_metadata(title, 'Procure-to-pay workflow (WAND taxonomy-grounded, accounting-2)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the WAND-taxonomy-grounded procure-to-pay control workflow: validate the vendor master record, approve a requisition, raise and approve a purchase order, receive goods against a goods receipt note, code and duplicate-check the vendor invoice, three-way match it, approve payment, authorise and disburse via treasury, and post a reviewed journal entry to the general ledger.').

process_model:process_goal(procure_to_pay_2, agent(controller), object(journal_entry), state('journal_entry:sent_to_gl')).
process_model:process_start_step(procure_to_pay_2, tb1).

% --- Actors ---
process_entity(vendor_master_analyst, individual_person).
process_entity(finance_manager,       individual_person).
process_entity(cost_center_manager,   individual_person).
process_entity(procurement_officer,   individual_person).
process_entity(ap_clerk,              individual_person).
process_entity(receiving_clerk,       individual_person).
process_entity(treasury_analyst,      individual_person).
process_entity(treasurer,             individual_person).
process_entity(controller,            individual_person).
process_entity(vendor,                organization).
process_entity(erp_system,            system_component).
process_entity(procurement_system,    system_component).
process_entity(ap_system,             system_component).
process_entity(banking_system,        system_component).
process_entity(ledger_system,         system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(vendor_master_record,       artifact).
process_entity(purchase_requisition,       artifact).
process_entity(purchase_order,             artifact).
process_entity(goods_receipt_note,         artifact).
process_entity(vendor_invoice,             artifact).
process_entity(invoice_coding,             artifact).
process_entity(three_way_match,            artifact).
process_entity(payment_run,                artifact).
process_entity(payment,                    artifact).
process_entity(remittance_advice,          artifact).
process_entity(cash_disbursement_journal,  artifact).
process_entity(journal_entry,              artifact).

process_entity_context(vendor_master_record,      informational).
process_entity_context(purchase_requisition,      informational).
process_entity_context(purchase_order,            informational).
process_entity_context(goods_receipt_note,        informational).
process_entity_context(vendor_invoice,            informational).
process_entity_context(invoice_coding,             informational).
process_entity_context(three_way_match,           informational).
process_entity_context(payment_run,               informational).
process_entity_context(payment,                   informational).
process_entity_context(remittance_advice,         informational).
process_entity_context(cash_disbursement_journal, informational).
process_entity_context(journal_entry,             informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% ---------------------------------------------------------------------------

% --- Vendor master validation (control: vendor onboarding, distinct approver) ---
normalized_step(tb1,  generate, vendor_master_analyst, erp_system,     vendor_master_record, vendor,                'vendor_master_record:generated').
normalized_step(tb2,  compare,  vendor_master_analyst, erp_system,     vendor_master_record, vendor,                'vendor_master_record:validated').
normalized_step(tb3,  send,     vendor_master_analyst, erp_system,     vendor_master_record, finance_manager,       'vendor_master_record:sent').
normalized_step(tb4,  receive,  finance_manager,       erp_system,     vendor_master_record, vendor_master_analyst, 'vendor_master_record:received').
normalized_step(tb5,  approve,  finance_manager,       erp_system,     vendor_master_record, vendor_master_analyst, 'vendor_master_record:approved').

% --- Purchase requisition (control: requisition approval; requester =/= approver) ---
normalized_step(tb6,  generate, cost_center_manager,   erp_system,     purchase_requisition, finance_manager,       'purchase_requisition:generated').
normalized_step(tb7,  send,     cost_center_manager,   erp_system,     purchase_requisition, finance_manager,       'purchase_requisition:sent').
normalized_step(tb8,  receive,  finance_manager,       erp_system,     purchase_requisition, cost_center_manager,   'purchase_requisition:received').
normalized_step(tb9,  approve,  finance_manager,       erp_system,     purchase_requisition, cost_center_manager,   'purchase_requisition:approved').

% --- Purchase order (control: PO approval; raised by procurement, distinct from requester) ---
normalized_step(tb10, generate, procurement_officer,   procurement_system, purchase_order,   purchase_requisition,  'purchase_order:generated').
normalized_step(tb11, send,     procurement_officer,   procurement_system, purchase_order,   finance_manager,       'purchase_order:sent_for_approval').
normalized_step(tb12, receive,  finance_manager,       erp_system,     purchase_order,       procurement_officer,   'purchase_order:received').
normalized_step(tb13, approve,  finance_manager,       erp_system,     purchase_order,       procurement_officer,   'purchase_order:approved').
normalized_step(tb14, send,     procurement_officer,   procurement_system, purchase_order,   vendor,                'purchase_order:issued_to_vendor').
normalized_step(tb15, receive,  vendor,                vendor,         purchase_order,       procurement_officer,   'purchase_order:received_by_vendor').
normalized_step(tb16, send,     procurement_officer,   procurement_system, purchase_order,   ap_clerk,              'purchase_order:sent_to_ap').
normalized_step(tb17, receive,  ap_clerk,              ap_system,      purchase_order,       procurement_officer,   'purchase_order:received_by_ap').

% --- Goods receipt note (control: independent receipt confirmation) ---
normalized_step(tb18, generate, receiving_clerk,       erp_system,     goods_receipt_note,   vendor,                'goods_receipt_note:generated').
normalized_step(tb19, send,     receiving_clerk,       erp_system,     goods_receipt_note,   ap_clerk,              'goods_receipt_note:sent').
normalized_step(tb20, receive,  ap_clerk,              ap_system,      goods_receipt_note,   receiving_clerk,       'goods_receipt_note:received').

% --- Vendor invoice + coding + duplicate check (controls: coding review, duplicate detection) ---
normalized_step(tb21, generate, vendor,                vendor,         vendor_invoice,       vendor,                'vendor_invoice:generated').
normalized_step(tb22, send,     vendor,                vendor,         vendor_invoice,       ap_clerk,              'vendor_invoice:sent').
normalized_step(tb23, receive,  ap_clerk,              ap_system,      vendor_invoice,       vendor,                'vendor_invoice:received').
normalized_step(tb24, generate, ap_clerk,              ap_system,      invoice_coding,       vendor_invoice,        'invoice_coding:generated').
normalized_step(tb25, review,   ap_clerk,              ap_system,      invoice_coding,       vendor_invoice,        'invoice_coding:reviewed').
normalized_step(tb26, compare,  ap_clerk,              ap_system,      vendor_invoice,       vendor_master_record,  'vendor_invoice:duplicate_checked').

% --- Three-way match (control: PO vs goods receipt vs invoice) ---
normalized_step(tb27, compare,  ap_clerk,              ap_system,      purchase_order,       goods_receipt_note,    'purchase_order:matched_to_receipt').
normalized_step(tb28, compare,  ap_clerk,              ap_system,      vendor_invoice,       purchase_order,        'vendor_invoice:matched_to_order').
normalized_step(tb29, generate, ap_clerk,              ap_system,      three_way_match,      vendor_invoice,        'three_way_match:generated').

% --- Payment approval (control: distinct approver authorises the match for payment) ---
normalized_step(tb30, send,     ap_clerk,              ap_system,      three_way_match,      finance_manager,       'three_way_match:sent_for_approval').
normalized_step(tb31, receive,  finance_manager,       erp_system,     three_way_match,      ap_clerk,              'three_way_match:received').
normalized_step(tb32, approve,  finance_manager,       erp_system,     three_way_match,      ap_clerk,              'three_way_match:approved_for_payment').

% --- Payment run + treasury authorisation (control: treasury authorises; SoD from approver) ---
normalized_step(tb33, send,     finance_manager,       erp_system,     three_way_match,      treasury_analyst,      'three_way_match:sent_to_treasury').
normalized_step(tb34, receive,  treasury_analyst,      banking_system, three_way_match,      finance_manager,       'three_way_match:received_by_treasury').
normalized_step(tb35, generate, treasury_analyst,      banking_system, payment_run,          three_way_match,       'payment_run:generated').
normalized_step(tb36, send,     treasury_analyst,      banking_system, payment_run,          treasurer,             'payment_run:sent_for_authorisation').
normalized_step(tb37, receive,  treasurer,             banking_system, payment_run,          treasury_analyst,      'payment_run:received').
normalized_step(tb38, authorize, treasurer,            banking_system, payment_run,          treasury_analyst,      'payment_run:authorised').
normalized_step(tb39, send,     treasurer,             banking_system, payment_run,          treasury_analyst,      'payment_run:authorisation_returned').
normalized_step(tb40, receive,  treasury_analyst,      banking_system, payment_run,          treasurer,             'payment_run:received_authorised').

% --- Disbursement + remittance advice (SoD: disbursed by analyst, NOT the authoriser) ---
normalized_step(tb41, generate, treasury_analyst,      banking_system, payment,              payment_run,           'payment:generated').
normalized_step(tb42, send,     treasury_analyst,      banking_system, payment,              vendor,                'payment:disbursed').
normalized_step(tb43, receive,  vendor,                vendor,         payment,              treasury_analyst,      'payment:received').
normalized_step(tb44, generate, treasury_analyst,      banking_system, remittance_advice,    payment,               'remittance_advice:generated').
normalized_step(tb45, send,     treasury_analyst,      banking_system, remittance_advice,    vendor,                'remittance_advice:sent').

% --- Cash disbursement journal + journal entry + controller review ---
normalized_step(tb46, generate, treasury_analyst,      banking_system, cash_disbursement_journal, payment,          'cash_disbursement_journal:generated').
normalized_step(tb47, generate, ap_clerk,              ledger_system,  journal_entry,        payment,               'journal_entry:generated').
normalized_step(tb48, send,     ap_clerk,              ledger_system,  journal_entry,        controller,            'journal_entry:sent_for_review').
normalized_step(tb49, receive,  controller,            ledger_system,  journal_entry,        ap_clerk,              'journal_entry:received').
normalized_step(tb50, review,   controller,            ledger_system,  journal_entry,        ap_clerk,              'journal_entry:reviewed').
normalized_step(tb51, send,     controller,            ledger_system,  journal_entry,        ledger_system,         'journal_entry:sent_to_gl').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

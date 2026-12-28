:- module(process_library_order_to_cash_2, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% accounting-2/order_to_cash.pl — WAND-taxonomy-grounded sibling of
% accounting-1/order_to_cash.pl (domain order_to_cash_2)
% ===========================================================================
% Same target workflow as the accounting-1 "original" but grounded in a SMALL
% slice of the WAND accounting taxonomy vocabulary (credit check, delivery
% note, sales invoice, customer receipt). See accounting-2/procure_to_pay.pl
% for the permission note (WAND, Inc. — Ross A. Leher, CEO — written permission
% to publish research on the USE of the taxonomy; the taxonomy itself is not
% reproduced here).
%
% Control depth vs the original: adds an independent credit check + approval
% (credit_analyst), a distinct sales-order approver (sales_manager), an
% independent shipment confirmation (shipping_clerk), an invoice-to-delivery
% match, and a cash-application review by an ar_manager distinct from the
% clerk who applies the payment, plus a controller review before GL posting.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, order_to_cash_2).
process_metadata(session, order_to_cash_2).
process_metadata(title, 'Order-to-cash workflow (WAND taxonomy-grounded, accounting-2)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the WAND-taxonomy-grounded order-to-cash control workflow: take a sales order, credit-check and approve the customer, approve the order, confirm shipment via a delivery note, invoice the customer and match the invoice to delivery, apply and review the cash receipt, and post a reviewed journal entry to the general ledger.').

process_model:process_goal(order_to_cash_2, agent(controller), object(journal_entry), state('journal_entry:sent_to_gl')).
process_model:process_start_step(order_to_cash_2, ot1).

% --- Actors ---
process_entity(customer,        individual_person).
process_entity(sales_clerk,     individual_person).
process_entity(credit_analyst,  individual_person).
process_entity(sales_manager,   individual_person).
process_entity(warehouse_clerk, individual_person).
process_entity(shipping_clerk,  individual_person).
process_entity(ar_clerk,        individual_person).
process_entity(ar_manager,      individual_person).
process_entity(controller,      individual_person).
process_entity(portal,          system_component).
process_entity(crm,             system_component).
process_entity(erp_system,      system_component).
process_entity(wms,             system_component).
process_entity(bank,            system_component).
process_entity(ledger_system,   system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(sales_order,         artifact).
process_entity(credit_check,        artifact).
process_entity(delivery_note,       artifact).
process_entity(sales_invoice,       artifact).
process_entity(customer_remittance, artifact).
process_entity(customer_receipt,    artifact).
process_entity(journal_entry,       artifact).

process_entity_context(sales_order,         informational).
process_entity_context(credit_check,        informational).
process_entity_context(delivery_note,       informational).
process_entity_context(sales_invoice,       informational).
process_entity_context(customer_remittance, informational).
process_entity_context(customer_receipt,    informational).
process_entity_context(journal_entry,       informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% ---------------------------------------------------------------------------

% --- Sales order intake ---
normalized_step(ot1,  generate, customer,        portal, sales_order,   sales_clerk,   'sales_order:generated').
normalized_step(ot2,  send,     customer,        portal, sales_order,   sales_clerk,   'sales_order:sent').
normalized_step(ot3,  receive,  sales_clerk,     crm,    sales_order,   customer,      'sales_order:received').

% --- Credit check + credit approval (control; credit_analyst distinct) ---
normalized_step(ot4,  generate, sales_clerk,     crm,    credit_check,  sales_order,   'credit_check:generated').
normalized_step(ot5,  send,     sales_clerk,     crm,    credit_check,  credit_analyst,'credit_check:sent').
normalized_step(ot6,  receive,  credit_analyst,  erp_system, credit_check, sales_clerk,'credit_check:received').
normalized_step(ot7,  compare,  credit_analyst,  erp_system, credit_check, customer,   'credit_check:assessed').
normalized_step(ot8,  approve,  credit_analyst,  erp_system, credit_check, sales_clerk,'credit_check:approved').

% --- Order approval (control; sales_manager distinct from clerk) ---
normalized_step(ot9,  send,     sales_clerk,     crm,    sales_order,   sales_manager, 'sales_order:sent_for_approval').
normalized_step(ot10, receive,  sales_manager,   crm,    sales_order,   sales_clerk,   'sales_order:received_by_manager').
normalized_step(ot11, approve,  sales_manager,   crm,    sales_order,   credit_analyst,'sales_order:approved').

% --- Fulfilment: delivery note + shipment confirmation (control) ---
normalized_step(ot12, generate, warehouse_clerk, wms,    delivery_note, sales_order,   'delivery_note:generated').
normalized_step(ot13, send,     warehouse_clerk, wms,    delivery_note, shipping_clerk,'delivery_note:sent').
normalized_step(ot14, receive,  shipping_clerk,  wms,    delivery_note, warehouse_clerk,'delivery_note:received').
normalized_step(ot15, review,   shipping_clerk,  wms,    delivery_note, sales_order,   'delivery_note:shipment_verified').
normalized_step(ot16, send,     shipping_clerk,  wms,    delivery_note, customer,      'delivery_note:sent_to_customer').
normalized_step(ot17, receive,  customer,        wms,    delivery_note, shipping_clerk,'delivery_note:received_by_customer').

% --- Sales invoice + invoice-to-delivery match (control) ---
normalized_step(ot18, generate, ar_clerk,        erp_system, sales_invoice, sales_order,'sales_invoice:generated').
normalized_step(ot19, compare,  ar_clerk,        erp_system, sales_invoice, delivery_note,'sales_invoice:matched_to_delivery').
normalized_step(ot20, send,     ar_clerk,        erp_system, sales_invoice, customer,   'sales_invoice:sent').
normalized_step(ot21, receive,  customer,        erp_system, sales_invoice, ar_clerk,   'sales_invoice:received').

% --- Customer payment + cash application + review (control; ar_manager distinct) ---
normalized_step(ot22, generate, customer,        bank,   customer_remittance,       sales_invoice, 'customer_remittance:generated').
normalized_step(ot23, send,     customer,        bank,   customer_remittance,       ar_clerk,      'customer_remittance:sent').
normalized_step(ot24, receive,  ar_clerk,        erp_system, customer_remittance,   customer,      'customer_remittance:received').
normalized_step(ot25, generate, ar_clerk,        erp_system, customer_receipt, customer_remittance,'customer_receipt:generated').
normalized_step(ot26, send,     ar_clerk,        erp_system, customer_receipt, ar_manager,'customer_receipt:sent_for_review').
normalized_step(ot27, receive,  ar_manager,      erp_system, customer_receipt, ar_clerk,'customer_receipt:received').
normalized_step(ot28, review,   ar_manager,      erp_system, customer_receipt, ar_clerk,'customer_receipt:cash_application_reviewed').

% --- Journal entry + controller review ---
normalized_step(ot29, generate, ar_clerk,        ledger_system, journal_entry, customer_receipt,'journal_entry:generated').
normalized_step(ot30, send,     ar_clerk,        ledger_system, journal_entry, controller,'journal_entry:sent_for_review').
normalized_step(ot31, receive,  controller,      ledger_system, journal_entry, ar_clerk,'journal_entry:received').
normalized_step(ot32, review,   controller,      ledger_system, journal_entry, ar_clerk,'journal_entry:reviewed').
normalized_step(ot33, send,     controller,      ledger_system, journal_entry, ledger_system,'journal_entry:sent_to_gl').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result), Actions).

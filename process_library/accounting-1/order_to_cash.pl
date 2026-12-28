:- module(process_library_order_to_cash, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% order_to_cash.pl — Accounting company suite (V1)
% ===========================================================================
% The order-to-cash (O2C) workflow: a customer sales order is CREDIT-CHECKED and
% approved, goods are delivered, an AR invoice is raised, the customer pays, the
% receipt is reconciled, and a journal_entry is posted to the general ledger.
%
% Inter-referability: like procure_to_pay it terminates in a shared
% `journal_entry` posted to the ledger. Its control is a `credit_check` verifying
% the order before fulfilment — the analogue, on the receivable side, of P2P's
% three-way match. (The internal-controls audit / V2a compares such controls
% across processes.)
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, order_to_cash).
process_metadata(session, order_to_cash).
process_metadata(title, 'Order-to-cash workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the order-to-cash control workflow: credit-check and approve a sales order, deliver goods, raise an AR invoice, collect and reconcile the customer receipt, and post a journal entry to the general ledger.').

process_model:process_goal(order_to_cash, agent(ar_clerk), object(journal_entry), state('journal_entry:sent_to_gl')).
process_model:process_start_step(order_to_cash, oc1).

process_entity(customer,        individual_person).
process_entity(ar_clerk,        individual_person).
process_entity(ar_system,       system_component).
process_entity(ledger_system,   system_component).
process_entity(sales_order,     artifact).
process_entity(credit_check,    artifact).
process_entity(delivery_note,   artifact).
process_entity(ar_invoice,      artifact).
process_entity(customer_receipt, artifact).
process_entity(journal_entry,   artifact).

process_entity_context(sales_order,     informational).
process_entity_context(credit_check,    informational).
process_entity_context(delivery_note,   informational).
process_entity_context(ar_invoice,      informational).
process_entity_context(customer_receipt, informational).
process_entity_context(journal_entry,   informational).

% The AR clerk is the hub: the sales order is received and held throughout, so
% the credit check, approval, and receipt reconciliation all act on held objects.
normalized_step(oc1,  generate, customer,  ar_system, sales_order,      ar_clerk,     'sales_order:generated').
normalized_step(oc2,  send,     customer,  ar_system, sales_order,      ar_clerk,     'sales_order:sent').
normalized_step(oc3,  receive,  ar_clerk,  ar_system, sales_order,      customer,     'sales_order:received').
normalized_step(oc4,  generate, ar_clerk,  ar_system, credit_check,     sales_order,  'credit_check:generated').
normalized_step(oc5,  approve,  ar_clerk,  ar_system, sales_order,      credit_check, 'sales_order:credit_approved').
normalized_step(oc6,  generate, ar_clerk,  ar_system, delivery_note,    sales_order,  'delivery_note:generated').
normalized_step(oc7,  send,     ar_clerk,  ar_system, delivery_note,    customer,     'delivery_note:sent').
normalized_step(oc8,  receive,  customer,  ar_system, delivery_note,    ar_clerk,     'delivery_note:received').
normalized_step(oc9,  generate, ar_clerk,  ar_system, ar_invoice,       sales_order,  'ar_invoice:generated').
normalized_step(oc10, send,     ar_clerk,  ar_system, ar_invoice,       customer,     'ar_invoice:sent').
normalized_step(oc11, receive,  customer,  ar_system, ar_invoice,       ar_clerk,     'ar_invoice:received').
normalized_step(oc12, generate, customer,  ar_system, customer_receipt, ar_invoice,   'customer_receipt:generated').
normalized_step(oc13, send,     customer,  ar_system, customer_receipt, ar_clerk,     'customer_receipt:sent').
normalized_step(oc14, receive,  ar_clerk,  ar_system, customer_receipt, customer,     'customer_receipt:received').
normalized_step(oc15, compare,  ar_clerk,  ar_system, customer_receipt, sales_order,  'customer_receipt:reconciled').
normalized_step(oc16, generate, ar_clerk,  ar_system, journal_entry,    customer_receipt, 'journal_entry:generated').
normalized_step(oc17, send,     ar_clerk,  ar_system, journal_entry,    ledger_system, 'journal_entry:sent_to_gl').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

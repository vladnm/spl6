:- module(process_library_customer_onboarding, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% customer_onboarding.pl — Accounting company suite (V1), master data
% ===========================================================================
% The customer master-data workflow: a customer application is credit-assessed
% (control), approved, activated as a customer master record, and assigned a
% credit limit. Its outputs — `customer_master` and `credit_limit` — are what
% order-to-cash references when it credit-checks a sales order (cross-process link).
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, customer_onboarding).
process_metadata(session, customer_onboarding).
process_metadata(title, 'Customer onboarding / master-data workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the customer onboarding workflow: submit a customer application, run a credit assessment, approve, activate the customer master record, and assign a credit limit used by order-to-cash.').

process_model:process_goal(customer_onboarding, agent(finance_manager), object(customer_master), state('customer_master:activated')).
process_model:process_start_step(customer_onboarding, cu1).

process_entity(customer,           individual_person).
process_entity(ar_clerk,           individual_person).
process_entity(finance_manager,    individual_person).
process_entity(ar_system,          system_component).
process_entity(customer_application, artifact).
process_entity(credit_assessment,  artifact).
process_entity(customer_master,     artifact).
process_entity(credit_limit,        artifact).

process_entity_context(customer_application, informational).
process_entity_context(credit_assessment,  informational).
process_entity_context(customer_master,     informational).
process_entity_context(credit_limit,        informational).

normalized_step(cu1,  generate, customer,        ar_system, customer_application, ar_clerk,            'customer_application:generated').
normalized_step(cu2,  send,     customer,        ar_system, customer_application, ar_clerk,            'customer_application:sent').
normalized_step(cu3,  receive,  ar_clerk,        ar_system, customer_application, customer,            'customer_application:received').
normalized_step(cu4,  generate, ar_clerk,        ar_system, credit_assessment,    customer_application, 'credit_assessment:generated').
normalized_step(cu5,  compare,  ar_clerk,        ar_system, customer_application, credit_assessment,   'customer_application:assessed').
normalized_step(cu6,  send,     ar_clerk,        ar_system, customer_application, finance_manager,     'customer_application:sent_for_approval').
normalized_step(cu7,  receive,  finance_manager, ar_system, customer_application, ar_clerk,            'customer_application:received_for_approval').
normalized_step(cu8,  approve,  finance_manager, ar_system, customer_application, ar_clerk,            'customer_application:approved').
normalized_step(cu9,  generate, finance_manager, ar_system, customer_master,      customer_application, 'customer_master:generated').
normalized_step(cu10, generate, finance_manager, ar_system, credit_limit,         customer_master,     'credit_limit:generated').
normalized_step(cu11, activate, finance_manager, ar_system, customer_master,      credit_limit,        'customer_master:activated').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

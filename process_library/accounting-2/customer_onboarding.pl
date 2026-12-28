:- module(process_library_customer_onboarding_2, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% accounting-2/customer_onboarding.pl — WAND-taxonomy-grounded sibling of
% accounting-1/customer_onboarding.pl (domain customer_onboarding_2)
% ===========================================================================
% Same target workflow as the accounting-1 "original" master-data process but
% grounded in a SMALL slice of the WAND accounting taxonomy vocabulary (KYC/AML
% check, credit assessment, customer verification). See
% accounting-2/procure_to_pay.pl for the permission note (WAND, Inc. — Ross A.
% Leher, CEO). Newly authored (no direct _wand_experiment ancestor) to reach
% 10/10 parity with accounting-1.
%
% Control depth vs the original: adds an INDEPENDENT KYC/AML clearance
% (compliance_officer, distinct from AR) and an INDEPENDENT credit approval
% (credit_analyst, distinct from the AR clerk who runs the assessment) before
% the finance-manager approval the original already has.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, customer_onboarding_2).
process_metadata(session, customer_onboarding_2).
process_metadata(title, 'Customer onboarding workflow (WAND taxonomy-grounded, accounting-2)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the WAND-taxonomy-grounded customer onboarding workflow: submit a customer application, clear it for KYC/AML compliance, run a credit assessment approved by an independent credit analyst, verify and approve the customer, activate the customer master record, and assign a credit limit used by order-to-cash.').

process_model:process_goal(customer_onboarding_2, agent(finance_manager), object(customer_master_record), state('customer_master_record:activated')).
process_model:process_start_step(customer_onboarding_2, co1).

% --- Actors ---
process_entity(customer,           individual_person).
process_entity(ar_clerk,           individual_person).
process_entity(compliance_officer, individual_person).
process_entity(credit_analyst,     individual_person).
process_entity(finance_manager,    individual_person).
process_entity(ar_system,          system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(customer_application,    artifact).
process_entity(kyc_check,               artifact).
process_entity(credit_assessment,       artifact).
process_entity(customer_verification,   artifact).
process_entity(customer_master_record,  artifact).
process_entity(credit_limit,            artifact).

process_entity_context(customer_application,   informational).
process_entity_context(kyc_check,              informational).
process_entity_context(credit_assessment,      informational).
process_entity_context(customer_verification,  informational).
process_entity_context(customer_master_record, informational).
process_entity_context(credit_limit,           informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% ---------------------------------------------------------------------------

% --- Application intake + forward for KYC/AML screening ---
normalized_step(co1,  generate, customer,           ar_system, customer_application, ar_clerk,           'customer_application:generated').
normalized_step(co2,  send,     customer,           ar_system, customer_application, ar_clerk,           'customer_application:sent').
normalized_step(co3,  receive,  ar_clerk,           ar_system, customer_application, customer,           'customer_application:received').
normalized_step(co4,  send,     ar_clerk,           ar_system, customer_application, compliance_officer, 'customer_application:sent_for_screening').
normalized_step(co5,  receive,  compliance_officer, ar_system, customer_application, ar_clerk,           'customer_application:received_for_screening').

% --- KYC / AML check (control: independent compliance clearance) ---
normalized_step(co6,  generate, compliance_officer, ar_system, kyc_check, customer_application, 'kyc_check:generated').
normalized_step(co7,  compare,  compliance_officer, ar_system, kyc_check, customer_application, 'kyc_check:screened').
normalized_step(co8,  approve,  compliance_officer, ar_system, kyc_check, customer_application, 'kyc_check:cleared').
normalized_step(co9,  send,     compliance_officer, ar_system, kyc_check, ar_clerk,             'kyc_check:sent').
normalized_step(co10, receive,  ar_clerk,           ar_system, kyc_check, compliance_officer,   'kyc_check:received').

% --- Credit assessment + independent credit approval ---
normalized_step(co11, generate, ar_clerk,           ar_system, credit_assessment, customer_application, 'credit_assessment:generated').
normalized_step(co12, compare,  ar_clerk,           ar_system, credit_assessment, customer_application, 'credit_assessment:assessed').
normalized_step(co13, send,     ar_clerk,           ar_system, credit_assessment, credit_analyst,        'credit_assessment:sent_for_approval').
normalized_step(co14, receive,  credit_analyst,     ar_system, credit_assessment, ar_clerk,              'credit_assessment:received').
normalized_step(co15, approve,  credit_analyst,     ar_system, credit_assessment, customer_application,  'credit_assessment:approved').
normalized_step(co16, send,     credit_analyst,     ar_system, credit_assessment, ar_clerk,              'credit_assessment:returned').
normalized_step(co17, receive,  ar_clerk,           ar_system, credit_assessment, credit_analyst,        'credit_assessment:received_back').

% --- Customer verification (control: cross-checks KYC + credit assessment) ---
normalized_step(co18, generate, ar_clerk,           ar_system, customer_verification, customer_application, 'customer_verification:generated').
normalized_step(co19, compare,  ar_clerk,           ar_system, customer_verification, kyc_check,            'customer_verification:kyc_checked').
normalized_step(co20, compare,  ar_clerk,           ar_system, customer_verification, credit_assessment,    'customer_verification:credit_checked').
normalized_step(co21, send,     ar_clerk,           ar_system, customer_verification, finance_manager,      'customer_verification:sent_for_approval').
normalized_step(co22, receive,  finance_manager,    ar_system, customer_verification, ar_clerk,             'customer_verification:received').
normalized_step(co23, approve,  finance_manager,    ar_system, customer_verification, ar_clerk,             'customer_verification:approved').

% --- Customer master record + credit limit ---
normalized_step(co24, generate, finance_manager,    ar_system, customer_master_record, customer_verification, 'customer_master_record:generated').
normalized_step(co25, generate, finance_manager,    ar_system, credit_limit,           customer_master_record, 'credit_limit:generated').
normalized_step(co26, activate, finance_manager,    ar_system, customer_master_record, credit_limit,          'customer_master_record:activated').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result), Actions).

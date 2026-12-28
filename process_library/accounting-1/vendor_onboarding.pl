:- module(process_library_vendor_onboarding, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% vendor_onboarding.pl — Accounting company suite (V1), master data
% ===========================================================================
% The vendor master-data workflow: a vendor application is verified (due
% diligence control), approved, and activated as a vendor master record. Its
% output — the `vendor_master` — is the master record procure_to_pay references
% when it raises a purchase order to a vendor (the cross-process link).
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, vendor_onboarding).
process_metadata(session, vendor_onboarding).
process_metadata(title, 'Vendor onboarding / master-data workflow (accounting company suite)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the vendor onboarding workflow: submit a vendor application, run due-diligence verification, approve, and activate the vendor master record used by procure-to-pay.').

process_model:process_goal(vendor_onboarding, agent(finance_manager), object(vendor_master), state('vendor_master:activated')).
process_model:process_start_step(vendor_onboarding, vo1).

process_entity(vendor,              organization).
process_entity(procurement_officer, individual_person).
process_entity(finance_manager,     individual_person).
process_entity(erp_system,          system_component).
process_entity(vendor_application,  artifact).
process_entity(vendor_verification, artifact).
process_entity(vendor_master,       artifact).

process_entity_context(vendor_application,  informational).
process_entity_context(vendor_verification, informational).
process_entity_context(vendor_master,       informational).

normalized_step(vo1,  generate, vendor,              erp_system, vendor_application,  procurement_officer, 'vendor_application:generated').
normalized_step(vo2,  send,     vendor,              erp_system, vendor_application,  procurement_officer, 'vendor_application:sent').
normalized_step(vo3,  receive,  procurement_officer, erp_system, vendor_application,  vendor,              'vendor_application:received').
normalized_step(vo4,  generate, procurement_officer, erp_system, vendor_verification, vendor_application,  'vendor_verification:generated').
normalized_step(vo5,  compare,  procurement_officer, erp_system, vendor_application,  vendor_verification, 'vendor_application:verified').
normalized_step(vo6,  send,     procurement_officer, erp_system, vendor_application,  finance_manager,     'vendor_application:sent_for_approval').
normalized_step(vo7,  receive,  finance_manager,     erp_system, vendor_application,  procurement_officer, 'vendor_application:received_for_approval').
normalized_step(vo8,  approve,  finance_manager,     erp_system, vendor_application,  procurement_officer, 'vendor_application:approved').
normalized_step(vo9,  generate, finance_manager,     erp_system, vendor_master,       vendor_application,  'vendor_master:generated').
normalized_step(vo10, activate, finance_manager,     erp_system, vendor_master,       vendor_application,  'vendor_master:activated').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

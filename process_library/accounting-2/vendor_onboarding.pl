:- module(process_library_vendor_onboarding_2, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% accounting-2/vendor_onboarding.pl — WAND-taxonomy-grounded sibling of
% accounting-1/vendor_onboarding.pl (domain vendor_onboarding_2)
% ===========================================================================
% Same target workflow as the accounting-1 "original" master-data process but
% grounded in a SMALL slice of the WAND accounting taxonomy vocabulary
% (sanctions screening, W-9 tax form, banking details, due-diligence
% verification). See accounting-2/procure_to_pay.pl for the permission note
% (WAND, Inc. — Ross A. Leher, CEO). Newly authored (no direct
% _wand_experiment ancestor) to reach 10/10 parity with accounting-1.
%
% Control depth vs the original: adds an INDEPENDENT compliance clearance
% (sanctions/AML screening by compliance_officer, distinct from procurement)
% before the finance-manager approval the original already has.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, vendor_onboarding_2).
process_metadata(session, vendor_onboarding_2).
process_metadata(title, 'Vendor onboarding workflow (WAND taxonomy-grounded, accounting-2)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the WAND-taxonomy-grounded vendor onboarding workflow: submit a vendor application, screen it for sanctions/AML compliance, collect the W-9 tax form and banking details, run due-diligence verification, approve, and activate the vendor master record used by procure-to-pay.').

process_model:process_goal(vendor_onboarding_2, agent(finance_manager), object(vendor_master_record), state('vendor_master_record:activated')).
process_model:process_start_step(vendor_onboarding_2, va1).

% --- Actors ---
process_entity(vendor,              organization).
process_entity(procurement_officer, individual_person).
process_entity(compliance_officer,  individual_person).
process_entity(finance_manager,     individual_person).
process_entity(erp_system,          system_component).

% --- Objects (all informational accounting artifacts) ---
process_entity(vendor_application,   artifact).
process_entity(sanctions_screening,  artifact).
process_entity(vendor_tax_form,      artifact).
process_entity(vendor_bank_details,  artifact).
process_entity(vendor_verification,  artifact).
process_entity(vendor_master_record, artifact).

process_entity_context(vendor_application,   informational).
process_entity_context(sanctions_screening,  informational).
process_entity_context(vendor_tax_form,      informational).
process_entity_context(vendor_bank_details,  informational).
process_entity_context(vendor_verification,  informational).
process_entity_context(vendor_master_record, informational).

% ---------------------------------------------------------------------------
% Normalized steps — action/7 rows (Id, Pattern, Actor, Tool, Object, Aux, Result)
% ---------------------------------------------------------------------------

% --- Application intake + forward for compliance screening ---
normalized_step(va1,  generate, vendor,              erp_system, vendor_application, procurement_officer, 'vendor_application:generated').
normalized_step(va2,  send,     vendor,              erp_system, vendor_application, procurement_officer, 'vendor_application:sent').
normalized_step(va3,  receive,  procurement_officer, erp_system, vendor_application, vendor,              'vendor_application:received').
normalized_step(va4,  send,     procurement_officer, erp_system, vendor_application, compliance_officer,  'vendor_application:sent_for_screening').
normalized_step(va5,  receive,  compliance_officer,  erp_system, vendor_application, procurement_officer, 'vendor_application:received_for_screening').

% --- Sanctions / AML screening (control: independent compliance clearance) ---
normalized_step(va6,  generate, compliance_officer,  erp_system, sanctions_screening, vendor_application, 'sanctions_screening:generated').
normalized_step(va7,  compare,  compliance_officer,  erp_system, sanctions_screening, vendor_application, 'sanctions_screening:checked').
normalized_step(va8,  approve,  compliance_officer,  erp_system, sanctions_screening, vendor_application, 'sanctions_screening:cleared').
normalized_step(va9,  send,     compliance_officer,  erp_system, sanctions_screening, procurement_officer, 'sanctions_screening:sent').
normalized_step(va10, receive,  procurement_officer, erp_system, sanctions_screening, compliance_officer, 'sanctions_screening:received').

% --- W-9 tax form + banking details collection ---
normalized_step(va11, generate, vendor,              erp_system, vendor_tax_form,     procurement_officer, 'vendor_tax_form:generated').
normalized_step(va12, send,     vendor,              erp_system, vendor_tax_form,     procurement_officer, 'vendor_tax_form:sent').
normalized_step(va13, receive,  procurement_officer, erp_system, vendor_tax_form,     vendor,              'vendor_tax_form:received').
normalized_step(va14, generate, vendor,              erp_system, vendor_bank_details, procurement_officer, 'vendor_bank_details:generated').
normalized_step(va15, send,     vendor,              erp_system, vendor_bank_details, procurement_officer, 'vendor_bank_details:sent').
normalized_step(va16, receive,  procurement_officer, erp_system, vendor_bank_details, vendor,              'vendor_bank_details:received').

% --- Due-diligence verification (control: cross-checks tax form + banking details) ---
normalized_step(va17, generate, procurement_officer, erp_system, vendor_verification, vendor_application,  'vendor_verification:generated').
normalized_step(va18, compare,  procurement_officer, erp_system, vendor_verification, vendor_tax_form,      'vendor_verification:tax_form_checked').
normalized_step(va19, compare,  procurement_officer, erp_system, vendor_verification, vendor_bank_details,  'vendor_verification:bank_details_checked').
normalized_step(va20, send,     procurement_officer, erp_system, vendor_verification, finance_manager,      'vendor_verification:sent_for_approval').
normalized_step(va21, receive,  finance_manager,     erp_system, vendor_verification, procurement_officer,  'vendor_verification:received').
normalized_step(va22, approve,  finance_manager,     erp_system, vendor_verification, procurement_officer,  'vendor_verification:approved').

% --- Vendor master record ---
normalized_step(va23, generate, finance_manager,     erp_system, vendor_master_record, vendor_verification, 'vendor_master_record:generated').
normalized_step(va24, activate, finance_manager,     erp_system, vendor_master_record, vendor_verification, 'vendor_master_record:activated').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result), Actions).

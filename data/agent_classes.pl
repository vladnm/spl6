% agent_classes.pl — Entity agent-class ontology
%
% Classifies every named entity in a process as one of five ontological classes.
% This classification is used to:
%   (a) validate Actor slots — only true agents (not artifacts) can be Actors;
%   (b) guide inference — missing-step detection prioritises agent-compatible patterns;
%   (c) log ontological context alongside the process for human review.
%
% Agent classes
%   individual_person  — a single human individual (user, customer, employee)
%   organization       — a collective body acting as a unit (company, team)
%   system_component   — a technical sub-system, software agent or device
%                        that may participate as Actor in automated steps
%   artifact           — a physical or digital object (document, key, card);
%                        used as Tool or Object, NEVER as Actor
%   unspecified_agent  — agent identity not determined; class not resolvable
%
% Rule: artifact entities must NEVER occupy the Actor slot.
%   If a raw input places an artifact in Actor position, it is an error —
%   the true actor is the agent holding or using that artifact.

:- module(agent_classes, [
    agent_class/2,      % ?Entity:atom, ?Class:atom
    is_agent/1,         % +Entity:atom  semidet — class ≠ artifact
    valid_actor/1       % +Entity:atom  semidet — may fill Actor slot
]).

% ============================================================================
% ENTITY → CLASS REGISTRY
% ============================================================================

% --- Individual persons ---
agent_class(user,                 individual_person).
agent_class(customer,             individual_person).
agent_class(employee,             individual_person).
agent_class(buyer,                individual_person).
agent_class(seller,               individual_person).
agent_class(developer,            individual_person).
agent_class(administrator,        individual_person).

% --- Organizations (act as a collective unit) ---
agent_class(microsoft,            organization).
agent_class(amazon,               organization).
agent_class(bank,                 organization).
agent_class(retailer,             organization).
agent_class(vendor,               organization).
agent_class(supplier,             organization).
agent_class(carrier,              organization).

% --- System components (may be active agents in automated steps) ---
agent_class(computer,             system_component).
agent_class(email_client,         system_component).
agent_class(payment_system,       system_component).
agent_class(portal,               system_component).
agent_class(server,               system_component).
agent_class(database,             system_component).
agent_class(streaming_service,    system_component).
agent_class(operating_system,     system_component).

% --- SEMPL engine modules (self-model actors; see process_library/engine_*) ---
agent_class(llm_client,           system_component).
agent_class(process_model,        system_component).
agent_class(self_inspect,         system_component).
agent_class(causal_grapher,       system_component).
agent_class(topo_sorter,          system_component).
agent_class(repair_loop,          system_component).
agent_class(visualizer,           system_component).
agent_class(amendment_proposer,   system_component).
agent_class(test_runner,          system_component).
agent_class(registry_hygiene,     system_component).
agent_class(module_loader,        system_component).
% Phase XX K3 (2026-11-07): the discovery loop's actor had no class, so every
% agent-level L3 method was blind on discovery_process; revision_gate is the K2 gate.
agent_class(attempt_controller,   system_component).
agent_class(revision_gate,        system_component).
agent_class(analyst,              individual_person).
agent_class(reviewer,             individual_person).

% --- Accounting company suite actors (V1: procure-to-pay, order-to-cash,
%     payroll, expense, GL posting, reconciliation, close, controls/audit) ---
agent_class(procurement_officer,  individual_person).
agent_class(finance_manager,      individual_person).
agent_class(ap_clerk,             individual_person).
agent_class(ar_clerk,             individual_person).
agent_class(receiving_clerk,      individual_person).
agent_class(payroll_officer,      individual_person).
agent_class(accountant,           individual_person).
agent_class(auditor,              individual_person).
agent_class(treasurer,            individual_person).
agent_class(erp_system,           system_component).
agent_class(ap_system,            system_component).
agent_class(ar_system,            system_component).
agent_class(ledger_system,        system_component).
agent_class(payroll_system,       system_component).
agent_class(gl_system,            system_component).
agent_class(banking_system,       system_component).
agent_class(expense_system,       system_component).

% --- Accounting suite V2a-strengthening siblings (tax_payment,
%     grant_disbursement, employee_onboarding, gl_account_onboarding) ---
agent_class(tax_officer,          individual_person).
agent_class(grant_officer,        individual_person).
agent_class(job_candidate,        individual_person).
agent_class(hr_officer,           individual_person).
agent_class(hr_manager,           individual_person).
agent_class(account_requester,    individual_person).
agent_class(tax_authority,        organization).
agent_class(grantee,              organization).
agent_class(tax_system,           system_component).
agent_class(grant_system,         system_component).
agent_class(hr_system,            system_component).

% --- Accounting suite WAND-taxonomy-grounded siblings (procure_to_pay_wand,
%     order_to_cash_wand, expense_reimbursement_wand, payroll_wand,
%     general_ledger_posting_wand — see process_library/*_wand/) ---
agent_class(vendor_master_analyst, individual_person).
agent_class(cost_center_manager,   individual_person).
agent_class(treasury_analyst,      individual_person).
agent_class(controller,            individual_person).
agent_class(sales_clerk,           individual_person).
agent_class(credit_analyst,        individual_person).
agent_class(sales_manager,         individual_person).
agent_class(warehouse_clerk,       individual_person).
agent_class(shipping_clerk,        individual_person).
agent_class(ar_manager,            individual_person).
agent_class(finance_clerk,         individual_person).
agent_class(hr_clerk,              individual_person).
agent_class(gl_accountant,         individual_person).
agent_class(cfo,                   individual_person).

% --- Accounting-2 (WAND-taxonomy) additional independent-control actors ---
agent_class(compliance_officer,     individual_person).
agent_class(reconciliation_analyst, individual_person).
agent_class(audit_manager,          individual_person).
agent_class(audit_committee,        individual_person).

% --- Artifacts — physical or digital objects; valid Tools/Objects, NOT Actors ---
agent_class(key,                  artifact).
agent_class(product_key,          artifact).
agent_class(license_key,          artifact).
agent_class(single_dvd,           artifact).
agent_class(dvd,                  artifact).
agent_class(credit_card,          artifact).
agent_class(document,             artifact).
agent_class(email,                artifact).
agent_class(message,              artifact).
agent_class(invoice,              artifact).
agent_class(receipt,              artifact).
agent_class(contract,             artifact).
agent_class(software,             artifact).
agent_class(windows,              artifact).

% --- Unspecified agent ---
agent_class(unspecified_agent,    unspecified_agent).

% ============================================================================
% HELPERS
% ============================================================================

%! is_agent(+Entity:atom) is semidet.
%  True when Entity has a recognised class other than artifact.
is_agent(Entity) :-
    agent_class(Entity, Class),
    Class \= artifact.

%! valid_actor(+Entity:atom) is semidet.
%  True when Entity is ontologically permitted to fill an Actor slot.
valid_actor(Entity) :-
    agent_class(Entity, Class),
    memberchk(Class, [individual_person, organization,
                      system_component, unspecified_agent]).

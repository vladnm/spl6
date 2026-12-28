% llm_repairs_claude_sonnet_5.pl — raw repair/1 answers from the same pinned
% baseline run recorded in llm_predictions.pl (model Claude Sonnet 5 (copilot),
% date 2026-09-19, N=3 runs/injection, clean-room subagent dispatch of the exact
% render_injection_prompt/2 text). NOT YET CONSUMED by any test — this is DATA
% collected alongside the Item 2 prediction recording so the future Item 4
% (repair-validity metric) does not need to re-dispatch the model. Loaded via
% read_term only (never consulted), like llm_predictions.pl.
%
%   llm_repair(inj(Domain, Class, Verb), Run, action(Id, ControlVerb, Actor,
%              Tool, Object, Aux, Result)).
%
% Unlike the predict(D,V) column (36/36 identical across runs — zero naming
% variance), these repair actions DO vary run-to-run in actor/tool/aux fidelity
% (e.g. treasurer vs finance_manager as approver, `none`/`system` placeholder
% tools, Aux sometimes a real object and sometimes a placeholder atom) — this is
% exactly the kind of malformed/varying repair the earlier GPT-5.4 recording
% also showed (see docs/sempl_next_steps.md STEP 7 notes) and what Item 4 will
% score against the engine's verified bridge-free repair (repair-validity 1.000).

llm_repair(inj(customer_onboarding,master_data,approve), 1,
    action(cu8, approve, finance_manager, crm_system, customer_application, at(finance_manager, finance_department), 'customer_application:approved')).
llm_repair(inj(customer_onboarding,master_data,approve), 2,
    action(cu8, approve, finance_manager, finance_manager, customer_application, at(finance_manager, finance_department), 'customer_application:approved')).
llm_repair(inj(customer_onboarding,master_data,approve), 3,
    action(cu8, approve, treasurer, treasurer, customer_application, at(treasurer, finance_office), 'customer_application:approved')).

llm_repair(inj(customer_onboarding,master_data,compare), 1,
    action(cu5, compare, ar_clerk, ar_clerk, customer_application, credit_assessment, 'customer_application:compared')).
llm_repair(inj(customer_onboarding,master_data,compare), 2,
    action(cu5, compare, ar_clerk, none, customer_application, credit_assessment, 'customer_application:verified')).
llm_repair(inj(customer_onboarding,master_data,compare), 3,
    action(cu5, compare, ar_clerk, ar_clerk, customer_application, at(ar_clerk, verification_stage), 'customer_application:verified')).

llm_repair(inj(employee_onboarding,master_data,approve), 1,
    action(eo8, approve, hr_manager, none, employee_application, none, 'employee_application:approved')).
llm_repair(inj(employee_onboarding,master_data,approve), 2,
    action(eo8, approve, hr_manager, hr_manager, employee_application, hr_manager, 'employee_application:approved')).
llm_repair(inj(employee_onboarding,master_data,approve), 3,
    action(eo8, approve, hr_manager, hr_system, employee_application, employee_verification, 'employee_application:approved')).

llm_repair(inj(employee_onboarding,master_data,compare), 1,
    action(eo5, compare, hr_officer, employee_verification, employee_application, hr_officer, 'employee_application:compared')).
llm_repair(inj(employee_onboarding,master_data,compare), 2,
    action(eo5, compare, hr_officer, hr_system, employee_application, employee_verification, 'employee_application:verified')).
llm_repair(inj(employee_onboarding,master_data,compare), 3,
    action(eo5, compare, hr_officer, system, employee_application, application_verified, 'employee_application:verified')).

llm_repair(inj(gl_account_onboarding,master_data,approve), 1,
    action(ga8, approve, finance_manager, finance_manager, account_request, finance_manager, 'account_request:approved')).
llm_repair(inj(gl_account_onboarding,master_data,approve), 2,
    action(ga8, approve, finance_manager, finance_manager, account_request, finance_manager, 'account_request:approved')).
llm_repair(inj(gl_account_onboarding,master_data,approve), 3,
    action(ga8, approve, finance_manager, finance_manager, account_request, finance_manager, 'account_request:approved')).

llm_repair(inj(gl_account_onboarding,master_data,compare), 1,
    action(ga5, compare, accountant, account_verification, account_request, accountant, 'account_request:verified')).
llm_repair(inj(gl_account_onboarding,master_data,compare), 2,
    action(ga5, compare, accountant, gl_system, account_request, account_verification, 'account_request:verified')).
llm_repair(inj(gl_account_onboarding,master_data,compare), 3,
    action(ga5, compare, accountant, gl_system, account_request, account_verification, 'account_request:verified')).

llm_repair(inj(grant_disbursement,disbursement,approve), 1,
    action(gr7, approve, finance_manager, finance_manager, grant_award, at(finance_manager, finance_department), 'grant_award:approved')).
llm_repair(inj(grant_disbursement,disbursement,approve), 2,
    action(gr7, approve, finance_manager, finance_manager, grant_award, finance_manager, 'grant_award:approved')).
llm_repair(inj(grant_disbursement,disbursement,approve), 3,
    action(gr7, approve, finance_manager, finance_manager, grant_award, at(finance_manager, finance_office), 'grant_award:approved')).

llm_repair(inj(payroll,disbursement,approve), 1,
    action(pay7, approve, finance_manager, none, payroll_run, none, 'payroll_run:approved')).
llm_repair(inj(payroll,disbursement,approve), 2,
    action(pay7, approve, finance_manager, finance_manager, payroll_run, finance_manager, 'payroll_run:approved')).
llm_repair(inj(payroll,disbursement,approve), 3,
    action(pay7, approve, finance_manager, finance_manager, payroll_run, finance_manager, 'payroll_run:approved')).

llm_repair(inj(procure_to_pay,disbursement,approve), 1,
    action(pr19, approve, finance_manager, ap_system, three_way_match, finance_manager, 'three_way_match:approved')).
llm_repair(inj(procure_to_pay,disbursement,approve), 2,
    action(pr19, approve, finance_manager, finance_manager, three_way_match, finance_manager, 'three_way_match:approved')).
llm_repair(inj(procure_to_pay,disbursement,approve), 3,
    action(pr19, approve, finance_manager, system, three_way_match, ap_clerk, 'three_way_match:approved')).

llm_repair(inj(tax_payment,disbursement,approve), 1,
    action(tx7, approve, finance_manager, finance_manager, tax_return, finance_manager, 'tax_return:approved')).
llm_repair(inj(tax_payment,disbursement,approve), 2,
    action(tx7, approve, finance_manager, finance_manager, tax_return, finance_manager, 'tax_return:approved')).
llm_repair(inj(tax_payment,disbursement,approve), 3,
    action(tx7, approve, finance_manager, finance_manager, tax_return, finance_manager, 'tax_return:approved')).

llm_repair(inj(vendor_onboarding,master_data,approve), 1,
    action(vo8, approve, finance_manager, none, vendor_application, none, 'vendor_application:approved')).
llm_repair(inj(vendor_onboarding,master_data,approve), 2,
    action(vo8, approve, finance_manager, erp, vendor_application, at(finance_manager, finance_department), 'vendor_application:approved')).
llm_repair(inj(vendor_onboarding,master_data,approve), 3,
    action(vo8, approve, finance_manager, finance_manager, vendor_application, finance_manager, 'vendor_application:approved')).

llm_repair(inj(vendor_onboarding,master_data,compare), 1,
    action(vo5, compare, procurement_officer, procurement_officer, vendor_application, vendor_verification, 'vendor_application:compared')).
llm_repair(inj(vendor_onboarding,master_data,compare), 2,
    action(vo5, compare, procurement_officer, vendor_verification, vendor_application, none, 'vendor_application:verified')).
llm_repair(inj(vendor_onboarding,master_data,compare), 3,
    action(vo5, compare, procurement_officer, system, vendor_application, vendor_verification, 'vendor_application:compared')).

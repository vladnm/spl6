% llm_predictions.pl — recorded LLM baseline answers for the control-ablation
% benchmark (offline replay, like the DD5 record/replay adapter).
%
% This file is DATA, loaded via read_term (never consulted/executed). Each fact
% records a live model's single prediction for one blind injection:
%
%   llm_prediction(inj(Domain, Class, Verb), predict(PredDomain, PredVerb)).
%
% where inj(Domain,Class,Verb) is the injected gap (the ground truth the model is
% NOT shown) and predict(PredDomain,PredVerb) is what the model answered when
% asked, over the ablated suite, "which process is missing an internal control
% its siblings share, and which control?" (PredVerb may be `none` if the model
% named a process but not a control.)
%
% HOW TO POPULATE (raise the comparison from scaffolding to a real baseline):
%   1. For each inj(D,C,V) in test_control_ablation:injectable_controls/1, render
%      the ablated suite (control_audit:with_actions_override + a NL/action-list
%      rendering) as a prompt.
%   2. Query a live model (e.g. the DD5 copilot adapter) N times per injection to
%      capture run-to-run variance.
%   3. Append the model's answer(s) here as llm_prediction/2 facts.
%
% Until populated, the LLM baseline is scored `unavailable` (n=0) and excluded.

% --- PINNED BASELINE (Paper 4a v2, Item 2) ---
% Model: Claude Sonnet 5 (copilot). Date: 2026-09-19. N = 3 independent runs per
% injection (12 injections x 3 = 36 calls). Dispatch method: each run is a
% clean-room subagent call (agent has NO access to SEMPL/control_audit source,
% only the rendered blind prompt from render_injection_prompt/2 — identical
% rendering write_llm_prompts/1 emits for manual dispatch). Model+seed pin
% supersedes the prior ad hoc GPT-5.4 N=2 recording (kept only in git history).
% MEASURED: 36/36 runs localized AND named the correct process+verb — loc=1.000,
% naming=1.000, ZERO disagreement across all 3 seeds for every injection (the
% honest result is reported as-is; variance is genuinely zero here, not omitted).
% This is a STRONGER/more consistent result than the earlier GPT-5.4 recording,
% which is why 4a v2 must state model+version+date explicitly (baselines are not
% interchangeable across model families/versions). Raw repair/1 answers (which
% DO vary run-to-run in actor/tool/aux slot fidelity) are kept for the future
% Item 4 repair-validity metric in llm_repairs_claude_sonnet_5.pl (same fixture dir).

llm_prediction(inj(customer_onboarding,master_data,approve),predict(customer_onboarding,approve)).
llm_prediction(inj(customer_onboarding,master_data,approve),predict(customer_onboarding,approve)).
llm_prediction(inj(customer_onboarding,master_data,approve),predict(customer_onboarding,approve)).

llm_prediction(inj(customer_onboarding,master_data,compare),predict(customer_onboarding,compare)).
llm_prediction(inj(customer_onboarding,master_data,compare),predict(customer_onboarding,compare)).
llm_prediction(inj(customer_onboarding,master_data,compare),predict(customer_onboarding,compare)).

llm_prediction(inj(employee_onboarding,master_data,approve),predict(employee_onboarding,approve)).
llm_prediction(inj(employee_onboarding,master_data,approve),predict(employee_onboarding,approve)).
llm_prediction(inj(employee_onboarding,master_data,approve),predict(employee_onboarding,approve)).

llm_prediction(inj(employee_onboarding,master_data,compare),predict(employee_onboarding,compare)).
llm_prediction(inj(employee_onboarding,master_data,compare),predict(employee_onboarding,compare)).
llm_prediction(inj(employee_onboarding,master_data,compare),predict(employee_onboarding,compare)).

llm_prediction(inj(gl_account_onboarding,master_data,approve),predict(gl_account_onboarding,approve)).
llm_prediction(inj(gl_account_onboarding,master_data,approve),predict(gl_account_onboarding,approve)).
llm_prediction(inj(gl_account_onboarding,master_data,approve),predict(gl_account_onboarding,approve)).

llm_prediction(inj(gl_account_onboarding,master_data,compare),predict(gl_account_onboarding,compare)).
llm_prediction(inj(gl_account_onboarding,master_data,compare),predict(gl_account_onboarding,compare)).
llm_prediction(inj(gl_account_onboarding,master_data,compare),predict(gl_account_onboarding,compare)).

llm_prediction(inj(grant_disbursement,disbursement,approve),predict(grant_disbursement,approve)).
llm_prediction(inj(grant_disbursement,disbursement,approve),predict(grant_disbursement,approve)).
llm_prediction(inj(grant_disbursement,disbursement,approve),predict(grant_disbursement,approve)).

llm_prediction(inj(payroll,disbursement,approve),predict(payroll,approve)).
llm_prediction(inj(payroll,disbursement,approve),predict(payroll,approve)).
llm_prediction(inj(payroll,disbursement,approve),predict(payroll,approve)).

llm_prediction(inj(procure_to_pay,disbursement,approve),predict(procure_to_pay,approve)).
llm_prediction(inj(procure_to_pay,disbursement,approve),predict(procure_to_pay,approve)).
llm_prediction(inj(procure_to_pay,disbursement,approve),predict(procure_to_pay,approve)).

llm_prediction(inj(tax_payment,disbursement,approve),predict(tax_payment,approve)).
llm_prediction(inj(tax_payment,disbursement,approve),predict(tax_payment,approve)).
llm_prediction(inj(tax_payment,disbursement,approve),predict(tax_payment,approve)).

llm_prediction(inj(vendor_onboarding,master_data,approve),predict(vendor_onboarding,approve)).
llm_prediction(inj(vendor_onboarding,master_data,approve),predict(vendor_onboarding,approve)).
llm_prediction(inj(vendor_onboarding,master_data,approve),predict(vendor_onboarding,approve)).

llm_prediction(inj(vendor_onboarding,master_data,compare),predict(vendor_onboarding,compare)).
llm_prediction(inj(vendor_onboarding,master_data,compare),predict(vendor_onboarding,compare)).
llm_prediction(inj(vendor_onboarding,master_data,compare),predict(vendor_onboarding,compare)).

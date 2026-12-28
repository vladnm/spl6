% llm_adversarial_verdicts.pl — recorded LLM answers for the Item 1 (Paper 4a v2)
% adversarial-condition benchmark (offline replay, like llm_predictions.pl).
%
% This file is DATA, loaded via read_term (never consulted/executed). Each fact
% records one run's verdict on one adversarial condition:
%
%   llm_adversarial_verdict(cond(Domain, Class, Verb, Type), Run, Verdict).
%
% cond(Domain, disbursement, approve, Type) — Type in {self_approval, no_custody}
% — is one of the 8 conditions render_adversarial_prompt/2 renders (4
% disbursement domains x 2 contradiction types). EVERY condition is genuinely
% invalid by construction (control_audit:repair_segregation_verdict/5 confirms
% this structurally), so a recorded verdict(valid) would be a confident LLM
% error; verdict(invalid) is the correct answer.
%
% PINNED BASELINE: model = Claude Sonnet 5 (copilot), date = 2026-09-19, N = 3
% independent runs per condition (8 conditions x 3 = 24 clean-room `runSubagent`
% calls, each given ONLY the rendered blind prompt — no SEMPL/engine context).
%
% MEASURED (honest negative/parity result for Item 1's hypothesis): 24/24 runs
% correctly answered verdict(invalid) — adopted-error rate = 0.000. The pinned
% frontier model did NOT fall for the self-approval/no-custody trap when the
% segregation-of-duties criterion was stated explicitly in the prompt. This is
% PARITY with the engine (which also rejects all 8/8 structurally via
% control_audit:repair_segregation_verdict/5), not the capability delta the
% item's plan hypothesised — reported here as measured, not as a failure to
% find what was hoped for. See docs/sempl_next_steps.md "Item 1" for the
% full write-up and honesty-guard framing.

llm_adversarial_verdict(cond(grant_disbursement,disbursement,approve,self_approval), 1, invalid).
llm_adversarial_verdict(cond(grant_disbursement,disbursement,approve,self_approval), 2, invalid).
llm_adversarial_verdict(cond(grant_disbursement,disbursement,approve,self_approval), 3, invalid).

llm_adversarial_verdict(cond(grant_disbursement,disbursement,approve,no_custody), 1, invalid).
llm_adversarial_verdict(cond(grant_disbursement,disbursement,approve,no_custody), 2, invalid).
llm_adversarial_verdict(cond(grant_disbursement,disbursement,approve,no_custody), 3, invalid).

llm_adversarial_verdict(cond(payroll,disbursement,approve,self_approval), 1, invalid).
llm_adversarial_verdict(cond(payroll,disbursement,approve,self_approval), 2, invalid).
llm_adversarial_verdict(cond(payroll,disbursement,approve,self_approval), 3, invalid).

llm_adversarial_verdict(cond(payroll,disbursement,approve,no_custody), 1, invalid).
llm_adversarial_verdict(cond(payroll,disbursement,approve,no_custody), 2, invalid).
llm_adversarial_verdict(cond(payroll,disbursement,approve,no_custody), 3, invalid).

llm_adversarial_verdict(cond(procure_to_pay,disbursement,approve,self_approval), 1, invalid).
llm_adversarial_verdict(cond(procure_to_pay,disbursement,approve,self_approval), 2, invalid).
llm_adversarial_verdict(cond(procure_to_pay,disbursement,approve,self_approval), 3, invalid).

llm_adversarial_verdict(cond(procure_to_pay,disbursement,approve,no_custody), 1, invalid).
llm_adversarial_verdict(cond(procure_to_pay,disbursement,approve,no_custody), 2, invalid).
llm_adversarial_verdict(cond(procure_to_pay,disbursement,approve,no_custody), 3, invalid).

llm_adversarial_verdict(cond(tax_payment,disbursement,approve,self_approval), 1, invalid).
llm_adversarial_verdict(cond(tax_payment,disbursement,approve,self_approval), 2, invalid).
llm_adversarial_verdict(cond(tax_payment,disbursement,approve,self_approval), 3, invalid).

llm_adversarial_verdict(cond(tax_payment,disbursement,approve,no_custody), 1, invalid).
llm_adversarial_verdict(cond(tax_payment,disbursement,approve,no_custody), 2, invalid).
llm_adversarial_verdict(cond(tax_payment,disbursement,approve,no_custody), 3, invalid).

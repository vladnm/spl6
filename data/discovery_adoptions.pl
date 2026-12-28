% discovery_adoptions.pl — VERIFIED driver adoptions (HUMAN REVIEW ONLY)
%
% Discovery Phase II — DD3 review queue. The Discovery Driver
% (src/discovery_driver.pl) runs each ingested candidate sub-chain in a transient
% sandbox; only chains that repair CLEANLY (reach the sub-goal AND introduce no
% phantom bridges) are written here for a human to inspect. NOTHING in this file
% is ever loaded into the live ontology automatically. This is the driver's
% verify-before-adopt gate's output: promotion into a live process-library file
% remains a manual, human-gated step.
%
% SAFETY CONTRACT (enforced by tests/test_discovery_driver.pl):
%   1. The driver loop asserts NOTHING into the live ontology — represent / run /
%      verify operate on action/7 LISTS and read-only repair_process, so the live
%      snapshot is byte-identical before and after a run.
%   2. Writing is idempotent: re-running adds no duplicate (dedup by stable Id).
%   3. Verify precedes adopt: a candidate is only written here once the transient
%      sandbox set its Verdict = verified; the loop never self-certifies.
%
% Format
%   discovery_adoption(Id, Problem, Gap, chain(Chain), deltas(Deltas),
%       verification(Method, Evidence, Verdict)).
%
%     Problem  : problem(Subject, Situation, Method)
%     Gap      : step(ConsumerVerb, Object)   (the missing step the chain fills)
%     Chain    : the normalised action/7 sub-chain to add to the process
%     Deltas   : typed ontology deltas carried by the response (NOT applied here)
%     Method   : sandbox_driver
%     Evidence : metric_delta(bridges, Before, After)   (phantom-bridge reduction)
%     Verdict  : verified (everything here)

:- module(discovery_adoptions, [
    discovery_adoption/6
]).

:- dynamic       discovery_adoption/6.
:- discontiguous discovery_adoption/6.

% --- BEGIN VERIFIED DRIVER ADOPTIONS (machine-appended below this line) ---

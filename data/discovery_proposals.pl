% discovery_proposals.pl — VERIFIED discovery proposals (HUMAN REVIEW ONLY)
%
% Discovery Phase D2 review queue. The discovery proposer + sandbox verifier
% (src/discovery_proposal.pl) WRITES sandbox-verified discovery_proposal/5 facts
% here for a human to inspect; NOTHING in this file is ever loaded into the live
% ontology automatically. This is the D4a variation → verification → selection
% loop's output: only proposals whose Verdict the transient sandbox set to
% `verified` are presented; promotion into a live ontology file remains a manual,
% human-gated step.
%
% SAFETY CONTRACT (enforced by tests/test_discovery_proposals.pl):
%   1. The verifier asserts NOTHING into the live ontology — every sandbox apply
%      is transient (setup_call_cleanup), so the live snapshot is byte-identical
%      before and after verification.
%   2. Writing is idempotent: re-running adds no duplicate (dedup by stable Id).
%   3. Variation precedes verification: a proposal is only written here once the
%      sandbox set Verdict = verified; the proposer never self-certifies.
%
% Format
%   discovery_proposal(Id, Kind, Term,
%       discovery_attributes(
%           hypothesis(Statement, ExpectedEffect),
%           assumptions([Fact, ...]),
%           dependencies([SiblingId, ...]),
%           verification(Method, Evidence, Verdict)),
%       provenance(Source, Evidence, Justification)).
%
%     A strict superset of proposed_amendment/4 (see data/proposed_amendments.pl).
%     dependencies — non-empty means the proposal is promotable only as a BLOCK
%                    (the HGT-cassette / Phase-5 F2 coupling: a verb needs its
%                    pattern_atom + verb_pattern + object_lifecycle jointly).
%     verification — Method   : sandbox_benchmark(d0) | domain_repair(Domain)
%                    Evidence : metric_delta(Before, After) | cycle(Term) | ...
%                    Verdict  : verified (everything here)

:- module(discovery_proposals, [
    discovery_proposal/5
]).

:- dynamic       discovery_proposal/5.
:- discontiguous discovery_proposal/5.

% --- BEGIN VERIFIED DISCOVERY PROPOSALS (machine-appended below this line) ---

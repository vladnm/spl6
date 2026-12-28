% proposed_amendments.pl — Engine-proposed ontology amendments (HUMAN REVIEW ONLY)
%
% This file is the human-review queue for the self-maintenance loop
% (docs/self_maintenance_plan.md §2, §4 Phase 4). The engine's amendment
% proposer (src/amendment_proposer.pl) WRITES candidate amendment terms here for
% a human to inspect; NOTHING in this file is ever loaded into the live ontology
% automatically. Promotion of a reviewed proposal into a live ontology file
% (data/patterns.pl, data/cnl_ontology.pl, data/transition_signatures.pl, …) is
% a manual, human-gated step (cf. safe role (b) in §2: "loading already-reviewed
% amendments").
%
% SAFETY CONTRACT (enforced by tests/test_proposed_amendments.pl):
%   1. The proposer asserts NOTHING into the live ontology — it only appends
%      proposed_amendment/4 facts to THIS file.
%   2. Writing is idempotent: re-running the proposer adds no duplicate proposal
%      (dedup is by the stable proposal Id).
%   3. Each proposal carries provenance: which introspection signal produced it
%      and the justification, so a reviewer can trace the rationale (§2 row 2).
%
% Format
%   proposed_amendment(Id, Kind, Term, provenance(Source, Evidence, Justification))
%
%     Id            — stable, human-readable identifier (dedup key)
%     Kind          — pattern_mapping | signature_tag | transition_signature
%     Term          — the candidate clause a reviewer would (after editing the
%                     NEEDS_* placeholders) promote into a live ontology file
%     provenance/3  — Source signal, the concrete Evidence term, a Justification
%                     string
%
% Signal sources (see amendment_proposer.pl):
%   - spec_gap_report/1 (self_inspect)     → pattern_mapping, signature_tag
%   - observed corpus transitions          → transition_signature
%     (the Finding-F2 "observed-operation → candidate" catalog: grounded in what
%      the engine actually DOES, not only in what the registries already declare)
%
% Placeholders (NEEDS_FUNDAMENTAL, NEEDS_TAG) mark fields the engine cannot infer
% mechanically and that a human reviewer must fill in before promotion.
%
% Discovery D2 superset (data/discovery_proposals.pl)
%   The Discovery phase lifts each proposed_amendment/4 into the richer record
%     discovery_proposal(Id, Kind, Term,
%         discovery_attributes(
%             hypothesis(Statement, ExpectedEffect),
%             assumptions([Fact, ...]),
%             dependencies([SiblingId, ...]),
%             verification(Method, Evidence, Verdict)),
%         provenance(Source, Evidence, Justification)).
%   It is a strict superset: Id, Kind, Term and provenance/3 are unchanged; the
%   new discovery_attributes/4 slot adds the variation→verification→selection
%   metadata (schema defined in docs/discovery_antibiotic_case.md §5, implemented
%   by src/discovery_proposal.pl). Only the sandbox may set Verdict to
%   verified/refuted; proposals start inconclusive. VERIFIED discovery proposals
%   are written to the separate review queue data/discovery_proposals.pl so this
%   /4 queue stays format-homogeneous.

:- module(proposed_amendments, [
    proposed_amendment/4
]).

:- dynamic      proposed_amendment/4.
:- discontiguous proposed_amendment/4.

% --- BEGIN PROPOSED AMENDMENTS (machine-appended below this line) ---
proposed_amendment(ts__send__approve,transition_signature,transition_signature(send,approve,'a0-t0-cc-oa-r0'),provenance(observed_transition(engine_maintenance),transition(bridge_em4_0,em4,send,approve),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__send__transfer,transition_signature,transition_signature(send,transfer,'a0-t0-cc-oa-r0'),provenance(observed_transition(engine_maintenance),transition(bridge_em6_1,em6,send,transfer),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__transfer__generate,transition_signature,transition_signature(transfer,generate,'aa-t0-c0-o0-r0'),provenance(observed_transition(engine_maintenance),transition(em6,em7,transfer,generate),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__receive__authenticate,transition_signature,transition_signature(receive,authenticate,'aa-tt-c0-o0-r0'),provenance(observed_transition(fraud_detection),transition(fd12,fd13,receive,authenticate),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__authenticate__send,transition_signature,transition_signature(authenticate,send,'aa-tt-c0-o0-r0'),provenance(observed_transition(fraud_detection),transition(fd13,fd14,authenticate,send),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__generate__monitor,transition_signature,transition_signature(generate,monitor,'aa-tt-c0-oa-r0'),provenance(observed_transition(fraud_detection),transition(fd16,fd17,generate,monitor),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__compare__generate,transition_signature,transition_signature(compare,generate,'aa-tt-co-o0-r0'),provenance(observed_transition(fraud_detection),transition(fd18,fd19,compare,generate),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__generate__authorize,transition_signature,transition_signature(generate,authorize,'aa-tt-cc-o0-r0'),provenance(observed_transition(fraud_detection),transition(fd29,fd30,generate,authorize),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__authorize__send,transition_signature,transition_signature(authorize,send,'aa-tt-cc-oo-r0'),provenance(observed_transition(fraud_detection),transition(fd30,fd31,authorize,send),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__receive__record,transition_signature,transition_signature(receive,record,'aa-tt-cc-o0-r0'),provenance(observed_transition(fraud_detection),transition(fd35,fd36,receive,record),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__record__send,transition_signature,transition_signature(record,send,'aa-tt-cc-o0-r0'),provenance(observed_transition(fraud_detection),transition(fd36,fd37,record,send),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__generate__review,transition_signature,transition_signature(generate,review,'aa-tt-cc-o0-r0'),provenance(observed_transition(incident_management),transition(im10,im11,generate,review),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__modify__send,transition_signature,transition_signature(modify,send,'aa-tt-cc-o0-r0'),provenance(observed_transition(incident_management),transition(im15h6,im16,modify,send),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__receive__send,transition_signature,transition_signature(receive,send,'aa-tt-cc-o0-r0'),provenance(observed_transition(incident_management),transition(im17,im18,receive,send),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__review__notify,transition_signature,transition_signature(review,notify,'aa-tt-cc-o0-r0'),provenance(observed_transition(incident_management),transition(im44,im45,review,notify),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__review__request,transition_signature,transition_signature(review,request,'aa-tt-c0-o0-r0'),provenance(observed_transition(incident_management),transition(im47,im48,review,request),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__receive__modify,transition_signature,transition_signature(receive,modify,'a0-tt-c0-oa-r0'),provenance(observed_transition(incident_management),transition(im50b,im51,receive,modify),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__modify__approve,transition_signature,transition_signature(modify,approve,'a0-tt-cc-o0-r0'),provenance(observed_transition(incident_management),transition(im51,im52,modify,approve),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__review__send,transition_signature,transition_signature(review,send,'aa-tt-cc-o0-r0'),provenance(observed_transition(incident_management),transition(im53c,im53d,review,send),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__generate__compare,transition_signature,transition_signature(generate,compare,'aa-tt-co-o0-r0'),provenance(observed_transition(rna_transport),transition(rn6,rn7,generate,compare),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__review__select,transition_signature,transition_signature(review,select,'aa-tt-co-o0-r0'),provenance(observed_transition(rna_transport),transition(rn19,rn20,review,select),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__select__authorize,transition_signature,transition_signature(select,authorize,'aa-tt-cc-o0-r0'),provenance(observed_transition(rna_transport),transition(rn20,rn21,select,authorize),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__authorize__generate,transition_signature,transition_signature(authorize,generate,'a0-t0-co-oa-r0'),provenance(observed_transition(rna_transport),transition(rn21,rn22,authorize,generate),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__generate__store,transition_signature,transition_signature(generate,store,'aa-tt-cc-o0-r0'),provenance(observed_transition(rna_transport),transition(rn22,rn23,generate,store),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__store__generate,transition_signature,transition_signature(store,generate,'aa-tt-co-oa-r0'),provenance(observed_transition(rna_transport),transition(rn23,rn24,store,generate),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__receive__connect,transition_signature,transition_signature(receive,connect,'aa-tt-cc-o0-r0'),provenance(observed_transition(rna_transport),transition(rn32,rn33,receive,connect),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__connect__generate,transition_signature,transition_signature(connect,generate,'a0-t0-co-oa-r0'),provenance(observed_transition(rna_transport),transition(rn33,rn34,connect,generate),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__compare__send,transition_signature,transition_signature(compare,send,'a0-t0-c0-oc-r0'),provenance(observed_transition(rna_transport),transition(rn47,rn48,compare,send),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__learn__select,transition_signature,transition_signature(learn,select,'aa-t0-cc-oo-r0'),provenance(observed_transition(windows),transition(wrn17,wrn18,learn,select),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__select__send,transition_signature,transition_signature(select,send,'a0-t0-cc-oa-r0'),provenance(observed_transition(windows),transition(wrn18,wrn19,select,send),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).
proposed_amendment(ts__deliver__receive,transition_signature,transition_signature(deliver,receive,'ao-t0-cc-oa-r0'),provenance(observed_transition(windows),transition(wrn34,wrn35,deliver,receive),'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity')).

# Work 7 — Stage 1 assessment (2026-11-11)

This is the written output of A-Stage 1 (claim-spec in `docs/sempl_next_steps.md`, "Work
7"). No engine code was changed. The parts:

- A1 literature: `literature.md`;
- A2 landscape: below;
- A3 baseline tools: `baseline/` and the table below;
- A4 grounding case: `grounding/`.

## A2 — Landscape

| Vocabulary | Describes | In scope? | Role in Work 7 |
|---|---|---|---|
| schema.org (current, 2026-11-07) | web-markup actions | yes | audited (Paper 5) |
| W3C PROV-O (2013) | provenance: activities, entities, agents | yes | audited (Paper 5) |
| W3C ORG 0.8 | organisations, posts, memberships | yes (agent level) | audited (Paper 5) |
| ODRL 2.2 | policies: permission, duty, prohibition, parties | yes (rule level, not executed acts) | **negative control** for authorisation |
| P-Plan 1.3 | plans of processes; steps and variables (extends PROV) | yes | inherits PROV-O; counts as the same source as PROV in B1 convergence |
| DPV 2.3 | personal-data processing: legal basis, consent, rights, measures | partly (most of it is taxonomy) | Track A only; a **possible second negative control** (it declares `hasPermission`, `hasAuthority`, `AuditApproved`) |

**Considered and not added now** (reason in brackets):

- FIBO (very large and modular; a later, scoped extract: its "business process"
  and "agreements" modules);
- BPMN-based OWL ontologies (several unofficial variants, none authoritative);
- DecPROV (a PROV extension written *to add* decisions: a cure, not an audit target);
- GDPRov (the same: an extension for consent);
- P-PLAN's sibling OPMW (workflow-specific).

**"General enough" (gate ii).**

- Three more vocabularies are in scope: ODRL, P-Plan and DPV.
- ODRL is a negative control with a stated prediction.
- **Holds.**

## A3 — What existing tools report

Raw reports are in `baseline/` (`results.json`, `oops_*.xml`, `summary.tsv`). The
pitfall scanner was called through its REST service with the public file content; the
URL mode has been withdrawn.

| Tool | schema.org | PROV-O | ORG | ODRL | P-Plan | DPV |
|---|---|---|---|---|---|---|
| HermiT (consistency) | consistent, 0 unsatisfiable | consistent, 0 | consistent, 0 | consistent, 0 | consistent, 0 | consistent, 0 |
| OOPS! pitfall types | P34, P38, P39 | P08, P11, P13, P19 | P08, P11, P13, P20, P34, P35 | P04, P08, P11, P13, P30, P34 | P08, P10, P13 | P04, P07, P08, P10, P11, P13, P22, P30, P34 |
| SHACL (published shapes) | conforms; silent on the gap and on a wrong cure (A4) | none published | none published | none published | none published | none found |

**Custody gaps of Paper 5 §4.5 against the tools.**

| Gap | Reported by any tool? |
|---|---|
| no authorisation link from an act to its decision (schema.org, PROV-O) | **no** |
| no authority to decide (ORG) | **no** |
| no hand-over: sender and recipient (PROV-O) | **no** |
| no recipient of a review (schema.org, strict) | **no** |

The OOPS! findings that mention an authorisation, recipient or delegation keyword are
all about properties that **exist**:

- PROV-O: `qualifiedDelegation` has no declared inverse (P13);
- ODRL: `permission` has no declared inverse (P13);
- DPV: `hasPermission`, `hasAuthority` and `hasRecipient` lack inverses (P13) or a
  domain or range (P11), and some classes lack annotations (P08).

HermiT on schema.org says little: schema.org is RDFS, so there are almost no axioms to
reason over.

**"Not caught already" (gate iii).** **Holds.**

## A4 — Grounding case

`grounding/result.md`: no `PayAction` property in schema.org has a meaning of authorised
by; none of the 30 available properties matches the markers.

- The reader's convention join credits a **duplicate payment** to the original
  approval. One decision then appears to authorise two payments, and nothing in the data
  can show the join is wrong.
- With a one-property extension the answer is right.
- schema.org's own SHACL shapes accept all three versions: the original, the
  extension, and an extension that points at an invoice instead of a decision.

**Pass.** An agent grounded on this vocabulary cannot tell an authorised payment from an
unauthorised duplicate in the vocabulary's own terms.

## The gate

| Condition | Reading | Status |
|---|---|---|
| (i) novel enough | No method found that derives a vocabulary's requirements mechanically from process semantics with two-route verification. The closest is BWW representational analysis ("construct deficit"), which is manual and uses a fixed reference ontology. The difference is material if the work is framed as an automated, process-derived, verified form of representational analysis, crediting that line | **provisional pass**: needs the systematic search (literature.md, "Limits") |
| (ii) general enough | three more vocabularies in scope, ODRL a negative control | **pass** |
| (iii) not caught already | no tool reports any of the gaps | **pass** |

**One finding against the published result.** PROV-O can state delegated authority for a
specific activity: `prov:qualifiedDelegation` with `prov:hadActivity` (PROV-DM:
"assignment of authority and responsibility … to carry out a specific activity"). The
step-level profile does not traverse it. That is defensible in strict mode, since it
names an agent, not a decision. It is wrong to ignore it in lenient mode.

Before Stage 2:

- the PROV-O profile must be revised to read qualified delegation;
- the PROV-O authorisation count must be re-run;
- the outcome must be recorded against Paper 5 §4.5.

The schema.org and ORG results are not affected.

**Recommendation for the human gate.** Proceed to Stage 2, with three things first:

1. the systematic literature search (to settle gate i);
2. the PROV-O delegation correction above;
3. the representational-analysis framing and credit, to be fixed in the Stage 2
   claim-spec.

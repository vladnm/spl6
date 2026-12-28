# S2-5 results: SEMPL against existing tools (2026-11-11)

The pre-registration is in `docs/sempl_next_steps.md`, "Work 7 step 3". The files:

- `seeded.tsv`: SEMPL's side;
- `tools.tsv`: HermiT, OOPS! and SHACL;
- `llm/`: the language-model reviewer;
- `oops/`: the raw OOPS! replies.

## (b) Seeded removals: 15 role-filling properties in 4 vocabularies

| Tool | Removals detected | What it reports |
|---|---|---|
| **SEMPL custody detector** | **15/15** | all 3,560 step-level gaps the removals create, and nothing else (recall and precision 1.0 in every vocabulary) |
| HermiT | 0/15 | consistency and unsatisfiable classes do not change |
| SHACL (schema.org's shapes) | 0/6 | it cannot change: the shapes and data are the same before and after (instances conform) |
| **OOPS!** (OWL vocabularies) | **9/9** | its pitfall **P11 "missing domain or range"** names the property whose domain was removed |
| OOPS! (schema.org) | not run | OOPS! does not read `schema:domainIncludes` (pre-registered) |

**The prediction failed for OOPS!.** The claim-spec predicted 0. OOPS! catches every seeded
removal in the OWL vocabularies, because removing a property's domain leaves the property
without one, and that is a pitfall it scans for. Two points qualify the detection:

- **What it detects is the symptom.** "This property has no domain" is not "these 386
  steps can no longer state who acted". OOPS! does not say which processes, steps or roles
  are affected.
- **It cannot detect a natural gap.** A natural gap is a property that was never modelled.
  It has no domain to lose, so nothing is left to flag. On the natural gaps (a), OOPS!
  reports none (A3).

So the benchmark separates two kinds of absence. A **removed** property leaves a
structural trace that a pitfall scanner sees. A **never-modelled** property leaves none,
and only a requirement-driven check sees it. Paper 5's findings and this work's are all
of the second kind.

## (a) Natural gaps

| Tool | Reports any of SEMPL's natural gaps? |
|---|---|
| HermiT, OOPS!, SHACL | no (A3) |
| LLM reviewer (claude-sonnet-5, recorded, one call per vocabulary) | see below |

The LLM reviewer, scored against SEMPL's natural gap roles:

| Vocabulary | SEMPL gaps | Found by the reviewer |
|---|---|---|
| schema.org | authorisation link (16); recipient of a review (17, strict) | neither |
| PROV-O | authorisation link (16, strict); recipient (149); sender (96) | none: it never mentions hand-over |
| P-Plan | as PROV-O | none |
| ORG | authority to decide (26) | partly: "approval as a recorded decision tied to a transaction" |
| ODRL | instrument (354); recipient and sender (rule level) | instrument: yes; the rule-level cause ("no actual occurrence of a step"): yes |

- **Recall over 9 (vocabulary, gap) pairs:** 2 found and 2 partly found. In particular,
  **the authorisation link was not named for any vocabulary**, and **PROV-O's missing
  hand-over was not named at all**.
- **Precision of its 76 claims**, checked against the vocabulary files
  (`llm/scoring.tsv`):
  - **50 true** (13 of them trivially, ORG's "no acts");
  - **18 partly true**;
  - **8 false**. The false ones claim a term is missing when it exists:
    - schema.org's `identifier`, `paymentDueDate`, `price` and `Role`, and
      `ReplaceAction` for versions;
    - ODRL's `assignee` and `deliveryChannel`;
    - P-Plan's delegation.
- **What it finds that SEMPL does not check:**
  - monetary amounts (in all 5 vocabularies; also B1's single-source candidate
    "amount");
  - identifiers;
  - segregation-of-duties *constraints*;
  - authorisation thresholds;
  - materiality ratings;
  - typed acts.

  Several of these are fitness gaps an auditor would raise. They are outside the role and
  outcome requirements SEMPL derives.

**Reading.** The model reviewer is broad and unverified. SEMPL is narrow and verified.

- The reviewer raises many plausible issues: 1 in 10 claims is false, and a quarter are
  only partly true.
- It misses the two gaps SEMPL found mechanically in widely reviewed vocabularies.
- The two are **complementary**:
  - the reviewer can propose *candidate requirement kinds* (amount, identifier,
    threshold);
  - SEMPL can then derive them per step and verify each finding two ways.

  That is the "model proposes, the declarative side verifies" division of labour, and a
  candidate input for B1's next round.

## (c) Seeded additions (the cures)

SEMPL: 18 of 18 (S2-3). The other tools were not run on additions. An added property can
only change a pitfall scanner's report about the new property itself, for example its
missing annotations. This is a deviation from the claim-spec's gap set (c), recorded
here.

## Prediction check

| Prediction | Held? |
|---|---|
| HermiT detects 0 | held |
| SHACL detects 0 | held |
| OOPS! detects 0 | **failed**: 9/9, as the P11 symptom |
| the LLM reviewer finds the authorisation gap in at least 1 vocabulary | **failed**: 0, with a partial match on ORG |
| the LLM reviewer makes claims the vocabulary refutes | held (8 false, 18 partly) |

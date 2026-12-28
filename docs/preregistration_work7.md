# Work 7: pre-registrations and status log

This is the part of the internal research log (`docs/sempl_next_steps.md` in the development
repository) that covers this paper, from the first claim-spec of 2026-11-11 on, unchanged. File
headers that cite `docs/sempl_next_steps.md`, "Work 7 ..." or "Work 6 declarative tasks", mean this
text. References to other parts of the log point to material that is not included.

---

## Work 7 — Ontology verification both ways (claim-spec, pre-registered 2026-11-11)

Direction: `../AIFramework/10-Work7_OntologyValidation_Directions.md` (tentative note,
2026-11-07), adopted by the human on 2026-11-11 with a second, inward direction.
**Objective:** find which ontology verification and extension is valuable, and use it
to strengthen the features that already work (role derivation from L3 custody, the
second-route check, outcome symmetry, the sandboxed remove-and-restore, the human gate).

Two tracks over the same semantic layer:

- **Track A (outward):** SEMPL's process semantics check public vocabularies (the
  Paper 5 §4.5 audit, generalised).
- **Track B (inward):** public vocabularies and declared types check and extend SEMPL's
  own L3 layer (the Work 6 declarative tasks S1–S5, never built: Work 6 built only the
  SGNN).

**Order (human decision 2026-11-11):** (1) A-Stage 1 and B1 together; (2) B2;
(3) the Track A gate, then Stage 2 or a recorded null. Each later item gets its own
claim-spec before it is built.

**Data policy (carried).** Public, independently authored vocabularies only. Results on
private or confidential schemas are never used or cited, even anonymised.

### Vocabularies

The three of Paper 5 §4.5 (schema.org, PROV-O, W3C ORG) and three added 2026-11-11, all
stored unchanged with hashes in `data/external/SOURCES.md`:

| Vocabulary | Role in Work 7 | Prediction, stated before any run |
|---|---|---|
| ODRL 2.2 | **Negative control** for authorisation: a policy language with Permission, Duty, assigner and assignee | Authorisation is expressible (a permission's assigner); hand-over is out of scope (ODRL describes rules, not executed acts) |
| P-Plan 1.3 | Plans of processes (extends PROV) | Inherits PROV-O's gaps: no authorisation, no hand-over |
| DPV 2.3 | Legal bases, consent, rights, processing | Can express a legal basis or consent for processing; whether it can name the *decision* that authorised one act is open. Track A only (most of DPV is taxonomy, out of scope for B1) |

### A-Stage 1 — the study (no engine work)

- **A1 Literature review.** Ontology evaluation and validation (SHACL, ShEx, OWL
  reasoning, OOPS!, OntoClean, ontology design patterns, competency questions authored
  and LLM-generated, requirements coverage, BWW ontological completeness, LLM-based
  ontology evaluation) and the semantic-coding line (Martynov's USC, Hardzei's TAPAZ;
  Fillmore's case roles, the functional basis of Hirtz et al., VerbNet, FrameNet).
  Question: does any method derive a vocabulary's requirements mechanically from the
  semantics of the processes it must describe, and verify each finding two ways?
  Output: `records/work7/stage1/literature.md`, every claim with a reference.
- **A2 Landscape.** The table above, plus vocabularies considered and excluded, with the
  reason.
- **A3 Baseline tools.** On all six vocabularies: an OWL reasoner (consistency, and
  unsatisfiable classes), SHACL validation with the shapes each vocabulary publishes (none
  published means nothing to check, recorded as such), and OOPS! if its service is
  reachable (public files only; nothing private is sent). Output: the raw reports and a
  table that says, for each custody gap of Paper 5 §4.5, whether any tool reports it.
- **A4 Grounding case.** A public, worked example (an invoice approved, then paid)
  written in schema.org JSON-LD, plus the competency question "which decision authorised
  this payment?". Pass: the question cannot be answered in the vocabulary's own terms,
  only through a generic property or an extension.

**The gate (unchanged from the direction note).** Proceed to Stage 2 only if (i) A1 finds
no method that derives requirements mechanically from process semantics, or finds one and
the difference is still material; (ii) at least three more vocabularies are in scope,
including a negative control; (iii) the A3 tools report none of the Paper 5 custody gaps.
Otherwise the result stays as published, and the null outcome is recorded.

### B1 — the reverse audit: what public vocabularies say that L3 cannot

**Question.** Which concepts about controlled processes do independently authored
vocabularies share that SEMPL's L3 layer cannot express? Each is a candidate extension
backed by outside evidence, rather than invented to fit a finding.

**Inventory (mechanical, before classification).**

- schema.org: the classes under `schema:Action`, the properties whose `domainIncludes`
  is one of them, and the members of `schema:ActionStatusType`.
- PROV-O, ORG, ODRL, P-Plan: every class and property declared in the vocabulary's own
  namespace. ODRL's named individuals (its action list and operands) are counted
  separately as verbs, not concepts.
- DPV: excluded (above).

**The L3 side.** The concepts the classification may map to: fundamental patterns and
verbs (`cnl_ontology`), roles (`ontology_custody_audit:step_roles/3`), lifecycle stages,
outcome states and condition kinds (`outcome_space`, `condition_kinds`), handling
classes, agent classes, object, time and location ontologies.

**Classification.** Each inventoried term gets one label:

- `covered(L3)`: an L3 concept says the same thing;
- `partial(L3)`: L3 has it only coarsely (e.g. a role without its qualifier);
- `candidate`: about controlled processes, and L3 cannot say it;
- `out_of_scope`: not about controlled processes (web markup, publishing metadata).

There are two classifiers:

- the session author, labelling by the written rule above, frozen before the second
  classifier runs;
- a recorded language-model run (`llm_adapter` live generator, recorded for replay),
  given the same rule and the L3 concept list.

Agreement is reported as Cohen's κ over the four labels. Both classifiers are language
models; this is stated, and the human gate decides any adoption.

**Convergence.** A candidate is **convergent** when terms from at least two independent
vocabularies are labelled `candidate` by both classifiers and name the same missing
concept. (P-Plan extends PROV-O, so the two count as one source.)

**Acceptance and stopping rule.**

- **B1 continues to B1b** (a sandbox test of the top candidates, separately specified)
  if at least 2 convergent candidates exist and κ ≥ 0.6.
- **κ < 0.6:** the classification is not reliable. That is recorded, and only the
  author's labels are reported, as unvalidated.
- **No convergent candidate:** recorded as the null result "L3 already covers what these
  vocabularies say about controlled processes". That is useful in its own right.

**B1b, sketched for continuity (its own claim-spec later).** A candidate earns adoption
only if:

- added to L3 in a sandbox, it yields at least one new, verified finding on the library
  through an existing route;
- the "what does a new class draw from existing ones" check (Paper 5 §9) shows it does
  not pull existing links away;
- the human approves it through the gate.

**What would change the plan.** An A1 finding of prior art that already does the
mechanical derivation stops Stage 2 but not B1/B2, because those strengthen SEMPL
whatever the novelty.

**Outputs.** Everything lands under `records/work7/`: `stage1/` (literature, landscape,
baseline reports, grounding case) and `b1/` (inventory, both label sets, κ, convergent
candidates).

### Work 7 status after step 1 (2026-11-11)

**A-Stage 1** (`records/work7/stage1/assessment.md`):

| Gate condition | Status |
|---|---|
| (i) novel enough | provisional pass |
| (ii) general enough | pass |
| (iii) not caught already | pass |

- **(i)** No method was found that derives requirements mechanically from process
  semantics with two-route verification. The closest is BWW representational analysis
  ("construct deficit"), which is manual and uses a fixed reference ontology. A
  systematic search is still owed.
- **(ii)** ODRL, P-Plan and DPV are in scope. ODRL is the negative control; DPV is a
  possible second control.
- **(iii)** HermiT finds all six vocabularies consistent. OOPS! reports only pitfalls
  on existing elements. schema.org's own SHACL shapes accept the grounding case with no
  link, with an undeclared link and with a wrong link.

**A4 grounding case: pass.** The reader's convention join credits a duplicate payment
to the original approval.

**Finding against Paper 5 §4.5.** PROV-O can state delegated authority for a specific
activity (`qualifiedDelegation` + `hadActivity`), and the step-level profile does not
read it. The PROV-O authorisation count must be revised and re-run before Stage 2. The
schema.org and ORG results are unaffected.

**B1** (`records/work7/b1/summary.md`, `notes.md`):

- κ = 0.589, below the pre-registered 0.6. The classification is not reliable, and
  B1b does not start.
- Both classifiers agree on two convergent candidates: delegation and execution status.
- The disagreement traces partly to an author-side error in the L3 concept list: four
  audit-profile roles were listed as L3 concepts. With those terms excluded, κ = 0.620,
  an exploratory figure that changes nothing.
- A corrected, newly pre-registered re-run of classifier 2 is the way to settle it.

The human decides the Track A gate and whether the B1 re-run is wanted.

### Work 7 step 2 — claim-specs (pre-registered 2026-11-11, human decision the same day)

The human decided three things:

- proceed to Track A Stage 2;
- re-run the B1 second classifier with a corrected concept list;
- build B2.

Each item below is fixed before it is built.

#### B1-R — the corrected re-run of classifier 2

- **Change.** Drop the four audit-profile roles (`membership`, `post`,
  `reporting_line`, `decision_authority`) from `l3_concepts.tsv`. They are requirements
  of the ORG audit, not concepts L3 can express. Nothing else changes.
- **Kept frozen.** The author labels (`labels_author.tsv`, commit ac72eff), the rule
  text, the batching and the model (`claude-sonnet-5`).
- **Run.** Classifier 2 is run fresh into `llm_raw_r2/` and `labels_llm_r2.tsv`. The
  first run is kept as recorded.
- **Decision rule.** The B1 rule is unchanged: κ ≥ 0.6 and at least 2 convergent
  candidates. **This is the last re-run.** Whatever it gives is the B1 result.

#### Track A Stage 2 — items in build order

- **S2-1 PROV-O delegation correction.**
  - In lenient mode, a step's `authorization` requirement under PROV-O is satisfied
    when the vocabulary has a qualification class that:
    - names authority (the existing authority markers);
    - links back to the activity through `prov:hadActivity`.

    That is `prov:Delegation`.
  - Strict mode is unchanged.
  - **Prediction:** PROV-O strict authorisation gaps stay at 16; lenient authorisation
    gaps go from 16 to 0. No other PROV-O count moves.
  - The revision is recorded against Paper 5 §4.5. Its claim "survives the lenient
    reading in all three" becomes "in schema.org and ORG".
- **S2-2 New profiles.**
  - **P-Plan:** step level; a step is a `p-plan:Activity`, a subclass of
    `prov:Activity`, so it inherits PROV-O's properties.
    - Prediction: gaps identical to PROV-O's in both modes.
  - **ODRL:** rule level; a step is the act a `odrl:Permission` permits.

    | Role | ODRL property |
    |---|---|
    | agent | `assignee` |
    | object | `target` |
    | result | `output` |
    | authorization | `assigner` (the issuer of the permission) |
    | recipient, sender | none (ODRL has no executed hand-over) |

    - Prediction (from step 1): no authorisation gap. Recipient and sender gaps on every
      hand-over step, since ODRL describes rules, not executed acts.
    - **Negative-control criterion:** the authorisation detector must report 0 gaps on
      ODRL.
  - **DPV** is deferred to its own claim-spec (scoping its process classes first).
- **S2-3 Verified cure.** For each (vocabulary, class, role) gap, the cure is a new
  property, attached to the step's class, whose name contains the role. It is added in a
  sandbox (a temporary RDF graph, removed afterwards).
  - **Acceptance:**
    1. every gap of that (class, role) closes;
    2. no other gap appears or disappears;
    3. the second route agrees;
    4. the vocabulary graph is byte-identical after cleanup (triple count and a hash).
  - Run on all gaps of schema.org, PROV-O and ORG in both modes.
- **S2-4 Outcome-space expressibility (the second detector family).**
  - For each step, the requirements are the alternative outcomes L3 declares for its
    fundamental (`outcome_space:alternative_outcome/4`).
  - A vocabulary **can state** an outcome when:
    - **strict:** a term of the vocabulary (class, property or named individual) has a
      local name containing the outcome's stem, by a fixed stem table written before the
      run;
    - **lenient:** a generic failure is available (schema.org `FailedActionStatus` with
      `error`; PROV-O `wasInvalidatedBy`).

    | Outcome | Stems |
    |---|---|
    | rejected | reject |
    | returned | return |
    | refused | refus, reject |
    | declined | declin, reject |
    | late | late, overdue, deadline |
    | unauthorized | unauthori |
    | duplicated | duplicat |
    | failed | fail |
    | lost | lost, lose |
    | pending | pending, potential |
    | inconclusive | inconclusive |
    | erroneous | error, erroneous |
    | defective | defect |
    | damaged | damag |
    | aborted | abort, cancel |
    | not_started | potential |
    | not_completed | fail |
    | not_received, not_dispatched, not_learned | none |

  - **Second route:** a direct RDF query per term.
  - **Seeded benchmark:** remove each matched term in turn; the outcomes it was the sole
    match for must become gaps, and nothing else may change.
  - **Prediction (stated, not a criterion):** schema.org can state rejected, returned,
    failed, pending and aborted, but not late, unauthorized, duplicated or inconclusive.
- **S2-0 Systematic literature search** (to settle gate i).
  - **Source:** a scripted query of the DBLP publication API, 2015–2026.
  - **Queries:** "ontology completeness", "ontology coverage evaluation", "construct
    deficit", "representational analysis ontology", "ontology requirements process
    model", "vocabulary expressiveness evaluation", "competency questions generation
    evaluation", "ontology gap detection".
  - **Screening:** titles are screened by a written criterion — a method that evaluates
    an existing vocabulary against requirements derived from process descriptions. The
    candidates are read.
  - **Output:** `records/work7/stage2/search/` (raw hits, screened list, verdict).
    - Gate (i) **fails** if a screened paper does mechanical, process-derived
      requirement derivation over an existing vocabulary.
    - Otherwise it **passes**, with the representational-analysis credit.
- **Later Stage 2 items** (each with its own claim-spec): the hand-over grade
  hypothesis, model-proposed mappings validated against the hand-written ones, DPV, the
  full benchmark with head-to-head, and the companion paper.

#### B2 — semantic types for the slots of a step

- **Declarations.** `data/slot_types.pl` states one rule per slot of
  `action(Id, Verb, Actor, Tool, Object, Aux, Result)`:

  | Rule | Requirement |
  |---|---|
  | **T1 verb_declared** | the verb has an L3 fundamental |
  | **T2 actor_can_act** | the actor's class is an L3 agent class other than artifact |
  | **T3 tool_is_instrument** | the tool is the actor, or its class is `system_component`, `artifact`, `unspecified_agent`, or a `tool_ontology` class. A person or organisation as another actor's tool is a violation |
  | **T4 object_is_not_party** | the object's class is not a party class (person, organisation, system component) |
  | **T5 movement_counterpart** | the aux of a movement step is a party, `none`, or `at(Party, Location)` |
  | **T6 entity_typed** | every atomic entity in the actor, tool, object and aux slots has a declared class (process entity, agent class or tool class), or is `none` |
  | **T7 class_in_taxonomy** | every declared class is an L3 agent class type |
  | **T8 result_names_object** | the result's object part is the object slot |
  | **T9 produced_before_used** | in declared order, an object's first appearance is a creation or a receiving movement |

  The checker (`src/semantic/slot_types.pl`) reads these declarations and changes
  nothing in the engine.
- **Disclosure.** Slot statistics of the library were probed while designing these rules
  (2026-11-11, before this spec). The intact-corpus run is therefore **not** a blind
  test. The seeded benchmark is the test.
- **Seeded benchmark** (the acceptance criterion). For every process and every rule
  T1–T9, one deterministic mutation of the first eligible step creates one violation of
  that rule:

  | Rule | Mutation |
  |---|---|
  | T1 | the verb becomes `seeded_verb` |
  | T2 | the actor becomes an artifact of the process |
  | T3 | the tool becomes a person of the process who is not the actor |
  | T4 | the object becomes a party of the process |
  | T5 | a movement step's aux becomes an artifact |
  | T6 | the tool becomes `seeded_untyped` |
  | T7 | the actor's declared class is overridden to `seeded_class`, in the sandbox |
  | T8 | the result's object part is renamed |
  | T9 | a creation step is moved after the first use of its object |

  - **Recall:** the checker reports that (rule, step).
  - **Precision:** the findings added by the mutation (mutated minus intact) are exactly
    that one.
  - **Acceptance:** recall = 1.000 and precision = 1.000 over all eligible (process,
    rule) pairs. Ineligible pairs are counted and listed.
- **Intact corpus.** All findings are reported and triaged by the author into:
  - **(a)** a defect in the declarations of a process;
  - **(b)** a convention the slot declarations must state (a declaration to add, under
    human review);
  - **(c)** a wrong rule.

  Only (c) counts as a false alarm. The human confirms the triage. No library file is
  changed by B2. Corrections are proposals.
- **Guardrails:** unchanged (declarative precision 0.963542, live_mutation 0, terminal
  precision 1.000), since the engine does not call the checker.

### Work 7 status after step 2 (2026-11-11)

**B1-R (final B1 result)** — `records/work7/b1/summary_r2.md`, `notes.md`.

- κ = **0.614**, against the 0.6 threshold.
- Two convergent candidates:
  - **delegation**: schema.org, PROV-O and ODRL;
  - **execution status**: schema.org and PROV-O/P-Plan.
- By the rule, B1 continues to B1b, which needs its own claim-spec.
- Caveats: the margin is 0.014, and the model labels 104 candidates against the author's
  60, agreeing on 58 of the author's 60.

**Track A Stage 2** — `records/work7/stage2/`.

- **S2-0, literature search.** Gate (i) passes, with credits.
  - DBLP's API was blocked by a bot check, so OpenAlex was used: a recorded deviation.
  - 1,560 hits, 86 after the prefilter, 10 abstracts read.
  - None derives requirements from process semantics.
  - Credits the paper must carry: representational analysis, Themis, the 2026 paper on
    mutation testing of coverage evaluators, and OntoExtend.
- **S2-1, the PROV-O delegation correction.** As predicted: strict authorisation stays
  at 16, and lenient goes from 16 to 0.
  - Paper 5 §4.5's sentence "survives the lenient reading in all three" holds for
    **schema.org and ORG only**.
  - The 16 return when `hadActivity`'s domain is removed.
- **S2-2, new profiles.**
  - P-Plan's gaps equal PROV-O's.
  - **ODRL, the negative control, passes:** 0 authorisation gaps, and the 16 appear when
    `assigner` is removed.
  - Not pre-registered: 354 instrument gaps in ODRL, since its tool mapping is empty.
- **S2-3, the verified cure.** **18 of 18 cure units** pass all four checks. Run 1 gave
  16 of 18: the ORG cure name missed the case-sensitive marker, and it was renamed.
- **S2-4, outcome expressibility.**
  - The second route agrees on all 80 (profile, outcome) pairs, and the seeded removals
    score 1.0.
  - **No vocabulary can state "unauthorized".** The outcome family thereby confirms the
    authorisation gap from the other side.
  - PROV-O, P-Plan and ORG cannot name any non-intended outcome except through a generic
    invalidation.
  - The pre-registered substring stems give false "can state" results (late ~ related).
    The exploratory token variant removes most of them.
  - Lesson: a name-based match needs a semantic check.

**B2, slot types** — `records/work7/b2/`.

- **Seeded benchmark:** recall and precision 322/322 on the first run. Acceptance met.
- **Intact library:** 172 findings.

  | Category | Findings |
  |---|---|
  | (a) declaration defects | 56: 48 untyped entities, 6 parties as tools, 2 objects introduced by neutral verbs |
  | (a) or (b), human decision | 67: result names a different object, in 4 older processes; none in the accounting suite |
  | (b) conventions to declare | 34: one root cause, the undeclared class `celestial_body`, accounts for 33 |
  | (c) false alarms | 15, all T9 |

- The T9 false alarms come from first-use verbs taken from the CNL fundamentals only.
  The engine's lifecycle layer declares `detect`, `sort`, `test` and `integrate` as
  creations, and the library convention lets source movements produce objects.
- A T9 revision is **proposed, not applied**: an L3 declaration change goes through the
  human gate.

**Waiting on the human:**

1. confirm the B2 triage;
2. the T9 revision;
3. the celestial-body class;
4. the T8 convention;
5. a B1b claim-spec;
6. the next Stage 2 items: the hand-over grade, model-proposed mappings with semantic
   checks, DPV, and the benchmark and head-to-head.

### Work 7 step 3 — claim-specs (pre-registered 2026-11-11, human decision the same day)

The human decided the following:

- the B2 triage is confirmed;
- the T9 revision is approved;
- the class `celestial_body` is approved as an L3 agent class type;
- the declaration defects are to be fixed, **including T8** (the human chose "defects");
- B1b is to be specified;
- the full benchmark against existing tools is to be run.

#### B1b — do the two convergent candidates earn a place in L3?

B1 left two convergent candidates: **delegation** and **execution status**. Under B1's
rule, a candidate is adopted only if all three hold:

1. added in a sandbox, it yields at least one new, verified finding on the library
   through an existing route;
2. the magnet check shows it does not pull existing links away;
3. the human approves it.

This spec fixes how each condition is tested.

**Delegation.**

- **L3 form.** A declaration `acts_for(Delegate, Principal, Fundamental)`: the delegate
  performs steps of that fundamental under the principal's authority.
- **The derived requirement it adds.** An *automated* decision, meaning a
  `decision_gate` step whose actor is a `system_component`, needs an accountable
  principal. Without a declared `acts_for`, the decision has no one answerable for it.
  - This extends the custody route's authority family (P15-D: self-approval, no
    custody) with a third kind, `no_principal`.
  - It is the internal counterpart of the PROV-O delegation correction (S2-1).
- **The tests:**
  1. **Natural yield.** Count the decision-gate steps with a system-component actor in
     the 38 processes. Each is a `no_principal` finding.
     - Second route: a direct query over `action/7` and the agent classes, not the
       family code.
     - Prediction (stated, not a criterion): at least 1 in the accounting suite.
  2. **Seeded.**
     - For every accounting process with a human decision step, the actor is replaced by
       a system component of the same process. The finding must appear, and nothing else
       in the authority family may change.
     - Adding `acts_for(System, Human, decision_gate)` in the sandbox must then close
       it: the cure.
  3. **Magnet.** The existing authority-family findings (self-approval, no custody)
     must be identical with and without the extension, and so must the custody,
     outcome and analogy counts.
- **Adoption** needs a natural yield ≥ 1, seeded recall and precision of 1.0, a passing
  magnet check, and the human's approval.

**Execution status.**

- **L3 form.** A step occurrence's status: potential, active, completed or failed.
- **Prediction (stated in advance, and the reason the spec expects rejection).** L3's
  outcome space already names the non-intended statuses of an occurrence: `pending`,
  `not_started`, `aborted`, `failed`. SEMPL models processes, not executions. The
  concept is therefore expected to draw almost all its content from existing outcome
  states, and to add no finding the outcome route cannot already make.
- **The tests:**
  1. **Magnet.** Map each status to the outcome states it would absorb. Report the share
     of the outcome-symmetry findings, the 652 absorbed outcomes of Paper 5 §4.2, that
     carry one of those states.
  2. **Yield.** Is there any step finding that needs an occurrence status and that no
     outcome state can express? This is checked on the engine self-models, which are
     the only processes that describe runs, and on the 20 accounting processes.
- **Decision rule.** If the yield is 0, the candidate is **rejected**. The reason
  recorded is "L3 already says it through the outcome space; the gap is one of
  vocabularies, not of SEMPL". Outside vocabularies that lack it remain findings for
  Track A.

**Outputs.** `records/work7/b1b/`. Nothing is adopted into the live L3 without the human
gate. The sandbox uses `setup_call_cleanup`, and the guardrails are unchanged.

#### S2-5 — the full benchmark against existing tools

- **Question.** On the same seeded and natural gaps, what does each tool report?
- **Tools:**
  1. SEMPL's custody detector;
  2. SEMPL's outcome detector;
  3. the HermiT OWL reasoner;
  4. the OOPS! pitfall scanner;
  5. SHACL with schema.org's published shapes;
  6. **a language-model reviewer**: the recorded `claude-sonnet-5`, given the
     vocabulary's step-class properties and the 20 accounting processes' steps in plain
     text. It is asked "which things these processes need to state cannot be expressed
     in this vocabulary?". This is the competency-question-free LLM evaluation baseline
     the literature points to.
- **Gap sets:**
  - **(a) natural:** the Paper 5 and S2 gaps;
  - **(b) seeded removals:** every (class, property) pair that fills a role, as in the
    custody benchmark;
  - **(c) seeded additions:** the 18 cure units, where the gap must disappear.
- **Scoring.** A tool **detects** a seeded removal when its report on the mutated
  vocabulary contains a finding absent from its report on the intact vocabulary that
  names the removed property or the affected class.

  | Tool | Runs on |
  |---|---|
  | HermiT | every removal |
  | OOPS! | the OWL vocabularies (PROV-O, ORG, ODRL, P-Plan): every removal |
  | OOPS! on schema.org | intact only. OOPS! does not read `schema:domainIncludes`, so a removal there is invisible to it by construction, and the 10 MB file is not sent repeatedly to a shared service |
  | SHACL | generated instance data per seeded removal: one instance of the class using the removed property |
  | LLM reviewer | natural gaps only (5 vocabularies, 5 calls). Scored by recall against SEMPL's natural gap roles, plus a hand check of every extra claim it makes as true or false, by reading the vocabulary |

- **Prediction (stated):**
  - HermiT, OOPS! and SHACL detect 0 seeded removals.
  - The LLM reviewer finds the authorisation gap in at least 1 vocabulary and makes
    claims that the vocabulary check refutes.
- **Outputs.** `records/work7/stage2/benchmark/`.

#### Defect fixes (B2 triage category (a), and T8)

- **Order.** One group at a time:
  1. T6, the untyped entities;
  2. T3, a party as a tool;
  3. T9, an object introduced by a neutral verb;
  4. T8, the result naming another object.
- **Checks after each group:** the guardrails and the full suite.
- **Rule.** A group whose fix changes a guardrail value, or breaks a locked test for a
  reason other than the fix itself, is reverted and recorded, not forced.
- **T8 fix.** The result's object part becomes the step's object, and the state is kept
  unchanged.

### Work 7 status after step 3 (2026-11-11)

**Human-approved changes.**

- The B2 triage is confirmed.
- **T9 is revised:** source movements and lifecycle creations may introduce an object.
- **`celestial_body` is an L3 agent class type**, added to `cnl_ontology:agent_class_type/1`
  and to `slot_types:party_class/1`.

Together these remove 48 of the 172 findings: the 15 T9 false alarms and the 33 with the
celestial-body root cause.

**Defect fixes** (`records/work7/b2/fixes.md`). One group at a time; after each, the full
suite, and every guardrail value compared with the baseline.

| Group | Change | Guardrail values |
|---|---|---|
| T6 | 48 entity declarations added | identical |
| T3 | 7 tool slots: a party became the actor | identical |
| T9 | 2 verbs re-authored as `generate` | identical |
| **T8** | the result's object part became the step's object | **declarative precision 0.963542 → 0.885417, below the 0.9 floor** |

- **T9:** `test_declarative_core` was re-locked, because the declarations changed:
  [5, 28, 365, 116, 181] → [5, 28, 368, 116, 175].
- **T8 was reverted**, as the protocol requires.
- **Reading of T8:** the result names are a convention the engine's discovery depends on,
  so the 67 T8 findings are reclassified as **(b)**.
- **Library after the fixes:** 68 findings remain:
  - T8: 67 (the convention);
  - T5: 1 (`at(Object, Stage)`, a declaration awaiting the human).
- **A checker limit:** it reads only the flattened primary path. `ct33j`, on a branch arm,
  was found by hand.
- **Final full suite:** ALL CHECKS PASSED (43 run, 1 known). Every guardrail value is
  identical to the pre-Work-7 baseline.

**B1b** (`records/work7/b1b/`).

- **Delegation, as the `no_principal` kind, meets the adoption conditions:**
  - natural yield 9: payment gateways, and SEMPL's own revision gate and registry hygiene;
  - seeded: 18/18;
  - cure: 18/18;
  - magnet: identical.
- Two of the 9 natural findings are in biological processes, where a principal does not
  apply. The proposal is to restrict the requirement to non-natural processes.
- The prediction "at least 1 in the accounting suite" failed: there are 0.
- A seed-design flaw: the authority family moved in 8 of 18 seeds, through a correct
  `no_custody` consequence of changing the actor.
- **Execution status is rejected**, as predicted: exact magnet share 0 of 652 and yield 0.
  It stays a Track A finding.
- **Awaiting the human:** adoption of `acts_for/3` and `no_principal`, and the choice of
  principal for 7 findings.

**S2-5, the benchmark against existing tools** (`records/work7/stage2/benchmark/results.md`).

- **Seeded removals** (15 role-filling properties):

  | Tool | Detected | Note |
  |---|---|---|
  | SEMPL | 15/15 | all 3,560 affected step-gaps, with precision 1.0 |
  | HermiT | 0/15 | |
  | SHACL | 0/6 | |
  | OOPS! | 9/9 on the OWL vocabularies | **prediction failed**: P11 "missing domain" names the property whose domain was removed. It is a symptom of the removal. It cannot see a never-modelled property, and reports none of the natural gaps |

- **LLM reviewer:**
  - It found 2 and partly found 2 of SEMPL's 9 natural (vocabulary, gap) pairs. It named
    neither the authorisation link nor PROV-O's missing hand-over.
  - Of its 76 claims, 50 are true, 18 partly true and 8 false.
  - It raises requirement kinds SEMPL does not derive: amount, identifier, segregation-of-
    duties constraints, thresholds.
  - Reading: the two are complementary. The model proposes requirement kinds; SEMPL
    derives and verifies them.

### Work 7: human decisions of 2026-11-12, applied

1. **Delegation adopted.**
   - Declarations go in `data/delegation.pl`: `acts_for/4` and `natural_process/1`.
   - The new check is `custody_families:principal_gaps/2`, the `no_principal` kind.
   - Six principals cover the seven non-natural findings. `discovery_process` gained
     `system_owner`: the person answerable for the gate, not a reviewer, as its
     self-model says no human reviews before adoption.
2. **T8 is a declared convention:** `data/result_conventions.pl`, 29 pairs.
3. **T5 accepts `at(Object, Stage)`.**

Result: the intact library has 0 slot-type findings and 0 `no_principal` findings.
`test_naf_audit` was re-locked for the new declared-absence sites.

### Work 7 step 4 — claim-specs (pre-registered 2026-11-15, before any run)

Human decision 2026-11-15: specify the hand-over grade hypothesis and the DPV profile,
put the open items into the plan, then start the strongest next step (S2-8). Order of
build: **S2-8 first** (on the five existing profiles), then S2-6 (DPV), then S2-7 (which
needs DPV). DPV joins S2-8 as an addendum run under the same protocol once S2-6 is built.

Carried for every item:

- public vocabularies only;
- nothing is asserted into the live L3 or the stored vocabularies (sandbox graphs and
  `setup_call_cleanup`, checked by a graph digest);
- guardrails unchanged (declarative precision 0.963542, live_mutation 0, terminal
  precision 1.000);
- model calls use the pinned `claude-sonnet-5` (as in B1 and S2-5), are recorded with
  the prompt hash, and are replayed offline on a re-run.

#### S2-8 — model-proposed mappings, validated by semantic checks (the strongest next step)

The main threat to the validity of every Track A count is the hand-written mapping:
verb → step class, and role → properties (`action_class/3`, `p_role_props/3`). S2-8 tests
whether a model can propose the mappings, and whether SEMPL's semantics can validate each
proposal mechanically before it is used.

- **Proposed.** For each profile (schema.org, PROV-O, P-Plan, ODRL, ORG):
  - step-level profiles:
    - the step class for each of the 8 verbs of the accounting steps (send, generate,
      receive, compare, approve, review, activate, authorize);
    - the properties for each of the 9 step roles (agent, object, result, instrument,
      recipient, sender, input, reference, authorization), or NONE;
  - ORG: the properties for membership, post, reporting_line and decision_authority.
- **Model input.**
  - Given: the vocabulary's terms (the B1 inventory, as in S2-5); a plain definition of
    each verb (its L3 fundamental and direction); a plain definition of each role (the
    audit's own).
  - **Not given:** the hand-written mappings, any gap count, SEMPL's findings.
  - Three independent runs per profile, with the same prompt.
- **Semantic checks**, applied to every proposal before use. A proposal that fails one is
  rejected and counted with its reason:
  - **V1 exists:** the term is in the vocabulary (it has an `rdf:type`).
  - **V2 kind:** a step class is a class; a role filler is a property.
  - **V3 act:** a step class is an act. For schema.org, a subclass of `schema:Action`; for
    the others, the fixed step class (`prov:Activity`, `p-plan:Activity`,
    `odrl:Permission`).
  - **V4 attached:** the property attaches to the proposed step class under the
    profile's own attachment rule (`attached/3`).
  - **V5 range:** a party role (agent, recipient, sender) needs a range that is an
    agent class (a subclass of `schema:Person`, `schema:Organization`, `prov:Agent`,
    `foaf:Agent` or `odrl:Party`), or no declared range. A non-party role (object,
    result, input, reference, instrument) may not have a range that is only an agent
    class.
  - **V6 distinct:** one property may not fill two party roles of the same step class.
    - Distinct roles need properties that tell them apart. This makes a check of what
      the lenient reading calls "the role is lost".
    - On a conflict, agent keeps the property and the other roles' proposals are
      rejected.
  - Authorisation keeps its locked rule (the authority marker). A proposed property for
    it is checked by V1, V2 and V4 only.
- **Measures.**
  1. **Agreement** with the hand-written mapping: exact per cell (sets for roles, with
     Jaccard reported beside them), per profile and overall.
  2. **Validity:** the share of proposals that pass V1–V6, by reason.
  3. **Consequence:** the strict and lenient gaps, re-computed with each run's validated
     mapping (in a sandbox override), compared per (profile, role) with the hand-mapped
     counts.
  4. **Stability:** agreement among the three runs.
  5. **Worth of the checks:**
     - of the rejected proposals, the share that differ from the hand mapping;
     - of the accepted ones that differ, an author triage (model better, hand better,
       both acceptable), with labels frozen before measure 3 is computed.
- **Acceptance.** The claim is that the mappings can be proposed by a model and validated
  by SEMPL's semantics. It holds when:
  1. every proposal of every run goes through V1–V6;
  2. the headline gap classes are the same under the validated model mapping in all
     three runs:
     - schema.org authorisation (strict and lenient);
     - ORG decision authority;
     - PROV-O and P-Plan strict sender and recipient;
     - ODRL 0 authorisation (the negative control);
  3. measures 1, 2, 4 and 5 are reported, whatever their values.

  If condition 2 fails, the failing cell is a mapping-sensitivity finding. It is recorded,
  carried into the paper's limits, and the cell goes to the human.
- **Predictions (stated, not criteria).**
  - schema.org verb → class agreement is at least 6 of 8. The likely disagreement is
    approve: `AuthorizeAction` against `AcceptAction`.
  - In at least one PROV-O run, the model fills recipient or sender with an agent
    property (`wasAssociatedWith` or `qualifiedAssociation`), and V6 or V5 rejects it.
  - Under the validated mappings, all the headline gap classes survive.
- **Output.**
  - Scripts: `scripts/work7/s2_8_mappings.pl` and `s2_8_prompts.py`.
  - Records: `records/work7/stage2/mappings/`:
    - prompts and replies;
    - `proposals.tsv`, `validation.tsv`, `consequence.tsv`, `triage.tsv`;
    - `agreement.md`, `results.md`.
  - The audit gains a sandbox mapping override (`with_mapping_override/3`). It is
    consulted before the hand-written mapping and retracted afterwards.
- **Follow-on, not in S2-8:** the requirement kinds the S2-5 reviewer raised and SEMPL does
  not derive (amount, identifier, segregation of duties, threshold). Proposing a new
  requirement kind is an L3 extension, so it gets its own claim-spec and goes through the
  human gate.

#### S2-6 — the DPV profile (scoped 2026-11-15)

Scoping read the stored file (`dpv-owl.ttl`, DPV 2.3, sha256 `af2aa477…`) before any audit
run, to find its process classes and how its properties attach:

- The acts are `dpv:Processing` and its subclasses (Obtain, Disclose, Use, Transform,
  Store, Remove, Transfer, Copy, Organise, and so on). `dpv:Process` is the container
  that `hasProcessing` links to them.
- 47 properties attach by `schema:domainIncludes`. More than 100 declare no domain:
  DPV's convention is that a property applies to any concept.

The profile, as a stated modelling choice:

- **Attachment.**
  - A property attaches to a class when it has `schema:domainIncludes` on the class or an
    ancestor.
  - It also attaches when it is declared and has no `domainIncludes` at all (an open
    domain).
  - A sensitivity row reports the declared-only reading.
- **Step classes (verb → Processing class).**
  - generate → `Generate`, send → `Transmit`, receive → `Acquire`, compare → `Match`,
    review → `Assess`, activate → `Use`.
  - approve and authorize → `Processing`: DPV has no approval act, and this is noted.
- **Roles.**
  - A role's properties include their `rdfs:subPropertyOf` descendants: by DPV's own
    declaration, a data importer is a recipient.
  - This applies to DPV only, so the locked counts of the other profiles cannot move.

  | Role | Properties |
  |---|---|
  | agent | `hasActiveEntity`, `hasResponsibleEntity` |
  | object, result, input, reference | `hasData` |
  | instrument | `isImplementedUsingTechnology` |
  | recipient | `hasRecipient` (attached to `RightExerciseActivity` only) and its descendants, which have open domains: `hasDataImporter`, `hasDataProcessor`, `hasRecipientDataController`, `hasRecipientThirdParty` |
  | sender | `hasDataExporter` |
  | authorization | strict: the locked authority marker; lenient: `hasLegalBasis`, which names the justification, not the decision (as PROV-O's Delegation names the delegator) |
  | lenient party stand-in | `hasEntity` |

- **Second route:** a direct RDF query that applies the open-domain rule itself.
- **Seeded removals.**
  - Each role-filling property is removed in turn, with every triple it is the subject of.
    An open-domain property attaches by being declared, so removing only its domain
    triples would change nothing.
  - The gaps that only that property filled must appear, and nothing else may change.
- **Verified cure:** as in S2-3, on every DPV gap.
- **Predictions (stated, not criteria).**
  - Strict: authorisation 16, because the marker is case-sensitive, so `hasAuthority` and
    `hasPermission` do not match it. No agent, object, instrument, recipient or sender
    gaps.
  - Lenient: authorisation 0, through `hasLegalBasis`.
  - The declared-only reading gives gaps on almost every role.
  - The plan's question "can DPV name the decision that authorised one act?" is answered
    by the strict row.
- **Licence.** The file declares none; it is a W3C Community Group report. Using it in the
  audit is allowed. Copying it into a reproduction repository waits for the licence check.
- **Output.**
  - the profile, in `ontology_custody_audit.pl`;
  - tests in `tests/test_ontology_custody_audit.pl`, with counts locked after the first
    run;
  - the record, `records/work7/stage2/s2_6_dpv.md`.

#### S2-7 — the hand-over grade hypothesis

The hypothesis comes from the direction note (§3): PROV-O's missing hand-over is a missing
**middle grade** of custody. Custody has three grades:

- **held**, by the giver;
- **between**: offered, or in transit (released by the giver and not yet accepted);
- **released**: not held.

The test is whether the vocabularies with a hand-over gap all lack the same grade. If they
do, the gap is one explainable class, not an accident of PROV-O.

- **Profiles:** schema.org, PROV-O, P-Plan, ODRL and DPV. ORG is out of scope: it reads
  custody at the agent level and has no hand-over requirements.
- **Hand-over gap, vocabulary level.**
  - A vocabulary has one when sender or recipient is a strict gap on **every** hand-over
    step: no property of the vocabulary fills the role on any step class.
  - From the locked counts, PROV-O, P-Plan and ODRL have one.
  - schema.org has only class-level recipient gaps (17), so it does not.
  - For DPV, S2-6 decides.
- **Can state a grade (the mechanical reading).**
  - The rule: a term of the vocabulary (a class, property or named individual in its
    namespaces) has a local-name token that starts with a stem of the grade.
  - Tokens split on case changes, digits, underscores and hyphens, and are lower-cased.
  - The rule uses whole-token prefixes because a substring rule would match `owns` in
    "downstream" and `ship` in "membership".

  | Grade | Stems |
  |---|---|
  | held | hold, own, possess, custod, keep, kept |
  | between | transit, intransit, offer, dispatch, deliver, shipment, shipping, shipped, consign, enroute, handover, handoff, pending |
  | released | releas, relinquish, surrender, return, dispos, abandon |

- **Sense check** (the primary reading for the verdict).
  - Every matched term is listed with its definition.
  - The author labels each one: does the term state that grade of an object's custody,
    yes or no.
  - The labels are frozen in a committed file before the model labels the same list.
    Cohen's κ is reported.
  - A grade counts as stateable when at least one matched term has the author label yes.
- **Second route:** a direct RDF scan of the graph, with its own tokeniser.
- **Seeded removals:** each sense-checked term is removed in turn, with every triple it is
  the subject of. A grade that only it matched must become unstateable, and nothing else
  may change.
- **Verdict** (pre-registered, three outcomes):
  - **(A) middle grade:** every vocabulary with a hand-over gap lacks *between* but states
    *held*, and every vocabulary without one states *between*.
  - **(B) whole scale:** every vocabulary with a hand-over gap lacks all three grades, and
    every vocabulary without one states *between*. The single class is then "no custody
    scale", which is not the hypothesis as worded.
  - **(C) rejected:** anything else. The grades do not separate the vocabularies with a
    hand-over gap from those without.

  The mechanical reading's verdict is reported beside the primary one.
- **Prediction (stated, not a criterion):** (B).
  - PROV-O and P-Plan match no grade stem.
  - ODRL matches `Offer` (a proposed policy), which the sense check rejects.
  - schema.org states all three (`OrderInTransit`, `owns`, `ReturnAction`).
  - **DPV is the deciding case:** if it fills sender and recipient but states no
    *between*, the verdict is (C).
- **Output:** the script `scripts/work7/s2_7_grades.pl`, and the records in
  `records/work7/stage2/s2_7_grades/`: `matches.tsv`, `labels_author.tsv`,
  `labels_llm.tsv`, `results.md`.

#### Status — S2-8 run (2026-11-15)

Records: `records/work7/stage2/mappings/` (`agreement.md`, `results.md`, `notes.md`,
`triage.tsv`).

- **Deviation:** 5 of 15 calls stopped at 16,000 tokens with no answer. They were re-called
  once at 32,000, and the truncated replies are kept.
- **Pipeline check:** the hand mapping, fed in as a reply, agrees on 216/216 cells and
  passes V1–V6 192/192. It reproduces every locked count.
- **Agreement:** 113/216 cells.
- **Rejected:** 94/216 proposals (V3 44, V4 43, V6 7). 76 of them differ from the hand
  mapping. The other 18 are V4 rejections that follow from a rejected step class.
- **Triage:** of the 12 accepted proposals that differ, 6 are hand better, 5 both
  acceptable, 1 model better (`ReviewAction`).
- **Predictions:**
  - schema.org verbs 6/8: **held** (review and approve differ).
  - V6 rejects PROV-O's `wasAssociatedWith` for recipient and sender: **held, in all three
    runs**.
  - The headlines survive: **held wherever the requirements were evaluated** (schema.org
    authorisation, PROV-O hand-over, ORG decision authority, ODRL 0 authorisation).
- **Acceptance 2 fails formally in 6 cells (P-Plan sender and recipient), vacuously.**
  - The model maps P-Plan steps to `p-plan:Step` and ODRL steps to `odrl:Action`.
  - V3 accepts only the fixed act class, so P-Plan evaluates 0 of 1,474 requirements and
    ODRL 116, 0 and 116.
  - Two flaws in the design:
    - the acceptance has no coverage condition;
    - V3 ignores the vocabularies' own links (`odrl:action`, `p-plan:correspondsToStep`).
- **Sensitivity outside the headlines:**
  - The model is stricter than the hand mapping on schema.org input and reference: +35
    reference gaps, and +52 input gaps in r3.
  - In PROV-O r1, `wasInfluencedBy` filled authorisation (16 → 0). It passed because the
    authority role is checked only by V1, V2 and V4.
- **Awaiting the human:**
  1. whether to revise V3 to read those links, and add a coverage condition, for a
     re-run;
  2. whether to add a semantic check for the authority role;
  3. whether the generous hand mapping of input and reference stays, as a stated limit.

#### S2-8 revision (human decision 2026-11-15: the recommended fixes; pre-registered before the re-run)

The re-run uses the **same recorded replies**. Only the checks and the acceptance change,
so the model is not asked again and the proposals cannot adapt to the revised checks.

1. **V3 reads the vocabulary's own act link.**
   - For a fixed-class profile, a proposed step class is an act when it is the fixed
     class, or when it is (a subclass of) the range of the profile's declared act link,
     and that link's domain includes the fixed class or an ancestor.
   - The step's requirements are then read on the fixed class, which the link connects
     it to.
   - The links, one per profile, as the vocabularies declare them:
     - ODRL: `odrl:action` (domain Rule or Policy, range `odrl:Action`: "the operation
       relating to the Asset for which the Rule is being subjected");
     - P-Plan: `p-plan:correspondsToStep` (domain `p-plan:Activity`, range `p-plan:Step`).
   - Any other class still fails V3. That includes `odrl:Constraint`, which no act link
     reaches.
   - PROV-O has no such link, and schema.org keeps its subclass-of-Action rule.
2. **Coverage condition.** Acceptance 2 counts a (profile, run) only when the run's
   validated mapping evaluates the same number of requirements as the hand mapping. A
   run below that fails the cell as "not evaluated", never as "gap closed".
3. **V7 authority**, for authorization and decision_authority, beside V1, V2 and V4.
   - The property must have a declared range, and every range class must be either an
     agent class (the decision's maker) or a class whose local name, lower-cased,
     contains an authority marker (the decision itself).
   - A broad relation fails it, because its range admits activities or entities that
     are neither (`prov:wasInfluencedBy`, whose range is Activity, Agent or Entity).
   - The hand mapping passes it: `odrl:assigner` has range `odrl:Party`.
4. **Input and reference stay as hand-mapped.** The hand mapping (instrument or object
   fills them) keeps the locked Paper 5 counts reproducible. The model's stricter reading
   (+35 reference gaps) is reported beside it as a stated limit of the counts for those
   two roles.

**Prediction (stated, not a criterion).**

- P-Plan and ODRL evaluate all 1,474 requirements in every run.
- The P-Plan hand-over gap survives, because the model's PROV-O properties for recipient
  and sender are rejected by V6 or V4.
- V7 rejects `wasInfluencedBy`, so PROV-O r1's strict authorisation is back at 16.
- Acceptance 2 holds in all three runs.

#### Status — S2-8 revision re-run (2026-11-15)

Records: `records/work7/stage2/mappings/notes.md`, with the first run's tables in
`run1_preregistered/`.

- **Pipeline check:** the hand mapping passes V1–V7 192/192, covers all requirements, and
  gives the locked counts.
- **Rejected:** 32 of 216 proposals (V3 1, V4 20, V6 8, V7 3). **All 32 differ from the
  hand mapping.**
  - V7 rejects `wasInfluencedBy` and `wasInformedBy`.
  - V3 still rejects `odrl:Constraint`.
- **Coverage:** complete in every run except ODRL r3 (1,342 of 1,474).
- **Headline gap classes:** they survive under every run's validated model mapping for
  schema.org (authorisation 16 strict and lenient), PROV-O and P-Plan (recipient 149,
  sender 96), and ORG (decision authority 26).
- **Acceptance 2 fails on ODRL only** (6 cells): the negative control's 0 authorisation
  gaps become 16 in all three runs.
  - The cause is one hand-mapping cell: `odrl:assigner` ("the issuer of the Rule") fills
    authorisation.
  - The model uses `assigner` as the agent or the sender, which the triage rates hand
    better, and it proposes no valid authorisation property.
  - As pre-registered, this is a mapping-sensitivity finding for the human. The checks
    were not adjusted.
  - For the paper, ODRL's control is stated with its dependency: authorisation is
    expressible if the rule's issuer is read as the authorising party.
- **Limits, stated beside the hand counts:**
  - the model's stricter reading of schema.org reference (+35) and input (+52 in r3);
  - ODRL's input (+52) and reference (+35) gaps under the model mapping.

#### Human decision 2026-11-15: the ODRL cell

The hand mapping is kept: `odrl:assigner`, the issuer of the rule, fills authorisation. The
negative control stands, and the paper states its dependency:
- ODRL can state authorisation if the rule's issuer is read as the authorising party;
- under every validated model mapping (S2-8), it reads as 16 gaps.

Next, in the stated order:
1. S2-6, the DPV profile;
2. S2-7, the hand-over grade;
3. the S2-8 addendum on DPV.

#### Status — S2-6 DPV profile done (2026-11-15)

Records: `records/work7/stage2/s2_6_dpv.md` and `s2_6_dpv_seeded.tsv`, from the script
`scripts/work7/s2_6_dpv.pl`.

- **Profile.** `dpv` (open domains) and `dpv_declared` (the sensitivity row), in
  `ontology_custody_audit.pl`.
  - The open-domain rule's negation site, `has_declared_domain/1`, is classified as
    `closed_world_declared`.
  - `test_naf_audit` was re-locked: [12, 53, 47, 90, 29] → [13, 53, 47, 90, 29].
- **All predictions held.**
  - Strict: **authorisation 16**, and no other gap. The case-sensitive marker does not match
    `hasAuthority` or `hasPermission`.
  - Lenient: **0**, through `hasLegalBasis`.
  - Declared-only reading: gaps on every role (agent 386, instrument 354, object 288,
    recipient 149, sender 96, …).
  - The plan's question "can DPV name the decision that authorised one act?" is answered
    **no**: DPV can name a legal basis, not the decision.
- **Second route:** agrees on all 1,008 (step class, property) pairs.
- **Seeded removals:** 4 removals (`hasDataExporter`, `isImplementedUsingTechnology` in both
  modes, and `hasLegalBasis` in lenient mode).
  - Recall and precision are 820/820, and no gap disappears.
  - Only 4 properties fill a requirement alone: agent, object and recipient each have
    several properties.
- **Verified cure:** 1 of 1 units passes all four checks (authorisation on `Generate`,
  16 → 0), with the graph digest unchanged.
- **Tests:** two DPV tests added to `test_ontology_custody_audit`, 16 of 16 passing.
- **Consequence for S2-7.** DPV fills sender (`hasDataExporter`) and recipient (the
  descendants of `hasRecipient`) on every hand-over step. It is therefore a vocabulary
  **without** a hand-over gap: the deciding case.

#### Status — S2-7 hand-over grade done (2026-11-15)

Records: `records/work7/stage2/s2_7_grades/` (`results.md`, `notes.md`, `FROZEN.md`).

- **Pre-registered verdict: C (rejected)**, in the primary and the mechanical reading, as
  predicted. DPV is the deciding case: it fills sender and recipient but states no
  *between*.
- **Checks:**
  - 147 stem matches, 20 author yes;
  - the second route (Python, its own tokeniser) agrees on all 147;
  - seeded removals 20 of 20;
  - author against model: 132/147, κ 0.557.
- **Robust under every reading:**
  - PROV-O, P-Plan and ODRL state **no custody grade at all**. The hypothesis as worded (a
    missing middle grade, outcome A) is rejected.
  - Their shared gap class is "no custody scale".
- **Sensitivity (not pre-registered):** under the model's labels the verdict is **B**.
  - The difference is one label: `dpv:ContractOffered`, a contract offered to a party for
    signing.
  - The author labelled it no (a contract-lifecycle status), the model yes.
- **Awaiting the human:** whether `ContractOffered` states the *between* grade (B) or not
  (C, the pre-registered verdict).

#### S2-8 DPV addendum: protocol notes (written before the run)

The same protocol as S2-8 after its revision, on the same footing as the other profiles:

- **V3:** a DPV step class is an act when it is `dpv:Processing` or one of its subclasses
  (S2-6 scoping).
- **V5:** `dpv:Entity` joins the agent classes, as DPV's top class for persons and legal
  entities. Without it, the hand mapping's agent property (`hasActiveEntity`, range
  `dpv:Entity`) would fail V5. The pipeline check must still pass the hand mapping 100%.
- **Inventory:** the model sees `dpv:Processing`'s subtree and every DPV object or
  datatype property, with domain, range and definition.
- **Headline:** strict authorisation 16 and lenient 0, under the coverage condition.

#### Status — S2-8 DPV addendum done (2026-11-15)

Records: `records/work7/stage2/mappings/notes.md` ("DPV addendum").

- **Calls:** 3, all complete.
- **Agreement:** 7–8 of 17 DPV cells.
- **Headline:** strict authorisation 16 and lenient 0, **in all three runs**.
- **Coverage is short: 1,346 of 1,474.** The model maps approve, authorize and activate to no
  DPV class; none of their requirements is an authorisation requirement.
  - So the 6 DPV headline cells fail as "not evaluated".
  - **To the human:** keep the hand mapping (generic `Processing` and `Use`), stating it.
    The headline is unaffected.
- **Pipeline check:** the hand mapping fails V4 on `hasRecipient` (3 of 291). DPV attaches it
  only to `RightExerciseActivity`, and its open-domain descendants fill recipient. Recorded,
  not changed.
- **Acceptance 2 over all six profiles:** 12 failing cells, 6 ODRL (decided) and 6 DPV
  (coverage).
  - A double count in `consequence` was fixed: the revision re-run's "8" was 6 plus 2.

#### Human decisions 2026-11-15: S2-7 and the DPV addendum

1. **S2-7 verdict C stands.** `dpv:ContractOffered` does not state the *between* grade of an
   object's custody; the author label stands.
   - The finding for the paper: **having the hand-over roles and having the custody grades
     are separable.** DPV names both ends of a hand-over and states no custody state.
   - The robust part also goes in: PROV-O, P-Plan and ODRL state no custody grade at all,
     so their hand-over gap is "no custody scale", not a missing middle grade.
   - The model-label sensitivity, which gives B, is reported beside it.
2. **The DPV hand mapping is kept:** approve and authorize map to `Processing`, and activate
   to `Use`. The paper states it, as for ODRL. The authorisation headline is the same under
   both mappings.

#### Open items, put into the plan 2026-11-15 (each needs its own claim-spec when started)

- **O-1 Slot types on every branch arm.**
  - The B2 checker reads only the flattened primary path. `ct33j`, on a branch arm, was
    found by hand.
  - The extension checks every `exclusive_branch` arm, and repeats the seeded benchmark
    on arm steps.
- **O-2 Execution status stays a Track A finding.** It was rejected for L3 (B1b: magnet
  share 0 of 652, yield 0). There is nothing to build; it goes into the paper as a
  finding about the vocabularies.
- **O-3 DPV licence.** Confirm it before any copy into a reproduction repository.
- **O-4 Release.** Push or merge `work7`. With the paper, make a reproduction snapshot in
  the pattern of spl5.
- **O-5 The companion paper.** It carries:
  - the credits from gate (i): representational analysis, Themis, the 2026
    mutation-testing paper and OntoExtend; and Martynov and Hardzei, per the direction
    note;
  - the Paper 5 §4.5 correction: the authorisation gap survives the lenient reading only
    in schema.org and ORG.
- **O-6 The new requirement kinds** from the S2-5 reviewer (amount, identifier,
  segregation of duties, threshold). This is the follow-on of S2-8, and goes through the
  human gate.

#### O-1 claim-spec: slot types on every branch arm (pre-registered 2026-11-15, before the build)

**Why.** `process_actions/2` flattens a process to its primary path, taking the first arm of
each `exclusive_branch/2`. The B2 checker therefore never reads the other arms. Scoping, done
before this spec:

| Process | Gates | Paths | Non-primary arm steps |
|---|---|---|---|
| `clinical_trials` | 2 | 4 | 10 |
| `incident_management` | 3 | 8 | 10 |
| `product_recall` | 1 | 2 | 4 |
| **Total** | | | **24, never checked** |

No branch is nested. `ct33j` was found by hand.

**Build.**
- **Checker:** `slot_types:slot_violations_all_paths/2` enumerates every path through the
  structured actions (`process_structured_actions/2`), choosing one arm at each gate. It runs
  the existing checker (`slot_violations/3`) on each path and returns the union.
  - `slot_violations/2` (the primary path) is unchanged, so B2's locks cannot move.
  - T9 is read per path: the first use of an object on that path.
- **Seeded benchmark** (`scripts/work7/o1_arms_benchmark.pl`). For each branched process,
  each rule T1..T9 and each non-primary arm, one deterministic mutation of the first eligible
  **arm step** (the B2 eligibility, restricted to steps of that arm):
  - recall and precision of `slot_violations_all_paths/2`;
  - the same seeds run through the primary-path checker, for comparison.

**Acceptance.**
1. On every process without branches, the all-paths checker returns exactly what the
   primary-path checker returns. On the primary path of a branched process, it returns at
   least what the primary-path checker returns.
2. Seeded: recall 1.0 and precision 1.0 on the eligible arm mutations.
3. Intact library: every new finding is triaged as in B2, into (a) defect, (b) convention or
   (c) false alarm.
   - Defects are fixed one group at a time, each followed by the full suite and a guardrail
     comparison.
   - Conventions and any L3 change go to the human.
4. Guardrails unchanged (0.963542 / 0 / 1.000).

**Predictions** (stated, not criteria):
- the primary-path checker's recall on the arm seeds is 0, by construction;
- the intact non-primary arms carry **at least one** finding. Most likely is T6, an entity
  that appears only on an arm and was never declared, because B2's T6 fix group read only
  primary paths.

#### Status — O-1 done (2026-11-15)

Records: `records/work7/o1/` (`benchmark.md`, `intact.tsv`, `notes.md`). Checker:
`slot_types:slot_violations_all_paths/2,3` and `process_paths/2`.

- **Acceptance 1 holds:** primary-path findings are kept, and processes without branches
  give identical results.
- **Acceptance 2 holds:** arm seeds recall **41/41** and precision **41/41**. The
  primary-path checker recalls **0/41**.
- **Intact arms: 3 findings.**
  - The T6 defect, `rejection_notice` in `product_recall`, is fixed.
  - The suite passed after the fix, with guardrail values identical to the baseline.
- **Awaiting the human:** the verb `terminate` (T1, `clinical_trials` ct6h and ct33i):
  declare it in L3, or re-author the two steps.

#### Human decision 2026-11-15: `terminate` is a process-control verb

`terminate` stops an object's operation (a dosing schedule, a trial protocol). The object
persists, so this is process control, not destruction.

- It is declared like `activate`, the process-control verb the same gate uses:
  - `cnl_ontology:verb_pattern(terminate, process_control)`;
  - `patterns.pl`: `trm()` in `pattern`, `pattern_atom` and `pattern_direction` (neutral);
  - no lifecycle entry.
- `test_patterns_registry` was re-locked: 69/34/47 → 70/35/48.
- The two O-1 T1 findings close, and the intact arm lock is now `[]`.
- The library comments that call these steps "destruction" are superseded by this decision.

#### O-7 claim-spec: terminal arms, an arm that ends the process (pre-registered 2026-11-15, before any run)

**The gap.** Every `exclusive_branch/2` arm rejoins the backbone. A process cannot declare that
an outcome ends it. In `clinical_trials`, the IRB-rejected arm (ct6e–ct6h, the protocol
withdrawn) is followed in the structure by enrolment (ct7) and everything after. O-1's
all-paths checker reads that impossible path and reports nothing, because its slots are
well-typed. The fault is in the path, not the slots.

**The detector (D1, dependency on the path).** On every path, every object a step depends on
must have been produced earlier on that same path. A step depends on:
- the input (aux) of a creation;
- the object of a non-introducing step.

Each object must come from a creation, a receiving movement or a source movement, exactly as
T9 allows. Parties, `none`, and objects never produced anywhere in the process (external
inputs, as B2 reads them) are exempt.

A D1 finding means the path cannot happen as declared. Either the arm should end the process,
or the backbone is wrong.

**The declaration.**
- `terminal_arm(Gate, Label)` is an L2 fact in the process file, next to `process_branch/3`.
- `process_paths/2` ends a path at the last step of a terminal arm.
- It is a process-authoring declaration, the human's to approve, like any library edit.
  Negation over it is classified `closed_world_declared`.
- The primary path (first arm) is never terminal. `process_actions/2`, the ordering engine
  and the guardrails therefore cannot move.

**Second route.** A direct query over the process module's `normalized_step/7`,
`branch_arm_steps/3` and `main_sequence_ids/1`, not over `process_structured_actions/2`.

**Seeded benchmark.**
1. Removing each declared terminal arm in turn must bring back exactly that arm's D1
   findings, and nothing else.
2. In each non-terminal arm, deleting the first step that produces an object a later step on
   the path depends on must give exactly that dependency's finding.

**Acceptance.**
- D1 seeded recall and precision are 1.0.
- The second route agrees.
- On the intact library, every D1 finding is triaged:
  - (a) terminal arm: proposed as `terminal_arm/2`, and declared only with the human's
    approval;
  - (b) backbone defect: fixed by the B2 protocol, one group at a time with the full suite;
  - (c) false alarm.
- After the approved declarations, D1 is 0 on the intact library. O-1's arm lock and B2's
  locks are unchanged, and the guardrails are unchanged (0.963542 / 0 / 1.000).

**Predictions** (stated, not criteria):
- **`clinical_trials`, IRB-rejected arm:** D1 fires on ct7, which depends on `irb_approval`,
  produced only on the approved arm. Class (a).
- **`clinical_trials`, stop-for-safety arm:** D1 fires at ct34, which depends on
  `continuation_notice`, produced only on the continue arm. This is not obviously (a): after
  a safety stop, the regulatory close-out still happens, so the backbone input may be a
  defect (b).
- **`incident_management` and `product_recall`:** at least one D1 finding in total.
- **Primary paths:** no D1 finding. B2's T9 and the ordering repair already guard them.

**Out of scope.**
- Loops (`loop_back/1`) and rework arms.
- Action-directed gates (`cancel`, `postpone`): L3 already names them, and whether they
  imply a terminal arm is a later question.

**Output.**
- Code: `slot_types` (D1 and terminal-aware paths), and a `terminal_arm/2` reader in
  `process_library_registry`.
- Script: `scripts/work7/o7_terminal_arms.pl`.
- Records: `records/work7/o7/`.

#### Status — O-7 built (2026-11-15); declarations awaiting the human

Records: `records/work7/o7/` (`results.md`, `notes.md`).

- **D1 on the intact library:** 2 findings, both in `clinical_trials`.
  - `ct7` depends on `irb_approval`, on the IRB-rejected path.
  - `ct34` depends on `continuation_notice`, on the stop-for-safety path.
  - Primary paths: 0.
  - Predictions: the `clinical_trials` ones and the primary-path one held. "At least one in
    `incident_management` and `product_recall`" **failed** (0).
- **Second route:** agrees.
- **Sandboxed terminal cure:** each arm closes exactly its finding, and nothing appears.
- **Producer seeds:** 2/2 recalled, with exactly the expected finding. This took three seed
  designs, each recorded before its run. **Limit:** the evidence is thin (2 seeds).
- **NAF audit:** re-locked to [13, 54, 48, 90, 30].
- **Full suite:** ALL CHECKS PASSED, guardrail values identical.
- **Recommended to the human:**
  - declare `terminal_arm(irb_approval_gate, rejected)`;
  - declare `terminal_arm(interim_analysis_gate, stop_for_safety)` too. After a safety stop,
    the backbone's marketing-authorisation route (ct34–ct38) does not apply. The cost is that
    the path loses the trial-master-file archiving (ct43).

#### Human decision 2026-11-15: O-7 terminal arms approved

- **Declared, in `clinical_trials.pl`:** `terminal_arm(irb_approval_gate, rejected)` and
  `terminal_arm(interim_analysis_gate, stop_for_safety)`.
- **D1 on the intact library:** 0.
- **Seeded removal:** removing either declaration in the sandbox brings back exactly its
  finding (tested).
- **Known cost:** the stop-for-safety path no longer archives the trial master file (ct43).
  An arm-level archive step is a possible later addition.

#### Outside Work 7's order: the remaining Work 6 declarative tasks

Track B was to build the Work 6 declarative tasks S1–S5
(`../AIFramework/9-Work6_SleepOnIt_Directions.md` §0B). Work 7 built S1 (B2, the slot
types). The others have not started. They are candidates for after Work 7, each with its
own claim-spec:

- **S2 — goal manipulation as named operators** (generalise, specialise, relax a goal);
- **S3 — the relations between patterns** (causal, temporal, spatial, part–whole);
- **S4 — a three-valued reading where the registry is silent** (well-founded semantics);
- **S5 — repair as a goal** over the declared and derived knowledge.

### Work 6 declarative tasks S2–S5: claim-specs (pre-registered 2026-11-15, before any build)

Human decision 2026-11-15: take up S2–S5. Each is built only after its claim-spec. Carried
for all four:

- read-only toward the live L2 and L3, unless a human approves a change;
- `live_mutation 0`;
- guardrails unchanged (0.963542 / 0 / 1.000);
- `repair_process/2` is never changed by these tasks (Work 5 §13.1).

**Recommended order:** S4 → S2 → S5 → S3. S4 is the smallest and builds on the NAF audit. S2
reuses the attempt controller. S5 only measures. S3 is the most open-ended and needs L3
declarations through the human gate.

#### S4 — a three-valued reading where the registry is silent

- **Gap.** The NAF audit classifies 48 sites as `closed_world_registry`: a negated L3
  registry lookup, where "not listed" is read as "false". For a subject the registry does
  not know at all (an unregistered verb, agent or class), the honest answer is `undefined`.
- **Build.**
  1. `wf_registry/3`: `+Registry`, `+Goal`, `-Value` with Value ∈ {true, false, undefined}.
     It is `undefined` when the goal's subject has no entry in that registry under any
     value (for example a verb with no `verb_pattern/2` at all), `false` when the subject is
     registered but the goal fails, and `true` otherwise.
  2. An instrumented audit run (`scripts/work6/s4_wf_audit.pl`). It evaluates each of the 48
     sites' negated goals on every call the corpus actually makes, through a sandboxed
     wrapper that changes nothing. For each site it records how often the two-valued answer
     ("false") was really `undefined`.
- **Acceptance.**
  - Every one of the 48 sites gets a recorded disposition:
    - `never_undefined`: on the corpus, every subject is registered;
    - `undefined_reached`: names the calls;
    - `not_reached`: the site is never called on the corpus.
  - For every `undefined_reached` site, a proposed treatment, each a governed change through
    the human gate, never automatic:
    - report `unregistered` as `l3_signature` already does;
    - or abstain;
    - or keep closed-world, with a stated reason.
  - The guardrails are unchanged (the audit asserts nothing).
- **Predictions** (stated, not criteria):
  - most sites are `never_undefined` on the curated corpus, because B2's T1 now holds:
    every library verb is declared;
  - `undefined_reached` appears only for inputs from outside the library (a seeded
    unregistered verb);
  - so the main value is a seeded check: on a process with one unregistered verb, at least
    one route currently reports a definite answer where the three-valued reading says
    `undefined`.

#### S2 — goal manipulation as named operators

- **Gap.** The attempt controller's revisions (`refine_problem_definition/5`: replace the
  expected result) and assumption revision are each written as their own procedure. There
  is no shared vocabulary of goal operators.
- **Build.** `goal_operators.pl` with six operators. Each returns a *proposal*: a revised
  goal, plus its provenance. Nothing is asserted; adoption goes through the existing
  revision gate.
  - `generalise`: a constant becomes a variable, or a class its superclass;
  - `specialise`: the inverse;
  - `relax(C)`: drop one constraint;
  - `open_slot(S)`: a generative goal (ex-D-5);
  - `replace_expected(R)`: the controller's existing move;
  - `revise_declaration(F)`: assumption revision's move.
- **Acceptance.**
  1. The controller's existing transcripts, re-expressed as operator applications,
     reproduce the same outcomes byte-identically (on the recorded Phase V and XXI runs).
  2. A seeded set of at least 6 problems, each built to need a specific operator, is solved
     only when the controller may use more than one operator kind. With
     `replace_expected` alone, at most half of them are solved.
  3. `live_mutation 0`, and the guardrails are unchanged.
- **Prediction:** `relax` and `open_slot` solve the seeded problems that `replace_expected`
  cannot. `generalise` is the operator most likely to over-generalise; the revision gate's
  sandbox must reject at least one of its proposals.

#### S5 — repair as a goal (measurement only)

- **Gap.** Finding 10: `repair_process/2` breaks L3 constraints often on seeded shuffles.
  - creation-before-use: 16%;
  - custody hand-over: 22%;
  - custody-before-use: 37%.

  Its causal graph does not use the custody semantics.
- **Build.** `scripts/work6/s5_clp_repair.pl`: ordering posed as a CLP(FD) goal.
  - The variables are step positions.
  - The constraints are the declared L2 ones (`step_precedes`, `object_sequence`) and the
    derived L3 ones (creation-before-use, custody hand-over, custody-before-use, from the
    declarative core).
  - Ties are broken by the input order, so the answer is unique and deterministic.
- **Measure**, on the same 3 seeded shuffles as Finding 10, for both orderers:
  - constraint violations by source;
  - Kendall τ to the ground truth;
  - where they disagree with each other;
  - the CLP model's solution count, its ambiguity.
- **Acceptance.**
  - Both orderers are scored on every corpus process and shuffle.
  - The disagreement is localised by constraint source.
  - Nothing in the engine changes. Any proposal to change `repair_process/2` is written
    for the human, not built.
- **Predictions:**
  - the CLP order violates no declared or derived constraint, by construction;
  - its τ to the ground truth is at least the repair's on the custody-heavy processes;
  - it is *worse* where the ground truth relies on the repair's heuristics for pairs no
    constraint orders (Finding 10's "open pairs").
  - Some processes have more than one CLP solution. That count is the measured size of
    what the declarations leave open.

#### S3 — the relations between patterns

- **Gap.** Gap-invisible disorder (F1). A shuffle of a gap-free DAG leaves no object gap to
  order by, so the engine cannot re-order it. `engine_source` and `engine_execution` sit
  outside coverage for this reason (FE-4).
- **Build.**
  - `data/pattern_relations.pl` declares relations between verb patterns:
    - causal: `enables(V1, V2)`;
    - temporal: `typically_before(V1, V2)`;
    - part–whole: `part_of(V, Composite)`;
    - spatial: `requires_location(V, L)`.
  - Each relation is sourced from an existing L3 fact where one exists (transition
    signatures, lifecycle) and authored otherwise.
  - The authored ones are an L3 change, so they go to the human gate before use.
  - An orderer, `pattern_order/2`, uses only these relations on gap-free inputs, beside the
    engine; it does not change it.
- **Acceptance.**
  - On the FE-4 boundary domains, measure the share of shuffles `pattern_order/2`
    re-orders correctly, against the engine's.
  - On covered domains, `pattern_order/2` must never contradict the ground truth on a pair
    the engine orders correctly (no harm).
  - Every authored relation carries its source.
- **Predictions:**
  - **No help on `engine_source`.** All its steps are `generate`, so verb-to-verb relations
    cannot distinguish them. Its order is a module dependency, not a pattern relation, and
    stays a stated limit.
  - **Partial help on `engine_execution`:** some pairs ordered, not all.
  - So S3's measured value is bounded by how many distinct verbs a gap-free process uses.

#### Status — S4 done (2026-11-16)

Records: `records/work6/s4/` (`results.md`, `notes.md`, `unknown_subjects.tsv`).

- **Build:** `wf_registry.pl` (three-valued, read-only) and the wrapper audit over the 48
  sites. The audit took 4 runs, all recorded in `notes.md`: run 1 was too slow (stopped
  after 14 h); run 2 hit the choicepoint/cleanup trap and is kept as
  `results_run2_phase_bug.md`.
- **Benchmark workload:** 35 of the 40 wrapped sites never read an unknown subject as false.
  The 8 `undefined_reached` sites (benchmark and seeded together) triage as:

  | Count | Class | Sites |
  |---|---|---|
  | 3 | intended closed world (the check *is* "is it known?") | Driver vocabulary self-correction, the request boundary, T1 |
  | 2 | **genuine** | `declarative_core:148` and `ordering.pl:987`: custody-before-use imposed on a step whose verb is unregistered |
  | 1 | L2 scope | `knowledge_gap_core:177`: right on the benchmark, but a three-valued reading needs L2 declarations |
  | 2 | attribution artefacts | the stated limit |

- **Proposals to the human** (none built):
  1. `declarative_core` custody-before-use abstains on an unregistered verb;
  2. the same for `ordering.pl` (inside `repair_process/2`): human-only, Work 5 §13.1;
  3. `knowledge_gap_core:177` consults the process's entity declarations.
- **Predictions:** two held. "undefined only for inputs from outside the library" **partly
  failed**: L2 names are unknown to L3.
- **NAF audit:** re-locked [13, 54, 49, 91, 30].

#### Status — S2 done (2026-11-16)

Records: `records/work6/s2/` (`results.md`, `notes.md`, the transcripts).

- **Build:** `goal_operators.pl` (six operators, each admitted by its own check) and
  `revise_record/3`. The controller gains constraints (`excluded_method`), `expected(open)`
  and the opt-in `operators` policy.
- **Acceptance 1 holds:** the controller's 16 recorded outcomes are byte-identical after the
  refactor.
- **Acceptance 2 holds:**
  - the operators policy genuinely solves **7/7** seeds, each with exactly the operators it
    was built for;
  - `replace_expected` alone solves 1 of the 6 solvable seeds;
  - the default controller solves the two specialise seeds only degenerately.
- **Findings:**
  - `open_slot` coincides with `replace_expected(observed)` on single-conclusion methods.
  - The live methods ontology has no situation hierarchy, so a fixture was used. **To the
    human:** whether to declare a live one (an L3 decision).

#### Status — S5 done (2026-11-16, measurement only)

Records: `records/work6/s5/` (`results.md`, `notes.md`; run 1 is kept as
`results_run1_primal_labeling.md`).

- **The CLP goal** (dual labelling, in input order): on 38 processes × 3 seeds it has 0
  constraint violations. `repair_process/2` has 5/28/368/116/175, its locked counts.
- **Inversions to the ground truth:** CLP 16,625 against the repair's 20,836. The CLP order is
  closer on 22 processes and further on 13.
  - Far closer on the custody-heavy processes (`clinical_trials` 1,896 → 461);
  - worse where the repair's heuristics settle unconstrained pairs (`sales` 0 → 30,
    `rna_transport` 911 → 2,057).
- **Determined processes:** only 2 of 38 (exactly one model).
- **All four predictions held.**
- **Proposal to the human** (not built, Work 5 §13.1): a combined orderer. The constraints
  become hard edges in the repair, and the repair's heuristics become the tie-break, as in
  Finding 10's own proposal.

#### Status — S3 done (2026-11-16): negative

Records: `records/work6/s3/` (`results.md`, `notes.md`).

- **The relations used:** only those sourced from L3 (29 `typically_before` from transition
  signatures, 56 `enables` from movement directions). None was authored.
- **The orderer:** `pattern_order/2`, a measurement beside the engine. It changes nothing.
- **Results:**
  - `engine_source`: no help, as predicted (all `generate`).
  - `engine_execution`: **worse**, 78 → 320 inversions; the prediction failed.
  - **No harm fails:** 19,824 correctly ordered pairs are reversed, in 106 of 114 rows.
- **Reading:** a verb-to-verb relation is type-level. It orders two steps only when they
  share an object, and the object-level custody and creation constraints already express
  that.
  - The relations are **not proposed for ordering**.
  - The open proposal is relations conditioned on a shared object or actor, with the no-harm
    check.

#### Human decision 2026-11-16: take the recommended decisions on S4, S2 and S5

1. **S4, `declarative_core` custody-before-use: adopted.** The constraint is derived only for
   a registered verb (`verb_pattern(P, _)` guard). No corpus verb is unregistered, so the
   locked counts are unchanged, and `test_declarative_core` passes.
2. **S4, `ordering.pl:987` (inside `repair_process/2`): not changed.**
   - The corpus gives no evidence that it matters.
   - The Driver's `conjecture` path reaches it, so a change could move Driver results.
   - It stays a human-only proposal.
3. **S4, `knowledge_gap_core:177` consulting L2: not built.**
   - `build_knowledge_trace/2` takes a bare action list, with no process context.
   - Reaching the process's declarations would mean importing the registry from inside
     `process_model`, the path of the known module cycle.
   - Its answer is already right on the benchmark. It stays a proposal.
4. **S2, live situation hierarchy: not declared.** No live problem needs one; the fixture is
   enough until one does.
5. **S5, the combined orderer: measured (run 3), not adopted.** The constraints are hard edges
   and the repair's output order is the tie-break.
   - It has **16,172** inversions (repair 20,836), and is better than the repair on 28
     processes, worse on 2.
   - It keeps `sales` at 0 and has 0 constraint violations.
   - Adopting it into `repair_process/2` stays human-only, with every locked result
     re-measured.

#### Status — O-3 done (2026-11-16): the DPV licence

The licence is the **W3C Software and Document License** (2023 version), as stated in the
`w3c/dpv` repository's `LICENSE.md`. The DPV primer agrees: use in all cases, with
acknowledgement in published work.

- **Allowed:** copying and redistribution for any purpose.
- **Conditions:**
  - the licence notice goes with the copy;
  - existing notices are kept;
  - modified material is marked as derived.
- The stored file declares no licence itself. `data/external/SOURCES.md` was updated.
- **For the reproduction repository (O-4):** the unchanged DPV file may be included, with the
  licence notice next to it.

#### Status — O-2 done (2026-11-16)

Execution status is recorded as a Track A finding (vocabulary-side, rejected for L3) in the
new findings ledger, `records/work7/paper_findings.md` (row A10). The ledger collects every
Work 7 result with its record and its limits, as the input for O-5.

#### O-6 claim-spec: the requirement kinds raised by the LLM reviewer (pre-registered 2026-11-16; awaiting the human before any build)

**What was raised** (`records/work7/stage2/benchmark/llm/scoring.tsv`): amount, identifier,
segregation of duties and threshold.

| Raised kind | Scored for | L3 today |
|---|---|---|
| amount, identifier | false for schema.org (`price`, `totalPaymentDue`, `identifier`); partly for ODRL and PROV-O | no counterpart |
| segregation of duties | true for PROV-O and ORG | **already derived at process level**: the authority family's `self_approval` kind (the decider must not be the preparer) |
| threshold (authorisation level) | true for PROV-O | no counterpart |

**Part 1: segregation of duties, from what L3 already derives** (no L3 change).

- **The requirement:** for every decision-gate step that the authority family checks for
  self-approval, the vocabulary must be able to state that the decider and the preparer are
  distinct agents. That is a constraint term, or two distinguishable role properties on the
  same decision class.
- **The rule (mechanical):**
  - strict: a property or class whose local-name token is `segregat`, `separat`,
    `distinct`, `conflict` or `four_eyes` (`foureyes`);
  - lenient: the decision class has two distinguishable party properties (the decider and
    the subject or preparer).
- **The checks:**
  - a sense check by frozen author labels, then the model, with κ (the S2-7 protocol);
  - the second route as an RDF scan;
  - seeded removals.
- **Prediction:** strict, no vocabulary of the six can state it. Lenient, schema.org,
  PROV-O (through qualified association) and ORG fail or pass by their party properties.

**Part 2: amount, identifier and threshold** (an L3 change: the human's).

- No library step carries an amount, and L3 has no object attributes. A requirement derived
  from the process semantics is therefore impossible without new declarations:
  - an object attribute kind (`has_amount`, `has_identifier`);
  - a gate parameter (`threshold`).
- **Proposed** only if the human approves those declarations:
  - add the attribute kinds to L3;
  - annotate the accounting library's monetary objects (an L2 edit);
  - then run the audit as in Part 1.
- **Otherwise** these kinds are recorded as a limit, "requirement kinds SEMPL does not
  derive", in the paper. Recommended: **record them as a limit**, since the evidence of need
  comes from one reviewer run.


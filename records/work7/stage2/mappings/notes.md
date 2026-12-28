# S2-8 notes: model-proposed mappings (2026-11-15)

Generated tables: `agreement.md` (measures 1, 2, 4), `results.md` (measure 3 and acceptance 2),
`validation.tsv`, `proposals.tsv`, `consequence.tsv`. The author triage, `triage.tsv`, was
written and frozen after `validate` and before `consequence` was first run.

## Deviation (recorded)

Five of the 15 calls stopped at `max_tokens` 16000 with no answer: PROV-O r1, P-Plan r2, and
ODRL r1–r3. The model was still reasoning when it hit the limit. These are failed calls, not
proposals. They are kept in `truncated/` and were re-called once with `max_tokens` 32000
(`wall_limit` 1500). All five then answered (4,635 to 23,157 tokens). The other ten replies
are the first calls.

## Pipeline check (before any model call)

The hand-written mapping, fed in as if it were a reply:
- it agrees on 216 of 216 cells;
- all 192 of its proposals pass V1–V6;
- it reproduces every locked count.

So the checks do not reject the hand mapping, and the override changes nothing by itself.

## Results

- **Agreement:** 113 of 216 cells are exact (schema.org 12–13/17, PROV-O 14/17, ORG 2–3/4,
  P-Plan 3–8/17, ODRL 3–5/17).
- **Validity:** 94 of 216 proposals are rejected.
  - By reason: V3 44, V4 43, V6 7, V1/V2/V5 0.
  - 76 of the 94 differ from the hand mapping.
  - The other 18 agree with it. All 18 are V4 rejections that follow from a rejected step
    class: with no valid class in that run, no property can attach.
- **V6 caught the predicted stretch in all three PROV-O runs:** `wasAssociatedWith` for
  recipient and sender, already the agent's property. It also caught ODRL r1's `assigner`
  as sender.
- **Triage of the 12 accepted proposals that differ:**
  - **hand better (6):**
    - ODRL assigner as agent, assignee as recipient, assigner as sender;
    - ORG `postIn`;
    - PROV-O `wasInfluencedBy` for authorisation;
    - schema.org `participant` for recipient.
  - **both acceptable (5):**
    - schema.org `AcceptAction` and `EndorseAction` for approve;
    - ORG `member`, `organization` and `heldBy`.
  - **model better (1):** schema.org `ReviewAction` for review.

## Acceptance

1. **Holds:** every proposal of every run went through V1–V6.
2. **Fails, formally, in 6 cells:** P-Plan strict sender and recipient, in all three runs.
   - **Cause:** under the model mapping, P-Plan evaluates 0 of its 1,474 requirements (see
     the table below). The model maps every verb to `p-plan:Step`, which is the planned step,
     not the executed `p-plan:Activity`. V3, as pre-registered, accepts only the fixed act
     class.
   - So the 0 gaps are vacuous: the roles were not filled, they were never asked.
   - ODRL has the same cause, partly. The model maps steps to `odrl:Action`, which arguably
     is the act a Permission permits. Its negative control "holds" in run 2 with 0 of 1,474
     requirements evaluated.

   Requirements evaluated under each mapping (not pre-registered; computed after the
   failure to diagnose it):

   | profile | hand | run 1 | run 2 | run 3 |
   |---|---|---|---|---|
   | schema.org | 1474 | 1474 | 1474 | 1474 |
   | PROV-O | 1474 | 1474 | 1474 | 1474 |
   | P-Plan | 1474 | 0 | 0 | 0 |
   | ODRL | 1474 | 116 | 0 | 116 |
   | ORG | 236 | 236 | 236 | 236 |

3. **Holds:** measures 1, 2, 4 and 5 are reported.

**Where every requirement was evaluated, every headline gap class survives in all three
runs:**
- schema.org authorisation, 16 strict and 16 lenient;
- PROV-O recipient 149 and sender 96;
- ORG decision authority 26.

## Mapping sensitivity outside the headlines

- **schema.org input and reference.** The model says no property states the reference
  object, and in r3 none states the input either. The hand mapping lets `instrument` or
  `object` fill them.
  - Under the model mapping, 35 new reference gaps appear, plus 52 input gaps in r3.
  - The hand mapping is the generous one here.
- **schema.org recipient.** It moves 17 → 0 when the model accepts `participant` (triaged
  hand better), and 17 → 41 in r3.
- **PROV-O authorisation.** In r1, strict authorisation moves 16 → 0. `wasInfluencedBy`
  passes the checks, because authorisation is checked by V1, V2 and V4 only.
  - The triage rates it hand better.
  - This is a gap in the checks: the authority role has no semantic check beyond
    attachment.

## Two flaws in the pre-registered design

1. **Acceptance 2 does not require that the requirements are evaluated.** A rejected step
   class makes a gap class vanish vacuously. Any revision must add a coverage condition
   (the same number of requirements as the hand mapping).
2. **V3 for the fixed-class profiles is narrower than the vocabularies.**
   - ODRL relates an `odrl:Action` to a Permission (`odrl:action`).
   - P-Plan relates a `p-plan:Step` to its executed `p-plan:Activity`
     (`p-plan:correspondsToStep`).

   A check that read these links would accept the model's classes and map them back to the
   class whose properties the steps need. Revising V3 is a decision for the human and needs
   a new run.

# Revision re-run (2026-11-15, human decision: the recommended fixes)

Pre-registered in the plan before this run ("S2-8 revision"). The re-run uses the same
recorded replies; only the checks and the acceptance changed. The first run's tables are
kept in `run1_preregistered/`.

## Changes

- **V3** reads the vocabulary's own act link: `odrl:action` for ODRL,
  `p-plan:correspondsToStep` for P-Plan. The requirements are read on the fixed class.
- **Coverage condition:** a (profile, run) counts only when it evaluates as many
  requirements as the hand mapping.
- **V7 authority:** the property needs a declared range, and every range class must be an
  agent class or an authority-named class.
- **Input and reference** stay as hand-mapped, as a stated limit.

## Pipeline check

The hand mapping, fed in as a reply:
- passes V1–V7 192/192;
- covers 1,474/1,474 requirements (ORG 236/236);
- gives the locked counts.

## Results

- **Validity:** 32 of 216 proposals are rejected (V3 1, V4 20, V6 8, V7 3). **All 32
  differ from the hand mapping**, so no rejection now falls on a hand-mapping term.
  - V3 still rejects `odrl:Constraint`, which no act link reaches.
  - V7 rejects `prov:wasInfluencedBy` (PROV-O r1, P-Plan r2) and `prov:wasInformedBy`
    (P-Plan r3).
- **Triage:** 16 new rows (the ODRL `Action` and P-Plan `Step` class cells), all both
  acceptable. They were appended to `triage.tsv` before `consequence` was re-run.
- **Coverage:** every run now evaluates the hand number of requirements. The exception is
  ODRL r3: 1,342 of 1,474, because its compare steps map to the rejected `Constraint`.
- **Predictions:**
  - P-Plan and ODRL coverage complete: **held, except ODRL r3**.
  - P-Plan's hand-over gap survives: **held in all three runs** (recipient 149, sender 96).
  - PROV-O r1 authorisation back at 16: **held**.
  - Acceptance 2 in all three runs: **failed, on ODRL only**.
- **The headline gap classes survive in all three runs** for schema.org, PROV-O, P-Plan and
  ORG: 8 of the 10 headline checks.

## The finding: the ODRL negative control depends on one hand-mapping cell

Under every model mapping, ODRL has 16 authorisation gaps, the same 16 steps as
schema.org's.

- The hand mapping lets `odrl:assigner` fill authorisation. In ODRL's words, it is "the
  issuer of the Rule": the party whose permission authorises the act.
- The model never put `assigner` there. It used it for the agent (r1, r2) or the sender
  (r3), and proposed no valid property for authorisation: r1 `hasPolicy` failed V4, and r2
  and r3 proposed none.
- S2-2 already showed that removing `assigner` brings the 16 back. S2-8 shows that the
  negative control's pass is the reading of that one property, not a property the
  vocabulary dedicates to authorisation.
- The triage rates the model's use of `assigner` as agent or sender **hand better**: the
  assignee, not the assigner, performs a permitted act.

As pre-registered, this goes to the human as a mapping-sensitivity finding. **The checks
were not adjusted to make it pass.** For the paper, the negative control should be stated
with this dependency: ODRL can state authorisation if its issuer is read as the
authorising party.

## Mapping sensitivity outside the headlines (model mapping against hand)

- **schema.org:** reference +35; in r3, input +52 and recipient 17 → 41 (r1 and r2 take
  `participant`, triaged hand better).
- **P-Plan r1:** instrument +354 and reference +35. The model gave PROV-O's `used` to object
  and input only.
- **ODRL:**
  - the model fills recipient with `assignee`;
  - input +52 and reference +35 (r1, r2);
  - in r3, agent +353, because no valid agent property was proposed.

# DPV addendum (2026-11-15)

The protocol is S2-8's after its revision; the plan has the addendum notes, written before the
run. 3 calls, all complete (2,614–4,971 tokens out); none truncated.

## Pipeline check

- The hand mapping agrees on 17/17 DPV cells and gives the locked counts (16 strict, 0
  lenient) at full coverage (1,474).
- **3 of its 291 proposals fail V4.** All three are `hasRecipient`, which DPV attaches only to
  `RightExerciseActivity`.
- The check is right: on the step classes, `hasRecipient`'s open-domain descendants fill
  recipient, not `hasRecipient` itself. The hand cell lists `hasRecipient` as the base of the
  descendant set.
- The addendum note asked for 100%. This is recorded, not changed.

## Results

- **Agreement:** 7, 7 and 8 of 17 DPV cells.
- **Stability:** 15 of 17 cells are identical in all three runs.
- **What the model proposes:**
  - **no class** for approve, authorize and activate, where the hand mapping uses the
    generic `Processing` and `Use`;
  - `hasOutcome` for result, and `hasDataSource` for sender (r1, r2) and input (r2, r3);
  - no property for reference.
- **Rejected:**
  - `hasRecipient` (V4, ×3);
  - `hasDataSource` as sender (V5, ×2): its range, `DataSource`, is not an agent class.
- **Triage of the 2 accepted proposals that differ:** both hand better. `hasDataSource` as
  input, and `hasOutcome` as result.
- **Headline:** strict authorisation 16 and lenient 0, **in all three runs.**
- **Coverage is short: 1,346 of 1,474 in every run.** The model maps approve, authorize and
  activate to no DPV class, so their 128 requirements are not evaluated.
  - None of them is an authorisation requirement; those sit on generate steps.
  - Under the coverage rule, the 6 DPV headline cells fail as "not evaluated", not as gaps
    closed.
- **Sensitivity outside the headline:**
  - reference +35 in every run (the model proposes no property);
  - sender +96 in r1 and r2 (`hasDataSource` rejected by V5).

## Acceptance 2, all six profiles

12 (profile, run, check) cells fail:

| Profile | Cells | Cause |
|---|---|---|
| ODRL | 6 | the `assigner` cell; human decision 2026-11-15: keep the hand mapping and state the dependency |
| DPV | 6 | coverage |

**Count fix.** An earlier version of `consequence` counted a cell twice when it failed on both
the value and coverage (ODRL r3). The revision re-run's "8 cells" in `results.md` was ODRL's 6
plus that double count. The plan's statement, "fails on ODRL only (6 cells)", was correct.

**To the human:** DPV has no approval or activation act. The hand mapping uses the generic
`Processing` and `Use`, and the model proposes none.
- Recommended: keep the hand mapping, stating it.
- The headline is unaffected either way.

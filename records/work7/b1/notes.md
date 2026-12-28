# B1 notes (written by hand after the pre-registered analysis, 2026-11-11)

## The pre-registered result

- **κ = 0.589**, below the 0.6 threshold (`summary.md`). By the rule, the
  classification is **not reliable**. Only the author's labels are reported, as
  unvalidated, and **B1b does not start** on this evidence.
- Both classifiers label the same two concepts as convergent candidates:
  - **delegation**: schema.org `AssignAction`; PROV-O `actedOnBehalfOf`;
  - **execution status**: schema.org's potential and active statuses and
    `actionStatus`; PROV-O and P-Plan's plan–activity correspondence.

## An error on the author's side, found in the disagreements (post hoc)

The L3 concept list (`l3_concepts.tsv`, family `role`) includes four roles that exist
only as **requirements of the ORG audit profile**: `membership`, `post`,
`reporting_line` and `decision_authority`. They are not concepts L3 can express. The
model mapped ORG's membership, post and reporting terms onto them (`covered:role/...`).
The author's frozen labels call those terms a missing concept (organisational
structure).

- **Exploratory only:** excluding the 14 terms the model mapped to those four roles gives
  **κ = 0.620**.
- This does **not** change the pre-registered decision.
- The way to settle it is a new, pre-registered run:
  - correct the concept list (drop the four audit roles);
  - re-run classifier 2 from scratch;
  - keep the author labels frozen as they are.

## Other notable disagreements

- **ODRL `assigner` / `assignee`.**
  - The author reads them as delegation: a party grants a rule to another.
  - The model reads them as parties (agent, recipient).
  - Both are defensible, which is why ODRL does not count towards delegation's
    convergence.
- **ODRL's policy types** (`Offer`, `Request`, `Agreement`, `Ticket`): the model calls
  them delegation; the author calls them verbs or agreement.
- **Amount.** The model adds four schema.org trade actions and ODRL's `unit` and
  `timedCount`. This is still one source (schema.org) plus a rule-level vocabulary, so it
  is not convergent either way.
- **Cancel.** The model reads `CancelAction` as invalidation. The author uses L3's
  `decision_gate_mode(cancel)`. If the model is right, invalidation becomes convergent
  (PROV-O + schema.org).

## B1-R — the corrected re-run (pre-registered 2026-11-11; the final B1 result)

`summary_r2.md` and `candidates_r2.tsv`.

- **Setup.** The concept list had the four audit-profile roles removed. The author labels
  stayed frozen. The model was the same, and all 15 batches ended normally (end_turn).
- **κ = 0.614**, against the 0.6 threshold.
- **Two convergent candidates:**
  - **delegation**: schema.org, PROV-O and ODRL, three sources. ODRL's
    `assigner`/`assignee` are now labelled delegation by both classifiers.
  - **execution status**: schema.org and PROV-O/P-Plan.
- **Decision:** by the pre-registered rule, **B1 continues to B1b**. B1b needs its own
  claim-spec before it is built.
- **Caveats, for the human gate:**
  - The margin over the threshold is small: 0.014.
  - The model labels many more terms as candidates (104 against the author's 60). It
    agrees on 58 of the author's 60, so its extra 46 are where the classifiers differ.
  - The first run (κ = 0.589) is kept as recorded. This re-run changed one stated input,
    the concept list, as pre-registered.

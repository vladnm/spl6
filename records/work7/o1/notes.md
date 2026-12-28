# O-1 notes: slot types on every branch arm (2026-11-15)

Claim-spec: `docs/sempl_next_steps.md`, "O-1 claim-spec". Generated tables: `benchmark.md` and
`benchmark.tsv`, and `intact.tsv`, which was written before the fix.

## Results

- **Acceptance 1 holds.** Every primary-path finding is kept, and the 35 processes without
  branches give identical results (tested).
- **Acceptance 2 holds.** Seeded on the 6 non-primary arms: all-paths recall **41/41**,
  precision **41/41**. The primary-path checker recalls **0/41**, as predicted.
  - T7 and T9 have no eligible seed on any arm. No arm-only artifact is used only as an
    object, and no arm has a creation followed by a later use.
  - 13 (arm, rule) pairs are ineligible.
- **Intact arms: 3 findings** the primary-path checker never saw. The prediction ("at least
  one; T6 most likely") held.
  - **(a) Defect, fixed:** T6 `product_recall` `rejection_notice`. It is used only on the
    declined arm (pr13r–pr15r) and was never declared; `process_entity(rejection_notice,
    artifact)` was added.
    - **Full suite after the fix:** ALL CHECKS PASSED (44 run, 1 known).
    - **Guardrail values:** identical to the baseline.
  - **To the human:** T1, the verb `terminate` in `clinical_trials` `ct6h` ("trial_protocol:
    withdrawn") and `ct33i` ("dosing_schedule:terminated"). It has no L3 fundamental.
    - Declaring it is an L3 change, in the three verb layers (`cnl_ontology`, `patterns`,
      the lifecycle layer).
    - The other option is re-authoring the two steps with a declared verb.
- **Tests:** three in `test_slot_types` (9 of 9 passing). The intact arm findings are locked
  at the two `terminate` cases until the decision.
- **Cost:** the benchmark runs in about 11 minutes, because every seed re-checks up to 8
  paths. The all-paths tests add about 75 s to `test_slot_types`.

## The `terminate` decision (2026-11-15)

- **Decision (human):** `terminate` is a process-control verb. It stops an object's
  operation, and the object persists.
- **Where it is declared:** `cnl_ontology` and `patterns.pl` (`trm()`), with no lifecycle
  entry, like `activate`.
- **Locks:** `test_patterns_registry` was re-locked (70/35/48).
- **Intact arms:** 0 findings; `test_slot_types` locks `[]`.
- **Full suite:** ALL CHECKS PASSED (44 run, 1 known). Guardrail values are identical to the
  baseline.

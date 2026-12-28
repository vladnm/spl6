# B2: human-approved changes and defect fixes (2026-11-11)

The protocol is in `docs/sempl_next_steps.md`, "Work 7 step 3": one group at a time; after
each, the full suite and the guardrails; a group that moves a guardrail value is reverted.

## Approved declarations (human decisions 1–3)

| Change | Effect on the intact-library findings |
|---|---|
| `celestial_body` declared an L3 agent class type (`cnl_ontology`) and a party class (`slot_types`) | the 33 findings with that root cause disappear (T2 14, T5 11, T7 4, T9 4) |
| T9 revised: source movements and lifecycle creations may introduce an object | the 15 T9 false alarms disappear |

- **Benchmark after the revisions:** recall 308/308, precision 308/308; on the final library (after the T6, T3 and T9 fixes) **311/311** (product_recall gained eligible artifacts). T9 now has 22
  eligible processes, down from 36.
- **A benchmark-generator bug, found on the way.** The T9 mutation still targeted the
  first *non-introducing* use, which under the revision is no longer the object's first
  appearance. That gave recall 10/35 (`benchmark_v2_generator_bug.md`). The generator was
  fixed to target the object's next use.

## Defect fixes

| Group | Change | Steps | Guardrail values | Suite |
|---|---|---|---|---|
| T6 untyped entities | 48 `process_entity` declarations added (system components for the self-model tools, `procurement_system` and `system`; artifacts for product_recall's documents) | 9 processes | **identical** | slot-type lock only |
| T3 party as tool | the tool becomes the actor itself (the library's no-separate-tool convention) | clinical_trials ct17/19/21/41, windows wrn16/17, with their raw counterparts | **identical** | slot-type lock only |
| T9 neutral verb introduces an object | `record` → `generate` (incident_management im65); `select` → `generate` (rna_transport rn20), raw and normalized | 2 | **identical** | `test_declarative_core`: the repair-against-declarations counts move from [5, 28, 365, 116, 181] to [5, 28, 368, 116, 175], because the declarations themselves changed. Re-locked with the reason |
| (found while fixing T3) | clinical_trials ct33j, on a branch arm, also had `pharmacy` as its tool and was fixed with T9. **The checker reads only the flattened primary path**, as process_actions does, so branch arms are not checked: a limit, recorded | 1 | — | — |
| **T8 result names another object** | the result's object part becomes the step's object (129 lines: 67 normalized steps and their raw counterparts) | windows, rna_transport, antibiotic_resistance, clinical_trials | **declarative precision 0.963542 → 0.885417 (FAIL, floor 0.9)** | run_tests, guardrails, declarative_core and engine_foundation fail |

**T8 was reverted.** Its 129 lines were restored by their marker. A diff check confirms
that only the T3, T6 and T9 changes remain.

**Reading.** The T8 findings are **not** defects. The short-form and related-entity result
names (`dvd:sent`, `site_a:enrolled`) carry information the engine's discovery uses: the
declarative-precision benchmark reads them. The triage's "(a) or (b)" question is
answered by the engine: **(b), a convention**.

- Proposal: T8 should accept a result naming a related entity when the process declares
  the relation.
- Until such a declaration exists, T8 is a "naming convention differs" warning, not a
  violation.
- A human decision.

## The library after the fixes

- **68 findings remain in 2 rules** (from 172 in 7):

  | Rule | Remaining |
  |---|---|
  | T8 | 67, reclassified as a convention, see above |
  | T5 | 1: `engine_maintenance:em6`, `at(Object, Stage)`, a convention to declare, awaiting the human |

- Every guardrail value is identical to the pre-Work-7 baseline.

## Adopted conventions (human decision 2026-11-12)

- **T8.** `data/result_conventions.pl` declares the 29 (process, object, named entity)
  pairs behind the 67 findings.
  - The kind of each is computed from the names: 16 `short_form` (one name's tokens
    contain the other's) and 13 `related_entity`.
  - T8 now reports only undeclared pairs; the test `an_undeclared_result_name_still_fails_t8`
    checks this.
- **T5.** `at(Object, Stage)` is accepted as a movement counterpart when the object is an
  artifact, as in the engine self-models.
- **The intact library now has no slot-type findings.** It started with 172.

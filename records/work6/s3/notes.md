# S3 notes: relations between verb patterns (2026-11-16)

Claim-spec: `docs/sempl_next_steps.md`, "Work 6 declarative tasks S2–S5", S3.

## Build

- **`data/pattern_relations.pl`: relations sourced from L3 only.**
  - 29 `typically_before/3`: a declared transition signature whose reverse is never
    declared.
  - 56 `enables/3`: a source movement enables a receptor movement.
  - `part_of/3` and `requires_location/3` are empty: nothing in L3 states them, and
    authoring them is an L3 change for the human gate. No authored relation was added.
- **`scripts/work6/s3_pattern_order.pl`: `pattern_order/2` and the measurement.** Step A
  precedes step B when A's verb relates strictly to B's. Where the relations are silent, the
  input order is kept. Where they cycle, the earliest blocked step is placed and counted as a
  relaxation. The orderer sits beside the engine and changes nothing in it.

## Results

1. **The FE-4 boundary processes** (seeds 1–10).

   | Process | Repair exact | Pattern exact | Repair inversions | Pattern inversions | Relaxations |
   |---|---|---|---|---|---|
   | `engine_source` | 0/10 | 0/10 | 516 | 516 | 0 |
   | `engine_execution` | 0/10 | 0/10 | 78 | **320** | 41 |

2. **No harm** (every process, seeds 1–3): **fails.** `pattern_order/2` reverses **19,824**
   pairs that the engine orders as the ground truth does, in 106 of 114 rows. There were
   2,141 cycle relaxations.

## Predictions

- "No help on `engine_source`": **held**. All 16 steps are `generate`, so no verb relation
  separates them; the order there is a module dependency.
- "Partial help on `engine_execution`": **failed**. The verb relations made it worse (78 →
  320 inversions).
- "S3's value is bounded by how many distinct verbs a gap-free process uses": **held, and
  more strongly**. Even with several verbs, verb-level relations hurt.

## Reading (negative result)

- **A relation between verbs is a type-level fact.** "A send typically comes before a
  receive" does not order two particular steps unless they act on the same object. The
  library uses the same verb pairs in both orders across instances (one receive enables
  the next send), and the sourced relations cycle (generate → send → receive → generate).
- **The useful form of the relation is object-level**, between steps that share an object.
  The custody hand-over and creation-before-use constraints already are that form, and
  `declarative_core` already uses them; S5 measured their value.
- **S3 as specified adds nothing the object-level constraints lack, and it harms orderings
  the engine gets right.** It is recorded as a negative result, and the relations are not
  proposed for use in ordering.
- **What might still help gap-invisible disorder** (a proposal, not built): relations
  conditioned on a shared object or a shared actor, with a measured no-harm check. Or, for
  `engine_source`, declared dependencies rather than verb relations: `engine_source`'s
  order already is its `object_sequence` (module dependencies).

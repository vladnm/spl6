# S5 notes: repair as a goal (measurement only, 2026-11-16)

Claim-spec: `docs/sempl_next_steps.md`, "Work 6 declarative tasks S2–S5", S5. The script is
`scripts/work6/s5_clp_repair.pl`; tables are in `results.md` and `rows.tsv`. Nothing in the
engine changed.

## Design

- **The goal.** Ordering is posed over every declared L2 constraint and every derived L3
  constraint, from `declarative_core:ordering_constraints_from/4`: `step_precedes`,
  `object_sequence`, creation-before-use, custody hand-over and custody-before-use.
- **The solution.** Positions are labelled one by one, each taking the available step that
  comes first in the shuffled input (the dual labelling). This is the model's first solution
  in input order: deterministic and unique.
- **Run 1** (`results_run1_primal_labeling.md`) labelled the step variables leftmost/up
  instead: each step, in input order, took its earliest feasible slot. That rebuilt the
  ground-truth layout exactly (0 inversions), which is not an input-order tie-break. It is
  recorded and superseded.
- **The shuffles.** Seeds 1–3, the same calls as `declarative_core:repair_agreement/6`, so
  the shuffles are Finding 10's.

## Results (run 2), 38 processes × 3 seeds

All 114 rows solved: no timeouts and no cycles.

| | `repair_process/2` | CLP goal |
|---|---|---|
| Constraint violations (step_precedes / object_sequence / creation / handover / custody-before-use) | 5 / 28 / 368 / 116 / 175 | **0** / 0 / 0 / 0 / 0 |
| Inversions to the ground truth, summed | 20,836 | **16,625** |
| Open pairs ordered as in the ground truth (of 41,163) | 24,163 (58.7%) | 24,538 (59.6%) |

- The repair's violation counts are `test_declarative_core`'s current lock. Finding 10's
  older counts (2/29/407/134/311) were taken before Work 7's library fixes.
- **Per process:** the CLP order is closer to the ground truth on **22** processes, further on
  **13**, and equal on 3.
- **Where the two disagree:** 23,549 pairs in total, 19,713 of them open pairs. Most of the
  disagreement lies where no constraint decides.
- **What the declarations leave open:** only **2 of 38** processes are determined
  (`discovery_process` and `engine_maintenance`: exactly one model). Many exceed the
  200,000-state bound.

## Predictions

- "The CLP order violates no declared or derived constraint, by construction": **held**.
- "Its τ to the ground truth is at least the repair's on the custody-heavy processes":
  **held**.
  - `clinical_trials` 1,896 → 461, `product_recall` 1,535 → 544, `procure_to_pay_2`
    1,349 → 670, `expense_reimbursement_2` 553 → 113, `customer_onboarding` 77 → 3.
- "It is worse where the ground truth relies on the repair's heuristics for pairs no
  constraint orders": **held**.
  - `sales` and `shuffle_test` 0 → 30, `rna_transport` 911 → 2,057, `windows` 407 → 760,
    and `vendor_onboarding_2`, `order_to_cash_2`, `payroll`, `tax_payment`,
    `grant_disbursement`, `bank_reconciliation`, `engine_execution`.
  - The repair's heuristics carry real information there.
- "Some processes have more than one solution": **held** on 36 of 38. That is the measured
  room the declarations leave.

## Reading, and the proposal to the human (not built)

- Neither orderer dominates.
  - The constraints are sound: the ground truth breaks none outside the two known `sales`
    facts. Ordering by them alone removes every L3 break and moves closer to the ground truth
    on 22 of 38 processes.
  - The repair's heuristics win where the declarations are silent.
- **A combined orderer** is the natural candidate: the CLP model's constraints as hard
  constraints, and the repair's heuristic order as the tie-break instead of input order.
  - That changes `repair_process/2`, which is a human-only decision (Work 5 §13.1).
  - It also matches Finding 10's own proposal (add the custody edges to the repair graph).
  - If approved it is measured on the same shuffles, with every locked result compared.

## Run 3: the combined orderer (human decision 2026-11-16: measure it, do not adopt)

It uses the same hard constraints, with the repair's own output order as the tie-break. It
is measured beside the engine; `repair_process/2` is unchanged. Run 2's tables are kept in
`results_run2.md`.

| Orderer | Inversions to the ground truth | Open pairs kept (of 41,163) |
|---|---|---|
| Combined | **16,172** | 24,991 |
| CLP, input order | 16,625 | 24,538 |
| `repair_process/2` | 20,836 | 24,163 |

- Constraint violations: 0, by construction.
- Against the repair: **better on 28 processes, worse on 2**.
  - Worse: `rna_transport` 911 → 1,028 and `vendor_onboarding_2` 188 → 221.
  - It keeps what the repair's heuristics did right: `sales` and `shuffle_test` stay at 0.
  - It keeps the constraints' gains: `clinical_trials` 1,896 → 399, `windows` 407 → 386.
- Against the CLP input-order goal: better on 18, worse on 14.
- **Reading:** the two halves are complementary. The constraints remove every L3 break; the
  heuristics settle what the declarations leave open.
- Adopting the combined orderer into `repair_process/2` remains a human-only decision (Work 5
  §13.1). It would need every locked result re-measured, including the declarative
  precision and the two engine terminal-precision guards.

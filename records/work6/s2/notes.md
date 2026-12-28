# S2 notes: goal manipulation as named operators (2026-11-16)

Claim-spec: `docs/sempl_next_steps.md`, "Work 6 declarative tasks S2–S5", S2.

## Build

- **`src/loop/goal_operators.pl`.** Six operators, each a proposal (`propose/4`), with its
  own admission check (`admit/3`); `adopt/3` appends a version only when the check admits it.

  | Operator | Admitted when |
  |---|---|
  | `replace_expected` | the existing revision gate admits it |
  | `open_slot` | the situation has a candidate method |
  | `relax` | the constraint blocks a method that runs bridge-free |
  | `generalise` | the situation has no candidate and the broader one has some |
  | `specialise` | a narrower situation's candidate produces the expected result |
  | `revise_declaration` | never adopted here: proposal only, the human's |

- **`problem_definition:revise_record/3`:** an append-only revision of any field.
- **`attempt_controller`:**
  - constraints now have one meaning, `excluded_method(M)`, giving the verdict
    `refuted(constraint_excludes(_))` and the failure mode `over_constrained`;
  - `expected(open)` accepts any verified conclusion;
  - a new opt-in policy, `run_controller(Id, [operators], _)`;
  - the existing revision move is now `replace_expected` through `goal_operators`, with the
    same gate and the same revision.
- **No live situation hierarchy.** The live methods ontology declares none, so the seeds use
  a fixture `situation_broader/2`, asserted for the run and retracted after. Proposing a live
  hierarchy is an L3 decision.

## Results

- **Acceptance 1 holds.** The controller's 16 recorded outcomes are **byte-identical** before
  and after the refactor (`transcripts_before.txt`, `transcripts_after.txt`):
  - the 5 seeds of `test_attempt_controller` under the full, method-only and problem-only
    policies;
  - the Phase V/XXI demo.

  `test_attempt_controller` and `test_phase_v_demo` pass unchanged.
- **Acceptance 2 holds** (`results.md`). There are 7 seeds: 6 solvable, each built for an
  operator, and 1 unsolvable.

  | Policy | Genuine solves |
  |---|---|
  | operators | **7/7**; each seed used exactly the operators it was built for, including the two two-operator seeds |
  | `replace_expected` alone (problem-only) | **1 of the 6 solvable** (at most half was required) |
  | default controller | 1 of the 6 |

  The default controller and `replace_expected` alone "solve" the two specialise seeds
  *degenerately*: they change the question to what the general situation produces, which
  the genuine-solve scoring excludes.
- **Acceptance 3 holds.** The shared state (L3 verbs, method situations, the fixture
  hierarchy) is identical before and after. No live state is written.
- **Predictions:**
  - "relax and open_slot solve the seeded problems replace_expected cannot": relax
    **held**.
  - **open_slot needs no seed of its own.** With single-conclusion methods,
    `open_slot`-then-verify is the same as `replace_expected(observed)`. It is implemented
    and tested, but it adds no solving power on this method catalog. That is a finding.
  - "the gate must reject at least one generalise proposal": **held**, but by construction.
    The unsolvable seed's broader situation has no methods either, so `generalise` is
    refused and the controller escalates instead of faking a solve.
- **Tests:** `tests/test_goal_operators.pl`, 8 tests.

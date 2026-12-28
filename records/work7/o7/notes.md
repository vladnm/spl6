# O-7 notes: terminal arms and the D1 dependency check (2026-11-15)

Claim-spec: `docs/sempl_next_steps.md`, "O-7 claim-spec". Generated tables: `results.md` (run
3), `intact.tsv`, `seeded.tsv`. `results_run1.md` and `results_run2.md` keep the earlier seed
designs.

## Build

- **In `slot_types`:**
  - `process_paths/3`: terminal-aware, so a path that takes a terminal arm ends with that
    arm;
  - `terminal_arm/3`: reads `terminal_arm/2` from the process file, with the sandbox
    override first;
  - `with_terminal_override/4`;
  - `dependency_violations/2,3`: D1.
- **`slot_violations_all_paths`** now uses the terminal-aware paths. No arm is declared
  terminal yet, so nothing moves.
- **Deviation from the spec:** the `terminal_arm/2` reader lives in `slot_types` (through
  `process_module/2`), not in `process_library_registry`. Same behaviour, one module fewer
  changed.
- **NAF audit:** three new sites, all classified automatically. Re-locked
  [13, 53, 47, 90, 29] → [13, 54, 48, 90, 30].

## Results

- **Intact library, D1:** 2 findings, both in `clinical_trials`.

  | Step | Path | Depends on | Produced only on |
  |---|---|---|---|
  | `ct7` (recruitment plan) | IRB-rejected arm | `irb_approval` | the approved arm |
  | `ct34` (regulatory dossier) | stop-for-safety arm | `continuation_notice` | the continue arm |

  - **Predictions:** both `clinical_trials` predictions held, and so did "no D1 finding on any
    primary path".
  - The prediction "at least one in `incident_management` and `product_recall`" **failed**:
    0 in both.
- **Second route:** a query over the process files' `main_sequence_ids/1`,
  `branch_arm_steps/3` and `normalized_step/7`. It **agrees** on all 3 branched processes,
  and under every sandboxed terminal declaration.
- **Terminal cure, sandboxed:** each non-primary arm declared terminal in turn.
  - The IRB-rejected arm closes exactly `ct7`; the stop-for-safety arm closes exactly `ct34`.
  - Nothing appears in any case, and the other 4 arms move nothing.
- **Producer seeds: 2 of 2 recalled**, each adding exactly the expected finding. There were
  three seed designs, all recorded before their runs:
  1. Run 1 moved the producer after its first dependent. Another introducer (the arm's own
     send or receive) lay in between, so D1 was rightly silent: 0/6, 0 new.
  2. Run 2 required no introducer in between. No arm qualifies: every arm creates an object
     and then sends and receives it. 0 seeds.
  3. Run 3 moves the first dependent before the arm's first introducer, eligible only when
     nothing before the gate introduces the object. 2 arms qualify (`clinical_trials`
     approved, `incident_management` level-1 approved), and both pass.

  **Limit:** the seeded evidence is thin (2 seeds). In the other arms, the objects the steps
  depend on are already introduced before the gate.

## Triage, awaiting the human

1. **`ct7`, the IRB-rejected arm: (a) terminal.** A rejected protocol is withdrawn
   (`ct6h terminate`), and the trial cannot enrol. Proposed: `terminal_arm(irb_approval_gate,
   rejected)`. The sandbox closes exactly this finding.
2. **`ct34`, the stop-for-safety arm: (a) or (b).**
   - **As terminal (a):** this also drops the regulatory close-out on that path (ct34–ct43:
     the dossier, the decision, discarding unused product, archiving the trial master file).
     After a safety stop that still happens in practice.
   - **As a backbone defect (b):** `ct34` makes the dossier from `continuation_notice`,
     which only the continue arm produces. A fix is to give `ct34` an input both arms share.
   - The (b) fix edits a primary-path step (`ct34`, and its raw `ctr34`). By the B2 protocol
     it is run, the guardrails compared, and reverted on any regression.

## Human decision 2026-11-15: both arms declared terminal

- **The declarations:** `terminal_arm(irb_approval_gate, rejected)` and
  `terminal_arm(interim_analysis_gate, stop_for_safety)`, in `clinical_trials.pl`, with
  their reasons.
- **The known cost:** the stop-for-safety path no longer archives the trial master file
  (ct43).
- **D1 on the intact library:** 0 findings, locked in `test_slot_types`.
- **Seeded removal, as pre-registered:** removing either declaration in the sandbox brings
  back exactly its finding (`ct7`, `ct34`). This is tested.
- The O-1 arm lock stays at `[]`.

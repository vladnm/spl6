# S4 notes: a three-valued reading where the registry is silent (2026-11-16)

Claim-spec: `docs/sempl_next_steps.md`, "Work 6 declarative tasks S2–S5", S4. Built:
- `src/declarative/wf_registry.pl`: `wf_registry/2` and `known_symbol/1`. Read-only.
- The audit, `scripts/work6/s4_wf_audit.pl`. It wraps the registry predicates (observation
  only) and runs two workloads: the guardrail benchmark, and `sales` with one unregistered
  verb.

## Runs

Every run is kept; the bugs were in the audit's design, not the engine.

| Run | Outcome | What went wrong |
|---|---|---|
| 1 | stopped after 14 h (2 h CPU, 1.2 GB) | It asserted a fact and walked the stack on every wrapped call, successes included. Now only failing calls are attributed, into counters. |
| 2 | `results_run2_phase_bug.md` | The benchmark workload left a choicepoint, so `setup_call_cleanup` deferred its cleanup. The seeded calls were then recorded under the benchmark phase (the trap the project notes name). Fixed with `once/1`. |
| 3 | valid | — |
| 4 | the record (`results.md`, `sites.tsv`) | As run 3, plus the unknown subjects (`unknown_subjects.tsv`). About 4 minutes. |

## Dispositions (run 4)

| Disposition | Benchmark | Seeded |
|---|---|---|
| never_undefined | 8 | 1 |
| undefined_reached | 5 | 3 |
| no_failing_call | 27 | 36 |
| closed_world_intended (inspection) | 8 | 8 |

- The 8 sites classified by inspection are the hygiene audits (`l3_hygiene`,
  `registry_hygiene`: `member`/`memberchk`) and the two vocabulary-satisfaction checks
  (`satisfied`, `p_satisfied`). In all of them, absence is the finding.
- **Unknown subjects on the benchmark** (library inputs, no seeding):
  - the verb `conjecture`, from the Driver's recorded oracle response (an LLM-proposed verb);
  - the L2 object `input_actions`;
  - entities declared only in process files (`irb`, `regulator`, `pharmacy`, …), mostly in
    positive lookups.

## Triage of the 8 undefined_reached sites

1. **closed_world_intended, 3 sites.** The check is itself "is it known?":
   - `discovery_driver.pl:332`: `self_correct_vocabulary` acts only on an out-of-vocabulary
     verb;
   - `discovery_request.pl:326`: the boundary rejects `out_of_vocabulary(V)`;
   - `slot_types.pl:160`: T1 reports an undeclared verb.
2. **Genuine three-valued cases, 2 sites:** `declarative_core.pl:148` and `ordering.pl:987`.
   - Custody-before-use reads a step whose verb is **unregistered** as a non-receiving use,
     and imposes "its receive comes first". A step with an unknown verb could itself be the
     receive, so the honest reading is `undefined`: derive no constraint.
   - Proposed, for the human:
     - `declarative_core` (a measurement module): abstain on an unregistered verb;
     - `ordering.pl` (inside `repair_process/2`): Work 5 §13.1 makes this human-only, so it
       is written as a proposal and not built.
3. **The L2 scope, 1 site:** `knowledge_gap_core.pl:177`, `\+ agent_class(A, _)` (84 calls,
   subject `input_actions`).
   - The site keeps the gap finder from proposing to create an agent. Here the subject is an
     L2 object, so "not an agent" is right.
   - A three-valued reading must consult L2 too (`process_entity`, as `slot_types:entity_class/3`
     does). Proposed: an entity declared by the process is known. No change on the current
     benchmark.
4. **Attribution artefacts, 2 sites:** `declarative_core.pl:144` and `ordering.pl:983`. The
   unknown call there is the positive `receiving_pattern(RP)` in the same clause (the stated
   limit), not the negated one, which is guarded by `verb_pattern(SP, movement)`.

## Predictions

- "Most sites are never_undefined on the curated corpus": **held**. On the benchmark, 35 of
  the 40 wrapped sites never read an unknown subject as false.
- "undefined_reached appears only for inputs from outside the library": **partly failed**.
  - `conjecture` is from outside: an LLM-proposed verb in a recorded oracle response.
  - `input_actions` is an L2 object inside the library. It is unknown only to L3, which is
    the L2-scope refinement in point 3.
- "On a process with one unregistered verb, at least one route reports a definite answer
  where the three-valued reading says undefined": **held**. The genuine cases are the
  declarative core's custody-before-use constraint and the slot checker's T1, the latter
  intended.

## After the human decision of 2026-11-16 (run 6)

- **`declarative_core:148` closed.** The custody-before-use constraint is now derived only
  for a registered verb. The seeded workload no longer reads the unknown verb as false there;
  the site moved to `never_undefined`.
  - Seeded `undefined_reached`: 3 → 2. What remains is the T1 detector and the attribution
    artefact at `:144`.
  - Run 4's tables are kept in `results_run4.md` and `sites_run4.tsv`.
- **Run 5 looped and was stopped** (stack overflow, 6.5 h). Classifying `wf_registry`'s own
  `\+ known_symbol(S)` in the NAF audit made it a registry site. The audit then wrapped
  `known_symbol`, and the wrapper called `known_symbol` to classify each failure.
  `known_symbol` is now excluded from wrapping, which is why `closed_world_intended` rises
  from 8 to 9.

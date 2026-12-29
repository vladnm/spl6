# spl6 — reproduction materials for *What the Vocabulary Cannot Say*

This repository holds the reproduction materials for the working paper:

> Mikhailov, V. (2026). *What the Vocabulary Cannot Say: Process-Derived, Two-Route-Verified
> Checking of Public Vocabularies and of a Semantic Layer's Own Declarations.* Working paper.
> Zenodo. <https://doi.org/10.5281/zenodo.25735475>

This repository is archived on Zenodo: <https://doi.org/10.5281/zenodo.25735123> (version 1.0.0).

It is the SEMPL engine at the end of the work the paper reports (sempl commit `1d61133`, tag
`work7-merged`, 2026-11-17), with the process library, the six public vocabularies, the
recorded language-model replies, the run records and the test suite.

SEMPL is a declarative engine written in SWI-Prolog. It represents each step of a process
as one fact:

```prolog
action(Id, Pattern, Actor, Tool, Object, Auxiliary, Result).
```

A semantic layer of declarations says what each verb means. From it the engine derives what a
vocabulary must be able to say about a step (who acted, on what, handed to whom, authorised by
which decision) and checks whether the vocabulary has a property for it.

## Requirements

- SWI-Prolog (`brew install swi-prolog`, or `apt-get install swi-prolog`). The full suite was run on
  this copy with version 11.0.4.
- Optional: Python 3.11 with [uv](https://docs.astral.sh/uv/), for the comparison with the existing
  tools (HermiT, SHACL, OOPS!) and the second routes written in Python. HermiT also needs Java.
- Optional: Graphviz, to draw figures again.
- The tests need no network and no API key. Language-model results replay from recorded replies.

## Reproducing the results

```sh
tests/run_all.sh            # everything, about 15 minutes on a laptop
tests/run_all.sh --quick    # the aggregate suite and the benchmark guardrails only
```

**Expected result:** `ALL CHECKS PASSED (45 run, 1 known failures)`.

The known failure is `live_generator_eval`: a held-out set of an earlier phase went stale after
later changes to the library, and refreshing it needs new live model calls. The paper reports no
number from it.

**The registry audit.** `scripts/registry_hygiene_audit.pl` is a separate housekeeping check, not
part of `tests/run_all.sh`. It exits with an error at the reported state because it lists three
declarations as unused: the verb `terminate`, which is used only on a branch arm that the audit did
not read, and two step-to-step signatures (modify to record, record to generate) that no process
uses. They were cleaned up later in the development repository. They are left here so that the
state is the reported one, and the automatic check on GitHub shows this step without stopping on it.

Each script below writes its result file again. To check it, run the script and compare with
`git diff`.

| Paper | Script (`swipl ...`) | Result |
| --- | --- | --- |
| §2 The literature search | `scripts/work7/s2_0_search.py` (needs the network) | `records/work7/stage2/search/` |
| §4.1–4.3 Gaps in the vocabularies, the earlier report corrected, the negative control | the suite `tests/test_ontology_custody_audit.pl` | `records/work7/stage2/s2_1_s2_2.md` |
| §4.4 DPV | `scripts/work7/s2_6_dpv.pl` | `records/work7/stage2/s2_6_dpv.md` |
| §4.5 The verified cure | `scripts/work7/s2_3_cure.pl` | `records/work7/stage2/s2_3_cure.tsv` |
| §4.6 Alternative outcomes | `scripts/work7/s2_4_outcomes.pl` | `records/work7/stage2/s2_4_outcomes.md` |
| §4.7 Existing tools and the model reviewer | `scripts/work7/s2_5_sempl_side.pl`, `s2_5_tools.py`, `s2_5_llm.pl` | `records/work7/stage2/benchmark/` |
| §4.8 Mappings proposed by a model | `scripts/work7/s2_8_mappings.pl validate`, then `consequence` | `records/work7/stage2/mappings/` |
| §4.9 Hand-over grades | `scripts/work7/s2_7_grades.pl verdict` | `records/work7/stage2/s2_7_grades/` |
| §5.1 The reverse audit; delegation, execution status | `scripts/work7/b1_analyse.py r2`; `scripts/work7/b1b.pl` | `records/work7/b1/`, `records/work7/b1b/` |
| §5.2 Typed slots | `scripts/work7/b2_benchmark.pl`; the suite `tests/test_slot_types.pl` | `records/work7/b2/` |
| §5.3 Every branch; terminal arms | `scripts/work7/o1_arms_benchmark.pl`, `scripts/work7/o7_terminal_arms.pl` | `records/work7/o1/`, `records/work7/o7/` |
| §6 Four declarative tasks | `scripts/work6/`: `s4_wf_audit.pl`, `s2_operators_benchmark.pl`, `s5_clp_repair.pl`, `s3_pattern_order.pl` | `records/work6/` |

**Four scripts give a different result now, as expected.** Their records were taken before the
corrections that they led to, and the paper reports both the numbers and the corrections:

| Script | Record | Run again now | Why |
| --- | --- | --- | --- |
| `b1_l3_concepts.pl` | the concept list of 2026-11-11 | three more rows | `celestial_body` and `terminate` were declared later (§5.2, §5.3) |
| `b1b.pl` | 1 natural finding left after the cure | 0 | natural processes were exempted when delegation was adopted (§5.1) |
| `o1_arms_benchmark.pl` | 41/41; 3 findings on the arms | 42/42; none | the 3 findings were fixed, which makes one more seed possible (§5.3) |
| `o7_terminal_arms.pl` | 2 impossible paths | none | the two arms were declared terminal (§5.3) |

The other 13 offline scripts we ran again (12 in Prolog, and `b1_analyse.py`) gave their records
exactly. The scripts that need Python packages or the network (`s2_0_search.py`,
`s2_5_tools.py`, `s2_7_route2.py`, `baseline_tools.py`, `check_grounding.py`, `b1_inventory.py`,
`s2_8_dpv_inventory.py`) were not run again for this copy; their recorded results are included.

The pre-registrations and the log of each run, with the runs that were flawed and repeated, are in
`docs/preregistration_work7.md`.

## What differs from the tagged state

- **Left out:** the archive, internal planning notes, editor and assistant settings, compiled
  Python files.
- **Research log:** only the part on this paper is included, as `docs/preregistration_work7.md`. Some
  file headers and older documents still name the full log (`docs/sempl_next_steps.md`) or other
  files that are left out.
- **Literature search:** the raw replies and the abstracts are left out, because they hold other
  people's texts and contact details. Titles, years and links of all 1,560 hits are kept.
- **Two files** named a folder on the author's computer; the path is shortened
  (`src/kernel/process_model/knowledge_trace.pl`, `tests/test_process_visualizer.pl`).
- **Automatic check:** the GitHub workflow no longer stops at the registry audit (see above).
- **Added:** this README, `LICENSE`, `CITATION.cff`, `data/external/LICENSES.md`, and a new `.gitignore`.

Nothing else is changed.

## Layout

| Path | Contents |
| --- | --- |
| `src/` | the engine |
| `data/` | the semantic layer; `data/external/` holds the six vocabularies, unchanged, with sources, hashes and licences (`SOURCES.md`) |
| `process_library/` | 38 processes, including the two accounting families (`accounting-1`, `accounting-2`) |
| `records/` | run records and recorded language-model replies |
| `tests/` | the suites and their fixtures |
| `scripts/` | the scripts named above, audits, guardrails and the command line (`scripts/sempl`) |
| `docs/` | architecture notes, figures and the pre-registrations |
| `examples/` | input samples and the revised accounting processes |

## The accounting-2 processes

The ten processes in `process_library/accounting-2/` are the author's own models. They use a small
object and role vocabulary grounded in a slice of the accounting taxonomy of WAND, Inc. We thank
Ross A. Leher, CEO of WAND, Inc., for written permission (16 September 2026) to publish research on
the use of the WAND Taxonomies. The taxonomy itself is not reproduced, excerpted or distributed
here.

## Licence

The code and the process models are under the MIT licence (`LICENSE`). The external vocabularies
keep their own licences (`data/external/LICENSES.md`). Nothing here grants rights in the WAND
Taxonomies. If you use this material, please cite the paper (`CITATION.cff`).

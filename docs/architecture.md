# SEMPL architecture: where the code is, where it is going

*2026-11-08. A map of the current code, the simplification done and still open, and
the direction toward a product. Written after Paper 5 (*What the Model Does Not Say*,
<https://doi.org/10.5281/zenodo.24045678>) closed the Work 5 research programme.*

---

## 1. The code today

About 22,000 lines of SWI-Prolog in `src/` (62 modules), 3,900 in `data/` (the
declarations: ontology, patterns, outcome space, condition kinds, agent classes), 6,100
in `process_library/` (38 processes), 18,000 in `tests/` (about 90 suites). The kernel
module, `process_model` (representation, the causal graph, ordering, gap detection and
repair), is one module in six included section files.

### The modules, by layer

`src/` has one directory per layer, in dependency order:

> kernel → semantic → declarative → measures → discovery → loop → product → research

A module imports only from its own layer or a layer to its left. The order is read from
the import graph and enforced by `tests/test_layers.pl`, so the kernel never needs
anything above it and the product never needs a research instrument.

| Layer (`src/…`) | Modules | What it is |
|---|---|---|
| `kernel` | `process_model` (sections in `process_model/`: semantics, ordering, gaps, knowledge_trace, repair, knowledge_gap_core), `process_ontology`, `process_library_registry`, `process_library_runner`, `natural_language_parser`, `explain`, `session_logger`, `process_visualizer`, `dot_review`, `llm_adapter`, `discovery_request` | The seven-slot representation, ordering and repair, the library, explanation, rendering; the one door to a language model |
| `semantic` | `self_inspect`, `registry_hygiene`, `l3_hygiene`, `l3_signature`, `meta_semantic`, `context_alignment_audit`, `source_inspect` | The declarations checked against themselves and against the engine's source |
| `declarative` | `declarative_core`, `custody_query`, `naf_audit` | Discovery questions posed as goals: model counting, failure explanation, the negation audit |
| `measures` | `free_energy`, `boundary`, `heldout_dropout` | Free energy, the coverage boundary, the held-out protocol |
| `discovery` | `control_audit`, `custody_families`, `analogy`, `believable`, `outcome_symmetry`, `outcome_matching`, `fragility_surface`, `skeleton`, `abduction`, `ontology_custody_audit`, `assumption_audit`, `assumption_revision` | The three routes (custody, analogy, outcome symmetry), abduction, the fragility surface, assumption revision |
| `loop` | `discovery_driver`, `discovery_proposal`, `amendment_proposer`, `epistemic_drive`, `expected_free_energy`, `method_construction`, `attempt_controller`, `problem_definition`, `revision_gate`, `gate_execution`, `coherence`, `continual` | Generate, verify, adopt: the drive, the gate, the attempt controller, construction, learning without forgetting |
| `product` | `intake`, `analyse`, `report`, `review`, `export`, `api` | Bring a process in (CSV, BPMN, text), analyse it, review and apply proposals, export; the semantic contract |
| `research` | `believability`, `pairwise`, `revision`, `l3_provenance`, `l3_revision_evidence`, `emergence_watch`, `engine_foundation`, `capstone` | Experiments and observatories behind published results; not in the product build |

Files name each other through search aliases, never relative paths
(`src/sempl_paths.pl`): `use_module(sempl(process_model))` finds a module in
whichever layer holds it, `sempl_data(...)` names a declaration file, and
`sempl_path/2` resolves a path from the repository root. A module can change layer
without any importer changing.

### Other top-level folders

- `data/` — the declarations, and the governance record (adoptions, proposals).
- `process_library/` — the 38 processes.
- `records/` — recorded live language-model evaluations that published results rest
  on; read back offline by tests and by `analogy` and `l3_provenance`.
- `test_results/` — generated output (diagrams, check logs); not tracked.
- `archive/` — retired code, kept with the results that depended on it.

### Entry points

- `scripts/sempl analyse | review | apply | export` — the product command line.
- `scripts/sempl api` (JSON Lines on stdin/stdout) and `scripts/sempl serve [PORT]`
  (HTTP, `POST /api`) — the semantic contract (§4).
- `src/load_product.pl` — the product build: every layer but `research/`
  (`tests/test_product_build.pl` checks that it, and each product command, loads no
  research module).
- `tests/run_all.sh` — every check: the aggregate suite, every standalone suite, the
  guardrails, each with a time limit. `scripts/commit_gate.sh` runs it before a commit.

---

## 2. What was simplified (2026-11-08)

| Action | Why |
|---|---|
| Archived `efe_calibration`, `efe_novelty`, `efe_preference`, `efe_information_gain` and their suites to `archive/` (with `git mv`, history kept) | The probe-value refinement line was rejected in Paper 5 §9; nothing else loaded them |
| Removed uncalled predicates from `process_model` and `process_visualizer`: two superseded topological sorts with their two helpers, a tool-compatibility check that accepted everything (with its always-true helper), and a legacy colour map (about 80 lines). `tool_type/2` was kept: the example files the aggregate suite loads use it | Found by SWI-Prolog's cross-referencer and confirmed by text search over `src/`, `tests/`, `scripts/`, `data/`, `process_library/` and `examples/` |
| One test entry point, `tests/run_all.sh`, with a dated `tests/known_failures.txt` and a time limit per suite | 38 suites were standalone and outside the aggregate runner, so "the tests pass" meant three different commands; a looping suite once held a run for hours |
| Moved seven stale root guides to `docs/legacy/`; rewrote `README.md` | They described the layout of the first weeks (files that no longer exist) |
| The ontology load banner now goes to stderr | Standard output must stay clean for machine protocols |
| Moved the recorded evaluations (`believable`, `filled`, `revised`; 1,441 files) from `test_results/` to `records/`; `test_results/` is no longer tracked | The generated-output folder was also the store of irreplaceable live recordings |
| `src/` split into eight layer directories; every import rewritten to the `sempl(...)` aliases; the layer order enforced by a test | The layers were only a reading of the import graph. Ten imports crossed it the wrong way; each was a module in the wrong layer (for example `llm_adapter` and `explain` belong to the kernel), not a design knot, so moving 10 modules made the graph a clean order |
| Paths resolved from the repository root (`sempl_path/2`) instead of the module's directory or the working directory | Three default review-queue files (`proposed_amendments`, `discovery_proposals`, `discovery_adoptions`) were resolved against the working directory, so the default writers would have written outside the repository when run from its root |
| `process_model.pl` (3,600 lines) split into six included section files; the module file keeps the interface and imports (360 lines) | One file held five subsystems; the ordering section alone is 1,360 lines |
| A product load file, `src/load_product.pl`, and a test that the product build loads no research module | The research instruments stay in the repository but out of the product |

**Measured and left as is.**

- **No duplicated modules.** Similar names (`revision` / `assumption_revision` /
  `revision_gate`, `believable` / `believability`, `report` / `explain`) have distinct
  roles.
- **95 exported predicates are used only inside their own module.** Most are `print_*`
  reports (the interactive interface) or deliberate API; they were not removed.
- **One known-stale suite.** `live_generator_eval`'s frozen held-out set: 4 of 29 cases
  no longer qualify after later corpus changes. Re-freezing it needs new live calls: a
  decision, recorded in `tests/known_failures.txt`.

---

## 3. Structural work still open

- **`archive/` is frozen as it was.** Its files keep their old relative imports and do
  not load in the new layout; they are kept for the record, not to run.
- **Tests and scripts still import data files by relative path** (`'../data/…'`). They
  do not move, so this is correct; switching them to `sempl_data(...)` is cosmetic.
- **The semantic contract's next operations** (`analyse`, `validate`, `explain`, §4).

## 4. Toward a product: the architecture

### The principle: the contract is the centre

The design note on combining Prolog with the BEAM (`docs/BEAM-Prolog.rtf`) makes one
recommendation that holds whatever runtime is chosen: **make the semantic contract,
not the Prolog engine and not the agent runtime, the centre of the system.** Callers
ask the engine questions through typed, versioned requests and get typed, versioned
answers, so the engine, the agent runtime and the learned components can each change
without the others depending on their internals.

`src/api.pl` (contract 0.1) is the first step, built 2026-11-08:

- **Status is explicit:** `ok`, `not_found`, `invalid_request`, `timeout`, `error`;
  never a Prolog failure.
- **Every answer is versioned:** the contract, the engine commit and a hash of every
  declaration file, so an answer is a statement about a particular semantic state.
- **Every answer is bounded:** a deadline per request.
- **The closed-world reading is stated:** "blocked" means blocked by what the process
  declares, never "shown false". The note's warning, that false and unknown must not be
  conflated, is built in.
- **Two transports today:** JSON Lines on stdin/stdout (the framing of an Erlang port or
  a Python subprocess) and HTTP. Read-only.
- **Operations in 0.1:** `version`, `processes`, `explain_step`, `determinacy`.
  Next: `analyse` (a process file in, findings and proposals out), `validate` (a
  proposed change, verified in the sandbox), `explain` (a finding's derivation).

### Three languages, three jobs

| Job | Runtime | Status |
|---|---|---|
| Meaning, inference, verification, the governance record | **SWI-Prolog** | The engine. Stays the only place where meaning is defined |
| Learning over the governing graph (Work 6) | **Python** | Next. Through SWI-Prolog's built-in bridge (`library(janus)`, working in this install) or the graph export |
| Many agents, supervision, distribution | **BEAM** (Erlang/Elixir) | Later, only when a multi-agent runtime is needed |

**Python is the right home for the graph neural network.** PyTorch Geometric is the most
complete and most used graph-learning library; the knowledge-graph-embedding baselines
(PyKEEN) are Python too. The alternatives are narrower:

- Julia's GraphNeuralNetworks.jl is the only comparable library in another language.
- In JAX or TensorFlow the graph libraries are smaller.
- The BEAM has general tensor and neural-network libraries (Nx, Axon) but no mature
  graph-learning library: message passing would have to be written by hand.
- Rust and Java have none of note.

The learned model only proposes, in a batch "night" cycle, and never decides. So Python
needs no place on the live path:

- train in Python;
- exchange the governing graph through a versioned export (the contract's knowledge
  hash identifies it);
- return proposals as candidate goals the engine verifies.

If inference is ever needed elsewhere, a trained model can be exported (for example to
ONNX) and run without Python.

**Integration order:**

1. **Now:** the contract over stdin/stdout and HTTP; the engine is a service, not a
   library.
2. **Work 6:** a Python package that reads the graph export (or calls the engine through
   `janus`), trains, and writes proposals back through the contract. Pin a Python
   environment for it: `janus` currently uses the system Python 3.9.
3. **Later, if and when there are many agents:** a BEAM application whose agents call
   the engine through the contract (a port first, an HTTP service when it must scale),
   with OTP supervision, a durable decision ledger, and versioned knowledge snapshots, as
   the note describes. Not before there is a use for it: a third runtime is a cost
   until it is needed.

### What the note adds that SEMPL already has, and what it does not

| The note asks for | In SEMPL |
|---|---|
| Inference separated from decision | Yes: the engine proposes, a human gate decides (verify-before-adopt) |
| Provenance for every consequential conclusion | Partly: findings carry their method and semantic basis; the governance record (adoption log, proposals, decisions) is kept as data |
| Versioned knowledge, answers tied to a version | New in contract 0.1 (the knowledge hash); not yet snapshots that can be queried |
| False versus unknown made explicit | Stated per answer (`reading`); a third truth value is a Work 6 task |
| An append-only decision ledger linking knowledge, inference and execution | Partly (the adoption log, the review log); one ledger is a product task |
| Explicit answer cardinality (0, 1, N, timeout) | Status and deadline in 0.1; multi-answer operations are not exposed yet |

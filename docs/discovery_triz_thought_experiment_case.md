# D9 — TRIZ and Thought Experiments as Engineered Discovery

*Discovery Phase, case study 2 (human / engineered). Companion to the Discovery
Phase Plan in [sempl_next_steps.md](sempl_next_steps.md) and the human counterpart
to the natural antibiotic case [discovery_antibiotic_case.md](discovery_antibiotic_case.md).
Status: analysis complete, 2026-06-25. Machine-readable contributions:
[data/problem_solving_ontology.pl](../data/problem_solving_ontology.pl).*

## Purpose

D4a/D4b analysed one **natural** discovery process (antibiotic resistance) as an
information system: blind variation, an external constraint that *filters but does
not write*, selection, fixation. D9 is its **engineered** counterpart. It analyses
two human traditions of deliberate problem solving —

1. **TRIZ** (Altshuller's *Theory of Inventive Problem Solving*): a catalogue of
   40 generalized inventive principles plus the "resolve a contradiction by
   separation" move, and
2. **Thought experiments**: the reasoning moves (idealization, limiting case,
   counterfactual, symmetry/invariance, elimination) by which a conclusion is
   reached *by derivation*, with no physical or generational trial —

and maps the parts that **reformulate cleanly** onto SEMPL primitives
(verb-patterns, transition signatures, structural tiers, methods), recording the
parts that do **not** (the honest reach limits). The deliverable is *analysis +
ontology contributions, not a domain process model*: the machine-readable facts in
[data/problem_solving_ontology.pl](../data/problem_solving_ontology.pl) feed D8 (the
methods ontology) and D10 (the Aristarchus rederivation), and the natural-vs-engineered
comparison structures the D7 publication.

## 1. TRIZ in our terms

### 1.1 Inventive principles as reformulation tests

TRIZ generalises thousands of patents into 40 principles. Treated as an
*information-process* reformulation test, each principle either lands on a SEMPL
primitive or reveals that it is about matter/energy rather than information. The
mapping is `triz_mapping(Principle, Construct, Fidelity, Note)` with
`Fidelity ∈ {clean, partial, none}`.

| TRIZ principle | SEMPL construct | Fidelity | Why |
| --- | --- | --- | --- |
| **Intermediary** (24) | `method(bridge_synthesis)` / `verb_pattern(transfer)` | **clean** | The repair loop already *synthesises a create+send bridge* between a producer and a consumer that lack a path. TRIZ's "introduce a mediator" is literally what SEMPL repair does. |
| **Self-service** (25) | `structural(process_step_precedes)` / `verb_pattern(detect)` | **clean** | The engine inspecting and repairing its own ontology is self-service made literal (`self_inspect → detect → repair`). |
| **Segmentation** (1) | `structural(object_sequence)` | **clean** | Divide the system into independent parts = decompose a process into ordered `object_sequence` steps. |
| **Taking out** (2) | `verb_pattern(prune)` | **clean** | Extract the one interfering part = prune the offending edge (causal_grapher). |
| **Preliminary action** (10) | `verb_pattern(sort)` | **clean** | Do it in advance = topological reordering so a step precedes its dependents. |
| **Copying** (26) | `verb_pattern(generate)` | **clean** | Use a cheap copy = generate a new object *from* a source (`Aux = source`). |
| **Parameter change** (35) | `verb_pattern(modify)` | **clean** | Change a degree/parameter = the `modify` verb on an existing object. |
| **Mechanics substitution** (28) | `structural(object_sequence)` | **clean** | Replace a mechanical system with a field/informational one — the headline reformulation that makes *both* case studies possible at all. |
| **Inversion** (13) | `method(counterfactual)` | partial | "Do it the other way round" = the counterfactual move; a D8 method, not a single verb. |
| **Dynamics** (15) | `verb_pattern(activate)` | partial | Make a rigid step adaptive/staged; needs staged-method support. |
| **Local quality** (3) | `structural(object_lifecycle_pattern)` | partial | Per-part condition = per-object lifecycle stage; no per-step quality parameter yet. |
| **Asymmetry** (4), **Phase transition** (36), **Thermal expansion** (37) | `none` | **none** | Geometric/energetic moves with no informational counterpart. |

The single most striking identity is **Intermediary = repair-bridge synthesis**:
the most generic inventive principle in the engineered catalogue is exactly the
move the SEMPL engine already performs autonomously when it repairs a broken
process. The same `transfer` verb is the HGT block-import analogue in the natural
case — one primitive, two traditions.

### 1.2 Contradictions and separation

TRIZ's deepest move resolves a **physical contradiction** ("X must be both A and
not-A") by *separation*. Each separation principle reformulates onto a SEMPL
control construct — the engineered counterpart of the antibiotic case's "entropy
collapse under a constraint" (`triz_separation/3`):

| Separation | SEMPL construct | Realised in |
| --- | --- | --- |
| **in time** | `structural(process_step_precedes)` | enroll-then-dose phasing |
| **in space** | parallel sub-chains | clinical-trial site-A / site-B concurrency |
| **on condition** | `exclusive_branch` | the IRB and interim-analysis gates |
| **system level** | `structural(object_sequence)` over `has_part` | the part/whole structural tier |

The clinical-trials model (D5) was, in retrospect, a TRIZ-separation worked
example: it resolves "the trial must both proceed and stop" by **separation on
condition** (the interim-analysis gate) and "must both enroll fast and stay
controlled" by **separation in space** (parallel sites).

### 1.3 Where TRIZ does *not* reformulate (`triz_reformulation_limit/2`)

Honest reach limits, the engineered analogue of `discovery_divergence/2`:

- **Physical-effects principles** (asymmetry, phase transition, thermal
  expansion, pneumatics, colour change) describe transformations of *matter and
  energy*; they have no informational counterpart and map to `none`.
- **The contradiction matrix** — TRIZ's 39×39 parameter lookup — does not
  transfer: SEMPL has no fixed parameter taxonomy. Our contradiction is *dynamic*
  — a **verification-verdict trade-off** (an amendment that helps one process can
  regress the guardrails, the D6 invariant) — not a static table.
- **Ideal Final Result** aligns in spirit with `process_goal` but is not an
  engine-checkable target.

## 2. Thought experiments as method skeletons

Where TRIZ supplies *principles*, thought experiments supply *reasoning moves*.
Each move is catalogued as a **method skeleton**: an ordered chain of canonical
SEMPL pattern verbs that D8 will expand into an `action/7` sub-chain the engine can
order and repair like any process (`te_method_skeleton/3`). Crucially, **D9 mints
no new verbs** — every verb in every skeleton is an existing `cnl_ontology`
`verb_pattern/2` (a new verb, if a method ever needs one, is routed through the D1
verb-naming signal in D8, not hand-authored here).

| Move | Verb skeleton | Reading |
| --- | --- | --- |
| **idealization** | `select → prune → compare` | keep the essential entities, drop the irrelevant, check nothing load-bearing was lost |
| **limiting case** | `modify → run → monitor → detect` | push a parameter to an extreme, run, watch, read off the limit |
| **counterfactual** | `modify → run → compare → detect` | negate one fact, run, compare to baseline, attribute the divergence — this *reuses the engine's existing `explain_counterfactual` probe* |
| **symmetry / invariance** | `modify → compare → confirm` | apply a transformation, compare outcomes, confirm invariance (or detect a break) |
| **elimination** | `compare → select → prune` | refute all alternatives but one, adopt the survivor (the Aristotle / Sherlock move) |

`te_feeds/3` records the consumers: all five feed **D8** (the methods ontology),
and **symmetry** + **elimination** additionally feed **D10** — the Aristarchus
rederivation drives analogy + symmetry + elimination to reach "the Earth rotates"
rather than "the Sun rises".

## 3. Natural vs engineered discovery (the publication axis)

`problem_solving_paradigm/3` and `paradigm_contrast/3` make the D7 comparison
machine-readable. Three paradigms, one shape (variation → verification →
selection), different economics:

| Axis | Natural (antibiotic) | Engineered (TRIZ / thought experiment) |
| --- | --- | --- |
| **variation source** | random, undirected (Luria–Delbrück) | directed — a principle is chosen or a fact deliberately negated |
| **verification cost** | irreversible death, paid in generations | reversible sandbox / pure inference, paid in compute |
| **search breadth** | massively parallel, mostly wasted | narrow, one reasoned candidate at a time |
| **category invention** | local edits + block transfer only | invents new structural categories (SEMPL structural tier; TRIZ cross-level separation) |

The thesis the comparison serves: SEMPL's discovery loop is the **engineered**
regime — it keeps nature's *structure* (variation → verification → selection) while
swapping nature's blind, irreversible, generational economics for **directed**
proposal, a **reversible** sandbox (the zero-live-mutation invariant), and
**category invention** beyond local search.

## 4. Ontology contributions (summary)

[data/problem_solving_ontology.pl](../data/problem_solving_ontology.pl) (module
`problem_solving_ontology`), validated by
[tests/test_problem_solving_ontology.pl](../tests/test_problem_solving_ontology.pl)
(10/10):

- `triz_principle/2`, `triz_mapping/4` — 14 principles mapped onto SEMPL
  constructs with clean/partial/none fidelity.
- `triz_separation/3` — the four separation principles as control constructs.
- `triz_reformulation_limit/2` — the honest reach limits.
- `thought_experiment_move/2`, `te_method_skeleton/3`, `te_feeds/3` — five
  reasoning moves as real-verb method skeletons, wired to D8 and D10.
- `problem_solving_paradigm/3`, `paradigm_contrast/3` — the natural-vs-engineered
  comparison axes.

These are consumed next by **D8** (each `te_method_skeleton` becomes a method
instance; each clean `triz_mapping` justifies reusing an existing verb) and
**D10** (symmetry + elimination drive the Aristarchus rederivation).

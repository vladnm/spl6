# Process Library

This directory is the working library for research processes that will be iteratively refined, reviewed, and eventually used as the benchmark base for a stronger workflow engine.

## Structure

- One folder per process domain.
- One primary Prolog file per process as the executable source of truth.
- The primary file should contain:
  - ontology entities and structural relations
  - explicit local-context annotations for process objects
  - action/7 process steps
  - process-specific assumptions and known gaps
  - research goals and next modeling tasks

Recommended ontology predicates:

- `process_entity/2` for entity class declarations
- `process_entity_context/2` for explicit `physical`, `informational`, or `mixed` local-context intent

## Representation Choice

The default source format is Prolog, not Turtle.

Why Prolog first:

- it is directly executable by the current SemPL engine
- the action and ontology facts can be validated without translation
- repair, ordering, coverage, and visual generation already run on Prolog facts
- iterative Copilot generation is easier to keep testable when the source is executable

When TTL becomes useful:

- when cross-tool ontology exchange becomes important
- when the ontology stabilizes enough to justify an interoperability layer
- when SPARQL/RDF analysis becomes part of the workflow

Recommended path:

- keep Prolog as the primary authoring format during research
- add optional TTL export later once pattern taxonomy and transition signatures stabilize

## Naming Convention

- `process_library/<process>/<process>.pl`
- The process atom used in sessions should match the folder name so logs land under `logs/<process>/`.

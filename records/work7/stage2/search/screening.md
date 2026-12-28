# S2-0 screening and verdict (2026-11-11)

## Search

- **Source.** OpenAlex. DBLP, the source named in the claim-spec, and both its mirrors
  returned a bot-check page, so OpenAlex was used instead. This is a recorded deviation.
- **Queries.** The 8 pre-registered queries; the first 200 hits per query by relevance;
  2015–2026.
- **Hits.** 1,560 unique (`hits.tsv`). In this public copy the raw replies and the abstracts are left out;
  `scripts/work7/s2_0_search.py` fetches them again.

## Screening

1. **Mechanical prefilter.** All three of the following must appear in the title or
   abstract:
   - an ontology or vocabulary term;
   - a process or requirements term;
   - an evaluation, completeness or gap term.

   86 hits remained (`prefiltered.tsv`).
2. **Title screen** against the criterion: *a method that evaluates an existing
   vocabulary against requirements derived from process descriptions*. 76 hits were
   excluded on the title. They were:
   - ontologies used to support requirements engineering;
   - domain ontologies and their evaluations;
   - competency-question generation or datasets with no process-derived requirements;
   - off-topic uses of "ontological completeness" (physics, cosmology).
3. **Abstracts read: 10.**

| Paper | Relation to the criterion | Verdict |
|---|---|---|
| Evaluation of the ontological completeness and clarity of OO conceptual modelling grammars (J. Database Management 2017) | BWW representational analysis of UML; manual | the representational-analysis line: credit, not a match |
| Recker's theory of combined ontological coverage: experiments (2016); theory of combined ontological completeness and overlap (2019) | BWW coverage of combinations of grammars | the same line: credit |
| Themis: validating ontologies through requirements (SEKE 2019) | requirements written as tests by experts and run against an ontology | requirements authored, not derived: credit as the test-style precedent |
| Mutation testing for competency-question coverage evaluators (Zenodo 2026) | seeded mutations to test an LLM coverage evaluator | the closest precedent for a seeded benchmark of the *detector*: credit; requirements are competency questions |
| OntoExtend: requirement-driven ontology extension with LLMs (SSW 2026) | extends an ontology to meet given requirements | related to the cure (S2-3); requirements given, not derived |
| Semantic representation of processes with ontology design patterns (2025) | surveys process ontologies and matches them to process requirements by semantic similarity | requirements listed by the authors; similarity matching, no verification |
| Using i* models towards ontology integration and completeness checking (MoDRE 2015) | completeness of requirement hierarchies across i* models | checks requirements models, not a vocabulary |
| Schematization of enterprise architecture models for ontology validation (2019) | validates EA taxonomies against business motivation | model-driven validation of a taxonomy; no derived requirements |
| Quality requirements for process core ontologies (arXiv 2021) | a quality model of non-functional attributes | quality metrics, not expressibility |
| Specification of software requirements from business process ontologies (CITS 2019) | process ontology → software requirements | the reverse direction |

## Verdict on gate (i)

No screened paper derives a vocabulary's requirements mechanically from the semantics of
the processes it must describe. None verifies each finding by a second, independent
route.

**Gate (i) passes**, subject to three conditions:

- **Credits the paper must carry:** representational analysis (Wand & Weber; Recker et
  al.), Themis, the 2026 mutation-testing paper, and OntoExtend.
- **Framing:** "automated, process-derived, two-route-verified representational
  analysis".
- **Limit of the search:** a relevance cut of 200 hits per query in one index. A reviewer
  may still find a closer paper, and the paper must say how the search was done.

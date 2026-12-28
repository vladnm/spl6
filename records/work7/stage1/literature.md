# Work 7 A1 — literature review (first pass, 2026-11-11)

**Question (claim-spec A1).** Does any method derive a vocabulary's requirements
mechanically from the semantics of the processes it must describe, and verify each
finding two ways?

**Short answer.** We found no such method.

- The closest relative is **representational analysis** in information systems
  (Wand–Weber/BWW ontological completeness, "construct deficit"). It audits a modelling
  grammar against a fixed reference ontology, by hand.
- The rest of the field either:
  - checks conformance to declared constraints (SHACL, OWL, OOPS!, OntoClean);
  - tests requirements that are authored or generated case by case (competency
    questions, including recent LLM-based work);
  - or goes the other way, generating a vocabulary or ontology from first principles or
    from process models (USC, TAPAZ, BPMN-to-OWL).

**Limits of this pass.**

- It is a structured web search, not a systematic review: about 12 queries, with
  secondary descriptions where the primary text was not read.
- Citations marked *(secondary)* must be checked against the primary source before any
  paper uses them.
- A systematic search (Scopus, DBLP, and the ESWC, ISWC, EKAW, K-CAP, CAiSE and ER
  proceedings, 2015–2026) remains to be done before a novelty claim is published.

---

## 1. Conformance and structural checking

| Method | What it checks | Why it cannot see a role-expressibility gap |
|---|---|---|
| SHACL (W3C Rec. 2017); ShEx | Instance data against shapes someone wrote | No shape exists for a property nobody modelled. Measured in A4: schema.org's own published shapes accept the case without the link, with an undeclared link, and with a wrong one |
| OWL reasoning (e.g. HermiT) | Consistency; unsatisfiable classes | An absent property creates no contradiction. Measured in A3: all six vocabularies are consistent, with 0 unsatisfiable classes |
| OOPS! (Poveda-Villalón, Gómez-Pérez & Suárez-Figueroa 2014) | A catalogue of pitfalls in how existing elements are modelled | Measured in A3: 3–9 pitfall types per vocabulary. Every hit on an authorisation, recipient or delegation keyword concerns a property that exists (a missing inverse, annotation or domain) |
| OntoClean (Guarino & Welty 2002) | Taxonomic correctness by meta-properties | Concerns the subsumption of existing classes |

These methods are complementary to an expressibility check, not competitors to it. This
agrees with Paper 5 §4.5.

## 2. Requirement-based evaluation

- **Competency questions** (Grüninger & Fox 1995) are the standard requirements device.
  Coverage is tested by turning each question into a query. A 2025 example: the Circular
  Economy Ontology Network covered 25 of 90 questions fully, 28 partly and 37 not at all
  (arXiv 2606.02253) *(secondary)*. The questions are **authored per project**.
- **LLM-generated competency questions:**
  - OntoChat (Zhang et al. 2024, arXiv 2403.05921): elicitation and testing, evaluated
    by user-reported effectiveness;
  - Bench4KE (Lippolis et al. 2025, arXiv 2505.24554): a benchmark for question
    generation against hand-written gold questions;
  - OE-Assist (2025, arXiv 2507.14552): an LLM verifies questions at about the level of
    an average user *(secondary)*.

  These generate requirements from text or dialogue. No semantics of a process fixes
  what the requirement must be, and no second route verifies a finding.
- **Information-requirement coverage:** for example, a demand-response roadmap (arXiv
  2509.01459) where an ontology satisfies a requirement when all its components are in the
  ontology's support set. The requirements are listed by experts.
- **Task- and application-based evaluation** (Porzel & Malaka 2004; Brank, Grobelnik &
  Mladenić 2005) judge an ontology by how well it serves a task *(secondary)*. Our check
  is task-based in this sense, the task being "describe these controlled processes". The
  difference is that the requirements are **computed per step** from declared semantics,
  not judged from the outputs of an application.

## 3. Representational analysis — the closest prior art

- **Wand & Weber's BWW model** (Bunge–Wand–Weber) is a reference ontology. A modelling
  grammar is evaluated for:
  - **ontological completeness:** a *construct deficit* is a BWW construct with no
    grammar construct;
  - **clarity:** construct overload, redundancy and excess.
- It has been applied to process modelling grammars over time:
  - Recker, Rosemann, Indulska & Green, CAiSE 2006, LNCS 4001 (completeness only);
  - Recker's BPMN evaluation, combining analysis with interviews and surveys;
  - zur Muehlen & Indulska on combined process and rule languages, which still leave
    BWW constructs uncovered *(secondary)*.

**What is the same.** A vocabulary is audited for things it cannot represent, against an
external reference. Our "role-expressibility gap" is a construct deficit by another name,
and the paper must say so and credit this line.

**What differs, and whether it is material:**

1. **Source of the reference.**
   - Representational analysis: a fixed, general top-level ontology (things, properties,
     states, events).
   - Ours: requirements derived from the **declared processes** the vocabulary must
     describe, per step. A deficit is therefore weighted by its consequence (16 steps in 8
     processes), not only by its existence.
2. **Mechanisation.** Representational analysis is done by hand, by analysts, and its
   inter-rater reliability is an acknowledged issue. Ours is computed. The mapping from
   verbs and roles to the vocabulary is still hand-written, which is the main threat to
   validity.
3. **Verification.** We know of no representational analysis with:
   - a seeded benchmark of the detector (7,522 of 7,522);
   - a second, independent route.
4. **Targets.** Representational analysis targets modelling *grammars* (BPMN, EPC,
   Petri nets). Ours targets *vocabularies* used to publish and ground data (schema.org,
   PROV-O, ORG).

Read together, these support **"novel enough" provisionally**. The contribution would be
an automated, process-derived, two-route-verified form of representational analysis, not
a new idea of what a gap is. It fails if the systematic search finds an automated,
process-derived variant.

## 4. Generation rather than audit

- **Martynov's Universal Semantic Code (1977–2001).** Axioms of generation are meant to
  derive a complete classifier of actions a priori. It is credited for the role frame and
  the cause/result pairing (`AIFramework/supplementary/USC-Lineage-Analysis.md` §5).
- **Hardzei's TAPAZ / TAPAZ-2.** The theory for automatic generation of knowledge
  architecture: macroprocesses as semantic primitives, an algorithm for 31 roles, and a
  knowledge graph. It computes a subject domain's semantic space (e.g. 112 action classes
  × 31 roles) *(primary texts at libeldoc.bsuir.by, not yet read in full)*. It
  *generates* a semantic space and is evaluated within the OSTIS community.
- **From process models to ontologies.** Tools generate OWL from BPMN or XPDL (SciTePress
  2018; a process-ontology approach reporting high "coverage" after triangulation)
  *(secondary)*.
- **Ontology design patterns for processes** (arXiv 2509.23776, 2025) match patterns to
  process requirements by semantic similarity *(secondary)*.

All of these produce a vocabulary from processes or principles. None takes an existing,
independently authored vocabulary and reports what it cannot say. The distinction in the
direction note holds.

## 5. Ontologies checking processes (the reverse direction)

Fellmann, Hogrebe, Thomas & Nüttgens (MobIS 2010) annotate process models with an
ontology and verify them with SPARQL and reasoning. Reynares et al. (WorldCIST 2016)
detect behavioural anti-patterns in BPMN. Here the ontology checks the process. In our
Track A the process semantics check the vocabulary. Track B1 (the reverse audit) is
closer to this line in spirit.

## 6. The specific gaps: who noticed them before

- **PROV and authority.** PROV-DM defines *Delegation* as "the assignment of authority
  and responsibility to an agent … to carry out a specific activity". With
  `prov:qualifiedDelegation` and `prov:hadActivity`, PROV-O can say that an agent acted
  under another's authority **for a given activity**.

  **This weakens Paper 5 §4.5's PROV-O authorisation finding and must be followed up.**

  - Our step-level profile does not see it: `actedOnBehalfOf` has domain `Agent`, not
    `Activity`, and qualification properties are not traversed.
  - Delegation names the delegating *agent*, not the *decision* that authorised the act.
    It is still closer to authorisation than "no means at all".
  - The lenient reading should probably count a qualified delegation linked to the
    activity.
  - Disposition: Track A Stage 2 (profile revision), recorded as a known limit of the
    published result.
- **Decisions as PROV extensions.** DecPROV (Car, MODSIM 2017; CSIRO) extends PROV-O with
  decisions and their agency. GDPRov extends PROV-O and P-Plan for consent and compliance
  provenance *(secondary)*. Others needed extensions to describe decisions and consent.
  That supports the reading that core PROV lacks them, but it also means "finding" the gap
  is not new. The contribution can only be the mechanical, per-step detection with
  verification.
- **DPV** declares `hasPermission`, `hasAuthority`, `AuthorisationProcedure`,
  `AuditApproved` and `ContractApproved` (seen in the A3 OOPS! report). It is a plausible
  second negative control beside ODRL, for Track A Stage 2.
- **schema.org and authorisation:** no prior discussion was found.

## 7. References

Primary items are cited as seen. Items marked *(secondary)* above were seen only in
secondary descriptions.

- Brank, J., Grobelnik, M., Mladenić, D. (2005). A survey of ontology evaluation
  techniques. SiKDD 2005.
- Car, N. J. (2017). Modelling causes for actions with the Decision Ontology and PROV-O.
  MODSIM 2017 (DecPROV).
- Fellmann, M., Hogrebe, F., Thomas, O., Nüttgens, M. (2010). Ontology-based semantic
  verification of process models. MobIS 2010.
- Grüninger, M., Fox, M. S. (1995). Methodology for the design and evaluation of
  ontologies. IJCAI-95 Workshop on Basic Ontological Issues in Knowledge Sharing.
- Guarino, N., Welty, C. (2002). Evaluating ontological decisions with OntoClean.
  CACM 45(2).
- Hardzei, A. N. TAPAZ-2 papers, OSTIS proceedings, BSUIR repository
  (libeldoc.bsuir.by).
- Lippolis, A. S. et al. (2025). Bench4KE: benchmarking automated competency question
  generation. arXiv 2505.24554.
- Martynov, V. V. (2001). Foundations of Semantic Coding. European Humanities
  University, Minsk.
- Porzel, R., Malaka, R. (2004). A task-based approach for ontology evaluation. ECAI
  2004 Workshop on Ontology Learning and Population.
- Poveda-Villalón, M., Gómez-Pérez, A., Suárez-Figueroa, M. C. (2014). OOPS! (OntOlogy
  Pitfall Scanner!). IJSWIS 10(2).
- Recker, J., Rosemann, M., Indulska, M., Green, P. (2006). How good is BPMN really?
  Insights from theory and practice. ECIS 2006. *Also*: Recker et al. on the BWW
  benchmark over time, CAiSE 2006, LNCS 4001.
- Wand, Y., Weber, R. (1990, 1993). On the ontological expressiveness of information
  systems analysis and design grammars. Information Systems Journal 3(4), 1993.
- W3C (2013). PROV-DM; PROV-O. W3C (2017). SHACL. W3C (2018). ODRL 2.2.
- Zhang, B. et al. (2024). OntoChat: a framework for conversational ontology engineering
  using language models. arXiv 2403.05921.

Web sources consulted for this pass:

- https://arxiv.org/pdf/2606.02253
- https://arxiv.org/html/2509.23776v1
- https://www.scitepress.org/papers/2018/67091/67091.pdf
- https://arxiv.org/pdf/2509.01459
- https://link.springer.com/content/pdf/10.1007/11767138_30.pdf
- https://press.anu.edu.au/downloads/press/p128271/mobile/ch13s03.html
- https://arxiv.org/html/2403.05921v2
- https://arxiv.org/html/2505.24554v3
- https://ceur-ws.org/Vol-4293/paper20.pdf
- https://arxiv.org/abs/2507.14552
- https://libeldoc.bsuir.by/bitstream/123456789/45422/1/Hardzei_Semantic.pdf
- https://blogs.ncl.ac.uk/paolomissier/2021/02/07/w3c-prov-some-interesting-extensions-to-the-core-standard/
- https://mssanz.org.au/modsim2017/C2/car.pdf
- https://www.dfki.de/~daso02/SOntoEval.pdf
- https://aile3.ijs.si/dunja/SiKDD2005/Papers/BrankEvaluationSiKDD2005.pdf
- https://dl.gi.de/items/65d7c890-a3f7-4362-93c0-9562263b0fa2/full

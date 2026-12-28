# D4a — Antibiotic Resistance as an Information System

*Discovery Phase, case study 1 (natural). Companion to the Discovery Phase Plan in
[sempl_next_steps.md](sempl_next_steps.md). Status: analysis complete, 2026-06-23.*

## Purpose

The Discovery Phase thesis is that **intelligence is the ability to make discovery**, and
its near-term, measurable target is *mini-discovery*: the engine reliably naming the
specific ontology/engine change a new process needs (operationalised by the D0
novelty-injection harness, [tests/test_discovery_harness.pl](../tests/test_discovery_harness.pl)).

This document analyses one well-documented natural discovery process — the emergence of
**antibiotic resistance** in a bacterial population — **purely as an information system**
(records, variation operators, entropy, information flow, verification), deliberately *not*
from a biology/chemistry standpoint. It then:

1. maps that information structure onto SEMPL's self-change discovery loop,
2. records where machine discovery should **diverge** from nature (we do not blindly copy
   what evolution does), and
3. **extracts the discovery-attribute schema** (`hypothesis` / `assumptions` /
   `dependencies` / `verification`) that feeds D1 (the verb-naming signal) and D2 (the
   first-class discovery attributes + sandbox verification).

This is D4a in the sequencing `D0 → D4a → D1 → D2 → D4b`: it runs early precisely so its
information-flow insights shape the discovery-attribute schema before D1/D2 build on it.

## 1. Antibiotic resistance, stripped to information

### 1.1 The record

A bacterial genome is a **record** $R$ — an ordered sequence of symbols over the
nucleotide alphabet $\{A,C,G,T\}$. A *gene* is a sub-record encoding a function: a target
enzyme, a membrane porin, an efflux pump, or a degrading enzyme (e.g. a $\beta$-lactamase).
In SEMPL terms a gene is one **fact** in a fact base, and the genome is the **ontology**:
the set of facts that determines how the organism handles its environment.

### 1.2 The variation operators

Two operators edit the record. They differ in *information content* and *provenance* — the
same two axes that distinguish a one-symbol ontology tweak from importing a whole rule
block.

| Operator | Edit | Information content | SEMPL analogue |
| --- | --- | --- | --- |
| **Point mutation** | single-symbol substitution (Hamming distance 1) — e.g. a target-site residue that lowers drug binding | minimal (1 symbol), high leverage | single-fact amendment (one `verb_pattern` / `object_sequence` fact) |
| **Horizontal gene transfer (HGT)** | insert a *whole validated block* $B$ copied from another organism (plasmid conjugation, transformation, transduction) — e.g. a `blaTEM` $\beta$-lactamase cassette | large (a working sub-record), instant capability | promote a *set* of reviewed proposals together (a coupled amendment block) |

The decisive information fact, established by **Luria–Delbrück (1943)**: the resistant
variant is produced **before, and independently of**, the antibiotic. Variation is random
and pre-existing; the drug does **not** direct the edit. This is the cleanest possible
statement that **variation precedes verification** — the generator is blind to whether a
candidate will pass.

### 1.3 The external factor is a filter, not a cause

The antibiotic is **selective pressure**: an environment constraint $C_E$ that filters the
population. It does not write the record; it *reads* it and removes records that fail. In
information terms the antibiotic is a **verification environment**, the exact role the D0
benchmark (and, later, the D2 sandbox) plays for an ontology amendment. Conflating "the
drug caused resistance" with "the drug selected pre-existing resistance" is the same
category error as believing a test *creates* the fix it merely confirms.

### 1.4 Information flow and entropy

Let $H(\text{pop})$ be the Shannon entropy of the genotype distribution in the population.

```mathematics
generation        H(pop) ↑     variation operator V raises diversity (more variants)
selection         H(pop) ↓     constraint C_E prunes the variant space to survivors
fixation          H(pop) → 0   the surviving record is copied; the population converges
```

Discovery is the **entropy collapse under a newly-imposed constraint**. After selection the
surviving population *encodes information about the environment*: the genotype frequency now
correlates with "what satisfies $C_E$". Formally the discovery is the **mutual information**
between the surviving genotype distribution and the environment constraint — uncertainty
about the environment has been written into the record base.

This is identical in shape to SEMPL: many candidate amendments are generated (entropy up),
the verification constraint keeps the few that improve handling (entropy down), and the
promoted amendment is mutual information between the ontology and the new process class.

### 1.5 The discovery trigger

The trigger is **poor handling**: under the antibiotic the population dies *en masse*. A bad
outcome under a new constraint is the discovery signal. This is exactly the D0 operational
definition — *"a process the engine handles badly because a piece of its own ontology is
missing"* — with the antibiotic playing the role of the ablation: an injected stress that
exposes which record the system lacks.

### 1.6 Verification

The candidate is verified by **survival and differential reproduction**: does the bearer
live and copy itself under $C_E$? Survival is the verdict; the surviving frequency is the
evidence; fixation is adoption. Nature's verification is destructive (death), irreversible,
and paid in generations.

## 2. Parallel to SEMPL self-change discovery

```mathematics
Record base       genome R                      ↔  ontology O (patterns / verbs / signatures / sequences)
Single fact       gene / allele                 ↔  one ontology fact
Local edit        point mutation (d_Hamming=1)  ↔  single-fact amendment
Block import      horizontal gene transfer      ↔  promote a coupled amendment set
Generation        random pre-selection variation↔  proposer emits candidates from behaviour, blind to pass/fail
Stress            antibiotic selective pressure ↔  D0 ablation / new process the engine handles badly
Trigger           mass death of susceptibles    ↔  repair fails → spec/registry gap surfaces
Verification      survival + reproduction       ↔  sandbox re-run of the benchmark (D2)
Entropy collapse  genotype distribution → 1     ↔  many proposals → the one verified amendment
Adoption          fixation in the population     ↔  promotion into live ontology (human-gated)
```

The structural identity: **variation → verification → selection**, with the discovery being
the mutual information committed into the record base when a newly-imposed constraint
collapses a generated variant distribution.

## 3. Where machine discovery must diverge (we do not copy nature)

The plan is explicit: borrow concrete ideas, do **not** blindly replicate evolution.
Four divergences matter for the architecture.

1. **Directed vs undirected variation.** Nature mutates at random and pays for it with
   astronomically many wasted variants. SEMPL's proposer is **directed**: it watches
   behaviour (Finding F2) and proposes the *specific* missing fact. This is why D0
   declarative recall is $1.0$ — the engine names the exact ablated fact rather than
   searching the variant space. Directedness is the machine's primary advantage and must be
   preserved as the discovery loop scales.

2. **Reversible sandbox vs destructive selection.** Nature verifies by death — irreversible,
   population-scale, one trial per organism. SEMPL verifies in a **transient sandbox** that
   asserts nothing into the live ontology (the D0 *zero-live-mutation* invariant, now a
   guardrail gate). "Test before you commit" is an engineering luxury biology cannot afford,
   and it is the safety spine of the whole loop.

3. **Deliberate block transfer.** HGT is nature's nearest analogue to "acquire a validated
   capability whole," but it is opportunistic. SEMPL can do it **deliberately and
   instantly**: promote a reviewed amendment block in one human-gated step, no generations
   required. The `dependencies` attribute (below) is what makes coupled block promotion
   explicit.

4. **Category invention is out of reach of local search.** A point mutation is hill-climbing
   over existing function; it tweaks an allele, it does not invent a new *category* of
   structure. SEMPL's **structural tier** (object sequences, lifecycle patterns, step
   precedence — D0 recall $0$ today, D1's target) is closer to category invention than any
   single-allele change. This is precisely the gap D1 must close, and the case study clarifies
   *why* the declarative tier was easy (allele-like local edits) while the structural tier is
   hard (category-like).

## 4. Information-theoretic restatement

Let the ontology be a record base $O$ under a process-handling constraint $C_P$ (a new
process class the engine must handle). Let $A$ be the amendment (variation) operator and
$\sigma$ the sandbox-verification selector.

```mathematics
O' = A(O)                              variation: propose an amended ontology
σ_{C_P}(O') = O'  iff  handles(O', C_P) ≥ handles(O, C_P) + δ      verification keeps strict improvers
discovery := the event  σ_{C_P}(A(O)) ≠ O  with handling improved
value(discovery) := I(O_promoted ; C_P)    mutual information committed into the ontology
```

This is the antibiotic system with the alphabet changed: genome $\to$ ontology, drug $\to$
benchmark, survival $\to$ sandbox pass, fixation $\to$ human-gated promotion. The
`benchmark_guardrails` invariant — discovery precision $\ge 0.90$ and zero live mutation —
is the engineering statement that $\sigma$ must be both *selective* (few false amendments)
and *non-destructive* (the live record base is untouched until promotion).

## 5. Extracted discovery-attribute schema (the D1/D2 feed)

The case study yields four **discovery attributes**, each grounded in a concrete role in the
antibiotic system and each mapped to a concrete SEMPL slot. These extend the current
proposal record
`proposed_amendment(Id, Kind, Term, provenance(Source, Evidence, Justification))`
(see [data/proposed_amendments.pl](../data/proposed_amendments.pl)) with one new
`discovery_attributes/4` slot. **D4a defines the schema; D2 implements it; D1 produces the
`verb_naming` Kind that fills `hypothesis`.**

| Attribute | Antibiotic-system role | SEMPL meaning |
| --- | --- | --- |
| **hypothesis** | the variant itself: "this allele confers survival under drug $X$" — a claim the environment will test | the candidate `Term` framed as a claim: "adding this fact makes the engine handle process class $P$ correctly" + the expected effect on the metric |
| **assumptions** | epistatic background taken as given: intact proteome, the drug mechanism being countered, no dominating fitness cost | context facts the amendment presumes true but does **not** itself create (the verb's `pattern_atom` exists; the object name is traceable; the lifecycle stage is `creation`) |
| **dependencies** | co-carried cassette / compensatory co-mutations: HGT imports a *block*, resistance often needs sibling changes to be viable | sibling amendments that must be promoted **together** for this one to take effect (the Phase-5 F2 lesson: a new verb needs `pattern_atom` + `verb_pattern` + `object_lifecycle_pattern` jointly) |
| **verification** | survival + differential reproduction under the drug: method (expose to $C_E$), evidence (surviving frequency), verdict (fixation) | re-run the discovery benchmark in a sandbox: method (`sandbox_benchmark(D0)` or `domain_repair(Domain)`), evidence (metric delta), verdict (`verified` / `refuted` / `inconclusive`) |

### 5.1 Concrete schema (defines the D2 extension)

```prolog
% Discovery-proposal record (D2 target; defined here at D4a).
% A superset of the existing proposed_amendment/4 — adds the discovery_attributes slot.
discovery_proposal(
    Id,                              % stable dedup key (as today)
    Kind,                            % pattern_mapping | verb_naming | object_sequence
                                     %   | object_lifecycle | step_precedes | transition_signature
    Term,                            % the candidate clause (the hypothesis CONTENT)
    discovery_attributes(
        hypothesis(Statement, ExpectedEffect),
            % Statement       : human-readable claim the amendment makes
            % ExpectedEffect  : predicted metric movement, e.g.
            %                   improves(discovery_recall, Kind) | improves(repair, Domain)
        assumptions([Fact, ...]),
            % context facts presumed true; NOT created by this amendment
        dependencies([SiblingId, ...]),
            % other proposal Ids that must be promoted together (coupled block / HGT analogue)
        verification(Method, Evidence, Verdict)
            % Method   : sandbox_benchmark(d0) | domain_repair(Domain)
            % Evidence : metric_delta(Before, After) recorded by the sandbox run
            % Verdict  : verified | refuted | inconclusive   (default: inconclusive, pre-sandbox)
    ),
    provenance(Source, Evidence, Justification)   % unchanged from proposed_amendment/4
).
```

### 5.2 Invariants the schema must preserve

- **Variation precedes verification** (Luria–Delbrück): a proposal is created with
  `Verdict = inconclusive`; only the D2 sandbox may set `verified` / `refuted`. The proposer
  never self-certifies.
- **Non-destructive selection**: verification runs in a transient sandbox; the live ontology
  snapshot is identical before and after (the D0 guardrail, generalised to D2).
- **Directedness**: `hypothesis` names a *specific* fact, never "some change near here" —
  preserving the machine's advantage over random mutation.
- **Coupled promotion**: a proposal with non-empty `dependencies` is only promotable as a
  block, never piecemeal (the HGT-cassette lesson).

## 6. What this shapes downstream

- **D1 (close the F2 blind spot).** Adds the observed-operation → intended-verb signal so a
  proposal can *name* a missing verb (the structural/category edit nature's local search
  cannot make). D1 emits the new `verb_naming` Kind and fills `hypothesis` +
  `assumptions`; the case study's "directed variation" divergence is the design rationale.
- **D2 (first-class attributes + sandbox).** Implements `discovery_attributes/4` on the
  proposal record and the transient sandbox verifier that sets `verification`. The
  variation→verification→selection loop and the non-destructive-selection divergence are its
  spec.
- **D4b (antibiotic model + comparison).** Encodes `process_library/antibiotic_resistance/`
  as an information process (record → variation → selection → fixation steps) and runs it
  through repair + the discovery harness, closing the loop the way this analysis frames it.

## 7. D4b — Executable model and comparison *(DONE, 2026-06-25)*

Section 6 is now realised as a running model:
[process_library/antibiotic_resistance/antibiotic_resistance.pl](../process_library/antibiotic_resistance/antibiotic_resistance.pl).
It encodes resistance **purely as an information process** with the canonical SEMPL pattern
verbs, so the same engine that repairs commercial workflows handles a natural discovery
process. The 26-step normalized sequence follows the loop this document extracted:

| Phase | Steps | What the model encodes |
| --- | --- | --- |
| **record** | an1–an3 | the ancestral population maintains and exposes a `genome` record |
| **variation** | an4–an11 | a `point_mutation` (single-fact edit, blind to the drug) and an HGT `resistance_cassette` (`transfer` = block import) produce a diversified `variant_population` (entropy ↑) |
| **constraint** | an12–an15 | the `antibiotic` is *imposed* and `compare`/`monitor` **read and filter** the record — it never writes it (Luria–Delbrück) |
| **selection** | an16–an21 | survivors are `select`ed and the `surviving_genome` is isolated, confirmed, authorized (entropy ↓) |
| **fixation** | an22–an26 | the surviving record is inherited, `fixed_genome` generated, `store`d into the record base, and the `resistance_trait` expressed (mutual information committed) |

The model **repairs with zero inferred bridges** — it is authored as a well-ordered pipeline.
The one engine subtlety surfaced and fixed during D4b: `select` has `neutral` object
direction (it acts on its object in place, it is *not* a producer), so the survivor record is
introduced by an explicit `generate` (`surviving_genome:isolated`) rather than by the
`select` step — without that, repair synthesised create/send bridges to give the object a
source.

### 7.1 The comparison, made machine-readable

The biology↔SEMPL mapping is encoded as `discovery_analogy/3` (and the divergences as
`discovery_divergence/2`), so the comparison is queryable rather than prose-only:

| Biology role | SEMPL role | Note |
| --- | --- | --- |
| `point_mutation` | `single_fact_amendment` | Hamming-1 allele edit ↔ one `verb_pattern`/`object_sequence` fact |
| `horizontal_gene_transfer` | `coupled_amendment_block` | validated cassette import ↔ promote a `dependencies`-linked proposal set together |
| `antibiotic_selective_pressure` | `sandbox_verification_constraint` | the drug **reads and filters**, it does not write ↔ the D2 sandbox / D0 benchmark is a verification environment, not a cause |
| `variant_generation` | `proposal_generation` | random pre-selection variation ↔ proposer emits candidates blind to pass/fail |
| `differential_survival` | `verification_verdict` | survival ↔ `verification(Method,Evidence,Verdict)`: survived → `verified`, died → `refuted` |
| `entropy_collapse` | `constraint_addition` | genotype distribution collapses to survivors ↔ many proposals reduce to the one verified amendment |
| `fixation` | `human_gated_promotion` | surviving record copied into the population ↔ promotion into the live ontology (still human-gated) |

The four divergences from §3 (`directed_variation`, `reversible_sandbox`,
`deliberate_block_transfer`, `category_invention`) are carried as
`discovery_divergence/2` facts so "borrow ideas, do not copy nature" is encoded next to the
model, not just asserted here.

### 7.2 Run through the engine

[tests/test_antibiotic_resistance_research_model.pl](../tests/test_antibiotic_resistance_research_model.pl)
(6/6 green, wired into `tests/run_tests.pl`) checks: registration via the library glob;
bridge-free repair; every received object has a `generate`/`transfer` producer; the
`discovery_analogy/3` mapping and `discovery_divergence/2` set are well-formed; and —
closing the loop — that with `antibiotic_resistance` in the corpus the **D2 proposer +
sandbox stay non-destructive** (a byte-identical live snapshot before and after
verification, the zero-live-mutation invariant generalised to the extended corpus). The
`benchmark_guardrails` discovery gate (precision ≥ 0.90, zero live mutation) still passes
(0.9643), confirming the new natural-discovery domain does not perturb the engine's
self-change safety contract.

### Reference

- Luria, S.E. & Delbrück, M. (1943). *Mutations of Bacteria from Virus Sensitivity to Virus
  Resistance.* Genetics 28(6):491–511. — the foundational evidence that resistance variation
  is random and pre-selection (the "variation precedes verification" invariant).

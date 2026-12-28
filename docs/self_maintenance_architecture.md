# SEMPL Self-Maintenance / Execution Solution — Architecture Diagrams

Mermaid diagrams of the essential parts of the self-maintaining process engine.
Companion narrative: see the **"Self-Maintenance / Execution Solution"** section in
[sempl_next_steps.md](sempl_next_steps.md). Module names map 1:1 to files in
[../src](../src) and the self-models in [../process_library](../process_library).

---

## 1. Solution overview (layers)

How a disordered, possibly incomplete process representation flows from input to a
recovered, explained, governed result — and how the engine turns the same machinery on
its **own** specification.

```mermaid
flowchart TB
    subgraph IN["Input layer"]
        LLM["LLM / authoring source<br/>structured process repr."]
        LIB["process_library/&lt;domain&gt;/&lt;domain&gt;.pl<br/>action/7 facts + ontology hooks"]
        ONT["Ontology<br/>patterns.pl · cnl_ontology.pl<br/>transition_signatures.pl · agent_classes.pl"]
    end

    REG["process_library_registry.pl<br/>auto-discover · process_actions/2"]

    subgraph ENG["Recovery / repair engine — process_model.pl"]
        REPAIR["repair_process/2"]
        KGC["knowledge_gap_core.pl<br/>kstate · gap detection · bridge candidates"]
        FAM["Constraint / edge families<br/>object_sequence · step_precedes · workflow_gate<br/>lifecycle · subgoal · goal_anchor"]
    end

    subgraph INTRO["Introspection layer (read-only audits)"]
        SI["self_inspect.pl<br/>spec_gap_report/1"]
        RH["registry_hygiene.pl"]
        CAA["context_alignment_audit.pl"]
        MS["meta_semantic.pl"]
    end

    subgraph SELF["Self-models (engine modelled as a process)"]
        EE["engine_execution<br/>ee1..ee13 dataflow DAG"]
        EM["engine_maintenance<br/>em1..em7 governed loop"]
    end

    subgraph MAINT["Self-maintenance loop"]
        AP["amendment_proposer.pl"]
        PA["proposed_amendments.pl<br/>human review queue (asserts nothing live)"]
    end

    subgraph OUT["Explanation + artifacts"]
        EXP["explain.pl<br/>why/2 · explain_counterfactual/3"]
        VIZ["process_visualizer.pl · dot_review.pl<br/>DOT / PNG session views"]
    end

    LLM --> LIB
    ONT --> REG
    LIB --> REG --> REPAIR
    REPAIR <--> KGC
    REPAIR --> FAM
    REPAIR --> VIZ
    REPAIR --> EXP

    REG --> EE & EM
    EE --> REPAIR
    EM --> REPAIR

    REPAIR --> SI & RH & CAA & MS
    SI --> AP
    MS --> AP
    AP --> PA
    PA -. "human-reviewed promotion" .-> ONT

    FAM --> EXP
    PA --> EXP
```

---

## 2. The repair pipeline (`repair_process/2`)

The real recovery path. Order is recovered first (presort over a causal graph), then
incompleteness is repaired by inserting **bridge** actions for missing producers/handoffs.

```mermaid
flowchart LR
    A["Input action/7 list<br/>(shuffled / incomplete)"] --> B["build_knowledge_trace/2<br/>thread Produced + Actors sets"]
    B --> C{"needs_presort/1<br/>N ≥ 5 AND<br/>GapCount ≤ max(N//2, 6)"}
    C -- "yes" --> D["simple_order_process<br/>build_causal_graph/2"]
    C -- "no (gap-free or tiny)" --> E["keep given order"]
    D --> F["priority_topo_sort_full<br/>weighted topo sort"]
    E --> F
    F --> G["repair_gaps/7<br/>insert create_/bridge_ actions<br/>gap_already_bridged/2 dedup"]
    G --> H["Recovered action list<br/>ordered + bridged"]

    subgraph GRAPH["build_causal_graph / finalize_causal_graph/3"]
        OS["object_sequence edges"]
        SP["process_step_precedes edges"]
        GL["goal-anchor edges"]
        WG["workflow_gate edges"]
        PR["prune_contradicting_edges/3<br/>+ goal-terminal sink exclusion"]
    end
    D -.-> GRAPH
```

---

## 3. Governed self-maintenance loop (`engine_maintenance`, em1..em7)

The engine's own maintenance is itself a modelled process, with a **human approval gate**
the recovery engine reconstructs as a `workflow_gate` edge (`edge(em4, em6, 0.98)`).

```mermaid
flowchart LR
    EM1["em1 detect<br/>spec_gap"] --> EM2["em2 propose<br/>proposed_amendment"]
    EM2 --> EM3["em3 review<br/>review_decision"]
    EM3 --> EM4["em4 approve<br/>★ HUMAN GATE ★"]
    EM4 --> EM5["em5 test<br/>test_result"]
    EM5 --> EM6["em6 commit<br/>committed_change"]
    EM6 --> EM7["em7 integrate<br/>ontology_file"]

    EM4 -. "gate_requires_approval_before_use<br/>(workflow_gate, w=0.98)" .-> EM6

    classDef gate fill:#ffe9c7,stroke:#cc8400,stroke-width:2px;
    class EM4 gate;
```

Signals feeding **em1 detect** / **em2 propose**:

```mermaid
flowchart TB
    subgraph SIG["Two amendment signals (amendment_proposer.pl)"]
        S1["(A) Declarative gaps<br/>self_inspect:spec_gap_report/1<br/>missing_pattern_mapping · unmatched_signature"]
        S2["(B) Behavioural gaps<br/>observed repaired transitions with<br/>no generic transition_signature/3"]
    end
    S1 --> PROP["candidate_amendment/1<br/>propose_amendments/1"]
    S2 --> PROP
    PROP --> Q["proposed_amendments.pl<br/>append-only review queue<br/>idempotent · asserts nothing live"]
    Q --> HUMAN["Human reviewer"]
    HUMAN -- "approve" --> ONT["ontology files<br/>(patterns / signatures)"]
```

---

## 4. Explainability as derivation (`explain.pl`)

The explanation is a **pure projection of the same edge-family builders** the engine uses
to recover order — so the trace *is* the mechanism (faithfulness by construction), not a
post-hoc narrative. `explain_counterfactual/3` proves the coupling: removing a constraint
source changes both the justifications and the recovered order together.

```mermaid
flowchart TB
    REC["Recovered actions<br/>(repair_process/2)"] --> FE["family_edges/3<br/>SAME process_model:build_*_edges"]
    FE --> PC["position_constraint/3<br/>incoming edges that place each action"]
    PC --> CB["constraint_basis/5<br/>declarative reason per edge"]
    CB --> TRACE["explanation(Id, Action, position, Role, Constraints)<br/>why/2 · explain_action/3 · print_process_explanation/1"]

    REC --> CF["explain_counterfactual/3"]
    CF --> L["lost justifications (constraints on DropId)"]
    CF --> O["recovered-order change (drop DropId → re-repair)"]
    L --> FAITH["Faithfulness check:<br/>justifications AND order change together"]
    O --> FAITH

    PROV["proposed_amendments provenance/3"] --> EA["explain_amendment/2"]
```

---

## 5. Validation harnesses

```mermaid
flowchart LR
    subgraph DET["Deterministic aggregate gate — tests/run_tests.pl"]
        SH["shuffle harness<br/>order recovery (Kendall-τ)"]
        DO["dropout harness<br/>bridge precision / recall"]
        BG["benchmark_guardrails.pl (CI)<br/>terminal precision 1.000 · 0 phantom · 0 ordering"]
        XP["test_explain.pl<br/>explainability + counterfactual"]
    end
    SH --> GREEN["exit 0 · ALL TESTS PASSED<br/>(3/3 deterministic)"]
    DO --> GREEN
    BG --> GREEN
    XP --> GREEN
```

# Mathematical Foundation for Process Modeling with Semantic Roles and Object Lifecycle Tracking

## Abstract

This document describes a comprehensive mathematical framework for modeling processes as sequences of semantic actions with four distinct roles (Actor, Object, Auxiliary Object, Result) enhanced with **object lifecycle tracking**. The system uses graph theory, probability theory, constraint satisfaction, and logic programming to solve five key problems: process ordering, missing action detection, action insertion, missing role identification, and **object lifecycle consistency validation**.

The enhanced system now tracks objects through their complete lifecycle (creation → transformation* → destruction) and can automatically detect and infer missing object creation actions when objects are used without being explicitly created in the process description.

Current architectural direction: the target pipeline assumes that an LLM or comparable upstream semantic generator produces the initial structured process representation together with a process ontology, preferably as Prolog facts or an equivalent semantic graph. That input should include actions, agents, tools, objects, and structural relations between objects such as containment or part-whole constraints. In this direction, raw natural-language parsing is a temporary acquisition aid rather than the final interface boundary of the engine.

The preliminary objective of the engine is to maintain a precise semantic model of process structure and execution, so that the system can support process control, semantic validation, human/agent interaction, and later process modification with preserved consistency. This objective remains research-stage and may be refined.

## 1. Problem Formulation

### 1.1 Process Definition

A **process** P is defined as an ordered sequence of actions:

```mathematics
P = ⟨a₁, a₂, ..., aₙ⟩
```

Where each action `aᵢ` is represented as a 6-tuple:

```prolog
% Each action aᵢ is represented as a 6-tuple:
%   id         : Unique identifier for the action
%   pattern    : Action pattern/type (e.g., 'mix', 'heat', 'transfer')
%   actor      : Entity performing the action
%   object     : Entity being acted upon
%   aux_object : Supporting entity (optional)
%   result     : Outcome or product of the action
%
% Example:
%   a1 = ⟨1, mix, 'operator', 'solution_A', 'stirrer', 'mixture_AB'⟩
%
% Example query:
%   ?- Action = action(1, mix, operator, solution_A, stirrer, mixture_AB).
%
% Prolog representation:
action(Id, Pattern, Actor, Object, AuxObject, Result).
```

```mathematics
aᵢ = ⟨id, pattern, actor, object, aux_object, result⟩
```

### 1.2 Semantic Roles

Each action has four semantic roles:

- **Actor**: The entity performing the action (human, machine, system, natural force)
- **Object**: The entity undergoing change or being acted upon
- **Auxiliary Object**: Supporting entity required for the action (optional)
- **Result**: The outcome or product of the action

### 1.3 Semantic Role Flow

Actions are connected through **role flow**, where entities change roles between actions:

```mathematics
aᵢ.result → aⱼ.actor     (Result becomes Actor)
aᵢ.result → aⱼ.object    (Result becomes Object)
aᵢ.object → aⱼ.object    (Object remains Object)
```

### 1.4 Object Lifecycle Model

Objects in the system follow a **deterministic lifecycle** with three distinct stages:

```mathematics
L = ⟨creation, transformation*, destruction?⟩
```

Where:

- **Creation**: Object comes into existence (e.g., create, write, build, generate)
- **Transformation**: Object changes state while maintaining identity (e.g., modify, update, approve, convert)  
- **Destruction**: Object ceases to exist or becomes unusable (e.g., delete, terminate, archive)

**Object State Representation**:

```prolog
object_state(ObjectId, StateHistory)
StateHistory = [state(Stage, ActionId, Actor), ...]
```

**Lifecycle Constraints**:

1. **Creation Precedence**: ∀ object O, ∃ creation action that produces O before any transformation/destruction
2. **State Continuity**: Objects maintain identity across transformations
3. **Destruction Finality**: No actions can reference object after destruction

### 1.5 Workflow Gate State Model

Some patterns do not primarily move an object between agents; instead, they decide whether an object, permission, or request becomes available for downstream use. These are modeled as **workflow gates** layered on top of the object lifecycle.

Current gate patterns:

- **Decision gates**: `confirm`, `approve`
- **Authorization gates**: `authenticate`

These patterns remain `neutral` in object-movement terms, but they update the acting agent's local workflow memory.

**Agent Memory Representation**:

```prolog
agent_memory(Agent, ObjectId, GateHistory)
GateHistory = [gate_state(State, ActionId, Pattern), ...]
```

Where:

- `pending` — object or permission is under review; downstream use is not yet allowed
- `approved` — object is at the agent's disposal for downstream steps
- `rejected` — object is not available for downstream use by that agent
- `blocked` — object is temporarily unusable because a prerequisite gate or condition is unresolved

**Gate Transition Rules**:

1. **Gate Entry**: if an object requires confirmation, approval, or authentication before use, initialize agent memory as `pending`
2. **Positive Decision**: a successful gate action updates `pending → approved`
3. **Negative Decision**: a failed gate action updates `pending → rejected`
4. **Unresolved Dependency**: if an action depends on another gate that is still open, set the dependent object's state to `blocked`
5. **Recovery Rule**: `rejected` or `blocked` may transition back to `pending` only through a new explicit review, resubmission, or re-authentication action

**Operational Constraint**:

An action may consume an object in a downstream step only if the acting agent has no gate record for that object, or the latest gate record is `approved`.

```mathematics
usable(A, O, i) \iff \neg \exists s < i\; gate\_state(A, O, s, rejected)\; \land
                    \neg \exists s < i\; gate\_state(A, O, s, blocked)\; \land
                    (\neg \exists s < i\; gate\_state(A, O, s, \_) \;\lor\; \exists s < i\; gate\_state(A, O, s, approved))
```

This gate memory is distinct from object lifecycle state: lifecycle answers whether an object exists, while gate state answers whether the object is currently usable by a specific agent in the workflow.

## 2. Mathematical Models

### 2.1 Causal Relationship Graph

The process is modeled as a **weighted directed graph** G = (V, E, W) where:

- V = set of actions
- E = set of directed edges representing causal relationships
- W: E → [0,1] = weight function representing probability

**Causal Link Definition**:

```mathematics
causal_link(pᵢ, pⱼ, flow(rₛ, rₜ), w) ∈ [0,1]
```

Where:

- pᵢ, pⱼ are action patterns
- rₛ, rₜ are source and target semantic roles
- w is the probability weight

### 2.2 Markov Chain Model

Action transitions follow a **first-order Markov property**:

```mathematics
P(aᵢ₊₁ | a₁, a₂, ..., aᵢ) = P(aᵢ₊₁ | aᵢ)
```

**Transition Probability Matrix**:

```mathematics
T[i,j] = P(pattern_j | pattern_i) × role_flow_constraint(aᵢ, aⱼ)
```

### 2.3 Constraint Satisfaction

**Role Flow Constraints**:
For each causal link with flow(rₛ, rₜ):

```mathematics
get_role(aᵢ, rₛ) = get_role(aⱼ, rₜ) ≠ ∅
```

**Pattern Requirements**:
Each pattern has required roles:

```mathematics
required_roles(pattern) ⊆ {actor, object, aux_object, result}
```

## 3. Algorithms

### 3.1 Process Ordering Algorithm

**Input**: Unordered set of actions A = {a₁, a₂, ..., aₙ}
**Output**: Ordered sequence P = ⟨b₁, b₂, ..., bₙ⟩ where {bᵢ} = A

**Algorithm**: Maximum Weight Path with Constraint Satisfaction

```pseudocode
1. Build causal graph G from actions A
2. For each edge (aᵢ, aⱼ):
   weight(aᵢ, aⱼ) = causal_probability(aᵢ.pattern, aⱼ.pattern)
                   × role_flow_check(aᵢ, aⱼ)
3. Find permutation P of A maximizing total path weight:
   max Σᵢ weight(P[i], P[i+1])
```

**Complexity**: O(n! × m) where n = |A|, m = number of causal links

### 3.2 Missing Action Detection Algorithm

**Input**: Ordered process P = ⟨a₁, a₂, ..., aₙ⟩
**Output**: Set of missing actions M

**Algorithm**: Causal Gap Detection

```pseudocode
1. For each adjacent pair (aᵢ, aᵢ₊₁) in P:
2. If no direct causal link exists:
3.     Find bridge pattern b where:
4.     causal_link(aᵢ.pattern, b, _, _) AND
       causal_link(b, aᵢ₊₁.pattern, _, _)
5.     Generate missing action with pattern b
6.     Infer semantic roles from role flow constraints
```

### 3.3 Action Insertion Algorithm

**Input**: New action aₙₑw, existing process P
**Output**: Updated process P'

**Algorithm**: Optimal Position Finding

```pseudocode
1. For each position i in P:
2. Calculate insertion score:
     score(i) = causal_weight(P[i-1], aₙₑw) +
                causal_weight(aₙₑw, P[i])
3. Insert aₙₑw at position with maximum score
```### 3.4 Missing Role Detection Algorithm

**Input**: Action a = ⟨id, pattern, actor, object, aux, result⟩
**Output**: Set of missing roles

**Algorithm**: Constraint Validation

1. Get required_roles(pattern)
2. For each required role r:
3. If get_role(a, r) = ∅ OR get_role(a, r) = "unknown":
4. Add r to missing roles set

### 3.5 Object Lifecycle Tracking Algorithm

**Input**: Ordered process P = ⟨a₁, a₂, ..., aₙ⟩
**Output**: Object state history for all objects

**Algorithm**: State Progression Tracking

```pseudocode
1. Initialize: object_states = {}
2. For each action aᵢ in P:
3.   stage = get_lifecycle_stage(aᵢ.pattern)
4.   For each object obj in [aᵢ.object, aᵢ.aux_object, aᵢ.result]:
5.     If obj ≠ ∅:
6.       object_states[obj].append(state(stage, aᵢ.id, aᵢ.actor))
7. Return object_states
```

**Complexity**: O(n × k) where k is average objects per action

### 3.6 Missing Object Creation Detection Algorithm

**Input**: Process actions A = {a₁, a₂, ..., aₙ}
**Output**: Set of missing creation actions M

**Algorithm**: Usage-Before-Creation Detection

```pseudocode
1. used_objects = find_all_used_objects(A)
2. created_objects = find_all_created_objects(A)
3. missing_objects = used_objects - created_objects
4. For each obj in missing_objects:
5.   first_usage = find_first_usage_action(A, obj)
6.   inferred_creation = infer_creation_action(obj, first_usage)
7.   M.add(inferred_creation)
8. Return M
```

**Complexity**: O(n² × m) where m is number of unique objects

### 3.7 Enhanced Process Ordering with Lifecycle Constraints

**Input**: Unordered actions A, object lifecycle patterns L
**Output**: Ordered process P with inferred creation actions

**Algorithm**: Lifecycle-Aware Topological Sorting

```pseudocode
1. missing_creations = detect_missing_object_creation(A)
2. A' = A ∪ extract_inferred_actions(missing_creations)
3. Build enhanced graph G:
4.   Add standard causal edges (pattern → pattern)
5.   Add lifecycle edges (creation → usage)
6.   Add transformation edges (existence → transformation)
7.   Add destruction edges (existence → destruction)
8. P = topological_sort(G)
9. Return P
```

**Complexity**: O(n² × p + n × log n) where p is number of patterns

## 4. Complexity Analysis

### 4.1 Time Complexity

- **Process Ordering**: O(n! × m) - exponential in worst case
- **Enhanced Process Ordering**: O(n² × p + n × log n) - polynomial with lifecycle constraints
- **Missing Action Detection**: O(n × m) - linear in process length
- **Missing Object Creation Detection**: O(n² × m) - quadratic in actions, linear in objects
- **Object Lifecycle Tracking**: O(n × k) - linear in actions and objects per action
- **Action Insertion**: O(n × m) - linear search
- **Missing Role Detection**: O(k) where k = number of pattern requirements

### 4.2 Space Complexity

- **Causal Graph Storage**: O(p²) where p = number of patterns (250)
- **Process Storage**: O(n) where n = number of actions
- **Object State Storage**: O(n × k) where k = average objects per action
- **Lifecycle Pattern Storage**: O(p × 3) = O(p) for three lifecycle stages
- **Transition Matrix**: O(p²) = O(62,500) for 250 patterns

### 4.3 Optimization Strategies

**For Process Ordering**:

1. **Heuristic Ordering**: Use greedy approach instead of exhaustive search
2. **Dynamic Programming**: Memoize subproblem solutions
3. **Beam Search**: Limit explored paths to k best candidates

**For Large Pattern Spaces**:

1. **Pattern Clustering**: Group similar patterns to reduce search space
2. **Sparse Representation**: Store only non-zero causal links
3. **Hierarchical Modeling**: Multi-level abstraction of patterns

## 5. Object Lifecycle Pattern Vocabulary

### 5.1 Creation Patterns (18 patterns)

Patterns that bring objects into existence:

- **Basic Creation**: create, generate, make, produce
- **Construction**: build, construct, manufacture, establish
- **Initialization**: initialize, instantiate, allocate, spawn
- **Duplication**: fork, clone
- **Composition**: write, compose, draft, prepare

### 5.2 Transformation Patterns (32 patterns)

Patterns that modify objects while preserving identity:

- **Content Modification**: modify, edit, revise, update
- **Structure Changes**: transform, convert, refactor, normalize
- **State Changes**: approve, reject, validate, sign
- **Optimization**: optimize, enhance, upgrade, downgrade
- **Movement**: migrate, translate
- **Encoding**: encode, decode, encrypt, decrypt, compress, decompress
- **Combination**: merge, split
- **Processing**: compile, parse, format
- **Maintenance**: repair, restore

### 5.3 Destruction Patterns (24 patterns)

Patterns that eliminate objects or make them unusable:

- **Removal**: delete, remove, destroy, erase, purge
- **Termination**: terminate, kill, abort, cancel
- **Lifecycle End**: expire, retire, obsolete, deprecate
- **Resource Release**: uninstall, deallocate, free
- **Session End**: close, disconnect, logout, shutdown
- **Cleanup**: cleanup, archive, discard

### 5.4 Pattern Selection Heuristics

For automatic pattern inference when objects are used without creation:

1. **Object Type Analysis**: Infer patterns based on object naming
   - Text objects (message, document) → write
   - Code objects (program, script) → develop  
   - Data objects (file, record) → generate

2. **Context Analysis**: Infer patterns based on first usage
   - send/deliver → write (communication objects)
   - review/approve → create (review objects)
   - execute/run → build (executable objects)

3. **Actor Analysis**: Infer creator based on usage pattern
   - Communication: sender typically creates
   - Review: author different from reviewer
   - Default: first user likely creator

## 6. Applications and Extensions

### 6.1 Real-World Applications

- **Business Process Modeling**: Workflow optimization and validation with object lifecycle compliance
- **Software Development**: DevOps pipeline analysis with artifact lifecycle tracking
- **Manufacturing**: Production line optimization with component lifecycle management
- **Healthcare**: Clinical pathway analysis with patient record and treatment lifecycle
- **Legal**: Contract and compliance process modeling with document lifecycle tracking
- **Data Management**: ETL pipeline validation with data object transformation tracking
- **Project Management**: Task dependency analysis with deliverable lifecycle management

### 6.2 Object Lifecycle Applications

1. **Incomplete Process Recovery**: Automatically detect and suggest missing creation steps
2. **Compliance Validation**: Ensure all objects follow proper creation → transformation → destruction lifecycle
3. **What-If Analysis**: Predict consequences of missing or incorrectly ordered actions
4. **Process Optimization**: Identify redundant creation or premature destruction actions
5. **Audit Trail Generation**: Track complete object history throughout process execution

### 6.3 Extensions

1. **Multi-Actor Processes**: Handle concurrent actions by multiple actors with object ownership tracking
2. **Temporal Constraints**: Add time-based dependencies with object expiration dates
3. **Probabilistic Outcomes**: Model uncertain action results with object state uncertainties
4. **Learning from Data**: Update causal probabilities and lifecycle patterns from process logs
5. **Pattern Discovery**: Automatically extract new lifecycle patterns from data
6. **Object Versioning**: Track multiple versions of objects through their lifecycle
7. **Concurrent Object Access**: Handle multiple actors accessing same object simultaneously

## 7. Implementation Notes

### 7.1 Prolog Advantages

- **Declarative Logic**: Natural representation of causal rules and lifecycle constraints
- **Unification**: Efficient pattern matching for role flow and object state transitions
- **Backtracking**: Exhaustive search for optimal orderings with lifecycle compliance
- **Constraint Logic Programming**: Built-in constraint satisfaction for lifecycle validation
- **Dynamic Predicates**: Runtime object state tracking and modification

### 7.2 Object Lifecycle Implementation

- **Pattern Database**: 74 lifecycle patterns (18 creation, 32 transformation, 24 destruction)
- **State Tracking**: Dynamic assertion/retraction of object_state/2 facts
- **Heuristic Inference**: Smart object vs. actor detection with name pattern analysis
- **Error Recovery**: Fallback to simple ordering when enhanced algorithm fails
- **Cycle Detection**: Prevention of impossible lifecycle dependencies

### 7.3 Performance Considerations

- Use **tabling/memoization** for repeated subgoals in lifecycle analysis
- Implement **cut operators** to prevent unnecessary backtracking in object detection
- Use **constraint domains** (CLP(FD)) for optimization problems with lifecycle constraints
- Consider **iterative deepening** for large search spaces with object dependencies
- **Sparse object tracking**: Only track objects that participate in multiple actions

## 8. Validation and Testing

### 8.1 Test Categories

1. **Unit Tests**: Individual algorithm components and lifecycle pattern recognition
2. **Integration Tests**: End-to-end workflow validation with object lifecycle compliance
3. **Performance Tests**: Scalability with large action sets and object hierarchies
4. **Edge Cases**: Boundary conditions, circular dependencies, and error handling
5. **Lifecycle Tests**: Object creation detection, state transition validation, destruction handling

### 8.2 Validation Metrics

- **Ordering Accuracy**: Percentage of correctly ordered processes with lifecycle compliance
- **Missing Action Recall**: Fraction of actual missing creation actions detected
- **Creation Inference Precision**: Accuracy of inferred creation actions and roles
- **Insertion Precision**: Accuracy of insertion position predictions
- **Role Completion Rate**: Percentage of missing roles correctly identified
- **Lifecycle Compliance Rate**: Percentage of objects following valid lifecycle sequences

### 8.3 Object Lifecycle Validation

- **Creation Coverage**: Percentage of used objects that have explicit or inferred creation
- **State Transition Validity**: Compliance with creation → transformation* → destruction? pattern
- **Actor Consistency**: Verification that inferred creators are plausible given context
- **Tool Appropriateness**: Accuracy of inferred creation tools for object types

## 9. Future Research Directions

1. **Machine Learning Integration**: Learn lifecycle patterns and probabilities from process execution data
2. **Structured Semantic Generation**: Generate executable process and ontology representations from text using LLM-based or equivalent semantic generation, reducing reliance on in-engine parsing
3. **Visualization**: Interactive process flow diagrams with object lifecycle highlighting
4. **Distributed Processing**: Handle large-scale enterprise processes with distributed object tracking
5. **Real-time Adaptation**: Dynamic process modification during execution with lifecycle preservation
6. **Semantic Object Recognition**: Automatic classification of objects into lifecycle categories
7. **Temporal Lifecycle Modeling**: Time-based lifecycle constraints and object aging
8. **Cross-Process Object Tracking**: Objects that span multiple process instances
9. **Collaborative Object Management**: Multiple actors working on same object with conflict resolution

## 10. Actor Knowledge State Trace — Engine Design

### 10.1 Motivation

A process model that merely lists actions and objects cannot answer two critical
questions:

- *"Does actor A have all the **information** they need to perform step i?"*
- *"Does actor A physically **possess** the object they need for step i?"*

These are distinct questions because **informational** and **physical** action
contexts obey different state-update rules.  When actor B forwards an email,
B *retains* knowledge of it — informational objects are not consumed by
transfer.  When actor B returns a physical package to Amazon, B no longer *has*
that package — physical objects are consumed by a return or hand-off.

The engine therefore maintains two parallel per-actor state tables:

| Table   | Semantics                                                        | Monotonic?                                    |
|---------|------------------------------------------------------------------|-----------------------------------------------|
| `knows` | actor is aware of / has information about an object              | Yes — never shrinks within a process instance |
| `has`   | actor physically possesses an object                             | No — decreases on physical transfer or return |

For each action, the engine maintains both tables with full **provenance** —
which prior action introduced the entry and from whom.  The mechanism provides
three deliverables:

1. **Correctness verification** — pre-condition checking before every step.
2. **Explainability** — any entry in either table can be traced back through
   the provenance chain to its original creation.
3. **Physical-process management** — correct tracking of material objects
   enables the engine to manage real-world processes, not only information flows.

---

### 10.2 Formal Data Structures

#### Knowledge entry (informational state)

```prolog
knowledge(Object, source(StepId, Pattern, SourceActor))
```

- `Object`       — the atom being tracked (normalised base name)
- `StepId`       — the action ID that added this entry
- `Pattern`      — the causal-verb pattern (`generate`, `transfer`, `receive`, …)
- `SourceActor`  — the actor who previously held or created the object;
                   the special atom `world` is used when the object is assumed
                   to originate outside the modelled process

#### Possession entry (physical state)

```prolog
possession(Object, source(StepId, Pattern, SourceActor))
```

Same fields as `knowledge/2`.  The critical difference: a `possession` entry
**is removed** when the actor transfers or returns the physical object.
A `knowledge` entry is never removed.

#### Actor state snapshot

```prolog
actor_state(Actor,
            knows([knowledge(O1, source(…)), …]),
            has([possession(O2, source(…)), …]))
```

A snapshot is taken **before** each step.  The `knows` list grows monotonically.
The `has` list may shrink when a physical object leaves the actor's possession.

#### Step trace record

```prolog
step_trace(StepId,
           pre(ActorStatesBefore),
           post(ActorStatesAfter),
           gaps(Gaps))
```

`Gaps` is a list of either:

- `existence_gap(StepId, Object, SuggestedPattern, no_prior_creation_action)`
  — the object has never been created in the process so far.
- `access_gap(StepId, Actor, Object, held_by(Holder), BridgePattern)`
  — the object exists but is held by `Holder`, not by `Actor`.

---

### 10.3 Knowledge-Update Rules

After each action is processed, **both** state tables are updated.  Rules fire
based on the local context classification (see §10.9).

#### `knows` table — informational state (monotonically growing)

| Condition                                         | Effect                                                                                                                 |
|---------------------------------------------------|------------------------------------------------------------------------------------------------------------------------|
| `lifecycle_stage(Pattern, creation)`              | Actor gains `knowledge(Object, source(Step, Pat, Actor))`                                                              |
| `delivery_pattern(Pattern)` AND AuxObject ≠ empty | AuxObject gains `knowledge(Object, source(Step, Pat, Actor))`                                                          |
| `intake_pattern(Pattern)`                         | Actor gains `knowledge(Object, source(Step, Pat, Giver))` where Giver is whoever held Object before; `world` if no one |
| Any pattern with a non-empty Result               | Actor gains `knowledge(ResultObject, source(Step, Pat, Actor))`                                                        |

Duplicate entries are suppressed.  The `knows` table never shrinks.

#### `has` table — physical possession (mutable)

| Condition                                                                  | Effect                                                                                              |
|----------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------------|
| `lifecycle_stage(Pattern, creation)` AND **physical context**              | Actor gains `possession(Object, source(Step, Pat, Actor))`                                          |
| `delivery_pattern(Pattern)` AND **physical context** AND AuxObject ≠ empty | AuxObject gains `possession(Object, …)`; Actor **loses** `possession(Object, …)`                    |
| `intake_pattern(Pattern)` AND **physical context**                         | Actor gains `possession(Object, source(Step, Pat, Giver))`; Giver **loses** `possession(Object, …)` |

The `has` table is updated only when the local context is classified as
**physical** (see §10.9).  Informational actions (email, notification, report)
do not modify `has` — they only update `knows`.

---

### 10.4 Pre-Condition Checking

Before each step `action(Id, Pat, Actor, Tool, Object, Aux, Result)` the engine
checks:

1. **Skip check** if `Object` is empty, unspecified, or equal to `Actor`.
2. **Skip check** if `intake_pattern(Pat)` — intake steps are by definition
   acquiring something the actor does not yet have.
3. Otherwise, assert `actor_knows(Actor, Object, CurrentStates)`:
   - If **true** → no gap.
   - If **false** and some other actor knows `Object` → `access_gap`.
   - If **false** and nobody knows `Object` → `existence_gap`.

---

### 10.5 Engine Predicates

```prolog
%% build_knowledge_trace(+Actions:list, -Trace:list) is det
%  Returns list of step_trace/4 for the full action sequence.

%% verify_process_knowledge(+Actions:list, -AllGaps:list) is det
%  Flat list of all existence_gap/4 and access_gap/5 terms.

%% print_knowledge_trace(+Trace:list) is det
%  Human-readable, step-by-step table of actor knowledge with provenance.

%% repair_process_once(+Actions, -Repaired, -Count) is det
%  Single pass: insert one bridge per gap. Count = number of actions added.

%% repair_process(+Actions, -Repaired) is det
%  Iterate until no gaps remain (or 20-pass safety limit).

%% print_repaired_process(+Original, +Repaired) is det
%  Diff-style summary: inserted bridge actions marked with [+].
```

All predicates are exported from `process_model`.  They operate on a
caller-supplied ordered list, matching the same contract as
`detect_object_access_gaps/2`.

---

### 10.6 Process Repair / Auto-Correction

Gap detection is only half the value.  When a gap is found the engine can
**insert a corrective bridge action** directly into the process and iterate
until the process is fully consistent.

#### Correction rules

| Gap type                                                                                   | Bridge action inserted                                                                    |
|--------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------|
| `access_gap(Id, Actor, Obj, held_by(Holder), Bridge)` where Bridge is a *delivery* pattern | `action(bridge_Id_N, Bridge, Holder, system, Obj, Actor, …)` — Holder pushes Obj to Actor |
| `access_gap(Id, Actor, Obj, held_by(Holder), Bridge)` where Bridge is an *intake* pattern  | `action(bridge_Id_N, Bridge, Actor, system, Obj, '', …)` — Actor actively pulls Obj       |
| `existence_gap(Id, Obj, SuggestedPat, _)`                                                  | `action(create_Id_N, SuggestedPat, external_agent, system, Obj, '', …)` — external agent creates Obj, triggering an access_gap on the next pass |

The two-pass behaviour for existence gaps is intentional: first establish that
something *exists* (by some prior agent), then verify it is *accessible* to the
actor who needs it.  The repair loop handles this automatically.

#### Pre-condition bypass rules

Three step types must bypass the pre-condition check to avoid spurious gaps:

1. `intake_pattern(Pat)` — step acquires the object; no prior knowledge required.
2. `lifecycle_stage(Pat, creation)` — step **creates** the object; requiring prior
   knowledge of it would loop indefinitely.
3. Empty / unspecified / self-referential objects — structurally irrelevant.

#### Convergence

`repair_process/2` iterates `repair_process_once/3` until `Count = 0`.  The
algorithm converges because:

- Each existence gap produces exactly one creation action on the first pass and
  one transfer action on the second; the creation action is then exempt from
  pre-checks.
- Each access gap produces exactly one bridge action; after insertion the actor
  knows the object and the gap disappears on the next pass.
- The 20-iteration cap provides a safety bound for pathological inputs.

#### Example — 4-step broken process → 10-step corrected process

Starting process (3 existence gaps):

```text
w1  transfer  microsoft  license_key
w2  receive   customer   license_key
w3  pay       customer   price
w4  install   customer   windows
```

After `repair_process/2` (3 iterations, 6 bridge actions added):

```text
[+] create_w1_0  generate  external_agent  license_key
[+] bridge_w1_0  send      external_agent  license_key  → microsoft
    w1           transfer  microsoft       license_key  → customer
    w2           receive   customer        license_key
[+] create_w3_1  generate  external_agent  price
[+] bridge_w3_1  learn     customer        price
    w3           pay       customer        price
[+] create_w4_2  create    external_agent  windows
[+] bridge_w4_2  send      external_agent  windows      → customer
    w4           install   customer        windows
```

`verify_process_knowledge/2` on the repaired process returns `[]`.

---

### 10.7 Example Output — Knowledge Trace (Windows Licensing Process)

```text
--- Step w1 (generate) ---
  Knowledge BEFORE: (no actors have knowledge yet)
  Knowledge AFTER:
    microsoft knows:
      license_key  (from step w1 via generate by microsoft)

--- Step w2 (transfer) ---
  Knowledge AFTER:
    customer knows:
      license_key  (from step w2 via transfer by microsoft)
    microsoft knows:
      license_key  (from step w1 via generate by microsoft)

--- Step w3 (receive) ---
  [no gaps — intake_pattern, deduplicates existing entry]
```

The provenance line `(from step w2 via transfer by microsoft)` answers the
explainability query *"why does customer know license_key at step w3?"*:
because microsoft transferred it at w2.

---

### 10.8 Relationship to Existing Gap Analysis

The knowledge trace subsumes the two earlier gap-analysis predicates:

| Earlier predicate                | What it detected             | Knowledge trace equivalent                        |
|----------------------------------|------------------------------|---------------------------------------------------|
| `detect_object_existence_gaps/2` | Object with no prior result  | `existence_gap/4` in `verify_process_knowledge/2` |
| `detect_object_access_gaps/2`    | Actor with no path to Object | `access_gap/5` in `verify_process_knowledge/2`    |

The key additions are (a) the full **provenance** chain, (b) **step-by-step
snapshots**, and (c) **automatic repair** via `repair_process/2` — transforming
passive gap reporting into active process correction.

---

### 10.9 Physical vs. Informational Context Classification

#### 10.9.1 The Classification Problem

A naive approach classifies verbs as physical or informational at the lexical
level.  This is incorrect.  The same verb can belong to either context
depending on how it is used:

> *John eats an apple during lunch at a café on Tuesday.* → **physical context**

A particular person, a particular apple, a real café, a specific time.  The
apple is consumed.  After this action John no longer *has* the apple.

> *Many people eat apples during lunch.* → **informational context**

No specific person, no specific apple, no particular place or time.  This
statement describes a general pattern.  No real apple is consumed.

The verb `eat` is lexically identical in both sentences.  The deciding factor
is the **specificity of the roles** filled in the local context.

#### 10.9.2 Definition: Local Context

A **local context** is a fully instantiated semantic unit — a single action
with all semantic roles bound at one occurrence:

```prolog
action(Id, Pattern, Actor, Tool, Object, AuxObject, Result)
```

Classification applies to the local context as a whole, not to the verb atom
in isolation.

#### 10.9.3 The Specificity Test

A local context is **physical** if and only if:

1. **Who** — `Actor` refers to a specific, identifiable individual (not a
   generic role such as *"a customer"* or *"users"*).
2. **What** — `Object` refers to a specific, countable, material instance
   (not an abstract or generic noun such as *"information"* or *"apple"*
   as a class).
3. **When** — the action has (or implies) a specific time of occurrence.
4. **Where** — the action has (or implies) a specific location.

If any of these four is absent or indeterminate, the context is
**informational**.

In the current engine, role-binding specificity is approximated pragmatically:
a role bound to a named individual atom is treated as specific; a role bound
to a generic class atom or left unspecified defaults to informational.  More
precise heuristics are deferred to future research.

#### 10.9.4 Engine Implications

| Context type  | `knows` table | `has` table |
|---------------|---------------|-------------|
| Informational | Updated       | Unchanged   |
| Physical      | Updated       | Updated     |

**Informational contexts** (email, notification, report, broadcast):

- Sender retains knowledge of the object after delivery — `knows` is monotonic.
- Recipient gains knowledge.
- Neither actor's `has` list changes.

**Physical contexts** (shipment, hand-off, return, payment of goods):

- Recipient gains possession (`has` entry added).
- Sender **loses** possession (`has` entry removed).
- Both actors gain knowledge (they now know the transfer occurred).

This distinction is the engine's primary correctness guarantee for real-world
process management: without the `has` table, an actor that returned a physical
object would still appear to possess it, making any subsequent use semantically
invisible as a defect.

#### 10.9.5 Implementation Notes (Planned)

The current implementation (§10.5) maintains the `knows` table only.
Extending the engine to dual `knows`/`has` tracking requires:

1. A `physical_context/1` predicate that classifies an `action/7` term as
   physical or informational using the specificity heuristics above.
2. Extension of `actor_state/3` to carry both `knows(…)` and `has(…)` lists.
3. New `has`-update clauses in `apply_action_to_knowledge/4`, guarded by
   `physical_context/1`, that add and remove `possession/2` entries.
4. A new gap type:

   ```prolog
   possession_gap(StepId, Actor, Object, held_by(Holder))
   ```

   — `Actor` needs to physically *have* `Object`, but `Holder` currently
   possesses it.  Resolution requires a physical transfer bridge, not merely
   an informational one (contrast with `access_gap`).

---

## References

1. Graph Theory: Diestel, R. "Graph Theory" 4th Edition
2. Markov Chains: Kemeny, J.G. & Snell, J.L. "Finite Markov Chains"
3. Constraint Satisfaction: Dechter, R. "Constraint Processing"
4. Logic Programming: Sterling, L. & Shapiro, E. "The Art of Prolog"
5. Process Mining: van der Aalst, W. "Process Mining: Data Science in Action"

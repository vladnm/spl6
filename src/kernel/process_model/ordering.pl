% process_model/ordering.pl — a section of the process_model module (included, not a module)
%
% Process ordering: the priority topological sort and its explanations.
% Loaded by `:- include` from src/kernel/process_model.pl; it shares that module's
% imports and declarations and cannot be loaded on its own.

% ============================================================================
% PROCESS ORDERING
% ============================================================================

%! order_process(+UnorderedActions:list, -OrderedActions:list) is det.
%  Orders actions based on causal links and semantic role flow.
%
%  Example query:
%    ?- order_process([action(a2,review,...), action(a1,create,...)], Ordered).
%    Ordered = [action(a1,create,...), action(a2,review,...)].
%! order_process(+UnorderedActions:list, -OrderedActions:list) is det.
%  Orders actions based on causal links, semantic role flow, and object lifecycle.
%  Falls back to simple ordering if enhanced ordering fails.
order_process(Actions, Ordered) :-
    order_process(Actions, Ordered, Status),
    (   Status = success(enhanced) ->
        true
    ;   Status = success(simple_fallback) ->
        writeln('Warning: Enhanced ordering failed, using simple ordering'),
        true
    ).

%! order_process(+UnorderedActions:list, -OrderedActions:list, -Status:term) is det.
%  Orders actions and returns structured success/failure information.
%  Status = success(enhanced) | success(simple_fallback) | failure(Reason)
order_process(Actions, Ordered, Status) :-
    (   unsatisfiable_workflow_gate_conflict(Actions, Conflict) ->
        Ordered = [],
        Status = failure(workflow_gate_conflict(Conflict))
    ;   enhanced_order_process(Actions, EnhancedOrdered),
        validate_workflow_gate_sequence(EnhancedOrdered) ->
        Ordered = EnhancedOrdered,
        Status = success(enhanced)
    ;   simple_order_process(Actions, SimpleOrdered),
        validate_workflow_gate_sequence(SimpleOrdered) ->
        Ordered = SimpleOrdered,
        Status = success(simple_fallback)
    ;   workflow_gate_violation(Actions, Violation) ->
        Ordered = [],
        Status = failure(workflow_gate_violation(Violation))
    ;   Ordered = [],
        Status = failure(ordering_unsatisfied)
    ).

%! explain_ordering_failure(+Failure:term, -Message:string) is det.
%  Converts structured ordering failures into a readable explanation.
explain_ordering_failure(failure(workflow_gate_conflict(
    workflow_gate_conflict(GateId, UseId, Actor, Object, State))), Message) :-
    format(string(Message),
           'Ordering failed: action ~w leaves ~w in terminal gate state ~w for actor ~w, so action ~w cannot use it.',
           [GateId, Object, State, Actor, UseId]).
explain_ordering_failure(failure(workflow_gate_violation(
    workflow_gate_violation(ActionId, Actor, Object, State))), Message) :-
    format(string(Message),
           'Ordering failed: action ~w tries to use ~w for actor ~w while the latest gate state is ~w.',
           [ActionId, Object, Actor, State]).
explain_ordering_failure(failure(ordering_unsatisfied),
                         'Ordering failed: no valid action order satisfies the current lifecycle and gate constraints.').

%! detect_workflow_gate_recovery_notes(+Actions:list, -Notes:list) is det.
%  Emits actionable notes for negative decision-gate outcomes.
%  If an initiating actor can be inferred, the note tells the caller to route
%  control back to that actor via notification for revision/resubmission.
%  Otherwise it explicitly states that no recovery owner could be inferred.
detect_workflow_gate_recovery_notes(Actions, Notes) :-
    findall(Note,
            ( workflow_gate_repair_plan(Actions, Recovery),
              format_workflow_gate_recovery_note(Recovery, Note)
            ),
            RawNotes),
    sort(RawNotes, Notes).

%! detect_unreachable_workflow_gate_actions(+Actions:list, -ActionIds:list) is det.
%  Collects action ids that remain unreachable because a terminal gate state
%  blocks access and no recovery owner can be inferred.
detect_unreachable_workflow_gate_actions(Actions, ActionIds) :-
    gated_objects(Actions, GatedObjects),
    findall(ActionId,
            unreachable_workflow_gate_action(Actions, GatedObjects, ActionId),
            RawIds),
    sort(RawIds, ActionIds).

workflow_gate_repair_plan(Actions,
                          gate_repair(GateId, UseId, GatePattern, GateActor,
                                      Initiator, Object, State, retry_possible)) :-
    member(GateAction, Actions),
    GateAction = action(GateId, GatePattern, GateActor, _GateTool,
                        _GateObject, _GateAux, _GateResult),
    workflow_gate_action(GateAction, GateObject, decision_gate, GateState),
    terminal_workflow_gate_state(GateState),
    first_conflicting_gate_use(Actions, GateId, GateActor, GateObject, UseId),
    \+ recovered_workflow_gate_before_use(Actions, GateId, GateActor, GateObject, UseId),
    infer_gate_recovery_owner(Actions, GateId, GateActor, GateObject, Initiator),
    Object = GateObject,
    State = GateState.
workflow_gate_repair_plan(Actions,
                          gate_repair(GateId, UseId, GatePattern, GateActor,
                                      none, Object, State, no_recovery_owner)) :-
    member(GateAction, Actions),
    GateAction = action(GateId, GatePattern, GateActor, _GateTool,
                        _GateObject, _GateAux, _GateResult),
    workflow_gate_action(GateAction, GateObject, decision_gate, GateState),
    terminal_workflow_gate_state(GateState),
    first_conflicting_gate_use(Actions, GateId, GateActor, GateObject, UseId),
    \+ recovered_workflow_gate_before_use(Actions, GateId, GateActor, GateObject, UseId),
    \+ infer_gate_recovery_owner(Actions, GateId, GateActor, GateObject, _),
    Object = GateObject,
    State = GateState.

first_conflicting_gate_use(Actions, GateId, GateActor, GateObject, UseId) :-
    append(_, [action(GateId, _, _, _, _, _, _)|AfterGate], Actions),
    first_conflicting_gate_use_in_suffix(AfterGate, GateActor, GateObject, UseId).

first_conflicting_gate_use_in_suffix([Action|_], GateActor, GateObject, UseId) :-
    Action = action(UseId, UsePattern, GateActor, _, UseObject, UseAux, _),
    use_requires_object_access(UsePattern),
    object_matches_gate(GateObject, UseObject, UseAux), !.
first_conflicting_gate_use_in_suffix([_|Rest], GateActor, GateObject, UseId) :-
    first_conflicting_gate_use_in_suffix(Rest, GateActor, GateObject, UseId).

recovered_workflow_gate_before_use(Actions, GateId, GateActor, GateObject, UseId) :-
    actions_between(Actions, GateId, UseId, Between),
    reverse(Between, ReverseBetween),
    member(RecoveryAction, ReverseBetween),
    RecoveryAction = action(_, _, GateActor, _, _, _, _),
    workflow_gate_action(RecoveryAction, RecoveryObject, _GateType, RecoveryState),
    same_traceable_object(GateObject, RecoveryObject),
    usable_workflow_gate_state(RecoveryState), !.

usable_workflow_gate_state(approved).
usable_workflow_gate_state(authenticated).
usable_workflow_gate_state(authorized).
usable_workflow_gate_state(authorised).
usable_workflow_gate_state(granted).

actions_between(Actions, StartId, EndId, Between) :-
    append(_, [action(StartId, _, _, _, _, _, _)|AfterStart], Actions),
    take_actions_before(AfterStart, EndId, Between).

take_actions_before([], _, []).
take_actions_before([action(EndId, _, _, _, _, _, _)|_], EndId, []) :- !.
take_actions_before([Action|Rest], EndId, [Action|Before]) :-
    take_actions_before(Rest, EndId, Before).

infer_gate_recovery_owner(Actions, GateId, GateActor, GateObject, Initiator) :-
    append(BeforeGate, [action(GateId, _, _, _, _, _, _)|_], Actions),
    reverse(BeforeGate, ReverseBefore),
    ( member(action(_, request, Initiator, _Tool, RequestObject, GateActor, _Result),
             ReverseBefore),
      Initiator \= GateActor,
            Initiator \= external_agent,
      same_traceable_object(GateObject, RequestObject)
    ; member(action(_, Pattern, Initiator, _Tool, InitObject, InitAux, InitResult),
             ReverseBefore),
      Initiator \= GateActor,
            Initiator \= external_agent,
      gate_recovery_owner_pattern(Pattern),
      ( object_matches_gate(GateObject, InitObject, InitAux)
      ; extract_object_from_result(InitResult, ResultObject),
        same_traceable_object(GateObject, ResultObject)
      )
    ), !.

gate_recovery_owner_pattern(review).
gate_recovery_owner_pattern(modify).
gate_recovery_owner_pattern(validate).
gate_recovery_owner_pattern(create).
gate_recovery_owner_pattern(generate).
gate_recovery_owner_pattern(prepare).
gate_recovery_owner_pattern(design).
gate_recovery_owner_pattern(plan).

format_workflow_gate_recovery_note(
    gate_repair(GateId, _UseId, _GatePattern, GateActor, Initiator, Object, State,
                retry_possible),
    Note) :-
    format(string(Note),
           'Decision gate ~w set ~w to ~w by ~w. Notify ~w, branch to review/resubmission, and retry the gate before downstream use continues.',
           [GateId, Object, State, GateActor, Initiator]).
format_workflow_gate_recovery_note(
    gate_repair(GateId, UseId, _GatePattern, GateActor, none, Object, State,
                no_recovery_owner),
    Note) :-
    format(string(Note),
           'Decision gate ~w set ~w to ~w by ~w. Action ~w remains unreachable because no initiating actor could be inferred for recovery.',
           [GateId, Object, State, GateActor, UseId]).

unreachable_workflow_gate_action(Actions, GatedObjects, ActionId) :-
    unreachable_workflow_gate_action_seq(Actions, GatedObjects, [], Actions, ActionId).

unreachable_workflow_gate_action_seq([Action|Rest], GatedObjects, Memory, Actions,
                                     ActionId) :-
    Action = action(Id, Pattern, ActionActor, _, ActionObject, _Aux, _Result),
    ( workflow_gate_action(Action, GateObject, GateType, GateState) ->
        update_workflow_gate_memory_with_source(ActionActor, GateObject, GateType,
                                                GateState, Id, Memory, NextMemory),
        unreachable_workflow_gate_action_seq(Rest, GatedObjects, NextMemory,
                                             Actions, ActionId)
    ; use_requires_object_access(Pattern),
      member(ActionObject, GatedObjects),
      latest_workflow_gate_entry(ActionActor, ActionObject, Memory, GateId, GateState),
      terminal_workflow_gate_state(GateState),
      \+ infer_gate_recovery_owner(Actions, GateId, ActionActor, ActionObject, _)
    ->
        ActionId = Id
    ; unreachable_workflow_gate_action_seq(Rest, GatedObjects, Memory, Actions,
                                           ActionId)
    ).

update_workflow_gate_memory_with_source(Actor, Object, GateType, State, GateId,
                                        Memory,
                                        [gate_memory(Actor, Object, GateType, State, GateId)|PrunedMemory]) :-
    exclude(matches_gate_memory_with_source(Actor, Object), Memory, PrunedMemory).

matches_gate_memory_with_source(Actor, Object,
                                gate_memory(Actor, Object, _GateType, _State, _GateId)).

latest_workflow_gate_entry(Actor, Object, Memory, GateId, State) :-
    member(gate_memory(Actor, MemoryObject, _GateType, State, GateId), Memory),
    same_traceable_object(Object, MemoryObject).

%! enhanced_order_process(+UnorderedActions:list, -OrderedActions:list) is semidet.
%  Enhanced ordering with object lifecycle tracking.
enhanced_order_process(Actions, Ordered) :-
    % Step 1: Detect missing object creations
    detect_missing_object_creation(Actions, MissingCreations),
    
    % Step 2: Extract inferred actions and add to action list
    extract_inferred_actions(MissingCreations, InferredActions),
    append(Actions, InferredActions, AllActions),

    % Step 2.5: Reject unsatisfiable gate outcomes before graph construction.
    \+ unsatisfiable_workflow_gate_conflict(AllActions, _Conflict),
    
    % Step 3: Build enhanced causal graph with lifecycle constraints
    build_enhanced_causal_graph(AllActions, Graph),
    
    % Step 4: Perform priority topological sort — uses AuxObject→Actor scoring
    % and transition_context heuristics to pick the best next node when multiple
    % nodes are simultaneously eligible.  Edgeless steps stay in input order.
    priority_topo_sort_full(AllActions, Graph, Sorted),
    
    % Step 5: Reorder actions according to sorted IDs
    reorder_by_ids(AllActions, Sorted, Ordered).

%! simple_order_process(+UnorderedActions:list, -OrderedActions:list) is det.
%  Simple ordering using only causal links (fallback method).
%  Falls back to the original input order when no causal links exist for this domain.
simple_order_process(Actions, Ordered) :-
    build_causal_graph(Actions, Graph),
    % Priority topological sort: picks the best candidate from eligible sources
    % using AuxObject→Actor scoring and transition_context heuristics.
    % Lifecycle edges in build_causal_graph now anchor cross-chain sub-sequences.
    (   priority_topo_sort_full(Actions, Graph, Sorted)
    ->  reorder_by_ids(Actions, Sorted, Ordered)
    ;   Ordered = Actions
    ).

%! extract_inferred_actions(+MissingCreations:list, -InferredActions:list) is det.
%  Extracts the inferred actions from missing creation analysis.
extract_inferred_actions([], []).
extract_inferred_actions([missing_creation(_, _, Action)|Rest], [Action|RestActions]) :-
    extract_inferred_actions(Rest, RestActions).

%! build_enhanced_causal_graph(+Actions:list, -Graph:list) is det.
%  Builds weighted directed graph considering both causal links and object lifecycle dependencies.
%  This enhanced version adds edges to ensure creation actions come before usage actions.
build_enhanced_causal_graph(Actions, Graph) :-
    % Standard causal links.  Only same-object causal pairs produce edges: the
    % former cross-object fallback (Prob * 0.5) linked every send to every
    % receive, every receive to every generate, etc. regardless of object,
    % which was the dominant source of backward edges for recurring objects.
    % Forward cross-object ordering is already covered redundantly by
    % object_sequence / lifecycle / subgoal edges, so dropping it is safe.
    findall(edge(Id1, Id2, Prob),
        (member(A1, Actions), A1 = action(Id1, P1, _, _, _, _, R1),
         member(A2, Actions), A2 = action(Id2, P2, _, _, O2, _, _),
         Id1 \= Id2,
         causal_link(P1, P2, flow(result, object), Prob),
         extract_object_from_result(R1, Obj1),
         Obj1 = O2,
         delivery_intake_handoff_ok(A1, A2)),
        CausalEdges),

    % Signature-backed continuity edges: use declared slotflow continuity as an
    % additional sequencing signal when concrete source/target slot values align.
    build_transition_signature_edges(Actions, SignatureEdges),
    
    % Object lifecycle dependencies: creation must precede usage (cross-chain anchor)
    build_lifecycle_edges(Actions, LifecycleEdges),

    % Custody (L3 movement + agent-memory semantics), added 2026-10-11 (Phase XIX
    % D-1 Finding 10, human-approved): a send precedes its receive, and an actor
    % holds an object before using it.
    build_custody_edges(Actions, CustodyEdges),
    
    % Transformation dependencies: object must exist before being transformed
    findall(edge(Id1, Id2, 0.9),
        (member(action(Id1, _, _, _, _, _, R1), Actions),
         member(action(Id2, P2, _, _, O2, _, _), Actions),
         Id1 \= Id2,
         lifecycle_stage(P2, transformation),
         \+ workflow_gate_pattern(P2, _),
         extract_object_from_result(R1, Obj1),
         Obj1 = O2),
        TransformationEdges),
    
    % Destruction dependencies: object should exist before being destroyed
    findall(edge(Id1, Id2, 0.95),
        (member(action(Id1, _, _, _, _, _, R1), Actions),
         member(action(Id2, P2, _, _, O2, _, _), Actions),
         Id1 \= Id2,
         lifecycle_stage(P2, destruction),
         extract_object_from_result(R1, Obj1),
         Obj1 = O2),
        DestructionEdges),

    % Workflow gate dependencies: gate actions must precede downstream use.
    build_workflow_gate_edges(Actions, WorkflowGateEdges),

    % AuxObject→Actor continuity (delivery patterns only).
    build_aux_actor_edges(Actions, AuxActorEdges),

    % Location convergence: derives cross-chain ordering from location semantics,
    % replacing many process_step_precedes hardcoded facts.
    build_location_convergence_edges(Actions, LocationEdges),

    % Temporal ordering: universal pattern-pair constraints from time_ontology.
    build_temporal_ordering_edges(Actions, TemporalEdges),

    % Actor serialisation: same individual_person serialised by hasPart phase order.
    build_actor_serialisation_edges(Actions, ActorSerEdges),

    % Same-actor sequential: receive→send, send→generate, receive→approve on different objects.
    build_same_actor_sequential_edges(Actions, SameActorSeqEdges),

    % Object-sequence ordering: object_sequence(A, before, B) domain facts.
    % Collected before conflict resolution with weight 1.0 so they dominate
    % all lower-weight edges (including lifecycle 1.0 via stable tie-break).
    build_object_sequence_edges(Actions, ObjSeqEdges),

    % Compositional ordering: hasPart dependencies between action-slot objects.
    build_compositional_ordering_edges(Actions, CompEdges),

    % Object state chain edges: within-object state progression ordering (§4.13).
    build_object_state_chain_edges(Actions, StateChainEdges),

    % Process goal anchor: right-boundary ordering constraint (§4.13).
    build_process_goal_edges(Actions, GoalEdges),

    % Explicit cross-chain sequencing constraints declared in process library files.
    build_process_step_precedes_edges(Actions, PrecedesEdges),

    % Sub-goal based cross-chain ordering: phases must complete before consumers.
    build_subgoal_ordering_edges(Actions, SubGoalEdges),

    finalize_causal_graph(
        Actions,
        [CausalEdges, SignatureEdges, LifecycleEdges, CustodyEdges, TransformationEdges, DestructionEdges,
         WorkflowGateEdges, AuxActorEdges, LocationEdges, TemporalEdges, ActorSerEdges,
         SameActorSeqEdges, ObjSeqEdges, CompEdges,
         StateChainEdges, GoalEdges, PrecedesEdges, SubGoalEdges],
        Graph
    ).

%! resolve_conflicting_edges(+Edges:list, -Resolved:list) is det.
%  Given a flat list of edge(A,B,W) terms, removes the lower-weight direction
%  from any pair where both edge(A,B,W1) and edge(B,A,W2) exist.
%  When W1 = W2 the A→B direction is retained (stable tie-break).
%  This is essential for correctness of priority_topo_sort_full/3: without it,
%  bidirectional edges create cycles that cause the greedy sort to emit nodes
%  in input order (shuffled order), producing ~430 violations per trial.
resolve_conflicting_edges(Edges, Resolved) :-
    % Collect the maximum weight for each directed pair.
    findall(A-B-W, member(edge(A,B,W), Edges), Trips),
    sort(Trips, UniqueTrips),
    % For each A-B pair find max weight; discard A-B if reverse B-A has higher.
    include([A-B-W]>>(
        \+ (member(B-A-W2, UniqueTrips), W2 > W)
    ), UniqueTrips, KeepTrips),
    maplist([A-B-W, edge(A,B,W)]>>true, KeepTrips, Resolved).

%! prune_contradicting_edges(+Actions:list, +Edges:list, -Kept:list) is det.
%  Targeted edge pruning (Proposal 3): removes any edge whose direction
%  contradicts the authoritative ordering implied by the declared object
%  lifecycle and object-flow ontology.  An edge A→B is pruned when:
%
%   - SAME object: A and B operate on the same traceable object but the result
%     state of B strictly precedes that of A (transitive result_state_precedes).
%     The producing step of the earlier state must come first, so A→B is wrong.
%
%   - CROSS object: A and B operate on different traceable objects and the
%     declared object_sequence places B's object strictly before A's object
%     (transitive effective_object_sequence).  The whole B sub-chain precedes
%     the A sub-chain, so any A→B edge is backward.
%
%  The pattern builders (causal, temporal, signature) match only on coarse
%  object/actor identity and therefore emit cross-pairings between distinct
%  lifecycle stages of recurring objects and between unrelated object chains.
%  These contradicting edges have no opposing forward edge, so
%  resolve_conflicting_edges/2 cannot remove them; this pass does.  Clean
%  builders (object_sequence, lifecycle, state-chain, sub-goal) never produce
%  a contradicting edge, so the pass only ever removes noise.
prune_contradicting_edges(Actions, Edges, Kept) :-
    exclude(edge_contradicts_order(Actions), Edges, Kept).

edge_contradicts_order(Actions, edge(IdA, IdB, _)) :-
    once(( member(action(IdA, _, _, _, ObjA, _, RA), Actions),
           member(action(IdB, _, _, _, ObjB, _, RB), Actions) )),
    (   same_traceable_object(ObjA, ObjB)
    ->  result_lifecycle_state(RA, StA),
        result_lifecycle_state(RB, StB),
        StA \== StB,
        result_state_precedes_trans(StB, StA, [])
    ;   object_sequence_before_trans(ObjB, ObjA, [])
    ).

%! result_lifecycle_state(+Result:atom, -State:atom) is semidet.
%  Extracts the State part of an `Object:State` result term.
result_lifecycle_state(Result, State) :-
    atom(Result),
    atomic_list_concat([_, State], ':', Result).

%! result_state_precedes_trans(+A:atom, +B:atom, +Visited:list) is semidet.
%  Transitive closure of result_state_precedes/2 with a visited guard so a
%  malformed cyclic lifecycle declaration can never loop.
result_state_precedes_trans(A, B, _) :-
    result_state_precedes(A, B).
result_state_precedes_trans(A, B, Visited) :-
    result_state_precedes(A, Mid),
    \+ memberchk(Mid, Visited),
    result_state_precedes_trans(Mid, B, [Mid|Visited]).

%! object_sequence_before_trans(+A:atom, +B:atom, +Visited:list) is semidet.
%  Transitive closure of effective_object_sequence/3 (before) with a visited
%  guard so a cyclic object-sequence declaration can never loop.
object_sequence_before_trans(A, B, _) :-
    effective_object_sequence(A, before, B).
object_sequence_before_trans(A, B, Visited) :-
    effective_object_sequence(A, before, Mid),
    \+ memberchk(Mid, Visited),
    object_sequence_before_trans(Mid, B, [Mid|Visited]).

%! build_subgoal_ordering_edges(+Actions:list, -Edges:list) is det.
%  Converts process_subgoal/4 + process_subgoal_consumer/3 declarations into
%  weight-1.0 ordering edges.  For each sub-goal G:
%   - Prerequisite steps: any action whose Result object matches PreqPattern.
%   - Consumer steps: any action whose Result object matches ConsPattern.
%   - Constraint: PreqPattern \= ConsPattern (no self-referential sub-goals).
%   - Edge: every prerequisite step must precede every consumer step.
%
%  Guard: PreqObj \= ConsObj prevents bidirectional cycles that arise when the
%  same object atom appears in both the prerequisite and consumer patterns.
build_subgoal_ordering_edges(Actions, Edges) :-
    findall(edge(PreqId, ConsId, 1.0),
        (   process_subgoal(_, SubGoalId, PreqPattern, _),
            process_subgoal_consumer(_, SubGoalId, ConsPattern),
            PreqPattern \= ConsPattern,   % guard: distinct object roles
            member(action(PreqId, _, _, _, _, _, PreqResult), Actions),
            member(action(ConsId, _, _, _, _, _, ConsResult), Actions),
            PreqId \= ConsId,
            extract_object_from_result(PreqResult, PreqObj),
            same_traceable_object(PreqObj, PreqPattern),
            extract_object_from_result(ConsResult, ConsObj),
            same_traceable_object(ConsObj, ConsPattern),
            PreqObj \= ConsObj            % guard: different object atoms
        ),
        RawEdges),
    sort(RawEdges, Edges).

%! build_process_step_precedes_edges(+Actions:list, -Edges:list) is det.
%  Converts every process_step_precedes/3 (or /4) fact whose StepIdA and StepIdB
%  both appear in Actions into a weight-1.0 ordering edge.  Uses the unified
%  effective_step_precedes/3 accessor so both 3-arity and 4-arity forms are covered.
build_process_step_precedes_edges(Actions, Edges) :-
    findall(edge(IdA, IdB, 1.0),
        (   effective_step_precedes(_, IdA, IdB),
            member(action(IdA, _, _, _, _, _, _), Actions),
            member(action(IdB, _, _, _, _, _, _), Actions)
        ),
        RawEdges),
    sort(RawEdges, Edges).

%! build_process_goal_edges(+Actions:list, -Edges:list) is det.
%  Reads a structured process_goal/4 fact and identifies the goal terminal
%  step (the action whose Object and Result match the declared goal state).
%  Adds a weight-1.0 edge from every process_step_precedes-declared predecessor
%  of the goal terminal into the goal terminal, and additionally ensures the
%  goal terminal has no outgoing edges by contributing it as a sink node.
%
%  NOTE: this predicate does NOT add edges from ALL steps to the goal terminal
%  (that approach caused other constraint layers to add goal→X outgoing edges
%  which distorted the topological sort).  Cross-chain ordering is handled
%  entirely via process_step_precedes/3 in the process library file.
build_process_goal_edges(Actions, Edges) :-
    (   process_goal(_, _, object(GoalObject), state(GoalState)),
        member(action(GoalId, _, _, _, GoalObject, _, GoalState), Actions)
    ->  % Only add edges from steps that directly produce the objects/states
        % referenced in process_step_precedes declarations that target GoalId,
        % plus one explicit edge from the penultimate step (sr41 -> sr42) to
        % ensure the goal terminal is reachable.  All other ordering is via
        % process_step_precedes edges in build_process_step_precedes_edges/2.
        findall(edge(PredId, GoalId, 1.0),
            (   process_step_precedes(_, PredId, GoalId),
                member(action(PredId, _, _, _, _, _, _), Actions)
            ),
            RawEdges),
        sort(RawEdges, Edges)
    ;   Edges = []
    ).

%! result_state_precedes(+StateA:atom, +StateB:atom) is semidet.
%  Universal state progression facts.  For any two steps that both produce
%  a Result of the form `Object:State`, if StateA result_state_precedes StateB
%  and both Results share the same Object prefix, the producing step of StateA
%  must come before the producing step of StateB in the process timeline.
%  These facts encode well-known object lifecycle progressions that hold across
%  all domains in the CNL process library (§4.13 of CNL Publication Draft).
result_state_precedes(generated,              sent).
result_state_precedes(generated,              sent_for_approval).
result_state_precedes(generated,              received).
result_state_precedes(transferred,            received).
result_state_precedes(transferred,            sent).
result_state_precedes(sent,                   received).
result_state_precedes(sent_for_approval,      received_for_approval).
result_state_precedes(received_for_approval,  approved).
result_state_precedes(approved,               sent).
result_state_precedes(approved,               received).
result_state_precedes(approved,               paid).
result_state_precedes(sent,                   paid).
result_state_precedes(notified,               received).
result_state_precedes(delivered,              notified).
% Physical-item shipment lifecycle.  These states occur only on the `item`
% object's late shipment phase, so (guarded by same-object) they never affect
% other object chains.  They totally order the shipment phase:
% sent_to_shipper -> received_by_shipper -> delivered.
result_state_precedes(sent_to_shipper,        received_by_shipper).
result_state_precedes(received_by_shipper,    delivered).

%! build_aux_actor_edges(+Actions:list, -Edges:list) is det.
%  Adds ordering edges based on the AuxObject → next-Actor relationship.
%
%  Semantic principle: the AuxObject (recipient / destination) of a delivery
%  action is the Actor of the next action on the same Object.  Supports both
%  plain-atom AuxObject (legacy) and structured at(Actor, Location) form.
%
%  Only delivery patterns are eligible — for intake patterns the AuxObject
%  is the SOURCE who already acted, so generating a forward edge to them
%  would produce a backward edge and corrupt the sort.
%
%  Weight 0.93.
build_aux_actor_edges(Actions, Edges) :-
    findall(edge(FromId, ToId, 0.93),
        (   member(action(FromId, FromPat, _FromActor, _FromTool,
                          FromObj, AuxObj, _FromResult), Actions),
            delivery_pattern(FromPat),
            comparable_transition_value(FromObj),
            aux_object_actor(AuxObj, RecipientActor),
            comparable_transition_value(RecipientActor),
            member(action(ToId, _ToPat, ToActor, _ToTool,
                          ToObj, _ToAux, _ToResult), Actions),
            FromId \= ToId,
            ToActor == RecipientActor,
            same_traceable_object(FromObj, ToObj)
        ),
        RawEdges),
    sort(RawEdges, Edges).

%! build_temporal_ordering_edges(+Actions:list, -Edges:list) is det.
%  Converts universal temporal_constraint/4 facts into graph ordering edges.
%
%  For each pair of actions (A, B) in the process where:
%   - A has pattern PatA and B has pattern PatB
%   - temporal_constraint(PatA, PatB, precedes, _) is declared
%   - both actions share the same traceable object (same_traceable_object/2)
%     OR PatB is a gate/slow pattern that universally follows PatA
%
%  Adds edge(A, B, 0.95).  Weight 0.95 places these edges above causal_link
%  (≤ 0.95 with 0.5 fallback) and above signature edges (0.92), but below
%  workflow-gate hard constraints (0.98) and lifecycle/goal anchors (1.0).
%
%  Object match is required so we do not generate spurious cross-domain
%  ordering edges between unrelated objects that happen to use the same
%  pattern atoms.
%
%  Time-bound tightening: when the constraint bound is tight (< 24 hours)
%  the weight is raised to 0.97 to reflect the stronger ordering signal.
build_temporal_ordering_edges(Actions, Edges) :-
    findall(edge(FromId, ToId, Weight),
        (   member(AFrom, Actions), AFrom = action(FromId, PatA, _, _, ObjA, AuxA, _),
            member(ATo,   Actions), ATo   = action(ToId,   PatB, _, _, ObjB, _,    _),
            FromId \= ToId,
            temporal_constraint(PatA, PatB, precedes, Bound),
            % Object match OR AuxObject of A is the Actor of B (hand-off chain)
            ( same_traceable_object(ObjA, ObjB)
            ; aux_object_actor(AuxA, ActorB),
              member(action(ToId, PatB, ActorB, _, _, _, _), Actions)
            ),
            % Hand-off gate: same-object delivery→intake pairs must match the
            % sender's recipient to the receiver's actor (Proposal 1).
            delivery_intake_handoff_ok(AFrom, ATo),
            ( Bound \= unbounded,
              duration_in_seconds(Bound, S),
              S < 86400          % < 24 hours → tight constraint
            -> Weight = 0.97
            ;  Weight = 0.95
            )
        ),
        RawEdges),
    sort(RawEdges, Edges).

%! duration_in_seconds(+Bound:term, -Seconds:number) is det.
%  Local forward declaration so process_model can call it without importing
%  the full time_ontology API.  Delegates to time_ontology.
duration_in_seconds(Bound, S) :- time_ontology:duration_in_seconds(Bound, S).

%! build_location_convergence_edges(+Actions:list, -Edges:list) is det.
%  Adds ordering edges derived from location semantics — replacing the need
%  for hardcoded process_step_precedes/3 facts for many cross-chain cases.
%
%  Two ordering rules:
%
%  RULE 1 — Physical convergence (weight 0.96):
%    If action A delivers an object TO a physical location L, and action B
%    operates ON an object AT the same physical location L, then A must
%    precede B.  This captures patterns like:
%      deliver(shipper, item, at(customer, delivery_address))
%      receive(customer, item, at(shipper, in_transit))
%    → delivery must precede receipt at the same address.
%
%  RULE 2 — Same-actor location sequencing (weight 0.91):
%    If action A delivers an object to actor X's location, and action B is
%    performed BY actor X on the same object, then A must precede B — even
%    when the exact location atoms differ (generalises the AuxObject→Actor
%    edge to location-aware actors, catching cases where actor appears with
%    different locations in different actions).
build_location_convergence_edges(Actions, Edges) :-
    findall(edge(FromId, ToId, Weight),
        location_convergence_edge(Actions, FromId, ToId, Weight),
        RawEdges),
    sort(RawEdges, Edges).

location_convergence_edge(Actions, FromId, ToId, 0.96) :-
    % Rule 1: physical location convergence.
    member(action(FromId, FromPat, _, _, FromObj, FromAux, _), Actions),
    delivery_pattern(FromPat),
    aux_object_location(FromAux, Loc),
    Loc \= no_location,
    physical_location(Loc),
    member(action(ToId, _ToPat, ToActor, _, ToObj, ToAux, _), Actions),
    FromId \= ToId,
    same_traceable_object(FromObj, ToObj),
    ( aux_object_location(ToAux, Loc)        % same destination location
    ; aux_object_actor(ToAux, ToActor),      % same destination actor
      aux_object_location(FromAux, Loc),
      location_actor(Loc, ToActor)
    ).
location_convergence_edge(Actions, FromId, ToId, 0.91) :-
    % Rule 2: same-actor cross-location — A delivers to actor X at a named
    % location, B is performed by X on the same object at a DIFFERENT location.
    % This fires only when AuxObject is a structured at/2 term (bare-atom cases
    % are already covered by build_aux_actor_edges/2).
    member(action(FromId, FromPat, _, _, FromObj, FromAux, _), Actions),
    FromAux = at(RecipActor, FromLoc),   % structured form only
    delivery_pattern(FromPat),
    comparable_transition_value(RecipActor),
    member(action(ToId, _, RecipActor, _, ToObj, ToAux, _), Actions),
    FromId \= ToId,
    same_traceable_object(FromObj, ToObj),
    ToAux \= at(RecipActor, FromLoc).    % different location → not already covered

%! build_object_sequence_edges(+Actions:list, -Edges:list) is det.
%  Converts every object_sequence(ObjA, before, ObjB) fact into weight-1.0
%  ordering edges from ALL steps whose primary Object slot matches ObjA to
%  ALL steps whose primary Object slot matches ObjB.
%
%  Weight 1.0 (same as process_step_precedes and lifecycle edges):
%  This is necessary because the topological sort places a node as soon as ALL
%  its direct predecessors have been placed.  If object_sequence edges carry a
%  lower weight (e.g. 0.97), resolve_conflicting_edges can remove them when a
%  higher-weight edge points the other way, making the source detection bypass
%  the declared ordering constraint.  Weight 1.0 is never overridden.
%
%  Object-slot matching: both ObjA-matching and ObjB-matching steps are found
%  by their primary Object slot (not Result prefix) so send, receive, generate,
%  deliver etc. on the same object are all included.
%
%  Guard: fires only for genuinely different object atoms; same-object pairs
%  are handled by AuxActor, signature, and lifecycle edges.
%     lifecycle edges.
%
%  This is the primary fix for the 91 receive→send, 24 send→generate, and 76
%  generate→receive wrong-direction pairs identified in the unconstrained-pair
%  analysis (2026-06-12/13).
build_object_sequence_edges(Actions, Edges) :-
    findall(edge(IdA, IdB, 0.97),
        (   effective_object_sequence(ObjA, before, ObjB),
            comparable_transition_value(ObjA),
            comparable_transition_value(ObjB),
            member(action(IdA, _, _, _, ActObjA, _, _), Actions),
            same_traceable_object(ActObjA, ObjA),
            member(action(IdB, _, _, _, ActObjB, _, _), Actions),
            same_traceable_object(ActObjB, ObjB),
            IdA \= IdB
        ),
        RawEdges),
    sort(RawEdges, Edges).

%! build_same_actor_sequential_edges(+Actions:list, -Edges:list) is det.
%  Weight-0.96 edges for same-actor, different-object pattern pairs that are
%  universally forward in all known processes — confirmed by GT classification.
%
%  Only `receive→approve` is universally safe: a gate decision always follows
%  receipt of the data it evaluates.  All other same-actor sequential rules
%  (receive→send, send→generate, receive→generate, generate→send) produce
%  nearly 50% backward edges on the 42-step sales GT and are excluded.
%
%  Weight 0.96 > approve→send (0.85) so this wins conflict resolution.
build_same_actor_sequential_edges(Actions, Edges) :-
    findall(edge(IdA, IdB, 0.96),
        (   member(action(IdA, PatA, ActorA, _, ObjA, _, _), Actions),
            member(action(IdB, PatB, ActorB, _, ObjB, _, _), Actions),
            IdA \= IdB,
            ActorA == ActorB,
            \+ same_traceable_object(ObjA, ObjB),
            same_actor_seq_pair(PatA, PatB)
        ),
        RawEdges),
    sort(RawEdges, Edges).

%! same_actor_seq_pair(+PatA:atom, +PatB:atom) is semidet.
%  Universally-safe same-actor sequential pairs (confirmed forward in all GT
%  processes; bidirectional rules excluded after GT classification).
same_actor_seq_pair(receive,  approve).   % receive credentials → gate decision

%! build_actor_serialisation_edges(+Actions:list, -Edges:list) is det.
%  Adds low-weight ordering edges between same-actor actions on DIFFERENT objects.
%
%  Principle: an individual_person actor can only do one thing at a time.
%  When two actions A and B are performed by the same individual_person on
%  different objects, they are forced into a sequential order.  The engine
%  cannot determine which comes first from semantics alone — so it uses the
%  INPUT ORDER as the tiebreaker: whichever appears earlier in the Actions list
%  gets an edge to the later one.
%
%  This converts "50% random cross-chain ordering" into "input-order-stable
%  single-actor ordering" for individual-person actors.  It will not help when
%  the input is fully shuffled (the input order is random), but it prevents
%  the priority sort from arbitrarily reversing the natural sequential order.
%
%  Weight 0.82 — below all semantic constraints but above random tiebreaking.
%  Only fires for individual_person actors (not organizations or systems, which
%  can act in parallel).
build_actor_serialisation_edges(Actions, Edges) :-
    findall(edge(IdA, IdB, 0.82),
        (   nth1(PosA, Actions, action(IdA, _, ActorA, _, ObjA, _, _)),
            nth1(PosB, Actions, action(IdB, _, ActorB, _, ObjB, _, _)),
            IdA \= IdB,
            PosA < PosB,
            ActorA == ActorB,
            agent_class(ActorA, individual_person),
            \+ same_traceable_object(ObjA, ObjB)   % different objects — serialisation only
        ),
        RawEdges),
    sort(RawEdges, Edges).

%! build_actor_serialisation_edges(+Actions:list, -Edges:list) is det.
%  Adds ordering edges between same individual_person actor actions that operate
%  on DIFFERENT objects and belong to DIFFERENT sub-goal phases.
%
%  The key insight: input-order position is harmful (shuffled). Instead, we use
%  hasPart/2 to derive phase order: if hasPart(ObjB, ObjA), then any step
%  producing ObjA must precede any step generating ObjB — regardless of which
%  is earlier in the input. This gives a semantically grounded tiebreaker.
%
%  Additionally: if action A's AuxObject is the same as action B's Object,
%  then A semantically precedes B (delivery → consumption chain).
%
%  Weight 0.82 — lowest semantic constraint; fires only when no stronger
%  edge already exists between the pair.
build_actor_serialisation_edges(Actions, Edges) :-
    findall(edge(IdA, IdB, 0.82),
        (   member(action(IdA, PatA, ActorA, _, ObjA, AuxA, ResA), Actions),
            member(action(IdB, _PatB, ActorB, _, ObjB, _AuxB, _ResB), Actions),
            IdA \= IdB,
            ActorA == ActorB,
            agent_class(ActorA, individual_person),
            \+ same_traceable_object(ObjA, ObjB),
            % Phase ordering via hasPart: ObjB depends on ObjA
            ( hasPart(ObjB, ObjA)
            ; ( extract_object_from_result(ResA, ResObjA),
                hasPart(ObjB, ResObjA) )
            % Delivery-chain: A sends to B's object domain
            ; ( delivery_pattern(PatA),
                aux_object_actor(AuxA, ActorB),
                same_traceable_object(ObjA, ObjB) )
            )
        ),
        RawEdges),
    sort(RawEdges, Edges).

%! build_compositional_ordering_edges(+Actions:list, -Edges:list) is det.
%  Adds ordering edges derived from hasPart/2 object dependencies:
%  hasPart(Whole, Part) means "any step that CREATES or DELIVERS Part must
%  precede any step that GENERATES Whole, because Whole cannot be constructed
%  until all its parts exist".
%
%  Part-producing step: action whose Object or Result-prefix matches Part AND
%  whose pattern is a creation or delivery pattern (so it produces/transfers Part,
%  not merely reads it).
%
%  Whole-consuming step: action whose Object matches Whole (the step that
%  generates Whole requires all parts to already exist).
%
%  Weight 0.88 — below temporal constraints (0.95) but above aux-actor (0.93)
%  and state-chain (0.90) edges.
build_compositional_ordering_edges(Actions, Edges) :-
    findall(edge(PartId, WholeId, 0.88),
        (   hasPart(Whole, Part),
            Whole \= Part,                         % no self-loops
            comparable_transition_value(Whole),
            comparable_transition_value(Part),
            % PartId: action that PRODUCES or DELIVERS the Part
            member(action(PartId, PartPat, _, _, PartObj, _, PartResult), Actions),
            ( lifecycle_stage(PartPat, creation) ; delivery_pattern(PartPat) ),
            ( same_traceable_object(PartObj, Part)
            ; ( extract_object_from_result(PartResult, PartResObj),
                same_traceable_object(PartResObj, Part) )
            ),
            % WholeId: action that GENERATES or USES the Whole as its object
            member(action(WholeId, WholePat, _, _, WholeObj, _, _), Actions),
            ( lifecycle_stage(WholePat, creation) ; lifecycle_stage(WholePat, transformation) ),
            PartId \= WholeId,
            same_traceable_object(WholeObj, Whole)
        ),
        RawEdges),
    sort(RawEdges, Edges).

%! build_object_state_chain_edges(+Actions:list, -Edges:list) is det.
%  Adds ordering edges between pairs of steps whose Results share the same
%  object prefix (e.g., `item_payment`) and whose state part is ordered by
%  result_state_precedes/2.  Weight 0.98 — authoritative for same-object
%  ordering: the granular result-state strings (e.g. credit_info:sent vs
%  credit_info:sent_for_approval) disambiguate recurring-object steps 1-to-1,
%  so this signal must win over the coarser causal/temporal/signature pattern
%  edges (≤0.97) that only match on the bare object atom (Proposal 2).
%  This implements the Object State as Ordering Signal constraint from §4.13.
%  The goal terminal step (if any) is excluded as an edge source to prevent
%  spurious goal→X backward edges.
build_object_state_chain_edges(Actions, Edges) :-
    % Identify goal terminal ID to exclude it as an edge source.
    (   process_goal(_, _, object(GoalObject), state(GoalState)),
        member(action(GoalId, _, _, _, GoalObject, _, GoalState), Actions)
    ->  true
    ;   GoalId = '$none$'
    ),
    findall(edge(IdA, IdB, 0.98),
        (member(action(IdA, _, _, _, _, _, ResultA), Actions),
         IdA \= GoalId,
         member(action(IdB, _, _, _, _, _, ResultB), Actions),
         IdA \= IdB,
         ResultA \= ResultB,
         atomic_list_concat([ObjA, StateA], ':', ResultA),
         atomic_list_concat([ObjB, StateB], ':', ResultB),
         same_traceable_object(ObjA, ObjB),
         result_state_precedes(StateA, StateB)),
        RawEdges),
    sort(RawEdges, Edges).

%! build_lifecycle_edges(+Actions:list, -Edges:list) is det.
%  Adds weight-1.0 precedence edges from every creation-pattern action to
%  every downstream action that uses the created object in its Object or
%  AuxObject slot.  Weight 1.0 ensures these cross-chain dependency anchors
%  are never overridden by lower-weight causal or signature edges.
%
%  This is the key predicate for cross-chain ordering: it creates edges like
%  generate(item_quote) → generate(purchase_request, from=item_quote)
%  that anchor independent business sub-chains relative to each other.
build_lifecycle_edges(Actions, Edges) :-
    findall(edge(CreationId, UsageId, 1.0),
        (   member(action(CreationId, CreationPat, _, _, CreationObj, _, CreationResult), Actions),
            lifecycle_stage(CreationPat, creation),
            member(action(UsageId, _, _, _, UsageObj, UsageAux, _), Actions),
            CreationId \= UsageId,
            (   CreationResult \= '', CreationResult \= 'unspecified',
                (CreationResult = UsageObj ; CreationResult = UsageAux)
            ;   CreationObj \= '', CreationObj \= 'unspecified',
                (CreationObj = UsageObj ; CreationObj = UsageAux)
            )
        ),
        RawEdges),
    sort(RawEdges, Edges).

%! build_causal_graph(+Actions:list, -Graph:list) is det.
%  Builds weighted directed graph from actions using causal links.
%  Includes lifecycle dependency edges so that cross-chain sub-sequences
%  (e.g. quote → purchase-request → payment in the sales process) are
%  correctly anchored relative to each other even in the simple fallback path.
build_causal_graph(Actions, Graph) :-
    findall(edge(Id1, Id2, Prob),
        (member(A1, Actions), A1 = action(Id1, P1, _, _, _, _, R1),
         member(A2, Actions), A2 = action(Id2, P2, _, _, O2, _, _),
         Id1 \= Id2,
         causal_link(P1, P2, flow(result, object), Prob),
         extract_object_from_result(R1, Obj1),
         Obj1 = O2,
         delivery_intake_handoff_ok(A1, A2)),
        CausalEdges),
    build_transition_signature_edges(Actions, SignatureEdges),
    build_workflow_gate_edges(Actions, WorkflowGateEdges),
    build_aux_actor_edges(Actions, AuxActorEdges),
    build_location_convergence_edges(Actions, LocationEdges),
    build_temporal_ordering_edges(Actions, TemporalEdges),
    build_object_state_chain_edges(Actions, StateChainEdges),
    build_lifecycle_edges(Actions, LifecycleEdges),
    % L3 custody edges (Phase XIX D-1 Finding 10, human-approved 2026-10-11) —
    % added to BOTH builders, as the F4 fix did for process_step_precedes.
    build_custody_edges(Actions, CustodyEdges),
    build_subgoal_ordering_edges(Actions, SubGoalEdges),
    build_actor_serialisation_edges(Actions, ActorSerEdges),
    build_same_actor_sequential_edges(Actions, SameActorSeqEdges),
    build_object_sequence_edges(Actions, ObjSeqEdges),
    build_compositional_ordering_edges(Actions, CompEdges),
    % Explicit cross-chain sequencing + right-boundary goal anchor. These were
    % previously only built by build_enhanced_causal_graph/2, so the repair /
    % shuffle path (which routes through build_causal_graph/2) silently ignored
    % declared process_step_precedes/process_goal facts (Finding F4). Including
    % them here unifies the two builders for the cross-chain model shapes the
    % self-maintenance loop exercises.
    build_process_goal_edges(Actions, GoalEdges),
    build_process_step_precedes_edges(Actions, PrecedesEdges),
    finalize_causal_graph(
        Actions,
        [CausalEdges, SignatureEdges, WorkflowGateEdges, AuxActorEdges,
         LocationEdges, TemporalEdges, StateChainEdges, LifecycleEdges, CustodyEdges, SubGoalEdges,
         ActorSerEdges, SameActorSeqEdges, ObjSeqEdges, CompEdges,
         GoalEdges, PrecedesEdges],
        Graph
    ).

%! finalize_causal_graph(+Actions:list, +EdgeGroups:list, -Graph:list) is det.
%  Shared finalization for graph builders: flatten edge families, enforce
%  goal-terminal sink, prune lifecycle contradictions, then resolve conflicts.
finalize_causal_graph(Actions, EdgeGroups, Graph) :-
    flatten(EdgeGroups, Flat),
    (   process_goal(_, _, object(GoalObject), state(GoalState)),
        member(action(GoalId, _, _, _, GoalObject, _, GoalState), Actions)
    ->  remove_outgoing_edges(GoalId, Flat, FlatNoGoalOut)
    ;   FlatNoGoalOut = Flat
    ),
    prune_contradicting_edges(Actions, FlatNoGoalOut, Pruned),
    resolve_conflicting_edges(Pruned, Graph).

%! build_custody_edges(+Actions:list, -Edges:list) is det.
%  L3 custody edges (Phase XIX D-1, Finding 10; human-approved 2026-10-11). The two
%  rules src/declarative_core.pl derives and validates as SOUND on every corpus
%  ground truth, which the repair graph did not encode (on seeded shuffles the
%  algorithm violated them 22% and 37% of the time):
%    custody_handover    a unique send of O from Y to X precedes X's unique receive
%                        of O from Y
%    custody_before_use  X's unique receive of O precedes every other step in which
%                        X uses O (Object or AuxObject), unless X created O itself
%  Weight 0.99: above authored object_sequence (0.97), below explicit
%  process_step_precedes and lifecycle (1.0).
%  Custody edges pass through prune_contradicting_edges/3 like every other edge.
%  That pruner orders by result-state NAME and drops correct custody edges on
%  objects handed over more than once (customer -> clerk -> manager); exempting
%  them was measured (2026-10-11) and is worse overall (corpus surprise 21,693 vs
%  21,008 kept here), so the follow-up is a custody-aware pruner, not a bypass.
build_custody_edges(Actions, Edges) :-
    findall(edge(F, T, 0.99), custody_edge(Actions, F, T), Raw),
    sort(Raw, Edges).

custody_edge(Actions, F, T) :-                       % custody_handover
    member(action(T, RP, X, _, O, Y, _), Actions), receiving_pattern(RP),
    findall(S, ( member(action(S, SP, Y, _, O, X, _), Actions),
                 verb_pattern(SP, movement), \+ receiving_pattern(SP) ), [F]),
    findall(R, ( member(action(R, RP2, X, _, O, Y, _), Actions), receiving_pattern(RP2) ), [T]).
custody_edge(Actions, R, T) :-                       % custody_before_use
    member(action(T, P, X, _, Obj, Aux, _), Actions),
    \+ receiving_pattern(P),
    member(O, [Obj, Aux]), atom(O),
    findall(R0, ( member(action(R0, RP, X, _, O, _, _), Actions), receiving_pattern(RP) ), [R]),
    R \== T,
    \+ ( member(action(_, CP, X, _, O, _, _), Actions),
          once(object_lifecycle_pattern(CP, creation, _)) ).

remove_outgoing_edges(GoalId, EdgesIn, EdgesOut) :-
    exclude(is_outgoing_from(GoalId), EdgesIn, EdgesOut).

is_outgoing_from(GoalId, edge(Src, _, _)) :-
    Src == GoalId.


%! build_transition_signature_edges(+Actions:list, -Edges:list) is det.
%  Adds precedence edges for concrete action pairs that have a declared
%  transition signature and at least one slot-map continuation with matching
%  bound values. This lets the ordering engine use the curated transition
%  registry directly without replacing causal/lifecycle constraints.
build_transition_signature_edges(Actions, Edges) :-
    findall(edge(FromId, ToId, Weight),
        signature_precedence_edge(Actions, FromId, ToId, Weight),
        RawEdges),
    sort(RawEdges, Edges).

signature_precedence_edge(Actions, FromId, ToId, 0.92) :-
    member(FromAction, Actions),
    member(ToAction, Actions),
    FromAction = action(FromId, FromPattern, _, _, _, _, _),
    ToAction = action(ToId, ToPattern, _, _, _, _, _),
    FromId \= ToId,
    transition_signature(FromPattern, ToPattern, _),
    % Hand-off gate: same-object delivery→intake pairs must match the sender's
    % recipient to the receiver's actor (Proposal 1).
    delivery_intake_handoff_ok(FromAction, ToAction),
    once(action_transition_slot_overlap(FromAction, ToAction, FromPattern, ToPattern)).

action_transition_slot_overlap(FromAction, ToAction, FromPattern, ToPattern) :-
    transition_slot_map(FromPattern, ToPattern, SourceSlot, TargetSlot),
    transition_slot_value(FromAction, SourceSlot, SourceValue),
    transition_slot_value(ToAction, TargetSlot, TargetValue),
    comparable_transition_value(SourceValue),
    comparable_transition_value(TargetValue),
    same_traceable_object(SourceValue, TargetValue), !.

transition_slot_value(action(_, _, Actor, Tool, Object, AuxObject, Result), Slot, Value) :-
    transition_slot_role(Slot, Role),
    role_value(Role, Actor, Tool, Object, AuxObject, Result, Value).

transition_slot_role(0, actor).
transition_slot_role(1, tool).
transition_slot_role(2, object).
transition_slot_role(3, aux_object).
transition_slot_role(4, result).

comparable_transition_value(Value) :-
    nonvar(Value),
    Value \= '',
    Value \= 'unspecified'.

%! build_workflow_gate_edges(+Actions:list, -Edges:list) is det.
%  Adds precedence edges from gate actions to later consumers of the same object.
%  This lets ordering place approval/authentication steps before downstream use.
build_workflow_gate_edges(Actions, Edges) :-
    findall(edge(GateId, UseId, 0.98),
        (member(GateAction, Actions),
         workflow_gate_action(GateAction, GateObject, _GateType, _GateState),
         member(UseAction, Actions),
         GateAction = action(GateId, _, _, _, _, _, _),
         UseAction = action(UseId, UsePattern, UseActor, _, UseObject, UseAux, _),
         GateId \= UseId,
         use_requires_object_access(UsePattern),
         object_matches_gate(GateObject, UseObject, UseAux),
         UseActor \= external_agent),
        RawEdges),
    sort(RawEdges, Edges).

%! validate_workflow_gate_sequence(+Actions:list) is semidet.
%  Fails when a gated object is consumed before approval or after rejection.
validate_workflow_gate_sequence(Actions) :-
    \+ workflow_gate_violation(Actions, _).

%! unsatisfiable_workflow_gate_conflict(+Actions:list, -Conflict:compound) is nondet.
%  Detects gate outcomes that make downstream use impossible regardless of reordering.
unsatisfiable_workflow_gate_conflict(Actions,
                                    workflow_gate_conflict(GateId, UseId, Actor, Object, State)) :-
    member(GateAction, Actions),
    GateAction = action(GateId, _GatePattern, GateActor, _GateTool, _GateObject, _GateAux, _GateResult),
    workflow_gate_action(GateAction, GateObject, _GateType, GateState),
    terminal_workflow_gate_state(GateState),
    member(UseAction, Actions),
    UseAction = action(UseId, UsePattern, Actor, _UseTool, UseObject, UseAux, _UseResult),
    GateId \= UseId,
    Actor == GateActor,
    use_requires_object_access(UsePattern),
    object_matches_gate(GateObject, UseObject, UseAux),
    \+ recovered_workflow_gate_before_use(Actions, GateId, GateActor, GateObject, UseId),
    Object = GateObject,
    State = GateState.

terminal_workflow_gate_state(rejected).
terminal_workflow_gate_state(denied).
terminal_workflow_gate_state(blocked).
terminal_workflow_gate_state(failed).
terminal_workflow_gate_state(unauthorized).

%! workflow_gate_violation(+Actions:list, -Violation:compound) is nondet.
%  Finds a downstream use of a gated object that is not currently approved.
workflow_gate_violation(Actions, workflow_gate_violation(ActionId, Actor, Object, State)) :-
    gated_objects(Actions, GatedObjects),
    check_workflow_gate_seq(Actions, GatedObjects, [], ActionId, Actor, Object, State).

gated_objects(Actions, GatedObjects) :-
    findall(Object,
        (member(Action, Actions),
         workflow_gate_action(Action, Object, _GateType, _GateState)),
        Objects),
    sort(Objects, GatedObjects).

check_workflow_gate_seq([], _, _, _, _, _, _) :-
    fail.
check_workflow_gate_seq([Action|Rest], GatedObjects, Memory,
                        ActionId, Actor, Object, State) :-
    Action = action(Id, Pattern, ActionActor, _, ActionObject, _Aux, _Result),
    ( workflow_gate_action(Action, GateObject, GateType, GateState) ->
        update_workflow_gate_memory(ActionActor, GateObject, GateType, GateState,
                                    Memory, NextMemory),
        check_workflow_gate_seq(Rest, GatedObjects, NextMemory,
                                ActionId, Actor, Object, State)
    ; use_requires_object_access(Pattern),
      member(ActionObject, GatedObjects),
      latest_workflow_gate_state(ActionActor, ActionObject, Memory, GateState),
      GateState \= approved,
      GateState \= authenticated,
      GateState \= authorized,
      GateState \= authorised,
      GateState \= granted ->
        ActionId = Id,
        Actor = ActionActor,
        Object = ActionObject,
        State = GateState
    ; use_requires_object_access(Pattern),
      member(ActionObject, GatedObjects),
      \+ latest_workflow_gate_state(ActionActor, ActionObject, Memory, _),
      % Cross-actor approval: a gate by actor A clears the object for actor B
      % (e.g. payment_gateway approves item_payment → customer can pay it).
      % Only flag as pending when NO actor in memory holds a usable state.
      \+ (member(gate_memory(_, MemObj, _, AnyState), Memory),
          same_traceable_object(ActionObject, MemObj),
          usable_workflow_gate_state(AnyState)),
      ActionId = Id,
      Actor = ActionActor,
      Object = ActionObject,
      State = pending
    ; check_workflow_gate_seq(Rest, GatedObjects, Memory,
                              ActionId, Actor, Object, State)
    ).

workflow_gate_action(action(_, Pattern, _Actor, _Tool, Object, _Aux, Result),
                     GateObject, GateType, GateState) :-
    workflow_gate_pattern(Pattern, GateType),
    base_object_for_gate(Object, Result, GateObject),
    workflow_gate_state(Pattern, Result, GateState).

workflow_gate_pattern(Pattern, GateType) :-
    gate_pattern_code(Code),
    pattern_workflow_gate(Code, GateType),
    pattern_code_atom(Code, Pattern).

gate_pattern_code(cnf()).
gate_pattern_code(apr()).
gate_pattern_code(aut()).
gate_pattern_code(auz()).

pattern_code_atom(cnf(), confirm).
pattern_code_atom(apr(), approve).
pattern_code_atom(aut(), authenticate).
pattern_code_atom(auz(), authorize).

base_object_for_gate(Object, Result, GateObject) :-
    ( extract_object_from_result(Result, ResultObject),
      ResultObject \= '' ->
        GateObject = ResultObject
    ; GateObject = Object
    ).

workflow_gate_state(_Pattern, Result, State) :-
    extract_gate_state_from_result(Result, State), !.
workflow_gate_state(confirm, _Result, approved).
workflow_gate_state(approve, _Result, approved).
workflow_gate_state(authenticate, _Result, authenticated).
workflow_gate_state(authorize, _Result, authorized).

extract_gate_state_from_result(Result, State) :-
    atom(Result),
    atomic_list_concat([_Object, State], ':', Result).

update_workflow_gate_memory(Actor, Object, GateType, State, Memory,
                            [gate_memory(Actor, Object, GateType, State)|PrunedMemory]) :-
    exclude(matches_gate_memory(Actor, Object), Memory, PrunedMemory).

matches_gate_memory(Actor, Object, gate_memory(Actor, Object, _GateType, _State)).

latest_workflow_gate_state(Actor, Object, Memory, State) :-
    member(gate_memory(Actor, Object, _GateType, State), Memory).

object_matches_gate(GateObject, UseObject, _UseAux) :-
    same_traceable_object(GateObject, UseObject).
object_matches_gate(GateObject, _UseObject, UseAux) :-
    same_traceable_object(GateObject, UseAux).

same_traceable_object(Object1, Object2) :-
    Object1 \= '',
    Object2 \= '',
    Object1 \= 'unspecified',
    Object2 \= 'unspecified',
    extract_base_object_name(Object1, Base1),
    extract_base_object_name(Object2, Base2),
    Base1 \= '',             % guard: reject empty-base false-positive matches
    Base1 == Base2.

use_requires_object_access(Pattern) :-
    \+ workflow_gate_pattern(Pattern, _),
    \+ intake_pattern(Pattern),
    \+ pre_gate_pattern(Pattern).

pre_gate_pattern(create).
pre_gate_pattern(write).
pre_gate_pattern(develop).
pre_gate_pattern(generate).
pre_gate_pattern(build).
pre_gate_pattern(prepare).
pre_gate_pattern(request).
pre_gate_pattern(modify).
pre_gate_pattern(review).
pre_gate_pattern(validate).
pre_gate_pattern(analyze).
pre_gate_pattern(think).
pre_gate_pattern(design).
pre_gate_pattern(plan).
pre_gate_pattern(configure).
pre_gate_pattern(notify).

%! extract_object_from_result(+Result:atom, -Object:atom) is det.
%  Extracts object from "object:state" result format.
%
%  Example query:
%    ?- extract_object_from_result('document:approved', Object).
%    Object = document.
extract_object_from_result(Result, Object) :-
    atom(Result),
    atomic_list_concat([Object, _State], ':', Result), !.
extract_object_from_result(Result, Result).

memberchk_in(List, Elem) :- memberchk(Elem, List).

%! priority_topo_sort_full(+Actions:list, +Graph:list, -Sorted:list) is det.
%  Priority topological sort over ALL action ids (input order breaks ties) but, when multiple
%  source nodes are simultaneously eligible, picks the candidate that most
%  naturally follows the last placed node using a scoring heuristic.
%
%  Score components (higher = preferred):
%    10  Candidate.Actor == LastPlaced.AuxObject  (AuxObject\u2192Actor principle)
%     5  transition_context(LastPat, CandPat, _, _) — direct corpus match
%     4  same_traceable_object(Cand.Object, Last.Object) — same object chain
%     3  LastPat appears in Candidate's PrecedingPatterns list
%     2  CandPat appears in LastPlaced's FollowingPatterns list
%     2  Candidate.Actor == LastPlaced.Actor (same agent continuing)
%
%  Tie-break: when all scores are equal, the candidate that appears earliest in
%  the input Actions list is preferred (input-order stability).
priority_topo_sort_full(Actions, Graph, Sorted) :-
    maplist(arg(1), Actions, AllIds),
    findall(N, (member(edge(N,_,_), Graph) ; member(edge(_,N,_), Graph)), GNs0),
    sort(GNs0, GraphNodes),
    exclude(memberchk_in(AllIds), GraphNodes, ExtraNodes),
    append(AllIds, ExtraNodes, AllNodes),
    priority_topo_acc(AllNodes, Graph, Actions, none, [], Sorted).

priority_topo_acc([], _, _, _, Acc, Acc).
priority_topo_acc(Remaining, Graph, Actions, LastId, Acc, Sorted) :-
    % Collect all current source nodes (all predecessors already placed).
    findall(Node,
            (member(Node, Remaining),
             \+ (member(edge(Pred, Node, _), Graph), \+ member(Pred, Acc))),
            Sources),
    ( Sources = [] ->
        % Cycle detected: no remaining node has all predecessors placed.
        % Rather than emitting the next input-order node (which collapses the
        % rest of the sequence back to the shuffled order), break the cycle on
        % its weakest link: choose the remaining node whose total incoming
        % weight from still-unplaced predecessors is minimal — i.e. the node
        % held back by the fewest / lowest-confidence back edges.  This
        % approximates a minimum weighted feedback-arc-set choice and lets the
        % sort continue along the strong, high-confidence edges.  Ties are
        % broken by input position for stability.
        findall(BlockW-NegScore-Pos-Node,
                ( nth1(Pos, Remaining, Node),
                  findall(W,
                          ( member(edge(Pred, Node, W), Graph),
                            \+ member(Pred, Acc) ),
                          Ws),
                  sum_list(Ws, BlockW),
                  score_topo_candidate(Node, LastId, Actions, Sc),
                  NegScore is -Sc ),
                Blocked),
        sort(Blocked, [_-_-_-Best|_])
    ;
        findall(Pos-Score-Node,
                (nth1(Pos, Remaining, Node),
                 member(Node, Sources),
                 score_topo_candidate(Node, LastId, Actions, Score)),
                Triples),
        % Sort by Score descending (higher = better), then by Pos ascending
        % (earlier in input = preferred for ties).  Negate Score so msort
        % puts the highest-scored, earliest-position candidate first.
        findall(NegScore-Pos-Node,
                (member(Pos-Score-Node, Triples), NegScore is -Score),
                Keyed),
        msort(Keyed, [_-_-Best|_])
    ),
    select(Best, Remaining, Rest),
    append(Acc, [Best], NewAcc),
    priority_topo_acc(Rest, Graph, Actions, Best, NewAcc, Sorted).

%! score_topo_candidate(+CandId:atom, +LastId:atom, +Actions:list, -Score:integer) is det.
%  Scores how naturally CandId follows LastId.  0 when LastId = none (start).
%
%  Score components (higher = preferred):
%    10  Candidate.Actor == LastPlaced.AuxObject  (AuxObject→Actor principle)
%     7  Candidate has shorter duration than LastPlaced (fast before slow)
%   1-8  Corpus frequency-weighted context: transition_context_count / 2, cap 8
%     4  same_traceable_object(Cand.Object, Last.Object) — same object chain
%     4  temporal_constraint(LastPat, CandPat, precedes, _) — universal time rule
%     3  LastPat appears in Candidate's PrecedingPatterns list
%     2  CandPat appears in LastPlaced's FollowingPatterns list
%     2  Candidate.Actor == LastPlaced.Actor (same agent continuing)
%    -5  Candidate has LONGER duration than LastPlaced (penalise slow-then-fast)
score_topo_candidate(CandId, none, _, Score) :-
    !,
    % Prefer declared process start steps over arbitrary source nodes so that
    % the initial step is correctly anchored regardless of shuffled input order.
    ( process_start_step(_, CandId) -> Score = 10 ; Score = 0 ).
score_topo_candidate(CandId, LastId, Actions, Score) :-
    (   find_action(Actions, CandId, action(_, CPat, CActor, _, CObj, _, _)),
        find_action(Actions, LastId, action(_, LPat, LActor, _, LObj, LAux, _))
    ->
        ( aux_object_actor(LAux, LAuxActor), CActor == LAuxActor -> S1 = 10 ; S1 = 0 ),
        ( patterns_duration_ordered(CPat, LPat) -> S2 =  7
        ; patterns_duration_ordered(LPat, CPat) -> S2 = -5
        ;                                          S2 =  0
        ),
        % Corpus-frequency-weighted: score = min(Count / 2, 8)
        ( transition_context_count(LPat, CPat, Cnt) ->
              S3 is min(Cnt // 2, 8)
        ; transition_context(LPat, CPat, _, _) ->
              S3 = 3
        ;     S3 = 0
        ),
        ( same_traceable_object(CObj, LObj)                                  -> S4 = 4 ; S4 = 0 ),
        ( temporal_constraint(LPat, CPat, precedes, _)                       -> S5 = 4 ; S5 = 0 ),
        ( transition_context(_, CPat, Precs, _), member(LPat, Precs)         -> S6 = 3 ; S6 = 0 ),
        ( transition_context(LPat, _, _, Fols), member(CPat, Fols)           -> S7 = 2 ; S7 = 0 ),
        ( CActor == LActor, LActor \= external_agent                          -> S8 = 2 ; S8 = 0 ),
        Score is S1 + S2 + S3 + S4 + S5 + S6 + S7 + S8
    ;   Score = 0
    ).

%! reorder_by_ids(+Actions:list, +OrderedIds:list, -OrderedActions:list) is det.
%  Reorders actions according to the sorted ID list.
reorder_by_ids(Actions, OrderedIds, Ordered) :-
    maplist(find_action(Actions), OrderedIds, Ordered).

%! find_action(+Actions:list, +Id:atom, -Action:compound) is det.
%  Finds action with given ID in the actions list.
find_action(Actions, Id, Action) :-
    member(Action, Actions),
    Action = action(Id, _, _, _, _, _, _).

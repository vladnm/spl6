% process_model/knowledge_trace.pl — a section of the process_model module (included, not a module)
%
% The actor knowledge trace, with the knowledge-state and gap machinery
% (knowledge_gap_core.pl, included here).
% Loaded by `:- include` from src/kernel/process_model.pl; it shares that module's
% imports and declarations and cannot be loaded on its own.

% ============================================================================
% ACTOR KNOWLEDGE TRACE
%
% The central validity mechanism: for each actor, at each step, we maintain
% an explicit list of what the actor *knows* (holds, is aware of).  Every
% entry carries full provenance — who supplied the object and at what step.
%
% Data structures
% ---------------
%   knowledge(Object, source(StepId, Pattern, SourceActor))
%     Object      — the atom the actor knows
%     StepId      — the action that added this knowledge
%     Pattern     — the verb pattern that caused the transfer
%     SourceActor — the actor who previously held / created the object
%                   ('world' when the object is assumed from the outside)
%
%   actor_state(Step, Actor, KnownList)
%     Step      — the action Id BEFORE which this state is asserted
%     Actor     — actor atom
%     KnownList — list of knowledge/2 terms
%
%   step_trace(StepId, pre(ActorStates), post(ActorStates), gaps(Gaps))
%     Full record for one step: knowledge states before and after,
%     plus any detected knowledge gaps.
%
% API
% ---
%   build_knowledge_trace(+Actions, -Trace)
%     Returns list of step_trace/4 for every action in the input sequence.
%
%   verify_process_knowledge(+Actions, -AllGaps)
%     Flat list of access_gap/5 terms (same as detect_object_access_gaps)
%     but now enriched with source provenance from the trace.
%
%   print_knowledge_trace(+Trace)
%     Human-readable formatted trace for debugging and explainability.
% ============================================================================

%! cnl_physical_informational_reference(-Reference:compound) is det.
%  Canonical publication anchor for the physical vs informational local-context
%  distinction used by agent-memory snapshots.
cnl_physical_informational_reference(
    cnl_reference('AIFramework/CNL_Publication_Draft.md',
                  '4.9 Physical vs. Informational Local Contexts')).

% The core knowledge-state and gap machinery is extracted to a focused source
% unit to keep this file smaller and reduce coupling in the engine surface.
:- include('./knowledge_gap_core.pl').

%! build_agent_memory_trace(+Actions:list, -Trace:list) is det.
%  Builds a richer per-step trace for every agent in the process.
%  Each step records two explicit tables aligned with CNL draft section 4.9:
%    - knows: informational awareness / semantic availability
%    - has:   physical possession / material availability
%  The trace is intended for session observability and post-run Prolog dumps.
build_agent_memory_trace(Actions, Trace) :-
    build_object_context_index(Actions, ContextIndex),
    build_agent_memory_trace_acc(Actions, ContextIndex, [], [], Trace).

build_agent_memory_trace_acc([], _, _, _, []).
build_agent_memory_trace_acc([Action|Rest], ContextIndex, KnowledgeBefore, HasBefore,
                             [agent_memory_step(Id,
                                                action(Pattern, Actor, Object, AuxObject, Result),
                                                context(Kind, Basis, Reference),
                                                pre(PreSnapshots),
                                                post(PostSnapshots),
                                                gaps(Gaps))|Trace]) :-
    Action = action(Id, Pattern, Actor, _Tool, Object, AuxObject, Result),
    cnl_physical_informational_reference(Reference),
    snapshot_agent_memory(KnowledgeBefore, HasBefore, ContextIndex, PreSnapshots),
    apply_action_to_knowledge(Action, KnowledgeBefore, KnowledgeAfter, Gaps),
    apply_action_to_possession(Action, ContextIndex, HasBefore, HasAfter),
    action_memory_context(Action, HasBefore, HasAfter, ContextIndex, Kind, Basis),
    snapshot_agent_memory(KnowledgeAfter, HasAfter, ContextIndex, PostSnapshots),
    build_agent_memory_trace_acc(Rest, ContextIndex, KnowledgeAfter, HasAfter, Trace).

action_memory_context(action(_, Pattern, _Actor, _Tool, Object, _AuxObject, Result),
                      HasBefore, HasAfter, _ContextIndex, Kind, Basis) :-
    possession_state_delta(HasBefore, HasAfter, Delta),
    Delta \= [], !,
    preferred_context_object(Object, Result, ContextObject),
    Kind = physical,
    Basis = possession_delta(ContextObject, Pattern, Delta).
action_memory_context(action(_, Pattern, _Actor, _Tool, Object, _AuxObject, Result),
                      _HasBefore, _HasAfter, _ContextIndex, physical, Basis) :-
    ambiguous_material_pattern(Pattern),
    preferred_context_object(Object, Result, ContextObject),
    material_entity_context(ContextObject, MaterialBasis), !,
    Basis = explicit_material_handoff(ContextObject, Pattern, MaterialBasis).
action_memory_context(action(_, Pattern, _Actor, _Tool, Object, _AuxObject, Result),
                      _HasBefore, _HasAfter, ContextIndex, Kind, Basis) :-
    preferred_context_object(Object, Result, ContextObject),
    classify_context_from_process(ContextObject, Pattern, ContextIndex, Kind, DerivedBasis),
    Basis = knowledge_only_context(ContextObject, Pattern, DerivedBasis).

classify_context_from_process(Object, _Pattern, ContextIndex, Kind, Basis) :-
    object_context_kind(Object, ContextIndex, Kind, Basis), !.
classify_context_from_process(_Object, Pattern, _ContextIndex, Kind, Basis) :-
    ( strong_physical_context_pattern(Pattern) ->
        Kind = physical,
        Basis = strong_pattern_signal(Pattern)
    ; strong_informational_context_pattern(Pattern) ->
        Kind = informational,
        Basis = strong_pattern_signal(Pattern)
    ; Kind = informational,
      Basis = default_informational_due_to_cnl_4_9
    ).

preferred_context_object(Object, _Result, BaseObject) :-
    extract_base_object_name(Object, BaseObject),
    BaseObject \= '',
    BaseObject \= 'unspecified', !.
preferred_context_object(_Object, Result, BaseObject) :-
    extract_object_from_result(Result, ResultObject),
    extract_base_object_name(ResultObject, BaseObject),
    BaseObject \= '',
    BaseObject \= 'unspecified', !.
preferred_context_object(_, _, unspecified).

build_object_context_index(Actions, ContextIndex) :-
    findall(Object,
            ( member(Action, Actions),
              action_context_object(Action, Object)
            ),
            RawObjects),
    sort(RawObjects, Objects),
    findall(object_context(Object, Kind, Basis),
            ( member(Object, Objects),
              classify_object_from_process(Actions, Object, Kind, Basis)
            ),
            ContextIndex).

action_context_object(action(_, _Pattern, _Actor, _Tool, Object, _AuxObject, Result), ContextObject) :-
    preferred_context_object(Object, Result, ContextObject),
    ContextObject \= unspecified.

classify_object_from_process(_Actions, Object, Kind, Basis) :-
    resolved_entity_context(Object, Kind, DeclaredBasis), !,
    Basis = explicit_process_library_context(DeclaredBasis).
classify_object_from_process(Actions, Object, Kind, Basis) :-
    findall(Evidence,
            object_context_evidence(Actions, Object, Evidence),
            RawEvidence),
    sort(RawEvidence, Evidence),
    decide_object_context(Evidence, Kind, Basis).

object_context_evidence(Actions, Object, physical_step(Id, Pattern)) :-
    member(action(Id, Pattern, _Actor, _Tool, ActionObject, _AuxObject, Result), Actions),
    action_mentions_object(Object, ActionObject, Result),
    strong_physical_context_pattern(Pattern).
object_context_evidence(Actions, Object, informational_step(Id, Pattern)) :-
    member(action(Id, Pattern, _Actor, _Tool, ActionObject, _AuxObject, Result), Actions),
    action_mentions_object(Object, ActionObject, Result),
    strong_informational_context_pattern(Pattern).
object_context_evidence(Actions, Object, ambiguous_step(Id, Pattern)) :-
    member(action(Id, Pattern, _Actor, _Tool, ActionObject, _AuxObject, Result), Actions),
    action_mentions_object(Object, ActionObject, Result),
    ambiguous_context_pattern(Pattern).

action_mentions_object(Object, ActionObject, _Result) :-
    extract_base_object_name(ActionObject, BaseObject),
    BaseObject == Object.
action_mentions_object(Object, _ActionObject, Result) :-
    extract_object_from_result(Result, ResultObjectRaw),
    extract_base_object_name(ResultObjectRaw, BaseObject),
    BaseObject == Object.

decide_object_context(Evidence, physical, process_evidence(PhysicalEvidence)) :-
    include(is_physical_context_evidence, Evidence, PhysicalEvidence),
    PhysicalEvidence \= [],
    exclude(is_physical_context_evidence, Evidence, NonPhysicalEvidence),
    \+ has_informational_context_evidence(NonPhysicalEvidence), !.
decide_object_context(Evidence, informational,
                      mixed_process_evidence(PhysicalEvidence, InformationalEvidence)) :-
    include(is_physical_context_evidence, Evidence, PhysicalEvidence),
    include(is_informational_context_evidence, Evidence, InformationalEvidence),
    PhysicalEvidence \= [],
    InformationalEvidence \= [], !.
decide_object_context(Evidence, informational, process_evidence(Evidence)) :-
    Evidence \= [], !.
decide_object_context([], informational, no_process_context_evidence).

is_physical_context_evidence(physical_step(_, _)).
is_informational_context_evidence(informational_step(_, _)).

has_informational_context_evidence(Evidence) :-
    member(informational_step(_, _), Evidence).

strong_physical_context_pattern(deliver).
strong_physical_context_pattern(pickup).
strong_physical_context_pattern(install).
strong_physical_context_pattern(place).
strong_physical_context_pattern(store).
strong_physical_context_pattern(transfer).
strong_physical_context_pattern(ship).
strong_physical_context_pattern(connect).
strong_physical_context_pattern(give).

strong_informational_context_pattern(learn).
strong_informational_context_pattern(notify).
strong_informational_context_pattern(explain).
strong_informational_context_pattern(review).
strong_informational_context_pattern(compare).
strong_informational_context_pattern(monitor).
strong_informational_context_pattern(record).
strong_informational_context_pattern(request).
strong_informational_context_pattern(approve).
strong_informational_context_pattern(authenticate).
strong_informational_context_pattern(authorize).
strong_informational_context_pattern(analyze).
strong_informational_context_pattern(plan).
strong_informational_context_pattern(design).

ambiguous_context_pattern(create).
ambiguous_context_pattern(generate).
ambiguous_context_pattern(send).
ambiguous_context_pattern(receive).
ambiguous_context_pattern(get).
ambiguous_context_pattern(take).
ambiguous_context_pattern(acquire).
ambiguous_context_pattern(buy).
ambiguous_context_pattern(execute).
ambiguous_context_pattern(stream).
ambiguous_context_pattern(display).
ambiguous_context_pattern(offer).

object_context_kind(Object, ContextIndex, Kind, Basis) :-
    member(object_context(Object, Kind, Basis), ContextIndex), !.

snapshot_agent_memory(KnowledgeStates, HasStates, ContextIndex, Snapshots) :-
    findall(Actor,
            ( member(actor_state(Actor, _), KnowledgeStates)
            ; member(possession_state(Actor, _), HasStates)
            ),
            RawActors),
    sort(RawActors, Actors),
    maplist(agent_memory_snapshot(KnowledgeStates, HasStates, ContextIndex), Actors, Snapshots).

agent_memory_snapshot(KnowledgeStates, HasStates, ContextIndex, Actor,
                      agent_memory(Actor, knows(Knows), has(Has))) :-
    kstate_lookup(Actor, KnowledgeStates, KnownEntries),
    findall(memory_object(Object, Kind, Source),
            ( member(knowledge(Object, Source), KnownEntries),
              knowledge_entry_kind(Object, Source, ContextIndex, Kind)
            ),
            RawKnows),
    sort(RawKnows, Knows),
    pstate_lookup(Actor, HasStates, PossessionEntries),
    findall(memory_object(Object, physical, Source),
            member(possession(Object, Source), PossessionEntries),
            RawHas),
    sort(RawHas, Has).

knowledge_entry_kind(Object, source(_StepId, Pattern, _SourceActor), ContextIndex, Kind) :-
    classify_context_from_process(Object, Pattern, ContextIndex, Kind, _), !.
knowledge_entry_kind(_, _, _, informational).

pstate_lookup(Actor, States, Possessions) :-
    ( member(possession_state(Actor, Possessions), States) -> true ; Possessions = [] ).

pstate_add(_Actor, Object, _, _, _, States, States) :-
    ( Object = '' ; Object = 'unspecified' ), !.
pstate_add(Actor, Object, StepId, Pattern, SourceActor, StatesIn, StatesOut) :-
    extract_base_object_name(Object, BaseObject),
    New = possession(BaseObject, source(StepId, Pattern, SourceActor)),
    ( select(possession_state(Actor, Existing), StatesIn, Rest) ->
        ( member(possession(BaseObject, _), Existing) ->
            StatesOut = StatesIn
        ; StatesOut = [possession_state(Actor, [New|Existing])|Rest]
        )
    ; StatesOut = [possession_state(Actor, [New])|StatesIn]
    ).

pstate_remove(_, Object, States, States) :-
    ( Object = '' ; Object = 'unspecified' ), !.
pstate_remove(Actor, Object, StatesIn, StatesOut) :-
    extract_base_object_name(Object, BaseObject),
    ( select(possession_state(Actor, Existing), StatesIn, Rest) ->
        exclude(matches_possession(BaseObject), Existing, Remaining),
        ( Remaining = [] ->
            StatesOut = Rest
        ; StatesOut = [possession_state(Actor, Remaining)|Rest]
        )
    ; StatesOut = StatesIn
    ).

matches_possession(Object, possession(Object, _)).

pstate_who_has(Object, States, Holder) :-
    extract_base_object_name(Object, BaseObject),
    member(possession_state(Holder, Possessions), States),
    member(possession(PossessedObject, _), Possessions),
    PossessedObject == BaseObject.

possession_state_delta(StatesBefore, StatesAfter, Delta) :-
    findall(gained(Actor, Object),
            possession_delta_added(StatesBefore, StatesAfter, Actor, Object),
            Added),
    findall(lost(Actor, Object),
            possession_delta_removed(StatesBefore, StatesAfter, Actor, Object),
            Removed),
    append(Added, Removed, Delta).

possession_delta_added(StatesBefore, StatesAfter, Actor, Object) :-
    member(possession_state(Actor, PossessionsAfter), StatesAfter),
    member(possession(Object, _), PossessionsAfter),
    \+ possession_present(StatesBefore, Actor, Object).

possession_delta_removed(StatesBefore, StatesAfter, Actor, Object) :-
    member(possession_state(Actor, PossessionsBefore), StatesBefore),
    member(possession(Object, _), PossessionsBefore),
    \+ possession_present(StatesAfter, Actor, Object).

possession_present(States, Actor, Object) :-
    member(possession_state(Actor, Possessions), States),
    member(possession(Object, _), Possessions).

apply_action_to_possession(Action, ContextIndex, StatesIn, StatesOut) :-
    ( material_possession_action(Action, ContextIndex) ->
        apply_material_possession_action(Action, StatesIn, StatesOut)
    ; StatesOut = StatesIn
    ).

material_possession_action(action(_, Pattern, _Actor, _Tool, Object, _AuxObject, Result),
                           ContextIndex) :-
    preferred_context_object(Object, Result, ContextObject),
    \+ object_context_kind(ContextObject, ContextIndex, informational, _),
    ( strong_physical_context_pattern(Pattern) ->
        true
    ; ambiguous_material_pattern(Pattern),
            ( material_entity_context(ContextObject, _)
            ; object_context_kind(ContextObject, ContextIndex, physical, _)
            )
    ).

ambiguous_material_pattern(create).
ambiguous_material_pattern(generate).
ambiguous_material_pattern(send).
ambiguous_material_pattern(receive).
ambiguous_material_pattern(get).
ambiguous_material_pattern(take).
ambiguous_material_pattern(acquire).
ambiguous_material_pattern(buy).

apply_material_possession_action(action(Id, Pattern, Actor, _Tool, Object, AuxObject, Result),
                                 StatesIn, StatesOut) :-
    extract_base_object_name(Object, BaseObject),
    extract_object_from_result(Result, ResultObjectRaw),
    extract_base_object_name(ResultObjectRaw, ResultObject),
    ( lifecycle_stage(Pattern, creation),
      BaseObject \= '', BaseObject \= 'unspecified' ->
        pstate_add(Actor, BaseObject, Id, Pattern, Actor, StatesIn, S1)
    ;   S1 = StatesIn
    ),
    ( delivery_pattern(Pattern),
      AuxObject \= '', AuxObject \= 'unspecified',
      BaseObject \= '', BaseObject \= 'unspecified' ->
        pstate_remove(Actor, BaseObject, S1, S2a),
        pstate_add(AuxObject, BaseObject, Id, Pattern, Actor, S2a, S2)
    ;   S2 = S1
    ),
    ( intake_pattern(Pattern),
      BaseObject \= '', BaseObject \= 'unspecified' ->
        ( pstate_who_has(BaseObject, S2, Holder) ->
            pstate_remove(Holder, BaseObject, S2, S3a),
            SourceActor = Holder
        ;   S3a = S2,
            SourceActor = world
        ),
        pstate_add(Actor, BaseObject, Id, Pattern, SourceActor, S3a, S3)
    ;   S3 = S2
    ),
    ( ResultObject \= '', ResultObject \= 'unspecified', ResultObject \= BaseObject ->
        pstate_add(Actor, ResultObject, Id, Pattern, Actor, S3, StatesOut)
    ;   StatesOut = S3
    ).

%! print_knowledge_trace(+Trace:list) is det.
%  Prints a human-readable table of actor knowledge states at each step.
print_knowledge_trace([]).
print_knowledge_trace([step_trace(Id, pre(Pre), post(Post), gaps(Gaps))|Rest]) :-
    format("~n--- Step ~w ---~n", [Id]),
    ( Gaps \= [] ->
        writeln("  !! GAPS DETECTED:"),
        forall(member(G, Gaps), (write("     "), writeln(G)))
    ; true ),
    writeln("  Knowledge BEFORE this step:"),
    ( Pre = [] ->
        writeln("    (no actors have knowledge yet)")
    ;
        forall(member(actor_state(Actor, Known), Pre),
               ( format("    ~w knows:~n", [Actor]),
                 forall(member(knowledge(Obj, source(Src, Pat, From)), Known),
                        format("      ~w  (from step ~w via ~w by ~w)~n",
                               [Obj, Src, Pat, From])) ))
    ),
    writeln("  Knowledge AFTER this step:"),
    forall(member(actor_state(Actor2, Known2), Post),
           ( format("    ~w knows:~n", [Actor2]),
             forall(member(knowledge(Obj2, source(Src2, Pat2, From2)), Known2),
                    format("      ~w  (from step ~w via ~w by ~w)~n",
                           [Obj2, Src2, Pat2, From2])) )),
    print_knowledge_trace(Rest).

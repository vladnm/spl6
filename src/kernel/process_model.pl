% Process Model - Top-level integration and testing module

:- module(process_model, [
    % Core ordering
    order_process/2,
    order_process/3,
    explain_ordering_failure/2,
    % Pattern classification
    action_pattern/2,
    causal_link/4,
    role_transition/4,
    requires_role/2,
    delivery_pattern/1,
    intake_pattern/1,
    lifecycle_stage/2,
    % Object lifecycle
    object_lifecycle_pattern/3,
    track_object_states/2,
    detect_missing_object_creation/2,
    infer_creation_action/3,
    object_state/2,
    % Gap analysis
    detect_object_existence_gaps/2,
    detect_object_access_gaps/2,
    build_actor_inventory/2,
    detect_missing_roles/2,
    detect_missing_actions/2,
    insert_action/3,
    % Knowledge / memory trace
    build_knowledge_trace/2,
    build_agent_memory_trace/2,
    verify_process_knowledge/2,
    cnl_physical_informational_reference/1,
    % Workflow gate recovery
    detect_workflow_gate_recovery_notes/2,
    detect_unreachable_workflow_gate_actions/2,
    % Process repair
    repair_process/2,
    repair_process_once/3,
    % Print / debug utilities
    print_numbered_process/2,
    print_repaired_process/2,
    print_knowledge_trace/1,
    debug_action/1,
    % Structured process actions
    flatten_process_actions/2,
    % Testable internal utilities (exported for test coverage)
    same_traceable_object/2,
    comparable_transition_value/1,
    extract_object_from_result/2,
    gap_resolved_by_future_action/3,
    effective_step_precedes/3,
    effective_object_sequence/3,
    process_start_step/2,
    build_object_sequence_edges/2,
    build_aux_actor_edges/2,
    build_temporal_ordering_edges/2,
    build_lifecycle_edges/2,
    build_compositional_ordering_edges/2,
    build_actor_serialisation_edges/2,
    resolve_conflicting_edges/2,
    priority_topo_sort_full/3,
    score_topo_candidate/4
]).
:- use_module('../sempl_paths').

:- use_module(library(clpfd)).
:- use_module(library(lists)).
:- use_module(sempl(natural_language_parser)).
:- use_module(sempl(process_ontology)).
:- use_module(sempl_data(patterns), [
    pattern/2,
    pattern_atom/2,
    pattern_direction/2,
    pattern_workflow_gate/2
]).
:- use_module(sempl_data(cnl_ontology)).
:- use_module(sempl_data(outcome_space), [receiving_pattern/1]).
:- use_module(sempl_data(transition_signatures), [transition_signature/3, transition_slot_map/4, transition_context/4, transition_context_count/3]).
:- use_module(sempl_data(location_ontology), [
    location/3,
    location_type/2,
    location_actor/2,
    physical_location/1,
    virtual_location/1,
    aux_object_actor/2,
    aux_object_location/2,
    pattern_precondition/2,
    pattern_postcondition/2
]).
:- use_module(sempl_data(time_ontology), [
    pattern_duration/2,
    duration_precedes/2,
    patterns_duration_ordered/2,
    temporal_constraint/4,
    aux_object_time/2,
    aux_object_time_bound/2,
    pattern_is_instant/1,
    pattern_is_slow/1
]).
:- use_module(sempl_data(agent_classes), [agent_class/2]).
:- use_module(sempl_data(object_ontology), [hasPart/2, hasPartTransitive/2]).
:- use_module(sempl_data(tool_ontology), [tool_grants_access/3]).

% ---------------------------------------------------------------------------
% CNL Ontology startup: log version and run consistency check
% ---------------------------------------------------------------------------

%! cnl_ontology_startup is det.
%  Runs at module load time.  Logs the loaded ontology version and checks
%  that every pattern atom in data/patterns.pl has a corresponding
%  verb_pattern/2 entry in data/cnl_ontology.pl.  Logs a warning for any
%  unmatched code so gaps are visible in the session output without aborting.
%  Written to stderr, so stdout stays clean for machine protocols (src/api.pl).
cnl_ontology_startup :-
    cnl_ontology_version(V),
    format(user_error, "~n--- CNL ONTOLOGY LOADED  version: ~w ---~n", [V]),
    cnl_ontology_consistency_check.

%! cnl_ontology_consistency_check is det.
%  Verifies that every pattern atom from data/patterns.pl has a
%  verb_pattern/2 mapping in data/cnl_ontology.pl.
cnl_ontology_consistency_check :-
    findall(Atom, pattern_atom(_, Atom), RawAtoms),
    sort(RawAtoms, Atoms),
    findall(A, (member(A, Atoms), \+ verb_pattern(A, _)), Unmatched),
    (   Unmatched = []
    ->  format(user_error, "CNL ontology consistency check: PASS — all pattern atoms mapped.~n", [])
    ;   format(user_error, "CNL ontology consistency check: WARNING — unmapped pattern atoms: ~w~n",
               [Unmatched])
    ).

:- initialization(cnl_ontology_startup, now).

%! test_process_model is det.
%  Comprehensive test of process modeling with object lifecycle tracking.
test_process_model :-
    writeln('========================================'),
    writeln('PROCESS MODEL TEST WITH LIFECYCLE TRACKING'),
    writeln('========================================'),
    
    % Test scenario: incomplete process with missing object creation
    Actions = [
        % Missing creation of 'message' - should be detected and inferred
        action(a1, send, alice, email_system, message, bob, 'message:sent'),
        action(a2, receive, bob, email_client, message, '', 'message:received'),
        action(a3, review, bob, text_editor, message, '', 'message:reviewed'),
        action(a4, delete, bob, email_client, message, '', 'message:deleted')
    ],
    
    writeln('--- ORIGINAL ACTIONS (INCOMPLETE) ---'),
    maplist(debug_action, Actions),
    
    writeln(''),
    writeln('--- DETECTING MISSING OBJECT CREATIONS ---'),
    detect_missing_object_creation(Actions, MissingCreations),
    (MissingCreations \= [] ->
        writeln('Missing object creations detected:'),
        maplist(print_missing_creation, MissingCreations)
    ;   writeln('No missing object creations detected')
    ),
    
    writeln(''),
    writeln('--- TRACKING OBJECT LIFECYCLE STATES ---'),
    track_object_states(Actions, ObjectStates),
    maplist(print_object_state, ObjectStates),
    
    writeln(''),
    writeln('--- ENHANCED PROCESS ORDERING ---'),
    order_process(Actions, Ordered, Status),
    ( Status = success(_) ->
        print_numbered_process(Ordered, 1),
        writeln(''),
        writeln('--- LIFECYCLE ANALYSIS OF ORDERED PROCESS ---'),
        analyze_process_lifecycle(Ordered)
    ;   explain_ordering_failure(Status, Message),
        format('Enhanced ordering failed: ~w~n', [Message]),
        writeln('Enhanced ordering failed - trying debug...'),
        debug_ordering_failure(Actions)
    ).

%! debug_ordering_failure(+Actions:list) is det.
%  Debugs why process ordering failed.
debug_ordering_failure(Actions) :-
    order_process(Actions, _Ordered, Status),
    (   Status = failure(_),
        explain_ordering_failure(Status, Message) ->
        format('Failure reason: ~w~n', [Message])
    ;   true
    ),
    writeln('Debug: Detecting missing creations...'),
    detect_missing_object_creation(Actions, MissingCreations),
    length(MissingCreations, NumMissing),
    format('  Found ~w missing creations~n', [NumMissing]),
    
    writeln('Debug: Extracting inferred actions...'),
    extract_inferred_actions(MissingCreations, InferredActions),
    length(InferredActions, NumInferred),
    format('  Generated ~w inferred actions~n', [NumInferred]),
    
    writeln('Debug: Building enhanced graph...'),
    append(Actions, InferredActions, AllActions),
    (catch(build_enhanced_causal_graph(AllActions, Graph), Error,
           (format('Error building graph: ~w~n', [Error]), fail)) ->
        length(Graph, NumEdges),
        format('  Graph built with ~w edges~n', [NumEdges])
    ;   writeln('  Failed to build graph')
    ).

%! print_missing_creation(+MissingCreation:compound) is det.
%  Pretty prints a missing creation detection.
print_missing_creation(missing_creation(ObjectId, FirstAction, InferredAction)) :-
    FirstAction = action(FirstId, FirstPattern, _, _, _, _, _),
    InferredAction = action(_InfId, InfPattern, InfActor, InfTool, _, _, _),
    format('  Object ~w: first used in ~w (~w), inferred creation: ~w by ~w using ~w~n',
           [ObjectId, FirstId, FirstPattern, InfPattern, InfActor, InfTool]).

%! print_object_state(+ObjectState:compound) is det.
%  Pretty prints object state history.
print_object_state(object_state(ObjectId, States)) :-
    format('  Object ~w: ', [ObjectId]),
    print_state_history(States),
    nl.

%! print_state_history(+States:list) is det.
%  Prints a sequence of object states.
print_state_history([]).
print_state_history([state(Stage, Action, Actor)|Rest]) :-
    format('~w(~w,~w)', [Stage, Action, Actor]),
    (Rest \= [] -> format(' -> ', []) ; true),
    print_state_history(Rest).

%! analyze_process_lifecycle(+OrderedActions:list) is det.
%  Analyzes the lifecycle compliance of an ordered process.
analyze_process_lifecycle(Actions) :-
    track_object_states(Actions, _),
    findall(ObjectId, object_state(ObjectId, _), Objects),
    maplist(analyze_object_lifecycle, Objects).

%! analyze_object_lifecycle(+ObjectId:atom) is det.
%  Analyzes the lifecycle of a single object.
analyze_object_lifecycle(ObjectId) :-
    object_state(ObjectId, States),
    extract_stages(States, Stages),
    format('  ~w: lifecycle = ~w', [ObjectId, Stages]),
    (valid_lifecycle(Stages) ->
        format(' ✓ Valid~n', [])
    ;   format(' ✗ Invalid lifecycle sequence~n', [])
    ).

%! extract_stages(+States:list, -Stages:list) is det.
%  Extracts just the lifecycle stages from state history.
extract_stages([], []).
extract_stages([state(Stage, _, _)|Rest], [Stage|RestStages]) :-
    extract_stages(Rest, RestStages).

%! valid_lifecycle(+Stages:list) is semidet.
%  Checks if a sequence of lifecycle stages is valid.
%  Valid sequences: creation -> transformation* -> destruction?
valid_lifecycle([]).
valid_lifecycle([creation]).
valid_lifecycle([creation|Rest]) :-
    valid_transformation_sequence(Rest).

%! valid_transformation_sequence(+Stages:list) is semidet.
%  Validates transformation and destruction sequence.
valid_transformation_sequence([]).
valid_transformation_sequence([transformation|Rest]) :-
    valid_transformation_sequence(Rest).
valid_transformation_sequence([destruction]).
valid_transformation_sequence([destruction|Rest]) :-
    \+ member(creation, Rest),
    \+ member(transformation, Rest).

:- include('process_model/semantics.pl').

:- include('process_model/ordering.pl').

:- include('process_model/gaps.pl').

:- include('process_model/knowledge_trace.pl').

:- include('process_model/repair.pl').

% ============================================================================
% UTILITY PREDICATES (module-specific)
% ============================================================================

%! print_process(+Actions:list) is det.
%  Prints a list of actions in a readable format.
print_process([]).
print_process([Action|Rest]) :-
    print_action(Action),
    print_process(Rest).

%! print_numbered_process(+Actions:list, +StartNumber:integer) is det.
%  Prints actions with step numbers.
print_numbered_process([], _).
print_numbered_process([action(Id, Pattern, Actor, Tool, Object, AuxObject, Result)|Rest], N) :-
    format('Step ~w: ~w: ~w (who=~w, how=~w, what=~w', [N, Id, Pattern, Actor, Tool, Object]),
    (AuxObject \= '' -> format(', aux=~w', [AuxObject]) ; true),
    (Result \= '' -> format(', result=~w', [Result]) ; true),
    format(')~n'),
    N1 is N + 1,
    print_numbered_process(Rest, N1).

%! print_action(+Action:compound) is det.
%  Prints action in readable format with correct semantic role labels.
print_action(action(Id, Pattern, Actor, Tool, Object, AuxObject, Result)) :-
    format('~w: ~w uses ~w to ~w ~w', [Id, Actor, Tool, Pattern, Object]),
    (AuxObject \= '' -> format(' (to/from/at ~w)', [AuxObject]) ; true),
    (Result \= '' -> format(' -> ~w', [Result]) ; true),
    nl.

%! debug_action(+Action:compound) is det.
%  Prints detailed debugging information about an action's semantic roles.
debug_action(action(Id, Pattern, Actor, Tool, Object, AuxObject, Result)) :-
    format('--- ACTION ~w ---~n', [Id]),
    format(' Pattern: ~w~n', [Pattern]),
    format(' Actor: ~w~n', [Actor]),
    format(' Tool: ~w~n', [Tool]),
    format(' Object: ~w~n', [Object]),
    format(' AuxObject: ~w~n', [AuxObject]),
    format(' Result: ~w~n~n', [Result]).

%! flatten_process_actions(+StructuredActions:list, -FlatActions:list) is det.
%  Flattens a structured action list — which may contain exclusive_branch/2 terms —
%  into a plain list of action/7 terms.  For each exclusive_branch/2, only the
%  first arm (the primary / happy-path arm) is expanded.  All other arms are
%  discarded, preserving the linear semantics expected by order_process/2,
%  repair_process/2, and the session visualiser.
flatten_process_actions([], []).
flatten_process_actions([action(Id, P, A, T, O, Aux, R)|Rest],
                        [action(Id, P, A, T, O, Aux, R)|Flat]) :-
    !,
    flatten_process_actions(Rest, Flat).
flatten_process_actions([exclusive_branch(_, [arm(_, FirstArmActions)|_])|Rest], Flat) :-
    !,
    flatten_process_actions(FirstArmActions, FlatArm),
    flatten_process_actions(Rest, FlatRest),
    append(FlatArm, FlatRest, Flat).
flatten_process_actions([_Unknown|Rest], Flat) :-
    flatten_process_actions(Rest, Flat).

% ============================================================================
% TOOL CLASSIFICATION
% ============================================================================

%! tool_type(+Tool:atom, -Type:atom) is det.
%  Classifies tools by type. Used by the tool examples (examples/examples_compat.pl,
%  loaded by tests/run_tests.pl); not called inside src/.
tool_type(Tool, self) :-
    atom(Tool),
    action_pattern(Tool, _), !.
tool_type(Tool, body_part) :-
    member(Tool, [hands, fingers, eyes, brain, mind]), !.
tool_type(_, external).

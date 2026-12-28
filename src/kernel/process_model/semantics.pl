% process_model/semantics.pl — a section of the process_model module (included, not a module)
%
% The semantic role model, action patterns, object lifecycles, required roles,
% causal links, and object lifecycle tracking.
% Loaded by `:- include` from src/kernel/process_model.pl; it shares that module's
% imports and declarations and cannot be loaded on its own.

% ============================================================================
% SEMANTIC ROLE MODEL
% ============================================================================

% Action representation: action(Id, Pattern, Actor, Tool, Object, AuxObject, Result)
%
% Semantic role definitions:
% - Id: unique identifier
% - Pattern: semantic pattern name (send, receive, create, modify, etc.)
% - Actor: entity performing the action (WHO does it)
% - Tool: instrument/means used (HOW/WITH WHAT - can be actor themselves)
% - Object: primary entity being acted upon (WHAT is affected)
% - AuxObject: secondary entity - recipient, source, location (TO/FROM/WHERE)
% - Result: outcome as "object:state" (e.g., "message:sent", "document:approved")
%
% Example queries:
%   ?- action(a1, send, alice, email_system, message, bob, 'message:sent').
%   ?- action(a2, receive, bob, email_system, message, alice, 'message:received').

% ============================================================================
% SEMANTIC ROLE TRANSITIONS
% ============================================================================

%! role_transition(+Pattern1:atom, +Role1:atom, +Pattern2:atom, +Role2:atom) is det.
%  Defines how semantic roles transform between action patterns.
%  Used for process flow analysis and action chaining.
%
%  Example query:
%    ?- role_transition(send, actor, receive, AuxObject).
%    AuxObject = aux_object.
role_transition(send, actor, receive, aux_object).
role_transition(send, aux_object, receive, actor).
role_transition(send, object, receive, object).
role_transition(send, tool, receive, tool).

% Create-modify-approve transitions
role_transition(create, result, modify, object).
role_transition(modify, result, approve, object).
role_transition(approve, result, send, object).

% Tool consistency across actions
role_transition(_, tool, _, tool).

% ============================================================================
% ACTION PATTERNS
% ============================================================================

%! action_pattern(+Pattern:atom, +Description:string) is det.
%  Defines semantic action patterns with their natural language descriptions.
%
%  Example query:
%    ?- action_pattern(send, Description).
%    Description = 'Actor sends Object to AuxObject using Tool'.
action_pattern(send, 'Actor sends Object to AuxObject using Tool').
action_pattern(receive, 'Actor receives Object from AuxObject using Tool').
action_pattern(create, 'Actor creates Object using Tool from/with AuxObject').
action_pattern(modify, 'Actor modifies Object using Tool at AuxObject').
action_pattern(approve, 'Actor approves Object using Tool').
action_pattern(review, 'Actor reviews Object using Tool').
action_pattern(validate, 'Actor validates Object using Tool against AuxObject').
action_pattern(delete, 'Actor deletes Object using Tool').
action_pattern(transform, 'Actor transforms Object into Result using Tool').
action_pattern(authorize, 'Actor authorizes Object using Tool').
action_pattern(compile, 'Actor compiles Object using Tool').
action_pattern(execute, 'Actor executes Object using Tool').
action_pattern(deploy, 'Actor deploys Object using Tool to AuxObject').
action_pattern(test, 'Actor tests Object using Tool with AuxObject').
action_pattern(implement, 'Actor implements Object using Tool from AuxObject').
action_pattern(design, 'Actor designs Object using Tool').
action_pattern(analyze, 'Actor analyzes Object using Tool').
action_pattern(think, 'Actor thinks about Object (actor is tool)').
action_pattern(move, 'Actor moves Object using Tool to AuxObject').
action_pattern(place, 'Actor places Object using Tool at AuxObject').

% Additional business-relevant action patterns from WordNet analysis
action_pattern(schedule, 'Actor schedules Object using Tool at AuxObject').
action_pattern(plan, 'Actor plans Object using Tool based on AuxObject').
action_pattern(configure, 'Actor configures Object using Tool for AuxObject').
action_pattern(build, 'Actor builds Object using Tool from AuxObject').
action_pattern(integrate, 'Actor integrates Object using Tool with AuxObject').
action_pattern(backup, 'Actor backs up Object using Tool to AuxObject').
action_pattern(restore, 'Actor restores Object using Tool from AuxObject').
action_pattern(document, 'Actor documents Object using Tool in AuxObject').
action_pattern(version, 'Actor versions Object using Tool in AuxObject').
action_pattern(research, 'Actor researches Object using Tool via AuxObject').
action_pattern(prototype, 'Actor prototypes Object using Tool from AuxObject').
action_pattern(negotiate, 'Actor negotiates Object using Tool with AuxObject').
action_pattern(estimate, 'Actor estimates Object using Tool based on AuxObject').
action_pattern(monitor, 'Actor monitors Object using Tool via AuxObject').
action_pattern(optimize, 'Actor optimizes Object using Tool for AuxObject').
action_pattern(maintain, 'Actor maintains Object using Tool at AuxObject').
action_pattern(update, 'Actor updates Object using Tool with AuxObject').
action_pattern(install, 'Actor installs Object using Tool at AuxObject').
action_pattern(debug, 'Actor debugs Object using Tool to find AuxObject').
action_pattern(merge, 'Actor merges Object using Tool with AuxObject').
action_pattern(commit, 'Actor commits Object using Tool to AuxObject').
action_pattern(rollback, 'Actor rolls back Object using Tool to AuxObject').
action_pattern(select, 'Actor selects Object using Tool from AuxObject').
action_pattern(order, 'Actor orders Object using Tool from AuxObject').
action_pattern(notify, 'Actor notifies AuxObject about Object using Tool').
action_pattern(pickup, 'Actor picks up Object using Tool from AuxObject').
action_pattern(deliver, 'Actor delivers Object using Tool to AuxObject').
action_pattern(connect, 'Actor connects Object using Tool to AuxObject').
action_pattern(display, 'Actor displays Object using Tool to AuxObject').
action_pattern(stream, 'Actor streams Object using Tool to AuxObject').
action_pattern(request, 'Actor requests Object using Tool from AuxObject').
action_pattern(reboot, 'Actor reboots Object using Tool').
action_pattern(authenticate, 'Actor authenticates Object using Tool with AuxObject').
action_pattern(publish, 'Actor publishes Object using Tool to AuxObject').
action_pattern(archive, 'Actor archives Object using Tool in AuxObject').

% ============================================================================
% OBJECT LIFECYCLE PATTERNS
% ============================================================================

%! object_lifecycle_pattern(+Pattern:atom, +Stage:atom, +Description:string) is det.
%  Defines patterns that correspond to different stages of object lifecycle.
%  
%  Stages:
%  - creation: Object comes into existence
%  - transformation: Object changes state/form but continues to exist
%  - destruction: Object ceases to exist or becomes unusable
%
%  Example queries:
%    ?- object_lifecycle_pattern(create, Stage, Desc).
%    Stage = creation, Desc = 'Object is brought into existence'.
%
%    ?- object_lifecycle_pattern(Pattern, creation, _).
%    Pattern = create ; Pattern = generate ; Pattern = build ; ...

% CREATION PATTERNS - Object comes into existence
object_lifecycle_pattern(create, creation, 'Object is brought into existence').
object_lifecycle_pattern(generate, creation, 'Object is automatically produced').
object_lifecycle_pattern(build, creation, 'Object is constructed from components').
object_lifecycle_pattern(construct, creation, 'Object is assembled systematically').
object_lifecycle_pattern(manufacture, creation, 'Object is produced industrially').
object_lifecycle_pattern(produce, creation, 'Object is created as output').
object_lifecycle_pattern(make, creation, 'Object is crafted or formed').
object_lifecycle_pattern(establish, creation, 'Object is set up or founded').
object_lifecycle_pattern(initialize, creation, 'Object is set to initial state').
object_lifecycle_pattern(instantiate, creation, 'Object instance is created').
object_lifecycle_pattern(allocate, creation, 'Object resources are assigned').
object_lifecycle_pattern(spawn, creation, 'Object is created as subprocess').
object_lifecycle_pattern(fork, creation, 'Object is created by duplication').
object_lifecycle_pattern(clone, creation, 'Object is created as exact copy').
object_lifecycle_pattern(write, creation, 'Object (text/data) is authored').
object_lifecycle_pattern(compose, create, 'Object is created by composition').
object_lifecycle_pattern(draft, creation, 'Object is created as preliminary version').
object_lifecycle_pattern(prepare, creation, 'Object is created through preparation').
% Self-maintenance pipeline producers (Phase 5 / F2): these info_processing
% verbs materialise a NEW informational artifact, so their object-lifecycle
% effect is creation even though their fundamental is info_processing.
object_lifecycle_pattern(detect, creation, 'Gap set is materialised from the knowledge trace').
object_lifecycle_pattern(sort, creation, 'Ordered actions are produced from the causal graph').
object_lifecycle_pattern(test, creation, 'Test result is produced by validating the amendment').
object_lifecycle_pattern(integrate, creation, 'Committed change is recorded from the ontology write').

% TRANSFORMATION PATTERNS - Object changes but continues to exist
object_lifecycle_pattern(modify, transformation, 'Object is altered while maintaining identity').
% Self-maintenance pipeline transformers (Phase 5 / F2): these operate on an
% EXISTING artifact (mirrors `modify`).
object_lifecycle_pattern(prune, transformation, 'Edges are removed from the causal graph').
object_lifecycle_pattern(resolve, transformation, 'Phantom bridges are suppressed in the repaired set').
object_lifecycle_pattern(transform, transformation, 'Object changes form or structure').
object_lifecycle_pattern(convert, transformation, 'Object is changed to different format').
object_lifecycle_pattern(adapt, transformation, 'Object is adjusted to new requirements').
object_lifecycle_pattern(update, transformation, 'Object is brought to current state').
object_lifecycle_pattern(edit, transformation, 'Object content is changed').
object_lifecycle_pattern(revise, transformation, 'Object is improved or corrected').
object_lifecycle_pattern(refactor, transformation, 'Object structure is reorganized').
object_lifecycle_pattern(optimize, transformation, 'Object performance is improved').
object_lifecycle_pattern(enhance, transformation, 'Object capabilities are expanded').
object_lifecycle_pattern(upgrade, transformation, 'Object is improved to newer version').
object_lifecycle_pattern(downgrade, transformation, 'Object is reverted to older version').
object_lifecycle_pattern(migrate, transformation, 'Object is moved to new environment').
object_lifecycle_pattern(translate, transformation, 'Object is converted to different language').
object_lifecycle_pattern(encode, transformation, 'Object is converted to encoded form').
object_lifecycle_pattern(decode, transformation, 'Object is converted from encoded form').
object_lifecycle_pattern(compress, transformation, 'Object size is reduced').
object_lifecycle_pattern(decompress, transformation, 'Object is expanded from compressed form').
object_lifecycle_pattern(encrypt, transformation, 'Object is secured through encryption').
object_lifecycle_pattern(decrypt, transformation, 'Object is recovered from encrypted form').
object_lifecycle_pattern(merge, transformation, 'Object is combined with other objects').
object_lifecycle_pattern(split, transformation, 'Object is divided into parts').
object_lifecycle_pattern(normalize, transformation, 'Object is standardized to normal form').
object_lifecycle_pattern(validate, transformation, 'Object correctness is verified').
object_lifecycle_pattern(approve, transformation, 'Object status changes to approved').
object_lifecycle_pattern(reject, transformation, 'Object status changes to rejected').
object_lifecycle_pattern(sign, transformation, 'Object receives digital signature').
object_lifecycle_pattern(compile, transformation, 'Object (source) is converted to executable').
object_lifecycle_pattern(parse, transformation, 'Object is analyzed and structured').
object_lifecycle_pattern(format, transformation, 'Object appearance is standardized').
object_lifecycle_pattern(repair, transformation, 'Object defects are corrected').
object_lifecycle_pattern(restore, transformation, 'Object is returned to previous state').

% DESTRUCTION PATTERNS - Object ceases to exist or becomes unusable
object_lifecycle_pattern(delete, destruction, 'Object is removed from existence').
object_lifecycle_pattern(remove, destruction, 'Object is taken away or eliminated').
object_lifecycle_pattern(destroy, destruction, 'Object is completely eliminated').
object_lifecycle_pattern(erase, destruction, 'Object traces are completely removed').
object_lifecycle_pattern(purge, destruction, 'Object is thoroughly eliminated').
object_lifecycle_pattern(expire, destruction, 'Object becomes invalid due to time').
object_lifecycle_pattern(terminate, destruction, 'Object execution is ended').
object_lifecycle_pattern(kill, destruction, 'Object process is forcibly ended').
object_lifecycle_pattern(abort, destruction, 'Object operation is cancelled').
object_lifecycle_pattern(cancel, destruction, 'Object is revoked or invalidated').
object_lifecycle_pattern(discard, destruction, 'Object is thrown away as unwanted').
object_lifecycle_pattern(retire, destruction, 'Object is withdrawn from active use').
object_lifecycle_pattern(obsolete, destruction, 'Object becomes outdated and unusable').
object_lifecycle_pattern(deprecate, destruction, 'Object is marked for future removal').
object_lifecycle_pattern(uninstall, destruction, 'Object is removed from system').
object_lifecycle_pattern(deallocate, destruction, 'Object resources are released').
object_lifecycle_pattern(free, destruction, 'Object memory/resources are released').
object_lifecycle_pattern(close, destruction, 'Object connection/session is ended').
object_lifecycle_pattern(disconnect, destruction, 'Object link is severed').
object_lifecycle_pattern(logout, destruction, 'Object session is terminated').
object_lifecycle_pattern(shutdown, destruction, 'Object system is powered down').
object_lifecycle_pattern(cleanup, destruction, 'Object temporary data is removed').
object_lifecycle_pattern(archive, destruction, 'Object is moved to inactive storage').

% Additional transformation patterns from parser testing
object_lifecycle_pattern(select, transformation, 'Object is chosen from available options').
object_lifecycle_pattern(order, transformation, 'Object is arranged or requested').
object_lifecycle_pattern(notify, transformation, 'Object state change is communicated').
object_lifecycle_pattern(pickup, transformation, 'Object is physically collected').
object_lifecycle_pattern(deliver, transformation, 'Object is transported to destination').
object_lifecycle_pattern(connect, transformation, 'Object is linked to another entity').
object_lifecycle_pattern(display, transformation, 'Object is made visible/accessible').
object_lifecycle_pattern(stream, transformation, 'Object is transmitted continuously').
object_lifecycle_pattern(request, transformation, 'Object is solicited or demanded').
object_lifecycle_pattern(reboot, transformation, 'Object is restarted or refreshed').
object_lifecycle_pattern(authenticate, transformation, 'Object is verified or validated').

%! lifecycle_stage(+Pattern:atom, ?Stage:atom) is det.
%  Convenience predicate to get the lifecycle stage of an action pattern.
%
%  Example query:
%    ?- lifecycle_stage(create, Stage).
%    Stage = creation.
%  Primary clause: patterns registered as 'creation' in cnl_ontology are
%  resolved data-driven.  This supersedes hard-coded creation entries in
%  object_lifecycle_pattern/3 for all CNL-registered pattern codes.
lifecycle_stage(P, creation) :-
    is_creation(P), !.
%  Fallback: surface verbs from the natural language parser (not in the CNL
%  registry) resolve via the hand-authored object_lifecycle_pattern/3 table.
lifecycle_stage(Pattern, Stage) :-
    object_lifecycle_pattern(Pattern, LegacyStage, _),
    normalize_lifecycle_stage(LegacyStage, Stage).

%! normalize_lifecycle_stage(+LegacyStage:atom, -CanonicalStage:atom) is det.
%  Normalizes legacy lifecycle aliases to the canonical taxonomy.
normalize_lifecycle_stage(create, creation) :- !.
normalize_lifecycle_stage(Stage, Stage).

% ============================================================================
% REQUIRED SEMANTIC ROLES
% ============================================================================

%! requires_role(+Pattern:atom, +Role:atom) is det.
%  Defines which semantic roles are required for each action pattern.
%
%  Example query:
%    ?- requires_role(send, Role).
%    Role = actor ;
%    Role = object ;
%    Role = tool ;
%    Role = aux_object ;
%    Role = result.
requires_role(Pattern, actor) :- action_pattern(Pattern, _).
requires_role(Pattern, object) :-
    member(Pattern, [send, receive, create, modify, approve, review, validate,
                     delete, transform, compile, execute, deploy, test,
                     implement, design, analyze, think, move, place,
                     schedule, plan, configure, build, integrate, backup, restore,
                     document, version, research, prototype, negotiate, estimate,
                     monitor, optimize, maintain, update, install, debug,
                     merge, commit, rollback, publish, archive]).
requires_role(Pattern, tool) :- action_pattern(Pattern, _).
requires_role(Pattern, aux_object) :-
    member(Pattern, [send, receive, deploy, test, move, place, schedule,
                     configure, backup, restore, document, version, research,
                     prototype, negotiate, estimate, monitor, optimize,
                     maintain, update, install, debug, merge, commit,
                     rollback, publish, archive]).
requires_role(Pattern, result) :- action_pattern(Pattern, _).

% ============================================================================
% CAUSAL LINKS AND PROBABILITIES
% ============================================================================

%! causal_link(+Pattern1:atom, +Pattern2:atom, +RoleFlow:compound, +Probability:float) is det.
%  Defines causal links between action patterns with semantic role flow and transition probabilities.
%
%  Example query:
%    ?- causal_link(create, modify, Flow, Prob).
%    Flow = flow(result, object),
%    Prob = 0.7.
causal_link(create, modify, flow(result, object), 0.7).
causal_link(create, review, flow(result, object), 0.8).
causal_link(create, send, flow(result, object), 0.6).
causal_link(modify, review, flow(result, object), 0.75).
causal_link(modify, approve, flow(result, object), 0.65).
causal_link(review, modify, flow(result, object), 0.5).
causal_link(review, approve, flow(result, object), 0.8).
causal_link(approve, send, flow(result, object), 0.85).
causal_link(send, receive, flow(result, object), 0.95).
causal_link(receive, review, flow(result, object), 0.7).
causal_link(receive, modify, flow(result, object), 0.6).
causal_link(validate, approve, flow(result, object), 0.8).
causal_link(design, implement, flow(result, object), 0.85).
causal_link(implement, test, flow(result, object), 0.9).
causal_link(test, deploy, flow(result, object), 0.85).
causal_link(compile, execute, flow(result, object), 0.9).
causal_link(analyze, design, flow(result, object), 0.75).

% Additional causal links from WordNet-filtered business processes
% High-priority business workflow patterns (0.8-0.95)
causal_link(schedule, execute, flow(result, object), 0.85).
causal_link(plan, execute, flow(result, object), 0.8).
causal_link(plan, schedule, flow(result, object), 0.82).
causal_link(configure, deploy, flow(result, object), 0.85).
causal_link(build, test, flow(result, object), 0.9).
causal_link(integrate, test, flow(result, object), 0.85).
causal_link(backup, restore, flow(result, object), 0.95).
causal_link(document, review, flow(result, object), 0.8).
causal_link(version, deploy, flow(result, object), 0.8).

% Medium-priority workflow patterns (0.6-0.75)
causal_link(research, design, flow(result, object), 0.7).
causal_link(research, plan, flow(result, object), 0.65).
causal_link(prototype, test, flow(result, object), 0.7).
causal_link(negotiate, approve, flow(result, object), 0.65).
causal_link(estimate, plan, flow(result, object), 0.6).
causal_link(monitor, analyze, flow(result, object), 0.7).
causal_link(optimize, deploy, flow(result, object), 0.65).

% Software development specific patterns (0.75-0.9)
causal_link(debug, test, flow(result, object), 0.8).
causal_link(merge, build, flow(result, object), 0.85).
causal_link(commit, merge, flow(result, object), 0.75).
causal_link(commit, build, flow(result, object), 0.8).
causal_link(rollback, restore, flow(result, object), 0.9).
causal_link(install, configure, flow(result, object), 0.85).
causal_link(update, test, flow(result, object), 0.8).
causal_link(publish, deploy, flow(result, object), 0.88).

% Maintenance and documentation patterns (0.5-0.7)
causal_link(maintain, update, flow(result, object), 0.6).
causal_link(archive, document, flow(result, object), 0.5).
causal_link(validate, document, flow(result, object), 0.65).

% -----------------------------------------------------------------------
% Windows Anytime Upgrade domain (2009 case study)
%   Original 5 patterns: simplify, receive, pay, activate, install
%   Inferred bridges:    send (receive←send), learn (pay←learn),
%                        run (install←run),   generate (learn←generate),
%                        transfer (simplify←transfer)
% -----------------------------------------------------------------------
% Distribution / delivery chain
causal_link(transfer,  simplify,  flow(result, object), 0.70). % w10→w1
causal_link(simplify,  send,      flow(result, object), 0.80). % w1→w6
causal_link(send,      receive,   flow(result, object), 0.95). % w6→w2  (also in general section)
% Payment / commerce chain
causal_link(receive,   generate,  flow(result, object), 0.60). % w2→w9
causal_link(generate,  learn,     flow(result, object), 0.90). % w9→w7
causal_link(generate,  pay,       flow(result, object), 0.70). % w9→w3 (bridge: receive→pay)
causal_link(learn,     pay,       flow(result, object), 0.90). % w7→w3
% Software installation chain
causal_link(pay,       run,       flow(result, object), 0.80). % w3→w8
causal_link(run,       install,   flow(result, object), 0.90). % w8→w5
causal_link(install,   activate,  flow(result, object), 0.95). % w5→w4
% Bridge pairs used by find_bridge_pattern in single-step gap detection
causal_link(simplify,  receive,   flow(result, object), 0.65). % bridge via send
causal_link(receive,   pay,       flow(result, object), 0.55). % bridge via learn
causal_link(pay,       install,   flow(result, object), 0.60). % bridge via run

% Cross-pattern connections for comprehensive workflow
causal_link(design, prototype, flow(result, object), 0.75).
causal_link(analyze, research, flow(result, object), 0.7).
causal_link(execute, monitor, flow(result, object), 0.7).
causal_link(deploy, monitor, flow(result, object), 0.8).
causal_link(approve, schedule, flow(result, object), 0.75).

% ============================================================================
% OBJECT LIFECYCLE TRACKING
% ============================================================================

%! object_state(+ObjectId:atom, +State:compound) is det.
%  Represents the state of an object throughout its lifecycle.
%  State is represented as state(Stage, Action, Actor) where:
%  - Stage: creation | transformation | destruction  
%  - Action: the action that put object in this state
%  - Actor: who performed the action
%
%  This is a dynamic predicate that gets asserted during process analysis.
:- dynamic object_state/2.

%! process_goal(?ProcessId, ?Agent, ?Object, ?State) is nondet.
%  Structured process goal declarations contributed by process library files
%  via the multifile mechanism (e.g., process_model:process_goal(sales, ...)).
%  build_process_goal_edges/2 calls this directly as a right-boundary ordering
%  anchor (§4.13 of the CNL Publication Draft).
:- multifile process_goal/4.
:- dynamic   process_goal/4.

%! process_subgoal(?ProcessId, ?SubGoalId, ?PrerequisiteStepPattern, ?Justification) is nondet.
%  Declares a named sub-goal and identifies which step results (Result atoms)
%  must be achieved before the sub-goal's downstream steps can begin.
%
%  SubGoalId:     a unique atom identifying this sub-goal in the process
%  PrerequisiteStepPattern: a Result atom pattern matched via same_traceable_object/2
%                 against action Results.  Any step producing a Result that
%                 matches is a prerequisite for every step consuming the sub-goal's
%                 output.
%  Justification: same vocabulary as process_step_precedes/4.
%
%  The engine's build_subgoal_ordering_edges/2 translates these declarations
%  into weight-1.0 edges from all prerequisite steps to all steps that are
%  tagged as dependent on the sub-goal via process_subgoal_consumer/3.
:- multifile process_subgoal/4.
:- dynamic   process_subgoal/4.

%! process_subgoal_consumer(?ProcessId, ?SubGoalId, ?ConsumePattern) is nondet.
%  Declares that a step whose Result matches ConsumePattern is a CONSUMER of
%  the named sub-goal — i.e., it cannot begin until all sub-goal prerequisites
%  have been satisfied.
:- multifile process_subgoal_consumer/3.
:- dynamic   process_subgoal_consumer/3.

%! object_sequence(?ObjA:atom, before, ?ObjB:atom) is nondet.
%  Declares that ObjA is semantically available (created, received, or delivered)
%  BEFORE ObjB in the process domain.  This is a domain-ontological fact that
%  cannot be derived from pattern-level causal links, transition signatures,
%  or lifecycle constraints alone — it encodes knowledge about the ORDER in
%  which objects become available across independent sub-chains.
%
%  Semantics: every step whose primary Object slot matches ObjA must precede
%  every step whose primary Object slot matches ObjB.
%
%  Weight 0.97 in build_object_sequence_edges/2 — above temporal constraints
%  (0.95) so this wins conflict resolution for cross-object pairs where generic
%  backward edges (send→receive at 0.95) would otherwise dominate.
%
%  Two scopes:
%   - Universal (declared here in process_model.pl): hold across all domains
%     where both objects appear.
%   - Process-specific (declared in process library files via multifile):
%     encode checkout UX conventions, legal ordering, etc.
%
%  Justification term (optional 4-arity form):
%    object_sequence(A, before, B, Justification)
%  Uses the same vocabulary as process_step_precedes/4.
:- multifile object_sequence/3.
:- dynamic   object_sequence/3.
:- multifile object_sequence/4.
:- dynamic   object_sequence/4.

%! effective_object_sequence(?ObjA:atom, before, ?ObjB:atom) is nondet.
%  Unified accessor: covers both 3-arity and 4-arity forms.
effective_object_sequence(A, before, B) :- object_sequence(A, before, B).
effective_object_sequence(A, before, B) :- object_sequence(A, before, B, _).

%! process_step_precedes(?ProcessId, ?StepIdA, ?StepIdB) is nondet.
%  Explicit process-level sequencing constraint declared in process library files.
%  Asserts that step StepIdA must always come before StepIdB in the process
%  timeline, independent of any transition signature or causal link.
%  Contributes weight-1.0 edges in build_enhanced_causal_graph/2.
%
%  3-arity form (legacy / location-not-yet-annotated):
%    process_step_precedes(ProcessId, StepA, StepB)
%
%  4-arity form with justification (preferred — makes the constraint auditable
%  and enables automatic migration toward derived location/time constraints):
%    process_step_precedes(ProcessId, StepA, StepB, Justification)
%
%  Justification vocabulary:
%    location_convergence(LocA, LocB)  — both steps converge at the same
%                                        physical actor/location pair
%    temporal_bound(Pattern, Bound)    — temporal_constraint/4 bound applies
%    business_convention(Reason)       — domain-specific ordering convention
%    legal_requirement(Ref)            — regulatory or contractual ordering
%    goal_prerequisite(SubGoalId)      — required before a named sub-goal
%    object_composition(Part, Whole)   — Part must exist before Whole is used
:- multifile process_step_precedes/3.
:- dynamic   process_step_precedes/3.
:- multifile process_step_precedes/4.
:- dynamic   process_step_precedes/4.

%! process_start_step(?ProcessId, ?StepId) is nondet.
%  Declares the canonical first step of a process.  Loaded from process library
%  files via multifile.  When the priority topo sort starts (LastId=none),
%  a declared start step scores 10 — above all other source-node tie-breakers —
%  so it is always chosen first regardless of shuffled input order.
:- multifile process_start_step/2.
:- dynamic   process_start_step/2.

%! effective_step_precedes(?ProcessId, ?StepA, ?StepB) is nondet.
%  Unified accessor: true when either the 3-arity or 4-arity form declares
%  StepA precedes StepB in ProcessId.  Used by build_process_step_precedes_edges/2.
effective_step_precedes(P, A, B) :- process_step_precedes(P, A, B).
effective_step_precedes(P, A, B) :- process_step_precedes(P, A, B, _).

%! track_object_states(+Actions:list, -ObjectStates:list) is det.
%  Analyzes a list of actions and tracks the lifecycle states of all objects.
%  Returns a list of object_state(ObjectId, StateHistory) facts.
%
%  Example query:
%    ?- track_object_states([action(a1,create,alice,tool,doc,'',doc_v1),
%                           action(a2,modify,bob,editor,doc_v1,'',doc_v2)], States).
%    States = [object_state(doc, [state(creation,a1,alice)]),
%              object_state(doc_v1, [state(creation,a1,alice)]),
%              object_state(doc_v2, [state(transformation,a2,bob)])].
track_object_states(Actions, ObjectStates) :-
    % Clear previous states
    retractall(object_state(_, _)),
    % Process each action
    maplist(process_action_for_objects, Actions),
    % Collect all object states
    findall(object_state(Obj, States), 
            (object_state(Obj, States), States \= []), 
            ObjectStates).

%! process_action_for_objects(+Action:compound) is det.
%  Processes a single action to update object states.
%  
%  For each object mentioned in the action (Object, AuxObject, Result):
%  - Determines the lifecycle stage based on action pattern
%  - Updates the object's state history
process_action_for_objects(action(Id, Pattern, Actor, _Tool, Object, AuxObject, Result)) :-
    % Determine lifecycle stage for this pattern
    (lifecycle_stage(Pattern, Stage) -> true ; Stage = transformation),
    
    % Update object state (main object being acted upon)
    (Object \= '', Object \= 'unspecified' ->
        update_object_state(Object, state(Stage, Id, Actor))
    ; true),
    
    % Update auxiliary object state (if involved)
    (AuxObject \= '', AuxObject \= 'unspecified' ->
        update_object_state(AuxObject, state(Stage, Id, Actor))
    ; true),
    
    % Update result object state (if it's a new object)
    (Result \= '', Result \= 'unspecified', Result \= Object ->
        update_object_state(Result, state(creation, Id, Actor))
    ; true).

%! update_object_state(+ObjectId:atom, +NewState:compound) is det.
%  Updates the state history of an object.
%  If object doesn't exist yet, creates new state list.
%  Otherwise appends to existing state history.
update_object_state(ObjectId, NewState) :-
    (retract(object_state(ObjectId, CurrentStates)) ->
        append(CurrentStates, [NewState], UpdatedStates)
    ;   UpdatedStates = [NewState]
    ),
    asserta(object_state(ObjectId, UpdatedStates)).

%! detect_missing_object_creation(+Actions:list, -MissingCreations:list) is det.
%  Detects objects that are used but never created in the given action list.
%  Returns a list of missing_creation(ObjectId, FirstUsageAction, InferredCreation).
%
%  Example query:
%    ?- detect_missing_object_creation([action(a1,send,alice,email,message,bob,'')], Missing).
%    Missing = [missing_creation(message, a1, action(generated_id,write,alice,editor,message,'',message))].
detect_missing_object_creation(Actions, MissingCreations) :-
    track_object_states(Actions, _),
    findall(missing_creation(ObjectId, FirstAction, InferredAction),
            (find_uncreated_object(Actions, ObjectId, FirstAction),
             infer_creation_action(ObjectId, FirstAction, InferredAction)),
            MissingCreations).

%! find_uncreated_object(+Actions:list, -ObjectId:atom, -FirstUsageAction:compound) is nondet.
%  Finds objects that are used but have no creation action.
%  Succeeds for each such object, returning the first action that uses it.
find_uncreated_object(Actions, ObjectId, FirstAction) :-
    % Find an object that is used in the process
    member(Action, Actions),
    action_uses_object(Action, ObjectId),
    % Check that this object is never created in any action
    \+ object_has_creation_action(Actions, ObjectId),
    % Keep only the first usage to avoid duplicate inferred creations
    first_object_usage(Actions, ObjectId, FirstAction),
    Action == FirstAction.

%! first_object_usage(+Actions:list, +ObjectId:atom, -FirstAction:compound) is semidet.
%  Finds the first action in the process that uses ObjectId.
first_object_usage([Action|_], ObjectId, Action) :-
    action_uses_object(Action, ObjectId), !.
first_object_usage([_|Rest], ObjectId, FirstAction) :-
    first_object_usage(Rest, ObjectId, FirstAction).

%! action_uses_object(+Action:compound, ?ObjectId:atom) is nondet.
%  True if Action uses ObjectId as Object or AuxObject (but not as Result).
%  Enhanced to extract base object names and filter out actors/people.
action_uses_object(action(_, _, Actor, _, Object, AuxObject, _), ObjectId) :-
    (   % Check main object (not the actor)
        (Object \= '', Object \= 'unspecified', Object \= Actor,
         \+ is_person_name(Object),
         extract_base_object_name(Object, ObjectId))
    ;   % Check auxiliary object (not the actor, and only if it's not a person)
        (AuxObject \= '', AuxObject \= 'unspecified', AuxObject \= Actor,
         \+ is_person_name(AuxObject),
         extract_base_object_name(AuxObject, ObjectId))
    ).

%! is_person_name(+Name:atom) is semidet.
%  Heuristic to detect if a name refers to a person/actor rather than an object.
%  Only atoms can be person names; a compound slot value (e.g. an
%  `at(Holder, Location)` aux holder) is never a person, so fail cleanly rather
%  than letting atom_string/2 throw a type_error on the compound (Finding F4b).
is_person_name(Name) :-
    atom(Name),
    atom_string(Name, NameStr),
    (   % Common person names
        member(NameStr, ["alice", "bob", "charlie", "dave", "eve", "frank", 
                        "grace", "henry", "ivan", "jane", "kate", "larry",
                        "mary", "nancy", "oscar", "paul", "queen", "robert",
                        "susan", "tom", "ursula", "victor", "wendy", "xavier",
                        "yvonne", "zachary"])
    ;   % Pattern: single word starting with capital letter (common name pattern)
        atom_length(Name, Len), Len =< 15,
        atom_codes(Name, [FirstCode|RestCodes]),
        FirstCode >= 65, FirstCode =< 90,  % Capital letter
        \+ member(46, RestCodes),          % No dots (not file extension)
        \+ member(95, RestCodes)           % No underscores (not variable name)
    ).

%! extract_base_object_name(+ObjectRef:atom, -BaseName:atom) is det.
%  Extracts base object name from references like "object:state" -> "object".
extract_base_object_name(ObjectRef, BaseName) :-
    atom(ObjectRef),
    (atomic_list_concat([BaseName, _State], ':', ObjectRef) -> true ; BaseName = ObjectRef).

%! object_has_creation_action(+Actions:list, +ObjectId:atom) is semidet.
%  True if ObjectId is created by some action in the list.
%  Enhanced to consider base object names.
object_has_creation_action(Actions, ObjectId) :-
    member(action(_, Pattern, _, _, Object, _, Result), Actions),
    lifecycle_stage(Pattern, creation),
    (   % Check if this action creates the object as result
        (Result \= '', Result \= 'unspecified',
         extract_base_object_name(Result, ObjectId))
    ;   % Check if this action creates the object directly
        (Object \= '', Object \= 'unspecified',
         extract_base_object_name(Object, ObjectId))
    ).

%! infer_creation_action(+ObjectId:atom, +FirstUsageAction:compound, -InferredAction:compound) is det.
%  Infers a plausible creation action for an uncreated object.
%  Uses heuristics based on object type and first usage context.
%
%  Example:
%    Object "message" first used in "send" -> infer "write" action
%    Object "document" first used in "review" -> infer "create" action
infer_creation_action(ObjectId, FirstUsageAction, InferredAction) :-
    FirstUsageAction = action(_, Pattern, Actor, Tool, _Object, _AuxObject, _Result),
    
    % Generate unique ID for inferred action
    atom_concat('inferred_', ObjectId, BaseId),
    gensym(BaseId, InferredId),
    
    % Determine creation pattern based on object type and first usage
    infer_creation_pattern(ObjectId, Pattern, CreationPattern),
    
    % Determine creator (usually same as first user, but can be inferred)
    infer_creator(ObjectId, Actor, Pattern, Creator),
    
    % Determine creation tool
    infer_creation_tool(ObjectId, CreationPattern, Tool, CreationTool),
    
    % Build inferred action
    InferredAction = action(InferredId, CreationPattern, Creator, CreationTool, 
                           ObjectId, 'unspecified', ObjectId).

%! infer_creation_pattern(+ObjectId:atom, +FirstUsagePattern:atom, -CreationPattern:atom) is det.
%  Infers the most likely creation pattern based on object name and first usage.
infer_creation_pattern(ObjectId, FirstUsage, CreationPattern) :-
    atom_string(ObjectId, ObjectStr),
    (   % Text/document objects
        (sub_string(ObjectStr, _, _, _, "message") ; 
         sub_string(ObjectStr, _, _, _, "text") ;
         sub_string(ObjectStr, _, _, _, "document") ;
         sub_string(ObjectStr, _, _, _, "letter") ;
         sub_string(ObjectStr, _, _, _, "email")) ->
        CreationPattern = write
    ;   % Code/software objects  
        (sub_string(ObjectStr, _, _, _, "code") ;
         sub_string(ObjectStr, _, _, _, "program") ;
         sub_string(ObjectStr, _, _, _, "script") ;
         sub_string(ObjectStr, _, _, _, "software")) ->
        CreationPattern = develop
    ;   % Data/file objects
        (sub_string(ObjectStr, _, _, _, "data") ;
         sub_string(ObjectStr, _, _, _, "file") ;
         sub_string(ObjectStr, _, _, _, "record")) ->
        CreationPattern = generate
    ;   % Reports/analysis objects
        (sub_string(ObjectStr, _, _, _, "report") ;
         sub_string(ObjectStr, _, _, _, "analysis") ;
         sub_string(ObjectStr, _, _, _, "summary")) ->
        CreationPattern = prepare
    ;   % Modification context → object must have come from somewhere external
        member(FirstUsage, [simplify, modify, transform, adapt, update, refactor]) ->
        CreationPattern = transfer
    ;   % Receive context → a prior send/deliver must exist
        member(FirstUsage, [receive, accept, take, get, acquire]) ->
        CreationPattern = send
    ;   % Distribution/version objects → external transfer
        (sub_string(ObjectStr, _, _, _, "distribution") ;
         sub_string(ObjectStr, _, _, _, "version") ;
         sub_string(ObjectStr, _, _, _, "release") ;
         sub_string(ObjectStr, _, _, _, "package")) ->
        CreationPattern = transfer
    ;   % Payment / pricing objects — must be generated first
        (sub_string(ObjectStr, _, _, _, "payment") ;
         sub_string(ObjectStr, _, _, _, "price") ;
         sub_string(ObjectStr, _, _, _, "key")) ->
        CreationPattern = generate
    ;   % Based on first usage pattern (send/deliver → something was written first)
        member(FirstUsage, [send, deliver]) ->
        CreationPattern = write
    ;   member(FirstUsage, [review, approve, validate]) ->
        CreationPattern = create
    ;   member(FirstUsage, [execute, run, deploy]) ->
        CreationPattern = build
    ;   % Default creation pattern
        CreationPattern = create
    ).

%! infer_creator(+ObjectId:atom, +FirstUser:atom, +FirstUsagePattern:atom, -Creator:atom) is det.
%  Infers who likely created the object based on first user and usage pattern.
infer_creator(_ObjectId, FirstUser, FirstUsage, Creator) :-
    (   % For communication objects, sender usually creates
        member(FirstUsage, [send, deliver, forward]) ->
        Creator = FirstUser
    ;   % For review/approval, creator is usually different
        member(FirstUsage, [review, approve, validate]) ->
        Creator = 'unspecified_author'
    ;   % Default: first user is likely creator
        Creator = FirstUser
    ).

%! infer_creation_tool(+ObjectId:atom, +CreationPattern:atom, +ContextTool:atom, -CreationTool:atom) is det.
%  Infers the most appropriate tool for creating the object.
infer_creation_tool(_ObjectId, CreationPattern, ContextTool, CreationTool) :-
    (   CreationPattern = write ->
        CreationTool = text_editor
    ;   CreationPattern = develop ->
        CreationTool = ide
    ;   CreationPattern = generate ->
        CreationTool = generator
    ;   CreationPattern = build ->
        CreationTool = build_system
    ;   CreationPattern = create ->
        (ContextTool \= '', ContextTool \= 'unspecified' ->
            CreationTool = ContextTool
        ;   CreationTool = 'creation_tool'
        )
    ;   CreationTool = 'unspecified_tool'
    ).

:- module(process_library_engine_execution, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% engine_execution.pl — SEMPL models its OWN ordering pipeline as a process
% ===========================================================================
% This is the Layer-A self-model (§4 Phase 1 of docs/self_maintenance_plan.md):
% the engine's own `repair_process/2` pipeline expressed as a normalized SEMPL
% process so the engine can be asked to order/repair a description of itself.
%
% The data-flow of src/process_model.pl is modelled as a chain of informational
% objects produced and consumed by the engine's modules:
%
%   input_actions -> knowledge_trace -> gap_set
%                 -> edge_set -> causal_graph -> ordered_actions
%   gap_set       -> bridge_actions
%   ordered_actions + bridge_actions -> repaired_actions -> session_views
%
% NOTE — every object here is `informational`: the engine_execution process is
% a purely informational process. This is itself a falsifiable claim that the
% context-alignment audit (src/context_alignment_audit.pl) can check against the
% runtime-derived context (cf. §2c of the self-maintenance plan).
%
% PATTERN-COVERAGE FLAG (§4 Phase 1 / Phase 5 hardening — RESOLVED):
% several genuine engine operations previously had NO dedicated verb pattern in
% data/patterns.pl and were folded onto the closest existing pattern. Phase 5
% (F2) added dedicated verbs, so they now carry their own surface word while
% preserving the original object-lifecycle behaviour:
%   - topological *sort*  (ee7)  -> `sort`    (info_processing; lifecycle creation,
%                                              produces ordered_actions)
%   - edge *prune*        (ee6)  -> `prune`   (info_processing; lifecycle transformation)
%   - phantom-bridge *resolve/suppress* (ee10) -> `resolve` (info_processing;
%                                              lifecycle transformation)
%   - gap *detect/inspect* (ee3) -> `detect`  (info_processing; lifecycle creation,
%                                              produces gap_set)
% These are the patterns the engine once "had no word for" about itself;
% Phase 2's self_inspect:spec_gap_report/1 surfaced them and Phase 5 closed the
% gap in data/patterns.pl + data/cnl_ontology.pl (verb_pattern/2).
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, engine_execution).
process_metadata(session, engine_execution).
process_metadata(title, 'SEMPL ordering pipeline modelled as a process (self-model, Layer A)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the engine''s own repair_process pipeline as an informational process: ingest shuffled input actions, build and prune the causal graph, topologically order it, detect gaps and insert bridges, then render the session views for an analyst.').

% Terminal state: the analyst receives the rendered session views — the
% right-boundary ordering anchor for the engine's own pipeline.
process_model:process_goal(engine_execution, agent(analyst), object(session_views), state('session_views:received')).

% ee1 (receive input_actions) is the canonical first step of the pipeline.
process_model:process_start_step(engine_execution, ee1).

% ---------------------------------------------------------------------------
% Object sequence declarations — cross-chain dataflow ordering
% object_sequence(A, before, B): every step operating on object A must precede
% every step operating on object B in the engine_execution domain. These encode
% the engine's actual dataflow dependencies (the pipeline edges).
% ---------------------------------------------------------------------------

% Input actions are ingested before any knowledge is loaded or edges are built.
process_model:object_sequence(input_actions,   before, knowledge_trace,
    dataflow_dependency(ingest_before_knowledge)).
process_model:object_sequence(input_actions,   before, edge_set,
    dataflow_dependency(ingest_before_edges)).

% Knowledge trace must exist before gaps can be detected against it.
process_model:object_sequence(knowledge_trace, before, gap_set,
    dataflow_dependency(knowledge_before_gaps)).

% Edges are built before the causal graph is assembled from them.
process_model:object_sequence(edge_set,        before, causal_graph,
    dataflow_dependency(edges_before_graph)).

% The causal graph is assembled (and pruned) before it is topologically sorted.
process_model:object_sequence(causal_graph,    before, ordered_actions,
    dataflow_dependency(graph_before_sort)).

% Gaps are detected before bridge actions are synthesised to fill them.
process_model:object_sequence(gap_set,         before, bridge_actions,
    dataflow_dependency(gaps_before_bridges)).

% Both the ordered actions and the bridge actions feed the repair merge.
process_model:object_sequence(ordered_actions, before, repaired_actions,
    dataflow_dependency(order_before_repair)).
process_model:object_sequence(bridge_actions,  before, repaired_actions,
    dataflow_dependency(bridges_before_repair)).

% The repaired action set is rendered into the session views.
process_model:object_sequence(repaired_actions, before, session_views,
    dataflow_dependency(repair_before_render)).

% ---------------------------------------------------------------------------
% Same-object lifecycle constraints (object_sequence cannot express these
% because both steps operate on the SAME object). 4-arity with justification.
% ---------------------------------------------------------------------------

% The causal graph is assembled before contradictory edges are pruned.
process_model:process_step_precedes(engine_execution, ee5, ee6,
    lifecycle(assemble_before_prune)).

% The repaired set is merged before phantom bridges are filtered out.
process_model:process_step_precedes(engine_execution, ee9, ee10,
    lifecycle(merge_before_filter)).

% The views are rendered before they are published, then received.
process_model:process_step_precedes(engine_execution, ee11, ee12,
    lifecycle(render_before_publish)).
process_model:process_step_precedes(engine_execution, ee12, ee13,
    location_convergence(logs_dir, render_stage)).

% ---------------------------------------------------------------------------
% Entity ontology
% Actors are the engine's modules (system_component) plus the human analyst
% and the upstream LLM client; objects are the pipeline's informational
% artifacts.
% ---------------------------------------------------------------------------

% --- Actors (agents) ---
process_entity(llm_client,      system_component).   % upstream source of shuffled actions
process_entity(process_model,   system_component).   % orchestrator
process_entity(self_inspect,    system_component).   % gap detection
process_entity(causal_grapher,  system_component).   % build_*_edges + assembly + pruning
process_entity(topo_sorter,     system_component).   % priority_topo_sort_full
process_entity(repair_loop,     system_component).   % bridge insertion + repair merge
process_entity(visualizer,      system_component).   % session view rendering
process_entity(analyst,         individual_person).  % human consumer of the views

% --- Objects (informational artifacts of the pipeline) ---
process_entity(input_actions,    artifact).
process_entity(knowledge_trace,  artifact).
process_entity(gap_set,          artifact).
process_entity(edge_set,         artifact).
process_entity(causal_graph,     artifact).
process_entity(ordered_actions,  artifact).
process_entity(bridge_actions,   artifact).
process_entity(repaired_actions, artifact).
process_entity(session_views,    artifact).
% Work 7 B2 (2026-11-11): entities used in the step slots with no declared class
process_entity(action_loader, system_component).
process_entity(bridge_inserter, system_component).
process_entity(dot_renderer, system_component).
process_entity(edge_builder, system_component).
process_entity(edge_pruner, system_component).
process_entity(gap_detector, system_component).
process_entity(graph_assembler, system_component).
process_entity(ontology_loader, system_component).
process_entity(phantom_filter, system_component).
process_entity(png_writer, system_component).
process_entity(priority_sorter, system_component).
process_entity(repair_merger, system_component).
process_entity(review_console, system_component).

% --- Context declarations (falsifiable hypotheses; cf. §2c) ---
% Every object in the engine's own pipeline is informational.
process_entity_context(input_actions,    informational).
process_entity_context(knowledge_trace,  informational).
process_entity_context(gap_set,          informational).
process_entity_context(edge_set,         informational).
process_entity_context(causal_graph,     informational).
process_entity_context(ordered_actions,  informational).
process_entity_context(bridge_actions,   informational).
process_entity_context(repaired_actions, informational).
process_entity_context(session_views,    informational).

% ---------------------------------------------------------------------------
% Normalized steps — the engine's pipeline as action/7 rows.
% normalized_step(Id, Pattern, Actor, Tool, Object, at(Holder, Location), Result)
% ---------------------------------------------------------------------------

normalized_step(ee1,  receive,  process_model,  action_loader,    input_actions,    at(llm_client,       ingest_buffer),   'input_actions:received').
normalized_step(ee2,  generate, process_model,  ontology_loader,  knowledge_trace,  at(input_actions,    knowledge_base),  'knowledge_trace:generated').
normalized_step(ee3,  detect,   self_inspect,   gap_detector,     gap_set,          at(knowledge_trace,  analysis_stage),  'gap_set:detected').
normalized_step(ee4,  generate, causal_grapher, edge_builder,     edge_set,         at(input_actions,    graph_stage),     'edge_set:generated').
normalized_step(ee5,  generate, causal_grapher, graph_assembler,  causal_graph,     at(edge_set,         graph_stage),     'causal_graph:generated').
normalized_step(ee6,  prune,    causal_grapher, edge_pruner,      causal_graph,     at(edge_set,         graph_stage),     'causal_graph:pruned').
normalized_step(ee7,  sort,     topo_sorter,    priority_sorter,  ordered_actions,  at(causal_graph,     sort_stage),      'ordered_actions:sorted').
normalized_step(ee8,  generate, repair_loop,    bridge_inserter,  bridge_actions,   at(gap_set,          repair_stage),    'bridge_actions:generated').
normalized_step(ee9,  generate, repair_loop,    repair_merger,    repaired_actions, at(ordered_actions,  repair_stage),    'repaired_actions:generated').
normalized_step(ee10, resolve,  repair_loop,    phantom_filter,   repaired_actions, at(bridge_actions,   repair_stage),    'repaired_actions:resolved').
normalized_step(ee11, generate, visualizer,     dot_renderer,     session_views,    at(repaired_actions, render_stage),    'session_views:generated').
normalized_step(ee12, send,     visualizer,     png_writer,       session_views,    at(analyst,          logs_dir),        'session_views:sent').
normalized_step(ee13, receive,  analyst,        review_console,   session_views,    at(visualizer,       render_stage),    'session_views:received').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

:- module(process_library_engine_source, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% engine_source.pl — SEMPL models its OWN source-module load graph as a process
% ===========================================================================
% Phase III / FE-2 (docs/sempl_next_steps.md "Program-structural self-maintenance").
%
% The two earlier self-models (engine_execution, engine_maintenance) modelled
% the engine's runtime BEHAVIOUR. This one models the engine's STATIC STRUCTURE:
% the src/ + data/ modules and their use_module dependencies, as an informational
% "load" process the engine must order and repair. Bringing a module up requires
% every module it imports to be loaded first — exactly the ordering constraint
% repair_process/2 already reconstructs. Modelling the code as a process the
% engine orders is the greenfield FE-2 deliverable: self-maintenance at the
% source-structure level, not just the ontology level.
%
% Scope: the ACYCLIC dependency cone of `discovery_driver` (the top capability).
% Each module is loaded (a `generate` step producing its `<module>:loaded`
% interface object); object_sequence encodes the real use_module edges
% (dependency BEFORE dependent). The process is a pure DAG and repairs with ZERO
% bridges. Every object is `informational` (a loaded module interface).
%
% DELIBERATELY OMITTED EDGE (the finding the introspector surfaces):
% the real source has a module CYCLE — process_model imports process_ontology,
% process_ontology imports process_library_registry, and process_library_registry
% imports process_model. A load ORDER cannot satisfy a cycle, so the model breaks
% it (process_model's modelled deps are its foundational data ontologies + the
% parser only; the process_model -> process_ontology back-edge is left out). The
% companion introspector src/source_inspect.pl detects that real cycle from the
% actual source and queues it as a human-gated source-structure amendment. The
% engine modelling its own code found a real structural gap in that code —
% the FE-2 analogue of engine_execution surfacing the needs_presort gap.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, engine_source).
process_metadata(session, engine_source).
process_metadata(title, 'SEMPL source-module load graph modelled as a process (self-model, FE-2)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the engine''s own source-module dependency graph as an informational load process: load each data ontology and source module in an order that respects its use_module dependencies, bringing the top-level Discovery Driver capability up last.').

% Terminal state: the top capability (discovery_driver) is loaded — the
% right-boundary anchor of the load process.
process_model:process_goal(engine_source, agent(module_loader), object(discovery_driver), state('discovery_driver:loaded')).

% es1 (load agent_classes) is a canonical foundational first step.
process_model:process_start_step(engine_source, es1).

% ---------------------------------------------------------------------------
% Object sequence declarations — the real use_module dependency edges.
% object_sequence(Dep, before, Dependent): the dependency module must load
% before the module that imports it. These ARE the code's load-order constraints.
% ---------------------------------------------------------------------------

% process_model depends on the foundational data ontologies + the parser.
process_model:object_sequence(agent_classes,          before, process_model, code_dependency(uses(process_model, agent_classes))).
process_model:object_sequence(cnl_ontology,           before, process_model, code_dependency(uses(process_model, cnl_ontology))).
process_model:object_sequence(location_ontology,      before, process_model, code_dependency(uses(process_model, location_ontology))).
process_model:object_sequence(object_ontology,        before, process_model, code_dependency(uses(process_model, object_ontology))).
process_model:object_sequence(patterns,               before, process_model, code_dependency(uses(process_model, patterns))).
process_model:object_sequence(time_ontology,          before, process_model, code_dependency(uses(process_model, time_ontology))).
process_model:object_sequence(tool_ontology,          before, process_model, code_dependency(uses(process_model, tool_ontology))).
process_model:object_sequence(transition_signatures,  before, process_model, code_dependency(uses(process_model, transition_signatures))).
process_model:object_sequence(natural_language_parser, before, process_model, code_dependency(uses(process_model, natural_language_parser))).

% The registry is built on process_model.
process_model:object_sequence(process_model, before, process_library_registry, code_dependency(uses(process_library_registry, process_model))).

% explain is built on the registry and process_model.
process_model:object_sequence(process_library_registry, before, explain, code_dependency(uses(explain, process_library_registry))).
process_model:object_sequence(process_model,            before, explain, code_dependency(uses(explain, process_model))).

% The Driver's request/adapter chain.
process_model:object_sequence(cnl_ontology,     before, discovery_request, code_dependency(uses(discovery_request, cnl_ontology))).
process_model:object_sequence(discovery_request, before, llm_adapter,      code_dependency(uses(llm_adapter, discovery_request))).

% The Discovery Driver depends on the whole chain — loaded last.
process_model:object_sequence(agent_classes,     before, discovery_driver, code_dependency(uses(discovery_driver, agent_classes))).
process_model:object_sequence(cnl_ontology,      before, discovery_driver, code_dependency(uses(discovery_driver, cnl_ontology))).
process_model:object_sequence(discovery_request, before, discovery_driver, code_dependency(uses(discovery_driver, discovery_request))).
process_model:object_sequence(explain,           before, discovery_driver, code_dependency(uses(discovery_driver, explain))).
process_model:object_sequence(llm_adapter,       before, discovery_driver, code_dependency(uses(discovery_driver, llm_adapter))).
process_model:object_sequence(methods_ontology,  before, discovery_driver, code_dependency(uses(discovery_driver, methods_ontology))).
process_model:object_sequence(process_model,     before, discovery_driver, code_dependency(uses(discovery_driver, process_model))).

% ---------------------------------------------------------------------------
% Entity ontology
% Actor is the module loader (system_component); every object is a loaded
% module interface (informational artifact).
% ---------------------------------------------------------------------------

process_entity(module_loader, system_component).

process_entity(agent_classes,            artifact).
process_entity(cnl_ontology,             artifact).
process_entity(location_ontology,        artifact).
process_entity(object_ontology,          artifact).
process_entity(patterns,                 artifact).
process_entity(time_ontology,            artifact).
process_entity(tool_ontology,            artifact).
process_entity(transition_signatures,    artifact).
process_entity(natural_language_parser,  artifact).
process_entity(methods_ontology,         artifact).
process_entity(process_model,            artifact).
process_entity(process_library_registry, artifact).
process_entity(explain,                  artifact).
process_entity(discovery_request,        artifact).
process_entity(llm_adapter,              artifact).
process_entity(discovery_driver,         artifact).
% Work 7 B2 (2026-11-11): entities used in the step slots with no declared class
process_entity(use_module, system_component).

% Every loaded module interface is informational.
process_entity_context(agent_classes,            informational).
process_entity_context(cnl_ontology,             informational).
process_entity_context(location_ontology,        informational).
process_entity_context(object_ontology,          informational).
process_entity_context(patterns,                 informational).
process_entity_context(time_ontology,            informational).
process_entity_context(tool_ontology,            informational).
process_entity_context(transition_signatures,    informational).
process_entity_context(natural_language_parser,  informational).
process_entity_context(methods_ontology,         informational).
process_entity_context(process_model,            informational).
process_entity_context(process_library_registry, informational).
process_entity_context(explain,                  informational).
process_entity_context(discovery_request,        informational).
process_entity_context(llm_adapter,              informational).
process_entity_context(discovery_driver,         informational).

% ---------------------------------------------------------------------------
% Normalized steps — each module load as an action/7 row.
% normalized_step(Id, Pattern, Actor, Tool, Object, at(Holder, Location), Result)
% `generate` = creation: loading a module produces its interface. The Aux holder
% names a primary dependency (or the loader itself, for foundational leaves).
% ---------------------------------------------------------------------------

% Foundational leaves (data ontologies + parser): no source dependencies.
normalized_step(es1,  generate, module_loader, use_module, agent_classes,           at(module_loader, load_stage), 'agent_classes:loaded').
normalized_step(es2,  generate, module_loader, use_module, cnl_ontology,            at(module_loader, load_stage), 'cnl_ontology:loaded').
normalized_step(es3,  generate, module_loader, use_module, location_ontology,       at(module_loader, load_stage), 'location_ontology:loaded').
normalized_step(es4,  generate, module_loader, use_module, object_ontology,         at(module_loader, load_stage), 'object_ontology:loaded').
normalized_step(es5,  generate, module_loader, use_module, patterns,                at(module_loader, load_stage), 'patterns:loaded').
normalized_step(es6,  generate, module_loader, use_module, time_ontology,           at(module_loader, load_stage), 'time_ontology:loaded').
normalized_step(es7,  generate, module_loader, use_module, tool_ontology,           at(module_loader, load_stage), 'tool_ontology:loaded').
normalized_step(es8,  generate, module_loader, use_module, transition_signatures,   at(module_loader, load_stage), 'transition_signatures:loaded').
normalized_step(es9,  generate, module_loader, use_module, natural_language_parser, at(module_loader, load_stage), 'natural_language_parser:loaded').
normalized_step(es10, generate, module_loader, use_module, methods_ontology,        at(module_loader, load_stage), 'methods_ontology:loaded').

% Core: process_model on the foundational ontologies.
normalized_step(es11, generate, module_loader, use_module, process_model,            at(cnl_ontology,   load_stage), 'process_model:loaded').
% Registry on process_model.
normalized_step(es12, generate, module_loader, use_module, process_library_registry, at(process_model,  load_stage), 'process_library_registry:loaded').
% Explain on registry + process_model.
normalized_step(es13, generate, module_loader, use_module, explain,                  at(process_library_registry, load_stage), 'explain:loaded').
% Driver request/adapter chain.
normalized_step(es14, generate, module_loader, use_module, discovery_request,        at(cnl_ontology,      load_stage), 'discovery_request:loaded').
normalized_step(es15, generate, module_loader, use_module, llm_adapter,              at(discovery_request, load_stage), 'llm_adapter:loaded').
% Top capability — loaded last.
normalized_step(es16, generate, module_loader, use_module, discovery_driver,         at(process_model,     load_stage), 'discovery_driver:loaded').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

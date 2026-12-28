% slot_types.pl — the semantic type of each slot of a step (Work 7 B2, L3 declarations)
%
% docs/sempl_next_steps.md, "Work 7 step 2", B2 (pre-registered 2026-11-11);
% ../AIFramework/9-Work6_SleepOnIt_Directions.md §0B S1 ("an actor is something that
% can act; a result is produced before it is used").
%
% A step is action(Id, Verb, Actor, Tool, Object, Aux, Result). Resolution treats the
% seven arguments alike; these facts say what may fill each one. The checker
% (src/semantic/slot_types.pl) reads them and reports violations. Nothing in the engine
% calls the checker: these declarations add knowledge, not behaviour.
%
% Exported:
%   slot_rule(?Rule, ?Slot, ?Statement)   the nine rules, T1..T9
%   party_class(?Class)                   classes whose members act
%   instrument_class(?Class)              classes a tool may belong to (besides the actor)
%   first_use_verb(?Verb)                 verbs that may introduce an object

:- module(slot_type_rules, [slot_rule/3, party_class/1, instrument_class/1, first_use_verb/1,
                            first_use_lifecycle/1]).
:- use_module('../src/sempl_paths').
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2, movement_direction/2]).

slot_rule(t1, verb,   'the verb has an L3 fundamental (verb_declared)').
slot_rule(t2, actor,  'the actor''s class is an L3 agent class other than artifact (actor_can_act)').
slot_rule(t3, tool,   'the tool is the actor, or of an instrument class; a person or organisation is not another actor''s tool (tool_is_instrument)').
slot_rule(t4, object, 'the object is not a party (object_is_not_party)').
slot_rule(t5, aux,    'a movement''s counterpart is a party, none, at(Party, Location) or at(Object, Stage) (movement_counterpart)').
slot_rule(t6, entity, 'every entity in the actor, tool, object and aux slots has a declared class (entity_typed)').
slot_rule(t7, entity, 'every declared class is an L3 agent class type (class_in_taxonomy)').
slot_rule(t8, result, 'the result names the step''s object, or an entity a declared convention relates to it (result_names_object)').
slot_rule(t9, object, 'in declared order, an object first appears in a creation or a receiving movement (produced_before_used)').

party_class(individual_person).
party_class(organization).
party_class(system_component).
party_class(unspecified_agent).
party_class(celestial_body).      % approved 2026-11-11 (B2 triage: one root cause, 33 findings)

instrument_class(system_component).
instrument_class(artifact).
instrument_class(unspecified_agent).
instrument_class(tool).            % an entity known to tool_ontology

%  A creation produces an object; a receiving movement brings one in from outside.
first_use_verb(V) :- verb_pattern(V, creation).
first_use_verb(V) :- verb_pattern(V, movement), movement_direction(V, receptor).
first_use_verb(V) :- verb_pattern(V, perception).
%  T9 revision, approved by the human 2026-11-11 (B2 triage: 15 false alarms). Source
%  movements produce objects (library convention: generate/transfer/send), and so does
%  any verb whose effect on its object the lifecycle layer declares a creation
%  (detect, sort, test, integrate: process_model:object_lifecycle_pattern/3; the
%  checker reads that layer, see first_use_lifecycle/1).
first_use_verb(V) :- verb_pattern(V, movement), movement_direction(V, source).
first_use_lifecycle(creation).

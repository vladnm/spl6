% b1_l3_concepts.pl — Work 7 B1: the L3 concepts a vocabulary term may map to.
%   swipl scripts/work7/b1_l3_concepts.pl   -> records/work7/b1/l3_concepts.tsv
% One row per concept: Family <TAB> Concept <TAB> Note. Deterministic (sorted).
:- use_module('../../src/sempl_paths').
:- use_module(sempl_data(cnl_ontology)).
:- use_module(sempl_data(outcome_space)).
:- use_module(sempl_data(condition_kinds)).
:- use_module(sempl_data(agent_classes)).
:- use_module(sempl_data(tool_ontology)).
:- use_module(sempl_data(time_ontology)).
:- use_module(sempl_data(location_ontology)).
:- use_module(sempl(process_model), [object_lifecycle_pattern/3]).

row(fundamental, F, '') :- fundamental_pattern(F).
row(verb, V, F) :- verb_pattern(V, F).
row(movement_direction, D, '') :- movement_direction(_, D).
row(decision_gate_mode, M, V) :- decision_gate_mode(V, M).
row(disposition_state, S, '') :- disposition_state(S).
row(agent_class_type, T, '') :- agent_class_type(T).
row(artifact_class, C, '') :- artifact_class(C).
row(result_type, T, V) :- result_type(V, T).
row(lifecycle_stage, S, '') :- object_lifecycle_pattern(_, S, _).
row(role, R, N) :- member(R-N, [agent-'who acts', object-'what is acted on',
    result-'what a creation produces', instrument-'the tool, when not the actor',
    recipient-'party handed to, or whose work is decided or reviewed',
    sender-'party handed from', input-'object a creation is made from',
    reference-'object compared against',
    authorization-'the decision (by another actor) that authorised a creation from its input',
    membership-'agent placed in an organisation', post-'agent holds a position',
    reporting_line-'decider and preparer related by reporting',
    decision_authority-'authority to decide a kind of matter']).
row(custody_family, F, N) :- member(F-N, [orphan-'object created and never used',
    dead_end-'object only looked at', custody_without_authority-'controller prepared what it approves, or never held it',
    copy_versus_transfer-'sender acting on what it has sent',
    provenance-'sensitive output from an input nobody attested after its last modifier',
    attestation-'a review or check that vouches for an object']).
row(outcome_state, S, F) :- alternative_outcome(F, S, _, _).
row(outcome_state, S, P) :- pattern_alternative_outcome(P, S, _, _).
row(condition, C, K) :- ( alternative_outcome(_, _, C, _) ; pattern_alternative_outcome(_, _, C, _) ),
    ( registry_condition_kind(C, K) -> true ; K = '' ).
row(condition_kind, K, D) :- condition_kind(K, D).
row(handling_class, H, '') :- handling_class(H).
row(agent_class, C, '') :- agent_class(_, C).
row(tool_class, C, '') :- tool_class(_, C).
row(tool_capability, Cap, '') :- tool_capability(_, Cap).
row(temporal_constraint_type, T, '') :- temporal_constraint_type(T).
row(location_type, T, '') :- location_type(_, T).
row(part_whole, hasPart, 'object composition (object_ontology)').
row(process_model, step, 'one declared step: action/7 (the step a process prescribes)').
row(process_model, declared_process, 'the declared process: its steps, objects, order and branches (a plan)').

main :-
    setof(F-C-N, row(F, C, N), Rows),
    sempl_path('records/work7/b1/l3_concepts.tsv', Out),
    setup_call_cleanup(open(Out, write, S),
        ( format(S, "family\tconcept\tnote~n", []),
          forall(member(F-C-N, Rows), format(S, "~w\t~w\t~w~n", [F, C, N])) ),
        close(S)),
    length(Rows, Len), format("~w L3 concept rows~n", [Len]).
:- initialization(main, main).

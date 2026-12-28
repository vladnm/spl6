% test_explain.pl
%
% Phase 6B deliverable (self_maintenance_plan.md §2d): explainability-as-derivation.
%
% Validates that the read-only explain layer faithfully projects the engine's OWN
% constraint families into a step-by-step account, distinguishes bridges, asserts
% nothing into the live ontology, and that the counterfactual probe shows the
% explanation and the recovered order changing together (faithfulness).

:- use_module('../src/sempl_paths').
:- use_module(library(plunit)).
:- use_module(library(lists), [memberchk/2, member/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(sempl(explain), [
    explain_process/2,
    explain_action/3,
    why/2,
    explain_amendment/2,
    explain_counterfactual/3
]).
:- use_module('../data/proposed_amendments', []).
:- use_module('../data/transition_signatures', [transition_signature/3]).
:- use_module('../data/cnl_ontology', [verb_pattern/2]).

:- begin_tests(explain).

% The headline figure: the engine narrates its OWN governance gate — em6 (commit)
% is placed after em4 (approve) by the workflow-gate constraint on the same object.
test(engine_maintenance_explains_its_own_approval_gate) :-
    once((
        explain_process(engine_maintenance, Explanations),
        member(explanation(em6, _, _, _, Constraints), Explanations),
        memberchk(constraint(workflow_gate, em4, _Weight,
                             gate_requires_approval_before_use(proposed_amendment)),
                  Constraints)
    )).

% why/2 is a conversational alias for explain_process/2.
test(why_is_alias_for_explain_process) :-
    once((
        why(engine_maintenance, A),
        explain_process(engine_maintenance, B),
        A == B
    )).

% Entry-point steps have no incoming ordering constraints.
test(entry_point_action_has_no_incoming_constraints) :-
    once((
        explain_process(engine_maintenance, Explanations),
        member(explanation(em1, _, _, _, Constraints), Explanations),
        Constraints == []
    )).

% Repair-introduced bridges are labelled distinctly from original steps.
test(bridges_are_labelled_distinctly_from_originals) :-
    once((
        explain_process(engine_maintenance, Explanations),
        % At least one original step.
        member(explanation(_, _, _, original, _), Explanations),
        % At least one bridge, carrying its pattern/object/result.
        member(explanation(_, _, _, bridge(Pattern, Object, _Result), _), Explanations),
        Pattern == send, Object == proposed_amendment
    )).

% The explanation is a pure projection: running it does not mutate the live
% ontology registries (mirrors proposed_amendments asserts_nothing invariant).
test(explain_asserts_nothing_into_live_ontology) :-
    once((
        aggregate_all(count, transition_signature(_, _, _), Sig0),
        aggregate_all(count, verb_pattern(_, _), Verb0),
        explain_process(engine_execution, _),
        explain_process(engine_maintenance, _),
        aggregate_all(count, transition_signature(_, _, _), Sig1),
        aggregate_all(count, verb_pattern(_, _), Verb1),
        Sig0 =:= Sig1,
        Verb0 =:= Verb1
    )).

% explain_process is deterministic / idempotent.
test(explain_process_is_deterministic) :-
    once((
        explain_process(engine_execution, A),
        explain_process(engine_execution, B),
        A == B
    )).

% Counterfactual faithfulness: removing a constraint source (ee1) makes BOTH its
% dependent justifications disappear AND the recovered order change — together.
test(counterfactual_drop_changes_constraints_and_order_together) :-
    once((
        explain_counterfactual(engine_execution, ee1,
                               counterfactual(ee1, Lost, order(Before), order(After))),
        Lost \== [],
        forall(member(lost(_, constraint(_, PredId, _, _)), Lost), PredId == ee1),
        Before \== After,
        \+ memberchk(ee1, After)
    )).

% Self-modification is self-explaining: a proposed amendment's provenance/3 is
% projected as the reason the engine proposed the change.
test(amendment_provenance_is_projected, [setup(assert_synthetic_amendment),
                                         cleanup(retract_synthetic_amendment)]) :-
    explain_amendment(test_synthetic_amendment,
                      amendment_explanation(test_synthetic_amendment, pattern_mapping,
                                            verb_pattern(detect, info_processing),
                                            proposed_because(test_source, test_evidence,
                                                             test_justification))).

assert_synthetic_amendment :-
    assertz(proposed_amendments:proposed_amendment(
                test_synthetic_amendment, pattern_mapping,
                verb_pattern(detect, info_processing),
                provenance(test_source, test_evidence, test_justification))).

retract_synthetic_amendment :-
    retractall(proposed_amendments:proposed_amendment(test_synthetic_amendment, _, _, _)).

:- end_tests(explain).

run_explain_tests :-
    run_tests(explain).

% test_methods_ontology.pl
%
% Discovery Phase — D8: the methods ontology (method-as-instrument). Validates
% that each method expands into a well-ordered action/7 sub-chain the engine
% repairs with zero bridges, that analogy is encoded end-to-end, that no method
% mints a new verb, that several candidate methods compete for one situation
% (process variability), and that the Discovery Driver hook surfaces a missing
% step (via the engine's own repair) and formulates the question for it.

:- module(test_methods_ontology,
          [run_methods_ontology_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module('../data/methods_ontology').
:- use_module('../data/cnl_ontology', [verb_pattern/2]).
:- use_module(sempl(process_model), [repair_process/2]).

run_methods_ontology_tests :-
    run_tests(methods_ontology).

% The synthesised bridges a repair inserts into Partial (actions present after
% repair but not before).
repair_bridges(Partial, Bridges) :-
    repair_process(Partial, Repaired),
    findall(action(Id, V, A, T, O, X, Res),
            ( member(action(Id, V, A, T, O, X, Res), Repaired),
              \+ member(action(Id, V, A, T, O, X, Res), Partial) ),
            Bridges).

:- begin_tests(methods_ontology).

% Every registered method has a situation, a description, a maturity and a
% skeleton.
test(every_method_is_well_formed) :-
    all_methods(Ids),
    assertion(Ids \== []),
    forall(member(Id, Ids),
           ( assertion(methods_ontology:method(Id, _, _)),
             assertion(methods_ontology:method_maturity(Id, _)),
             assertion(methods_ontology:method_skeleton(Id, _)) )).

% analogy is the end-to-end headline method.
test(analogy_is_end_to_end) :-
    assertion(methods_ontology:method_maturity(analogy, end_to_end)),
    once(methods_ontology:method_skeleton(analogy, Chain)),
    assertion(Chain == [compare, detect, review]).

% Every method expands into a sub-chain that the engine repairs with NO bridges
% (each is authored well-ordered: every consumed object is produced upstream).
test(every_method_expands_and_repairs_clean) :-
    all_methods(Ids),
    forall(member(Id, Ids),
           ( methods_ontology:method_actions(Id, probe, Actions),
             assertion(Actions \== []),
             repair_process(Actions, Repaired),
             length(Actions, N),
             length(Repaired, N) )).

% D8 mints no new verbs: every verb across every expansion is a real
% cnl_ontology verb_pattern/2.
test(methods_mint_no_new_verbs) :-
    all_methods(Ids),
    forall(member(Id, Ids),
           ( methods_ontology:method_verbs(Id, Verbs),
             forall(member(V, Verbs), assertion(verb_pattern(V, _))) )).

% Process variability: several candidate methods compete for one situation (the
% competing hypotheses the D2 sandbox arbitrates).
test(situation_has_competing_candidate_methods) :-
    candidate_methods(explain_observation, Ms),
    assertion(memberchk(analogy, Ms)),
    assertion(memberchk(elimination, Ms)),
    assertion(( length(Ms, L), L >= 2 )),
    candidate_methods(test_dependency, Ms2),
    assertion(memberchk(counterfactual, Ms2)),
    assertion(memberchk(limiting_case, Ms2)).

% Discovery Driver hook: a method missing its input producer drives the engine's
% repair to synthesise the missing step, and driver_question/3 formulates the
% precise question for it.
test(driver_hook_surfaces_and_questions_missing_step) :-
    incomplete_method_expansion(analogy, moon, Partial),
    repair_bridges(Partial, Bridges),
    assertion(Bridges \== []),
    % the missing step is the producer of the consumed-but-unproduced object
    once(( member(action(_, create, _, _, MissingObj, _, _), Bridges)
         ; member(action(_, generate, _, _, MissingObj, _, _), Bridges) )),
    assertion(MissingObj == moon_source_case),
    driver_question(analogy, step(compare, MissingObj), Question),
    assertion(atom(Question)),
    assertion(sub_atom(Question, _, _, _, 'moon_source_case')).

% ---------------------------------------------------------------------------
% FE-3: composite methods (a method that references other methods)
% ---------------------------------------------------------------------------

% Composites are registered and separate from the base method set (they have no
% single skeleton, so they are deliberately NOT in all_methods/1).
test(composites_are_registered) :-
    composite_methods(Cs),
    assertion(memberchk(analogy_then_elimination, Cs)),
    assertion(memberchk(deep_reasoning, Cs)),
    all_methods(Base),
    forall(member(C, Cs), assertion(\+ memberchk(C, Base))).

% Every composite expands into ONE connected sub-chain the engine repairs with
% zero bridges (the threaded hand-off keeps every consumed object produced).
test(every_composite_expands_and_repairs_clean) :-
    composite_methods(Cs),
    assertion(Cs \== []),
    forall(member(C, Cs),
           ( methods_ontology:method_actions(C, probe, Actions),
             assertion(Actions \== []),
             repair_process(Actions, Repaired),
             length(Actions, N),
             length(Repaired, N) )).

% Composition mints no new verbs: every verb is one of its sub-methods' real verbs.
test(composites_mint_no_new_verbs) :-
    composite_methods(Cs),
    forall(member(C, Cs),
           ( methods_ontology:method_verbs(C, Verbs),
             forall(member(V, Verbs), assertion(verb_pattern(V, _))) )).

% A NESTED composite (a composite whose sub is itself a composite) expands and
% repairs clean — recursion works and terminates.
test(nested_composite_expands_and_repairs_clean) :-
    once(methods_ontology:method_actions(deep_reasoning, probe, Actions)),
    length(Actions, N),
    assertion(N >= 11),
    repair_process(Actions, Repaired),
    length(Repaired, N).

% Bounded recursion: a cyclic composition FAILS (terminates) rather than looping.
test(cyclic_composition_terminates_safely) :-
    assertz(methods_ontology:method_composition(fe3_cycle, [fe3_cycle])),
    ( catch(methods_ontology:method_actions(fe3_cycle, probe, _), _, fail)
    ->  Outcome = unexpected_success
    ;   Outcome = failed_bounded ),
    retract(methods_ontology:method_composition(fe3_cycle, [fe3_cycle])),
    assertion(Outcome == failed_bounded).

:- end_tests(methods_ontology).

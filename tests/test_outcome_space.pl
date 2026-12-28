% test_outcome_space.pl — Phase XIII / P13-B regression suite (data/outcome_space.pl)
%
% Registry hygiene for the outcome space: every fundamental type has alternative
% outcomes, every alternative names a described condition and a whitelisted
% handling class. Standalone (like the other Phase VI–XII harnesses):
%   swipl -q -g "consult('tests/test_outcome_space'),(run_outcome_space_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_outcome_space, [run_outcome_space_tests/0]).

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module('../data/cnl_ontology', [verb_pattern/2]).
:- use_module('../data/outcome_space').

run_outcome_space_tests :- run_tests(outcome_space).

:- begin_tests(outcome_space).

test(every_fundamental_type_has_alternative_outcomes) :-
    setof(F, P^verb_pattern(P, F), Fs),
    forall(member(F, Fs), once(alternative_outcome(F, _, _, _))).

test(every_alternative_has_a_whitelisted_handling_class) :-
    forall(alternative_outcome(_, _, _, H), handling_class(H)),
    forall(pattern_alternative_outcome(_, _, _, H), handling_class(H)).

test(every_condition_is_described) :-
    forall(( alternative_outcome(_, _, C, _) ; pattern_alternative_outcome(_, _, C, _) ),
           once(condition_description(C, _))).

test(pattern_specific_outcomes_use_registered_verbs) :-
    forall(pattern_alternative_outcome(P, _, _, _), verb_pattern(P, _)).

test(receiving_patterns_are_movement_verbs) :-
    forall(receiving_pattern(P), verb_pattern(P, movement)).

test(only_retry_and_correct_rejoin_the_process) :-
    findall(H, handling_rejoins(H), Hs),
    msort(Hs, [correct, retry]).

test(no_state_is_registered_twice_for_one_type) :-
    forall(alternative_outcome(F, S, _, _),
           aggregate_all(count, alternative_outcome(F, S, _, _), 1)).

:- end_tests(outcome_space).

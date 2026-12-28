% test_goal_operators.pl — Work 6 S2: goal manipulation as named operators
%
% docs/sempl_next_steps.md, "Work 6 declarative tasks S2–S5", S2. The full seeded table is
% scripts/work6/s2_operators_benchmark.pl (records/work6/s2/results.md); these tests lock
% its acceptance results and the operators' admission discipline.
%   swipl -q -g "consult('tests/test_goal_operators'),(run_goal_operators_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_goal_operators, [run_goal_operators_tests/0]).
:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(problem_definition)).
:- use_module(sempl(attempt_controller)).
:- use_module(sempl(goal_operators)).
:- use_module(sempl(revision_gate), [reset_revision_decisions/0]).

seed(s2_misspec,     explain_observation,   s2_misspec_diagnosis,        [],                                          s2_misspec_inference).
seed(s2_relax,       explain_observation,   s2_relax_inference,          [excluded_method(analogy)],                  s2_relax_inference).
seed(s2_generalise,  explain_bird_sighting, s2_generalise_inference,     [],                                          s2_generalise_inference).
seed(s2_specialise,  explain_observation,   s2_specialise_s2_conclusion, [],                                          s2_specialise_s2_conclusion).
seed(s2_gen_replace, explain_bird_sighting, s2_gen_replace_diagnosis,    [],                                          s2_gen_replace_inference).
seed(s2_spec_relax,  explain_observation,   s2_spec_relax_s2_conclusion, [excluded_method(analogy_then_elimination)], s2_spec_relax_s2_conclusion).

with_fixture(Goal) :-
    setup_call_cleanup(( assertz(goal_operators:situation_broader(explain_bird_sighting, explain_observation)),
                         assertz(goal_operators:situation_broader(explain_and_confirm, explain_observation)),
                         assertz(goal_operators:situation_broader(interpret_bird_song, animal_behaviour)) ),
                       once(Goal),
                       retractall(goal_operators:situation_broader(_, _))).

genuine(Id, G, Opts) :-
    reset_problem_definitions, reset_revision_decisions,
    seed(Id, S, E, C, True), define_problem(Id, S, E, C, []),
    call(G, Id, Opts, Out), controller_status(Out, solved(_, _, _)),
    current_version(Id, V), problem_definition_at(Id, V, record(_, expected(True), _, _)).

run_goal_operators_tests :- run_tests(goal_operators).

:- begin_tests(goal_operators).

test(the_operators_policy_genuinely_solves_every_seed) :-
    with_fixture(forall(seed(Id, _, _, _, _), genuine(Id, run_controller, [operators]))).

test(replace_expected_alone_genuinely_solves_at_most_half) :-
    with_fixture(aggregate_all(count, ( seed(Id, _, _, _, _), genuine(Id, run_problem_only_retry, []) ), N)),
    N =< 3, N == 1.

test(an_unsolvable_seed_escalates_and_generalise_is_refused) :-
    with_fixture(( reset_problem_definitions, reset_revision_decisions,
                   define_problem(s2_unsolvable, interpret_bird_song, x, [], []),
                   run_controller(s2_unsolvable, [operators], Out),
                   controller_status(Out, escalated(operator_refused(generalise, broader_has_no_candidates(animal_behaviour)))) )).

test(a_proposal_asserts_nothing_until_adopted) :-
    reset_problem_definitions, define_problem(p, explain_observation, p_x, [excluded_method(analogy)], []),
    propose(relax(excluded_method(analogy)), p, 1, Pr), current_version(p, 1),
    admit(Pr, none, admitted(_)), current_version(p, 1),
    adopt(Pr, none, revised(2, _)), problem_definition_at(p, 2, record(_, _, constraints([]), _)),
    problem_definition_at(p, 1, record(_, _, constraints([excluded_method(analogy)]), _)).

test(a_relax_that_blocks_nothing_is_refused) :-
    reset_problem_definitions, define_problem(q, explain_observation, q_x, [excluded_method(no_such_method)], []),
    propose(relax(excluded_method(no_such_method)), q, 1, Pr),
    adopt(Pr, none, refused(blocks_nothing(_))), current_version(q, 1).

test(open_slot_accepts_any_verified_conclusion) :-
    reset_problem_definitions, reset_revision_decisions, define_problem(o, explain_observation, o_x, [], []),
    propose(open_slot, o, 1, Pr), adopt(Pr, analogy, revised(2, _)),
    run_attempt(o, 2, analogy, verified(_)).

test(revise_declaration_is_never_adopted_by_the_operators) :-
    Pr = proposal(revise_declaration(k, f1, f2, gt, []), r, 1, record(a, b, c, d)),
    adopt(Pr, none, refused(human_decision)).

test(the_default_controller_is_unchanged_on_a_constraint_free_problem) :-
    reset_problem_definitions, reset_revision_decisions,
    define_problem(d, explain_observation, d_diagnosis, [], []),
    run_controller(d, [], Out), controller_status(Out, solved(d, 2, analogy)).

:- end_tests(goal_operators).

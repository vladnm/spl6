% test_emergence_watch.pl — Phase XXI W5-E (src/emergence_watch.pl)
%
% Every indicator classifies a seeded POSITIVE and a seeded NEGATIVE event log
% correctly; the baseline over the natural record is locked (zeros reported as
% zeros) and byte-stable.
% Standalone:
%   swipl -q -g "consult('tests/test_emergence_watch'),(run_emergence_watch_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_emergence_watch, [run_emergence_watch_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(emergence_watch)).


run_emergence_watch_tests :- run_tests(emergence_watch).

:- begin_tests(emergence_watch).

test(unprompted_frontier_reduction) :-
    indicator(unprompted_frontier_reduction,
              [adoption(x, d, global, k, origin(epistemic_drive(probe1)), decision(r), attempts(1))], count(1, [x])),
    indicator(unprompted_frontier_reduction,
              [adoption(x, d, global, k, origin(s6_evidence(e)), decision(r), attempts(1))], count(0, [])).

test(cross_domain_lift) :-
    indicator(cross_domain_lift, [lift(c1, b, run, 5, 3, changed([a]))], count(1, [c1-b])),
    indicator(cross_domain_lift, [adoption(x, d, domain(a), k, origin(o), decision(r), attempts(1))], count(0, [])).

test(compounding_needs_five_counts_and_a_falling_slope) :-
    Falling = [adoption(a, d, g, k, origin(o), decision(r), attempts(9)), adoption(b, d, g, k, origin(o), decision(r), attempts(7)),
               adoption(c, d, g, k, origin(o), decision(r), attempts(5)), adoption(e, d, g, k, origin(o), decision(r), attempts(3)),
               adoption(f, d, g, k, origin(o), decision(r), attempts(1))],
    indicator(compounding, Falling, slope(S, 5)), S < 0,
    Rising = [adoption(a, d, g, k, origin(o), decision(r), attempts(1)), adoption(b, d, g, k, origin(o), decision(r), attempts(3)),
              adoption(c, d, g, k, origin(o), decision(r), attempts(5)), adoption(e, d, g, k, origin(o), decision(r), attempts(7)),
              adoption(f, d, g, k, origin(o), decision(r), attempts(9))],
    indicator(compounding, Rising, slope(S2, 5)), S2 > 0,
    indicator(compounding, [adoption(a, d, g, k, origin(o), decision(r), attempts(2))], undefined(_)).

test(second_order_surprise) :-
    indicator(second_order_surprise, [assumption_flag(f1, fact, annotated(false), human(confirmed))], count(1, [f1])),
    indicator(second_order_surprise, [assumption_flag(f1, fact, annotated(true), human(confirmed)),
                                      assumption_flag(f2, fact, annotated(false), human(rejected))], count(0, [])).

test(question_revision) :-
    indicator(question_revision, [controller(p1, [refine_problem_definition, verify], solved(true), new_method(false))], count(1, [p1])),
    indicator(question_revision, [controller(p1, [construct_next_method, verify], solved(true), new_method(true)),
                                  controller(p2, [refine_problem_definition], solved(false), new_method(false))], count(0, [])).

test(outcome_to_condition) :-
    indicator(outcome_to_condition, [outcome_adoption(o1, sibling_free(true), q(5, 4))], count(1, [o1])),
    indicator(outcome_to_condition, [outcome_adoption(o1, sibling_free(false), q(5, 4)),
                                     outcome_adoption(o2, sibling_free(true), q(4, 5))], count(0, [])).

test(stability_under_gate) :-
    E = adoption(x, d, global, k, origin(o), decision(r), attempts(1)),
    indicator(stability_under_gate, [E], holds(true, 1)),
    indicator(stability_under_gate, [E, gate_breach(E)], holds(false, 1)).

test(the_natural_baseline_is_locked) :-
    natural_log(Es), watch_report(Es, R),
    R == [ind(unprompted_frontier_reduction, count(0, [])),
          ind(cross_domain_lift, count(0, [])),
          ind(compounding, undefined(attempt_counts_recorded(1, needed(5)))),
          ind(second_order_surprise, count(0, [])),
          ind(question_revision, count(0, [])),
          ind(outcome_to_condition, count(0, [])),
          ind(stability_under_gate, holds(true, 9))].   % 6 before the Phase XX fixes a7-a9

test(the_report_is_byte_stable) :-
    natural_log(E1), watch_report(E1, R1), natural_log(E2), watch_report(E2, R2),
    format(atom(A1), '~q', [R1]), format(atom(A2), '~q', [R2]), A1 == A2.

:- end_tests(emergence_watch).

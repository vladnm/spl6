% test_boundary.pl — FE-4 regression suite (coverage-frontier / fragility instrument)
%
% Verifies that src/boundary.pl makes the engine's fragile boundary EXPLICIT:
%   * a coverage_frontier is computed deterministically for every corpus domain;
%   * a covered domain (sales) admits every shuffle inside coverage (the gate
%     succeeds, confidence high);
%   * an F1-vulnerable domain (engine_source — the gap-free DAG the FE-2 self-model
%     re-exposed) is flagged as boundary(gap_invisible_disorder): the gate FAILS
%     on its shuffles and confidence is low, so such an input can never be
%     silently claimed solved;
%   * the instrument asserts nothing into the live ontology.
%
% Wired into tests/run_tests.pl.

:- module(test_boundary, [run_boundary_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry)).
:- use_module(sempl(boundary)).
:- use_module(library(lists)).
:- use_module(library(random), [random_permutation/2]).
:- use_module(library(plunit)).

run_boundary_tests :- run_tests(boundary).

warm :- forall(available_process(D), ignore(process_actions(D, _))).

snapshot(counts(OS, SP)) :-
    aggregate_all(count, process_model:object_sequence(_, _, _, _), OS),
    aggregate_all(count, step_pp(_, _, _), SP).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T, _).

shuffle_of(Domain, Seed, Shuffled) :-
    once(process_actions(Domain, GT)),
    set_random(seed(Seed)),
    random_permutation(GT, Shuffled).

:- begin_tests(boundary).

test(frontier_computed_for_every_domain, [setup(warm)]) :-
    forall(available_process(Domain),
           ( once(coverage_frontier(Domain,
                    frontier(steps(N), declared_orderings(D),
                             reorder_reliable(R), recoverable_fraction(F)))),
             assertion(integer(N)), assertion(N >= 0),
             assertion(integer(D)),
             assertion(memberchk(R, [true, false])),
             assertion(number(F)) )).

test(sales_is_covered, [setup(warm)]) :-
    once(coverage_frontier(sales, frontier(_, _, reorder_reliable(R), _))),
    assertion(R == true),
    % the gate admits every probe shuffle, at high confidence
    forall(between(1, 12, Seed),
           ( shuffle_of(sales, Seed, Sh),
             assertion(within_coverage(sales, Sh)),
             once(boundary_confidence(sales, Sh, C)),
             assertion(C == high) )).

test(engine_source_is_boundary, [setup(warm)]) :-
    once(coverage_frontier(engine_source, frontier(_, _, reorder_reliable(R), _))),
    assertion(R == false),
    % a specific shuffle is flagged outside coverage, with the F1 reason and low confidence
    shuffle_of(engine_source, 3, Sh),
    assertion(\+ within_coverage(engine_source, Sh)),
    once(boundary_reason(engine_source, Sh, Reason)),
    assertion(Reason == gap_invisible_disorder),
    once(boundary_confidence(engine_source, Sh, C)),
    assertion(C == low).

% The LOCK: F1-vulnerable domains are never silently within coverage — their
% shuffles are flagged, so a consumer that respects the gate cannot claim them
% solved. (This is the FE-4 "never silently claim solved" invariant.)
test(boundary_domains_are_never_silently_solved, [setup(warm)]) :-
    forall(member(Domain, [engine_source, engine_execution]),
           ( once(coverage_frontier(Domain, frontier(_, _, reorder_reliable(R), _))),
             assertion(R == false),
             % at least one shuffle is explicitly flagged as a boundary
             once(( between(1, 10, Seed),
                    shuffle_of(Domain, Seed, Sh),
                    \+ within_coverage(Domain, Sh),
                    boundary_reason(Domain, Sh, _) )) )).

test(frontier_is_deterministic, [setup(warm)]) :-
    once(coverage_frontier(sales, F1)),
    once(coverage_frontier(sales, F2)),
    assertion(F1 == F2).

test(asserts_nothing_into_live_ontology, [setup(warm)]) :-
    snapshot(Before),
    once(coverage_frontier(sales, _)),
    once(coverage_frontier(engine_source, _)),
    shuffle_of(engine_source, 5, Sh),
    ignore(within_coverage(engine_source, Sh)),
    ignore(boundary_reason(engine_source, Sh, _)),
    snapshot(After),
    assertion(Before == After).

:- end_tests(boundary).

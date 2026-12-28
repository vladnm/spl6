% test_free_energy.pl — FE-1 regression suite (Phase III, free-energy objective)
%
% Verifies that src/free_energy.pl is a FAITHFUL re-description of the engine:
%   * F decomposes as F = complexity - accuracy = complexity + surprise;
%   * the sales domain's complexity is exactly 18 object_sequence + 24
%     process_step_precedes = 42 authored ordering facts (The Semantic Top, §8);
%   * repairing the clean ground truth (and every seeded shuffle) has surprise 0
%     — the accuracy-term reproduction of the entropy collapse;
%   * the "18 not 42" result is a pure complexity-term statement: transiently
%     removing the redundant process_step_precedes facts leaves accuracy
%     unchanged and lowers complexity by exactly that count;
%   * the module is deterministic and asserts nothing into the live ontology.
%
% Standalone (like the D0/D1/D2 discovery harnesses; not in run_tests.pl):
%   swipl -q -g "consult('tests/test_free_energy'),(run_free_energy_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_free_energy, [run_free_energy_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry)).
:- use_module(sempl(free_energy)).
:- use_module(library(lists)).
:- use_module(library(plunit)).

run_free_energy_tests :- run_tests(free_energy).

% Warm the corpus: process-library ordering hooks (object_sequence,
% process_step_precedes) load lazily on the first process_actions/2 call.
warm :- forall(available_process(D), ignore(process_actions(D, _))).

% Ontology snapshot for the non-mutation invariant.
snapshot(counts(OS, SP)) :-
    aggregate_all(count, process_model:object_sequence(_, _, _, _), OS),
    aggregate_all(count, step_pp(_, _, _), SP).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T, _).

:- begin_tests(free_energy).

test(free_energy_decomposes_as_complexity_minus_accuracy, [setup(warm)]) :-
    once(free_energy(sales, F, components(accuracy(A), complexity(C)))),
    S is -A,
    assertion(F =:= C - A),
    assertion(F =:= C + S),
    assertion(A =< 0),
    assertion(C >= 0),
    assertion(S >= 0).

test(sales_complexity_is_18_object_sequence_plus_24_step_precedes, [setup(warm)]) :-
    once(complexity_by_family(sales, Fam)),
    memberchk(object_sequence-OS, Fam),
    memberchk(step_precedes-SP, Fam),
    assertion(OS =:= 18),
    assertion(SP =:= 24),
    once(complexity(sales, C)),
    assertion(C =:= 42).

test(clean_ground_truth_has_zero_surprise, [setup(warm)]) :-
    once(process_actions(sales, GT)),
    once(surprise(sales, GT, S)),
    assertion(S =:= 0).

test(shuffle_surprise_is_zero_across_40_seeds, [setup(warm)]) :-
    forall(between(1, 40, Seed),
           ( once(free_energy_run(sales, Seed, _, components(accuracy(A), _))),
             assertion(A =:= 0) )).

test(redundant_step_precedes_lowers_complexity_only, [setup(warm)]) :-
    % Reproduces "18 not 42": transiently remove the sales process_step_precedes
    % facts. Complexity must drop by exactly that count while accuracy stays 0.
    once(free_energy(sales, F0, components(accuracy(A0), complexity(C0)))),
    findall(process_model:process_step_precedes(sales, X, Y),
            process_model:process_step_precedes(sales, X, Y), P3),
    findall(process_model:process_step_precedes(sales, X, Y, Z),
            process_model:process_step_precedes(sales, X, Y, Z), P4),
    append(P3, P4, Facts),
    length(Facts, NF),
    setup_call_cleanup(
        forall(member(Cl, Facts), retract(Cl)),
        once(free_energy(sales, F1, components(accuracy(A1), complexity(C1)))),
        forall(member(Cl, Facts), assertz(Cl))),
    assertion(A1 =:= A0),          % accuracy (surprise) unchanged — orderings re-derived
    assertion(C1 =:= C0 - NF),     % complexity strictly lower by the removed facts
    assertion(C1 =:= 18),
    assertion(F1 < F0),
    once(complexity(sales, C2)),   % fully restored
    assertion(C2 =:= C0).

test(free_energy_is_deterministic, [setup(warm)]) :-
    once(free_energy(sales, F, _)),
    once(free_energy(sales, F2, _)),
    assertion(F == F2).

test(asserts_nothing_into_live_ontology, [setup(warm)]) :-
    snapshot(Before),
    once(free_energy(sales, _, _)),
    once(free_energy_run(sales, 7, _, _)),
    forall(between(1, 5, Seed), once(free_energy_run(sales, Seed, _, _))),
    snapshot(After),
    assertion(Before == After).

:- end_tests(free_energy).

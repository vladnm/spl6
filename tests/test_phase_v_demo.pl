% test_phase_v_demo.pl — Phase XXI: the Phase V end-to-end demo (P5-A + P5-B combined)
%
% Claim (docs/sempl_next_steps.md, Phase XXI): a genuinely novel seeded problem, which
% no pre-existing method can solve under its original definition, is solved by the
% combined loop; the transcript shows at least one problem-definition revision and at
% least one constructed method.
%
% The seed: demo_case asks, in the situation diagnose_anomaly (ZERO registered
% methods), for an INFERENCE — the explanation-shaped question the analogy
% convention would ask. Its prior is a real assumption_audit gap (sibling_anomaly).
%   1  no registered method          -> underspecified -> construct (P5-A, oracle)
%   2  the constructed method runs   -> produces a diagnosis, not an inference;
%                                       nothing (registered or constructed) produces
%                                       an inference here -> problem_misspecification
%   3  the question is revised       -> expected the diagnosis -> solved
% Controls: without construct(_) the same seed escalates (the old controller), and
% the constructed method alone cannot satisfy the ORIGINAL definition.
% Standalone:
%   swipl -q -g "consult('tests/test_phase_v_demo'),(run_phase_v_demo_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_phase_v_demo, [run_phase_v_demo_tests/0, print_phase_v_demo/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(problem_definition),
              [define_problem/5, problem_definition_at/3, reset_problem_definitions/0,
               problem_definition_snapshot/1]).
:- use_module(sempl(attempt_controller),
              [run_controller/3, run_attempt/4, controller_status/2, controller_transcript/2,
               attempt_controller_snapshot/1, print_controller_transcript/1]).
:- use_module(sempl(method_construction),
              [load_method_oracle_fixture/1, clear_method_oracle/0, constructed_method/4]).
:- use_module(sempl(assumption_audit), [sibling_anomaly/1]).
:- use_module('../data/methods_ontology', [candidate_methods/2]).

:- dynamic fixture_dir/1.
:- ( prolog_load_context(directory, D) -> retractall(fixture_dir(_)), assertz(fixture_dir(D)) ; true ).

seed :-
    reset_problem_definitions,
    retractall(method_construction:constructed_method(_, _, _, _)),
    clear_method_oracle,
    fixture_dir(D), atomic_list_concat([D, '/fixtures/method_construction/oracle_responses.pl'], F),
    load_method_oracle_fixture(F),
    once(sibling_anomaly(Gap)),
    define_problem(demo_case, diagnose_anomaly, demo_case_inference, [], [Gap]).

demo(Outcome) :- seed, run_controller(demo_case, [initial_method(none), construct(adapter(oracle))], Outcome).

run_phase_v_demo_tests :- run_tests(phase_v_demo).

print_phase_v_demo :- demo(O), print_controller_transcript(O).

:- begin_tests(phase_v_demo).

test(no_pre_existing_method_exists_for_the_situation) :-
    candidate_methods(diagnose_anomaly, []).

test(without_construction_the_controller_escalates) :-
    seed, run_controller(demo_case, [initial_method(none)], O),
    controller_status(O, escalated(underspecified)).

test(the_combined_loop_solves_it_with_a_revision_and_a_constructed_method) :-
    demo(O),
    controller_status(O, solved(demo_case, V, CId)),
    constructed_method(CId, diagnose_anomaly, [compare, detect, confirm], _),
    controller_transcript(O, T),
    T = [event(attempt, 1, none, refuted(no_candidates_registered), underspecified),
         event(construct_new, CId, [compare, detect, confirm]),
         event(attempt, 1, CId, refuted(wrong_result(demo_case_diagnosis, demo_case_inference)),
               problem_misspecification),
         event(admitted, revision_gate, 1),
         event(refine, V),
         event(solved, demo_case, V, CId)],
    V == 2,
    problem_definition_at(demo_case, 2, record(situation(diagnose_anomaly), expected(demo_case_diagnosis), _, _)).

test(the_constructed_method_does_not_solve_the_original_definition) :-
    demo(O), controller_status(O, solved(_, _, CId)),
    run_attempt(demo_case, 1, CId, refuted(wrong_result(_, demo_case_inference))),
    run_attempt(demo_case, 2, CId, verified(_)).

test(the_demo_asserts_nothing_into_the_shared_corpus) :-
    problem_definition_snapshot(B1), attempt_controller_snapshot(B2),
    demo(_),
    problem_definition_snapshot(A1), attempt_controller_snapshot(A2),
    B1 == A1, B2 == A2.

test(the_transcript_is_deterministic) :-
    demo(O1), demo(O2), O1 == O2.

:- end_tests(phase_v_demo).

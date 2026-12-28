% test_attempt_controller.pl — Phase V / P5-B (W5-I) regression suite
%
% Verifies src/problem_definition.pl + src/attempt_controller.pl: on a
% misspecified-expectation seed the controller classifies problem_
% misspecification and revises the QUESTION (Stage 1); on a mixed seeded set
% the controller's classification agrees with ground truth and it is the ONLY
% one of the three strategies that genuinely (not degenerately) solves every
% solvable seed (Stage 2). (docs/sempl_next_steps.md "Phase V", P5-B;
% ../AIFramework/5-Work5_Directions.md §14, §9 W5-I). Standalone (like every
% other Phase-V/VI/VII harness; NOT wired into tests/run_tests.pl):
%   swipl -q -g "consult('tests/test_attempt_controller'),(run_attempt_controller_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_attempt_controller, [run_attempt_controller_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(problem_definition),
              [define_problem/5, current_version/2, problem_definition_at/3,
               revise_expected/3, reset_problem_definitions/0,
               problem_definition_snapshot/1]).
:- use_module(sempl(attempt_controller),
              [run_attempt/4, classify_attempt/5, run_controller/3,
               run_method_only_retry/3, run_problem_only_retry/3,
               controller_status/2, controller_transcript/2,
               controller_attempt_count/2, attempt_controller_snapshot/1]).

% ---------------------------------------------------------------------------
% Seeded mixed set (ground truth recorded here ONLY, never read by the
% controller — mirrors Phase VI's precedent-free-benchmark discipline).
%   misspec_case(2)  : expected tag is unachievable by ANY registered method
%                       for explain_observation -> true cause = problem_misspecification.
%   mismatch_case(2) : expected tag IS achievable, by `analogy`, but the
%                       attempt starts with the WRONG method (`elimination`)
%                       -> true cause = method_mismatch.
%   underspecified_case : situation has ZERO registered candidate methods at all.
% ---------------------------------------------------------------------------

seed(misspec_case,   explain_observation, misspec_case_diagnosis,   analogy,    problem_misspecification, analogy,    misspec_case_inference).
seed(misspec_case2,  explain_observation, misspec_case2_verdict,    analogy,    problem_misspecification, analogy,    misspec_case2_inference).
seed(mismatch_case,  explain_observation, mismatch_case_inference,  elimination, method_mismatch,         analogy,    mismatch_case_inference).
seed(mismatch_case2, explain_observation, mismatch_case2_inference, elimination, method_mismatch,         analogy,    mismatch_case2_inference).

ensure_seeds :-
    reset_problem_definitions,
    forall(seed(Id, Situation, Expected, _StartMethod, _TrueMode, _TrueMethod, _TrueExpected),
           define_problem(Id, Situation, Expected, [], [])),
    define_problem(underspecified_case, totally_novel_situation, whatever_tag, [], []).

run_attempt_controller_tests :- run_tests(attempt_controller).

:- begin_tests(attempt_controller).

% --- problem_definition.pl: versioning basics -------------------------------

test(define_and_revise_appends_a_new_version_never_overwrites) :-
    once(( reset_problem_definitions,
           define_problem(versioning_probe, explain_observation, wrong_tag, [], []),
           current_version(versioning_probe, 1),
           revise_expected(versioning_probe, right_tag, 2),
           current_version(versioning_probe, 2),
           problem_definition_at(versioning_probe, 1, record(_, expected(wrong_tag), _, _)),
           problem_definition_at(versioning_probe, 2, record(_, expected(right_tag), _, _)) )).

% --- THE KEY DISCRIMINATOR: a single wrong_result verdict is classified ----
% CORRECTLY depending on whether SOME other registered method achieves it ---

test(wrong_result_is_problem_misspecification_when_unachievable_by_any_candidate) :-
    once(( ensure_seeds,
           run_attempt(misspec_case, 1, analogy, Verdict),
           Verdict = refuted(wrong_result(_, _)),
           classify_attempt(misspec_case, 1, analogy, Verdict, problem_misspecification) )).

test(wrong_result_is_method_mismatch_when_achievable_by_another_candidate) :-
    once(( ensure_seeds,
           run_attempt(mismatch_case, 1, elimination, Verdict),
           Verdict = refuted(wrong_result(_, _)),
           classify_attempt(mismatch_case, 1, elimination, Verdict, method_mismatch) )).

test(zero_candidate_methods_is_classified_underspecified) :-
    once(( ensure_seeds,
           run_attempt(underspecified_case, 1, none, Verdict),
           Verdict == refuted(no_candidates_registered),
           classify_attempt(underspecified_case, 1, none, Verdict, underspecified) )).

% --- STAGE 1 acceptance bar ---------------------------------------------------

test(stage1_controller_revises_the_question_and_solves_within_budget) :-
    once(( ensure_seeds,
           run_controller(misspec_case, [initial_method(analogy)], Outcome),
           controller_status(Outcome, solved(misspec_case, Version, analogy)),
           problem_definition_at(misspec_case, Version, record(_, expected(misspec_case_inference), _, _)),
           controller_transcript(Outcome, Transcript),
           memberchk(event(refine, Version), Transcript) )).

test(stage1_method_only_baseline_exhausts_its_candidates_and_escalates) :-
    once(( ensure_seeds,
           run_method_only_retry(misspec_case, [initial_method(analogy)], Outcome),
           controller_status(Outcome, escalated(no_candidates)) )).

% --- STAGE 2 acceptance bar: mixed set, classification + genuine-vs-------
% degenerate solve across all three strategies -------------------------------

true_ground_truth(Id, TrueMode, TrueMethod, TrueExpected) :-
    seed(Id, _, _, _, TrueMode, TrueMethod, TrueExpected).

first_classified_mode(Outcome, Mode) :-
    controller_transcript(Outcome, Transcript),
    memberchk(event(attempt, _, _, _, Mode), Transcript).

genuinely_solved(Outcome, TrueMethod, TrueExpected) :-
    controller_status(Outcome, solved(Id, Version, Method)),
    Method == TrueMethod,
    problem_definition_at(Id, Version, record(_, expected(Expected), _, _)),
    Expected == TrueExpected.

test(stage2_classification_precision_matches_seeded_ground_truth) :-
    once(( ensure_seeds,
           findall(Id-Match,
               ( ( seed(Id, _, _, StartM, TrueMode, _, _)
                 ; Id = underspecified_case, StartM = none, TrueMode = underspecified ),
                 run_controller(Id, [initial_method(StartM)], Outcome),
                 first_classified_mode(Outcome, ClassifiedMode),
                 ( ClassifiedMode == TrueMode -> Match = 1 ; Match = 0 )
               ),
               Matches),
           length(Matches, Total),
           Total =:= 5,
           aggregate_all(sum(M), member(_-M, Matches), Sum),
           Precision is Sum / Total,
           Precision =:= 1.0 )).

test(stage2_full_controller_genuinely_solves_every_solvable_seed) :-
    once(( ensure_seeds,
           forall(seed(Id, _, _, StartM, _TrueMode, TrueMethod, TrueExpected),
               ( run_controller(Id, [initial_method(StartM)], Outcome),
                 genuinely_solved(Outcome, TrueMethod, TrueExpected) ) ) )).

test(stage2_method_only_baseline_solves_only_the_method_mismatch_seeds) :-
    once(( ensure_seeds,
           run_method_only_retry(misspec_case, [initial_method(analogy)], O1),
           controller_status(O1, escalated(_)),
           run_method_only_retry(misspec_case2, [initial_method(analogy)], O2),
           controller_status(O2, escalated(_)),
           run_method_only_retry(mismatch_case, [initial_method(elimination)], O3),
           genuinely_solved(O3, analogy, mismatch_case_inference),
           run_method_only_retry(mismatch_case2, [initial_method(elimination)], O4),
           genuinely_solved(O4, analogy, mismatch_case2_inference) )).

test(stage2_problem_only_baseline_degenerate_solves_the_method_mismatch_seeds) :-
    once(( ensure_seeds,
           run_problem_only_retry(misspec_case, [initial_method(analogy)], O1),
           genuinely_solved(O1, analogy, misspec_case_inference),
           run_problem_only_retry(mismatch_case, [initial_method(elimination)], O3),
           controller_status(O3, solved(mismatch_case, Version, elimination)),
           problem_definition_at(mismatch_case, Version, record(_, expected(Expected), _, _)),
           Expected \== mismatch_case_inference )).   % solved, but with the WRONG adopted expectation

% --- Non-mutation ------------------------------------------------------------

test(asserts_nothing_into_the_shared_corpus) :-
    once(( ensure_seeds,
           problem_definition_snapshot(Before1),
           attempt_controller_snapshot(Before2),
           run_controller(misspec_case, [initial_method(analogy)], _),
           run_controller(mismatch_case, [initial_method(elimination)], _),
           problem_definition_snapshot(After1),
           attempt_controller_snapshot(After2),
           Before1 == After1,
           Before2 == After2 )).

:- end_tests(attempt_controller).

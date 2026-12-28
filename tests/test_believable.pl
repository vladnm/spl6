% test_believable.pl — Phase XIV / P14-C, P14-D, P14-E regression suite
%
% The believable accounting suite under the pre-registered protocol of 2026-10-13
% (docs/sempl_next_steps.md "Phase XIV"): outcomes confirmed across three live runs
% (A 2026-10-07, B and C 2026-10-13, claude-sonnet-5), ranked by materiality,
% absorbed with shared handlers under verification until the coverage target or the
% Q budget, and the blind believability judgments (claude-opus-5-5), all REPLAYED
% from the recorded files — no network. Standalone (~40 s):
%   swipl -q -g "consult('tests/test_believable'),(run_believable_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_believable, [run_believable_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(believable)).
:- use_module(sempl(believability)).
:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(sempl(outcome_symmetry), [outcome_symmetry_snapshot/1]).

:- dynamic suite_cache/1.

suite(Rs) :- suite_cache(Rs), !.
suite(Rs) :- believable_suite([], Rs), assertz(suite_cache(Rs)).

judgments_dir(D) :-
    module_property(test_believable, file(F)), file_directory_name(F, T),
    atomic_list_concat([T, '/../records/believable'], D).

run_believable_tests :- run_tests(believable).

:- begin_tests(believable).

% --- confirmation across runs (the response to Finding 11) -----------------------

test(confirmation_levels_over_three_runs_are_locked) :-
    load_believable_evidence,
    findall(L, ( believable:rep_action(K, _), confirmed_outcomes(K, Cs), member(c(_, L, _), Cs) ), Ls),
    length(Ls, 1152),
    msort(Ls, S), clumped(S, C),
    C == [1-499, 2-309, 3-344].

test(sensitive_objects_are_the_union_across_the_library) :-
    load_believable_evidence,
    sensitive_objects(Os), length(Os, 18),
    forall(member(O, [payment, salary_payment, journal_entry, vendor_master, customer_master]), memberchk(O, Os)).

% --- ranking ---------------------------------------------------------------------

test(candidates_are_unique_and_ranked_by_score) :-
    suite(Rs),
    forall(member(believable(D, S0, _, _, _, _, _), Rs),
           ( domain_candidates(D, S0, Cs),
             findall(Id-St, member(cand(_, _, Id, St, _, _, _, _, _), Cs), Ks),
             msort(Ks, SK), sort(Ks, UK), SK == UK,                       % no duplicates
             findall(Sc, member(cand(Sc, _, _, _, _, _, _, _, _), Cs), Scs),
             msort(Scs, Asc), reverse(Asc, Scs) )).                      % non-increasing

test(only_confirmed_and_material_outcomes_are_candidates) :-
    suite(Rs), load_believable_evidence, sensitive_objects(SO),
    forall(( member(believable(D, S0, _, _, _, _, _), Rs), domain_candidates(D, S0, Cs),
             member(cand(_, _, Id, _, _, H, _, L, Sens), Cs) ),
           ( L >= 2,
             ( Sens == sensitive -> flatten_process_actions(S0, P),
                                    memberchk(action(Id, _, _, _, O, _, _), P), memberchk(O, SO)
             ; memberchk(H, [abort, escalate]) ) )).

% --- absorption (acceptance 1 and 2) -----------------------------------------------

test(all_twenty_processes_reach_the_coverage_target_within_budget) :-
    suite(Rs), length(Rs, 20),
    forall(member(believable(_, _, _, _, _, Stop, stats(_, _, coverage(C), _, q_end(QE), q_budget(QB))), Rs),
           ( Stop == coverage_target, C >= 0.80, QE < QB )).

test(every_absorbed_branch_is_verified_on_both_paths) :-
    suite(Rs),
    forall(member(believable(_, S0, _, Abs, _, _, _), Rs),
           foldl(reverify, Abs, S0, _)).

reverify(cand(_, _, Id, St, C, H, _, _, _), S, S1) :-
    outcome_symmetry:extend_process(S, Id, outcome(St, C, H, anticipated), [handlers(shared)], S1),
    outcome_symmetry:verify_extension(S, S1, Id-St, verified(_)).

test(suite_totals_are_locked) :-
    suite(Rs),
    aggregate_all(sum(M), member(believable(_, _, _, _, _, _, stats(material(M), _, _, _, _, _)), Rs), TM),
    aggregate_all(sum(A), member(believable(_, _, _, _, _, _, stats(_, absorbed(A), _, _, _, _)), Rs), TA),
    aggregate_all(sum(K), ( member(believable(_, _, _, _, Sk, _, _), Rs), length(Sk, K) ), TK),
    TM == 802, TA == 652, TK == 53.

% --- the control version (P14-E) ----------------------------------------------------

test(control_has_the_same_branches_per_step_from_other_objects) :-
    suite(Rs), versions(Rs, _),
    believability:control_branches_for_test(Rs, Pairs),
    forall(member(D-(EBs-CBs), Pairs),
           ( findall(Id, member(b(Id, _, _, _), EBs), EI), findall(Id, member(b(Id, _, _, _), CBs), CI),
             msort(EI, S1), msort(CI, S2), S1 == S2, D = D )).

% --- P14-E, replayed from the record (claude-opus-5-5; 180 judgments, all 20
%     processes. The run first stopped at 123 when the API credit ran out
%     (2026-10-13) and was resumed to completion the same day on byte-identical
%     version texts) ------------------------------------------------------------

test(believability_result_is_locked_and_fails_both_margins) :-
    judgments_dir(D),
    judgment_stats(D, stats(means(O, E, C), h1(D1, P1), h2(D2, P2), per_domain(Rows),
                            wins(W, T, L), n(N), unparsed(U))),
    N == 180, U == 0, length(Rows, 20),
    abs(O - 2.70) < 0.001, abs(E - 2.05) < 0.001, abs(C - 1.9833) < 0.001,
    D1 < 0, P1 == fail, D2 < 0.5, P2 == fail,
    W == 0, T == 4, L == 16.

% --- read-only ------------------------------------------------------------------------

test(extension_asserts_nothing_and_leaves_the_corpus_untouched) :-
    outcome_symmetry_snapshot(S0),
    suite(_),
    believable_suite([], _),
    outcome_symmetry_snapshot(S1),
    S0 == S1.

:- end_tests(believable).

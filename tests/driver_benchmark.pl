% driver_benchmark.pl — Discovery Driver benchmark (Phase II, DD8)
%
% A deterministic, offline benchmark over a seeded problem set that exercises the
% whole DD0–DD7 loop. It reports the three headline Driver figures —
%   * success rate (overall, and on the labelled SOLVABLE subset),
%   * mean attempts-to-solve (model queries per solved run),
%   * human-intervention rate (fraction of runs that escalate to a human) —
% and the zero-live-mutation invariant. Every run uses the deterministic oracle,
% so the whole benchmark is byte-stable and safe for CI (mirrors the shuffle /
% dropout / discovery harnesses that feed scripts/benchmark_guardrails.pl).
%
% INVARIANTS (must never regress; guarded in benchmark_guardrails.pl):
%   - every problem LABELLED solvable actually solves (SolvableSolved == Solvable);
%   - the whole benchmark asserts NOTHING into the live ontology (LiveMutation 0).

:- module(driver_benchmark, [
    driver_bench/4,             % ?Id, ?Problem, ?Options, ?Expect
    driver_benchmark_row/1,     % -Row
    run_driver_benchmark_tests/0
]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(discovery_driver),
              [run_driver/4, driver_status/2, driver_transcript/2]).
:- use_module(sempl(llm_adapter), [clear_oracle/0, load_oracle_fixture/1]).
:- use_module(sempl(discovery_proposal), [warm_corpus/0, discovery_snapshot/1]).
:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(library(plunit)).

:- dynamic bench_dir/1.
:- ( prolog_load_context(directory, D)
   -> retractall(bench_dir(_)), assertz(bench_dir(D))
   ;  true ).

bench_fixture(File) :-
    bench_dir(D),
    atomic_list_concat([D, '/fixtures/driver/oracle_responses.pl'], File).

ensure_bench_fixture :-
    clear_oracle,
    bench_fixture(File),
    load_oracle_fixture(File).

% ---------------------------------------------------------------------------
% Seeded problem set — driver_bench(Id, Problem, Options, Expect)
%   Expect = solve   — the loop should close (verified adoption or trivial method);
%          = escalate — the loop should hand off to a human (by design).
% The set deliberately mixes solvable cases with every escalation class so the
% intervention rate is meaningful, not cosmetic.
% ---------------------------------------------------------------------------
driver_bench(moon_analogy,
    problem(moon, explain_observation, analogy),              [],                   solve).
driver_bench(moon_elimination,
    problem(moon, explain_observation, elimination),          [],                   solve).
driver_bench(earth_elimination,
    problem(earth, explain_observation, elimination),         [],                   solve).
driver_bench(uncertain_tolerated,
    problem(uncertain_subject, explain_observation, analogy), [max_unresolved(1)],  solve).
driver_bench(comet_no_answer,
    problem(comet, explain_observation, analogy),             [],                   escalate).
driver_bench(uncertain_low_conf,
    problem(uncertain_subject, explain_observation, analogy), [],                   escalate).
driver_bench(novel_deficiency,
    problem(novel_subject, explain_observation, analogy),     [self_correct(true)], escalate).
driver_bench(stubborn_unverified,
    problem(stubborn_subject, explain_observation, analogy),  [],                   escalate).

% ---------------------------------------------------------------------------
% Benchmark computation
% ---------------------------------------------------------------------------

%! driver_benchmark_row(-Row) is det.
%  Row = driver(Total, SolvableSolved, Solvable, LiveMutation,
%               SolvableSuccessRate, OverallSuccessRate,
%               MeanAttemptsToSolve, InterventionRate).
driver_benchmark_row(driver(Total, SolvableSolved, Solvable, LiveMutation,
                            SolvableSuccessRate, OverallSuccessRate,
                            MeanAttempts, InterventionRate)) :-
    warm_corpus,
    discovery_snapshot(Before),
    ensure_bench_fixture,
    findall(res(Id, Expect, Solved, Asks),
            ( driver_bench(Id, Problem, Options, Expect),
              once(run_bench(Problem, Options, Solved, Asks)) ),
            Results),
    discovery_snapshot(After),
    ( Before == After -> LiveMutation = 0 ; LiveMutation = 1 ),
    length(Results, Total),
    count(Results, [R]>>(R = res(_, _, true, _)), NSolved),
    count(Results, [R]>>(R = res(_, solve, _, _)), Solvable),
    count(Results, [R]>>(R = res(_, solve, true, _)), SolvableSolved),
    count(Results, [R]>>(R = res(_, _, false, _)), NIntervene),
    findall(A, member(res(_, _, true, A), Results), SolvedAsks),
    mean(SolvedAsks, MeanAttempts),
    safe_ratio(SolvableSolved, Solvable, SolvableSuccessRate),
    safe_ratio(NSolved, Total, OverallSuccessRate),
    safe_ratio(NIntervene, Total, InterventionRate).

%! run_bench(+Problem, +Options, -Solved, -Asks) is det.
%  Solved = true iff the run closed; Asks = number of model queries (adopt cycles).
run_bench(Problem, Options, Solved, Asks) :-
    run_driver(Problem, adapter(oracle), Options, Outcome),
    driver_status(Outcome, Status),
    ( Status == solved -> Solved = true ; Solved = false ),
    driver_transcript(Outcome, Events),
    aggregate_all(count, member(event(ask, responded), Events), Asks).

count(List, Pred, N) :-
    include(Pred, List, Kept),
    length(Kept, N).

safe_ratio(_, 0, 0.0) :- !.
safe_ratio(A, B, R) :- R is A / B.

mean([], 0.0) :- !.
mean(List, Mean) :-
    sum_list(List, Sum),
    length(List, N),
    Mean is Sum / N.

% ---------------------------------------------------------------------------
% Self-tests (standalone; also wired into tests/test_discovery_driver.pl)
% ---------------------------------------------------------------------------

run_driver_benchmark_tests :-
    run_tests(driver_benchmark).

:- begin_tests(driver_benchmark).

% Capability invariant: every problem labelled solvable actually solves, and the
% whole benchmark asserts nothing into the live ontology.
test(solvable_all_solved_zero_mutation) :-
    driver_benchmark_row(driver(_, SolvableSolved, Solvable, LiveMutation,
                                SolvableSuccessRate, _, _, _)),
    assertion(Solvable > 0),
    assertion(SolvableSolved == Solvable),
    assertion(SolvableSuccessRate =:= 1.0),
    assertion(LiveMutation =:= 0).

% The seeded numbers are the documented, deterministic benchmark figures.
test(seeded_numbers_are_stable) :-
    driver_benchmark_row(Row),
    Row = driver(Total, SolvableSolved, Solvable, LiveMutation,
                 _SolvRate, OverallRate, MeanAttempts, InterventionRate),
    assertion(Total =:= 8),
    assertion(Solvable =:= 4),
    assertion(SolvableSolved =:= 4),
    assertion(LiveMutation =:= 0),
    assertion(OverallRate =:= 0.5),
    assertion(MeanAttempts =:= 0.5),
    assertion(InterventionRate =:= 0.5).

:- end_tests(driver_benchmark).

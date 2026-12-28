% test_epistemic_drive.pl — Phase VII / W5-A regression suite
%
% Verifies src/epistemic_drive.pl's frontier-ranking + autonomous probe
% selection + governed Driver drive (docs/sempl_next_steps.md "Phase VII —
% Epistemic Drive"; ../AIFramework/5-Work5_Directions.md §2 Direction B2, §9
% W5-A). Standalone (like every other Phase-VI/D0-D2/FE harness; NOT wired
% into tests/run_tests.pl for this phase):
%   swipl -q -g "consult('tests/test_epistemic_drive'),(run_epistemic_drive_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_epistemic_drive, [run_epistemic_drive_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(epistemic_drive),
              [probe_value/3, ranked_probes/1, top_probe/3, probe_problem/2,
               run_epistemic_probe/1, run_epistemic_probe/3]).
:- use_module(sempl(boundary), [coverage_frontier/2]).
:- use_module(sempl(discovery_driver),
              [driver_status/2, driver_adoptions/2, transcript_string/2]).
:- use_module(sempl(llm_adapter), [clear_oracle/0, load_oracle_fixture/1]).
:- use_module(sempl(discovery_proposal), [warm_corpus/0, discovery_snapshot/1]).

:- dynamic fixture_dir/1.
:- ( prolog_load_context(directory, D)
   -> retractall(fixture_dir(_)), assertz(fixture_dir(D))
   ;  true ).

fixture_file(File) :-
    fixture_dir(D),
    atomic_list_concat([D, '/fixtures/epistemic_drive/oracle_responses.pl'], File).

ensure_fixture :-
    clear_oracle,
    fixture_file(File),
    load_oracle_fixture(File).

run_epistemic_drive_tests :- run_tests(epistemic_drive).

:- begin_tests(epistemic_drive).

% --- Ranking only ever contains genuine frontier-flagged domains -----------

test(ranked_probes_only_contains_frontier_flagged_domains) :-
    ranked_probes(Probes),
    Probes \== [],
    forall(member(probe(D, _, _), Probes),
           coverage_frontier(D, frontier(_, _, reorder_reliable(false), _))).

test(ranked_probes_is_sorted_descending) :-
    ranked_probes(Probes),
    pairs_values_desc(Probes).

pairs_values_desc([]).
pairs_values_desc([_]) :- !.
pairs_values_desc([probe(_, V1, _), probe(_, V2, _) | Rest]) :-
    V1 >= V2,
    pairs_values_desc([probe(_, V2, _) | Rest]).

% --- The top probe is a CLEAR winner (real margin, not a near-tie) ----------
% MEASURED 2026-09-30 (normalized proxy, ranked across the WHOLE corpus, not a
% hand-picked subset — see the epistemic_drive.pl module header LESSON note):
% engine_source value ~144.8 (incompleteness=100.0 from recoverable_fraction
% 0.00, mean_surprise_rate the highest in the corpus) vs the next-highest
% frontier-flagged domain ~59.7 — an ~85-point margin. Locked with generous
% headroom under the measured numbers (same discipline as every other measured
% floor in this repo): a genuinely useful frontier ranking must separate its
% top pick from the runner-up, not just from the bottom.

test(top_probe_is_a_clear_winner_over_the_runner_up) :-
    ranked_probes([probe(D1, V1, _), probe(_, V2, _) | _]),
    D1 == engine_source,
    V1 - V2 > 50.

% --- Subject -> method routing is well-formed -------------------------------

test(probe_problem_routes_through_the_generic_analogy_method) :-
    probe_problem(engine_source, Problem),
    Problem = problem(engine_source, explain_observation, analogy).

% --- THE ACCEPTANCE BAR: no injected problem, drives an adopted outcome ----

test(run_epistemic_probe_solves_the_self_chosen_top_probe) :-
    ensure_fixture,
    run_epistemic_probe(outcome(Domain, Value, _, DriverOutcome)),
    Domain == engine_source,
    Value > 0,
    driver_status(DriverOutcome, solved),
    driver_adoptions(DriverOutcome, Adoptions),
    Adoptions \== [].

test(run_epistemic_probe_is_deterministic) :-
    ensure_fixture,
    run_epistemic_probe(outcome(_, _, _, O1)),
    transcript_string(O1, S1),
    ensure_fixture,
    run_epistemic_probe(outcome(_, _, _, O2)),
    transcript_string(O2, S2),
    S1 == S2.

% --- Non-mutation ------------------------------------------------------------

test(asserts_nothing_into_live_ontology) :-
    ensure_fixture,
    warm_corpus,
    discovery_snapshot(Before),
    run_epistemic_probe(outcome(_, _, _, _)),
    discovery_snapshot(After),
    Before == After.

:- end_tests(epistemic_drive).

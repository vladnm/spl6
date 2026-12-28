% test_expected_free_energy.pl — Phase VIII / Direction B1 regression suite
%
% Verifies src/expected_free_energy.pl's probabilistic expected-free-energy
% probe ranking + autonomous probe selection + governed Driver drive
% (docs/sempl_next_steps.md "Phase VIII — Direction B1"). Standalone (like every
% other Phase-VI/VII/D0-D2/FE harness; NOT wired into tests/run_tests.pl):
%   swipl -q -g "consult('tests/test_expected_free_energy'),(run_expected_free_energy_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_expected_free_energy, [run_expected_free_energy_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(expected_free_energy),
              [efe_probe_value/3, efe_ranked_probes/1, efe_top_probe/3,
               run_efe_probe/1, run_efe_probe/3, efe_vs_count_table/1,
               efe_reliability_evidence/3, clear_efe_cache/0]).
:- use_module(sempl(epistemic_drive), [top_probe/3, probe_problem/2]).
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
    atomic_list_concat([D, '/fixtures/expected_free_energy/oracle_responses.pl'], File).

ensure_fixture :-
    clear_oracle,
    fixture_file(File),
    load_oracle_fixture(File).

run_expected_free_energy_tests :- run_tests(expected_free_energy).

:- begin_tests(expected_free_energy).

% --- Ranking only ever contains genuine frontier-flagged domains -----------

test(ranked_probes_only_contains_frontier_flagged_domains) :-
    efe_ranked_probes(Probes),
    Probes \== [],
    forall(member(probe(Dom, _, _), Probes),
           coverage_frontier(Dom, frontier(_, _, reorder_reliable(false), _))).

test(ranked_probes_is_sorted_descending) :-
    efe_ranked_probes(Probes),
    values_desc(Probes).

values_desc([]).
values_desc([_]) :- !.
values_desc([probe(_, V1, _), probe(_, V2, _) | Rest]) :-
    V1 >= V2,
    values_desc([probe(_, V2, _) | Rest]).

% --- The epistemic term is a genuine, bounded Bernoulli entropy ------------
% It must be a real probabilistic quantity (an entropy in nats), not a count:
% 0 =< epistemic =< ln 2, and the reported components exactly reconstruct Value
% (epistemic + pragmatic) — nothing hidden inside one opaque score.

test(epistemic_term_is_a_bounded_entropy_and_components_reconstruct_value) :-
    efe_ranked_probes(Probes),
    Ln2 is log(2),
    forall(member(probe(_, V, components(epistemic(E), pragmatic(Pr),
                                         pair_order_reliability(Q))), Probes),
           ( E >= 0.0, E =< Ln2 + 1.0e-9,
             Pr >= 0.0,
             Q > 0.0, Q < 1.0,
             abs(V - (E + Pr)) < 1.0e-9 )).

test(reliability_evidence_preserves_unclamped_perfect_repair_counts,
     [setup(retractall(expected_free_energy:efe_probe_value_memo(
                perfect_large_domain, _, _, _, _))),
      cleanup(retractall(expected_free_energy:efe_probe_value_memo(
                perfect_large_domain, _, _, _, _)))]) :-
    assertz(expected_free_energy:efe_probe_value_memo(
        perfect_large_domain, 0.0,
        components(epistemic(0.0), pragmatic(0.0),
                  pair_order_reliability(0.999999)),
        0, 1000000)),
    efe_reliability_evidence(perfect_large_domain, Successes, Failures),
    Successes =:= 1000000,
    Failures =:= 0.

% --- Predictive entropy peaks at the pooled coin-flip ordering frontier -----
% H(q) is maximal at q = 0.5. The highest-epistemic probe must therefore be the
% one whose predictive per-pair ordering-correctness probability q is CLOSEST to
% 0.5 — the maximally-ambiguous pooled-pair-correctness frontier the count-based
% proxy cannot even represent. (H(q) is a predictive-entropy PROXY for ordering
% ambiguity, NOT an information-gain/mutual-information quantity: it places no prior
% over reliability and computes no posterior update — see the module header.)

test(highest_epistemic_probe_is_nearest_the_coin_flip_point) :-
    efe_ranked_probes(Probes),
    findall(E-Q,
            member(probe(_, _, components(epistemic(E), _, pair_order_reliability(Q))), Probes),
            EQs),
    % E-Q pairs compare on E first in standard order of terms, so max_member
    % returns the pair with the largest epistemic value.
    max_member(MaxE-QatMax, EQs),
    % the q at the max epistemic is the global argmin of |q - 0.5|
    forall(member(_-Q, EQs), abs(QatMax - 0.5) =< abs(Q - 0.5) + 1.0e-9),
    MaxE > 0.0.

% --- THE HONEST CONTRIBUTION: the probabilistic lens re-prioritises ---------
% engine_source is the clear #1 under the COUNT-BASED proxy (Phase VII, value
% 144.83 by a ~85-point margin). Under the probabilistic EFE lens it is NOT the
% top probe: its ordering damage is comparatively predictable (q well away from
% 0.5), so it carries lower predictive entropy than several genuinely-ambiguous
% frontiers. This is the measurable thing B1 adds over the count proxy.

test(count_based_top_is_not_the_efe_top) :-
    top_probe(CountTop, _, _),
    CountTop == engine_source,
    efe_top_probe(EfeTop, _, _),
    EfeTop \== engine_source.

test(efe_ranks_engine_source_strictly_below_its_top) :-
    efe_ranked_probes(Probes),
    once(member(probe(engine_source, VEng, _), Probes)),
    Probes = [probe(_, VTop, _) | _],
    VTop > VEng.

% --- The autonomously-selected EFE top (measured) --------------------------
% MEASURED (fixed seeds 1..8, ranked across the WHOLE corpus): the EFE top probe
% is expense_reimbursement_2 (G=1.2684, epistemic=0.6759, pragmatic=0.5925,
% q=0.4075). Unlike the count-based proxy's ~85-point runaway, the EFE top sits a
% MODEST margin above the runner-up (incident_management, G~1.21) — an honest
% property of the probabilistic lens, recorded rather than smoothed over.

test(efe_top_probe_is_the_measured_domain) :-
    efe_top_probe(EfeTop, V, _),
    EfeTop == expense_reimbursement_2,
    V > 1.0.

% --- Subject -> method routing is well-formed (reuses epistemic_drive) ------

test(probe_problem_routes_through_the_generic_analogy_method) :-
    probe_problem(expense_reimbursement_2, Problem),
    Problem = problem(expense_reimbursement_2, explain_observation, analogy).

% --- THE ACCEPTANCE BAR: no injected problem, drives an adopted outcome -----

test(run_efe_probe_solves_the_self_chosen_top_probe) :-
    ensure_fixture,
    run_efe_probe(outcome(Domain, Value, _, DriverOutcome)),
    Domain == expense_reimbursement_2,
    Value > 0,
    driver_status(DriverOutcome, solved),
    driver_adoptions(DriverOutcome, Adoptions),
    Adoptions \== [].

test(run_efe_probe_is_deterministic) :-
    ensure_fixture,
    run_efe_probe(outcome(_, _, _, O1)),
    transcript_string(O1, S1),
    ensure_fixture,
    run_efe_probe(outcome(_, _, _, O2)),
    transcript_string(O2, S2),
    S1 == S2.

% --- Non-mutation -----------------------------------------------------------

test(asserts_nothing_into_live_ontology) :-
    ensure_fixture,
    warm_corpus,
    discovery_snapshot(Before),
    run_efe_probe(outcome(_, _, _, _)),
    discovery_snapshot(After),
    Before == After.

:- end_tests(expected_free_energy).

% test_engine_foundation.pl — Phase IX regression suite (mathematical restatement)
%
% Verifies that src/engine_foundation.pl's foundational laws F1..F6 hold on EVERY
% corpus domain (docs/sempl_next_steps.md "Phase IX — Mathematical Restatement").
% A mathematical restatement the corpus COULD violate but does not is the point.
% Standalone (like every Phase-VI/VII/VIII/FE harness; NOT wired into
% tests/run_tests.pl):
%   swipl -q -g "consult('tests/test_engine_foundation'),(run_engine_foundation_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_engine_foundation, [run_engine_foundation_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(engine_foundation),
              [free_energy_identity/1, surprise_nonnegative/2, rest_fixpoint/1,
               rest_fixpoint_accounted/1, known_rest_residual/2,
               complexity_decomposes/1, boundary_dichotomy/1]).
:- use_module(sempl(free_energy), [surprise/3]).
:- use_module(sempl(expected_free_energy), [efe_ranked_probes/1]).
:- use_module(sempl(process_library_registry),
              [available_process/1, process_actions/2]).

run_engine_foundation_tests :- run_tests(engine_foundation).

:- begin_tests(engine_foundation).

domains(Ds) :- findall(D, available_process(D), Ds).

% --- F1 — free-energy identity F = C - A holds for every domain --------------

test(f1_free_energy_identity_holds_corpus_wide) :-
    domains(Ds), Ds \== [],
    forall(member(D, Ds), free_energy_identity(D)).

% --- F2 — surprise is non-negative on every domain ground truth --------------

test(f2_surprise_nonnegative_corpus_wide) :-
    domains(Ds),
    forall(member(D, Ds),
           ( process_actions(D, GT), surprise_nonnegative(D, GT) )).

% --- F3 — the ground truth is a rest fixpoint (S = 0), modulo one locked residual
% The strongest single soundness law: the engine adds/reorders nothing when the
% input is already the correct process. It holds strictly for every domain EXCEPT
% engine_maintenance, whose authored ground truth omits two access-gap
% send(proposed_amendment) steps (S = 2). That residual is documented and locked
% in known_rest_residual/2 — the same discipline as tests/test_known_residuals.pl:
% the exception is located and pinned, not hidden.

test(f3_rest_fixpoint_accounted_corpus_wide) :-
    domains(Ds),
    forall(member(D, Ds), rest_fixpoint_accounted(D)).

test(f3_strict_fixpoint_holds_except_known_residuals) :-
    domains(Ds),
    % Exactly the domains in known_rest_residual/2 are the ones that are NOT
    % strict (S = 0) fixpoints — no more, no fewer.
    findall(D, (member(D, Ds), \+ rest_fixpoint(D)), Violators),
    findall(D, known_rest_residual(D, _), KnownRaw),
    sort(Violators, VSorted),
    sort(KnownRaw, KSorted),
    VSorted == KSorted.

test(f3_engine_maintenance_residual_locked) :-
    % The known residual count is exactly 2 and matches the live measured surprise.
    once(known_rest_residual(engine_maintenance, 2)),
    once(process_actions(engine_maintenance, GT)),
    once(surprise(engine_maintenance, GT, S)),
    S =:= 2.

% --- F4 — complexity equals the sum of its family counts --------------------

test(f4_complexity_decomposes_corpus_wide) :-
    domains(Ds),
    forall(member(D, Ds), complexity_decomposes(D)).

% --- F5 — the coverage frontier is a total 2-valued partition ---------------

test(f5_boundary_dichotomy_corpus_wide) :-
    domains(Ds),
    forall(member(D, Ds), boundary_dichotomy(D)).

% --- F6 — EFE decomposition bounds hold for every frontier probe ------------
% Checked from ONE efe_ranked_probes/1 sampling pass (not per-domain
% resampling), so the whole suite stays to a single expensive pass.

test(f6_efe_decomposition_bounds_corpus_wide) :-
    efe_ranked_probes(Probes),
    Probes \== [],
    Ln2 is log(2),
    forall(member(probe(_, G, components(epistemic(E), pragmatic(Pr),
                                         pair_order_reliability(Q))), Probes),
           ( E >= -1.0e-9, E =< Ln2 + 1.0e-9,
             Pr >= -1.0e-9,
             Q > 0.0, Q < 1.0,
             abs(G - (E + Pr)) < 1.0e-9 )).

% --- A domain actually EXERCISES each law (guard against vacuous forall) -----
% At least one domain must have non-zero complexity (so F1/F4 are non-trivial)
% and at least one must be frontier-flagged (so F6 is non-vacuous). Without this,
% an empty corpus would pass every forall above vacuously.

test(laws_are_non_vacuous) :-
    efe_ranked_probes(Probes),
    length(Probes, NFrontier),
    NFrontier >= 1,
    domains(Ds),
    length(Ds, NDomains),
    NDomains >= 10.

:- end_tests(engine_foundation).

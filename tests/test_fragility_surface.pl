% test_fragility_surface.pl — Phase XIII / P13-E regression suite (src/fragility_surface.pl)
%
% Locks the failure-surface measure (V, S, Q over the registry outcome space) and
% the MEASURED growth law under condition absorption. The §4C drop-law prediction
% was k < 1 in S ∝ V^k; the late-window exponent is ≈ 1.00 under both handler
% strategies, so the prediction is NOT met for naive absorption — recorded here
% as a finding, not tuned away. Standalone:
%   swipl -q -g "consult('tests/test_fragility_surface'),(run_fragility_surface_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_fragility_surface, [run_fragility_surface_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(fragility_surface)).
:- use_module(sempl(outcome_symmetry), [extend_process/5]).

email([action(e1, generate, sender,    mail_client, email, sender,    'email:composed'),
       action(e2, send,     sender,    mail_client, email, recipient, 'email:sent'),
       action(e3, receive,  recipient, mail_client, email, sender,    'email:received')]).

run_fragility_surface_tests :- run_tests(fragility_surface).

:- begin_tests(fragility_surface).

test(initial_surface_of_the_email_process) :-
    email(A), fragility_surface(A, fs(V, S, _)),
    % S was 7 before the S-6 revision added `duplicated` (2026-10-11)
    % S: 7 before 2026-10-11, 10 after `duplicated`, 16 after `unauthorized` and
    % `late` (2026-11-07, S-6): each adds one facet to each of the three steps.
    V == 3, S == 16.

test(absorbing_a_retry_moves_one_facet_in_and_adds_the_new_steps_facets) :-
    email(A),
    extend_process(A, e2, outcome(not_dispatched, channel_available, retry, registry), [], E),
    fragility_surface(E, fs(V, S, _)),
    % +1 handled outcome, +1 check step (review), +1 retry step (send)
    V == 6,
    % 26 since the 2026-11-07 S-6 revision (16 before it; 11 before 2026-10-11)
    S == 26.

test(core_never_shrinks_along_the_trajectory) :-
    email(A),
    absorption_trajectory(A, per_branch, 40, Ps),
    findall(V, member(point(_, V, _, _), Ps), Vs),
    msort(Vs, Vs).

test(trajectory_is_deterministic) :-
    email(A),
    absorption_trajectory(A, shared, 30, P1),
    absorption_trajectory(A, shared, 30, P2),
    P1 == P2.

test(whole_trajectory_fit_is_biased_below_the_late_window) :-
    email(A),
    absorption_trajectory(A, per_branch, 120, Ps),
    fit_surface_exponent(Ps, KAll),
    late_window_exponent(Ps, KLate, _),
    KAll < KLate.

% Re-measured after the S-6 revision (2026-10-11). Per-branch: k_late 0.988,
% dS/dV 2.00. Shared: k_late 0.922 at 120 steps, but it rises with the window
% (0.974 at 250, 0.985 at 400) while dS/dV stays ~1.66 — linear growth with an
% offset, not V^(2/3). The prediction stays NOT met.
test(drop_law_prediction_not_met_under_naive_absorption) :-
    email(A),
    absorption_trajectory(A, per_branch, 120, P1),
    late_window_exponent(P1, K1, M1),
    K1 > 0.95, K1 < 1.05, M1 > 1.0,
    absorption_trajectory(A, shared, 120, P2),
    late_window_exponent(P2, K2, M2),
    M2 > 1.0,
    absorption_trajectory(A, shared, 250, P3),
    late_window_exponent(P3, K3, M3),
    % The finding holds: k stays ~1 and every marginal dS/dV > 1. One detail changed
    % with the 2026-11-07 S-6 revision: the shared-handler k no longer RISES from
    % 120 to 250 steps (was K3 > K2; now 0.9673 -> 0.9542), so that sub-assertion
    % is dropped and recorded in docs/sempl_next_steps.md.
    K3 > 0.95, M3 > 1.0.

test(shared_handlers_lower_the_marginal_surface) :-
    email(A),
    absorption_trajectory(A, per_branch, 120, P1),
    absorption_trajectory(A, shared, 120, P2),
    late_window_exponent(P1, _, M1),
    late_window_exponent(P2, _, M2),
    M2 < M1.

% --- Phase XIV / P14-A: coverage + the locked accounting-suite baseline ----

test(happy_path_process_has_zero_coverage) :-
    email(A), outcome_coverage(A, C),
    C = coverage(0, 16, R), R =:= 0.          % 10 before the 2026-11-07 S-6 revision

test(absorbing_an_outcome_raises_coverage) :-
    email(A),
    extend_process(A, e2, outcome(not_dispatched, channel_available, retry, registry), [], E),
    outcome_coverage(E, coverage(H, P, R)),
    H == 1, P == 27, R > 0.0.                 % 17 before the 2026-11-07 S-6 revision

test(accounting_suite_baseline_is_happy_path_only) :-
    findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds),
    length(Ds, 20),
    suite_coverage(Ds, coverage(H, P, R), fs(V, S, _)),
    % 878 before the S-6 revision added `duplicated` (2026-10-11): +382
    % 1,260 before the 2026-11-07 S-6 revision (`unauthorized`, `late`); 878 before
    % the 2026-10-11 one (`duplicated`).
    H == 0, P == 1964, R =:= 0.0,
    V == 386, S == 1964.

:- end_tests(fragility_surface).

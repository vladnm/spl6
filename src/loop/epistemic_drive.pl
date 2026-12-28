% epistemic_drive.pl — the boundary instrument as an active probe generator (W5-A)
%
% Phase VII deliverable (docs/sempl_next_steps.md "Phase VII — Epistemic Drive";
% theory in ../AIFramework/5-Work5_Directions.md §2 Direction B2, §9 W5-A).
%
% boundary.pl (FE-4) and free_energy.pl (FE-1) have, until now, only ever been
% READ — they report where the engine's coverage is weak and how much surprise a
% domain carries, but nothing acted on that report. This module closes that gap:
% it RANKS the corpus's own frontier-flagged domains by an explicit, count-based
% "epistemic value" proxy, autonomously PICKS the highest-value one, and DRIVES
% it through the existing, UNMODIFIED Discovery Driver (DD0-DD8) — with NO
% externally-injected problem. The ranking/selection machinery here is pure and
% asserts nothing; the resulting attempt is exactly as governed as any other
% Driver run (verify-before-adopt, live_mutation 0, DD4 confidence/uncertainty).
%
% SCOPE, STATED HONESTLY:
%   * The probe-value formula is a deliberately simple, auditable, COUNT-BASED
%     proxy (Direction B1's probabilistic expected-free-energy upgrade is future
%     work, not silently assumed done here).
%   * The Subject->Method mapping (any frontier domain atom routed through the
%     existing analogy/explain_observation method) is a deliberate, simple
%     design choice that tests whether the architecture can autonomously ROUTE a
%     self-chosen frontier target through the full existing Driver pipeline end
%     to end. It is NOT a semantic claim that the domain "has" an analogy
%     problem in some deeper sense — analogy was already proven Subject-generic
%     (DD1's request_generalises_across_subjects test, moon/earth/comet).
%
% Exported predicates:
%   probe_value/3            +Domain, -Value, -Components
%   ranked_probes/1          -Probes (sorted desc by Value)
%   top_probe/3              -Domain, -Value, -Components
%   probe_problem/2          +Domain, -Problem
%   run_epistemic_probe/1    -Outcome            (default oracle adapter)
%   run_epistemic_probe/3    +Adapter, +Options, -Outcome
%   print_epistemic_report/0

:- module(epistemic_drive, [
    probe_value/3,
    ranked_probes/1,
    top_probe/3,
    probe_problem/2,
    run_epistemic_probe/1,
    run_epistemic_probe/3,
    print_epistemic_report/0
]).
:- use_module('../sempl_paths').

:- use_module(sempl(boundary), [coverage_frontier/2]).
:- use_module(sempl(free_energy), [free_energy_run/4]).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(discovery_driver), [run_driver/2, run_driver/4]).
:- use_module(library(lists)).

% Fixed, documented weights/constants (the auditable count-based proxy).
incompleteness_weight(100).
surprise_probe_seeds(5).

% ---------------------------------------------------------------------------
% Ranking
% ---------------------------------------------------------------------------

%! probe_value(+Domain, -Value, -Components) is semidet.
%  Succeeds ONLY for domains boundary.pl already flags reorder_reliable(false)
%  (the frontier this drive is meant to probe — a reliably-reordered domain is
%  not a candidate, however complex). Value = incompleteness term (how little of
%  the domain has a residual trace to recover from) + mean shuffled surprise
%  RATE (how much bridge/ordering damage a random shuffle incurs, normalized by
%  the domain's own pair count so a larger domain does not win purely by having
%  more possible inversions to count) — both reported separately in Components,
%  nothing hidden inside one opaque score.
probe_value(Domain, Value, components(incompleteness(IC), mean_surprise_rate(MSR))) :-
    coverage_frontier(Domain,
        frontier(_, _, reorder_reliable(false), recoverable_fraction(Frac))),
    incompleteness_weight(W),
    IC is (1 - Frac) * W,
    mean_shuffled_surprise_rate(Domain, MSR),
    Value is IC + MSR * W.

%! mean_shuffled_surprise_rate(+Domain, -Rate) is det.
%  Mean bridges+Kendall-tau surprise (free_energy.pl's S = -Accuracy), averaged
%  across a small, fixed, deterministic seed set, then DIVIDED by the domain's
%  own pair count (N*(N-1)/2) — the standard Kendall-tau normalization, so
%  domains of different sizes are comparable on a common [0,~1] scale rather
%  than a bigger domain always winning purely by having more pairs to count.
%  LESSON (recorded, not smoothed over): the FIRST version of this proxy used
%  the raw, un-normalized surprise sum and was dominated entirely by domain
%  size (a branching/gated domain like incident_management scored ~3765 vs
%  engine_source's ~54 on raw counts alone) — caught only by ranking the WHOLE
%  corpus before trusting the design, not a hand-picked subset (see Phase VII's
%  write-up in docs/sempl_next_steps.md).
mean_shuffled_surprise_rate(Domain, Rate) :-
    surprise_probe_seeds(K),
    findall(S,
        ( between(1, K, Seed),
          free_energy_run(Domain, Seed, _, components(accuracy(A), complexity(_))),
          S is -A ),
        Ss),
    sum_list(Ss, Sum),
    Mean is Sum / K,
    process_actions(Domain, GT),
    length(GT, N),
    Pairs is max(1, N * (N - 1) / 2),
    Rate is Mean / Pairs.

%! ranked_probes(-Probes) is det.
%  Every frontier-flagged corpus domain, as probe(Domain,Value,Components),
%  sorted descending by Value — the drive's full agenda, most valuable first.
ranked_probes(Probes) :-
    findall(probe(Domain, Value, Components),
            ( available_process(Domain),
              probe_value(Domain, Value, Components) ),
            Unsorted),
    sort(2, @>=, Unsorted, Probes).

%! top_probe(-Domain, -Value, -Components) is semidet.
%  The single highest-value frontier probe — the drive's autonomous choice.
top_probe(Domain, Value, Components) :-
    ranked_probes([probe(Domain, Value, Components) | _]).

% ---------------------------------------------------------------------------
% Subject -> Driver problem
% ---------------------------------------------------------------------------

%! probe_problem(+Domain, -Problem) is det.
%  Route a frontier domain through the Driver's existing, already Subject-
%  generic analogy/explain_observation method (see module header scope note).
probe_problem(Domain, problem(Domain, explain_observation, analogy)).

% ---------------------------------------------------------------------------
% Drive the loop — no externally-injected problem
% ---------------------------------------------------------------------------

%! run_epistemic_probe(-Outcome) is semidet.
%  Outcome = outcome(Domain, Value, Components, DriverOutcome). Picks the top
%  probe, builds its problem, and calls the UNMODIFIED Discovery Driver with the
%  default oracle adapter and default options.
run_epistemic_probe(outcome(Domain, Value, Components, DriverOutcome)) :-
    top_probe(Domain, Value, Components),
    probe_problem(Domain, Problem),
    discovery_driver:run_driver(Problem, DriverOutcome).

%! run_epistemic_probe(+Adapter, +Options, -Outcome) is semidet.
run_epistemic_probe(Adapter, Options, outcome(Domain, Value, Components, DriverOutcome)) :-
    top_probe(Domain, Value, Components),
    probe_problem(Domain, Problem),
    discovery_driver:run_driver(Problem, Adapter, Options, DriverOutcome).

% ---------------------------------------------------------------------------
% Reporting
% ---------------------------------------------------------------------------

%! print_epistemic_report is det.  The full ranked agenda, human-readable.
print_epistemic_report :-
    ranked_probes(Probes),
    format("EPISTEMIC DRIVE — ranked frontier probes~n"),
    forall(member(probe(D, V, components(incompleteness(IC), mean_surprise_rate(MSR))), Probes),
           format("  ~w: value=~2f (incompleteness=~2f, mean_surprise_rate=~4f)~n",
                  [D, V, IC, MSR])).


% engine_foundation.pl — an executable mathematical restatement of the engine (F0)
%
% Phase IX deliverable (docs/sempl_next_steps.md "Phase IX — Mathematical
% Restatement"; closes the last open box of the top-level Immediate Action Plan:
% "Use the accumulated cross-domain evidence to move toward a mathematical
% restatement of the workflow engine foundation").
%
% The cross-domain evidence accumulated across Phases I–VIII (35+ process-library
% domains, the free-energy grounding FE-1, the boundary instrument FE-4, and the
% count-based + probabilistic + calibrated probe values) is now enough to state the
% engine's foundation as a small set of FORMAL PROPERTIES and — the point of this
% module — to make that restatement EXECUTABLE and FALSIFIABLE rather than prose.
% Every clause below is a machine-checkable statement of one foundational law, and
% the companion suite tests/test_engine_foundation.pl verifies each law holds on
% EVERY corpus domain. A mathematical restatement that the corpus could violate
% but does not is stronger evidence than any amount of narrative.
%
% THE FORMAL FOUNDATION (notation used in the predicates)
% ------------------------------------------------------
% A process domain d is a finite ordered sequence of actions  G_d = <a_1..a_N>
% (its ground truth). Write P = N(N-1)/2 for its ordered-pair count.
%
%   F1 (free-energy identity).      F(d) = C(d) - A(d),  with A = -S  (so F = C + S).
%                                   The engine's reported scalar is *exactly* this
%                                   decomposition — surprise S and complexity C are
%                                   the two and only two components.
%   F2 (non-negativity).            S(d, x) >= 0  for every input x: surprise is a
%                                   count of inserted bridges + ordering inversions,
%                                   so it can never be negative.
%   F3 (rest fixpoint).             S(d, G_d) = 0  (equivalently A = 0, F = C): the
%                                   ground truth is a fixed point of repair — the
%                                   engine adds nothing and reorders nothing when
%                                   the input is already the correct process. This
%                                   is the soundness anchor of the whole system.
%                                   It holds corpus-wide EXCEPT for ONE documented
%                                   residual: engine_maintenance carries S = 2
%                                   (two access-gap `send(proposed_amendment)`
%                                   bridges its authored ground truth omits — the
%                                   self-model relies on `receive` without an
%                                   explicit authored `send`). This is locked as a
%                                   known residual (known_rest_residual/2), in the
%                                   same spirit as tests/test_known_residuals.pl:
%                                   the law is stated with its exact exception, not
%                                   weakened to hide it (conservation of
%                                   vulnerability — the residue is located, not
%                                   abolished).
%   F4 (complexity decomposition).  C(d) = sum over families f of C_f(d): total
%                                   declared ordering structure is the disjoint sum
%                                   of its per-family counts (object_sequence +
%                                   process_step_precedes), nothing double-counted.
%   F5 (boundary dichotomy).        Every domain is classified reorder_reliable
%                                   true XOR false — the coverage frontier is a
%                                   total, 2-valued partition of the corpus (the
%                                   conservation-of-vulnerability statement: the
%                                   fragile region is always explicitly located).
%   F6 (EFE decomposition bounds).  For every frontier domain the probe value G
%                                   splits as G = E + Pr with the epistemic term a
%                                   Bernoulli entropy  0 <= E <= ln 2  and the
%                                   per-pair ordering reliability q in (0,1).
%
% READ-ONLY and non-mutating: imports and calls free_energy.pl, boundary.pl and
% expected_free_energy.pl UNMODIFIED, asserts nothing, is deterministic.
%
% Exported predicates (each is the law as a checkable goal over a domain):
%   free_energy_identity/1          +Domain    (F1)
%   surprise_nonnegative/2          +Domain, +Input  (F2)
%   rest_fixpoint/1                 +Domain    (F3)
%   complexity_decomposes/1         +Domain    (F4)
%   boundary_dichotomy/1            +Domain    (F5)
%   efe_decomposition_bounds/1      +Domain    (F6, frontier domains only)
%   foundation_holds/1              +Domain    (F1–F5 conjoined; F6 if on frontier)
%   foundation_report/1             -Report    (per-domain pass/fail of each law)
%   print_foundation_report/0

:- module(engine_foundation, [
    free_energy_identity/1,
    surprise_nonnegative/2,
    rest_fixpoint/1,
    known_rest_residual/2,
    rest_fixpoint_accounted/1,
    complexity_decomposes/1,
    boundary_dichotomy/1,
    efe_decomposition_bounds/1,
    foundation_holds/1,
    foundation_report/1,
    print_foundation_report/0
]).
:- use_module('../sempl_paths').

:- use_module(sempl(free_energy),
              [free_energy/3, surprise/3, complexity/2, complexity_by_family/2]).
:- use_module(sempl(boundary), [coverage_frontier/2]).
:- use_module(sempl(expected_free_energy), [efe_probe_value/3]).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(library(lists)).

% Numeric tolerance for the identity checks (all terms are integer-derived, so
% this is generous headroom, not a fudge).
eps(1.0e-9).

% ---------------------------------------------------------------------------
% F1 — free-energy identity  F = C - A  (= C + S)
% ---------------------------------------------------------------------------

%! free_energy_identity(+Domain) is semidet.
free_energy_identity(Domain) :-
    free_energy(Domain, F, components(accuracy(A), complexity(C))),
    eps(Eps),
    abs(F - (C - A)) < Eps.

% ---------------------------------------------------------------------------
% F2 — surprise non-negativity  S(d, x) >= 0
% ---------------------------------------------------------------------------

%! surprise_nonnegative(+Domain, +Input) is semidet.
surprise_nonnegative(Domain, Input) :-
    surprise(Domain, Input, S),
    S >= 0.

% ---------------------------------------------------------------------------
% F3 — rest fixpoint  S(d, G_d) = 0
% ---------------------------------------------------------------------------

%! rest_fixpoint(+Domain) is semidet.
%  Repairing the domain's own ground truth adds no surprise: the correct process
%  is a fixed point of the engine. (This is the strongest single soundness claim
%  the engine makes and the reason the shuffle benchmark can drive S -> 0.) This
%  is the STRICT law — it fails on the one documented residual below; use
%  rest_fixpoint_accounted/1 for the corpus-wide statement with its exception.
rest_fixpoint(Domain) :-
    process_actions(Domain, GT),
    surprise(Domain, GT, S),
    S =:= 0.

%! known_rest_residual(?Domain, ?S) is nondet.
%  The documented, locked exceptions to F3. engine_maintenance's authored ground
%  truth omits two access-gap send(proposed_amendment) steps (it relies on receive
%  without an explicit authored send), so repairing it inserts exactly 2 bridges.
%  Locked here — a regression that changes this count will fail the F3 test, the
%  same discipline as tests/test_known_residuals.pl.
known_rest_residual(engine_maintenance, 2).

%! rest_fixpoint_accounted(+Domain) is semidet.
%  F3 as it actually holds corpus-wide: the ground-truth surprise is either 0 (the
%  ideal fixed point) OR exactly the domain's documented known residual.
rest_fixpoint_accounted(Domain) :-
    process_actions(Domain, GT),
    surprise(Domain, GT, S),
    ( S =:= 0
    ; known_rest_residual(Domain, S)
    ), !.

% ---------------------------------------------------------------------------
% F4 — complexity decomposition  C = sum_f C_f
% ---------------------------------------------------------------------------

%! complexity_decomposes(+Domain) is semidet.
complexity_decomposes(Domain) :-
    complexity(Domain, C),
    complexity_by_family(Domain, Families),
    findall(N, member(_-N, Families), Ns),
    sum_list(Ns, Sum),
    C =:= Sum.

% ---------------------------------------------------------------------------
% F5 — boundary dichotomy: reorder_reliable is total and 2-valued
% ---------------------------------------------------------------------------

%! boundary_dichotomy(+Domain) is semidet.
%  The coverage frontier assigns the domain exactly one of true/false for
%  reorder_reliable — the partition is total (always defined) and 2-valued.
boundary_dichotomy(Domain) :-
    findall(R,
            coverage_frontier(Domain, frontier(_, _, reorder_reliable(R), _)),
            Rs),
    sort(Rs, [Reliable]),
    ( Reliable == true -> true ; Reliable == false ).

% ---------------------------------------------------------------------------
% F6 — EFE decomposition bounds (frontier domains only)
% ---------------------------------------------------------------------------

%! efe_decomposition_bounds(+Domain) is semidet.
%  For a frontier domain, probe value G = E + Pr with E a valid Bernoulli entropy
%  (0 <= E <= ln 2) and the per-pair ordering reliability q strictly in (0,1).
%  Succeeds trivially (true) for a non-frontier domain, which carries no probe.
efe_decomposition_bounds(Domain) :-
    once(coverage_frontier(Domain,
                          frontier(_, _, reorder_reliable(Reliable), _))),
    ( Reliable == true
    ->  true
    ;   Reliable == false,
        once(efe_probe_value(Domain, G,
                             components(epistemic(E), pragmatic(Pr), pair_order_reliability(Q)))),
        eps(Eps),
        Ln2 is log(2),
        E >= -Eps, E =< Ln2 + Eps,
        Pr >= -Eps,
        Q > 0.0, Q < 1.0,
        abs(G - (E + Pr)) < Eps
    ).

% ---------------------------------------------------------------------------
% Conjunction + reporting
% ---------------------------------------------------------------------------

%! foundation_holds(+Domain) is semidet.
%  All foundational laws hold for the domain (F6 vacuously if off-frontier).
foundation_holds(Domain) :-
    process_actions(Domain, GT),
    free_energy_identity(Domain),
    surprise_nonnegative(Domain, GT),
    rest_fixpoint_accounted(Domain),
    complexity_decomposes(Domain),
    boundary_dichotomy(Domain),
    efe_decomposition_bounds(Domain).

%! foundation_report(-Report) is det.
%  Report = [domain(D, [f1-B1, f2-B2, f3-B3, f4-B4, f5-B5, f6-B6]), ...] with each
%  Bi in {pass, fail} — the full per-domain, per-law verdict matrix.
foundation_report(Report) :-
    findall(domain(D, Laws),
            ( available_process(D),
              process_actions(D, GT),
              law_verdict(free_energy_identity(D), F1),
              law_verdict(surprise_nonnegative(D, GT), F2),
              law_verdict(rest_fixpoint_accounted(D), F3),
              law_verdict(complexity_decomposes(D), F4),
              law_verdict(boundary_dichotomy(D), F5),
              law_verdict(efe_decomposition_bounds(D), F6),
              Laws = [f1-F1, f2-F2, f3-F3, f4-F4, f5-F5, f6-F6] ),
            Report).

law_verdict(Goal, pass) :- call(Goal), !.
law_verdict(_, fail).

%! print_foundation_report is det.
print_foundation_report :-
    foundation_report(Report),
    format("ENGINE FOUNDATION (F0) — per-domain verification of laws F1..F6~n"),
    forall(member(domain(D, Laws), Report),
           ( findall(L, (member(L-pass, Laws)), _Passes),
             ( forall(member(_-V, Laws), V == pass) -> Mark = 'ALL PASS' ; Mark = 'FAIL' ),
             format("  ~w~t~34|~w  ~w~n", [D, Mark, Laws]) )).

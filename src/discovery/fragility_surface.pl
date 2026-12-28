% fragility_surface.pl — the failure surface of a process (Phase XIII / P13-E; minimal W5-F)
%
% docs/sempl_next_steps.md "Phase XIII", P13-E; ../AIFramework/5-Work5_Directions.md
% §4 (Direction D) and §4C G2.
%
% Measures, over the registry outcome space (data/outcome_space.pl):
%
%   V  (robustness core)  = Σ over actions of (1 intended + handled alternatives)
%   S  (fragility surface) = Σ over actions of the alternatives NO arm handles
%   Q  = S / V^(2/3)        (the isoperimetric read-out, analogy value d = 3)
%
% Every action — including the check and handler steps an extension adds — has
% its own outcome space, so a bigger process has a bigger surface. Absorbing a
% condition moves one facet into the core but adds the new steps' own facets.
% The §4C drop-law prediction is that S grows SUB-linearly in V (k < 1 in
% S ∝ V^k; the drop's value is 2/3) as conditions are absorbed.
%
% absorption_trajectory/4 measures it: starting from a process, absorb unhandled
% facets one at a time (breadth-first: the original steps' facets before the
% facets of steps that absorbing created), recording (V, S, Q) after each step;
% fit_surface_exponent/2 fits k by least squares on ln S vs ln V. Two handler
% strategies are measured: per_branch (every arm gets its own handler steps) and
% shared (notify/escalate/abort for one actor route to one shared exception
% handler). The exponent is REPORTED AS FOUND — this module predicts nothing.
%
% Read-only: measurement asserts nothing.
%
% Exported predicates:
%   fragility_surface/2       +Structured, -fs(V, S, Q)
%   absorption_trajectory/4   +Structured, +Strategy, +MaxSteps, -Points
%   fit_surface_exponent/2    +Points, -K
%   late_window_exponent/3    +Points, -KLate, -MarginalDSdV
%   surface_report/3          +Structured, +MaxSteps, -Report
%   outcome_coverage/2        +Structured, -coverage(Handled, Possible, Ratio)
%   accounting_domain/1       ?Domain     (accounting-1 + accounting-2 suite)
%   suite_coverage/3          +Domains, -coverage(...), -fs(V, S, Q)

:- module(fragility_surface, [
    fragility_surface/2,
    outcome_coverage/2,
    accounting_domain/1,
    suite_coverage/3,
    absorption_trajectory/4,
    fit_surface_exponent/2,
    late_window_exponent/3,
    surface_report/3,
    coverage_surface/2,
    competence_surface/3,
    merge_checks/3,
    surface_move_verdict/3
]).
:- use_module('../sempl_paths').

:- use_module(sempl(outcome_symmetry), [all_actions/2, surface_outcomes/2, handled_states/3,
                                 unhandled_outcomes/2, extend_process/5]).
:- use_module(sempl(process_library_registry), [process_module/2, process_structured_actions/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(boundary), []).

% ===========================================================================
% Outcome coverage (Phase XIV / P14-A)
% ===========================================================================

%! outcome_coverage(+Structured, -Coverage) is det.
%  Coverage = coverage(Handled, Possible, Ratio): alternative outcomes handled by an
%  outcome-gate arm, over handled + unhandled registry alternatives. A happy-path
%  process has Ratio 0.0.
outcome_coverage(Structured, coverage(H, P, R)) :-
    all_actions(Structured, Acts),
    foldl(handled_count(Structured), Acts, 0, H),
    unhandled_outcomes(Structured, Fs),
    length(Fs, U),
    P is H + U,
    (   P > 0 -> R is H / P ; R = 1.0 ).

handled_count(Structured, action(Id, _, _, _, _, _, _), N0, N) :-
    handled_states(Structured, Id, Hs),
    length(Hs, K),
    N is N0 + K.

%! accounting_domain(?Domain) is nondet.
%  The accounting suite: every library process under accounting-1/ or accounting-2/.
accounting_domain(D) :-
    process_module(D, M),
    module_property(M, file(F)),
    sub_atom(F, _, _, _, '/accounting-').

%! suite_coverage(+Domains, -Coverage, -FS) is det.
%  Coverage and surface summed over a set of library domains (Q from the sums).
suite_coverage(Domains, coverage(H, P, R), fs(V, S, Q)) :-
    foldl(domain_totals, Domains, t(0, 0, 0, 0), t(H, P, V, S)),
    (   P > 0 -> R is H / P ; R = 1.0 ),
    (   V > 0 -> Q is S / V ** (2/3) ; Q = 0.0 ).

domain_totals(D, t(H0, P0, V0, S0), t(H, P, V, S)) :-
    once(process_structured_actions(D, A)),
    outcome_coverage(A, coverage(H1, P1, _)),
    fragility_surface(A, fs(V1, S1, _)),
    H is H0 + H1, P is P0 + P1, V is V0 + V1, S is S0 + S1.

%! fragility_surface(+Structured, -FS) is det.  FS = fs(V, S, Q).
fragility_surface(Structured, fs(V, S, Q)) :-
    all_actions(Structured, Acts),
    foldl(action_volume(Structured), Acts, 0, V),
    unhandled_outcomes(Structured, Facets),
    length(Facets, S),
    (   V > 0 -> Q is S / V ** (2/3) ; Q = 0.0 ).

action_volume(Structured, action(Id, _, _, _, _, _, _), V0, V) :-
    handled_states(Structured, Id, Handled),
    length(Handled, H),
    V is V0 + 1 + H.

%! absorption_trajectory(+Structured, +Strategy, +MaxSteps, -Points) is det.
%  Strategy ∈ {per_branch, shared}. Points = [point(Step, V, S, Q), ...], the
%  first at Step 0 (before any absorption).
absorption_trajectory(Structured, Strategy, MaxSteps, Points) :-
    unhandled_outcomes(Structured, Queue),
    fragility_surface(Structured, fs(V0, S0, Q0)),
    absorb_loop(Structured, Queue, Strategy, 1, MaxSteps, Rest),
    Points = [point(0, V0, S0, Q0) | Rest].

absorb_loop(_, [], _, _, _, []) :- !.
absorb_loop(_, _, _, Step, Max, []) :- Step > Max, !.
absorb_loop(P0, [facet(Id, St, C, H) | Queue], Strategy, Step, Max, Points) :-
    (   extend_process(P0, Id, outcome(St, C, H, registry), [handlers(Strategy)], P1)
    ->  all_actions(P0, Old), all_actions(P1, New),
        subtract(New, Old, Added),
        new_facets(P1, Added, Fresh),
        append(Queue, Fresh, Queue1),
        fragility_surface(P1, fs(V, S, Q)),
        Points = [point(Step, V, S, Q) | Rest],
        Step1 is Step + 1,
        absorb_loop(P1, Queue1, Strategy, Step1, Max, Rest)
    ;   absorb_loop(P0, Queue, Strategy, Step, Max, Points)   % already handled
    ).

new_facets(Structured, Added, Facets) :-
    findall(facet(Id, S, C, H),
            ( member(A, Added), A = action(Id, _, _, _, _, _, _),
              surface_outcomes(A, Os),
              handled_states(Structured, Id, Handled),
              member(outcome(S, C, H, _), Os),
              \+ memberchk(S, Handled) ),
            Facets).

%! fit_surface_exponent(+Points, -K) is semidet.
%  Least-squares slope of ln S on ln V over the points with S > 0 and V > 0.
fit_surface_exponent(Points, K) :-
    findall(X-Y, ( member(point(_, V, S, _), Points), V > 0, S > 0,
                   X is log(V), Y is log(S) ), XYs),
    length(XYs, N), N >= 2,
    foldl([X-Y, sx(A0, B0, C0, D0), sx(A, B, C, D)]>>
              ( A is A0 + X, B is B0 + Y, C is C0 + X * X, D is D0 + X * Y ),
          XYs, sx(0, 0, 0, 0), sx(SX, SY, SXX, SXY)),
    Den is N * SXX - SX * SX,
    Den =\= 0,
    K is (N * SXY - SX * SY) / Den.

%! late_window_exponent(+Points, -KLate, -Marginal) is semidet.
%  The exponent fitted on the second half of the trajectory, and the marginal
%  surface per unit of core there, dS/dV. A whole-trajectory fit is biased low
%  by the starting intercept (S0/V0 is large for a small process), so the late
%  window is the honest read-out of the asymptotic growth law.
late_window_exponent(Points, KLate, Marginal) :-
    length(Points, L), H is L // 2, H >= 2,
    length(Early, H), append(Early, Late, Points),
    fit_surface_exponent(Late, KLate),
    last(Early, point(_, Vm, Sm, _)), last(Points, point(_, Vl, Sl, _)),
    Vl > Vm,
    Marginal is (Sl - Sm) / (Vl - Vm).

%! surface_report(+Structured, +MaxSteps, -Report) is det.
%  Report = surface(initial(FS0), per_branch(Fit), shared(Fit)) with
%  Fit = fit(KAll, KLate, MarginalDSdV, LastPoint).
surface_report(Structured, MaxSteps, surface(initial(FS0), per_branch(F1), shared(F2))) :-
    fragility_surface(Structured, FS0),
    strategy_fit(Structured, per_branch, MaxSteps, F1),
    strategy_fit(Structured, shared, MaxSteps, F2).

strategy_fit(Structured, Strategy, MaxSteps, fit(KAll, KLate, Marginal, Last)) :-
    absorption_trajectory(Structured, Strategy, MaxSteps, Points),
    ( fit_surface_exponent(Points, KAll) -> true ; KAll = undefined ),
    ( late_window_exponent(Points, KLate, Marginal) -> true ; KLate = undefined, Marginal = undefined ),
    last(Points, Last).

% ===========================================================================
% W5-F (Phase XXI): the coverage surface and surface-lowering moves
% ===========================================================================
%
% The outcome surface above (V, S, Q over the outcome space) is joined by the
% COVERAGE surface: the competence region of the repair engine around a process.
%   states   the ground truth and every one-step perturbation of it: each single
%            dropped step, each swap of two adjacent steps
%   covered  boundary:within_coverage/2 accepts the state's repair
%   V_c      covered states; S_c the EDGE boundary: edges from a covered state to
%            a failing one (each perturbation is joined to the ground truth; a
%            perturbation fails when its repair violates a declared order)
%   Q_c      S_c / V_c^((d-1)/d), with d = 2 stated (the perturbation graph is a
%            star around the ground truth plus its one-step neighbours)
% A SURFACE MOVE is judged by one rule: accept iff Q falls and V does not
% (surface_move_verdict/3). Measurement asserts nothing; moves stay proposals.
%
%   coverage_surface/2       +Actions-or-domain(D), -cs(Vc, Sc, Qc, states(N))
%   surface_move_verdict/3   +fs/cs Before, +fs/cs After, -Verdict

coverage_surface(domain(D), CS) :- !,
    once(process_library_registry:process_actions(D, A)), coverage_surface_(D, A, CS).
coverage_surface(actions(D, A), CS) :- coverage_surface_(D, A, CS).

coverage_surface_(D, GT, cs(Vc, Sc, Qc, states(N))) :-
    perturbations(GT, Ps),
    findall(C, ( member(P, [GT | Ps]), ( covered(D, P) -> C = 1 ; C = 0 ) ), Cs),
    length(Cs, N), sum_list(Cs, Vc),
    Cs = [CGT | CPs],
    % the EDGE boundary (as in the Cheeger constant): the edges from a covered
    % state to a failing one. Every perturbation is joined to the ground truth.
    (   CGT =:= 1 -> aggregate_all(count, member(0, CPs), Sc)
    ;   aggregate_all(count, member(1, CPs), Sc)
    ),
    (   Vc > 0 -> Qc is Sc / Vc ** (1 / 2) ; Qc = 0.0 ).

covered(D, P) :- catch(boundary:within_coverage(D, P), _, fail), !.

perturbations(GT, Ps) :-
    length(GT, N),
    findall(P, ( between(1, N, K), nth1(K, GT, _, P) ), Drops),
    findall(P, ( N1 is N - 1, between(1, N1, K), swap_at(GT, K, P) ), Swaps),
    append(Drops, Swaps, Ps).

swap_at(L, K, P) :-
    K1 is K - 1, length(Pre, K1), append(Pre, [X, Y | Post], L), append(Pre, [Y, X | Post], P).

%! surface_move_verdict(+Before, +After, -Verdict) is det.
%  Before/After = fs(V, S, Q) or cs(V, S, Q, _). accept iff Q falls with V not falling.
surface_move_verdict(B, A, Verdict) :-
    surface_vq(B, V0, Q0), surface_vq(A, V1, Q1),
    (   V1 < V0 -> Verdict = reject(volume_shrinks(V0, V1))
    ;   Q1 < Q0 - 1.0e-9 -> Verdict = accept(q(Q0, Q1), v(V0, V1))
    ;   Verdict = reject(q_not_lowered(Q0, Q1))
    ).

surface_vq(fs(V, _, Q), V, Q).
surface_vq(cs(V, _, Q, _), V, Q).
surface_vq(ms(V, _, Q), V, Q).

%! competence_surface(+BaseIds, +Structured, -ms(Vc, S, Q)) is det.
%  For judging moves on the OUTCOME surface: Vc counts competence on the ORIGINAL
%  steps only (each step's intended outcome plus the alternatives it now handles);
%  S is the whole unhandled surface (handler and check steps fail too); Q = S/Vc^(2/3).
%  Without this, removing handler steps would look like a loss of competence.
competence_surface(Base, S0, ms(Vc, S, Q)) :-
    findall(N, ( member(Id, Base), handled_states(S0, Id, Hs), length(Hs, K), N is 1 + K ), Ns),
    sum_list(Ns, Vc),
    unhandled_outcomes(S0, Fs), length(Fs, S),
    ( Vc > 0 -> Q is S / Vc ** (2/3) ; Q = 0.0 ).

%! merge_checks(+Structured, +StepId, -Merged) is semidet.
%  BOUNDARY SMOOTHING (W5-F): the check steps an outcome extension put in front of
%  StepId (ids StepId_chk_*) become ONE check of all their conditions. Every handled
%  outcome stays handled; the merged check exposes one step's facets instead of
%  several. Fails when fewer than two checks precede the step.
merge_checks(S0, StepId, S) :-
    atom_concat(StepId, '_chk_', Pre),
    include(is_check(Pre), S0, Checks), Checks = [action(_, V, A, T, O, X, _) | _],
    length(Checks, N), N >= 2,
    atom_concat(StepId, '_chk_all', Id), atomic_list_concat([O, ':conditions_checked'], R),
    exclude(is_check(Pre), S0, S1),
    nth1(K, S1, action(StepId, _, _, _, _, _, _)), !,
    nth1(K, S, action(Id, V, A, T, O, X, R), S1).

is_check(Pre, action(Id, _, _, _, _, _, _)) :- atom(Id), sub_atom(Id, 0, _, _, Pre).

% boundary.pl — the coverage-frontier / fragility instrument (Phase III / FE-4)
%
% The conservation-of-vulnerability principle (see
% ../AIFramework/TheoreticalFoundations_FreeEnergy.md §3) says an optimised system
% cannot abolish fragility, only relocate it — so the honest contribution is to
% make the fragile boundary EXPLICIT and REPORTED rather than let the engine fail
% silently at the edge of what its ontology covers. This module does that.
%
% It answers two questions about a domain and an input:
%
%   * coverage_frontier(Domain, Frontier) — a per-domain metric of where the
%     engine is reliable: how many steps, how much of the ordering is DETERMINED
%     by declared constraints vs left ambiguous, whether an arbitrary shuffle is
%     reliably re-ordered (the F1 signal), and what fraction of steps are
%     recoverable if dropped (the incompleteness signal).
%   * within_coverage(Domain, Input) — a semidet GATE: does repairing Input land
%     inside the covered region (all declared ordering constraints respected)?
%     When it fails, boundary_reason/3 classifies WHY.
%
% The concrete boundary this instrument makes explicit is the known **F1
% gap-invisible disorder** limitation the FE-2 engine_source self-model
% re-exposed: a gap-free dependency DAG shuffled into disorder skips the presort,
% so the engine passes it through WITHOUT re-deriving a valid order. Such an
% input is OUTSIDE coverage — the engine must FLAG it (boundary(gap_invisible_
% disorder)), never silently return the disordered repair as if solved.
%
% Pure and read-only: repairs are non-mutating and the module asserts nothing.
%
% Exported predicates:
%   coverage_frontier/2     +Domain, -Frontier
%   coverage_recoverable_fraction/2  +Domain, -Frac   (repair-free fraction accessor)
%   within_coverage/2       +Domain, +Input        (semidet gate)
%   boundary_reason/3       +Domain, +Input, -Reason
%   boundary_confidence/3   +Domain, +Input, -Confidence   (high|medium|low)
%   ordering_constraint_violation/2  +Domain, +OrderedActions
%   print_boundary_report/0
%   print_boundary_report/1 +Domain

:- module(boundary, [
    coverage_frontier/2,
    coverage_recoverable_fraction/2,
    within_coverage/2,
    boundary_reason/3,
    boundary_confidence/3,
    ordering_constraint_violation/2,
    print_boundary_report/0,
    print_boundary_report/1
]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_library_registry), [process_actions/2, available_process/1]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(library(lists)).
:- use_module(library(random), [random_permutation/2]).
% set_random/1 is a builtin — do NOT import it.

% Number of seeds used to probe whether a domain's shuffles are reliably ordered.
reorder_probe_seeds(10).

% ---------------------------------------------------------------------------
% Declared ordering constraints (the boundary of what the ontology fixes)
% ---------------------------------------------------------------------------

domain_objects(Domain, Objs) :-
    process_actions(Domain, GT),
    findall(O, member(action(_, _, _, _, O, _, _), GT), Os0),
    sort(Os0, Objs).

%! ordering_constraint_violation(+Domain, +Ordered) is semidet.
%  True iff the repaired Ordered list does NOT reconstruct the domain's
%  ground-truth order — i.e. it carries a non-zero Kendall-tau ordering distance
%  from the authored order, restricted to the ids present in both. This is
%  exactly the criterion the shuffle benchmark uses to score a repair, so it
%  cleanly separates a correct repair (sales: distance 0 on every shuffle) from
%  an F1 gap-invisible passthrough (engine_source: the shuffle is not re-ordered).
ordering_constraint_violation(Domain, Ordered) :-
    process_actions(Domain, GT),
    action_ids(GT, GTids),
    action_ids(Ordered, ROrder0),
    include(in_ids(GTids), ROrder0, ROrder),
    pairwise_inversions(GTids, ROrder, V),
    V > 0.

action_ids(Actions, Ids) :-
    findall(Id, member(action(Id, _, _, _, _, _, _), Actions), Ids).

in_ids(Ids, Id) :- memberchk(Id, Ids).

%! pairwise_inversions(+GTids, +RIds, -N) is det.  Kendall-style ordering distance.
pairwise_inversions(GTids, RIds, N) :-
    aggregate_all(count,
        ( nth0(I, GTids, A), nth0(J, GTids, B), I < J,
          nth0(RA, RIds, A), nth0(RB, RIds, B), RA > RB ),
        N).

step_precedes_pair(Domain, From, To) :- process_model:process_step_precedes(Domain, From, To).
step_precedes_pair(Domain, From, To) :- process_model:process_step_precedes(Domain, From, To, _).

% ---------------------------------------------------------------------------
% The coverage gate
% ---------------------------------------------------------------------------

%! within_coverage(+Domain, +Input) is semidet.
%  Repair Input; succeed iff the result respects every declared ordering
%  constraint of the domain. Failure => the input is at/over the boundary.
within_coverage(Domain, Input) :-
    once(repair_process(Input, Repaired)),
    \+ ordering_constraint_violation(Domain, Repaired).

%! boundary_reason(+Domain, +Input, -Reason) is semidet.
%  Succeeds only when Input is OUTSIDE coverage, giving the reason:
%   * gap_invisible_disorder — repaired with NO bridges yet violates ordering
%     (the F1 case: a gap-free shuffle the presort was skipped for);
%   * ordering_ambiguity — a violation despite some repair activity.
boundary_reason(Domain, Input, Reason) :-
    once(repair_process(Input, Repaired)),
    ordering_constraint_violation(Domain, Repaired),
    ( count_bridges(Input, Repaired, 0)
    ->  Reason = gap_invisible_disorder
    ;   Reason = ordering_ambiguity ).

count_bridges(Input, Repaired, N) :-
    length(Input, LI),
    length(Repaired, LR),
    N is max(0, LR - LI).

%! boundary_confidence(+Domain, +Input, -Confidence) is det.
%  The confidence downgrade a Driver can consume: an in-coverage repair is high
%  confidence; a boundary input is low (the engine cannot vouch for it and should
%  escalate rather than claim it solved).
boundary_confidence(Domain, Input, Confidence) :-
    ( within_coverage(Domain, Input) -> Confidence = high ; Confidence = low ).

% ---------------------------------------------------------------------------
% Per-domain coverage frontier
% ---------------------------------------------------------------------------

%! coverage_frontier(+Domain, -Frontier) is det.
%  Frontier = frontier(steps(N), declared_orderings(D), reorder_reliable(Bool),
%                       recoverable_fraction(Frac)).
%  reorder_reliable is the F1 signal: are all probe shuffles re-ordered inside
%  coverage? recoverable_fraction is the incompleteness signal: the share of
%  steps whose object recurs elsewhere or has a declared precedence neighbour, so
%  a dropped copy leaves a residual trace to reconstruct from.
coverage_frontier(Domain, frontier(steps(N), declared_orderings(D),
                                   reorder_reliable(Reliable),
                                   recoverable_fraction(Frac))) :-
    process_actions(Domain, GT),
    length(GT, N),
    declared_ordering_count(Domain, D),
    reorder_reliable(Domain, GT, Reliable),
    recoverable_fraction(Domain, GT, Frac).

declared_ordering_count(Domain, D) :-
    domain_objects(Domain, Objs),
    findall(A-B, ( process_model:object_sequence(A, before, B, _),
                   memberchk(A, Objs), memberchk(B, Objs) ), OS0),
    sort(OS0, OS),
    findall(F-T, step_precedes_pair(Domain, F, T), SP0),
    sort(SP0, SP),
    length(OS, NOS),
    length(SP, NSP),
    D is NOS + NSP.

%! reorder_reliable(+Domain, +GT, -Bool) is det.
%  true iff every probe shuffle repairs inside coverage; false if any shuffle
%  lands outside (the F1-vulnerable region).
reorder_reliable(Domain, GT, Reliable) :-
    reorder_probe_seeds(K),
    ( ( between(1, K, Seed),
        set_random(seed(Seed)),
        random_permutation(GT, Shuffled),
        \+ within_coverage(Domain, Shuffled) )
    ->  Reliable = false
    ;   Reliable = true ).

%! coverage_recoverable_fraction(+Domain, -Frac) is det.
%  The recoverable_fraction component of coverage_frontier/2 computed DIRECTLY —
%  purely structural (object recurrence over the ground truth), running NO repairs.
%  coverage_frontier/2 itself also computes reorder_reliable/3, which DOES perform
%  seeded repairs; callers that only need the incompleteness fraction (e.g. the EFE
%  novelty term) must use this accessor to honour their no-extra-repairs design.
coverage_recoverable_fraction(Domain, Frac) :-
    process_actions(Domain, GT),
    recoverable_fraction(Domain, GT, Frac).

%! recoverable_fraction(+Domain, +GT, -Frac) is det.
recoverable_fraction(_Domain, GT, Frac) :-
    length(GT, N),
    ( N =:= 0
    ->  Frac = 1.0
    ;   include(step_recoverable(GT), GT, Recoverable),
        length(Recoverable, R),
        Frac is R / N ).

%! step_recoverable(+GT, +Action) is semidet.
%  The step's object recurs in another step (a residual trace remains if this
%  copy is dropped).
step_recoverable(GT, action(Id, _, _, _, Obj, _, _)) :-
    aggregate_all(count,
        ( member(action(Id2, _, _, _, Obj, _, _), GT), Id2 \== Id ),
        Count),
    Count >= 1.

% ---------------------------------------------------------------------------
% Reporting
% ---------------------------------------------------------------------------

%! print_boundary_report is det.  Frontier + coverage verdict for every domain.
print_boundary_report :-
    forall(available_process(Domain),
           catch(print_boundary_report(Domain), E,
                 format("~w~n  (error: ~w)~n", [Domain, E]))).

%! print_boundary_report(+Domain) is det.
print_boundary_report(Domain) :-
    coverage_frontier(Domain, frontier(steps(N), declared_orderings(D),
                                       reorder_reliable(Reliable),
                                       recoverable_fraction(Frac))),
    ( Reliable == true -> Verdict = covered ; Verdict = boundary(gap_invisible_disorder) ),
    format("~w~n", [Domain]),
    format("  steps=~w  declared_orderings=~w  reorder_reliable=~w  recoverable_fraction=~3f~n",
           [N, D, Reliable, Frac]),
    format("  coverage: ~w~n", [Verdict]).

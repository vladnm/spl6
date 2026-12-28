% assumption_revision.pl — the revision operation (Work 5, Direction C / W5-C)
%
% Phase VI, P6-C (docs/sempl_next_steps.md "Phase VI"; ../AIFramework/
% 5-Work5_Directions.md §3/C2, §9 W5-C). Given a `mus_2cycle/3` candidate
% (assumption_audit, W5-B) — two directly-contradicting facts — decides which
% one to KEEP using free-energy-style scoring alone, never a sibling lookup or
% analogy. Read-only with respect to the LIVE ontology: both candidates are
% asserted only transiently (`setup_call_cleanup`); nothing survives a call.
%
% A KEY EMPIRICAL FINDING THAT SHAPED THIS MODULE'S DESIGN (recorded honestly,
% not smoothed over): the most literal reading of W5-C's spec — "re-run
% free-energy minimisation… keep the change only if it lowers F" using
% `free_energy.pl`'s existing DOMAIN-WIDE `surprise/3` (aggregate Kendall-tau
% over every pair in the process) — was tried FIRST and gives the WRONG
% answer. Measured on `returns_process_seed_1` across 40 seeded shuffles: total
% aggregate surprise was 581 with the CORRECT fact asserted (identical to the
% no-fact baseline — the correct fact is redundant with what the dataflow
% already derives) but only 433 with the WRONG fact asserted — LOWER, because
% forcing one strong extra edge into the graph can incidentally help the
% topological sorter recover several OTHER, unrelated pairs even while it gets
% the one contested pair backwards. An aggregate metric is blind to which pair
% improved. The fix, used throughout this module: score the candidate ONLY on
% the pair the contradiction is actually ABOUT — `pair_accuracy_rate/5` asks
% "does asserting this fact make repair place THIS contested pair in the same
% relative order the recorded ground truth does, across many shuffles?" —
% never "did the whole chain's total ordering-violation count go down." This
% is not a weaker substitute for free energy; it is the DIRECTION C's C2
% instruction taken literally — "lowers F on the ANOMALOUS/BOUNDARY CASE" — the
% boundary case here specifically being the two contradicting facts' own
% object pair, not the rest of an unrelated chain. On the SAME seed, the
% pair-scoped rate is 0.975 for the correct fact vs 0.700 for the wrong one —
% cleanly discriminating where the aggregate metric did not.
%
% NON-CIRCULARITY: `pair_accuracy_rate/5` compares the repaired order to the
% supplied GroundTruthActions (the seed's own recorded process instance) — the
% exact same thing `free_energy.pl`'s registry-based `surprise/3` uses per
% corpus domain. It does not consult either candidate fact's own claimed
% direction as the standard to score against; it measures which one more
% RELIABLY reconstructs the recorded instance from a scrambled presentation.
% This module takes GroundTruthActions as an explicit argument (rather than
% looking it up via `process_actions/2`) because Phase VI's precedent-free
% seeds (tests/test_precedent_free_benchmark.pl, P6-A) are deliberately NOT
% registered process_library domains — kept as pure fixtures so nothing in the
% existing corpus/guardrails is perturbed (see that file's header). A future
% increment could register a seed as a real domain and use `free_energy.pl`'s
% domain-based accessors directly; this module works either way.
%
% CROSS-DOMAIN HELD-OUT CHECK (Direction C's C4 discipline): every candidate
% fact here is asserted under the seed's OWN unique domain atom
% (`returns_process_seed_1`, …), so it structurally cannot affect any
% EXISTING corpus domain's `effective_step_precedes/3` — `cross_domain_
% unaffected/2` verifies this explicitly (not merely by construction) against
% a fixed held-out domain list, using `free_energy.pl` UNMODIFIED.
%
% Exported predicates:
%   resolve_contradiction/6   +Kind, +Fact1, +Fact2, +GT, +Actions, -Verdict
%   pair_accuracy_rate/5      +Kind, +Fact, +GT, +Actions, -Rate
%   cross_domain_unaffected/2 +Kind, +Fact           (semidet)
%   held_out_domains/1        -Domains
%   decision_margin/1         -Margin
%   default_seed_count/1      -N
%   revision_snapshot/1       -Snapshot   (non-mutation invariant)

:- module(assumption_revision, [
    resolve_contradiction/6,
    pair_accuracy_rate/5,
    cross_domain_unaffected/2,
    held_out_domains/1,
    decision_margin/1,
    default_seed_count/1,
    revision_snapshot/1
]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(free_energy), [free_energy/3]).
:- use_module(library(lists)).
:- use_module(library(random), [random_permutation/2]).
:- use_module(library(aggregate), [aggregate_all/3]).

default_seed_count(40).
decision_margin(0.10).
shuffle_seed_base(20260930).

%! held_out_domains(-Domains) is det.
%  A fixed, small set of EXISTING, already-registered corpus domains used to
%  verify a candidate fact (asserted under a seed's own unique domain atom)
%  leaves unrelated domains' free energy untouched.
held_out_domains([sales, engine_execution, engine_maintenance]).

% ============================================================================
% Fact <-> pair dispatch (Kind-generic, mirrors assumption_audit.pl)
% ============================================================================

fact_pair(process_step_precedes, process_step_precedes(_, A, B, _), A, B).
fact_pair(process_step_precedes, process_step_precedes(_, A, B), A, B).
fact_pair(object_sequence, object_sequence(A, before, B, _), A, B).
fact_pair(object_sequence, object_sequence(A, before, B), A, B).

assert_fact(Fact) :- assertz(process_model:Fact).
retract_fact(Fact) :- retract(process_model:Fact).

% ============================================================================
% Pair-scoped accuracy — the fix for the whole-domain-aggregate pitfall
% ============================================================================

index_of(Id, Actions, Ix) :- nth0(Ix, Actions, action(Id, _, _, _, _, _, _)), !.

%! pair_gt_order(+GT, +A, +B, -Order) is det.  Order = before | after, per GT.
pair_gt_order(GT, A, B, before) :- index_of(A, GT, IA), index_of(B, GT, IB), IA < IB, !.
pair_gt_order(_, _, _, after).

pair_holds(before, A, B, Repaired) :-
    index_of(A, Repaired, IA), index_of(B, Repaired, IB), IA < IB.
pair_holds(after, A, B, Repaired) :-
    index_of(A, Repaired, IA), index_of(B, Repaired, IB), IA > IB.

%! pair_accuracy_rate(+Kind, +Fact, +GT, +Actions, -Rate) is det.
%  Assert Fact transiently. Across default_seed_count/1 seeded shuffles of
%  Actions, Rate = the fraction whose repaired output places the pair Fact is
%  ABOUT in the same relative order the recorded GT instance does.
pair_accuracy_rate(Kind, Fact, GT, Actions, Rate) :-
    fact_pair(Kind, Fact, A, B),
    pair_gt_order(GT, A, B, Order),
    default_seed_count(N),
    shuffle_seed_base(Base),
    setup_call_cleanup(
        assert_fact(Fact),
        findall(Hit,
            ( between(1, N, K), Seed is Base + K,
              set_random(seed(Seed)),
              random_permutation(Actions, Shuffled),
              once(repair_process(Shuffled, Repaired)),
              ( pair_holds(Order, A, B, Repaired) -> Hit = 1 ; Hit = 0 ) ),
            Hits),
        retract_fact(Fact)),
    sum_list(Hits, Sum),
    Rate is Sum / N.

% ============================================================================
% The revision decision
% ============================================================================

%! resolve_contradiction(+Kind, +Fact1, +Fact2, +GT, +Actions, -Verdict) is det.
%  Verdict = resolved(Kept, Retracted, evidence(RateKept, RateOther))
%          | ambiguous(evidence(Rate1, Rate2))   (rates within decision_margin/1)
resolve_contradiction(Kind, Fact1, Fact2, GT, Actions, Verdict) :-
    pair_accuracy_rate(Kind, Fact1, GT, Actions, R1),
    pair_accuracy_rate(Kind, Fact2, GT, Actions, R2),
    decision_margin(Margin),
    Diff is abs(R1 - R2),
    (   Diff < Margin
    ->  Verdict = ambiguous(evidence(R1, R2))
    ;   R1 > R2
    ->  Verdict = resolved(Fact1, Fact2, evidence(R1, R2))
    ;   Verdict = resolved(Fact2, Fact1, evidence(R2, R1))
    ).

% ============================================================================
% Held-out cross-domain check (Direction C's C4 discipline)
% ============================================================================

%! cross_domain_unaffected(+Kind, +Fact) is semidet.
%  True iff asserting Fact (domain-scoped to the seed's own unique atom)
%  leaves every held_out_domains/1 domain's free_energy/3 result unchanged.
cross_domain_unaffected(Kind, Fact) :-
    held_out_domains(Domains),
    forall(member(D, Domains), once(free_energy(D, _, _))),   % warm
    findall(D-F, (member(D, Domains), once(free_energy(D, F, _))), Before),
    setup_call_cleanup(
        assert_fact_generic(Kind, Fact),
        findall(D-F, (member(D, Domains), once(free_energy(D, F, _))), After),
        retract_fact_generic(Kind, Fact)),
    Before == After.

assert_fact_generic(_, Fact) :- assert_fact(Fact).
retract_fact_generic(_, Fact) :- retract_fact(Fact).

% ============================================================================
% Non-mutation invariant
% ============================================================================

%! revision_snapshot(-Counts) is det.  Mirrors every other harness's snapshot.
revision_snapshot(counts(OS, SP)) :-
    aggregate_all(count, process_model:object_sequence(_, _, _, _), OS4),
    aggregate_all(count, process_model:object_sequence(_, _, _), OS3),
    OS is OS4 + OS3,
    aggregate_all(count, process_model:process_step_precedes(_, _, _, _), SP4),
    aggregate_all(count, process_model:process_step_precedes(_, _, _), SP3),
    SP is SP4 + SP3.

% ============================================================================
% Honest boundaries (same discipline as Direction C §C4)
% ============================================================================
% - pair_accuracy_rate/5 scores EXACTLY the two facts in a size-2 MUS; it does
%   not generalise to scoring which of >2 candidate resolutions in a larger
%   unsatisfiable core to keep (matches assumption_audit.pl's honest size-2 scope).
% - The decision_margin/1 threshold (0.10) is a judgment call to avoid adopting
%   a winner on noise; a genuinely close case correctly reports `ambiguous`
%   rather than forcing a pick — consistent with Direction C's "keep the
%   change only if it lowers F" (no lowering, no change).
% - cross_domain_unaffected/2's guarantee is currently STRUCTURAL (domain-scoped
%   facts cannot leak) rather than a test of whether a REVISION GENERALISES to
%   other domains (P6-D's job: repeat the whole protocol in a second, unrelated
%   domain, not merely confirm this domain's facts don't leak into others).

% assumption_audit.pl — assumption identification (Work 5, Direction C / W5-B)
%
% Phase VI, P6-B (docs/sempl_next_steps.md "Phase VI"; ../AIFramework/
% 5-Work5_Directions.md §3/C1, §9 W5-B). Computes the four identification
% signals §3/C1 names, so a candidate assumption can be NAMED before it is
% revised (W5-C, not yet built). Pure and read-only: every predicate here
% inspects currently-asserted facts and the corpus; nothing is asserted or
% retracted.
%
% THE FOUR SIGNALS
%
%   1. mus_2cycle/3 — unsatisfiable-core membership (§3/C1.2). The general form
%      (Doyle/de Kleer ATMS, or SAT/CSP minimal-unsatisfiable-subset extraction)
%      is out of scope for this build; what IS built is the exact case Phase
%      VI's benchmark (tests/test_precedent_free_benchmark.pl, P6-A) exercises:
%      a size-2 MUS — two currently-asserted `process_step_precedes` or
%      `object_sequence` facts whose declared orders directly contradict (a
%      2-cycle against `process_model:effective_step_precedes/3` /
%      `effective_object_sequence/3`). This is the SIMPLEST possible
%      unsatisfiable core (either fact alone is satisfiable; both together are
%      not), and it is exactly what a genuine, hand-authored contradiction
%      between two independently-plausible rules produces. Larger MUS (three or
%      more jointly-contradicting facts) is a documented honest limitation
%      (§ Honest boundaries below), not something this module claims to find.
%   2. recurring_boundary_assumption/1 — a domain `src/boundary.pl` (FE-4)
%      already flags as `reorder_reliable(false)` across its probe shuffles is
%      exactly §3/C1.1's "recurring out-of-model pattern" signal. Thin wrap;
%      `boundary.pl` is reused UNMODIFIED.
%   3. sibling_anomaly/1 — an entity violating a regularity its siblings obey
%      (§3/C1.3), generalised beyond the single expense_reimbursement case:
%      `src/control_audit.pl`'s `generalized_control_gap/4` (built for V2a) is
%      already a domain-GENERIC leave-one-out majority-vote MECHANISM (it works
%      for any `process_class/2` + `sensitive_output/3` pair, not just the
%      original disbursement class) — this predicate exposes it as an instance
%      of the general anomaly-against-siblings signal. Honest scope note: the
%      CLASS DEFINITIONS themselves (`process_class/2`, `sensitive_output/3`)
%      remain accounting-specific today; the mechanism generalises, the current
%      instantiation does not yet — registering a genuinely non-accounting class
%      is future work, not claimed here.
%   4. l2_treated_as_l3/3 — a load-bearing fact whose prune is asserted as if
%      universal (an `object_sequence/3` or `/4` fact carries no domain
%      qualifier at all — unlike `process_step_precedes`, which is always
%      scoped to one `Domain`) but is empirically EXERCISED (both its objects
%      appear in the action list) by only one domain in the live corpus — the
%      computational signature of "parallel postulate" (§3/C1.4). Computed
%      fresh from the corpus, not asserted by fiat: measured at 33/51 declared
%      pairs (2026-09-30) as single-domain-supported; 35/53 after P5-C's
%      discovery_process self-model added two discovery_process-only pairs.
%
% SAFETY CONTRACT: read-only throughout. No predicate in this module asserts or
% retracts anything; `assumption_audit_snapshot/1` is provided so callers can
% lock the non-mutation invariant the same way every other harness does.
%
% Exported predicates:
%   mus_2cycle/3                    ?Kind, -Fact1, -Fact2
%   mus_candidates/1                -Candidates
%   recurring_boundary_assumption/1 -Domain
%   sibling_anomaly/1               -Gap
%   l2_treated_as_l3/3              -ObjA, -ObjB, -SupportingDomains
%   assumption_audit_report/1       -Report
%   assumption_audit_snapshot/1     -Snapshot   (non-mutation invariant)
%   print_assumption_audit_report/0

:- module(assumption_audit, [
    mus_2cycle/3,
    mus_candidates/1,
    recurring_boundary_assumption/1,
    sibling_anomaly/1,
    l2_treated_as_l3/3,
    assumption_audit_report/1,
    assumption_audit_snapshot/1,
    print_assumption_audit_report/0
]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(boundary), []).
:- use_module(sempl(control_audit), []).
:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).

% ============================================================================
% 1. mus_2cycle/3 — size-2 minimal unsatisfiable core (unsatisfiable-core signal)
% ============================================================================

%! step_precedes_fact(?Domain, -Term) is nondet.
%  The bare, currently-asserted clause (3- or 4-arity, whichever form exists).
step_precedes_fact(D, process_step_precedes(D, F, T, J)) :-
    process_model:process_step_precedes(D, F, T, J).
step_precedes_fact(D, process_step_precedes(D, F, T)) :-
    process_model:process_step_precedes(D, F, T).

step_precedes_pair(process_step_precedes(_, F, T, _), F, T).
step_precedes_pair(process_step_precedes(_, F, T), F, T).

%! object_sequence_fact(-Term) is nondet.
object_sequence_fact(object_sequence(A, before, B, J)) :-
    process_model:object_sequence(A, before, B, J).
object_sequence_fact(object_sequence(A, before, B)) :-
    process_model:object_sequence(A, before, B).

object_sequence_pair(object_sequence(A, before, B, _), A, B).
object_sequence_pair(object_sequence(A, before, B), A, B).

%! mus_2cycle(?Kind, -Fact1, -Fact2) is nondet.
%  Kind in {process_step_precedes, object_sequence}. Fact1/Fact2 are the two
%  actual asserted clauses (carrying their own justification, if 4-arity) whose
%  declared orders form a direct 2-cycle — deduped (Fact1 @< Fact2, one report
%  per unordered pair).
mus_2cycle(process_step_precedes, Fact1, Fact2) :-
    step_precedes_fact(D, Fact1),
    step_precedes_pair(Fact1, A, B),
    step_precedes_fact(D, Fact2),
    step_precedes_pair(Fact2, B, A),
    Fact1 @< Fact2.
mus_2cycle(object_sequence, Fact1, Fact2) :-
    object_sequence_fact(Fact1),
    object_sequence_pair(Fact1, A, B),
    object_sequence_fact(Fact2),
    object_sequence_pair(Fact2, B, A),
    Fact1 @< Fact2.

%! mus_candidates(-Candidates) is det.
%  Candidates = [mus(Kind, Fact1, Fact2), ...], deduplicated.
mus_candidates(Candidates) :-
    findall(mus(Kind, F1, F2), mus_2cycle(Kind, F1, F2), Raw),
    sort(Raw, Candidates).

% ============================================================================
% 2. recurring_boundary_assumption/1 — thin wrap of boundary.pl (FE-4), unmodified
% ============================================================================

%! recurring_boundary_assumption(-Domain) is nondet.
%  A registered domain whose shuffles are NOT reliably re-ordered across
%  boundary.pl's probe seeds (`reorder_reliable(false)`) — the engine's own
%  "recurring out-of-model pattern" signal, exactly boundary.pl's existing
%  coverage_frontier/2 result, reused without modification.
recurring_boundary_assumption(Domain) :-
    available_process(Domain),
    boundary:coverage_frontier(Domain, frontier(_, _, reorder_reliable(false), _)).

% ============================================================================
% 3. sibling_anomaly/1 — thin wrap of control_audit.pl's generalised leave-one-
%    out majority-vote mechanism (V2a), unmodified
% ============================================================================

%! sibling_anomaly(-Gap) is nondet.
%  Gap = gap(Domain, Class, MissingVerb, Siblings) — an entity violating a
%  regularity a STRICT MAJORITY of its class-siblings obey. The mechanism
%  (`generalized_control_gap/4`) is domain-generic; the class definitions it
%  currently runs over (disbursement/master_data/verification/reporting_
%  reconciliation) are accounting-specific (honest scope note, module header).
sibling_anomaly(gap(Domain, Class, Verb, Siblings)) :-
    control_audit:generalized_control_gap(Domain, Class, Verb, Siblings).

% ============================================================================
% 4. l2_treated_as_l3/3 — a domain-unqualified fact exercised by only ONE domain
% ============================================================================

object_sequence_pair_bare(A, B) :- process_model:object_sequence(A, before, B, _).
object_sequence_pair_bare(A, B) :- process_model:object_sequence(A, before, B).

%! domain_exercises_pair(?Domain, +A, +B) is nondet.
%  True iff both A and B appear as the Object slot of some step in Domain's
%  action list — i.e. Domain's corpus actually USES this ordering fact.
domain_exercises_pair(Domain, A, B) :-
    available_process(Domain),
    once(process_actions(Domain, Acts)),
    once(member(action(_, _, _, _, A, _, _), Acts)),
    once(member(action(_, _, _, _, B, _, _), Acts)).

%! l2_treated_as_l3(-ObjA, -ObjB, -SupportingDomains) is nondet.
%  A declared `object_sequence(ObjA, before, ObjB, ...)` fact — asserted with NO
%  domain qualifier at all, i.e. presented as if universally true — that is
%  empirically exercised by exactly ONE domain's corpus usage. SupportingDomains
%  is that singleton list (kept, not just the count, so the caller can see WHICH
%  domain justifies it — the "parochial assumption masquerading as universal"
%  signal, computed fresh from the corpus every call, never cached/asserted).
l2_treated_as_l3(A, B, SupportingDomains) :-
    setof(A0-B0, object_sequence_pair_bare(A0, B0), Pairs),
    member(A-B, Pairs),
    findall(D, domain_exercises_pair(D, A, B), Ds0),
    sort(Ds0, SupportingDomains),
    length(SupportingDomains, 1).

% ============================================================================
% 5. Aggregate report + non-mutation snapshot
% ============================================================================

%! assumption_audit_report(-Report) is det.
%  Report = report(mus(MUS), boundary(BoundaryDomains), sibling(SiblingGaps),
%                  l2_as_l3(L2Candidates)). Every field computed fresh, nothing
%  asserted; safe to call repeatedly.
assumption_audit_report(report(mus(MUS), boundary(BoundaryDomains),
                               sibling(SiblingGaps), l2_as_l3(L2Candidates))) :-
    forall(available_process(D), ignore(process_actions(D, _))),   % warm corpus
    mus_candidates(MUS),
    findall(D, recurring_boundary_assumption(D), BD0), sort(BD0, BoundaryDomains),
    findall(G, sibling_anomaly(G), SG0), sort(SG0, SiblingGaps),
    findall(l2(A, B, Ds), l2_treated_as_l3(A, B, Ds), L2c0), sort(L2c0, L2Candidates).

%! assumption_audit_snapshot(-Counts) is det.
%  Live-ontology non-mutation invariant (mirrors every other harness's snapshot).
assumption_audit_snapshot(counts(OS, SP)) :-
    aggregate_all(count, process_model:object_sequence(_, _, _, _), OS4),
    aggregate_all(count, process_model:object_sequence(_, _, _), OS3),
    OS is OS4 + OS3,
    aggregate_all(count, process_model:process_step_precedes(_, _, _, _), SP4),
    aggregate_all(count, process_model:process_step_precedes(_, _, _), SP3),
    SP is SP4 + SP3.

%! print_assumption_audit_report is det.
print_assumption_audit_report :-
    assumption_audit_report(report(mus(MUS), boundary(BD), sibling(SG), l2_as_l3(L2))),
    format('~n=== Assumption Audit (W5-B) ===~n', []),
    length(MUS, NMUS), format('mus_2cycle candidates: ~w~n', [NMUS]),
    forall(member(mus(Kind, F1, F2), MUS), format('  [~w] ~q  <->  ~q~n', [Kind, F1, F2])),
    length(BD, NBD), format('recurring boundary domains: ~w ~q~n', [NBD, BD]),
    length(SG, NSG), format('sibling anomalies: ~w~n', [NSG]),
    forall(member(G, SG), format('  ~q~n', [G])),
    length(L2, NL2), format('L2-treated-as-L3 candidates: ~w~n', [NL2]).

% ============================================================================
% Honest boundaries (same discipline as Direction C §C4)
% ============================================================================
% - mus_2cycle/3 finds only SIZE-2 unsatisfiable cores (a direct 2-cycle between
%   two facts). A genuine 3+-fact MUS (no single pair of which is itself
%   contradictory, but the whole set is) requires SAT/CSP-style minimal-
%   correction-set search and is NOT implemented here — it is the natural next
%   increment if a precedent-free seed ever needs one.
% - sibling_anomaly/1's generality is MECHANISM-level, not class-definition
%   level: it will find anomalies in any class control_audit.pl's process_class/2
%   already names, but does not itself propose new classes over new domains.
% - l2_treated_as_l3/3 flags CANDIDATES for review, not proven errors: a
%   single-domain-supported object_sequence fact may simply be a fact that is
%   genuinely specific to that one domain, not a mistaken universalisation. The
%   revision operation (W5-C, not yet built) is what would test each candidate
%   against a held-out cross-domain check before ever proposing a change.

% time_ontology.pl
%
% Ontology of time as a semantic dimension of process actions.
%
% Motivation
% ----------
% An action is an event with temporal extent: a start point and a duration.
% Time reasoning provides two things the engine currently lacks:
%
%   1. Duration as an ordering signal — "fast" actions (authenticate, pay)
%      almost always precede the "slow" actions (deliver, ship) they gate.
%      This is a cross-chain ordering heuristic that does not depend on shared
%      object atoms.
%
%   2. Temporal constraints as graph edges — universal facts like
%      "approval must precede payment" are expressed as temporal_constraint/4
%      and converted to ordering edges in build_temporal_ordering_edges/2,
%      replacing hardcoded process_step_precedes facts for patterns whose
%      ordering is domain-independent.
%
% Structured AuxObject time extension
% ------------------------------------
% The AuxObject slot supports three nested forms (all backward-compatible):
%
%   atom                          — legacy: actor only
%   at(Actor, Location)           — actor + location (from location_ontology)
%   at(Actor, Location, Time)     — fully specified: actor + location + time
%   at(Actor, no_location, Time)  — actor + time, location unspecified
%
% Time term vocabulary:
%   now                           — immediately (zero delay)
%   asap                          — as soon as possible (no fixed bound)
%   within(N, Unit)               — within N units of trigger
%   after(N, Unit)                — at least N units after trigger
%   at_time(Timestamp)            — specific point: date(Y,M,D) or datetime(...)
%   scheduled(Timestamp)          — pre-arranged appointment
%   any                           — unconstrained (default when not specified)
%
% Time units: seconds, minutes, hours, days, weeks, months.
%
% Duration categories (coarse, engine-facing):
%   instant     — sub-second (record, compute, route)
%   fast        — seconds to minutes (authenticate, pay, approve digitally)
%   medium      — minutes to hours (review, inspect, package)
%   slow        — hours to days (ship domestically, process batch)
%   very_slow   — days to weeks (ship internationally, manufacture, audit)
%
% The category ordering instant < fast < medium < slow < very_slow encodes
% which actions precede which when they are on parallel sub-chains that must
% merge before a shared downstream step.

:- module(time_ontology, [
    % Duration
    pattern_duration/2,
    duration_category_order/2,
    duration_precedes/2,
    % Temporal constraints
    temporal_constraint/4,
    temporal_constraint_type/1,
    % AuxObject time accessor
    aux_object_time/2,
    aux_object_time_bound/2,
    % Scoring helpers
    pattern_is_instant/1,
    pattern_is_slow/1,
    patterns_duration_ordered/2,
    % Unit normalisation
    duration_in_seconds/2,
    % Temporal points of object results (qualitative + precise)
    qualitative_time_point/2,
    time_unit_seconds/2,
    time_value_seconds/2,
    time_point_kind/2,
    time_point_rank/3,
    time_point_compare/3,
    time_point_before/2,
    time_point_after/2,
    time_point_same/2,
    time_point_difference/3
]).

:- use_module(library(lists)).

% ============================================================================
% DURATION CATEGORIES
% ============================================================================

%! pattern_duration(+Pattern:atom, -Category:atom) is det.
%  Assigns each pattern atom a coarse duration category.
%  When a pattern can have very different durations in physical vs virtual
%  contexts, the LONGER (physical / worst-case) category is used so the
%  engine never underestimates the time cost.
%
%  Category atoms: instant | fast | medium | slow | very_slow

% --- Instant (< 1 second) ---
% Purely informational / computational steps with no physical component.
pattern_duration(record,        instant).
pattern_duration(store,         instant).
pattern_duration(compare,       instant).
pattern_duration(route,         instant).
pattern_duration(compute,       instant).
pattern_duration(connect,       instant).

% --- Fast (seconds – a few minutes) ---
% Digital transactions and gate decisions.
pattern_duration(authenticate,  fast).
pattern_duration(approve,       fast).
pattern_duration(authorize,     fast).
pattern_duration(confirm,       fast).
pattern_duration(pay,           fast).       % electronic payment
pattern_duration(notify,        fast).       % digital notification dispatch
pattern_duration(send,          fast).       % digital send
pattern_duration(receive,       fast).       % digital receive
pattern_duration(generate,      fast).       % digital artefact creation
pattern_duration(publish,       fast).
pattern_duration(stream,        fast).

% --- Medium (minutes – hours) ---
% Human-review steps and physical preparation.
pattern_duration(review,        medium).
pattern_duration(inspect,       medium).
pattern_duration(monitor,       medium).
pattern_duration(modify,        medium).
pattern_duration(validate,      medium).
pattern_duration(select,        medium).
pattern_duration(prepare,       medium).
pattern_duration(package,       medium).
pattern_duration(offer,         medium).
pattern_duration(request,       medium).
pattern_duration(order,         medium).
pattern_duration(learn,         medium).

% --- Slow (hours – days) ---
% Physical movement or batch processing.
pattern_duration(transfer,      slow).       % physical transfer
pattern_duration(deliver,       slow).       % domestic delivery
pattern_duration(pickup,        slow).
pattern_duration(install,       slow).       % on-site installation
pattern_duration(import,        slow).
pattern_duration(deploy,        slow).
pattern_duration(configure,     slow).
pattern_duration(test,          slow).

% --- Very slow (days – weeks) ---
% International logistics, manufacturing, audits.
pattern_duration(ship,          very_slow).
pattern_duration(manufacture,   very_slow).
pattern_duration(build,         very_slow).
pattern_duration(audit,         very_slow).
pattern_duration(archive,       very_slow).

% ============================================================================
% DURATION CATEGORY ORDERING
% ============================================================================

%! duration_category_order(+Category:atom, -Rank:integer) is det.
%  Numeric rank (lower = shorter).  Used for comparison arithmetic.
duration_category_order(instant,   0).
duration_category_order(fast,      1).
duration_category_order(medium,    2).
duration_category_order(slow,      3).
duration_category_order(very_slow, 4).

%! duration_precedes(+CatA:atom, +CatB:atom) is semidet.
%  True when CatA is strictly shorter than CatB.
duration_precedes(A, B) :-
    duration_category_order(A, RA),
    duration_category_order(B, RB),
    RA < RB.

%! patterns_duration_ordered(+PatA:atom, +PatB:atom) is semidet.
%  True when PatA has a strictly shorter duration category than PatB.
%  Used by score_topo_candidate: prefer placing shorter-duration actions first.
patterns_duration_ordered(PatA, PatB) :-
    pattern_duration(PatA, CatA),
    pattern_duration(PatB, CatB),
    duration_precedes(CatA, CatB).

%! pattern_is_instant(+Pattern:atom) is semidet.
pattern_is_instant(P) :- pattern_duration(P, instant).

%! pattern_is_slow(+Pattern:atom) is semidet.
%  True for slow or very_slow patterns.
pattern_is_slow(P) :- pattern_duration(P, slow).
pattern_is_slow(P) :- pattern_duration(P, very_slow).

% ============================================================================
% TEMPORAL CONSTRAINTS
% ============================================================================

%! temporal_constraint(+PatternA:atom, +PatternB:atom,
%!                     +ConstraintType:atom, +Bound:term) is nondet.
%  Declares a universal temporal ordering constraint between two patterns.
%  "Universal" means it holds regardless of domain when both patterns operate
%  on the same Object (same_traceable_object/2).
%
%  ConstraintType atoms and their semantics:
%
%   precedes(Bound)     A completes before B starts; Bound = within(N, Unit)
%                       means B must start within N units of A completing.
%                       Bound = unbounded means no gap limit (just ordering).
%
%   follows(Bound)      B starts at least N units after A completes.
%                       Bound = after(N, Unit).
%
%   concurrent          A and B overlap in time (neither strictly precedes).
%                       Engine notes but does not add an ordering edge.
%
%  The engine converts precedes constraints to ordering edges in
%  build_temporal_ordering_edges/2 (weight 0.95 — stronger than causal links).

:- discontiguous temporal_constraint/4.

%! temporal_constraint_type(?Type:atom) is nondet.
temporal_constraint_type(precedes).
temporal_constraint_type(follows).
temporal_constraint_type(concurrent).

% ---------------------------------------------------------------------------
% Universal business-process temporal constraints
% These hold for ANY process that contains both patterns on the same object.
% ---------------------------------------------------------------------------

% Gate patterns always precede the actions they gate on the same object.
temporal_constraint(authenticate, approve,   precedes, unbounded).
temporal_constraint(authenticate, pay,       precedes, within(1, hours)).
temporal_constraint(approve,      pay,       precedes, within(24, hours)).
temporal_constraint(approve,      send,      precedes, unbounded).
temporal_constraint(approve,      deliver,   precedes, unbounded).
temporal_constraint(confirm,      send,      precedes, unbounded).
temporal_constraint(confirm,      deliver,   precedes, unbounded).

% Creation precedes movement for the same object.
temporal_constraint(generate,     send,      precedes, unbounded).
temporal_constraint(generate,     deliver,   precedes, unbounded).
temporal_constraint(generate,     notify,    precedes, unbounded).
temporal_constraint(generate,     transfer,  precedes, unbounded).

% Source movement precedes receptor movement.
temporal_constraint(send,         receive,   precedes, unbounded).
temporal_constraint(transfer,     receive,   precedes, unbounded).
temporal_constraint(deliver,      receive,   precedes, within(1, hours)). % physical delivery

% Payment precedes receipt/accounting.
temporal_constraint(pay,          generate,  precedes, within(1, hours)). % transaction record
temporal_constraint(pay,          notify,    precedes, within(1, hours)).

% Review precedes gate.
temporal_constraint(review,       approve,   precedes, within(48, hours)).
temporal_constraint(inspect,      approve,   precedes, unbounded).
temporal_constraint(monitor,      compare,   precedes, unbounded).
temporal_constraint(compare,      generate,  precedes, unbounded).

% Delivery is slow — notification follows shortly after.
temporal_constraint(deliver,      notify,    precedes, within(1, hours)).
temporal_constraint(notify,       receive,   precedes, within(1, hours)).

% Request–receive pair (receptor direction).
temporal_constraint(request,      receive,   precedes, unbounded).
temporal_constraint(order,        receive,   precedes, unbounded).

% Physical events that are necessarily sequential.
temporal_constraint(ship,         deliver,   precedes, unbounded).

% ============================================================================
% UNIT NORMALISATION (approximate, for comparison only)
% ============================================================================

%! duration_in_seconds(+Bound:term, -Seconds:number) is det.
%  Converts a within(N, Unit) or after(N, Unit) bound to an approximate
%  number of seconds.  Used for sorting constraints by urgency.
duration_in_seconds(within(N, seconds), N).
duration_in_seconds(within(N, minutes), S) :- S is N * 60.
duration_in_seconds(within(N, hours),   S) :- S is N * 3600.
duration_in_seconds(within(N, days),    S) :- S is N * 86400.
duration_in_seconds(within(N, weeks),   S) :- S is N * 604800.
duration_in_seconds(after(N, seconds),  N).
duration_in_seconds(after(N, minutes),  S) :- S is N * 60.
duration_in_seconds(after(N, hours),    S) :- S is N * 3600.
duration_in_seconds(after(N, days),     S) :- S is N * 86400.
duration_in_seconds(unbounded,          9999999).

% ============================================================================
% STRUCTURED AuxObject TIME ACCESSOR
% ============================================================================

%! aux_object_time(+AuxObject, -Time:term) is det.
%  Extracts the time component from a structured AuxObject.
%  Returns the atom `any` when no time is specified (backward-compatible).
%
%  Supported forms:
%    at(Actor, Location, Time) → Time
%    at(Actor, Location)       → any
%    atom                      → any
aux_object_time(at(_, _, T), T) :- nonvar(T), !.
aux_object_time(at(_, _),   any) :- !.
aux_object_time(_,           any).

%! aux_object_time_bound(+AuxObject, -BoundSeconds:number) is semidet.
%  True when AuxObject carries an explicit time bound, returning it in seconds.
aux_object_time_bound(AuxObj, Seconds) :-
    aux_object_time(AuxObj, Time),
    Time \= any,
    duration_in_seconds(Time, Seconds).

% ============================================================================
% TEMPORAL POINTS OF OBJECT RESULTS (qualitative + precise)
% ============================================================================
%
% When two actions coincide in every slot except their Result (the coincidence
% axiom: same actor, tool, object, aux — only the Result, i.e. the object's
% state, differs), they must be ORDERED by the time at which each Result holds:
% "morning before evening". A time point may be given in either of two forms,
% and both are answered through one comparison interface.
%
%   Qualitative — a named phase with a fixed position on the daily cycle:
%       dawn < early_morning < morning < noon < afternoon
%            < evening < dusk < early_night < night < late_night < midnight
%     Coarse, units-free; ordered by qualitative_time_point/2 rank.
%
%   Precise — a number paired with a unit, kept as a SEPARATE value so that the
%     magnitude and its unit travel together and exact differences can be
%     computed:
%         time_value(Number, Unit)
%     e.g. time_value(366, days), time_value(15, minutes), time_value(2, years).
%     Units: seconds, minutes, hours, days, weeks, months, years
%     (months/years are calendar approximations, as elsewhere in this file).
%
% The two forms are NOT mixed: a comparison/difference is only defined when both
% points are of the same kind (both qualitative or both precise). This keeps the
% ordering total within a kind and avoids inventing a false mapping from named
% phases to clock seconds.
%
% Interface:
%   time_point_before/2     — strict "A is before B"
%   time_point_after/2      — strict "A is after B"
%   time_point_same/2       — "A and B coincide in time"
%   time_point_compare/3    — Order in {before, after, same}
%   time_point_difference/3 — signed gap B - A
%                               precise      → time_value(D, Unit)
%                               qualitative  → integer phase gap
%                             (positive ⇒ B is after A; negative ⇒ B before A).

%! qualitative_time_point(?Phase:atom, ?Rank:integer) is nondet.
%  Named phases of the daily cycle and their order (lower = earlier in the day).
qualitative_time_point(dawn,          1).
qualitative_time_point(early_morning, 2).
qualitative_time_point(morning,       3).
qualitative_time_point(noon,          4).
qualitative_time_point(midday,        4).   % synonym of noon
qualitative_time_point(afternoon,     5).
qualitative_time_point(evening,       6).
qualitative_time_point(dusk,          7).
qualitative_time_point(early_night,   8).
qualitative_time_point(night,         9).
qualitative_time_point(late_night,   10).
qualitative_time_point(midnight,     11).

%! time_unit_seconds(?Unit:atom, ?Seconds:number) is nondet.
%  Number of seconds in one of each supported time unit. months/years are
%  calendar approximations (30-day month, 365-day year), consistent with the
%  duration_in_seconds approximations above.
time_unit_seconds(seconds, 1).
time_unit_seconds(minutes, 60).
time_unit_seconds(hours,   3600).
time_unit_seconds(days,    86400).
time_unit_seconds(weeks,   604800).
time_unit_seconds(months,  2592000).
time_unit_seconds(years,   31536000).

%! time_value_seconds(+TimeValue:term, -Seconds:number) is semidet.
%  Normalises a precise time point time_value(N, Unit) to seconds.
time_value_seconds(time_value(N, Unit), Seconds) :-
    number(N),
    time_unit_seconds(Unit, Factor),
    Seconds is N * Factor.

%! time_point_kind(+TimePoint:term, -Kind:atom) is semidet.
%  Classifies a time point as `qualitative` (a named phase atom) or `precise`
%  (a time_value(N, Unit) term with a recognised unit).
time_point_kind(P, qualitative) :-
    atom(P),
    qualitative_time_point(P, _),
    !.
time_point_kind(time_value(N, Unit), precise) :-
    number(N),
    time_unit_seconds(Unit, _).

%! time_point_rank(+TimePoint:term, +Kind:atom, -Rank:number) is semidet.
%  The comparable numeric position of a time point within its kind: the phase
%  rank for qualitative points, the second-count for precise points.
time_point_rank(P, qualitative, Rank) :-
    qualitative_time_point(P, Rank).
time_point_rank(TV, precise, Seconds) :-
    time_value_seconds(TV, Seconds).

%! time_point_compare(-Order:atom, +A:term, +B:term) is semidet.
%  Order in {before, after, same}. Defined only when A and B are the SAME kind.
%  Argument order mirrors compare/3 (Order first) for use with predsort etc.
time_point_compare(Order, A, B) :-
    time_point_kind(A, Kind),
    time_point_kind(B, Kind),
    time_point_rank(A, Kind, RA),
    time_point_rank(B, Kind, RB),
    ( RA < RB -> Order = before
    ; RA > RB -> Order = after
    ; Order = same
    ).

%! time_point_before(+A:term, +B:term) is semidet.
%  True when A is strictly before B (same kind). The ordering relation the
%  coincidence axiom uses to sequence two coinciding-slot actions by their
%  object-result time.
time_point_before(A, B) :- time_point_compare(before, A, B).

%! time_point_after(+A:term, +B:term) is semidet.
%  True when A is strictly after B (same kind).
time_point_after(A, B) :- time_point_compare(after, A, B).

%! time_point_same(+A:term, +B:term) is semidet.
%  True when A and B fall at the same time (same kind).
time_point_same(A, B) :- time_point_compare(same, A, B).

%! time_point_difference(+A:term, +B:term, -Diff:term) is semidet.
%  The signed gap B - A. For precise points the result is a time_value: the
%  same unit when A and B share it, otherwise seconds. For qualitative points
%  the result is the integer phase gap. Positive ⇒ B is after A.
time_point_difference(time_value(NA, Unit), time_value(NB, Unit), time_value(D, Unit)) :-
    number(NA), number(NB),
    time_unit_seconds(Unit, _),
    !,
    D is NB - NA.
time_point_difference(A, B, time_value(D, seconds)) :-
    time_value_seconds(A, SA),
    time_value_seconds(B, SB),
    !,
    D is SB - SA.
time_point_difference(A, B, D) :-
    qualitative_time_point(A, RA),
    qualitative_time_point(B, RB),
    D is RB - RA.

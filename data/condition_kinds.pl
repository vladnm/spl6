% condition_kinds.pl — the L3 condition taxonomy (Phase XVIII / S-1, W5-N)
%
% docs/sempl_next_steps.md "Phase XVIII — Semantic Top Synergy", S-1;
% ../AIFramework/5-Work5_Directions.md §4E T2.1.
%
% Every precondition a discovery method names — an outcome condition (outcome
% symmetry), a custody gap (custody), a missing control (analogy) — is typed with
% ONE kind from a small, closed L3 set (seven authored 2026-10-08; `uniqueness`
% added 2026-10-11 from recorded evidence, Phase XVIII S-6). The kind says WHAT sort of precondition
% failed, independent of domain, so the methods can hand findings to one another
% exactly: a custody-kind outcome condition is something the custody method can
% check, and vice versa.
%
% The set is an authored prior (S-1 research-integrity note). Its claim is
% classification coverage on recorded evidence, measured, not "the true kinds of
% failure". A kind with no registry condition is reported by the S-2 audit as
% information — it is evidence where the generic outcome registry is thin.
%
% Exported predicates:
%   condition_kind/2            ?Kind, ?Definition
%   kind_checked_by/2           ?Kind, ?Method   (which discovery method can check it)
%   registry_condition_kind/2   ?Condition, ?Kind   (hand-typed registry conditions)

:- module(condition_kinds, [
    condition_kind/2,
    kind_checked_by/2,
    registry_condition_kind/2
]).

% ---------------------------------------------------------------------------
% The seven kinds
% ---------------------------------------------------------------------------

condition_kind(existence, 'the object, input, receiver or information the action needs exists').
condition_kind(custody,   'the right actor holds the object at the right time, and it stays held in transit').
condition_kind(authority, 'the actor is permitted to perform the action on the object').
condition_kind(validity,  'the object or input is correct, complete and well-formed').
condition_kind(timing,    'the action happens within its deadline, period or window').
condition_kind(capacity,  'the resources, channel, system or person needed are available').
condition_kind(agreement, 'the counterpart accepts, approves or consents').
% ADDED 2026-10-11 (Phase XVIII S-6, human-approved): 22 of the 24 live conditions
% the first seven kinds could not type were "not already done" checks.
condition_kind(uniqueness, 'the action has not already been performed for this object (no duplicate)').

% Which discovery method can check a condition of this kind directly. Custody
% reasoning checks existence and custody natively; analogy carries authority and
% agreement controls (approval, segregation of duties); the remaining kinds are,
% for now, checkable only through observed outcomes (outcome symmetry).
kind_checked_by(existence, custody).
kind_checked_by(custody,   custody).
kind_checked_by(authority, analogy).
kind_checked_by(agreement, analogy).
kind_checked_by(validity,  outcome_symmetry).
kind_checked_by(timing,    outcome_symmetry).
kind_checked_by(capacity,  outcome_symmetry).
kind_checked_by(uniqueness, outcome_symmetry).

% ---------------------------------------------------------------------------
% The registry's conditions (data/outcome_space.pl), typed by hand
% ---------------------------------------------------------------------------

registry_condition_kind(channel_available,        capacity).
registry_condition_kind(receiver_exists,          existence).
registry_condition_kind(transport_reliable,       custody).
registry_condition_kind(sender_dispatched,        custody).
registry_condition_kind(transport_intact,         validity).
registry_condition_kind(inputs_available,         existence).
registry_condition_kind(production_correct,       validity).
registry_condition_kind(object_accessible,        custody).
registry_condition_kind(information_sufficient,   existence).
registry_condition_kind(input_valid,              validity).
registry_condition_kind(criteria_met,             validity).
registry_condition_kind(decision_maker_available, capacity).
registry_condition_kind(resources_available,      capacity).
registry_condition_kind(execution_stable,         capacity).
registry_condition_kind(evidence_sufficient,      existence).
registry_condition_kind(funds_available,          capacity).
registry_condition_kind(provider_willing,         agreement).
registry_condition_kind(not_already_performed,    uniqueness).
registry_condition_kind(actor_authorized,          authority).   % S-6, 2026-11-07
registry_condition_kind(within_deadline,           timing).      % S-6, 2026-11-07

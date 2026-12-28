% outcome_space.pl — the outcome space of an action (Phase XIII / P13-B, W5-K)
%
% docs/sempl_next_steps.md "Phase XIII — Outcome-Symmetry Discovery";
% ../AIFramework/5-Work5_Directions.md §4C (Direction G).
%
% Every action/7 declares ONE intended Result. This registry declares the OTHER
% outcomes an action of a given kind can lawfully have, each paired with the
% CONDITION whose failure produces it and the HANDLING class that absorbs it:
%
%     alternative_outcome(Fundamental, State, Condition, Handling)
%
% reads: "an action of this fundamental type, when Condition does not hold,
% yields State instead of its intended result; a process absorbs that outcome by
% Handling". A non-intended observed result is therefore NOT a symmetry
% violation: it is the same lawful action under an undeclared condition.
%
% Coverage comes from the action's FUNDAMENTAL TYPE (cnl_ontology:verb_pattern/2),
% not from any sibling process — this is what makes outcome-symmetry discovery a
% second, non-analogical route. Honest qualifier (§4C G1): this registry is prior
% VERB knowledge; a result found through it is "no sibling precedent", not "no
% prior knowledge".
%
% Domain-specific outcomes ('email:bounced', 'payment:rejected_by_bank') are NOT
% enumerated here — a generic registry cannot know them. They are obtained, when
% required, from an LLM analysis of the well-specified action
% (src/outcome_symmetry.pl, analyse_action_outcomes/3), boundary-validated
% against handling_class/1 before use.
%
% Exported predicates:
%   alternative_outcome/4          ?Fundamental, ?State, ?Condition, ?Handling
%   pattern_alternative_outcome/4  ?Pattern, ?State, ?Condition, ?Handling
%   receiving_pattern/1            ?Pattern   (movement at the receiving end)
%   handling_class/1               ?Handling
%   handling_rejoins/1             ?Handling  (alternative path rejoins the process)
%   condition_description/2        ?Condition, ?Text

:- module(outcome_space, [
    alternative_outcome/4,
    pattern_alternative_outcome/4,
    receiving_pattern/1,
    handling_class/1,
    handling_rejoins/1,
    condition_description/2
]).

% ---------------------------------------------------------------------------
% Handling classes (the closed whitelist an LLM answer is validated against)
% ---------------------------------------------------------------------------

handling_class(retry).     % repeat the action once the transient condition clears
handling_class(correct).   % correct the input, then repeat the action
handling_class(notify).    % record a notice of the outcome; the path ends here
handling_class(escalate).  % record an escalation for a decision-maker; path ends
handling_class(abort).     % close the object; the path ends here

handling_rejoins(retry).
handling_rejoins(correct).

% ---------------------------------------------------------------------------
% Alternative outcomes by fundamental type
% ---------------------------------------------------------------------------

% movement — sending end (send, deliver, ship, transfer, pay, ...)
alternative_outcome(movement,        not_dispatched, channel_available,         retry).
alternative_outcome(movement,        returned,       receiver_exists,           correct).
alternative_outcome(movement,        lost,           transport_reliable,        retry).
% movement — receiving end (receive, pick_up, import): see receiving_pattern/1
alternative_outcome(movement_in,     not_received,   sender_dispatched,         escalate).
alternative_outcome(movement_in,     damaged,        transport_intact,          correct).
% creation
alternative_outcome(creation,        failed,         inputs_available,          correct).
alternative_outcome(creation,        defective,      production_correct,        correct).
% destruction
alternative_outcome(destruction,     not_completed,  object_accessible,         retry).
% info_processing (review, inspect, record, store, ...)
alternative_outcome(info_processing, inconclusive,   information_sufficient,    escalate).
alternative_outcome(info_processing, erroneous,      input_valid,               correct).
% decision_gate
alternative_outcome(decision_gate,   rejected,       criteria_met,              notify).
alternative_outcome(decision_gate,   pending,        decision_maker_available,  escalate).
% process_control
alternative_outcome(process_control, not_started,    resources_available,       retry).
alternative_outcome(process_control, aborted,        execution_stable,          escalate).
% perception
alternative_outcome(perception,      not_learned,    evidence_sufficient,       escalate).
% duplicated — ADDED 2026-10-11 (Phase XVIII S-6, human-approved L3 revision).
% Evidence: 193 duplicate-like live outcomes across 19 accounting processes in
% BOTH families (accounting-1: 10, accounting-2: 9); with no class for them, 87 of
% those with refinement links were unclassified and the rest forced into ill-fitting
% classes (defective 40, erroneous 23, ...); independently, 22 of the 24 conditions
% the 7-kind taxonomy could not type were "not already done" checks. Fundamentals
% chosen from where the evidence occurs (creation 54, movement 42, movement_in 41,
% info_processing 31, decision_gate 21; process_control had 4 and is left out).
% Handling `notify` is the model's majority choice for these outcomes (85 of 193).
alternative_outcome(creation,        duplicated,     not_already_performed,     notify).
alternative_outcome(movement,        duplicated,     not_already_performed,     notify).
alternative_outcome(movement_in,     duplicated,     not_already_performed,     notify).
alternative_outcome(info_processing, duplicated,     not_already_performed,     notify).
alternative_outcome(decision_gate,   duplicated,     not_already_performed,     notify).

% unauthorized — ADDED 2026-11-07 (Phase XVIII S-6, human-approved L3 revision).
% Evidence (src/l3_revision_evidence.pl, recorded live capture): 57 of the 306
% refinement links the registry could not express, 25 distinct states, 19 processes
% in BOTH families; every matched state reviewed and genuine. Fundamentals with
% >= 5 links (creation 7, movement 11, movement_in 21, info_processing 16;
% decision_gate and process_control had 1 each and are left out). Handling
% `escalate` is the model's majority choice (40 of 57; abort 17).
alternative_outcome(creation,        unauthorized,   actor_authorized,          escalate).
alternative_outcome(movement,        unauthorized,   actor_authorized,          escalate).
alternative_outcome(movement_in,     unauthorized,   actor_authorized,          escalate).
alternative_outcome(info_processing, unauthorized,   actor_authorized,          escalate).

% late — ADDED 2026-11-07 (Phase XVIII S-6, human-approved L3 revision).
% Evidence: 45 links matched, 37 after review (4 system timeouts are capacity, not
% lateness), 18 states, 17 processes in BOTH families. Fundamentals with >= 5 links
% (creation 8, movement 8, movement_in 16, info_processing 11; decision_gate 2 left
% out). Handling `retry` is the model's majority on the reviewed set (17 of 37;
% notify 16 — a near tie, recorded).
alternative_outcome(creation,        late,           within_deadline,           retry).
alternative_outcome(movement,        late,           within_deadline,           retry).
alternative_outcome(movement_in,     late,           within_deadline,           retry).
alternative_outcome(info_processing, late,           within_deadline,           retry).

% Pattern-specific additions on top of the fundamental-type outcomes.
pattern_alternative_outcome(pay,     declined,       funds_available,           notify).
pattern_alternative_outcome(request, refused,        provider_willing,          escalate).
pattern_alternative_outcome(order,   refused,        provider_willing,          escalate).

% Movement patterns at the RECEIVING end use the movement_in outcomes.
receiving_pattern(receive).
receiving_pattern(pick_up).
receiving_pattern(import).

% ---------------------------------------------------------------------------
% Conditions (the preconditions a non-intended outcome witnesses as false)
% ---------------------------------------------------------------------------

condition_description(channel_available,        'the transmission channel is up and the sender is authorised to use it').
condition_description(receiver_exists,          'the addressed receiver exists and accepts the object').
condition_description(transport_reliable,       'the object is not lost in transit').
condition_description(sender_dispatched,        'the counterpart actually dispatched the object').
condition_description(transport_intact,         'the object arrives undamaged').
condition_description(inputs_available,         'all inputs the creation consumes are present').
condition_description(production_correct,       'the produced object meets its specification').
condition_description(object_accessible,        'the object to be destroyed or archived is reachable').
condition_description(information_sufficient,   'the information at hand is enough to reach a result').
condition_description(input_valid,              'the input processed is valid').
condition_description(criteria_met,             'the object meets the decision criteria').
condition_description(decision_maker_available, 'the decision-maker is available to decide').
condition_description(resources_available,      'the resources to start the activity are available').
condition_description(execution_stable,         'the activity runs to completion without interruption').
condition_description(evidence_sufficient,      'the evidence is enough to learn from').
condition_description(funds_available,          'the payer has sufficient funds').
condition_description(provider_willing,         'the provider accepts the request').
condition_description(not_already_performed,    'the action has not already been performed for this object').
condition_description(actor_authorized,         'the actor has the authority to perform this action on the object').
condition_description(within_deadline,          'the action is completed within its period, deadline or window').

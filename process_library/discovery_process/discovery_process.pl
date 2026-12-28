:- module(process_library_discovery_process, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).
:- use_module('../../src/sempl_paths').

% ===========================================================================
% discovery_process.pl — SEMPL models ITS OWN discovery loop as a process
% ===========================================================================
% Phase V deliverable (docs/sempl_next_steps.md "Phase V", P5-C; ../AIFramework/
% 5-Work5_Directions.md §15, §9 W5-J). The P5-A (dynamic method construction) /
% P5-B (the problem-definition attempt controller) loop's OWN control flow —
% define_problem -> attempt_method -> evaluate -> classify_failure ->
% refine_problem -> verify -> adopt — specified and self-audited BEFORE it is
% trusted to run for real, exactly the discipline FE-2's `engine_source`
% self-model and engine_maintenance's governed-loop self-model already apply.
% "Discovery of gaps in the discovery process is not a separate capability to
% build; it is the existing self-maintenance discipline applied one level up."
%
% THE LOOP, as an informational dataflow chain (one worked traversal — the
% Stage-1 P5-B scenario: a misspecified expectation is classified, the problem
% definition is revised, and the revision is verified and adopted):
%
%   problem_definition -> attempt -> verdict -> failure_mode
%     -> [problem_definition revised]
%        -> verification_result -> [problem_definition adopted]
%
% problem_definition is touched at THREE lifecycle stages (dp1 define, dp5
% revise, dp7 adopt) — exactly mirroring engine_maintenance's proposed_amendment
% being touched at propose/approve/commit; the SAME reason applies here: a
% coarse object_sequence naming problem_definition would force an all-before-all
% ordering across its three stages, inverting the loop, so precise
% process_step_precedes pairs are used instead (see below).
%
% HONEST DESIGN NOTES (not smoothed over):
%   * `attempt_method(construct|select)` names TWO alternatives (§13/§14); this
%     self-model represents the CURRENTLY-WIRED path only — `attempt_
%     controller.pl` selects from the registered `methods_ontology.pl` catalog
%     (dp2 uses `select`'s real-world intent but the verb chosen below is
%     `generate`, since `select` is a TRANSFORMATION-lifecycle verb in this
%     engine and cannot introduce a brand-new object — checked empirically,
%     not assumed, before being used here). `construct_next_method` (P5-A) and
%     the `escalate` branch are the documented alternate routes (§9 W5-H/W5-I)
%     and are NOT modelled as an `exclusive_branch` here — this self-model
%     follows the SAME one-worked-path precedent `engine_maintenance.pl`
%     already set (it does not model a "reject" branch either).
%   * dp7 `adopt` is modelled as `approve` by `attempt_controller` itself, NOT
%     a human reviewer — a genuine, honest difference from `engine_maintenance`
%     (whose em4 approve IS a human gate). The CURRENT P5-B build has no
%     separate human-in-the-loop review before adopting a `solved(...)` status;
%     this self-model reflects that reality rather than modelling an
%     aspirational gate that does not exist yet.
% ===========================================================================

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, discovery_process).
process_metadata(session, discovery_process).
process_metadata(title, 'The P5-A/P5-B discovery loop (dynamic method construction + the attempt controller) modelled as a process (self-model, W5-J)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the discovery loop''s own control flow as an informational process: define a problem, attempt a method against it, evaluate the attempt, classify any failure, refine the problem definition when the question (not the method) was wrong, re-verify, and adopt the verified solution.').

% Terminal state: the problem definition reaches its ADOPTED lifecycle stage —
% the right-boundary ordering anchor for the loop.
process_model:process_goal(discovery_process, agent(revision_gate), object(problem_definition), state('problem_definition:adopted')).

% dp1 (define the problem) is the canonical first step of the loop.
process_model:process_start_step(discovery_process, dp1).

% ---------------------------------------------------------------------------
% Object sequence declarations — single-touch cross-object dataflow ordering.
% (problem_definition is MULTI-touch — see process_step_precedes below.)
% ---------------------------------------------------------------------------

process_model:object_sequence(attempt,      before, verdict,
    dataflow_dependency(attempt_before_evaluate)).
process_model:object_sequence(verdict,      before, failure_mode,
    dataflow_dependency(evaluate_before_classify)).

% ---------------------------------------------------------------------------
% Same-object lifecycle / gate-ordering constraints (process_step_precedes/4).
% problem_definition's three touches (define dp1, revise dp5, adopt dp7) need
% precise pairwise edges — a coarse object_sequence would invert the loop
% (see header note, mirrors engine_maintenance's proposed_amendment exactly).
% ---------------------------------------------------------------------------

% The problem is defined before any method is attempted against it.
process_model:process_step_precedes(discovery_process, dp1, dp2,
    lifecycle(define_before_attempt)).

% The problem definition is defined before it can ever be revised.
process_model:process_step_precedes(discovery_process, dp1, dp5,
    lifecycle(define_before_revise)).

% The classified failure mode is what drives the revision.
process_model:process_step_precedes(discovery_process, dp4, dp5,
    gate(classify_before_revise)).

% The revision precedes the re-attempt that verifies it.
process_model:process_step_precedes(discovery_process, dp5, dp6,
    lifecycle(revise_before_reverify)).

% Phase XX K2 (2026-11-07): the controller hands its proposed revision to the
% independent revision_gate, which holds it before it re-derives and adopts.
process_model:process_step_precedes(discovery_process, dp5, dp5s,
    lifecycle(revise_before_handover)).
process_model:process_step_precedes(discovery_process, dp5s, dp5r,
    lifecycle(send_before_receive)).
process_model:process_step_precedes(discovery_process, dp5r, dp6,
    gate(gate_holds_before_reverify)).

% Only a REVISED problem definition is adopted (adopt is the 3rd touch).
process_model:process_step_precedes(discovery_process, dp5, dp7,
    lifecycle(revise_before_adopt)).

% Only a VERIFIED result is adopted — the governance gate of the loop.
process_model:process_step_precedes(discovery_process, dp6, dp7,
    gate(verify_before_adopt)).

% ---------------------------------------------------------------------------
% Entity ontology
% ---------------------------------------------------------------------------

% --- Actor (the single orchestrating agent; problem_definition.pl is a
%     passive data store it calls into, not a separate acting agent) ---
process_entity(attempt_controller, system_component).
% K2 (2026-11-07): the independent gate that admits or refuses a revised question
% (src/revision_gate.pl); it, not the controller, adopts.
process_entity(revision_gate,      system_component).

% --- Objects (informational artifacts of the discovery loop) ---
process_entity(problem_definition,   artifact).
process_entity(attempt,              artifact).
process_entity(verdict,              artifact).
process_entity(failure_mode,         artifact).
process_entity(verification_result,  artifact).
% Work 7 B1b (2026-11-12): the human ANSWERABLE for the gate's automated adoption
% (data/delegation.pl). Not a reviewer in the loop: the note above stands, there is
% no human review before adoption in this build; someone still answers for it.
process_entity(system_owner, individual_person).
% Work 7 B2 (2026-11-11): entities used in the step slots with no declared class
process_entity(adoption_gate, system_component).
process_entity(failure_classifier, system_component).
process_entity(method_selector, system_component).
process_entity(problem_definition_store, system_component).
process_entity(revision_inbox, system_component).
process_entity(verdict_scorer, system_component).
process_entity(verifier, system_component).

% --- Context declarations (falsifiable hypotheses) ---
% Every object in the discovery loop is informational, exactly like
% engine_maintenance's governance-loop artifacts.
process_entity_context(problem_definition,  informational).
process_entity_context(attempt,             informational).
process_entity_context(verdict,             informational).
process_entity_context(failure_mode,        informational).
process_entity_context(verification_result, informational).

% ---------------------------------------------------------------------------
% Normalized steps — the discovery loop as action/7 rows.
% normalized_step(Id, Pattern, Actor, Tool, Object, at(Holder, Location), Result)
% ---------------------------------------------------------------------------

normalized_step(dp1, generate, attempt_controller, problem_definition_store, problem_definition,  at(attempt_controller,  definition_stage),  'problem_definition:defined').
normalized_step(dp2, generate, attempt_controller, method_selector,          attempt,              at(problem_definition,  selection_stage),   'attempt:selected').
normalized_step(dp3, generate, attempt_controller, verdict_scorer,           verdict,              at(attempt,             evaluation_stage),  'verdict:evaluated').
normalized_step(dp4, detect,   attempt_controller, failure_classifier,       failure_mode,         at(verdict,             classification_stage), 'failure_mode:detected').
normalized_step(dp5, modify,   attempt_controller, problem_definition_store, problem_definition,   at(failure_mode,        revision_stage),    'problem_definition:revised').
normalized_step(dp5s, send,    attempt_controller, problem_definition_store, problem_definition, at(revision_gate,      handover_stage),    'problem_definition:proposed').
normalized_step(dp5r, receive, revision_gate,      revision_inbox,           problem_definition, at(attempt_controller, handover_stage),    'problem_definition:received').
normalized_step(dp6, generate, revision_gate,      verifier,                 verification_result,  at(problem_definition,  verification_stage), 'verification_result:verified').
normalized_step(dp7, approve,  revision_gate,      adoption_gate,            problem_definition,   at(verification_result, adoption_stage),    'problem_definition:adopted').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

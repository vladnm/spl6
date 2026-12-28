% test_capstone.pl — Phase XX (C4): the discovery methods on the engine's self-models
%
% Locks every method's result on every self-model (null results included). The three
% discoveries (judged real by the reviewer, 2026-11-07) were FIXED the same day; the
% tests now lock the fixed state, with the defect values in comments:
%   K1  the commit was gated by the test step's ORDER, not its RESULT. Fix: the
%       guardrail gate em5g approves the amendment FROM test_result before the commit
%       (scripts/commit_gate.sh is the mechanism it stands for)
%   K2  the discovery loop approved its own problem definitions. Fix: the controller
%       proposes; src/revision_gate.pl re-derives and admits or refuses
%   K3  the discovery loop's actor had no agent class. Fix: data/agent_classes.pl
% And two results that are NOT discoveries (already recorded), locked as such: the
% engine_maintenance not-held approval is the documented S = 2 residual; the repair's
% L2 breaks (Finding 10) all sit on gap-invisible disorders of the self-models.
% Standalone:
%   swipl -q -g "consult('tests/test_capstone'),(run_capstone_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_capstone, [run_capstone_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(capstone)).
:- use_module(sempl(custody_query), [why_not/4]).
:- use_module(sempl(outcome_symmetry), [registry_outcomes/2]).
:- use_module(sempl(l3_signature), [l3_signature/2]).
:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(emergence_watch), [natural_log/1, watch_report/2]).
:- use_module(sempl(attempt_controller), []).

run_capstone_tests :- run_tests(capstone).

ids(As, Is) :- findall(I, member(action(I, _, _, _, _, _, _), As), Is).

:- begin_tests(capstone).

test(c1_custody_is_locked_on_both_views) :-
    c1_custody(engine_maintenance, c1(raw(R), normalised(N), copy(C))),
    length(R, 3),
    % before K1: gap(orphan, test_result, em5) — nothing read the test result
    N == [gap(dead_end, review_decision, em3), gap(dead_end, spec_gap, em1), gap(dead_end, test_result, em5)],
    C == [gap(informational_copy, proposed_amendment, em6, em7)],
    findall(D-NR-NN, ( self_model(D), c1_custody(D, c1(raw(R1), normalised(N1), _)),
                       length(R1, NR), length(N1, NN) ), Counts),
    Counts == [engine_execution-7-1, engine_maintenance-3-3, engine_source-15-11, discovery_process-4-2].

test(c2_gates_and_nearest_relatives) :-
    % nearest was general_ledger_posting (0.236) before K1's gate step
    c2_analogy(engine_maintenance, c2(approvals(G1), nearest([_-bank_reconciliation | _]))),
    G1 == [gate(em4, reviewer, proposed_amendment, prepared_by(none), not_held),
           gate(em5g, registry_hygiene, proposed_amendment, prepared_by(none), not_held)],
    c2_analogy(discovery_process, c2(approvals(G2), _)),
    % before K2: gate(dp7, attempt_controller, ..., prepared_by(attempt_controller), held)
    G2 == [gate(dp7, revision_gate, problem_definition, prepared_by(attempt_controller), held)],
    c2_analogy(engine_execution, c2(approvals([]), _)),
    c2_analogy(engine_source, c2(approvals([]), _)).

test(c3_every_self_model_is_happy_path) :-
    findall(D-S-P, ( self_model(D), c3_outcomes(D, c3(fs(_, S, _), coverage(0, P), unhandled(S))) ), Rs),
    % 34 and 33 before K1 and K2 added steps
    Rs == [engine_execution-66-66, engine_maintenance-37-37, engine_source-80-80, discovery_process-44-44].

test(c4_l3_coordinates_against_the_corpus) :-
    corpus_l3_mean(l3(fundamental(1), actor(0.741), counterpart(0.52), typed(1))),
    findall(D-A-C, ( self_model(D), c4_l3(D, l3(fundamental(1), actor(A), counterpart(C), typed(1))) ), Rs),
    % before K3: engine_maintenance 1-0.143, discovery_process 0-0
    Rs == [engine_execution-1-0.231, engine_maintenance-1-0.125, engine_source-1-0.75, discovery_process-1-0.333].

test(c5_declarative_core) :-
    c5_declarative(engine_execution, c5(models(exact(35)), open(12, 78), breaks(0, []))),
    % before K1/K2: engine_maintenance open(0, 21); discovery_process open(0, 21), 5 breaks
    c5_declarative(engine_maintenance, c5(models(exact(1)), open(0, 28), breaks(0, []))),
    c5_declarative(discovery_process, c5(models(exact(1)), open(0, 36),
                   breaks(8, [creation_before_use-1, object_sequence-2, step_precedes-5]))),
    c5_declarative(engine_source, c5(_, open(72, 120), breaks(26, [object_sequence-26]))).

% --- K1 ---------------------------------------------------------------------------

test(k1_the_commit_now_needs_the_tests_to_pass) :-
    % the gate reads the test result (no longer an orphan)
    normalised_actions(engine_maintenance, N),
    memberchk(action(em5g, approve, registry_hygiene, guardrail_gate, proposed_amendment, test_result, _), N),
    % the commit is blocked until the GATE has run, not merely the test step
    why_not(domain(engine_maintenance), [em1, em2, em3, em4, em5], em6, blocked(Bs)),
    memberchk(blocker(_, _, supplier([em5g]), rule(step_precedes)), Bs),
    why_not(domain(engine_maintenance), [em1, em2, em3, em4, em5, em5g], em6, ready),
    % the mechanism the gate stands for exists
    exists_file('scripts/commit_gate.sh'),
    % and the model still repairs to its documented residual only (two bridges)
    once(process_actions(engine_maintenance, A)), once(repair_process(A, R)),
    length(A, 8), length(R, 10).

% --- K2 ---------------------------------------------------------------------------

test(k2_a_revision_is_admitted_by_the_independent_gate) :-
    % the controller's refine goes through the gate (it no longer revises directly)
    findall(B, clause(attempt_controller:refine_problem_definition(_, _, _, _, _), B), Bodies),
    once(( member(Body, Bodies), sub_term(G, Body), strip_module(G, _, admit_revision(_, _, _, _, _)) )),
    % the gate refuses a revision the method does not produce, and admits one it does
    problem_definition:reset_problem_definitions, revision_gate:reset_revision_decisions,
    problem_definition:define_problem(k2_probe, explain_observation, k2_probe_verdict, [], []),
    revision_gate:admit_revision(k2_probe, 1, analogy, k2_probe_verdict,
                                 refused(not_what_the_method_produces(analogy, k2_probe_inference))),
    revision_gate:admit_revision(k2_probe, 1, analogy, k2_probe_inference,
                                 admitted(produced_by(analogy, k2_probe_inference))),
    revision_gate:revision_decision(k2_probe, 1, k2_probe_verdict, refused(_)),
    problem_definition:reset_problem_definitions, revision_gate:reset_revision_decisions.

% --- K3 ---------------------------------------------------------------------------

test(k3_the_discovery_loop_actors_are_classed) :-
    c4_l3(discovery_process, l3(_, actor(1), _, _)),
    agent_classes:agent_class(attempt_controller, system_component),
    agent_classes:agent_class(revision_gate, system_component).

% --- Not discoveries (already recorded) -------------------------------------------

test(the_not_held_approval_is_the_documented_residual) :-
    once(process_actions(engine_maintenance, A)), repair_process(A, R),
    length(A, 8), length(R, 10),   % 7 -> 9 before K1 added the gate step
    findall(P-O, ( member(action(I, P, _, _, O, _, _), R), \+ memberchk(action(I, _, _, _, _, _, _), A) ), Bs),
    forall(member(_-O, Bs), O == proposed_amendment).

%  Every seeded shuffle is either repaired to the ground-truth order or flagged by the
%  boundary instrument. Before K2 all three discovery_process shuffles were flagged;
%  the hand-over to the gate gives the repair gaps to work from, and seed 1 is now
%  within coverage and repaired exactly.
test(the_repair_l2_breaks_are_gap_invisible_disorders) :-
    forall(member(D, [discovery_process, engine_source]),
           ( once(process_actions(D, GT)), ids(GT, GI),
             forall(member(S, [1, 2, 3]),
                    ( set_random(seed(S)), random_permutation(GT, P),
                      (   boundary:boundary_reason(D, P, gap_invisible_disorder) -> true
                      ;   once(repair_process(P, R)), ids(R, GI) ) )) )),
    once(process_actions(discovery_process, G1)), ids(G1, I1),
    set_random(seed(1)), random_permutation(G1, P1), once(repair_process(P1, R1)), ids(R1, I1).

test(the_capstone_adds_no_watch_event) :-
    natural_log(E1), capstone_report(_), natural_log(E2), E1 == E2,
    watch_report(E2, Rep), memberchk(ind(stability_under_gate, holds(true, 9)), Rep).

test(the_report_is_deterministic) :-
    capstone_report(R1), capstone_report(R2), R1 == R2.

:- end_tests(capstone).

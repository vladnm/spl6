% test_discovery_process_research_model.pl — Phase V / P5-C (W5-J) regression suite
%
% Verifies the discovery-process self-model: it registers and repairs bridge-
% free on its own complete specification, and a seeded ablation of one of its
% own declared stage-orderings (dropping `classify_failure` -> `refine` as a
% declared precedence) is detected by the EXISTING D0/self-inspect machinery
% (`step_precedes_gap/4`) exactly as any other structural gap would be — not a
% bespoke mechanism built for this self-model. (docs/sempl_next_steps.md
% "Phase V", P5-C; ../AIFramework/5-Work5_Directions.md §15, §9 W5-J.)
%
% Wired into tests/run_tests.pl (per the Phase V claim-spec, unlike P5-A/P5-B's
% standalone harnesses — this self-model joins the corpus like engine_source).

:- module(test_discovery_process_research_model, [run_discovery_process_research_model_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry)).
:- use_module(sempl(self_inspect), [step_precedes_gap/4]).
:- use_module(library(lists)).
:- use_module(library(random)).
:- use_module(library(plunit)).

run_discovery_process_research_model_tests :- run_tests(discovery_process_research_model).

is_original(GT, action(Id, _, _, _, _, _, _)) :-
    memberchk(action(Id, _, _, _, _, _, _), GT).

action_ids(Actions, Ids) :-
    findall(Id, member(action(Id, _, _, _, _, _, _), Actions), Ids).

:- begin_tests(discovery_process_research_model).

test(model_is_registered) :-
    assertion(available_process(discovery_process)),
    once(process_actions(discovery_process, GT)),
    length(GT, N),
    assertion(N =:= 9).   % 7 before the Phase XX K2 fix (2026-11-07) added the hand-over to revision_gate

test(model_repairs_without_bridges_and_orders_correctly) :-
    once(process_actions(discovery_process, GT)),
    once(repair_process(GT, R)),
    exclude(is_original(GT), R, Bridges),
    assertion(Bridges == []),
    length(R, NR),
    assertion(NR =:= 9),   % 7 before K2
    action_ids(R, [dp1, dp2, dp3, dp4, dp5, dp5s, dp5r, dp6, dp7]).

% HONEST SCOPE (same documented limitation as engine_source's own test): the
% guaranteed, robust invariant is NO phantom bridges — full re-ordering of an
% arbitrary shuffle is bounded by the known F1 "gap-invisible disorder"
% limitation, not asserted here (measured: 40/40 bridge-free, 0/40 exact-order
% recovered — a genuinely different number than engine_source's own degree of
% recoverability, reported honestly rather than papered over).
test(shuffles_repair_without_phantom_bridges) :-
    once(process_actions(discovery_process, GT)),
    forall(between(1, 40, Seed),
           ( set_random(seed(Seed)),
             random_permutation(GT, Shuffled),
             once(repair_process(Shuffled, R)),
             exclude(is_original(GT), R, Bridges),
             assertion(Bridges == []) )).

% --- THE ACCEPTANCE BAR: ablating one of the loop's own declared stage- -----
% orderings is detected by the EXISTING D0/self-inspect structural-gap signal,
% not a bespoke check built for this self-model. ----------------------------
% dp4 (classify_failure, object=failure_mode) -> dp5 (refine, object=
% problem_definition, which RECURS across the loop's 3 touches) is exactly
% self_inspect's `adjacent_distinct_recurring` shape (adjacent steps on
% distinct objects, one of which recurs) — the SAME signal that fires for any
% other domain's undeclared-but-observable step ordering.

test(classify_failure_ordering_shows_no_gap_while_declared) :-
    \+ step_precedes_gap(discovery_process, dp4, dp5, _).

test(ablating_the_classify_failure_to_refine_edge_is_detected_and_restored) :-
    setup_call_cleanup(
        retract(process_model:process_step_precedes(discovery_process, dp4, dp5,
                                                      gate(classify_before_revise))),
        once(( step_precedes_gap(discovery_process, dp4, dp5, Evidence),
               Evidence = adjacent_recurring(discovery_process, problem_definition) )),
        assertz(process_model:process_step_precedes(discovery_process, dp4, dp5,
                                                      gate(classify_before_revise)))),
    % restored: the gap is gone again, exactly as before ablation.
    \+ step_precedes_gap(discovery_process, dp4, dp5, _).

% --- Non-mutation: the self-model asserts nothing live beyond its own ------
% declared facts (which the ablation test above transiently touches and
% restores, never leaving a net change).

test(model_declares_no_live_mutation_beyond_its_own_restored_facts) :-
    aggregate_all(count, process_model:process_step_precedes(discovery_process, _, _, _), Before),
    once(step_precedes_gap(discovery_process, dp4, dp5, _) ; true),
    aggregate_all(count, process_model:process_step_precedes(discovery_process, _, _, _), After),
    assertion(Before =:= After).

:- end_tests(discovery_process_research_model).

% test_metamorphic_verb_equivalence.pl
%
% Phase 6A item 2: metamorphic tests for ontology-verb equivalence.
%
% Goal: lock in behavior equivalence when swapping lifecycle-equivalent verbs.

:- use_module('../src/sempl_paths').
:- use_module(library(plunit)).
:- use_module(sempl(process_model), [
    build_knowledge_trace/2,
    verify_process_knowledge/2,
    lifecycle_stage/2
]).
:- use_module('./test_dropout_harness', [strategy_dropout_trial/6]).

:- begin_tests(metamorphic_verb_equivalence).

% ---------------------------------------------------------------------------
% Helpers
% ---------------------------------------------------------------------------

all_gaps(Actions, SortedGaps) :-
    build_knowledge_trace(Actions, Trace),
    findall(G,
            ( member(step_trace(_, _, _, gaps(Gaps)), Trace),
              member(G, Gaps)
            ),
            Raw),
    sort(Raw, SortedGaps).

replace_pattern([], _, _, []).
replace_pattern([action(Id, Old, A, T, O, Aux, R)|Rest], Old, New,
                [action(Id, New, A, T, O, Aux, R)|Out]) :-
    !,
    replace_pattern(Rest, Old, New, Out).
replace_pattern([X|Rest], Old, New, [X|Out]) :-
    replace_pattern(Rest, Old, New, Out).

base_creation_chain(Pat, Actions) :-
    Actions = [
        action(m1, Pat, producer, build_tool, artifact_x, at(input_set, stage_a), 'artifact_x:made'),
        action(m2, send, producer, bus, artifact_x, at(consumer, stage_b), 'artifact_x:sent'),
        action(m3, receive, consumer, inbox, artifact_x, at(producer, stage_c), 'artifact_x:received')
    ].

base_transform_chain(Pat, Actions) :-
    Actions = [
        action(t1, generate, builder, graph_builder, causal_graph, at(edge_set, graph_stage), 'causal_graph:generated'),
        action(t2, Pat, builder, edge_refiner, causal_graph, at(edge_set, graph_stage), 'causal_graph:refined')
    ].

% ---------------------------------------------------------------------------
% Lifecycle-level metamorphic invariants
% ---------------------------------------------------------------------------

test(lifecycle_equivalence_detect_generate) :-
    lifecycle_stage(detect, S1),
    lifecycle_stage(generate, S2),
    S1 == S2.

test(lifecycle_equivalence_sort_generate) :-
    lifecycle_stage(sort, S1),
    lifecycle_stage(generate, S2),
    S1 == S2.

test(lifecycle_equivalence_test_generate) :-
    lifecycle_stage(test, S1),
    lifecycle_stage(generate, S2),
    S1 == S2.

test(lifecycle_equivalence_integrate_generate) :-
    lifecycle_stage(integrate, S1),
    lifecycle_stage(generate, S2),
    S1 == S2.

test(lifecycle_equivalence_prune_modify) :-
    lifecycle_stage(prune, S1),
    lifecycle_stage(modify, S2),
    S1 == S2.

test(lifecycle_equivalence_resolve_modify) :-
    lifecycle_stage(resolve, S1),
    lifecycle_stage(modify, S2),
    S1 == S2.

% ---------------------------------------------------------------------------
% Knowledge-trace metamorphic invariants
% ---------------------------------------------------------------------------

test(knowledge_trace_detect_equivalent_to_generate) :-
    base_creation_chain(generate, A1),
    replace_pattern(A1, generate, detect, A2),
    all_gaps(A1, G1),
    all_gaps(A2, G2),
    G1 == G2,
    verify_process_knowledge(A1, R1),
    verify_process_knowledge(A2, R2),
    R1 == R2.

test(knowledge_trace_sort_equivalent_to_generate) :-
    base_creation_chain(generate, A1),
    replace_pattern(A1, generate, sort, A2),
    all_gaps(A1, G1),
    all_gaps(A2, G2),
    G1 == G2,
    verify_process_knowledge(A1, R1),
    verify_process_knowledge(A2, R2),
    R1 == R2.

test(knowledge_trace_prune_equivalent_to_modify) :-
    base_transform_chain(modify, A1),
    replace_pattern(A1, modify, prune, A2),
    all_gaps(A1, G1),
    all_gaps(A2, G2),
    G1 == G2,
    verify_process_knowledge(A1, R1),
    verify_process_knowledge(A2, R2),
    R1 == R2.

% ---------------------------------------------------------------------------
% Metric-level metamorphic invariants (dropout harness)
% ---------------------------------------------------------------------------

test(dropout_metrics_detect_equivalent_to_generate) :-
    base_creation_chain(generate, A1),
    replace_pattern(A1, generate, detect, A2),
    strategy_dropout_trial(A1, 1, uniform, 7, 7, trial_result(_, _, M1, _)),
    strategy_dropout_trial(A2, 1, uniform, 7, 7, trial_result(_, _, M2, _)),
    M1 == M2.

test(dropout_bridge_shape_prune_equivalent_to_modify) :-
    base_transform_chain(modify, A1),
    replace_pattern(A1, modify, prune, A2),
    strategy_dropout_trial(A1, 1, uniform, 11, 11,
        trial_result(_, _, metrics(_, precision(P1), _, _, bridges(B1)), D1)),
    strategy_dropout_trial(A2, 1, uniform, 11, 11,
        trial_result(_, _, metrics(_, precision(P2), _, _, bridges(B2)), D2)),
    D1 = diff_dropout(removed(R1), bridges(Br1), _, unfilled(U1)),
    D2 = diff_dropout(removed(R2), bridges(Br2), _, unfilled(U2)),
    P1 =:= P2,
    B1 =:= B2,
    R1 == R2,
    Br1 == Br2,
    U1 == U2.

:- end_tests(metamorphic_verb_equivalence).

run_metamorphic_verb_equivalence_tests :-
    run_tests(metamorphic_verb_equivalence).

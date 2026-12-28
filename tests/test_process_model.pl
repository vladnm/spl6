% test_process_model.pl
%
% Comprehensive unit tests for src/process_model.pl.
%
% Replaces the legacy file which used the old action/6 format and tested
% predicates that no longer exist in the current engine.
%
% Coverage targets (from analysis 2026-06-13):
%   same_traceable_object/2          — basic, colon-form, empty-base guard
%   extract_object_from_result/2     — colon splitting
%   comparable_transition_value/1    — valid/invalid values
%   delivery_pattern/1               — pattern classification
%   intake_pattern/1                 — pattern classification
%   lifecycle_stage/2                — creation/transformation/destruction
%   gap_resolved_by_future_action/3  — phantom-bridge suppression (core fix)
%   effective_object_sequence/3      — new predicate
%   effective_step_precedes/3        — 3-arity + 4-arity dispatch
%   build_object_sequence_edges/2    — cross-chain ordering from domain facts
%   build_aux_actor_edges/2          — AuxObject→Actor delivery edges
%   build_temporal_ordering_edges/2  — temporal constraint→graph edges
%   build_lifecycle_edges/2          — creation→usage lifecycle edges
%   build_compositional_ordering_edges/2 — hasPart→ordering edges
%   resolve_conflicting_edges/2      — bidirectional conflict resolution
%   priority_topo_sort_full/3        — priority sort preserves forward edges
%   score_topo_candidate/4           — AuxObject→Actor scores highest
%   repair_process/2                 — full convergence loop
%   verify_process_knowledge/2       — gap detection
%   build_knowledge_trace/2          — per-step trace
%   order_process/3                  — status forms

:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1, begin_tests/1, end_tests/1]).
:- use_module(sempl(process_model)).
:- use_module('../data/transition_signatures', [transition_signature/3]).
:- use_module('../data/object_ontology', [hasPart/2]).

% ---------------------------------------------------------------------------
% Helpers shared across tests
% ---------------------------------------------------------------------------

send_receive_pair(
    action(s1, send,    alice, system, document, bob,   'document:sent'),
    action(s2, receive, bob,   system, document, alice, 'document:received')).

create_send_receive(Actions) :-
    Actions = [
        action(c1, create,  alice, editor, document, '',    'document:created'),
        action(s1, send,    alice, system, document, bob,   'document:sent'),
        action(r1, receive, bob,   system, document, alice, 'document:received')
    ].

% ============================================================================
:- begin_tests(same_traceable_object).

test(identical_atoms_match) :-
    same_traceable_object(item, item).

test(colon_prefix_matches) :-
    same_traceable_object('item:sent', 'item:received').

test(plain_vs_colon_form_match) :-
    same_traceable_object(item, 'item:delivered').

test(different_objects_do_not_match) :-
    \+ same_traceable_object(item, document).

test(empty_atom_does_not_match_empty) :-
    \+ same_traceable_object('', '').

test(empty_does_not_match_real_object) :-
    \+ same_traceable_object('', item).

test(unspecified_does_not_match_unspecified) :-
    \+ same_traceable_object('unspecified', 'unspecified').

:- end_tests(same_traceable_object).

% ============================================================================
:- begin_tests(extract_object_from_result).

test(plain_atom_returns_itself) :-
    extract_object_from_result(document, document).

test(colon_form_returns_prefix) :-
    extract_object_from_result('document:approved', document).

:- end_tests(extract_object_from_result).

% ============================================================================
:- begin_tests(comparable_transition_value).

test(regular_atom_is_comparable) :-
    comparable_transition_value(document).

test(empty_atom_is_not_comparable) :-
    \+ comparable_transition_value('').

test(unspecified_is_not_comparable) :-
    \+ comparable_transition_value('unspecified').

test(colon_form_atom_is_comparable) :-
    comparable_transition_value('item:sent').

:- end_tests(comparable_transition_value).

% ============================================================================
:- begin_tests(pattern_classification).

test(send_is_delivery_pattern) :- delivery_pattern(send).
test(deliver_is_delivery_pattern) :- delivery_pattern(deliver).
test(transfer_is_delivery_pattern) :- delivery_pattern(transfer).
test(notify_is_delivery_pattern) :- delivery_pattern(notify).
test(receive_is_intake_pattern) :- intake_pattern(receive).
test(learn_is_intake_pattern) :- intake_pattern(learn).
test(pay_is_not_intake_pattern) :- \+ intake_pattern(pay).
test(send_is_not_intake_pattern) :- \+ intake_pattern(send).
test(generate_is_creation_stage) :- lifecycle_stage(generate, creation).
test(create_is_creation_stage) :- lifecycle_stage(create, creation).
test(compose_alias_normalized_to_creation) :- lifecycle_stage(compose, creation).
test(detect_is_creation_stage) :- lifecycle_stage(detect, creation).
test(sort_is_creation_stage) :- lifecycle_stage(sort, creation).
test(test_is_creation_stage) :- lifecycle_stage(test, creation).
test(integrate_is_creation_stage) :- lifecycle_stage(integrate, creation).
test(modify_is_transformation_stage) :- lifecycle_stage(modify, transformation).
test(prune_is_transformation_stage) :- lifecycle_stage(prune, transformation).
test(resolve_is_transformation_stage) :- lifecycle_stage(resolve, transformation).
test(delete_is_destruction_stage) :- lifecycle_stage(delete, destruction).

:- end_tests(pattern_classification).

% ============================================================================
:- begin_tests(gap_resolved_by_future_action).

test(access_gap_suppressed_when_future_delivery_exists) :-
    Actions = [
        action(a1, create,  alice, editor, doc, '',    'doc:created'),
        action(a2, review,  bob,   viewer, doc, '',    'doc:reviewed'),
        action(a3, send,    alice, system, doc, bob,   'doc:sent')
    ],
    Gap = access_gap(a2, bob, doc, held_by(alice), send),
    gap_resolved_by_future_action(Gap, a2, Actions).

test(access_gap_not_suppressed_when_no_future_delivery) :-
    Actions = [
        action(a1, create, alice, editor, doc, '', 'doc:created'),
        action(a2, review, bob,   viewer, doc, '', 'doc:reviewed')
    ],
    Gap = access_gap(a2, bob, doc, held_by(alice), send),
    \+ gap_resolved_by_future_action(Gap, a2, Actions).

test(existence_gap_suppressed_when_creation_exists_anywhere) :-
    Actions = [
        action(a1, review, bob,   viewer, doc, '', 'doc:reviewed'),
        action(a2, create, alice, editor, doc, '', 'doc:created')
    ],
    Gap = existence_gap(a1, doc, write, no_prior_creation_action),
    gap_resolved_by_future_action(Gap, a1, Actions).

test(existence_gap_not_suppressed_when_no_creation) :-
    Actions = [action(a1, review, bob, viewer, doc, '', 'doc:reviewed')],
    Gap = existence_gap(a1, doc, write, no_prior_creation_action),
    \+ gap_resolved_by_future_action(Gap, a1, Actions).

:- end_tests(gap_resolved_by_future_action).

% ============================================================================
:- begin_tests(effective_step_precedes).

:- dynamic process_model:process_step_precedes/3.
:- dynamic process_model:process_step_precedes/4.

test(three_arity_form_found) :-
    assert(process_model:process_step_precedes(tst, stepA, stepB)),
    effective_step_precedes(tst, stepA, stepB),
    retract(process_model:process_step_precedes(tst, stepA, stepB)).

test(four_arity_form_found) :-
    assert(process_model:process_step_precedes(tst, stepC, stepD, business_convention(x))),
    effective_step_precedes(tst, stepC, stepD),
    retract(process_model:process_step_precedes(tst, stepC, stepD, business_convention(x))).

:- end_tests(effective_step_precedes).

% ============================================================================
:- begin_tests(effective_object_sequence).

:- dynamic process_model:object_sequence/3.
:- dynamic process_model:object_sequence/4.

test(three_arity_found) :-
    assert(process_model:object_sequence(alpha_obj, before, beta_obj)),
    effective_object_sequence(alpha_obj, before, beta_obj),
    retract(process_model:object_sequence(alpha_obj, before, beta_obj)).

test(four_arity_found) :-
    assert(process_model:object_sequence(alpha_obj, before, gamma_obj,
                                         business_convention(test))),
    effective_object_sequence(alpha_obj, before, gamma_obj),
    retract(process_model:object_sequence(alpha_obj, before, gamma_obj,
                                          business_convention(test))).

test(wrong_direction_not_found) :-
    assert(process_model:object_sequence(alpha_obj, before, beta_obj)),
    \+ effective_object_sequence(beta_obj, before, alpha_obj),
    retract(process_model:object_sequence(alpha_obj, before, beta_obj)).

:- end_tests(effective_object_sequence).

% ============================================================================
:- begin_tests(build_object_sequence_edges).

test(produces_edge_when_fact_registered) :-
    assert(process_model:object_sequence(q_obj, before, o_obj, business_convention(x))),
    Actions = [
        action(a1, generate, alice, sys, q_obj, '', 'q_obj:generated'),
        action(a2, generate, alice, sys, o_obj, '', 'o_obj:generated')
    ],
    build_object_sequence_edges(Actions, Edges),
    member(edge(a1, a2, 0.97), Edges),
    retract(process_model:object_sequence(q_obj, before, o_obj, business_convention(x))).

test(no_edge_when_no_sequence_fact) :-
    Actions = [
        action(a1, generate, alice, sys, q_obj2, '', 'q_obj2:generated'),
        action(a2, generate, alice, sys, o_obj2, '', 'o_obj2:generated')
    ],
    build_object_sequence_edges(Actions, Edges),
    \+ member(edge(a1, a2, _), Edges).

test(weight_is_097) :-
    assert(process_model:object_sequence(p_obj, before, r_obj, business_convention(x))),
    Actions = [
        action(x1, generate, a, s, p_obj, '', 'p_obj:done'),
        action(x2, send,     a, s, r_obj, b, 'r_obj:sent')
    ],
    build_object_sequence_edges(Actions, Edges),
    member(edge(x1, x2, W), Edges),
    W =:= 0.97,
    retract(process_model:object_sequence(p_obj, before, r_obj, business_convention(x))).

:- end_tests(build_object_sequence_edges).

% ============================================================================
:- begin_tests(build_aux_actor_edges).

test(delivery_creates_aux_actor_edge) :-
    Actions = [
        action(a1, send,    alice, system, document, bob,   'document:sent'),
        action(a2, receive, bob,   system, document, alice, 'document:received')
    ],
    build_aux_actor_edges(Actions, Edges),
    member(edge(a1, a2, 0.93), Edges).

test(intake_does_not_create_reverse_edge) :-
    Actions = [
        action(a1, send,    alice, system, document, bob,   'document:sent'),
        action(a2, receive, bob,   system, document, alice, 'document:received')
    ],
    build_aux_actor_edges(Actions, Edges),
    \+ member(edge(a2, a1, _), Edges).

:- end_tests(build_aux_actor_edges).

% ============================================================================
:- begin_tests(build_temporal_ordering_edges).

test(approve_precedes_pay_on_same_object) :-
    Actions = [
        action(a1, approve, gateway, system, payment, store, 'payment:approved'),
        action(a2, pay,     customer, card,  payment, gateway, 'payment:paid')
    ],
    build_temporal_ordering_edges(Actions, Edges),
    member(edge(a1, a2, _), Edges).

test(send_precedes_receive_on_same_object) :-
    Actions = [
        action(a1, send,    alice, system, doc, bob,   'doc:sent'),
        action(a2, receive, bob,   system, doc, alice, 'doc:received')
    ],
    build_temporal_ordering_edges(Actions, Edges),
    member(edge(a1, a2, _), Edges).

test(no_temporal_edge_for_unrelated_pair) :-
    Actions = [
        action(a1, review,  alice, editor, report,    '',    'report:reviewed'),
        action(a2, receive, bob,   system, different_doc, alice, 'different_doc:received')
    ],
    build_temporal_ordering_edges(Actions, Edges),
    \+ member(edge(a1, a2, _), Edges).

:- end_tests(build_temporal_ordering_edges).

% ============================================================================
:- begin_tests(build_lifecycle_edges).

test(creation_precedes_usage_weight_1) :-
    Actions = [
        action(a1, generate, store, sys, item_quote, item, 'item_quote:generated'),
        action(a2, send,     store, sys, item_quote, customer, 'item_quote:sent')
    ],
    build_lifecycle_edges(Actions, Edges),
    member(edge(a1, a2, 1.0), Edges).

test(no_lifecycle_edge_without_creation) :-
    Actions = [
        action(a1, review, bob, viewer, document, '', 'document:reviewed'),
        action(a2, send,   bob, system, document, carol, 'document:sent')
    ],
    build_lifecycle_edges(Actions, Edges),
    \+ member(edge(a1, a2, 1.0), Edges).

:- end_tests(build_lifecycle_edges).

% ============================================================================
:- begin_tests(resolve_conflicting_edges).

test(higher_weight_direction_wins) :-
    resolve_conflicting_edges([edge(a,b,0.9), edge(b,a,0.5)], R),
    member(edge(a,b,0.9), R),
    \+ member(edge(b,a,_), R).

test(lower_weight_removed) :-
    resolve_conflicting_edges([edge(x,y,0.7), edge(y,x,0.95)], R),
    member(edge(y,x,0.95), R),
    \+ member(edge(x,y,_), R).

test(non_conflicting_both_retained) :-
    resolve_conflicting_edges([edge(a,b,0.9), edge(b,c,0.8)], R),
    member(edge(a,b,0.9), R),
    member(edge(b,c,0.8), R).

test(equal_weight_keeps_both_edges) :-
    % When weights are equal, resolve_conflicting_edges keeps both edges
    % (neither direction has a stronger semantic claim).
    resolve_conflicting_edges([edge(a,b,0.9), edge(b,a,0.9)], R),
    member(edge(a,b,0.9), R),
    member(edge(b,a,0.9), R).

:- end_tests(resolve_conflicting_edges).

% ============================================================================
:- begin_tests(priority_topo_sort_full).

test(two_actions_sorted_by_edge) :-
    Actions = [
        action(a2, receive, bob,   sys, doc, alice, 'doc:received'),
        action(a1, send,    alice, sys, doc, bob,   'doc:sent')
    ],
    priority_topo_sort_full(Actions, [edge(a1,a2,0.95)], Sorted),
    nth1(1, Sorted, a1),
    nth1(2, Sorted, a2).

test(all_actions_in_output) :-
    Actions = [
        action(a3, generate, alice, sys, obj3, '', 'obj3:done'),
        action(a1, generate, alice, sys, obj1, '', 'obj1:done'),
        action(a2, generate, alice, sys, obj2, '', 'obj2:done')
    ],
    priority_topo_sort_full(Actions, [], Sorted),
    length(Sorted, 3).

test(aux_object_actor_preferred_when_eligible) :-
    Actions = [
        action(a1, send,    alice, sys, doc, bob,   'doc:sent'),
        action(a2, receive, bob,   sys, doc, alice, 'doc:received'),
        action(a3, review,  carol, sys, doc, '',    'doc:reviewed')
    ],
    priority_topo_sort_full(Actions, [edge(a1,a2,0.95), edge(a1,a3,0.5)], Sorted),
    nth1(1, Sorted, a1),
    nth1(2, Sorted, a2).

:- end_tests(priority_topo_sort_full).

% ============================================================================
:- begin_tests(score_topo_candidate).

test(returns_zero_when_last_is_none) :-
    score_topo_candidate(any_id, none, [], Score),
    Score =:= 0.

test(aux_object_actor_match_scores_high) :-
    Actions = [
        action(last_id, send,    alice, sys, doc, bob,   'doc:sent'),
        action(cand_id, receive, bob,   sys, doc, alice, 'doc:received')
    ],
    score_topo_candidate(cand_id, last_id, Actions, Score),
    Score >= 10.

test(unrelated_candidate_scores_lower_than_aux_match) :-
    Actions = [
        action(last_id, send,    alice, sys, doc, bob,   'doc:sent'),
        action(good_id, receive, bob,   sys, doc, alice, 'doc:received'),
        action(bad_id,  review,  carol, sys, report,'',  'report:reviewed')
    ],
    score_topo_candidate(good_id, last_id, Actions, GoodScore),
    score_topo_candidate(bad_id,  last_id, Actions, BadScore),
    GoodScore > BadScore.

:- end_tests(score_topo_candidate).

% ============================================================================
:- begin_tests(order_process).

test(send_receive_ordered_correctly) :-
    send_receive_pair(Send, Receive),
    once(order_process([Receive, Send], Ordered, Status)),
    Status = success(_),
    % send must appear before receive regardless of any inferred prefix steps
    once(nth1(SendPos, Ordered, action(s1, send, _, _, _, _, _))),
    once(nth1(RecvPos, Ordered, action(s2, receive, _, _, _, _, _))),
    SendPos < RecvPos.

test(create_send_receive_ordered) :-
    create_send_receive(Actions),
    Reversed = [
        action(r1,receive,bob,system,document,alice,'document:received'),
        action(s1,send,alice,system,document,bob,'document:sent'),
        action(c1,create,alice,editor,document,'','document:created')
    ],
    once(order_process(Reversed, Ordered, Status)),
    Status = success(_),
    once(nth1(1, Ordered, action(c1, create, _, _, _, _, _))).

:- end_tests(order_process).

% ============================================================================
:- begin_tests(repair_process).

test(complete_process_unchanged) :-
    create_send_receive(Actions),
    repair_process(Actions, Repaired),
    length(Actions, L), length(Repaired, L).

test(reversed_complete_process_no_missing_steps) :-
    % A reversed complete process may get bridge actions inserted (ordering
    % still matters for gap_resolved_by_future_action) but the original steps
    % must all still be present in the output.
    create_send_receive(Ordered),
    reverse(Ordered, Reversed),
    repair_process(Reversed, Repaired),
    maplist(arg(1), Ordered, OrigIds),
    maplist(arg(1), Repaired, RepairedIds),
    forall(member(Id, OrigIds), member(Id, RepairedIds)).

test(missing_send_bridge_inserted) :-
    % access_gap: bob tries to review document alice created but never sent.
    % review is NOT an intake pattern — it requires actor to already hold doc.
    Actions = [
        action(a1, create, alice, editor, document, '', 'document:created'),
        action(a2, review, bob,   viewer, document, '', 'document:reviewed')
    ],
    repair_process(Actions, Repaired),
    length(Actions, OrigLen),
    length(Repaired, RepLen),
    RepLen > OrigLen.

test(missing_creation_bridge_inserted) :-
    Actions = [action(a1, review, bob, viewer, document, '', 'document:reviewed')],
    repair_process(Actions, Repaired),
    length(Repaired, L), L > 1.

test(idempotent_on_complete_process) :-
    create_send_receive(Actions),
    repair_process(Actions, Repaired1),
    repair_process(Repaired1, Repaired2),
    length(Repaired1, L1), length(Repaired2, L2), L1 =:= L2.

:- end_tests(repair_process).

% ============================================================================
:- begin_tests(verify_process_knowledge).

test(no_gaps_in_complete_process) :-
    create_send_receive(Actions),
    once(verify_process_knowledge(Actions, Gaps)),
    Gaps = [].

test(access_gap_detected) :-
    Actions = [
        action(a1, create, alice, editor, document, '',    'document:created'),
        action(a2, review, bob,   viewer, document, '',    'document:reviewed')
    ],
    once(verify_process_knowledge(Actions, Gaps)),
    member(access_gap(a2, bob, document, held_by(alice), _), Gaps).

test(existence_gap_detected) :-
    Actions = [action(a1, review, bob, viewer, report, '', 'report:reviewed')],
    once(verify_process_knowledge(Actions, Gaps)),
    member(existence_gap(a1, report, _, _), Gaps).

:- end_tests(verify_process_knowledge).

% ============================================================================
:- begin_tests(build_knowledge_trace).

test(trace_has_entry_per_step) :-
    create_send_receive(Actions),
    build_knowledge_trace(Actions, Trace),
    length(Actions, L), length(Trace, L).

test(trace_terms_are_step_trace) :-
    create_send_receive(Actions),
    build_knowledge_trace(Actions, Trace),
    forall(member(T, Trace), T = step_trace(_, pre(_), post(_), gaps(_))).

test(no_gaps_in_correctly_ordered_process) :-
    create_send_receive(Actions),
    build_knowledge_trace(Actions, Trace),
    forall(member(step_trace(_, _, _, gaps(Gaps)), Trace), Gaps = []).

test(gap_detected_for_missing_delivery) :-
    Actions = [
        action(a1, create, alice, editor, doc, '',    'doc:created'),
        action(a2, review, bob,   viewer, doc, '',    'doc:reviewed')
    ],
    build_knowledge_trace(Actions, Trace),
    findall(G, (member(step_trace(_,_,_,gaps(Gs)),Trace), member(G,Gs)), AllGaps),
    AllGaps \= [].

:- end_tests(build_knowledge_trace).

% ============================================================================
:- begin_tests(build_compositional_ordering_edges).

test(hasPart_generates_forward_edge) :-
    % purchase_request hasPart item_quote (from object_ontology)
    Actions = [
        action(a1, generate, store, sys, item_quote,       '',    'item_quote:generated'),
        action(a2, generate, cust,  sys, purchase_request, quote, 'purchase_request:generated')
    ],
    build_compositional_ordering_edges(Actions, Edges),
    member(edge(a1, a2, 0.88), Edges).

test(no_edge_without_hasPart) :-
    Actions = [
        action(a1, generate, store, sys, item_quote,    '', 'item_quote:generated'),
        action(a2, generate, store, sys, item_receipt,  item, 'item_receipt:generated')
    ],
    % item_receipt hasPart item_delivery (not item_quote)
    build_compositional_ordering_edges(Actions, Edges),
    \+ member(edge(a1, a2, _), Edges).

:- end_tests(build_compositional_ordering_edges).

% ============================================================================
run_all_process_model_tests :-
    forall(member(Suite, [
        same_traceable_object,
        extract_object_from_result,
        comparable_transition_value,
        pattern_classification,
        gap_resolved_by_future_action,
        effective_step_precedes,
        effective_object_sequence,
        build_object_sequence_edges,
        build_aux_actor_edges,
        build_temporal_ordering_edges,
        build_lifecycle_edges,
        resolve_conflicting_edges,
        priority_topo_sort_full,
        score_topo_candidate,
        order_process,
        repair_process,
        verify_process_knowledge,
        build_knowledge_trace,
        build_compositional_ordering_edges
    ]), run_tests(Suite)).

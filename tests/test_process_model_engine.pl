% Focused workflow-engine regressions for the current action/7 model.

:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module(sempl(process_model)).
:- use_module('../process_library/windows/windows.pl', []).
:- use_module('../process_library/rna_transport/rna_transport.pl', []).

:- begin_tests(process_model_engine).

test(detect_existence_gap_for_reviewed_document) :-
    Actions = [
        action(a1, review, bob, review_tool, document, '', 'document:reviewed')
    ],
    once(detect_object_existence_gaps(Actions, Gaps)),
    Gaps = [existence_gap(a1, document, write, no_prior_creation_action)].

test(detect_access_gap_when_other_actor_holds_document) :-
    Actions = [
        action(a1, create, alice, editor, document, '', 'document:created'),
        action(a2, review, bob, review_tool, document, '', 'document:reviewed')
    ],
    once(detect_object_access_gaps(Actions, Gaps)),
    Gaps = [access_gap(a2, bob, document, held_by(alice), send)].

test(verify_process_knowledge_reports_access_gap) :-
    Actions = [
        action(a1, create, alice, editor, document, '', 'document:created'),
        action(a2, review, bob, review_tool, document, '', 'document:reviewed')
    ],
    once(verify_process_knowledge(Actions, Gaps)),
    Gaps = [access_gap(a2, bob, document, held_by(alice), send)].

test(order_process_uses_transition_signature_when_no_causal_link_exists) :-
    Actions = [
        action(r2, receive, gateway, system, payment, store, 'payment:received'),
        action(r1, request, store, system, payment, gateway, 'payment:requested')
    ],
    once(order_process(Actions, Ordered, Status)),
    Status = success(_),
    once(nth1(RequestPos, Ordered,
              action(r1, request, store, system, payment, gateway, 'payment:requested'))),
    once(nth1(ReceivePos, Ordered,
              action(r2, receive, gateway, system, payment, store, 'payment:received'))),
    RequestPos < ReceivePos.

test(order_process_uses_generate_offer_transition_signature_without_causal_link) :-
    Actions = [
        action(a2, offer, issuer, system, token, customer, 'token:offered'),
        action(a1, generate, issuer, system, token, source, 'token:generated')
    ],
    once(order_process(Actions, Ordered, Status)),
    Status = success(_),
    once(nth1(GeneratePos, Ordered,
              action(a1, generate, issuer, system, token, source, 'token:generated'))),
    once(nth1(OfferPos, Ordered,
              action(a2, offer, issuer, system, token, customer, 'token:offered'))),
    GeneratePos < OfferPos.

test(repair_process_once_inserts_send_bridge_for_access_gap) :-
    Actions = [
        action(a1, create, alice, editor, document, '', 'document:created'),
        action(a2, review, bob, review_tool, document, '', 'document:reviewed')
    ],
    once(repair_process_once(Actions, Repaired, Count)),
    Count = 1,
    Repaired = [
        action(a1, create, alice, editor, document, '', 'document:created'),
        action(bridge_a2_0, send, alice, system, document, bob, 'document:send'),
        action(a2, review, bob, review_tool, document, '', 'document:reviewed')
    ].

test(repair_process_once_inserts_creation_bridge_for_existence_gap) :-
    Actions = [
        action(a1, review, bob, review_tool, document, '', 'document:reviewed')
    ],
    once(repair_process_once(Actions, Repaired, Count)),
    Count = 1,
    Repaired = [
        action(create_a1_0, write, external_agent, system, document, '', 'document:write'),
        action(a1, review, bob, review_tool, document, '', 'document:reviewed')
    ].

test(agent_memory_trace_uses_process_context_over_object_keywords) :-
    Actions = [
        action(a1, create, store, sales_system, item_quote, store, 'item_quote:created'),
        action(a2, send, store, sales_system, item_quote, customer, 'item_quote:sent'),
        action(a3, create, warehouse, stock_system, item, warehouse, 'item:created'),
        action(a4, deliver, warehouse, courier, item, customer, 'item:delivered')
    ],
    once(build_agent_memory_trace(Actions, Trace)),
    Trace = [
        agent_memory_step(a1, _, context(informational, _, _), _, _, _),
        agent_memory_step(a2, _, context(informational, _, _), _, _, _),
        agent_memory_step(a3, _, context(physical, _, _), _, _, _),
        agent_memory_step(a4, _, context(physical, _, _), _, _, _)
        | _
    ].

test(agent_memory_trace_uses_process_library_context_for_ambiguous_material_steps) :-
    Actions = [
        action(a1, create, retail_store, sales_system, item, retail_store, 'item:created'),
        action(a2, send, retail_store, sales_system, item, customer, 'item:sent'),
        action(a3, receive, customer, customer, item, retail_store, 'item:received')
    ],
    once(build_agent_memory_trace(Actions, Trace)),
    Trace = [
        agent_memory_step(a1, _, context(physical, _, _), _, _, _),
        agent_memory_step(a2, _, context(physical, _, _), _, _, _),
        agent_memory_step(a3, _, context(physical, _, _), _, _, _)
    ].

test(agent_memory_trace_prefers_declared_context_over_strong_patterns_in_windows_research) :-
    process_library_windows:normalized_actions(Actions),
    once(build_agent_memory_trace(Actions, Trace)),
    once(member(agent_memory_step(wrn5, _, context(physical, _, _), _, _, _), Trace)),
    once(member(agent_memory_step(wrn6, _, context(physical, _, _), _, _, _), Trace)),
    once(member(agent_memory_step(wrn37, _, context(informational, _, _), _, _, _), Trace)).

test(agent_memory_trace_preserves_declared_physical_context_in_rna_transport_research) :-
    process_library_rna_transport:normalized_actions(Actions),
    once(build_agent_memory_trace(Actions, Trace)),
    once(member(agent_memory_step(rn33, _, context(physical, _, _), _, _, _), Trace)),
    once(member(agent_memory_step(rn37, _, context(physical, _, _), _, _, _), Trace)),
    once(member(agent_memory_step(rn53, _, context(physical, _, _), _, _, _), Trace)).

:- end_tests(process_model_engine).

run_process_model_engine_tests :-
    run_tests(process_model_engine).
:- module(process_library_windows, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    has_part/3,
    process_step/7,
    normalized_step/7,
    normalized_actions/1,
    known_gap/2,
    research_track/2,
    next_modeling_step/2,
    compare_to_legacy_windows_benchmark/1,
    run_windows_research_analysis/0,
    run_windows_research_session/0
]).
:- use_module('../../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

% Research library version of the Windows Anytime Upgrade process.
% This file is intended to be the evolving source-of-truth model for iterative
% refinement work.  It is richer than the legacy demo benchmark in examples/.

process_metadata(domain, windows).
process_metadata(session, windows_research).
process_metadata(title, 'Windows Anytime Upgrade research model').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model a realistic retail software distribution and upgrade workflow with inventory, supply, payment control, and accounting traceability.').

% Ontology entities
process_entity(customer, individual_person).
process_entity(external_agent, unspecified_agent).
process_entity(retail_store, organization).
process_entity(microsoft, organization).
process_entity(distribution_center, organization).
process_entity(warehouse, organization).
process_entity(accounting_system, system_component).
process_entity(payment_gateway, system_component).
process_entity(inventory_system, system_component).
process_entity(licensing_system, system_component).
process_entity(sales_system, system_component).
process_entity(store_clerk, individual_person).
process_entity(customer_computer, system_component).
process_entity(product_key, artifact).
process_entity(payment_credentials, artifact).
process_entity(payment_authorization, artifact).
process_entity(payment_record, artifact).
process_entity(dvd_stock, artifact).
process_entity(license_purchase, artifact).
process_entity(reorder_request, artifact).
process_entity(shipment, artifact).
process_entity(vista_dvd, artifact).
process_entity(vista_bundle, artifact).
process_entity(home_premium_license, artifact).
process_entity(ultimate_license, artifact).
process_entity(receipt, artifact).
process_entity(upgrade_order, artifact).
process_entity(supply_alert, artifact).
process_entity(revenue_entry, artifact).
process_entity(stock_threshold, artifact).
process_entity(store_inventory_snapshot, artifact).
% Work 7 B2 (2026-11-11): entities used in the step slots with no declared class
process_entity(system, system_component).

process_entity_context(product_key, mixed).
process_entity_context(payment_credentials, informational).
process_entity_context(payment_authorization, informational).
process_entity_context(payment_record, informational).
process_entity_context(dvd_stock, mixed).
process_entity_context(license_purchase, informational).
process_entity_context(reorder_request, informational).
process_entity_context(shipment, physical).
process_entity_context(vista_dvd, physical).
process_entity_context(vista_bundle, mixed).
process_entity_context(home_premium_license, informational).
process_entity_context(ultimate_license, informational).
process_entity_context(receipt, informational).
process_entity_context(upgrade_order, informational).
process_entity_context(supply_alert, informational).
process_entity_context(revenue_entry, informational).
process_entity_context(stock_threshold, informational).
process_entity_context(store_inventory_snapshot, informational).

% Structural ontology
has_part(vista_bundle, vista_dvd, home_premium_license).
has_part(vista_bundle, vista_dvd, ultimate_license).

% Process steps: more realistic than the legacy benchmark, covering warehouse,
% supply, stock control, payment authorization, and accounting closure.
process_step(wr1, monitor, inventory_system, inventory_system, dvd_stock, warehouse, 'stock:monitored').
process_step(wr2, compare, inventory_system, inventory_system, dvd_stock, stock_threshold, 'stock:below_threshold').
process_step(wr3, generate, inventory_system, inventory_system, supply_alert, warehouse, 'alert:generated').
process_step(wr4, request, warehouse, inventory_system, reorder_request, distribution_center, 'reorder:requested').
process_step(wr5, send, distribution_center, shipment, vista_dvd, warehouse, 'dvd:sent').
process_step(wr6, receive, warehouse, warehouse, vista_dvd, distribution_center, 'dvd:received').
process_step(wr7, store, warehouse, warehouse, dvd_stock, warehouse, 'stock:stored').
process_step(wr8, generate, microsoft, licensing_system, vista_bundle, retail_store, 'bundle:defined').
process_step(wr9, transfer, microsoft, shipment, vista_dvd, retail_store, 'dvd:transferred').
process_step(wr10, receive, retail_store, retail_store, vista_dvd, microsoft, 'dvd:received').
process_step(wr11, inspect, retail_store, inventory_system, store_inventory_snapshot, vista_dvd, 'inventory:verified').
process_step(wr12, offer, retail_store, retail_store, upgrade_order, customer, 'order:offered').  % Work 7 B2 T3: tool was store_clerk
process_step(wr13, learn, customer, customer, upgrade_order, retail_store, 'order:learned').  % Work 7 B2 T3: tool was store_clerk
process_step(wr14, select, customer, customer, home_premium_license, vista_bundle, 'license:selected').
process_step(wr15, authenticate, payment_gateway, payment_gateway, customer, retail_store, 'customer:authenticated').
process_step(wr16, authorize, payment_gateway, payment_gateway, payment_authorization, customer, 'payment:authorized').
process_step(wr17, pay, customer, payment_gateway, home_premium_license, retail_store, 'license:paid').
process_step(wr18, record, accounting_system, accounting_system, payment_record, payment_authorization, 'payment:recorded').
process_step(wr19, record, accounting_system, accounting_system, revenue_entry, payment_record, 'revenue:recognized').
process_step(wr20, generate, microsoft, licensing_system, product_key, home_premium_license, 'key:generated').
process_step(wr21, deliver, retail_store, licensing_system, product_key, customer, 'key:delivered').
process_step(wr22, activate, customer, product_key, home_premium_license, customer_computer, 'license:activated').
process_step(wr23, install, customer, vista_dvd, home_premium_license, customer_computer, 'license:installed').
process_step(wr24, review, accounting_system, accounting_system, payment_record, retail_store, 'payment:reviewed').

known_gap(pattern_inventory_control, 'Need richer generic patterns around monitor/compare/store/inspect/request to express stock supervision consistently across domains.').
known_gap(workflow_finance_control, 'Payment flow should distinguish authentication, authorization, settlement, reconciliation, and accounting review states more explicitly.').
known_gap(supply_loop_control, 'Reorder loops need threshold semantics and repeatable control logic instead of a single linear replenishment branch.').

research_track(patterns, 'Drive the generic pattern registry toward roughly 200 canonical patterns with broad synonym coverage and stronger subclasses.').
research_track(signatures, 'Refine transition signatures using diverse process families so slot-flow analysis becomes stable under synonym expansion.').
research_track(engine_math, 'Once enough process evidence exists, restate the workflow engine on a stronger mathematical basis.').

next_modeling_step(1, 'Map the realistic Windows research steps to canonical patterns already present in data/patterns.pl and list the missing pattern classes.').
next_modeling_step(2, 'Add warehouse and supply semantics to transition_signatures.pl so replenishment edges are not treated as isolated cases.').
next_modeling_step(3, 'Model payment and accounting control as workflow-gated states that can block downstream license activation.').
next_modeling_step(4, 'Create a dedicated session run for the research Windows model once the new steps are normalized to the current engine vocabulary.').

% ============================================================================
% EXECUTABLE NORMALIZATION
% ============================================================================

% The raw process_step/7 facts preserve the richer research intent.  The
% normalized_step/7 sequence is the executable counterpart aligned with the
% engine's current action semantics so the workflow can run through repair,
% ordering, visualization, and comparison.

normalized_step(wrn1,  transfer,     external_agent,    system,            vista_dvd,            distribution_center, 'dvd:transferred').
normalized_step(wrn2,  receive,      distribution_center, distribution_center, vista_dvd,         external_agent,      'dvd:received').
normalized_step(wrn3,  send,         distribution_center, shipment,         vista_dvd,            warehouse,           'dvd:sent').
normalized_step(wrn4,  receive,      warehouse,         warehouse,         vista_dvd,            distribution_center, 'dvd:received').
normalized_step(wrn5,  monitor,      warehouse,         inventory_system,  vista_dvd,            warehouse,           'stock:monitored').
normalized_step(wrn6,  compare,      warehouse,         inventory_system,  vista_dvd,            stock_threshold,     'stock:below_threshold').
normalized_step(wrn7,  generate,     inventory_system,  inventory_system,  supply_alert,         warehouse,           'alert:generated').
normalized_step(wrn8,  generate,     warehouse,         inventory_system,  reorder_request,      distribution_center, 'reorder_request:generated').
normalized_step(wrn9,  send,         warehouse,         inventory_system,  reorder_request,      distribution_center, 'reorder_request:sent').
normalized_step(wrn10, receive,      distribution_center, distribution_center, reorder_request,   warehouse,           'reorder_request:received').
normalized_step(wrn11, send,         distribution_center, shipment,         vista_dvd,            retail_store,        'dvd:sent').
normalized_step(wrn12, receive,      retail_store,      retail_store,      vista_dvd,            distribution_center, 'dvd:received').
normalized_step(wrn13, generate,     retail_store,      inventory_system,  store_inventory_snapshot, vista_dvd,        'inventory_snapshot:generated').
normalized_step(wrn14, review,       retail_store,      inventory_system,  store_inventory_snapshot, vista_dvd,        'inventory:reviewed').
normalized_step(wrn15, generate,     retail_store,      licensing_system,  home_premium_license, vista_dvd,           'license:generated').
normalized_step(wrn16, offer,        retail_store,      retail_store,       home_premium_license, customer,            'license:offered').  % Work 7 B2 T3: tool was store_clerk
normalized_step(wrn17, learn,        customer,          customer,       home_premium_license, retail_store,        'license:learned').  % Work 7 B2 T3: tool was store_clerk
normalized_step(wrn18, select,       customer,          customer,          home_premium_license, retail_store,        'license:selected').
normalized_step(wrn19, send,         retail_store,      sales_system,      home_premium_license, payment_gateway,     'license:sent_for_approval').
normalized_step(wrn20, receive,      payment_gateway,   payment_gateway,   home_premium_license, retail_store,        'license:received_for_approval').
normalized_step(wrn21, generate,     customer,          customer,          payment_credentials,  customer,            'credentials:generated').
normalized_step(wrn22, send,         customer,          customer,          payment_credentials,  payment_gateway,     'credentials:sent').
normalized_step(wrn23, authenticate, payment_gateway,   payment_gateway,   payment_credentials,  customer,            'credentials:authenticated').
normalized_step(wrn24, approve,      payment_gateway,   payment_gateway,   home_premium_license, retail_store,        'payment_authorization:approved').
normalized_step(wrn25, pay,          customer,          credit_card,       home_premium_license, retail_store,        'license:paid').
normalized_step(wrn26, send,         payment_gateway,   payment_gateway,   payment_authorization, accounting_system,   'payment_authorization:sent').
normalized_step(wrn27, receive,      accounting_system, accounting_system, payment_authorization, payment_gateway,     'payment_authorization:received').
normalized_step(wrn28, generate,     accounting_system, accounting_system, payment_record,       payment_authorization,'payment_record:generated').
normalized_step(wrn29, review,       accounting_system, accounting_system, payment_record,       retail_store,        'payment:reviewed').
normalized_step(wrn30, generate,     accounting_system, accounting_system, revenue_entry,        payment_record,      'revenue_entry:generated').
normalized_step(wrn31, generate,     microsoft,         licensing_system,  product_key,          home_premium_license,'key:generated').
normalized_step(wrn32, send,         microsoft,         licensing_system,  product_key,          retail_store,        'key:sent').
normalized_step(wrn33, receive,      retail_store,      retail_store,      product_key,          microsoft,           'key:received').
normalized_step(wrn34, deliver,      retail_store,      licensing_system,  product_key,          customer,            'key:delivered').
normalized_step(wrn35, receive,      customer,          customer,          product_key,          retail_store,        'key:received').
normalized_step(wrn36, activate,     customer,          product_key,       home_premium_license, customer_computer,   'license:activated').
normalized_step(wrn37, install,      customer,          vista_dvd,         home_premium_license, customer_computer,   'license:installed').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

legacy_benchmark_delta_count(5).

compare_to_legacy_windows_benchmark(comparison(OriginalCount, RepairedCount, AddedCount, LegacyAddedCount, Improvement)) :-
    normalized_actions(Actions),
    repair_process(Actions, Repaired),
    length(Actions, OriginalCount),
    length(Repaired, RepairedCount),
    AddedCount is RepairedCount - OriginalCount,
    legacy_benchmark_delta_count(LegacyAddedCount),
    Improvement is LegacyAddedCount - AddedCount.

run_windows_research_analysis :-
    normalized_actions(Actions),
    repair_process(Actions, Repaired),
    compare_to_legacy_windows_benchmark(Comparison),
    writeln('Windows research model — normalized executable sequence'),
    print_numbered_process(Actions, 1),
    nl,
    writeln('Windows research model — repaired sequence'),
    print_numbered_process(Repaired, 1),
    nl,
    format('Benchmark comparison: ~w~n', [Comparison]).

run_windows_research_session :-
    session_open(windows_research, Session),
    normalized_actions(InputActions),
    repair_process(InputActions, CorrectedActions),
    findall(A, member(action(_, _, A, _, _, _, _), CorrectedActions), RawActors),
    sort(RawActors, Actors),
    findall(O, member(action(_, _, _, _, O, _, _), CorrectedActions), RawObjects),
    sort(RawObjects, Objects),
    session_log(Session, actors, Actors),
    session_log(Session, objects, Objects),
    findall(entity(E, Class), process_entity(E, Class), Ontology),
    session_log(Session, ontology_entities, Ontology),
    session_log(Session, actions('WINDOWS RESEARCH INPUT'), InputActions),
    session_log(Session, actions('WINDOWS RESEARCH CORRECTED'), CorrectedActions),
    findall(action(Id, Pat, Act, Tool, Obj, Aux, Res),
            ( member(action(Id, Pat, Act, Tool, Obj, Aux, Res), CorrectedActions),
              \+ member(action(Id, Pat, Act, Tool, Obj, Aux, Res), InputActions)
            ),
            DeltaActions),
    session_log(Session, actions('WINDOWS RESEARCH DELTA'), DeltaActions),
    compare_to_legacy_windows_benchmark(Comparison),
    session_log(Session, note, Comparison),
    length(InputActions, OriginalCount),
    length(CorrectedActions, CorrectedCount),
    AddedCount is CorrectedCount - OriginalCount,
    session_log(Session, repair_summary, summary(OriginalCount, CorrectedCount, AddedCount)),
    create_session_graph(Session, windows_research, InputActions, input),
    create_session_graph(Session, windows_research, CorrectedActions, corrected),
    ( DeltaActions \= [] ->
        create_session_graph(Session, windows_research, DeltaActions, delta)
    ;   session_log(Session, note, 'No inferred bridges were added for the normalized research process.')
    ),
    session_base_name(Session, BaseName),
    atomic_list_concat([BaseName, '-', slotflow], SlotflowStem),
    session_artifact_path(Session, SlotflowStem, dot, SlotflowDot),
    generate_slotflow_dot(windows_research, CorrectedActions, SlotflowDot),
    session_dot_to_png(Session, SlotflowDot, slotflow, _),
    session_close(Session).
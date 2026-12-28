:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module('../process_library/product_recall/product_recall.pl', []).
:- use_module(sempl(process_model), [repair_process/2, flatten_process_actions/2]).
:- consult('./test_helpers.pl').

:- begin_tests(product_recall_research_model).

test(normalized_product_recall_process_repairs_without_new_bridges) :-
    process_library_product_recall:normalized_actions(StructuredActions),
    flatten_process_actions(StructuredActions, FlatActions),
    repair_process(FlatActions, Repaired),
    length(FlatActions, Count),
    length(Repaired, Count).

test(product_recall_has_recall_decision_gate) :-
    process_library_product_recall:normalized_actions(Actions),
    once(member(exclusive_branch(recall_decision_gate, Arms), Actions)),
    findall(Label, member(arm(Label, _), Arms), Labels),
    sort(Labels, SortedLabels),
    SortedLabels = [approved, rejected].

test(product_recall_rejected_arm_includes_rejection_notice) :-
    process_library_product_recall:normalized_actions(Actions),
    once(find_action_in_structured(
        action(pr13r, generate, recall_coordinator, recall_management_system,
               rejection_notice, recall_decision, 'rejection_notice:generated'), Actions)).

test(product_recall_approved_arm_contains_approval_step) :-
    process_library_product_recall:normalized_actions(Actions),
    once(find_action_in_structured(
        action(pr12a, approve, recall_coordinator, recall_management_system,
               recall_decision, legal_team, 'recall_decision:approved'), Actions)).

test(product_recall_includes_regulatory_broadcast) :-
    process_library_product_recall:normalized_actions(Actions),
    once(member(action(pr14, generate, recall_coordinator, recall_management_system,
                       regulatory_notification, recall_notice, 'regulatory_notification:generated'), Actions)),
    once(member(action(pr15, send, recall_coordinator, recall_management_system,
                       regulatory_notification, regulatory_body, 'regulatory_notification:sent'), Actions)),
    once(member(action(pr16, receive, regulatory_body, recall_management_system,
                       regulatory_notification, recall_coordinator, 'regulatory_notification:received_by_regulator'), Actions)).

test(product_recall_includes_distributor_broadcast) :-
    process_library_product_recall:normalized_actions(Actions),
    once(member(action(pr20, generate, recall_coordinator, recall_management_system,
                       distributor_notice, recall_notice, 'distributor_notice:generated'), Actions)),
    once(member(action(pr21, send, recall_coordinator, recall_management_system,
                       distributor_notice, distributor, 'distributor_notice:sent'), Actions)),
    once(member(action(pr22, receive, distributor, recall_management_system,
                       distributor_notice, recall_coordinator, 'distributor_notice:received'), Actions)).

test(product_recall_includes_retailer_broadcast) :-
    process_library_product_recall:normalized_actions(Actions),
    once(member(action(pr23, generate, recall_coordinator, recall_management_system,
                       retailer_notice, recall_notice, 'retailer_notice:generated'), Actions)),
    once(member(action(pr24, send, recall_coordinator, recall_management_system,
                       retailer_notice, retailer, 'retailer_notice:sent'), Actions)),
    once(member(action(pr25, receive, retailer, recall_management_system,
                       retailer_notice, recall_coordinator, 'retailer_notice:received'), Actions)).

test(product_recall_includes_consumer_alert_broadcast) :-
    process_library_product_recall:normalized_actions(Actions),
    once(member(action(pr26, generate, public_communications_team, recall_management_system,
                       consumer_alert, recall_notice, 'consumer_alert:generated'), Actions)),
    once(member(action(pr27, send, public_communications_team, recall_management_system,
                       consumer_alert, consumer, 'consumer_alert:sent'), Actions)),
    once(member(action(pr28, receive, consumer, recall_management_system,
                       consumer_alert, public_communications_team, 'consumer_alert:received'), Actions)).

test(product_recall_includes_restoration_broadcast) :-
    process_library_product_recall:normalized_actions(Actions),
    once(member(action(pr42, generate, recall_coordinator, recall_management_system,
                       restoration_notice, recall_completion_report, 'restoration_notice:generated'), Actions)),
    once(member(action(pr43, send, recall_coordinator, recall_management_system,
                       restoration_notice, regulatory_body, 'restoration_notice:sent_to_regulator'), Actions)),
    once(member(action(pr45, send, recall_coordinator, recall_management_system,
                       restoration_notice, distributor, 'restoration_notice:sent_to_distributor'), Actions)),
    once(member(action(pr47, send, recall_coordinator, recall_management_system,
                       restoration_notice, retailer, 'restoration_notice:sent_to_retailer'), Actions)),
    once(member(action(pr49, send, public_communications_team, recall_management_system,
                       restoration_notice, consumer, 'restoration_notice:sent_to_consumer'), Actions)).

test(product_recall_ends_with_legal_report_review) :-
    process_library_product_recall:normalized_actions(Actions),
    once(member(action(pr54, review, legal_team, recall_management_system,
                       management_report, recall_completion_report, 'management_report:reviewed'), Actions)).

:- end_tests(product_recall_research_model).

run_product_recall_research_model_tests :-
    run_tests(product_recall_research_model).

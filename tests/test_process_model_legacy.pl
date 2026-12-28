% Unit Tests for Process Modeling System
% Run with: ?- run_tests.

:- use_module('../src/sempl_paths').
:- use_module(library(plunit)).
:- consult(sempl(process_model)).

:- begin_tests(process_model).

% =% Helper to generate test actions
generate_test_action(N, action(N, 3, actor, '', template, result)).
% TESTS FOR ACTION ORDERING
% ============================================================================

test(order_simple_process) :-
    Actions = [
        action(a2, 2, recipient, message, system, ''),
        action(a1, 1, sender, message, system, recipient)
    ],
    order_process(Actions, Ordered),
    Ordered = [action(a1, 1, _, _, _, _), action(a2, 2, _, _, _, _)].

test(order_create_approve_send) :-
    Actions = [
        action(a3, 1, manager, document, system, recipient),    % send
        action(a1, 3, author, '', template, document),         % create
        action(a2, 6, manager, document, policy, approved)     % approve
    ],
    order_process(Actions, Ordered),
    % Should be: create -> approve -> send
    Ordered = [
        action(a1, 3, _, _, _, _),  % create first
        action(a2, 6, _, _, _, _),  % approve second
        action(a3, 1, _, _, _, _)   % send third
    ].

% ============================================================================
% TESTS FOR CAUSAL RELATIONSHIPS
% ============================================================================

test(causal_link_exists) :-
    causal_link(1, 2, flow(result, actor), Prob),
    Prob > 0.

test(role_flow_check) :-
    Source = [sender, message, system, recipient],
    Target = [recipient, message, system, ''],
    check_role_flow(flow(result, actor), Source, Target).

test(calculate_edge_weight) :-
    A1 = action(1, 1, sender, message, system, recipient),
    A2 = action(2, 2, recipient, message, system, ''),
    calculate_edge_weight(A1, A2, Weight),
    Weight > 0.

% ============================================================================
% TESTS FOR MISSING ACTION DETECTION
% ============================================================================

test(detect_missing_between_create_approve) :-
    Process = [
        action(1, 3, author, '', template, document),      % create
        action(2, 6, manager, document, policy, approved)  % approve
    ],
    detect_missing_actions(Process, Missing),
    length(Missing, Len),
    Len > 0.

test(no_missing_actions_complete_chain) :-
    Process = [
        action(1, 3, author, '', template, document),         % create
        action(2, 8, reviewer, document, standards, valid),   % validate
        action(3, 6, manager, valid, policy, approved)        % approve
    ],
    detect_missing_actions(Process, Missing),
    length(Missing, 0).

% ============================================================================
% TESTS FOR ACTION INSERTION
% ============================================================================

test(insert_action_at_beginning) :-
    Process = [action(2, 6, manager, doc, policy, approved)],
    NewAction = action(1, 3, author, '', template, doc),
    insert_action(NewAction, Process, Updated),
    Updated = [action(1, 3, _, _, _, _), action(2, 6, _, _, _, _)].

test(insert_action_in_middle) :-
    Process = [
        action(1, 3, author, '', template, document),
        action(3, 6, manager, document, policy, approved)
    ],
    NewAction = action(2, 8, reviewer, document, standards, validated),
    insert_action(NewAction, Process, Updated),
    length(Updated, 3).

% ============================================================================
% TESTS FOR MISSING ROLE DETECTION
% ============================================================================

test(detect_missing_actor) :-
    Actions = [action(1, 3, '', '', template, document)],  % create without actor
    detect_missing_roles(Actions, Missing),
    member(missing_role(1, actor), Missing).

test(detect_missing_object) :-
    Actions = [action(1, 8, reviewer, '', standards, validated)],  % validate without object
    detect_missing_roles(Actions, Missing),
    member(missing_role(1, object), Missing).

test(no_missing_roles_complete_action) :-
    Actions = [action(1, 1, sender, message, system, recipient)],  % complete send action
    detect_missing_roles(Actions, Missing),
    \+ member(missing_role(1, _), Missing).

% ============================================================================
% TESTS FOR UTILITY FUNCTIONS
% ============================================================================

test(get_role_value_actor) :-
    Roles = [actor, object, aux_obj, result],
    get_role_value(actor, Roles, actor).

test(get_role_value_result) :-
    Roles = [actor, object, aux_obj, result],
    get_role_value(result, Roles, result).

test(adjacent_in_process) :-
    Process = [a, b, c, d],
    adjacent_in_process(Process, b, c).

test(path_weight_calculation) :-
    Graph = [edge(a1, a2, 0.8), edge(a2, a3, 0.9)],
    Path = [a1, a2, a3],
    path_weight(Path, Graph, Weight),
    Weight =:= 1.7.

% ============================================================================
% INTEGRATION TESTS
% ============================================================================

test(full_workflow_document_process) :-
    % Test complete workflow: unordered -> ordered -> validate
    UnorderedActions = [
        action(a3, 6, manager, doc, policy, approved),
        action(a1, 3, author, '', template, doc),
        action(a2, 8, reviewer, doc, standards, validated)
    ],
    order_process(UnorderedActions, Ordered),
    length(Ordered, 3),
    validate_process(Ordered).

test(missing_actions_and_insertion) :-
    % Test detecting missing actions and inserting them
    IncompleteProcess = [
        action(1, 3, author, '', template, document),
        action(2, 6, manager, document, policy, approved)
    ],
    detect_missing_actions(IncompleteProcess, Missing),
    length(Missing, MissingCount),
    MissingCount > 0,
    % Insert a validation action
    ValidationAction = action(new, 8, reviewer, document, standards, validated),
    insert_action(ValidationAction, IncompleteProcess, Updated),
    length(Updated, 3).

% ============================================================================
% PERFORMANCE TESTS
% ============================================================================

test(handle_large_action_set) :-
    % Test with larger set of actions (scalability)
    length(LargeSet, 10),
    maplist(generate_test_action, LargeSet, Actions),
    order_process(Actions, Ordered),
    length(Ordered, 10).

% Helper to generate test actions
generate_test_action(action(N, 3, actor, '', template, result)) :-
    gensym(action, N).

:- end_tests(process_model).

% Helper predicate to run all tests
run_process_model_tests :-
    run_tests(process_model).

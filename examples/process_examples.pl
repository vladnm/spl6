% Unified Process Modeling Examples with Correct Semantic Roles
% Load with: ?- consult('src/process_model.pl'), consult('examples/process_examples.pl').

:- consult('./examples_compat.pl').

% =============================================================================
% SEMANTIC ROLE DEFINITIONS
% =============================================================================
% action(Id, Pattern, Actor, Tool, Object, AuxObject, Result)
%
% Actor: Entity performing the action (WHO)
% Tool: Instrument/means used (HOW/WITH WHAT - can be actor themselves)
% Object: Primary entity being acted upon (WHAT)
% AuxObject: Secondary entity - recipient, source, location (TO/FROM/WHERE)
% Result: Outcome as "object:state" (e.g., "document:approved")
%
% CORRECT EXAMPLE:
% action(a1, send, alice, email_system, message, bob, 'message:sent')
% - Alice (Actor) sends message (Object) to Bob (AuxObject)
% - using email_system (Tool) -> result is message:sent

% =============================================================================
% EXAMPLE 1: DOCUMENT APPROVAL PROCESS
% =============================================================================

% example_unordered_actions(-Actions)
% Document approval process (unordered, with correct semantic roles)
% Usage: ?- example_unordered_actions(Actions).
example_unordered_actions([
    action(a5, receive, recipient, email, approved_document, sender, 'approved_document:received'),
    action(a2, review, reviewer, checklist, draft_document, '', 'draft_document:reviewed'),
    action(a3, modify, editor, text_editor, reviewed_document, section_3, 'reviewed_document:modified'),
    action(a4, approve, manager, approval_system, modified_document, '', 'modified_document:approved'),
    action(a1, create, author, word_processor, document, template, 'document:created')
]).

% test_document_approval
% Tests the document approval process ordering
% Usage: ?- test_document_approval.
test_document_approval :-
    writeln('=== DOCUMENT APPROVAL PROCESS ORDERING ==='),
    example_unordered_actions(Actions),
    writeln('Unordered actions:'),
    print_process(Actions),
    writeln('\nOrdering process...'),
    order_process(Actions, Ordered),
    writeln('\nOrdered process:'),
    print_process(Ordered),
    writeln('').

% =============================================================================
% EXAMPLE 2: MISSING SEMANTIC ROLES
% =============================================================================

% actions_missing_roles(-Actions)
% Actions with missing semantic roles for testing detection
% Usage: ?- actions_missing_roles(Actions).
actions_missing_roles([
    action(m1, modify, '', text_editor, policy, section_2, 'policy:modified'),  % Missing actor
    action(m2, send, sender, '', message, recipient, 'message:sent'),          % Missing tool
    action(m3, approve, manager, approval_system, '', '', ''),                 % Missing object and result
    action(m4, receive, '', email, document, sender, 'document:received')      % Missing actor
]).

% test_missing_roles
% Tests detection of missing semantic roles
% Usage: ?- test_missing_roles.
test_missing_roles :-
    writeln('=== MISSING SEMANTIC ROLE DETECTION ==='),
    actions_missing_roles(Actions),
    writeln('Actions with potential missing roles:'),
    print_process(Actions),
    detect_missing_roles(Actions, MissingRoles),
    writeln('\nDetected missing roles:'),
    maplist(print_missing_role, MissingRoles),
    writeln('').

% =============================================================================
% EXAMPLE 3: TOOL-BASED ACTIONS WITH CORRECT SEMANTIC ROLES
% =============================================================================

% tool_based_actions(-Actions)
% Different tool usage patterns demonstrating correct semantic roles
% Usage: ?- tool_based_actions(Actions).
tool_based_actions([
    % External tool: Alice sends message to Bob using email_system
    action(t1, send, alice, email_system, message, bob, 'message:sent'),

    % Self as tool (cognitive action): Alice thinks about problem (alice is both actor and tool)
    action(t2, think, alice, alice, problem, '', 'problem:analyzed'),

    % Body part as tool: Person moves object to table using hands
    action(t3, move, person, hands, object, table, 'object:moved'),

    % Complex tool chain: Compiler compiles source_code
    action(t4, compile, compiler, compiler, source_code, '', 'source_code:compiled'),
    action(t5, execute, runtime, runtime, compiled_code, '', 'compiled_code:executed')
]).

% test_tool_patterns
% Tests different tool usage patterns
% Usage: ?- test_tool_patterns.
test_tool_patterns :-
    writeln('=== TOOL-BASED ACTION PATTERNS ==='),
    tool_based_actions(Actions),
    writeln('Actions with different tool patterns:'),
    print_process(Actions),
    writeln('').

% =============================================================================
% EXAMPLE 4: SEMANTIC ROLE TRANSITIONS
% =============================================================================

% role_transition_process(-Actions)
% Process demonstrating role transitions with correct semantic roles
% Usage: ?- role_transition_process(Actions).
role_transition_process([
    action(r1, create, author, word_processor, document, template, 'document:created'),
    action(r2, send, author, email, document, reviewer, 'document:sent'),
    action(r3, receive, reviewer, email, document, author, 'document:received'),
    action(r4, review, reviewer, checklist, document, '', 'document:reviewed'),
    action(r5, send, reviewer, email, document, approver, 'document:sent'),
    action(r6, receive, approver, email, document, reviewer, 'document:received'),
    action(r7, approve, approver, approval_system, document, '', 'document:approved')
]).

% test_role_transitions
% Tests semantic role transition analysis
% Usage: ?- test_role_transitions.
test_role_transitions :-
    writeln('=== SEMANTIC ROLE TRANSITION ANALYSIS ==='),
    role_transition_process(Actions),
    writeln('Process with role transitions:'),
    print_process(Actions),
    writeln('\nAnalyzing transitions...'),
    analyze_transitions(Actions),
    writeln('').

% analyze_transitions(+Actions)
% Analyzes semantic role transitions between consecutive actions
% Usage: ?- analyze_transitions(Actions).
analyze_transitions([]).
analyze_transitions([_]) :- !.
analyze_transitions([A1, A2|Rest]) :-
    A1 = action(_, P1, Actor1, Tool1, Obj1, Aux1, _Res1),
    A2 = action(_, P2, Actor2, Tool2, Obj2, Aux2, _Res2),
    format('~n~w -> ~w:~n', [P1, P2]),
    % Check role transitions based on semantic role flow rules
    (Aux1 = Actor2 -> format('  send(AuxObject) = receive(Actor): ~w~n', [Actor2]) ; true),
    (Actor1 = Aux2 -> format('  send(Actor) = receive(AuxObject): ~w~n', [Actor1]) ; true),
    (Obj1 = Obj2 -> format('  Object flows through: ~w~n', [Obj1]) ; true),
    (Tool1 = Tool2 -> format('  Tool consistent: ~w~n', [Tool1]) ; true),
    analyze_transitions([A2|Rest]).

% =============================================================================
% EXAMPLE 5: SOFTWARE DEVELOPMENT PROCESS
% =============================================================================

% dev_process_actions(-Actions)
% Complete software development workflow with correct semantic roles
% Usage: ?- dev_process_actions(Actions).
dev_process_actions([
    action(d1, create, analyst, documentation_tool, requirements, stakeholder_input, 'requirements:created'),
    action(d2, review, team, meeting, requirements, '', 'requirements:reviewed'),
    action(d3, create, architect, design_tool, design, requirements, 'design:created'),
    action(d4, review, team, meeting, design, '', 'design:reviewed'),
    action(d5, implement, developer, ide, code, design, 'code:implemented'),
    action(d6, review, peer, code_review_tool, code, '', 'code:reviewed'),
    action(d7, test, tester, test_framework, code, test_cases, 'code:tested'),
    action(d8, deploy, devops, deployment_tool, code, production, 'code:deployed')
]).

% test_dev_process
% Tests the software development process
% Usage: ?- test_dev_process.
test_dev_process :-
    writeln('=== SOFTWARE DEVELOPMENT PROCESS ==='),
    dev_process_actions(Actions),
    writeln('Development process actions:'),
    print_process(Actions),
    writeln('\nOrdering process...'),
    order_process(Actions, Ordered),
    writeln('\nOrdered development process:'),
    print_process(Ordered),
    writeln('').

% =============================================================================
% EXAMPLE 6: PROCESS VALIDATION
% =============================================================================

% validation_example_actions(-Actions)
% Actions for testing process validation
% Usage: ?- validation_example_actions(Actions).
validation_example_actions([
    action(v1, create, author, editor, document, template, 'document:created'),
    action(v2, modify, editor, text_editor, document, section_1, 'document:modified'),
    action(v3, approve, manager, approval_system, document, '', 'document:approved')
]).

% test_process_validation
% Tests process validation functionality
% Usage: ?- test_process_validation.
test_process_validation :-
    writeln('=== PROCESS VALIDATION ==='),
    validation_example_actions(Actions),
    writeln('Process to validate:'),
    print_process(Actions),
    writeln('\nChecking for missing roles...'),
    detect_missing_roles(Actions, MissingRoles),
    (MissingRoles = [] ->
        writeln('✓ All required roles present.')
    ;
        writeln('✗ Missing roles detected:'),
        maplist(print_missing_role, MissingRoles)
    ),
    writeln('').

% =============================================================================
% MASTER TEST RUNNER
% =============================================================================

% run_all_examples
% Runs all process modeling examples
% Usage: ?- run_all_examples.
run_all_examples :-
    writeln('\n╔════════════════════════════════════════════════════╗'),
    writeln('║     PROCESS MODELING SYSTEM - ALL EXAMPLES         ║'),
    writeln('╚════════════════════════════════════════════════════╝\n'),
    test_document_approval,
    test_missing_roles,
    test_tool_patterns,
    test_role_transitions,
    test_dev_process,
    test_process_validation,
    writeln('\n╔════════════════════════════════════════════════════╗'),
    writeln('║            ALL EXAMPLES COMPLETED                  ║'),
    writeln('╚════════════════════════════════════════════════════╝\n').

% =============================================================================
% HELPER PREDICATES
% =============================================================================

% print_missing_role(+MissingRole)
% Prints information about a missing semantic role
% Usage: ?- print_missing_role(missing_role(a1, actor)).
print_missing_role(missing_role(ActionId, Role)) :-
    format('  Action ~w missing role: ~w~n', [ActionId, Role]).

% print_missing_action(+MissingAction)
% Prints information about a missing action in the process
% Usage: ?- print_missing_action(missing_action(a1, a2, review)).
print_missing_action(missing_action(BeforeId, AfterId, Reason)) :-
    format('  Missing action between ~w and ~w: ~w~n', [BeforeId, AfterId, Reason]).

% Tool-Specific Process Examples with Correct Semantic Roles
% Demonstrates different tool usage patterns in process modeling

:- consult('./examples_compat.pl').

% =============================================================================
% TOOL PATTERN EXAMPLES
% =============================================================================

% self_tool_process(-Actions)
% Examples where actor uses themselves as the tool (cognitive actions)
% Usage: ?- self_tool_process(Actions).
self_tool_process([
    action(st1, think, alice, alice, problem, '', 'problem:analyzed'),
    action(st2, analyze, bob, bob, data, '', 'data:analyzed'),
    action(st3, decide, manager, manager, proposal, '', 'proposal:decided'),
    action(st4, plan, architect, architect, system, '', 'system:planned')
]).

% body_part_tool_process(-Actions)
% Examples where actor uses body parts as tools
% Usage: ?- body_part_tool_process(Actions).
body_part_tool_process([
    action(bp1, move, person, hands, box, shelf, 'box:moved'),
    action(bp2, write, author, fingers, notes, paper, 'notes:written'),
    action(bp3, read, reader, eyes, document, '', 'document:read'),
    action(bp4, speak, presenter, voice, message, audience, 'message:spoken')
]).

% external_tool_process(-Actions)
% Examples where actor uses external tools
% Usage: ?- external_tool_process(Actions).
external_tool_process([
    action(et1, send, alice, email_system, report, bob, 'report:sent'),
    action(et2, compile, developer, compiler, source_code, '', 'source_code:compiled'),
    action(et3, create, designer, cad_tool, blueprint, template, 'blueprint:created'),
    action(et4, test, tester, test_framework, software, test_cases, 'software:tested')
]).

% tool_transition_process(-Actions)
% Process demonstrating transitions between different tool types
% Usage: ?- tool_transition_process(Actions).
tool_transition_process([
    action(tt1, think, developer, developer, feature, '', 'feature:analyzed'),
    action(tt2, create, developer, ide, code, feature, 'code:created'),
    action(tt3, compile, developer, compiler, code, '', 'code:compiled'),
    action(tt4, test, developer, test_tool, code, test_suite, 'code:tested'),
    action(tt5, review, developer, developer, results, '', 'results:reviewed')
]).

% =============================================================================
% TOOL COMPATIBILITY EXAMPLES
% =============================================================================

% compatible_tools_process(-Actions)
% Process with compatible tool sequences
% Usage: ?- compatible_tools_process(Actions).
compatible_tools_process([
    action(ct1, create, author, word_processor, document, template, 'document:created'),
    action(ct2, review, reviewer, word_processor, document, '', 'document:reviewed'),
    action(ct3, modify, editor, word_processor, document, corrections, 'document:modified'),
    action(ct4, send, sender, email_system, document, recipient, 'document:sent')
]).

% incompatible_tools_process(-Actions)
% Process showing tool transitions that need bridging
% Usage: ?- incompatible_tools_process(Actions).
incompatible_tools_process([
    action(it1, create, designer, design_tool, mockup, '', 'mockup:created'),
    action(it2, implement, developer, ide, code, mockup, 'code:implemented'),
    action(it3, deploy, devops, deployment_tool, code, production, 'code:deployed')
]).

% =============================================================================
% COMPLEX TOOL PATTERNS
% =============================================================================

% manufacturing_process(-Actions)
% Manufacturing process with physical tools
% Usage: ?- manufacturing_process(Actions).
manufacturing_process([
    action(m1, design, engineer, cad_software, blueprint, requirements, 'blueprint:designed'),
    action(m2, approve, manager, approval_system, blueprint, '', 'blueprint:approved'),
    action(m3, create, worker, cnc_machine, part, blueprint, 'part:created'),
    action(m4, inspect, inspector, measuring_tool, part, specifications, 'part:inspected'),
    action(m5, move, worker, forklift, part, warehouse, 'part:moved')
]).

% software_pipeline(-Actions)
% Complete software development pipeline with tool chain
% Usage: ?- software_pipeline(Actions).
software_pipeline([
    action(sp1, plan, product_owner, product_owner, feature, '', 'feature:planned'),
    action(sp2, design, architect, design_tool, architecture, feature, 'architecture:designed'),
    action(sp3, implement, developer, ide, code, architecture, 'code:implemented'),
    action(sp4, review, senior_dev, code_review_tool, code, '', 'code:reviewed'),
    action(sp5, test, tester, test_framework, code, test_cases, 'code:tested'),
    action(sp6, compile, build_system, compiler, code, '', 'code:compiled'),
    action(sp7, deploy, devops, deployment_tool, binary, production, 'binary:deployed'),
    action(sp8, monitor, sre, monitoring_tool, service, '', 'service:monitored')
]).

% =============================================================================
% TOOL ANALYSIS TESTS
% =============================================================================

% test_self_tool_pattern
% Tests processes where actor is the tool
% Usage: ?- test_self_tool_pattern.
test_self_tool_pattern :-
    writeln('=== SELF-TOOL PATTERN ANALYSIS ==='),
    self_tool_process(Actions),
    writeln('Actions where actor uses themselves as tool:'),
    print_process(Actions),
    writeln('\nVerifying tool patterns...'),
    verify_self_tools(Actions),
    writeln('').

% verify_self_tools(+Actions)
% Verifies that all actions have actor as tool
verify_self_tools([]).
verify_self_tools([action(Id, Pattern, Actor, Tool, _Obj, _Aux, _Res)|Rest]) :-
    (Actor = Tool ->
        format('✓ ~w: ~w uses self for ~w~n', [Id, Actor, Pattern])
    ;
        format('✗ ~w: Actor (~w) ≠ Tool (~w)~n', [Id, Actor, Tool])
    ),
    verify_self_tools(Rest).

% test_tool_transitions
% Tests tool compatibility across process steps
% Usage: ?- test_tool_transitions.
test_tool_transitions :-
    writeln('=== TOOL TRANSITION ANALYSIS ==='),
    tool_transition_process(Actions),
    writeln('Process with mixed tool types:'),
    print_process(Actions),
    writeln('\nAnalyzing tool chain...'),
    analyze_tool_chain(Actions),
    writeln('').

% analyze_tool_chain(+Actions)
% Analyzes tool usage patterns in sequence
analyze_tool_chain([]).
analyze_tool_chain([_]) :- !.
analyze_tool_chain([action(_Id1, _P1, _A1, Tool1, _O1, _Aux1, _R1),
                     action(Id2, P2, A2, Tool2, O2, Aux2, R2)|Rest]) :-
    (Tool1 = Tool2 ->
        format('→ Tool consistent: ~w~n', [Tool1])
    ;
        tool_type(Tool1, Type1),
        tool_type(Tool2, Type2),
        format('→ Tool transition: ~w (~w) → ~w (~w)~n', [Tool1, Type1, Tool2, Type2])
    ),
    analyze_tool_chain([action(Id2, P2, A2, Tool2, O2, Aux2, R2)|Rest]).

% test_manufacturing_tools
% Tests physical tool usage in manufacturing
% Usage: ?- test_manufacturing_tools.
test_manufacturing_tools :-
    writeln('=== MANUFACTURING TOOL CHAIN ==='),
    manufacturing_process(Actions),
    writeln('Manufacturing process with physical tools:'),
    print_process(Actions),
    writeln('\nTool types used:'),
    identify_tool_types(Actions),
    writeln('').

% identify_tool_types(+Actions)
% Identifies and categorizes tool types in process
identify_tool_types([]).
identify_tool_types([action(_Id, _Pattern, _Actor, Tool, _Obj, _Aux, _Res)|Rest]) :-
    tool_type(Tool, Type),
    format('  ~w: ~w~n', [Tool, Type]),
    identify_tool_types(Rest).

% test_software_pipeline_tools
% Tests software development tool chain
% Usage: ?- test_software_pipeline_tools.
test_software_pipeline_tools :-
    writeln('=== SOFTWARE PIPELINE TOOL CHAIN ==='),
    software_pipeline(Actions),
    writeln('Software development pipeline:'),
    print_process(Actions),
    writeln('\nOrdering pipeline...'),
    order_process(Actions, Ordered),
    writeln('\nOrdered pipeline with tool analysis:'),
    print_pipeline_with_tools(Ordered),
    writeln('').

% print_pipeline_with_tools(+Actions)
% Prints pipeline actions with tool type information
print_pipeline_with_tools([]).
print_pipeline_with_tools([action(Id, Pattern, Actor, Tool, Obj, Aux, Res)|Rest]) :-
    tool_type(Tool, ToolType),
    format('~w: ~w uses ~w (~w) to ~w ~w', [Id, Actor, Tool, ToolType, Pattern, Obj]),
    (Aux \= '' -> format(' (at/to/from ~w)', [Aux]) ; true),
    (Res \= '' -> format(' → ~w', [Res]) ; true),
    nl,
    print_pipeline_with_tools(Rest).

% =============================================================================
% MASTER TEST RUNNER FOR TOOL EXAMPLES
% =============================================================================

% run_all_tool_examples
% Runs all tool-related process examples
% Usage: ?- run_all_tool_examples.
run_all_tool_examples :-
    writeln('\n╔════════════════════════════════════════════════════╗'),
    writeln('║     TOOL-BASED PROCESS MODELING EXAMPLES           ║'),
    writeln('╚════════════════════════════════════════════════════╝\n'),
    test_self_tool_pattern,
    test_tool_transitions,
    test_manufacturing_tools,
    test_software_pipeline_tools,
    writeln('\n╔════════════════════════════════════════════════════╗'),
    writeln('║      ALL TOOL EXAMPLES COMPLETED                   ║'),
    writeln('╚════════════════════════════════════════════════════╝\n').

% =============================================================================
% EXPORT DECLARATIONS
% =============================================================================

% The following predicates are available after consulting this file:
% self_tool_process/1, body_part_tool_process/1, external_tool_process/1,
% tool_transition_process/1, compatible_tools_process/1, incompatible_tools_process/1,
% manufacturing_process/1, software_pipeline/1, test_self_tool_pattern/0,
% test_tool_transitions/0, test_manufacturing_tools/0, test_software_pipeline_tools/0,
% run_all_tool_examples/0

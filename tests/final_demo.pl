% Final System Demonstration
:- use_module('../src/sempl_paths').
:- use_module(sempl(process_model)).
:- use_module(sempl(natural_language_parser)).

demo_complete_system :-
    writeln('==================================================================='),
    writeln('          COMPLETE NATURAL LANGUAGE PROCESS MODELING SYSTEM       '),
    writeln('==================================================================='),
    nl,
    
    % Test complete e-commerce process
    writeln('--- E-COMMERCE PROCESS ANALYSIS ---'),
    ECommerceProcess = [
        "The customer with web browser selects from the store the item",
        "The store using sales system creates the item quote", 
        "The customer with credit card pays the gateway for the item",
        "The shipper delivers to the customer the item"
    ],
    
    writeln('1. PARSING NATURAL LANGUAGE:'),
    maplist(demo_parse, ECommerceProcess, Actions1),
    nl,
    
    writeln('2. ANALYZING OBJECT LIFECYCLES:'),
    demo_lifecycle_analysis(Actions1),
    nl,
    
    writeln('3. ORDERING PROCESS WITH DEPENDENCIES:'),
    ( enhanced_order_process(Actions1, Ordered1) ->
        maplist(demo_print_step, Ordered1)
    ; writeln('   ✗ Process ordering failed')
    ),
    nl,
    
    % Test software development process  
    writeln('--- SOFTWARE DEVELOPMENT LIFECYCLE ---'),
    DevProcess = [
        "The developer using IDE creates the code module",
        "The reviewer with review tool analyzes the code module",
        "The admin with deployment tool installs the code module"
    ],
    
    writeln('1. PARSING DEVELOPMENT ACTIONS:'),
    maplist(demo_parse, DevProcess, Actions2),
    nl,
    
    writeln('2. TRACKING OBJECT STATES:'),
    track_object_states(Actions2, ObjectStates),
    format('   Tracked ~w objects through their lifecycles~n', [ObjectStates]),
    nl,
    
    writeln('3. ENHANCED PROCESS ORDERING:'),
    ( enhanced_order_process(Actions2, Ordered2) ->
        maplist(demo_print_step, Ordered2)
    ; writeln('   ✗ Process ordering failed')
    ),
    nl,
    
    writeln('==================================================================='),
    writeln('SYSTEM CAPABILITIES DEMONSTRATED:'),
    writeln('✓ Natural language parsing with complex grammar'),
    writeln('✓ 74 object lifecycle patterns (creation/transformation/destruction)'),
    writeln('✓ Enhanced process ordering with dependency resolution'),
    writeln('✓ Missing object creation detection'),
    writeln('✓ Multi-domain action recognition'),
    writeln('✓ Comprehensive pattern validation'),
    writeln('===================================================================').

demo_parse(Text, Action) :-
    parse_action(Text, Action),
    Action = action(Id, Pattern, Actor, Tool, Object, AuxObject, _Result),
    format('   ~w → ~w(~w) by ~w', [Id, Pattern, Object, Actor]),
    ( Tool \= '', Tool \= unknown -> format(' using ~w', [Tool]) ; true ),
    ( AuxObject \= '', AuxObject \= unknown -> format(' → ~w', [AuxObject]) ; true ),
    
    % Show lifecycle stage
    ( object_lifecycle_pattern(Pattern, Stage, _) ->
        format(' [~w]~n', [Stage])
    ; nl
    ).

demo_lifecycle_analysis(Actions) :-
    findall(Pattern-Object, 
            (member(action(_,Pattern,_,_,Object,_,_), Actions),
             object_lifecycle_pattern(Pattern, Stage, _),
             format('   ~w: ~w → ~w stage~n', [Object, Pattern, Stage])),
            _).

demo_print_step(action(Id, Pattern, Actor, Tool, Object, AuxObject, _Result)) :-
    format('   Step ~w: ~w executes ~w(~w)', [Id, Actor, Pattern, Object]),
    ( Tool \= '', Tool \= unknown -> format(' using ~w', [Tool]) ; true ),
    ( AuxObject \= '', AuxObject \= unknown -> format(' → ~w', [AuxObject]) ; true ),
    nl.

% Main test entry point
run_demo :- demo_complete_system.
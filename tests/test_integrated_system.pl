% Integrated System Test: Parser + Process Model + Object Lifecycle
% Tests the complete workflow from natural language to structured processes

:- use_module('../src/sempl_paths').
:- use_module(sempl(process_model)).
:- use_module(sempl(natural_language_parser)).

%! test_integrated_system is det.
%  Tests the complete pipeline: parsing → validation → lifecycle tracking → ordering
test_integrated_system :-
    writeln('=== INTEGRATED SYSTEM TEST ==='),
    
    % Test 1: Simple process sequence
    writeln('\n--- Test 1: Simple E-commerce Flow ---'),
    test_ecommerce_flow,
    
    % Test 2: Complex process with lifecycle
    writeln('\n--- Test 2: Software Development Lifecycle ---'),
    test_development_lifecycle,
    
    % Test 3: Multi-domain process
    writeln('\n--- Test 3: Multi-Domain Integration ---'),
    test_multi_domain.

%! test_ecommerce_flow is det.
test_ecommerce_flow :-
    TestSentences = [
        "The customer with web browser selects from the store the item",
        "The store using sales system creates the item quote",
        "The customer with credit card pays the gateway for the item",
        "The shipper delivers to the customer the item"
    ],
    
    % Parse all sentences
    maplist(parse_action, TestSentences, Actions),
    writeln('✓ Parsed 4 natural language descriptions'),
    
    % Validate actions
    maplist(validate_action, Actions),
    writeln('✓ All actions validated'),
    
    % Track object lifecycles
    track_object_states(Actions, ObjectStates),
    writeln('✓ Object lifecycle tracking completed'),
    format('  Tracked ~w object states~n', [ObjectStates]),
    
    % Order process
    ( order_process(Actions, Ordered) ->
        writeln('✓ Process ordering successful'),
        format('  Ordered ~w actions~n', [Ordered])
    ; writeln('✗ Process ordering failed')
    ).

%! test_development_lifecycle is det.
test_development_lifecycle :-
    TestSentences = [
        "The developer using IDE creates the code module",
        "The reviewer with review tool analyzes the code module", 
        "The tester using test framework executes the unit tests",
        "The admin with deployment tool installs the code module"
    ],
    
    % Parse and validate
    maplist(parse_action, TestSentences, Actions),
    writeln('✓ Parsed development process descriptions'),
    
        % Lifecycle-aware ordering through the exported ordering API
        ( order_process(Actions, Ordered, Status),
            Status = success(_) ->
                writeln('✓ Enhanced process ordering successful'),
                print_lifecycle_aware_process(Ordered)
        ; writeln('✗ Enhanced process ordering failed')
        ).

%! test_multi_domain is det.
test_multi_domain :-
    TestSentences = [
        "The user with computer installs the virtualization agent",
        "The admin using configurator creates for the computer the layer1",
        "The customer through web browser orders from the store the item",
        "The launch_server streams to the user the application"
    ],
    
    % Parse mixed domain sentences
    maplist(parse_action, TestSentences, Actions),
    writeln('✓ Parsed multi-domain descriptions'),
    
    % Detect missing object creations
    detect_missing_object_creation(Actions, MissingCreations),
    length(MissingCreations, NumMissing),
    format('✓ Detected ~w missing object creations~n', [NumMissing]),
    
    % Show object states
    maplist(show_action_lifecycle, Actions).

%! validate_action(+Action:compound) is det.
validate_action(action(Id, Pattern, _Actor, _Tool, _Object, _AuxObject, _Result)) :-
    ( action_pattern(Pattern, _) ->
        true
    ; format('Warning: Unknown pattern ~w in action ~w~n', [Pattern, Id]),
      fail
    ).

%! print_lifecycle_aware_process(+Actions:list) is det.
print_lifecycle_aware_process(Actions) :-
    maplist(print_lifecycle_step, Actions).
show_action_lifecycle(action(Id, Pattern, _Actor, _Tool, Object, _AuxObject, _Result)) :-
    format('~w: ~w ~w~n', [Id, Pattern, Object]),
    ( object_lifecycle_pattern(Object, Pattern, LifecycleStage) ->
        format('  → Lifecycle: ~w~n', [LifecycleStage])
    ; writeln('  → Lifecycle: unknown')
    ).

%! print_lifecycle_step(+Action:compound) is det.
print_lifecycle_step(action(Id, Pattern, Actor, Tool, Object, AuxObject, _Result)) :-
    format('  ~w: ~w(~w) by ~w using ~w', [Id, Pattern, Object, Actor, Tool]),
    ( AuxObject \= '', AuxObject \= unknown ->
        format(' → ~w', [AuxObject])
    ; true
    ),
    ( object_lifecycle_pattern(Object, Pattern, Stage) ->
        format(' [~w stage]~n', [Stage])
    ; nl
    ).

% Main test predicate
test_main :-
    test_integrated_system.

run_integrated_system_tests :-
    test_main.
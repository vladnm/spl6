% Simple Working Demo
:- use_module('../src/sempl_paths').
:- use_module(sempl(process_model)).
:- use_module(sempl(natural_language_parser)).

simple_demo :-
    writeln('=== SIMPLE SYSTEM DEMO ==='),
    
    % Test single sentence parsing
    TestSentence = "The customer with web browser selects from the store the item",
    writeln('Testing sentence: '), writeln(TestSentence),
    
    % Parse it
    parse_action(TestSentence, Action),
    writeln('Parsed action:'), writeln(Action),
    
    % Validate pattern
    Action = action(_Id, Pattern, _Actor, _Tool, _Object, _AuxObject, _Result),
    ( action_pattern(Pattern, Description) ->
        format('Pattern valid: ~w~n', [Description])
    ; writeln('Pattern invalid')
    ),
    
    % Check lifecycle
    ( object_lifecycle_pattern(Pattern, Stage, LifeDesc) ->
        format('Lifecycle: ~w - ~w~n', [Stage, LifeDesc])
    ; writeln('No lifecycle info')
    ),
    
    writeln('✓ Demo completed successfully').

% Test multiple sentences one by one
test_multiple :-
    writeln('=== TESTING MULTIPLE SENTENCES ==='),
    
    test_sentence("The customer with web browser selects from the store the item"),
    test_sentence("The store using sales system creates the item quote"),
    test_sentence("The shipper delivers to the customer the item"),
    
    writeln('✓ Multiple sentence test completed').

test_sentence(Text) :-
    format('Testing: ~w~n', [Text]),
    ( parse_action(Text, Action) ->
        Action = action(Id, Pattern, Actor, Tool, Object, AuxObject, _Result),
        format('  → ~w: ~w(~w) by ~w using ~w~n', [Id, Pattern, Object, Actor, Tool]),
        ( AuxObject \= '', AuxObject \= unknown ->
            format('    Target: ~w~n', [AuxObject])
        ; true
        )
    ; writeln('  ✗ Parse failed')
    ).

run_tests :-
    simple_demo,
    nl,
    test_multiple.
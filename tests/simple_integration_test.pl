% Simple Integration Test
:- use_module('../src/sempl_paths').
:- use_module(sempl(process_model)).
:- use_module(sempl(natural_language_parser)).

test_parser_integration :-
    writeln('=== PARSER INTEGRATION TEST ==='),
    
    % Test parsing and validation
    TestSentence = "The customer with web browser selects from the store the item",
    parse_action(TestSentence, Action),
    Action = action(Id, Pattern, Actor, Tool, Object, AuxObject, Result),
    
    format('✓ Parsed: ~w~n', [TestSentence]),
    format('  → Action: ~w~n', [Action]),
    
    % Validate pattern exists
    ( action_pattern(Pattern, Description) ->
        format('✓ Pattern validated: ~w~n', [Description])
    ; format('✗ Unknown pattern: ~w~n', [Pattern])
    ),
    
    % Test object lifecycle
    ( object_lifecycle_pattern(Pattern, Stage, _Description) ->
        format('✓ Lifecycle stage: ~w~n', [Stage])
    ; format('✗ No lifecycle info for pattern ~w~n', [Pattern])
    ),
    
    writeln('✓ Integration test completed successfully').

% Run test  
:- initialization(test_parser_integration).
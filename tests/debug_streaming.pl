:- use_module('../src/sempl_paths').
:- consult(sempl(process_visualizer)).
:- consult(sempl(natural_language_parser)).

test_streaming :-
    findall(Description, process(streaming, Description), Descriptions),
    format('Testing ~w streaming descriptions:~n', [length(Descriptions)]),
    maplist(test_parse, Descriptions).

test_parse(Description) :-
    format('Testing: ~w~n', [Description]),
    ( parse_action(Description, Action) ->
        format('  Success: ~w~n', [Action])
    ; format('  FAILED to parse~n', [])
    ).
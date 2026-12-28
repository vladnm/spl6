% Test stopword filtering
:- use_module('../src/sempl_paths').
:- use_module(sempl(natural_language_parser)).

test_stopwords :-
    Text = "The user with the computer authenicates with the launch_server the id password",
    split_string(Text, " ", "", WordStrings),
    maplist(string_lower, WordStrings, LowerStrings),
    maplist(atom_string, Words, LowerStrings),
    writeln('Original words:'), writeln(Words),
    filter_stopwords(Words, FilteredWords),
    writeln('Filtered words:'), writeln(FilteredWords),
    
    % Test if we can parse the authenticate verb
    (member(authenicates, FilteredWords) ->
        writeln('Found authenticate verb in filtered words')
    ; writeln('Authenticate verb not found')
    ),
    
    % Test full parsing
    writeln('Testing full parsing:'),
    (parse_action(Text, Action) ->
        format('Parsed successfully: ~w~n', [Action])
    ; writeln('Parsing failed')
    ).

run_test :- test_stopwords.
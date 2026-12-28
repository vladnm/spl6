% Test Natural Language Parser with Process Descriptions
% Tests parsing of all natural language process descriptions from processes.pl

:- use_module('../src/sempl_paths').
:- consult(sempl(process_model)).
:- consult(sempl(natural_language_parser)).
:- consult('processes.pl').

%! test_all_process_parsing is det.
%  Tests parsing of all process descriptions and shows input-output mapping.
test_all_process_parsing :-
    writeln('================================================================='),
    writeln('TESTING NATURAL LANGUAGE PARSER WITH PROCESS DESCRIPTIONS'),
    writeln('================================================================='),
    writeln(''),
    
    % Get all process descriptions
    findall(process(Domain, Text), process(Domain, Text), AllProcesses),
    length(AllProcesses, Total),
    format('Found ~w process descriptions to parse~n~n', [Total]),
    
    % Test each domain separately
    test_domain_processes(windows),
    test_domain_processes(sales),
    test_domain_processes(virtualization),
    test_domain_processes(streaming),
    
    % Summary
    writeln(''),
    writeln('================================================================='),
    writeln('PARSER TESTING COMPLETE'),
    writeln('=================================================================').

%! test_domain_processes(+Domain:atom) is det.
%  Tests parsing of all processes in a specific domain.
test_domain_processes(Domain) :-
    format('~n--- TESTING ~w DOMAIN ---~n', [Domain]),
    findall(Text, process(Domain, Text), Texts),
    length(Texts, Count),
    format('Processing ~w descriptions...~n~n', [Count]),
    
    test_process_list(Texts, 1),
    format('~n--- END ~w DOMAIN ---~n', [Domain]).

%! test_process_list(+Texts:list, +Counter:int) is det.
%  Tests parsing of a list of process descriptions.
test_process_list([], _).
test_process_list([Text|Rest], N) :-
    format('~w. Input: ~w~n', [N, Text]),
    test_single_process(Text),
    writeln(''),
    N1 is N + 1,
    test_process_list(Rest, N1).

%! test_single_process(+Text:string) is det.
%  Tests parsing of a single process description.
test_single_process(Text) :-
    (   catch(parse_action(Text, Action), Error, 
              (format('   ERROR: ~w~n', [Error]), fail)) ->
        format('   SUCCESS: ~w~n', [Action]),
        validate_parsed_action(Action)
    ;   format('   FAILED: Could not parse~n', []),
        try_enhanced_parsing(Text)
    ).

%! validate_parsed_action(+Action:compound) is det.
%  Validates that the parsed action has the correct structure.
validate_parsed_action(action(Id, Pattern, Actor, Tool, Object, AuxObject, Result)) :-
    format('   Validation:~n'),
    format('     ID: ~w~n', [Id]),
    format('     Pattern: ~w~n', [Pattern]),
    format('     Actor: ~w~n', [Actor]),
    format('     Tool: ~w~n', [Tool]),
    format('     Object: ~w~n', [Object]),
    format('     AuxObject: ~w~n', [AuxObject]),
    format('     Result: ~w~n', [Result]),
    
    % Check if pattern exists in our system
    (action_pattern(Pattern, _) ->
        format('     ✓ Pattern recognized in system~n', [])
    ;   format('     ✗ Pattern NOT recognized in system~n', [])
    ).

%! try_enhanced_parsing(+Text:string) is det.
%  Attempts enhanced parsing for complex sentences.
try_enhanced_parsing(Text) :-
    format('   Attempting enhanced parsing...~n', []),
    
    % Try to extract key components manually
    extract_components(Text, Components),
    format('   Extracted components: ~w~n', [Components]),
    
    % Try to construct action manually
    (construct_action_from_components(Components, Action) ->
        format('   MANUAL SUCCESS: ~w~n', [Action])
    ;   format('   MANUAL FAILED: Could not construct action~n', [])
    ).

%! extract_components(+Text:string, -Components:list) is det.
%  Extracts key components from text using pattern matching.
extract_components(Text, Components) :-
    % Convert to lowercase for pattern matching
    string_lower(Text, LowerText),
    split_string(LowerText, " .,", " .,", Words),
    
    % Filter out stopwords but keep important prepositions
    filter_stopwords_for_extraction(Words, FilteredWords),
    
    % Extract actor (usually first significant word)
    extract_actor(FilteredWords, Actor),
    
    % Extract action verb
    extract_action_verb(FilteredWords, Verb),
    
    % Extract tool (after "with", "using", "through")
    extract_tool(FilteredWords, Tool),
    
    % Extract object (what's being acted upon)
    extract_object(FilteredWords, Object),
    
    % Extract aux object (to/from whom)
    extract_aux_object(FilteredWords, AuxObject),
    
    Components = [actor(Actor), verb(Verb), tool(Tool), object(Object), aux_object(AuxObject)].

%! filter_stopwords_for_extraction(+Words:list, -FilteredWords:list) is det.
%  Filters stopwords but keeps important prepositions for component extraction.
filter_stopwords_for_extraction([], []).
filter_stopwords_for_extraction([Word|Rest], FilteredRest) :-
    extraction_stopword(Word),
    !,
    filter_stopwords_for_extraction(Rest, FilteredRest).
filter_stopwords_for_extraction([Word|Rest], [Word|FilteredRest]) :-
    filter_stopwords_for_extraction(Rest, FilteredRest).

%! extraction_stopword(+Word:string) is det.
%  Defines stopwords to filter during component extraction.
extraction_stopword("the").
extraction_stopword("a").
extraction_stopword("an").
extraction_stopword("and").
extraction_stopword("or").
extraction_stopword("but").
extraction_stopword("is").
extraction_stopword("are").
extraction_stopword("was").
extraction_stopword("were").
extraction_stopword("be").
extraction_stopword("been").
extraction_stopword("being").

%! extract_actor(+Words:list, -Actor:atom) is det.
%  Extracts the actor from the word list.
extract_actor(Words, Actor) :-
    (member("the", Words) ->
        append(_Before, ["the"|After], Words),
        (After = [ActorStr|_] -> atom_string(Actor, ActorStr)
        ; Actor = unknown)
    ; Words = [ActorStr|_] -> atom_string(Actor, ActorStr)
    ; Actor = unknown
    ).

%! extract_action_verb(+Words:list, -Verb:atom) is det.
%  Extracts the main action verb.
extract_action_verb(Words, Verb) :-
    % Common action verbs in our test data
    action_verb_mapping(VerbStr, Verb),
    member(VerbStr, Words), !.
extract_action_verb(_, unknown).

% Mapping of text verbs to our action patterns
action_verb_mapping("simplifies", modify).
action_verb_mapping("receives", receive).
action_verb_mapping("pays", send).
action_verb_mapping("activates", execute).
action_verb_mapping("installs", install).
action_verb_mapping("selects", select).
action_verb_mapping("requests", request).
action_verb_mapping("defines", create).
action_verb_mapping("sends", send).
action_verb_mapping("orders", order).
action_verb_mapping("notifies", notify).
action_verb_mapping("confirms", approve).
action_verb_mapping("approves", approve).
action_verb_mapping("learns", receive).
action_verb_mapping("generates", generate).
action_verb_mapping("pick_up", pickup).
action_verb_mapping("ships", send).
action_verb_mapping("delivers", deliver).
action_verb_mapping("places", place).
action_verb_mapping("authenicates", authenticate).
action_verb_mapping("authenticates", authenticate).
action_verb_mapping("connects", connect).
action_verb_mapping("runs", execute).
action_verb_mapping("shows", display).
action_verb_mapping("streams", stream).
action_verb_mapping("authenticates", authenticate).
action_verb_mapping("connects", connect).
action_verb_mapping("shows", display).
action_verb_mapping("runs", execute).
action_verb_mapping("streams", stream).
action_verb_mapping("creates", create).
action_verb_mapping("reboots", reboot).

%! extract_tool(+Words:list, -Tool:atom) is det.
%  Extracts the tool used (after "with", "using", "through").
extract_tool(Words, Tool) :-
    (member("with", Words) ->
        append(_Before, ["with"|After], Words),
        (After = [ToolStr|_] -> atom_string(Tool, ToolStr)
        ; Tool = unknown)
    ; member("using", Words) ->
        append(_Before, ["using"|After], Words),
        (After = [ToolStr|_] -> atom_string(Tool, ToolStr)
        ; Tool = unknown)
    ; member("through", Words) ->
        append(_Before, ["through"|After], Words),
        (After = [ToolStr|_] -> atom_string(Tool, ToolStr)
        ; Tool = unknown)
    ; Tool = unknown
    ).

%! extract_object(+Words:list, -Object:atom) is det.
%  Extracts the main object being acted upon.
extract_object(Words, Object) :-
    % Look for common object indicators
    (member("the", Words) ->
        append(_, ["the"|After], Words),
        reverse(After, RevAfter),
        (RevAfter = [ObjectStr|_] -> atom_string(Object, ObjectStr)
        ; Object = unknown)
    ; reverse(Words, [ObjectStr|_]) -> atom_string(Object, ObjectStr)
    ; Object = unknown
    ).

%! extract_aux_object(+Words:list, -AuxObject:atom) is det.
%  Extracts auxiliary object (to/from whom).
extract_aux_object(Words, AuxObject) :-
    (member("to", Words) ->
        append(_Before, ["to"|After], Words),
        (After = [AuxStr|_] -> atom_string(AuxObject, AuxStr)
        ; AuxObject = unknown)
    ; member("from", Words) ->
        append(_Before, ["from"|After], Words),
        (After = [AuxStr|_] -> atom_string(AuxObject, AuxStr)
        ; AuxObject = unknown)
    ; AuxObject = unknown
    ).

%! construct_action_from_components(+Components:list, -Action:compound) is det.
%  Constructs an action from extracted components.
construct_action_from_components(Components, action(Id, Pattern, Actor, Tool, Object, AuxObject, Result)) :-
    member(actor(Actor), Components),
    member(verb(Pattern), Components),
    member(tool(Tool), Components),
    member(object(Object), Components),
    member(aux_object(AuxObject), Components),
    gensym(a, Id),
    format_result_enhanced(Object, Pattern, Result).

%! format_result_enhanced(+Object:atom, +Pattern:atom, -Result:atom) is det.
%  Enhanced result formatting for more action patterns.
format_result_enhanced(Object, Pattern, Result) :-
    (pattern_state_enhanced(Pattern, State) ->
        atom_concat(Object, ':', T0),
        atom_concat(T0, State, Result)
    ; Result = Object  % Fallback to just object name
    ).

% Enhanced pattern state mappings
pattern_state_enhanced(modify, modified).
pattern_state_enhanced(receive, received).
pattern_state_enhanced(send, sent).
pattern_state_enhanced(execute, executed).
pattern_state_enhanced(install, installed).
pattern_state_enhanced(select, selected).
pattern_state_enhanced(request, requested).
pattern_state_enhanced(create, created).
pattern_state_enhanced(order, ordered).
pattern_state_enhanced(notify, notified).
pattern_state_enhanced(approve, approved).
pattern_state_enhanced(generate, generated).
pattern_state_enhanced(pickup, picked_up).
pattern_state_enhanced(deliver, delivered).
pattern_state_enhanced(place, placed).
pattern_state_enhanced(authenticate, authenticated).
pattern_state_enhanced(connect, connected).
pattern_state_enhanced(display, displayed).
pattern_state_enhanced(stream, streamed).
pattern_state_enhanced(reboot, rebooted).

%! test_specific_examples is det.
%  Tests specific challenging examples.
test_specific_examples :-
    writeln('================================================================='),
    writeln('TESTING SPECIFIC CHALLENGING EXAMPLES'),
    writeln('================================================================='),
    
    TestExamples = [
        "The microsoft with single dvd simplifies the windows distribution",
        "The user with user receives from the microsoft the all versions",
        "The customer through the web browser selects from the store the item",
        "The store through the sales system defines to the store the item quote"
    ],
    
    test_process_list(TestExamples, 1).

run_parser_processes_tests :-
    test_all_process_parsing.
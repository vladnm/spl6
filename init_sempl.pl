% SEMPL Environment Initialization
% Load this file to initialize the SEMPL environment in SWI-Prolog
%
% Usage:
%   ?- consult('init_sempl.pl').
%   ?- init_sempl.
%
% Or from command line:
%   swipl -s init_sempl.pl
%

% Add src directory to library path
:- dynamic(user:file_search_path/2).
:- multifile(user:file_search_path/2).

user:file_search_path(sempl_src, 'src').
user:file_search_path(sempl_examples, 'examples').
user:file_search_path(sempl_tests, 'tests').
user:file_search_path(sempl_data, 'data').

% ==========================================
% Core Module Loading
% ==========================================

% Initialization predicate
init_sempl :-
    write('================================'),
    nl,
    write('SEMPL Environment Initialization'),
    write('================================'),
    nl,
    nl,
    
    % Load core modules
    write('Loading core modules...'), nl,
    (   catch(consult('src/process_model.pl'), Error, (
        write('ERROR loading process_model.pl: '), write(Error), nl,
        fail
    ))
    ->  write('  ✓ process_model.pl'), nl
    ;   write('  ✗ Failed to load process_model.pl'), nl, fail
    ),
    
    (   catch(consult('src/natural_language_parser.pl'), Error, (
        write('ERROR loading natural_language_parser.pl: '), write(Error), nl,
        fail
    ))
    ->  write('  ✓ natural_language_parser.pl'), nl
    ;   write('  ! natural_language_parser.pl (optional)'), nl
    ),
    
    nl,
    write('Environment Status:'), nl,
    print_environment_info,
    nl,
    write('================================'),
    nl,
    write('SEMPL Ready!'), nl,
    write('================================'),
    nl,
    nl,
    write('Available commands:'), nl,
    write('  ?- run_simple_demo.        % Run basic demo'), nl,
    write('  ?- consult(\'examples/process_examples.pl\'). % Load examples'), nl,
    write('  ?- help_sempl.             % Show help'), nl,
    nl.

% Print environment information
print_environment_info :-
    current_prolog_flag(version, Version),
    format('  Prolog Version: ~w~n', [Version]),
    
    (   current_prolog_flag(os, OS)
    ->  format('  OS: ~w~n', [OS])
    ;   true
    ),
    
    (   current_prolog_flag(arch, Arch)
    ->  format('  Architecture: ~w~n', [Arch])
    ;   true
    ),
    
    working_directory(CWD, CWD),
    format('  Working Directory: ~w~n', [CWD]).

% ==========================================
% Convenience Predicates
% ==========================================

% Show help
help_sempl :-
    write('SEMPL Help'), nl,
    write('==========='), nl, nl,
    write('Core System:'), nl,
    write('  - process_model.pl : Core semantic action and process engine'), nl,
    write('  - natural_language_parser.pl : NL → Prolog action conversion'), nl,
    write('  - process_visualizer.pl : Graphviz DOT output generation'), nl, nl,
    
    write('Quick Commands:'), nl,
    write('  ?- init_sempl.              Initialize and load all modules'), nl,
    write('  ?- help_sempl.              Show this help'), nl,
    write('  ?- run_simple_demo.         Run a simple demonstration'), nl,
    write('  ?- show_loaded_modules.     List loaded modules'), nl, nl,
    
    write('Examples:'), nl,
    write('  ?- consult(\'examples/process_examples.pl\').'), nl,
    write('  ?- parse_action(\"...\", Action).'), nl, nl,
    
    write('Documentation:'), nl,
    write('  - README.md : Project overview'), nl,
    write('  - README_process_model.md : Detailed system documentation'), nl,
    write('  - ENVIRONMENT_SETUP.md : Environment configuration'), nl,
    write('  - VISUALIZATION_SYSTEM.md : Visualization guide'), nl, nl.

% Show loaded modules
show_loaded_modules :-
    write('Loaded SEMPL Modules:'), nl,
    (   predicate_property(_, source_file('src/process_model.pl'))
    ->  write('  ✓ process_model'), nl
    ;   write('  ✗ process_model'), nl
    ),
    (   predicate_property(_, source_file('src/natural_language_parser.pl'))
    ->  write('  ✓ natural_language_parser'), nl
    ;   write('  ✗ natural_language_parser'), nl
    ),
    (   predicate_property(_, source_file('src/process_visualizer.pl'))
    ->  write('  ✓ process_visualizer'), nl
    ;   write('  ✗ process_visualizer'), nl
    ).

% Simple demo
run_simple_demo :-
    write('Running SEMPL Simple Demo'), nl,
    write('=========================='), nl, nl,
    
    % Example 1: Define a simple action
    write('Example 1: Basic semantic action'), nl,
    Action1 = action(a1, send, sender, email, message, recipient, 'message:sent'),
    write('Action: '), write(Action1), nl, nl,
    
    % Example 2: Parse natural language
    write('Example 2: Natural language parsing'), nl,
    (   catch(
        parse_action("The customer using web browser selects an item", Action2),
        _,
        (write('NL Parser not available'), nl, fail)
    )
    ->  write('Parsed: '), write(Action2), nl
    ;   write('(Parser not loaded)'), nl
    ),
    nl,
    
    write('Demo complete!'), nl.

% Initialization on load
:- initialization(init_sempl).

% ==========================================
% End of init_sempl.pl
% ==========================================

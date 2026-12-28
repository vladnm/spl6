% sempl_paths.pl — where SEMPL's files are, independent of where a file sits
%
% The engine's modules live in one directory per layer (docs/architecture.md):
%
%   kernel → semantic → declarative → measures → discovery → loop → product → research
%
% A module may import from its own layer or any layer to its left, never to its right
% (tests/test_layers.pl checks this). Files name each other through search aliases,
% never through relative paths, so a module can change layer without its importers
% changing:
%
%   :- use_module(sempl(process_model)).        a module, found in whichever layer holds it
%   :- use_module(sempl_data(outcome_space)).   a declaration file in data/
%   sempl_path('records/believable', Dir)       any path relative to the repository root
%
% Every file that uses the aliases first loads this module, with the one relative path
% that never changes: '../sempl_paths' from src/<layer>/, '../src/sempl_paths' from
% tests/, scripts/ and examples/, '../../src/sempl_paths' from process_library/<p>/.
%
% Exported predicates:
%   sempl_root/1     -Root           the repository root (absolute, no trailing slash)
%   sempl_path/2     +Rel, -Abs      Rel (a path relative to the root) made absolute
%   sempl_layer/1    ?Layer          the layers, in dependency order
%   sempl_layers/1   -Layers         the same, as a list

:- module(sempl_paths, [sempl_root/1, sempl_path/2, sempl_layer/1, sempl_layers/1]).

:- dynamic root_dir/1.

:- prolog_load_context(directory, Src),
   file_directory_name(Src, Root),
   retractall(root_dir(_)),
   assertz(root_dir(Root)).

sempl_layers([kernel, semantic, declarative, measures, discovery, loop, product, research]).

sempl_layer(L) :- sempl_layers(Ls), member(L, Ls).

sempl_root(Root) :- root_dir(Root).

sempl_path(Rel, Abs) :- root_dir(Root), atomic_list_concat([Root, '/', Rel], Abs).

:- multifile user:file_search_path/2.
:- dynamic user:file_search_path/2.

user:file_search_path(sempl, Dir) :-
    sempl_paths:root_dir(Root), sempl_paths:sempl_layer(L),
    atomic_list_concat([Root, '/src/', L], Dir).
user:file_search_path(sempl_data, Dir) :-
    sempl_paths:root_dir(Root), atomic_list_concat([Root, '/data'], Dir).

% test_layers.pl — the layer order of src/ holds (docs/architecture.md §1)
%
% The modules live in one directory per layer, in dependency order:
%   kernel → semantic → declarative → measures → discovery → loop → product → research
% A module may import from its own layer or a layer to its left, never to its right,
% so the product build (everything but research/) never needs a research module and
% the kernel never needs anything above it. Imports are read from the directives, as
% the engine's own source introspector reads them (src/semantic/source_inspect.pl).
% Standalone:
%   swipl -q -g "consult('tests/test_layers'),(run_layers_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_layers, [run_layers_tests/0, layer_violations/1]).

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module('../src/sempl_paths').
:- use_module(sempl(source_inspect), [source_model/2, default_source_dir/1]).

run_layers_tests :- run_tests(layers).

%  module_layer(+Infos, ?Module, ?Layer): the layer is the module's directory.
module_layer(Infos, M, L) :-
    member(module_info(M, File, _, _, _), Infos),
    file_directory_name(File, Dir), file_base_name(Dir, L).

%! layer_violations(-Vs) is det.  Every import that points to a layer on the right.
layer_violations(Vs) :-
    default_source_dir(Src), source_model(Src, Infos),
    sempl_layers(Order),
    findall(M-L->D-LD,
            ( member(module_info(M, _, _, Deps, _), Infos),
              module_layer(Infos, M, L), memberchk(L, Order),
              member(D, Deps), module_layer(Infos, D, LD), memberchk(LD, Order),
              nth0(I, Order, L), nth0(J, Order, LD), J > I ),
            Vs).

:- begin_tests(layers).

test(every_module_is_in_a_layer_directory) :-
    default_source_dir(Src), source_model(Src, Infos),
    sempl_layers(Order),
    findall(M, ( module_layer(Infos, M, L), \+ memberchk(L, Order), M \== sempl_paths ), Stray),
    Stray == [].

test(every_layer_holds_modules) :-
    default_source_dir(Src), source_model(Src, Infos),
    sempl_layers(Order),
    forall(member(L, Order), once(module_layer(Infos, _, L))).

test(no_import_points_to_a_layer_on_the_right) :-
    layer_violations(Vs),
    (   Vs == [] -> true
    ;   forall(member(V, Vs), format(user_error, "  layer violation: ~w~n", [V])), fail ).

test(the_kernel_imports_only_the_kernel) :-
    default_source_dir(Src), source_model(Src, Infos),
    forall(( module_layer(Infos, M, kernel), member(module_info(M, _, _, Deps, _), Infos),
             member(D, Deps), module_layer(Infos, D, LD) ),
           ( LD == kernel ; D == sempl_paths )).  % the bootstrap sits outside the layers

test(a_violation_would_be_seen) :-
    % The check is not vacuous: the import graph has edges across layers.
    default_source_dir(Src), source_model(Src, Infos),
    once(( member(module_info(M, _, _, Deps, _), Infos), module_layer(Infos, M, product),
           member(D, Deps), module_layer(Infos, D, kernel) )).

:- end_tests(layers).

% test_product_build.pl — the product build loads no research module
%
% src/load_product.pl loads every layer except research/, and each product command
% (scripts/sempl analyse | review | api) loads only what it needs. Each is loaded in a
% fresh process, so what this test process itself has loaded cannot hide a leak.
% Standalone:
%   swipl -q -g "consult('tests/test_product_build'),(run_product_build_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_product_build, [run_product_build_tests/0]).

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(process)).
:- use_module(library(readutil)).
:- use_module('../src/sempl_paths').

run_product_build_tests :- run_tests(product_build).

%  loaded_layers(+File, -Counts): load File in a fresh swipl (without running its main)
%  and count the engine source files loaded from each layer directory.
loaded_layers(File, Counts) :-
    sempl_root(Root),
    format(atom(Goal),
           "load_files('~w', [if(not_loaded)]), \c
            findall(L, ( source_file(F), atom_concat('~w/src/', R, F), \c
                         atomic_list_concat([L, _], '/', R) ), Ls), \c
            msort(Ls, S), clumped(S, C), print(C), nl, halt(0)",
           [File, Root]),
    process_create(path(swipl), ['-q', '--no-signals', '-g', Goal, '-t', 'halt(1)'],
                   [stdout(pipe(Out)), stderr(null), stdin(null), cwd(Root), process(Pid)]),
    read_string(Out, _, S), close(Out), process_wait(Pid, exit(0)),
    split_string(S, "\n", " ", Lines), last_nonempty(Lines, Line),
    term_string(Counts, Line).

last_nonempty(Lines, L) :- reverse(Lines, R), member(L, R), L \== "", !.

layer_files(L, N) :-
    format(atom(Rel), 'src/~w/*.pl', [L]), sempl_path(Rel, G),
    expand_file_name(G, Fs), length(Fs, N).

:- begin_tests(product_build).

test(the_product_build_loads_every_product_layer_and_no_research) :-
    sempl_path('src/load_product.pl', F),
    loaded_layers(F, Counts),
    \+ memberchk(research-_, Counts),
    forall(( sempl_layer(L), L \== research ),
           ( layer_files(L, N), memberchk(L-K, Counts), K >= N )).

test(the_analyse_command_loads_no_research_module) :-
    sempl_path('scripts/sempl_analyse.pl', F), loaded_layers(F, Counts),
    memberchk(product-_, Counts), \+ memberchk(research-_, Counts).

test(the_review_command_loads_no_research_module) :-
    sempl_path('scripts/sempl_review.pl', F), loaded_layers(F, Counts),
    memberchk(product-_, Counts), \+ memberchk(research-_, Counts).

test(the_api_loads_no_research_module) :-
    sempl_path('scripts/sempl_api.pl', F), loaded_layers(F, Counts),
    memberchk(product-_, Counts), \+ memberchk(research-_, Counts).

:- end_tests(product_build).

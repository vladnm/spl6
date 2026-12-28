% load_product.pl — the product build: every engine layer except research/
%
%   swipl src/load_product.pl            an interactive engine without the research
%                                        instruments
%   :- ensure_loaded('<root>/src/load_product').   from a program that embeds SEMPL
%
% Loads every module in src/kernel, semantic, declarative, measures, discovery, loop and
% product. The layer rule (tests/test_layers.pl) guarantees none of them needs a module
% from src/research; tests/test_product_build.pl checks that loading this file, and
% each product command, brings in no research module.

:- use_module(sempl_paths).

product_layer(L) :- sempl_layer(L), L \== research.

product_module_file(F) :-
    product_layer(L),
    format(atom(Rel), 'src/~w/*.pl', [L]),
    sempl_path(Rel, G), expand_file_name(G, Fs), member(F, Fs).

:- forall(product_module_file(F), use_module(user:F)).

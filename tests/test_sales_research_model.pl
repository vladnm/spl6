:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module('../process_library/sales/sales.pl', []).
:- use_module(sempl(process_model), [repair_process/2]).

:- begin_tests(sales_research_model).

test(normalized_sales_research_process_repairs_without_new_bridges) :-
    process_library_sales:normalized_actions(Actions),
    repair_process(Actions, Repaired),
    length(Actions, Count),
    length(Repaired, Count).

:- end_tests(sales_research_model).

run_sales_research_model_tests :-
    run_tests(sales_research_model).
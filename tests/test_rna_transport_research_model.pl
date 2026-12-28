:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module('../process_library/rna_transport/rna_transport.pl', []).
:- use_module(sempl(process_model), [repair_process/2]).

:- begin_tests(rna_transport_research_model).

test(normalized_rna_transport_process_repairs_without_new_bridges) :-
    process_library_rna_transport:normalized_actions(Actions),
    repair_process(Actions, Repaired),
    length(Actions, Count),
    length(Repaired, Count).

:- end_tests(rna_transport_research_model).

run_rna_transport_research_model_tests :-
    run_tests(rna_transport_research_model).
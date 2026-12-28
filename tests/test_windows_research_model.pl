:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module('../process_library/windows/windows.pl', []).
:- use_module(sempl(process_model), [repair_process/2]).

:- begin_tests(windows_research_model).

test(normalized_windows_research_process_repairs_without_new_bridges) :-
    process_library_windows:normalized_actions(Actions),
    repair_process(Actions, Repaired),
    length(Actions, Count),
    length(Repaired, Count).

test(normalized_windows_research_process_beats_legacy_benchmark) :-
    process_library_windows:compare_to_legacy_windows_benchmark(comparison(37, 37, 0, 5, 5)).

:- end_tests(windows_research_model).

run_windows_research_model_tests :-
    run_tests(windows_research_model).
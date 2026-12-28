:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module('../process_library/fraud_detection/fraud_detection.pl', []).
:- use_module(sempl(process_model), [repair_process/2]).

:- begin_tests(fraud_detection_research_model).

test(normalized_fraud_detection_process_repairs_without_new_bridges) :-
    process_library_fraud_detection:normalized_actions(Actions),
    repair_process(Actions, Repaired),
    length(Actions, Count),
    length(Repaired, Count).

:- end_tests(fraud_detection_research_model).

run_fraud_detection_research_model_tests :-
    run_tests(fraud_detection_research_model).
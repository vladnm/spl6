% Coverage gate for the workflow engine.
% Use with: swipl -q -s tests/run_coverage_gate.pl

:- use_module(library(prolog_coverage)).
:- consult('./run_tests.pl').

required_process_model_coverage(Threshold) :-
    ( getenv('SEMPL_PROCESS_MODEL_COVERAGE_MIN', Raw),
      atom_number(Raw, Threshold) ->
        true
        ; Threshold = 44.0
        ).

required_process_visualizer_coverage(Threshold) :-
        ( getenv('SEMPL_PROCESS_VISUALIZER_COVERAGE_MIN', Raw),
            atom_number(Raw, Threshold) ->
                true
        ; Threshold = 50.0
    ).

measure_module_coverage(Module, File, ClauseCount, CoveredPct, FailedPct) :-
    prolog_coverage:covered(Succeeded, Failed),
        source_file_property(File, module(Module)),
    prolog_coverage:cov_clause_sets(File, Succeeded, Failed, Sets),
    length(Sets.clauses, ClauseCount),
    length(Sets.uncovered, UncoveredCount),
    length(Sets.failed, FailedCount),
    CoveredPct is 100 - 100 * UncoveredCount / ClauseCount,
    FailedPct is 100 * FailedCount / ClauseCount.

run_coverage_gate :-
        required_process_model_coverage(RequiredProcessModelPct),
        required_process_visualizer_coverage(RequiredVisualizerPct),
    coverage(run_tests, [show(false)]),
        measure_module_coverage(process_model, ProcessModelFile,
                                                        ProcessModelClauses, ProcessModelCoveredPct,
                                                        ProcessModelFailedPct),
        measure_module_coverage(process_visualizer, ProcessVisualizerFile,
                                                        ProcessVisualizerClauses, ProcessVisualizerCoveredPct,
                                                        ProcessVisualizerFailedPct),
        format('~nProcess model coverage gate: ~w~n', [ProcessModelFile]),
        format('  Clauses: ~w~n', [ProcessModelClauses]),
        format('  Covered: ~1f%%~n', [ProcessModelCoveredPct]),
        format('  Failed:  ~1f%%~n', [ProcessModelFailedPct]),
        format('  Minimum required: ~1f%%~n~n', [RequiredProcessModelPct]),
        format('Process visualizer coverage gate: ~w~n', [ProcessVisualizerFile]),
        format('  Clauses: ~w~n', [ProcessVisualizerClauses]),
        format('  Covered: ~1f%%~n', [ProcessVisualizerCoveredPct]),
        format('  Failed:  ~1f%%~n', [ProcessVisualizerFailedPct]),
        format('  Minimum required: ~1f%%~n~n', [RequiredVisualizerPct]),
    show_coverage([annotate(false), color(false)]),
        ( ProcessModelCoveredPct >= RequiredProcessModelPct,
            ProcessVisualizerCoveredPct >= RequiredVisualizerPct ->
        true
        ; ( ProcessModelCoveredPct < RequiredProcessModelPct ->
                        format(user_error,
                                     'Coverage gate failed: process_model coverage ~1f%% is below required ~1f%%.~n',
                                     [ProcessModelCoveredPct, RequiredProcessModelPct])
                ; true
            ),
            ( ProcessVisualizerCoveredPct < RequiredVisualizerPct ->
                        format(user_error,
                                     'Coverage gate failed: process_visualizer coverage ~1f%% is below required ~1f%%.~n',
                                     [ProcessVisualizerCoveredPct, RequiredVisualizerPct])
                ; true
            ),
            halt(1)
    ).

:- initialization(run_coverage_gate, main).
% Test runner for process modeling system
% Use with: swipl -s tests/run_tests.pl

% Load dependencies (import from process_model only to avoid conflicts)
:- use_module('../src/sempl_paths').
:- consult(sempl(process_model)).
:- consult('../examples/process_examples.pl').
:- consult('../examples/tool_process_examples.pl').
:- consult('./test_integrated_system.pl').
:- consult('./test_parser_processes.pl').
:- consult('./test_dot_review.pl').
:- consult('./test_context_alignment_audit.pl').
:- consult('./test_fraud_detection_research_model.pl').
:- consult('./test_incident_management_research_model.pl').
:- consult('./test_meta_semantic.pl').
:- consult('./test_patterns_registry.pl').
:- consult('./test_process_model_engine.pl').
:- consult('./test_process_visualizer.pl').
:- consult('./test_product_recall_research_model.pl').
:- consult('./test_rna_transport_research_model.pl').
:- consult('./test_antibiotic_resistance_research_model.pl').
:- consult('./test_clinical_trials_research_model.pl').
:- consult('./test_tool_ontology.pl').
:- consult('./test_problem_solving_ontology.pl').
:- consult('./test_methods_ontology.pl').
:- consult('./test_time_ontology.pl').
:- consult('./test_aristarchus_heliocentric_research_model.pl').
:- consult('./test_sales_research_model.pl').
:- consult('./test_transition_signatures.pl').
:- consult('./test_windows_research_model.pl').
:- consult('./test_workflow_gate_recovery.pl').
:- consult('./test_proposed_amendments.pl').
:- consult('./test_metamorphic_verb_equivalence.pl').
:- consult('./test_known_residuals.pl').
:- consult('./test_explain.pl').
:- consult('./test_discovery_driver.pl').
:- consult('./test_engine_source_research_model.pl').
:- consult('./test_discovery_process_research_model.pl').
:- consult('./test_boundary.pl').
:- consult('./test_accounting_suite.pl').
:- consult('./test_accounting2_suite.pl').
:- consult('./test_control_audit.pl').

% ---------------------------------------------------------------------------
% Deterministic section runner.
%
% Each test section is executed exactly ONCE and isolated with catch/3 so that:
%   * a failing or throwing section cannot leave a choicepoint, and
%   * a later failure can never backtrack into an earlier section and re-run
%     the (expensive, side-effecting) research sessions.
% run_section/2 always succeeds; the pass/fail verdict is recorded in
% section_failed/1 so the whole gate produces a single deterministic verdict
% and every section runs regardless of earlier failures.
% ---------------------------------------------------------------------------
:- dynamic section_failed/1.

run_section(Title, Goal) :-
    format('~`=t~40|~n', []),
    format('TESTING ~w~n', [Title]),
    format('~`=t~40|~n', []),
    (   catch(once(Goal), Error,
              ( print_message(error, Error), assertz(section_failed(Title)), fail ))
    ->  true
    ;   ( section_failed(Title) -> true ; assertz(section_failed(Title)) ),
        format('*** SECTION FAILED: ~w~n', [Title])
    ).

% Ordered list of every test section: Title - Goal.
test_section('DOCUMENT APPROVAL PROCESS',          test_document_approval).
test_section('PROCESS VALIDATION',                 test_process_validation).
test_section('TOOL EXAMPLES',                      (test_tool_patterns, test_tool_transitions)).
test_section('INTEGRATED SYSTEM',                  run_integrated_system_tests).
test_section('PARSER PROCESS DESCRIPTIONS',        run_parser_processes_tests).
test_section('DOT PRE-REVIEW',                     run_dot_review_tests).
test_section('CONTEXT ALIGNMENT AUDIT',            run_context_alignment_audit_tests).
test_section('FRAUD DETECTION RESEARCH MODEL',     run_fraud_detection_research_model_tests).
test_section('INCIDENT MANAGEMENT RESEARCH MODEL', run_incident_management_research_model_tests).
test_section('PRODUCT RECALL RESEARCH MODEL',      run_product_recall_research_model_tests).
test_section('META-SEMANTIC LAYER',                run_meta_semantic_tests).
test_section('PATTERN REGISTRY',                   run_patterns_registry_tests).
test_section('PROCESS MODEL ENGINE',               run_process_model_engine_tests).
test_section('PROCESS VISUALIZER',                 run_process_visualizer_tests).
test_section('WINDOWS RESEARCH MODEL',             run_windows_research_model_tests).
test_section('SALES RESEARCH MODEL',               run_sales_research_model_tests).
test_section('RNA TRANSPORT RESEARCH MODEL',       run_rna_transport_research_model_tests).
test_section('ANTIBIOTIC RESISTANCE RESEARCH MODEL', run_antibiotic_resistance_research_model_tests).
test_section('CLINICAL TRIALS RESEARCH MODEL',     run_clinical_trials_research_model_tests).
test_section('TOOL ONTOLOGY (D3)',                 run_tool_ontology_tests).
test_section('PROBLEM-SOLVING ONTOLOGY (D9)',      run_problem_solving_ontology_tests).
test_section('METHODS ONTOLOGY (D8)',              run_methods_ontology_tests).
test_section('TIME ONTOLOGY (TEMPORAL POINTS)',    run_time_ontology_tests).
test_section('ARISTARCHUS HELIOCENTRIC RESEARCH MODEL',  run_aristarchus_heliocentric_research_model_tests).
test_section('TRANSITION SIGNATURES',              run_transition_signatures_tests).
test_section('WORKFLOW GATE RECOVERY',             run_workflow_gate_recovery_tests).
test_section('PROPOSED AMENDMENTS',                run_proposed_amendments_tests).
test_section('METAMORPHIC VERB EQUIVALENCE',       run_metamorphic_verb_equivalence_tests).
test_section('KNOWN RESIDUALS (LOCKED BEHAVIOR)',  run_known_residuals_tests).
test_section('EXPLAINABILITY (WHY/DERIVATION)',    run_explain_tests).
test_section('DISCOVERY DRIVER (DD0-DD8)',          run_discovery_driver_tests).
test_section('ENGINE SOURCE SELF-MODEL (FE-2)',     run_engine_source_research_model_tests).
test_section('DISCOVERY PROCESS SELF-MODEL (W5-J)', run_discovery_process_research_model_tests).
test_section('COVERAGE BOUNDARY (FE-4)',            run_boundary_tests).
test_section('ACCOUNTING COMPANY SUITE (V1)',       run_accounting_suite_tests).
test_section('ACCOUNTING-2 WAND-TAXONOMY SUITE',    run_accounting2_suite_tests).
test_section('CONTROL-GAP DISCOVERY (V2a)',         run_control_audit_tests).

% Main test runner. Succeeds iff every section passed.
run_tests :-
    retractall(section_failed(_)),
    forall(test_section(Title, Goal), run_section(Title, Goal)),
    format('~`=t~40|~n', []),
    findall(T, section_failed(T), Failed),
    (   Failed == []
    ->  writeln('ALL TESTS PASSED'),
        format('~`=t~40|~n', [])
    ;   length(Failed, N),
        format('~d TEST SECTION(S) FAILED:~n', [N]),
        forall(member(T, Failed), format('  - ~w~n', [T])),
        format('~`=t~40|~n', []),
        fail
    ).

% Program entrypoint for command-line execution.
run_tests_main :-
    (   run_tests
    ->  halt(0)
    ;   halt(1)
    ).

% Auto-run only when this file is used as the main program.
:- initialization(run_tests_main, main).

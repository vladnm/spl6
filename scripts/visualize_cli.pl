#!/usr/bin/env swipl

% Process Visualization CLI
% Command-line interface for generating process visualizations

:- use_module('../src/sempl_paths').
:- initialization(main, main).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(process_library_registry), [available_processes/1, resolve_process_selection/2]).

main(Args) :-
    ( Args = [Domain] ->
        visualize_domain(Domain)
    ; Args = [Domain, OutputFile] ->
        visualize_domain_to_file(Domain, OutputFile)
    ; usage
    ).

visualize_domain(DomainAtom) :-
    resolve_process_selection(DomainAtom, Domain),
    format('Visualizing domain: ~w~n', [Domain]),
    create_process_graph(Domain).

visualize_domain_to_file(DomainAtom, OutputFileAtom) :-
    resolve_process_selection(DomainAtom, Domain),
    atom_string(OutputFile, OutputFileAtom),
    format('Visualizing domain ~w to file: ~w~n', [Domain, OutputFile]),
    create_process_graph(Domain, OutputFile).

visualize_all_domains :-
    available_processes(Processes),
    format('Generating visualizations for all process-library domains...~n', []),
    forall(member(Process, Processes),
           create_process_graph(Process)),
    format('All visualizations completed!~n', []).

usage :-
    writeln('Usage: swipl scripts/visualize_cli.pl -- <domain> [output_file]'),
    writeln(''),
    writeln('Examples:'),
    writeln('  swipl scripts/visualize_cli.pl -- windows'),
    writeln('  swipl scripts/visualize_cli.pl -- sales custom.dot'),
    writeln(''),
    available_processes(Processes),
    format('Available domains: ~w~n', [Processes]),
    writeln('Output files are saved to: test_results/'),
    halt(1).
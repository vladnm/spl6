#!/usr/bin/env swipl

% Process Library Session Runner CLI
% Generic command-line interface for running process library sessions.
% Mirrors the structure of visualize_cli.pl.
%
% Usage:
%   swipl scripts/process_runner.pl -- <domain>
%   swipl scripts/process_runner.pl -- list
%   swipl scripts/process_runner.pl -- all

:- use_module('../src/sempl_paths').
:- initialization(main, main).
:- use_module(sempl(process_library_runner), [run_process_session/1]).
:- use_module(sempl(process_library_registry),
              [available_processes/1, resolve_process_selection/2]).

main(Args) :-
    ( Args = [Selection] ->
        dispatch(Selection)
    ; Args = [] ->
        run_all_domains
    ; usage
    ).

dispatch('list') :- !,
    available_processes(Processes),
    writeln('Available process-library domains:'),
    forall(member(P, Processes), format('  ~w~n', [P])).
dispatch('all') :- !,
    run_all_domains.
dispatch(Selection) :-
    ( resolve_process_selection(Selection, Domain) ->
        format('Running session for domain: ~w~n', [Domain]),
        run_process_session(Domain),
        format('Session complete.~n')
    ;
        format('Unknown domain: ~w~n', [Selection]),
        nl,
        usage
    ).

run_all_domains :-
    available_processes(Processes),
    format('Running sessions for all process-library domains...~n'),
    forall(member(Process, Processes),
           ( format('  Running: ~w~n', [Process]),
             run_process_session(Process) )),
    format('All sessions completed.~n').

usage :-
    writeln('Usage: swipl scripts/process_runner.pl -- <domain|list|all>'),
    writeln(''),
    writeln('Examples:'),
    writeln('  swipl scripts/process_runner.pl -- windows'),
    writeln('  swipl scripts/process_runner.pl -- list'),
    writeln('  swipl scripts/process_runner.pl -- all'),
    writeln(''),
    ( catch(available_processes(Processes), _, Processes = []) ->
        format('Available domains: ~w~n', [Processes])
    ; true ),
    halt(1).

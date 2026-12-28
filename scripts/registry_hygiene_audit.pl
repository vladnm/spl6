:- use_module('../src/sempl_paths').
:- use_module(sempl(registry_hygiene)).
:- use_module(sempl(l3_hygiene)).
:- use_module(sempl(process_library_registry), [available_processes/1, resolve_process_selection/2]).

main :-
    current_prolog_flag(argv, Argv),
    select_processes(Argv, Processes),
    registry_hygiene:registry_hygiene_report(Processes, Report),
    registry_hygiene:print_registry_hygiene_report(Report),
    l3_hygiene:l3_hygiene_report(L3Report),
    l3_hygiene:print_l3_hygiene_report(L3Report),
    (   ( registry_hygiene:has_registry_hygiene_failures(Report)
        ; L3Report = report([_ | _], _) )
    ->  halt(1)
    ;   halt(0)
    ).

select_processes([], Processes) :-
    available_processes(Processes).
select_processes(Names, Processes) :-
    maplist(resolve_process_selection, Names, RawProcesses),
    sort(RawProcesses, Processes).

:- initialization(main, main).
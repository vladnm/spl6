:- module(process_library_runner, [
    run_process_session/1,
    run_process_session/2
]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_library_registry), [process_actions/2, process_session_name/2]).
:- use_module(sempl(process_visualizer), [create_session_views_from_actions/3]).
:- use_module(sempl(session_logger), [session_open/2, session_close/1, session_base_name/2, session_artifact_path/4]).

run_process_session(Domain) :-
    run_process_session(Domain, _).

run_process_session(Domain, DumpPath) :-
    process_actions(Domain, InputActions),
    process_session_name(Domain, SessionName),
    with_output_to(string(_),
                   setup_call_cleanup(
                       session_open(SessionName, Session),
                       ( create_session_views_from_actions(Session, Domain, InputActions),
                         session_base_name(Session, BaseName),
                         atomic_list_concat([BaseName, agent_memory], '-', DumpStem),
                         session_artifact_path(Session, DumpStem, pl, DumpPath)
                       ),
                       session_close(Session)
                   )).
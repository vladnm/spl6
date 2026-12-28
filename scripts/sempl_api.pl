% sempl_api.pl — `sempl api` and `sempl serve`: the semantic contract (src/api.pl)
%
%   swipl -q scripts/sempl_api.pl -- lines          JSON Lines on stdin/stdout
%   swipl -q scripts/sempl_api.pl -- serve [PORT]   HTTP, POST /api (default port 8765)
%   (or scripts/sempl api | scripts/sempl serve [PORT])
%
% One request per line (or per HTTP call); see src/api.pl for the contract.

:- use_module('../src/sempl_paths').
:- use_module(sempl(api)).
:- initialization(main, main).

main :-
    current_prolog_flag(argv, Argv),
    (   Argv = [serve | Rest]
    ->  ( Rest = [P | _], atom_number(P, Port) -> true ; Port = 8765 ),
        api_serve_http(Port),
        format(user_error, "sempl semantic contract on http://localhost:~w/api~n", [Port]),
        thread_get_message(_)          % serve until killed
    ;   api_serve_lines
    ).

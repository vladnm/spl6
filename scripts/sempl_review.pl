% sempl_review.pl — `sempl review`, `sempl apply` and `sempl export` (Phase XVII / R4, R5)
%
%   scripts/sempl review list              --out OUT
%   scripts/sempl review accept <id> [--note TEXT] --out OUT
%   scripts/sempl review reject <id> [--note TEXT] --out OUT
%   scripts/sempl apply                    --out OUT
%   scripts/sempl export [--to table,bpmn,dot,png,changes] --out OUT
%
% OUT is the directory `sempl analyse` wrote (OUT/workspace.pl, OUT/proposals.pl).
% Decisions are appended to OUT/review_log.pl; `apply` writes OUT/applied/
% (workspace.pl and changes.md) from the ACCEPTED proposals only; re-analyse with
%   scripts/sempl analyse OUT/applied/workspace.pl
% `export` writes OUT/export/ from OUT/applied/workspace.pl when it exists, else from
% OUT/workspace.pl. Nothing here touches the process library or the ontology.

:- use_module('../src/sempl_paths').
:- use_module(sempl(review)).
:- use_module(sempl(export)).
:- use_module(library(lists)).
:- use_module(library(filesex), [directory_file_path/3]).

:- initialization(main, main).

main :-
    current_prolog_flag(argv, Argv),
    (   opt(Argv, '--out', Out) -> true
    ;   format(user_error, "--out DIR (the analysis directory) is required.~n", []), halt(2)
    ),
    strip_opts(Argv, Args),
    catch(command(Args, Argv, Out), E, ( print_error(E), halt(1) )),
    halt(0).

opt(Opts, Key, V) :- append(_, [Key, V | _], Opts), !.

strip_opts([], []).
strip_opts([K, _ | R], A) :- atom(K), sub_atom(K, 0, 2, _, '--'), !, strip_opts(R, A).
strip_opts([X | R], [X | A]) :- strip_opts(R, A).

command([review, list], _, Out) :- !,
    review_status(Out, Rows),
    forall(member(row(Id, Kind, St, Note, Why), Rows),
           ( format("~w~t~12|~w  [~w]~n    ~w~n", [St, Id, Kind, Why]),
             ( Note == '' -> true ; format("    note: ~w~n", [Note]) ) )),
    aggregate_all(count, member(row(_, _, pending, _, _), Rows), NP),
    length(Rows, N), format("~w proposal(s), ~w pending.~n", [N, NP]).
command([review, Verb, Id], Argv, Out) :-
    memberchk(Verb-D, [accept-accepted, reject-rejected]), !,
    ( opt(Argv, '--note', Note) -> true ; Note = '' ),
    get_time(T), format_time(atom(When), '%FT%T%:z', T),
    record_decision(Out, Id, D, Note, When),
    format("~w: ~w~n", [Id, D]).
command([apply], _, Out) :- !,
    apply_accepted(Out, W, Results, Changes),
    write_applied(Out, W, Changes),
    forall(member(R, Results), format("  ~q~n", [R])),
    aggregate_all(count, member(applied(_, _), Results), NA), length(Results, N),
    directory_file_path(Out, 'applied/workspace.pl', WF),
    format("Applied ~w of ~w accepted proposal(s). Wrote ~w and changes.md.~nRe-analyse: scripts/sempl analyse ~w~n",
           [NA, N, WF, WF]).
command([export], Argv, Out) :- !,
    ( opt(Argv, '--to', To) -> atomic_list_concat(Fs, ',', To) ; Fs = [table, bpmn, dot, png, changes] ),
    export_out(Out, Fs, Written),
    forall(member(W, Written), format("  ~q~n", [W])).
command(Args, _, _) :-
    format(user_error, "Unknown command: ~w~n", [Args]), halt(2).

print_error(error(unknown_proposal(Id), _)) :- !,
    format(user_error, "No proposal with id ~w in this analysis (see: sempl review list).~n", [Id]).
print_error(error(no_workspace(F), _)) :- !,
    format(user_error, "~w is missing: run sempl analyse first (with this --out).~n", [F]).
print_error(E) :- print_message(error, E).

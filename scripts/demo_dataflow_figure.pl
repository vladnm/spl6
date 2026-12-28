% demo_dataflow_figure.pl
%
% Publication figure (companion to demo_self_maintenance.pl): renders the
% engine's OWN ordering pipeline (the engine_execution self-model) as the
% recovered dataflow DAG -- the Layer-A self-model the engine reconstructs about
% itself. Pure dataflow: the engine recovers a clean producer/consumer chain
% with zero phantom bridges, which is the visual counterpart of the
% "self-reference closure" proof.
%
% Run:
%   swipl scripts/demo_dataflow_figure.pl
%
% Writes docs/demo_dataflow.dot (+ .png when graphviz is available).
% Asserts nothing into the live ontology; exits 0 on success.

:- initialization(main, main).
:- prolog_load_context(directory, Dir), asserta(script_dir(Dir)).

main :-
    with_output_to(string(_), load_quietly),
    Domain = engine_execution,
    process_actions(Domain, Input),
    repair_process(Input, Recovered),
    figure_paths(Dot, Png),
    setup_call_cleanup(
        open(Dot, write, S),
        write_figure(S, Recovered),
        close(S)),
    format('wrote DOT : ~w~n', [Dot]),
    ( render_png(Dot, Png)
    ->  format('wrote PNG : ~w~n', [Png]), halt(0)
    ;   format('graphviz "dot" not found; render manually:~n', []),
        format('   dot -Tpng "~w" -o "~w"~n', [Dot, Png]), halt(0)
    ).

load_quietly :-
    use_module(library(process), [process_create/3]),
    src_module('process_model', PM), use_module(PM, [repair_process/2]),
    src_module('process_library_registry', R), use_module(R, [process_actions/2]).

src_module(Base, Path) :-
    script_dir(Dir),
    atomic_list_concat([Dir, '/../src/', Base], Path).

figure_paths(Dot, Png) :-
    script_dir(Dir),
    atomic_list_concat([Dir, '/../docs/demo_dataflow.dot'], Dot),
    atomic_list_concat([Dir, '/../docs/demo_dataflow.png'], Png).

render_png(Dot, Png) :-
    catch(
        ( process_create(path(dot), ['-Tpng', file(Dot), '-o', file(Png)],
                         [stderr(null)]),
          exists_file(Png) ),
        _, fail).

write_figure(S, Actions) :-
    format(S, 'digraph engine_execution {~n', []),
    format(S, '  rankdir=TB; fontname="Helvetica"; labelloc="t";~n', []),
    format(S, '  ranksep=0.35; nodesep=0.55;~n', []),
    format(S, '  label="SEMPL self-model: the engine recovers its OWN dataflow pipeline";~n', []),
    format(S, '  node [fontname="Helvetica", fontsize=10];~n', []),
    format(S, '  edge [fontname="Helvetica", fontsize=9, color="#888888"];~n', []),
    forall(member(A, Actions), write_node(S, A)),
    % Two-column "snake" layout: pairs of steps share a rank (2 per row),
    % alternate rows reverse direction so vertical connectors stay straight.
    % This compresses a 13-step chain from 13 ranks down to 7.
    write_rows(S, Actions, 0),
    write_connectors(S, Actions, 0),
    format(S, '}~n', []).

write_node(S, action(Id, Pattern, _Actor, _Tool, Object, _Aux, _Result)) :-
    node_style(Id, Shape, Fill, FontColor),
    format(S, '  ~w [shape=~w, style="filled,rounded", fillcolor="~w", fontcolor="~w", label="~w\\n~w(~w)"];~n',
           [Id, Shape, Fill, FontColor, Id, Pattern, Object]).

node_style(Id, ellipse, '#eeeeee', '#666666') :- is_bridge_id(Id), !.
node_style(_,  box,     '#d6e8ff', '#000000').

is_bridge_id(Id) :- atom(Id), ( sub_atom(Id, 0, _, _, bridge_) ; sub_atom(Id, 0, _, _, create_) ).

% --- 2-column snake layout -------------------------------------------------
% Each row holds two consecutive steps on the same rank. Within-row edges are
% horizontal; between-row connectors (handled by write_connectors/3) are the
% sequence edges that drop from one row to the next. Odd rows are reversed so
% the descending connector stays vertical instead of crossing the figure.

% Group nodes into ranks of two and order them left/right per row parity.
write_rows(_, [], _) :- !.
write_rows(S, [A], _Idx) :- !,
    A = action(Id, _, _, _, _, _, _),
    format(S, '  { rank=same; ~w; }~n', [Id]).
write_rows(S, [A, B | T], Idx) :-
    A = action(IdA, _, _, _, _, _, _),
    B = action(IdB, _, _, _, _, _, _),
    format(S, '  { rank=same; ~w; ~w; }~n', [IdA, IdB]),
    ( 0 =:= Idx mod 2
    ->  % even row: A on the left, B on the right (flat edge orders them)
        format(S, '  ~w -> ~w;~n', [IdA, IdB])
    ;   % odd row: reverse so B is on the left, A on the right
        format(S, '  ~w -> ~w [style=invis];~n', [IdB, IdA]),
        format(S, '  ~w -> ~w [constraint=false];~n', [IdA, IdB])
    ),
    Idx1 is Idx + 1,
    write_rows(S, T, Idx1).

% Vertical connectors: the sequence edges that bridge one row to the next.
% These are the consecutive pairs whose first element sits at an odd position.
write_connectors(_, [], _) :- !.
write_connectors(_, [_], _) :- !.
write_connectors(S, [A, B | T], Idx) :-
    ( 1 =:= Idx mod 2
    ->  A = action(IdA, _, _, _, _, _, _),
        B = action(IdB, _, _, _, _, _, _),
        format(S, '  ~w -> ~w;~n', [IdA, IdB])
    ;   true
    ),
    Idx1 is Idx + 1,
    write_connectors(S, [B | T], Idx1).

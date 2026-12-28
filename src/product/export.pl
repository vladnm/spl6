% export.pl — the improved process back out (Phase XVII / R5)
%
% docs/sempl_next_steps.md "Phase XVII", R4/R5 claim-spec of 2026-11-06. Writes a
% workspace process in the formats its owner uses, each one readable again by
% intake.pl (round trip, tested):
%
%   table    CSV: id, verb, actor, tool, object, input, result, branch.
%            branch is empty on main-path rows. On an arm row it is
%              Gate | Label | Label1,Label2,...   (every arm label, in order)
%            so arms with no steps survive; the last row of a rework arm adds
%              | loop_back(GateStep)
%   bpmn     BPMN 2.0: one lane per actor; one task per step, named
%            "<verb> <object> to|from <counterpart>"; tool and result in the task's
%            <documentation>sempl: tool=T; result=R</documentation>; one exclusive
%            split + join gateway pair per branch (gate in the split's
%            documentation); a rework loop is a real sequence flow named
%            "loop back to <gate step>".
%   dot/png  Graphviz (png only when the `dot` program is installed; otherwise
%            reported, not silently skipped)
%   changes  the change list written by `sempl apply` (OUT/applied/changes.md)
%
% Nested branches (a branch inside an arm) are not exported to table/BPMN; they are
% reported. Read-only apart from the files written under OUT/export/.
%
% Exported predicates:
%   export_out/3     +OutDir, +Formats, -Written
%   table_csv/2      +Structured, -String
%   bpmn_xml/3       +Name, +Structured, -String

:- module(export, [export_out/3, table_csv/2, bpmn_xml/3]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(sempl(report), []).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- use_module(library(process)).
:- use_module(library(filesex), [directory_file_path/3, make_directory_path/1, copy_file/2]).

%! export_out(+OutDir, +Formats, -Written) is det.
export_out(Dir, Formats, Written) :-
    directory_file_path(Dir, 'applied/workspace.pl', AW),
    directory_file_path(Dir, 'workspace.pl', OW),
    ( exists_file(AW) -> WF = AW ; WF = OW ),
    read_file_to_terms(WF, [workspace(Name, S, _)], []),
    directory_file_path(Dir, export, ED), make_directory_path(ED),
    nested_branches(S, Nested),
    findall(W, ( member(F, Formats), once(export_format(F, Dir, ED, Name, S, W)) ), Written0),
    ( Nested == [] -> Written = Written0 ; Written = [warning(nested_branches_not_exported(Nested)) | Written0] ).

export_format(table, _, ED, Name, S, wrote(F)) :-
    table_csv(S, CSV), file_name(ED, Name, csv, F), write_file(F, CSV).
export_format(bpmn, _, ED, Name, S, wrote(F)) :-
    bpmn_xml(Name, S, X), file_name(ED, Name, bpmn, F), write_file(F, X).
export_format(dot, _, ED, Name, S, wrote(F)) :-
    report:process_dot(S, [], DOT), file_name(ED, Name, dot, F), write_file(F, DOT).
export_format(png, _, ED, Name, S, W) :-
    report:process_dot(S, [], DOT), file_name(ED, Name, png, F),
    (   catch(dot_png(DOT, F), _, fail) -> W = wrote(F)
    ;   W = not_written(F, graphviz_dot_not_available)
    ).
export_format(changes, Dir, ED, _, _, W) :-
    directory_file_path(Dir, 'applied/changes.md', C),
    directory_file_path(ED, 'changes.md', F),
    (   exists_file(C) -> copy_file(C, F), W = wrote(F)
    ;   W = not_written(F, nothing_applied_yet)
    ).
export_format(F, _, _, _, _, unknown_format(F)).

file_name(ED, Name, Ext, F) :- file_name_extension(Name, Ext, B), directory_file_path(ED, B, F).
write_file(F, S) :- once(setup_call_cleanup(open(F, write, St, [encoding(utf8)]), write(St, S), close(St))).

dot_png(DOT, F) :-
    process_create(path(dot), ['-Tpng', '-o', F], [stdin(pipe(In)), process(P)]),
    write(In, DOT), close(In), process_wait(P, exit(0)).

nested_branches(S, Gs) :-
    findall(G, ( member(exclusive_branch(G, Arms), S), member(arm(_, As), Arms),
                 member(exclusive_branch(_, _), As) ), Gs).

% ===========================================================================
% Step table
% ===========================================================================

%! table_csv(+Structured, -String) is det.
table_csv(S, CSV) :-
    phrase(table_rows(S), Rows),
    maplist(csv_line, [[id, verb, actor, tool, object, input, result, branch] | Rows], Lines),
    atomic_list_concat(Lines, '\n', Body), atom_concat(Body, '\n', CSV).

table_rows([]) --> [].
table_rows([action(I, V, A, T, O, X, R) | Rest]) --> !,
    [[I, V, A, T, O, X, R, '']], table_rows(Rest).
table_rows([exclusive_branch(G, Arms) | Rest]) --> !,
    { findall(L, member(arm(L, _), Arms), Ls), atomic_list_concat(Ls, ',', LA),
      format(atom(GA), '~q', [G]) },
    arm_rows(Arms, GA, LA), table_rows(Rest).
table_rows([_ | Rest]) --> table_rows(Rest).

arm_rows([], _, _) --> [].
arm_rows([arm(L, As) | Arms], GA, LA) -->
    { include([X]>>(X = action(_, _, _, _, _, _, _)), As, Acts),
      ( last(As, loop_back(LG)) -> format(atom(Loop), ' | ~q', [loop_back(LG)]) ; Loop = '' ) },
    arm_action_rows(Acts, GA, L, LA, Loop), arm_rows(Arms, GA, LA).

arm_action_rows([], _, _, _, _) --> [].
arm_action_rows([action(I, V, A, T, O, X, R) | As], GA, L, LA, Loop) -->
    { ( As == [] -> Sfx = Loop ; Sfx = '' ),
      format(atom(B), '~w | ~w | ~w~w', [GA, L, LA, Sfx]) },
    [[I, V, A, T, O, X, R, B]],
    arm_action_rows(As, GA, L, LA, Loop).

csv_line(Cells, Line) :- maplist(csv_cell, Cells, Cs), atomic_list_concat(Cs, ',', Line).
csv_cell(C, Q) :-
    format(atom(A), '~w', [C]),
    (   ( sub_atom(A, _, _, _, ',') ; sub_atom(A, _, _, _, '"') ; sub_atom(A, _, _, _, ' ') )
    ->  atomic_list_concat(Ps, '"', A), atomic_list_concat(Ps, '""', E), format(atom(Q), '"~w"', [E])
    ;   Q = A
    ).

% ===========================================================================
% BPMN 2.0
% ===========================================================================

%! bpmn_xml(+Name, +Structured, -String) is det.
bpmn_xml(Name, S, XML) :-
    flatten_all(S, All),
    findall(A, member(action(_, _, A, _, _, _, _), All), As0), list_to_set(As0, Actors),
    phrase(flow(S, start, End, 1, _), Parts),
    findall(N, member(node(N), Parts), Nodes),
    findall(F, member(edge(F), Parts), Edges0),
    append(Edges0, [f(End, end, '')], Edges),
    numbered(Edges, 1, NEdges),
    findall(L, ( member(Actor, Actors),
                 findall(R, ( member(action(I, _, Actor, _, _, _, _), All),
                              format(atom(R), '        <flowNodeRef>~w</flowNodeRef>', [I]) ), Rs),
                 atomic_list_concat(Rs, '\n', RA), xml_esc(Actor, AE),
                 format(atom(L), '      <lane id="lane_~w" name="~w">\n~w\n      </lane>', [Actor, AE, RA]) ), Lanes),
    atomic_list_concat(Lanes, '\n', LanesA),
    maplist(node_xml, Nodes, NXs), atomic_list_concat(NXs, '\n', NodesA),
    maplist(edge_xml, NEdges, EXs), atomic_list_concat(EXs, '\n', EdgesA),
    xml_esc(Name, NE),
    format(atom(XML),
'<?xml version="1.0" encoding="UTF-8"?>
<definitions xmlns="http://www.omg.org/spec/BPMN/20100524/MODEL" id="defs_~w" targetNamespace="http://sempl.local/export">
  <process id="process_~w" name="~w" isExecutable="false">
    <laneSet id="lanes_~w">
~w
    </laneSet>
    <startEvent id="start"/>
~w
    <endEvent id="end"/>
~w
  </process>
</definitions>
', [Name, Name, NE, Name, LanesA, NodesA, EdgesA]).

flatten_all(S, All) :-
    findall(A, ( member(X, S), ( X = action(_, _, _, _, _, _, _), A = X
                                ; X = exclusive_branch(_, Arms), member(arm(_, As), Arms),
                                  member(A, As), A = action(_, _, _, _, _, _, _) ) ), All).

%  flow(+Items, +From, -Last, +K0, -K): nodes and edges for a list of items.
flow([], From, From, K, K) --> [].
flow([action(I, V, A, T, O, X, R) | Rest], From, Last, K0, K) --> !,
    [node(task(I, V, A, T, O, X, R)), edge(f(From, I, ''))],
    flow(Rest, I, Last, K0, K).
flow([exclusive_branch(G, Arms) | Rest], From, Last, K0, K) --> !,
    { format(atom(Split), 'split_~w', [K0]), format(atom(Join), 'join_~w', [K0]), K1 is K0 + 1 },
    [node(split(Split, G)), node(join(Join)), edge(f(From, Split, ''))],
    arms(Arms, Split, Join),
    flow(Rest, Join, Last, K1, K).
flow([_ | Rest], From, Last, K0, K) --> flow(Rest, From, Last, K0, K).

arms([], _, _) --> [].
arms([arm(L, As) | Arms], Split, Join) -->
    { include([X]>>(X = action(_, _, _, _, _, _, _)), As, Acts) },
    (   { Acts == [] }
    ->  [edge(f(Split, Join, L))]
    ;   { Acts = [action(F, _, _, _, _, _, _) | _] },
        [edge(f(Split, F, L))],
        arm_chain(Acts),
        { last(Acts, action(Z, _, _, _, _, _, _)) },
        (   { last(As, loop_back(G)) }
        ->  { format(atom(LN), 'loop back to ~w', [G]) }, [edge(f(Z, G, LN))]
        ;   [edge(f(Z, Join, ''))]
        )
    ),
    arms(Arms, Split, Join).

arm_chain([A]) --> !, [node(task(A))].
arm_chain([A, B | Rest]) -->
    { A = action(IA, _, _, _, _, _, _), B = action(IB, _, _, _, _, _, _) },
    [node(task(A)), edge(f(IA, IB, ''))], arm_chain([B | Rest]).

numbered([], _, []).
numbered([f(S, T, L) | Fs], K, [f(Id, S, T, L) | Ns]) :-
    format(atom(Id), 'flow_~w', [K]), K1 is K + 1, numbered(Fs, K1, Ns).

node_xml(task(action(I, V, A, T, O, X, R)), Xml) :- !, node_xml(task(I, V, A, T, O, X, R), Xml).
node_xml(task(I, V, _A, T, O, X, R), Xml) :-
    task_name(V, O, X, Name), xml_esc(Name, NE),
    format(atom(Doc), 'sempl: tool=~w; result=~w', [T, R]), xml_esc(Doc, DE),
    format(atom(Xml), '    <task id="~w" name="~w"><documentation>~w</documentation></task>', [I, NE, DE]).
node_xml(split(Id, G), Xml) :-
    format(atom(Doc), 'sempl: gate=~q', [G]), xml_esc(Doc, DE), format(atom(GN), '~w', [G]), xml_esc(GN, GE),
    format(atom(Xml), '    <exclusiveGateway id="~w" name="~w" gatewayDirection="Diverging"><documentation>~w</documentation></exclusiveGateway>', [Id, GE, DE]).
node_xml(join(Id), Xml) :-
    format(atom(Xml), '    <exclusiveGateway id="~w" gatewayDirection="Converging"/>', [Id]).

edge_xml(f(Id, S, T, ''), Xml) :- !,
    format(atom(Xml), '    <sequenceFlow id="~w" sourceRef="~w" targetRef="~w"/>', [Id, S, T]).
edge_xml(f(Id, S, T, L), Xml) :-
    xml_esc(L, LE),
    format(atom(Xml), '    <sequenceFlow id="~w" name="~w" sourceRef="~w" targetRef="~w"/>', [Id, LE, S, T]).

%  "<verb> <object> to|from <counterpart>", underscores kept so intake reads each
%  as one token (an object named like "proof_of_delivery" stays whole).
task_name(V, O, X, Name) :-
    ( memberchk(V, [receive, pick_up, import]) -> P = from ; P = to ),
    (   ( X == '' ; \+ atom(X) ) -> format(atom(Name), '~w ~w', [V, O])
    ;   format(atom(Name), '~w ~w ~w ~w', [V, O, P, X])
    ).

xml_esc(A0, E) :-
    format(atom(A), '~w', [A0]),
    atomic_list_concat(P1, '&', A), atomic_list_concat(P1, '&amp;', A1),
    atomic_list_concat(P2, '<', A1), atomic_list_concat(P2, '&lt;', A2),
    atomic_list_concat(P3, '>', A2), atomic_list_concat(P3, '&gt;', A3),
    atomic_list_concat(P4, '"', A3), atomic_list_concat(P4, '&quot;', E).

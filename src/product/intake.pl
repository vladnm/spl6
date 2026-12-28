% intake.pl — real-work intake: four formats into one validated workspace process
%
% Phase XVII / R1 (docs/sempl_next_steps.md "Phase XVII — Real-Work Readiness").
% A person brings a process in the form they already have it; intake turns it into
% validated action/7 (+ exclusive_branch/2) terms in an isolated WORKSPACE value.
% Nothing is consulted into process_library/ and nothing is asserted anywhere: the
% corpus, and every result locked on it, is untouched by construction.
%
% FORMATS
%   table   CSV step table, header row required. Columns (case-insensitive):
%             id, verb, actor, object            required
%             tool, input, result                optional (defaults: tool = actor,
%                                                input = actor, result = Object:state)
%             branch                             optional: "Gate | Label | L1,L2,..."
%                                                on arm rows (every arm label in
%                                                order, so empty arms survive), plus
%                                                " | loop_back(Step)" on a rework
%                                                arm's last row (as export.pl writes)
%           An id that is already a valid atom ([a-z0-9_]+) is kept exactly.
%           Free-text cells are normalised to snake_case atoms.
%   bpmn    BPMN 2.0 XML. tasks -> steps (verb + object [+ counterpart] from the
%           task name, e.g. "Send invoice to customer"); lanes / pools -> actors;
%           sequence + message flows -> order; exclusive split gateways ->
%           exclusive_branch/2 (first outgoing flow = primary arm). Elements with no
%           mapping are listed in the diagnostics, never silently dropped. When a
%           task or split gateway carries <documentation>sempl: k=v; ...</documentation>
%           (as export.pl writes), tool=, result= and gate= are read from it; a
%           sequence flow named "loop back to <step>" is a rework loop: it is kept
%           out of the ordering and becomes loop_back(Step) at the end of its arm.
%   text    A procedure in prose, translated by an LLM into action/7 under the same
%           per-step validation; the reply is recorded for replay.
%   events  CSV event log (case, activity, timestamp[, resource][, outcome]) ->
%           observed(Case, StepId, Result) traces for outcome symmetry. Activities
%           are mapped to steps by id, an explicit mapping, or verb+object; an
%           unmapped activity is a candidate missing step.
%
% VERBS. A verb must be registered (cnl_ontology:verb_pattern/2) or a registered
% synonym (cnl_ontology:synonym/2); otherwise intake reports the row/task and the
% nearest registered verbs. Verbs are the bounded vocabulary the whole engine is
% built on — intake never mints one.
%
% DIAGNOSTICS are error(Where, What) and warning(Where, What); Where names the
% row and column (table, events) or the element id (bpmn) or the step (text).
% Any error -> no workspace.
%
% Exported predicates:
%   intake/3             +Spec, -Workspace, -Diagnostics
%                        Spec = table(File) | bpmn(File) | text(File, Adapter)
%                        Workspace = workspace(Name, Structured, Source)
%   intake_events/4      +File, +Structured, -Trace, -Diagnostics
%   resolve_verb/3       +Raw, -Verb, -How           How = exact | synonym(Raw)
%   snake/2              +Text, -Atom

:- module(intake, [
    intake/3,
    intake_events/4,
    resolve_verb/3,
    snake/2
]).
:- use_module('../sempl_paths').

:- use_module(sempl_data(cnl_ontology), [verb_pattern/2, synonym/2]).
:- use_module(sempl(llm_adapter), [llm_text_completion/2]).
:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(library(csv)).
:- use_module(library(sgml)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).

max_text_steps(200).

% ===========================================================================
% 0. Shared normalisation
% ===========================================================================

%! snake(+Text, -Atom) is det.
%  "Accounts Payable" -> accounts_payable; keeps [a-z0-9_].
snake(Text, Atom) :-
    ( atom(Text) -> atom_string(Text, S0) ; number(Text) -> number_string(Text, S0) ; S0 = Text ),
    string_lower(S0, S1),
    string_codes(S1, Cs0),
    maplist(snake_code, Cs0, Cs1),
    exclude(==(0), Cs1, Cs2),
    atom_codes(A0, Cs2),
    atomic_list_concat(Parts0, '_', A0),
    exclude(==(''), Parts0, Parts),
    atomic_list_concat(Parts, '_', Atom).

snake_code(C, C) :- ( code_type(C, lower) ; code_type(C, digit) ), !.
snake_code(0'_, 0'_) :- !.
snake_code(C, 0'_) :- code_type(C, space), !.
snake_code(0'-, 0'_) :- !.
snake_code(0':, 0'_) :- !.
snake_code(_, 0).

%! resolve_verb(+Raw, -Verb, -How) is semidet.
resolve_verb(Raw, Verb, How) :-
    snake(Raw, V),
    (   verb_pattern(V, _) -> Verb = V, How = exact
    ;   synonym(Canon, V), verb_pattern(Canon, _) -> Verb = Canon, How = synonym(V)
    ).

%  Nearest registered verbs by edit distance (<= 3), best first, at most 3.
verb_suggestions(Raw, Sugs) :-
    snake(Raw, V),
    findall(D-P, ( verb_pattern(P, _), edit_distance(V, P, D), D =< 3 ), Ps0),
    keysort(Ps0, Ps), pairs_values(Ps, Vs0), list_to_set(Vs0, Vs),
    ( length(Vs, N), N > 3 -> length(Sugs, 3), append(Sugs, _, Vs) ; Sugs = Vs ).

edit_distance(A, B, D) :-
    atom_codes(A, As), atom_codes(B, Bs),
    length(Bs, LB), numlist(0, LB, Row0),
    foldl(ed_row(Bs), As, Row0-0, Row-_), last(Row, D).
ed_row(Bs, C, Prev-I0, Row-I) :-
    I is I0 + 1,
    ed_cells(Bs, C, Prev, I, Row).
ed_cells(Bs, C, [P0 | Ps], I, [I | Rest]) :-
    ed_cells_(Bs, C, P0, Ps, I, Rest).
ed_cells_([], _, _, [], _, []).
ed_cells_([B | Bs], C, Diag, [Up | Ps], Left, [V | Vs]) :-
    ( B =:= C -> Cost = 0 ; Cost = 1 ),
    V is min(min(Up + 1, Left + 1), Diag + Cost),
    ed_cells_(Bs, C, Up, Ps, V, Vs).

%  Result state for a verb: a small participle table, else verb + ed.
verb_state(generate, generated).  verb_state(send, sent).        verb_state(receive, received).
verb_state(approve, approved).    verb_state(review, reviewed).  verb_state(record, recorded).
verb_state(store, stored).        verb_state(pay, paid).         verb_state(deliver, delivered).
verb_state(ship, shipped).        verb_state(transfer, transferred). verb_state(notify, notified).
verb_state(compare, compared).    verb_state(inspect, inspected). verb_state(monitor, monitored).
verb_state(archive, archived).    verb_state(discard, discarded). verb_state(confirm, confirmed).
verb_state(authorize, authorized). verb_state(activate, activated). verb_state(detect, detected).
state_for(V, S) :- ( verb_state(V, S0) -> S = S0 ; atom_concat(V, ed, S) ).

default_result(Verb, Object, Result) :-
    state_for(Verb, S), atomic_list_concat([Object, ':', S], Result).

normalise_result(Raw, Object, Verb, Result) :-
    (   ( Raw == '' ; Raw == "" )
    ->  default_result(Verb, Object, Result)
    ;   ( atom(Raw) -> RA = Raw ; atom_string(RA, Raw) ),
        (   sub_atom(RA, B, 1, A, ':')
        ->  sub_atom(RA, 0, B, _, O0), sub_atom(RA, _, A, 0, S0),
            snake(O0, O), snake(S0, S), atomic_list_concat([O, ':', S], Result)
        ;   snake(RA, S), atomic_list_concat([Object, ':', S], Result)
        )
    ).

% ===========================================================================
% 1. Dispatch
% ===========================================================================

%! intake(+Spec, -Workspace, -Diagnostics) is det.
%  Workspace = workspace(Name, Structured, Source) | none (when any error).
intake(Spec, Workspace, Diags) :-
    catch(once(intake_(Spec, Workspace0, Diags0)), E,
          ( Workspace0 = none, Diags0 = [error(file, exception(E))] )),
    (   member(D, Diags0), is_error(D) -> Workspace = none ; Workspace = Workspace0 ),
    Diags = Diags0.

%  Errors are error(Where, What) or error(row(N), column(C), What) (tables).
is_error(error(_, _)).
is_error(error(_, _, _)).

intake_(table(File), workspace(Name, Actions, table(File)), Diags) :-
    file_base(File, Name),
    intake_table(File, Actions, Diags).
intake_(bpmn(File), workspace(Name, Structured, bpmn(File)), Diags) :-
    file_base(File, Name),
    intake_bpmn(File, Structured, Diags).
intake_(text(File, Adapter), workspace(Name, Actions, text(File)), Diags) :-
    file_base(File, Name),
    intake_text(File, Adapter, Actions, Diags).

file_base(File, Name) :-
    file_base_name(File, B), file_name_extension(Base, _, B), snake(Base, Name).

% ===========================================================================
% 2. Step table (CSV)
% ===========================================================================

intake_table(File, Actions, Diags) :-
    csv_read_file(File, Rows0, [convert(false), strip(true)]),
    (   Rows0 = [Header | Rows]
    ->  Header =.. [_ | Hs0], maplist(snake, Hs0, Hs),
        findall(C, ( member(C, [id, verb, actor, object]), \+ memberchk(C, Hs) ), Missing),
        (   Missing \== []
        ->  Actions = [], Diags = [error(header, missing_columns(Missing))]
        ;   table_rows(Rows, Hs, 2, [], Rowed, D0),
            table_branches(Rowed, Actions, D1),
            append(D0, D1, Diags)
        )
    ;   Actions = [], Diags = [error(file, empty_table)]
    ).

table_rows([], _, _, _, [], []).
table_rows([Row | Rows], Hs, N, SeenIds, Acts, Diags) :-
    Row =.. [_ | Cells],
    (   forall(member(C, Cells), ( C == '' ; C == "" ))
    ->  Acts = Acts1, Diags = Diags1, Seen1 = SeenIds          % blank line
    ;   table_row(Hs, Cells, N, SeenIds, Act, D0),
        cell(Hs, Cells, branch, B),
        ( Act == none -> Acts = Acts1, Seen1 = SeenIds
        ; Acts = [r(N, Act, B) | Acts1], Act = action(Id, _, _, _, _, _, _), Seen1 = [Id | SeenIds] ),
        append(D0, Diags1, Diags)
    ),
    N1 is N + 1,
    table_rows(Rows, Hs, N1, Seen1, Acts1, Diags1).

cell(Hs, Cells, Col, V) :-
    ( nth1(I, Hs, Col), nth1(I, Cells, V0) -> V = V0 ; V = '' ).

table_row(Hs, Cells, N, Seen, Act, Diags) :-
    cell(Hs, Cells, id, Id0), cell(Hs, Cells, verb, V0), cell(Hs, Cells, actor, A0),
    cell(Hs, Cells, object, O0), cell(Hs, Cells, tool, T0), cell(Hs, Cells, input, I0),
    cell(Hs, Cells, result, R0),
    findall(error(row(N), column(Col), empty_required_cell),
            ( member(Col-V, [id-Id0, verb-V0, actor-A0, object-O0]), ( V == '' ; V == "" ) ),
            Empty),
    (   Empty \== []
    ->  Act = none, Diags = Empty
    ;   step_id(Id0, Id), snake(A0, A), snake(O0, O),
        ( (T0 == '' ; T0 == "") -> T = A ; snake(T0, T) ),
        ( (I0 == '' ; I0 == "") -> I = A ; snake(I0, I) ),
        (   memberchk(Id, Seen)
        ->  Act = none, Diags = [error(row(N), column(id), duplicate_step_id(Id))]
        ;   resolve_verb(V0, V, How)
        ->  normalise_result(R0, O, V, R),
            Act = action(Id, V, A, T, O, I, R),
            ( How = synonym(S) -> Diags = [warning(row(N), column(verb), mapped_synonym(S, V))] ; Diags = [] )
        ;   verb_suggestions(V0, Sugs),
            Act = none,
            Diags = [error(row(N), column(verb), unknown_verb(V0, nearest(Sugs)))]
        )
    ).

%  An id that is already a valid atom is kept exactly (ctrl_send__p__approve__x
%  keeps its double underscores); anything else is normalised.
step_id(Id0, Id) :-
    ( atom(Id0) -> A = Id0 ; number(Id0) -> atom_number(A, Id0) ; atom_string(A, Id0) ),
    atom_codes(A, Cs),
    (   Cs \== [], forall(member(C, Cs), ( code_type(C, lower) ; code_type(C, digit) ; C =:= 0'_ ))
    ->  Id = A
    ;   snake(A, Id)
    ).

%  Rows with a branch cell become exclusive_branch/2 terms: consecutive rows of the
%  same gate form one branch, arms in the cell's declared label order.
table_branches([], [], []).
table_branches([r(_, A, B) | Rs], [A | As], Ds) :-
    blank(B), !, table_branches(Rs, As, Ds).
table_branches([r(N, A, B) | Rs], Out, Ds) :-
    (   branch_cell(B, G, L, Ls, Loop)
    ->  take_gate(Rs, G, Same, Rest, D0),
        findall(arm(L1, Acts), ( member(L1, Ls),
                                 findall(X, member(c(L1, X, _), [c(L, A, Loop) | Same]), Xs0),
                                 ( member(c(L1, _, loop_back(T)), [c(L, A, Loop) | Same]) -> append(Xs0, [loop_back(T)], Acts) ; Acts = Xs0 ) ),
                Arms),
        Out = [exclusive_branch(G, Arms) | Out1],
        table_branches(Rest, Out1, D1), append(D0, D1, Ds)
    ;   Out = [A | Out1],
        table_branches(Rs, Out1, D1),
        Ds = [error(row(N), column(branch), bad_branch_cell(B)) | D1]
    ).

take_gate([r(N, A, B) | Rs], G, [c(L, A, Loop) | Same], Rest, Ds) :-
    \+ blank(B), branch_cell(B, G1, L, _, Loop), G1 == G, !,
    take_gate(Rs, G, Same, Rest, Ds), N = N.
take_gate(Rs, _, [], Rs, []).

blank(B) :- ( B == '' ; B == "" ).

%  "Gate | Label | L1,L2,... [| loop_back(Step)]"
branch_cell(B, G, L, Ls, Loop) :-
    ( atom(B) -> BA = B ; atom_string(BA, B) ),
    atomic_list_concat(Fs0, '|', BA), maplist(trim_atom, Fs0, Fs),
    Fs = [GT, L, LsT | More],
    catch(term_to_atom(G, GT), _, fail), ground(G),
    atomic_list_concat(Ls, ',', LsT), memberchk(L, Ls),
    (   More == [] -> Loop = none
    ;   More = [LT], catch(term_to_atom(Loop, LT), _, fail), Loop = loop_back(_)
    ).

trim_atom(A, T) :- normalize_space(atom(T), A).

% ===========================================================================
% 3. BPMN 2.0
% ===========================================================================

task_type(task). task_type(userTask). task_type(serviceTask). task_type(sendTask).
task_type(receiveTask). task_type(manualTask). task_type(scriptTask). task_type(businessRuleTask).

flow_node_type(T) :- task_type(T).
flow_node_type(startEvent). flow_node_type(endEvent).
flow_node_type(intermediateThrowEvent). flow_node_type(intermediateCatchEvent).
flow_node_type(exclusiveGateway). flow_node_type(parallelGateway).
flow_node_type(inclusiveGateway). flow_node_type(eventBasedGateway).

ignorable(definitions). ignorable(collaboration). ignorable(participant). ignorable(process).
ignorable(laneSet). ignorable(lane). ignorable(flowNodeRef). ignorable(sequenceFlow).
ignorable(messageFlow). ignorable(documentation). ignorable(incoming). ignorable(outgoing).
ignorable(extensionElements). ignorable(dataObject). ignorable(dataObjectReference).
ignorable(dataInputAssociation). ignorable(dataOutputAssociation). ignorable(sourceRef).
ignorable(targetRef). ignorable(conditionExpression). ignorable('BPMNDiagram').
ignorable('BPMNPlane'). ignorable('BPMNShape'). ignorable('BPMNEdge'). ignorable('Bounds').
ignorable(waypoint). ignorable('BPMNLabel'). ignorable(textAnnotation). ignorable(association).
ignorable(text).

local_name(_NS:L, L) :- !.
local_name(L, L).

%  Flatten the DOM into el(Local, Attrs, ProcessId, Children) records.
dom_elements(DOM, Els) :- phrase(walk_dom(DOM, none), Els).
walk_dom([], _) --> [].
walk_dom([element(N, As, Cs) | Rest], P) -->
    { local_name(N, L),
      ( L == process, memberchk(id=Id, As) -> P1 = Id ; P1 = P ) },
    [el(L, As, P1, Cs)],
    walk_dom(Cs, P1),
    walk_dom(Rest, P).
walk_dom([_ | Rest], P) --> walk_dom(Rest, P).

attr(As, K, V) :- memberchk(K=V0, As), !, V = V0.

intake_bpmn(File, Structured, Diags) :-
    load_structure(File, DOM, [dialect(xmlns), space(remove)]),
    dom_elements(DOM, Els),
    % actors: lanes first, then the pool (participant) of the node's process
    findall(Node-Actor, ( member(el(lane, As, _, Cs), Els), attr(As, name, LN), snake(LN, Actor),
                          member(element(R, _, [Node]), Cs), local_name(R, flowNodeRef) ), LaneOf),
    findall(Proc-Actor, ( member(el(participant, As, _, _), Els), attr(As, processRef, Proc),
                          attr(As, name, PN), snake(PN, Actor) ), PoolOf),
    findall(n(Id, T, Name, Proc), ( member(el(T, As, Proc, _), Els), flow_node_type(T),
                                    attr(As, id, Id), ( attr(As, name, Name) -> true ; Name = '' ) ), Nodes),
    findall(f(Id, S, T, Lab), ( member(el(sequenceFlow, As, _, _), Els), attr(As, id, Id),
                                attr(As, sourceRef, S), attr(As, targetRef, T),
                                ( attr(As, name, Lab) -> true ; Lab = '' ) ), SeqFlows0),
    partition(loop_flow, SeqFlows0, LoopFlows, SeqFlows),
    findall(Id-KVs, ( member(el(_, As, _, Cs), Els), attr(As, id, Id), sempl_doc(Cs, KVs) ), Docs),
    findall(S-T, ( member(el(messageFlow, As, _, _), Els),
                   attr(As, sourceRef, S), attr(As, targetRef, T) ), MsgFlows),
    findall(warning(element(Id), unmapped(L)),
            ( member(el(L, As, _, _), Els), \+ flow_node_type(L), \+ ignorable(L),
              ( attr(As, id, Id) -> true ; Id = '?' ) ), Unmapped),
    % tasks -> actions
    findall(A-D, ( member(n(Id, T, Name, Proc), Nodes), task_type(T),
                   bpmn_task_action(Id, T, Name, Proc, LaneOf, PoolOf, MsgFlows, Nodes, A, D) ), TDs),
    findall(A, ( member(A-_, TDs), A \== none ), Acts),
    findall(Dg, ( member(_-Ds, TDs), member(Dg, Ds) ), TaskDiags),
    % order: topological over sequence + message flows (all nodes), tasks kept
    findall(S-T, member(f(_, S, T, _), SeqFlows), SE),
    append(SE, MsgFlows, Edges),
    findall(Id, member(n(Id, _, _, _), Nodes), NodeIds),
    (   topo(NodeIds, Edges, Order)
    ->  OrderDiags = []
    ;   Order = NodeIds, OrderDiags = [warning(flows, cycle_in_flows_document_order_used)]
    ),
    findall(A, ( member(N, Order), member(A, Acts), A = action(N, _, _, _, _, _, _) ), Linear),
    % exclusive split gateways -> exclusive_branch/2
    findall(G, ( member(n(G, exclusiveGateway, _, _), Nodes),
                 aggregate_all(count, member(f(_, G, _, _), SeqFlows), K), K >= 2 ), Splits),
    foldl(apply_split(SeqFlows, MsgFlows, Nodes), Splits, Linear-[], Structured0-BranchDiags),
    bpmn_post(Structured0, Docs, LoopFlows, Structured),
    append([TaskDiags, Unmapped, OrderDiags, BranchDiags], Diags).

bpmn_task_action(Id, Type, Name, Proc, LaneOf, PoolOf, MsgFlows, Nodes, Action, Diags) :-
    (   memberchk(Id-Actor, LaneOf) -> true
    ;   memberchk(Proc-Actor, PoolOf) -> true
    ;   Actor = actor
    ),
    split_string(Name, " \t\n", ".,;:!?()\"'", Ws0),
    exclude(==(""), Ws0, Ws1), maplist(string_lower, Ws1, Ws),
    (   Ws = [W0 | Rest], resolve_verb(W0, V, How)
    ->  Tokens = Rest
    ;   Type == sendTask -> V = send, How = by_task_type, Tokens = Ws
    ;   Type == receiveTask -> V = receive, How = by_task_type, Tokens = Ws
    ;   V = none
    ),
    (   V == none
    ->  Action = none,
        ( Ws = [W | _] -> true ; W = '' ),
        verb_suggestions(W, Sugs),
        Diags = [error(element(Id), unknown_verb(W, task_name(Name), nearest(Sugs)))]
    ;   exclude(article, Tokens, T1),
        (   append(ObjW, [P | AuxW], T1), preposition(P)
        ->  true
        ;   ObjW = T1, AuxW = []
        ),
        atomic_list_concat(ObjW, ' ', ObjS), snake(ObjS, Obj0),
        atomic_list_concat(AuxW, ' ', AuxS), snake(AuxS, Aux0),
        ( Obj0 == '' -> Obj = Id ; Obj = Obj0 ),
        counterpart(Id, V, Aux0, Actor, MsgFlows, Nodes, LaneOf, PoolOf, Aux),
        default_result(V, Obj, R),
        Action = action(Id, V, Actor, Actor, Obj, Aux, R),
        D1 = [ warning(element(Id), mapped_synonym(S, V)) | [] ],
        ( How = synonym(S) -> Diags = D1 ; Diags = [] ),
        ( Obj0 == '' -> true ; true )
    ).

%  A sequence flow named "loop back to <step>" (export.pl's rework loop).
loop_flow(f(_, _, _, Lab)) :- atom(Lab), sub_atom(Lab, 0, _, _, 'loop back to ').

%  <documentation>sempl: k=v; k=v</documentation> -> [k-v, ...]
sempl_doc(Cs, KVs) :-
    member(element(DN, _, [Text]), Cs), local_name(DN, documentation),
    ( atom(Text) -> T = Text ; atom_string(T, Text) ),
    atom_concat('sempl:', Body, T), !,
    atomic_list_concat(Parts, ';', Body),
    findall(K-V, ( member(P, Parts), sub_atom(P, B, 1, A, '='),
                   sub_atom(P, 0, B, _, K0), sub_atom(P, _, A, 0, V0),
                   trim_atom(K0, K), trim_atom(V0, V) ), KVs).

%  Apply documented tool/result and gate identity; attach loop_back/1 to the arm
%  that ends at a loop flow's source.
bpmn_post([], _, _, []).
bpmn_post([action(I, V, A, T0, O, X, R0) | Rest], Docs, Loops, [action(I, V, A, T, O, X, R) | Out]) :- !,
    (   memberchk(I-KVs, Docs)
    ->  ( memberchk(tool-T, KVs) -> true ; T = T0 ), ( memberchk(result-R, KVs) -> true ; R = R0 )
    ;   T = T0, R = R0
    ),
    bpmn_post(Rest, Docs, Loops, Out).
bpmn_post([exclusive_branch(GW, Arms0) | Rest], Docs, Loops, [exclusive_branch(G, Arms) | Out]) :- !,
    (   memberchk(GW-KVs, Docs), memberchk(gate-GT, KVs), catch(term_to_atom(G, GT), _, fail), ground(G)
    ->  true
    ;   G = GW
    ),
    findall(arm(L, As), ( member(arm(L, As0), Arms0), bpmn_post(As0, Docs, Loops, As1),
                          (   last(As1, action(Z, _, _, _, _, _, _)), memberchk(f(_, Z, LT, _), Loops)
                          ->  append(As1, [loop_back(LT)], As)
                          ;   As = As1 ) ), Arms),
    bpmn_post(Rest, Docs, Loops, Out).
bpmn_post([X | Rest], Docs, Loops, [X | Out]) :- bpmn_post(Rest, Docs, Loops, Out).

article(W) :- memberchk(W, ["a", "an", "the"]).
preposition(W) :- memberchk(W, ["to", "from", "for", "with", "by", "into", "on", "via", "through"]).

%  The counterpart (AuxObject): named in the task ("... to supplier"), else the actor
%  at the other end of the task's message flow, else the actor itself.
counterpart(_, _, Aux0, _, _, _, _, _, Aux0) :- Aux0 \== '', !.
counterpart(Id, _, _, _, MsgFlows, Nodes, LaneOf, PoolOf, Aux) :-
    ( memberchk(Id-Other, MsgFlows) ; memberchk(Other-Id, MsgFlows) ),
    node_actor(Other, Nodes, LaneOf, PoolOf, Aux), !.
counterpart(_, _, _, Actor, _, _, _, _, Actor).

node_actor(N, _, LaneOf, _, A) :- memberchk(N-A, LaneOf), !.
node_actor(N, Nodes, _, PoolOf, A) :- memberchk(n(N, _, _, P), Nodes), memberchk(P-A, PoolOf), !.

%! topo(+Nodes, +Edges, -Order) is semidet.  Kahn, ties by document order.
topo([], _, []) :- !.
topo(Nodes, Edges, [N | Order]) :-
    member(N, Nodes),
    \+ ( member(S-N, Edges), memberchk(S, Nodes) ), !,
    selectchk(N, Nodes, Rest),
    topo(Rest, Edges, Order).

%  Replace the tasks of a split gateway's arms (up to the join) with one
%  exclusive_branch(Gateway, [arm(Label, Actions), ...]) at the position of the
%  first arm task. First outgoing flow = primary arm.
apply_split(SeqFlows, MsgFlows, Nodes, G, Lin0-D0, Lin-D) :-
    findall(L-T, ( member(f(_, G, T, L0), SeqFlows), ( L0 == '' -> L = T ; snake(L0, L) ) ), Outs),
    findall(Reach, ( member(_-T, Outs), reach_set(T, SeqFlows, Reach) ), Reaches0),
    % An arm that ends in a rework loop (its loop flow is kept out of SeqFlows) has
    % no way on to the end; the join is common to the arms that do.
    include(reaches_end(Nodes), Reaches0, Live),
    ( Live == [] -> Reaches = Reaches0 ; Reaches = Live ),
    (   Reaches = [R1 | Rs], foldl([R, A0, A]>>intersection(A0, R, A), Rs, R1, Common), Common \== []
    ->  join_node(Common, SeqFlows, Join)
    ;   Join = none
    ),
    findall(arm(L, ArmIds), ( member(L-T, Outs), arm_nodes(T, Join, SeqFlows, Ids0),
                              msg_only_followers(Ids0, SeqFlows, MsgFlows, Extra),
                              append(Ids0, Extra, ArmIds) ), Arms0),
    findall(arm(L, Acts), ( member(arm(L, Ids), Arms0),
                            findall(A, ( member(I, Ids), member(A, Lin0), A = action(I, _, _, _, _, _, _) ), Acts) ),
            Arms),
    findall(I, ( member(arm(_, Ids), Arms0), member(I, Ids) ), AllArmIds),
    (   AllArmIds == []
    ->  Lin = Lin0, D = D0
    ;   insert_branch(Lin0, AllArmIds, exclusive_branch(G, Arms), Lin),
        ( memberchk(n(G, _, GName, _), Nodes) -> true ; GName = '' ),
        D = [warning(element(G), branch(GName, labels(Ls))) | D0],
        findall(L, member(arm(L, _), Arms), Ls)
    ).

reaches_end(Nodes, Reach) :- member(E, Reach), memberchk(n(E, endEvent, _, _), Nodes), !.

%  Tasks reached ONLY by a message from an arm task (no incoming sequence flow)
%  belong to that arm — e.g. the counterpart's "receive dispute" on the mismatch path.
msg_only_followers(ArmIds, SeqFlows, MsgFlows, Extra) :-
    findall(T, ( member(S-T, MsgFlows), memberchk(S, ArmIds),
                 \+ member(f(_, _, T, _), SeqFlows), \+ memberchk(T, ArmIds) ), E0),
    sort(E0, Extra).

reach_set(Start, SeqFlows, Reach) :- reach_bfs([Start], [Start], SeqFlows, Reach).
reach_bfs([], Seen, _, Seen).
reach_bfs([X | Q], Seen, F, Reach) :-
    findall(Y, ( member(f(_, X, Y, _), F), \+ memberchk(Y, Seen) ), Ys0), sort(Ys0, Ys),
    append(Seen, Ys, Seen1), append(Q, Ys, Q1),
    reach_bfs(Q1, Seen1, F, Reach).

%  The join: a common node no other common node reaches first.
join_node(Common, F, Join) :-
    member(Join, Common),
    \+ ( member(O, Common), O \== Join, reach_set(O, F, R), memberchk(Join, R) ), !.

arm_nodes(Start, Join, F, Ids) :- arm_walk([Start], Join, F, [], Ids0), reverse(Ids0, Ids).
arm_walk([], _, _, Acc, Acc).
arm_walk([X | Q], Join, F, Acc, Ids) :-
    (   ( X == Join ; memberchk(X, Acc) )
    ->  arm_walk(Q, Join, F, Acc, Ids)
    ;   findall(Y, member(f(_, X, Y, _), F), Ys),
        append(Q, Ys, Q1),
        arm_walk(Q1, Join, F, [X | Acc], Ids)
    ).

insert_branch(Lin0, ArmIds, Branch, Lin) :-
    append(Before, [A | _], Lin0), A = action(I, _, _, _, _, _, _), memberchk(I, ArmIds), !,
    exclude(in_arm(ArmIds), Lin0, Rest),
    length(Before, K), length(Pre, K), append(Pre, Post, Rest),
    append(Pre, [Branch | Post], Lin).
in_arm(Ids, action(I, _, _, _, _, _, _)) :- memberchk(I, Ids).

% ===========================================================================
% 4. Plain text via an LLM (validated per step, recorded for replay)
% ===========================================================================
%  Adapter = adapter(live, [record(File)]) | adapter(replay, File) | adapter(none).

intake_text(File, Adapter, Actions, Diags) :-
    read_file_to_string(File, Text, []),
    (   Adapter == adapter(none)
    ->  Actions = [], Diags = [error(text, llm_required_for_text_intake)]
    ;   text_reply(Adapter, Text, Reply)
    ->  text_chain(Reply, Actions, Diags)
    ;   Actions = [], Diags = [error(text, no_llm_response)]
    ).

text_prompt(Text, Prompt) :-
    findall(V, verb_pattern(V, _), Vs0), sort(Vs0, Vs),
    format(atom(Prompt),
'Translate the procedure below into a list of process steps.\n\c
Each step is action(Id, Verb, Actor, Tool, Object, Counterpart, Result) where:\n\c
  Id is s1, s2, ... in order; Verb is ONE of: ~w;\n\c
  Actor is who acts; Tool is the system used (or the actor); Object is the thing acted on;\n\c
  Counterpart is who receives/sends it or the input it is made from (or the actor);\n\c
  Result is \'object:state\' (for example \'invoice:sent\').\n\c
All values are lowercase snake_case atoms. Use a separate send and receive step for every\n\c
hand-over between actors. Reply with EXACTLY one Prolog term chain([...]) and nothing else.\n\n\c
Procedure:\n~w', [Vs, Text]).

text_reply(adapter(replay, File), _, Reply) :- !,
    read_file_to_string(File, Reply, []).
text_reply(adapter(live, Options), Text, Reply) :-
    text_prompt(Text, Prompt),
    llm_text_completion(Prompt, Reply),
    (   memberchk(record(F), Options)
    ->  once(setup_call_cleanup(open(F, write, S), write(S, Reply), close(S)))
    ;   true
    ).

text_chain(Reply, Actions, Diags) :-
    (   sub_string(Reply, B, _, _, "chain("),
        sub_string(Reply, B, _, 0, Tail0),
        findall(I, sub_string(Tail0, I, 1, _, ")"), Is), last(Is, Last),
        Len is Last + 1, sub_string(Tail0, 0, Len, _, Tail),
        catch(term_string(chain(L), Tail), _, fail), is_list(L)
    ->  max_text_steps(Max), length(L, N),
        (   N > Max -> Actions = [], Diags = [error(text, oversized_chain(N))]
        ;   N =:= 0 -> Actions = [], Diags = [error(text, empty_chain)]
        ;   text_steps(L, 1, [], Actions, Diags)
        )
    ;   Actions = [], Diags = [error(text, unparseable_reply)]
    ).

%  A Result written unquoted (invoice:sent) is read by Prolog as the compound
%  :(invoice, sent); it is the same unambiguous object:state, so accept it.
result_atom(O:St, R) :- atom(O), atom(St), !, atomic_list_concat([O, ':', St], R).
result_atom(R, R).

text_steps([], _, _, [], []).
text_steps([S | Ss], N, Seen, Acts, Diags) :-
    N1 is N + 1,
    (   S = action(Id0, V0, A0, T0, O0, X0, R1),
        result_atom(R1, R0),
        maplist([X]>>( atom(X) ; string(X) ), [Id0, V0, A0, T0, O0, X0, R0])
    ->  maplist(snake, [Id0, A0, T0, O0, X0], [Id, A, T, O, X]),
        (   memberchk(Id, Seen)
        ->  Acts = Acts1, Diags = [error(step(N), duplicate_step_id(Id)) | Diags1], Seen1 = Seen
        ;   resolve_verb(V0, V, How)
        ->  normalise_result(R0, O, V, R),
            Acts = [action(Id, V, A, T, O, X, R) | Acts1], Seen1 = [Id | Seen],
            ( How = synonym(Sy) -> Diags = [warning(step(N), mapped_synonym(Sy, V)) | Diags1] ; Diags = Diags1 )
        ;   verb_suggestions(V0, Sugs),
            Acts = Acts1, Seen1 = Seen,
            Diags = [error(step(N), unknown_verb(V0, nearest(Sugs))) | Diags1]
        )
    ;   Acts = Acts1, Seen1 = Seen, Diags = [error(step(N), malformed_step) | Diags1]
    ),
    text_steps(Ss, N1, Seen1, Acts1, Diags1).

% ===========================================================================
% 5. Event log -> observed traces
% ===========================================================================

%! intake_events(+File, +Structured, -Trace, -Diagnostics) is det.
%  Trace = [observed(Case, StepId, Result), ...] in case, then timestamp order.
%  Diagnostics carry unmapped activities as warning(activity(Name), unmapped(Count)).
intake_events(File, Structured, Trace, Diags) :-
    once(intake_events_(File, Structured, Trace, Diags)).

intake_events_(File, Structured, Trace, Diags) :-
    flatten_process_actions(Structured, Primary),
    all_struct_actions(Structured, All0), append(Primary, All0, All1), list_to_set(All1, Acts),
    csv_read_file(File, Rows0, [convert(false), strip(true)]),
    (   Rows0 = [Header | Rows]
    ->  Header =.. [_ | Hs0], maplist(snake, Hs0, Hs),
        findall(C, ( member(C, [case, activity, timestamp]), \+ memberchk(C, Hs) ), Missing),
        (   Missing \== []
        ->  Trace = [], Diags = [error(header, missing_columns(Missing))]
        ;   findall(ev(Case, TS, Step, Res, Act),
                    ( nth1(K, Rows, Row), Row =.. [_ | Cells],
                      cell(Hs, Cells, case, Case0), snake(Case0, Case),
                      cell(Hs, Cells, timestamp, TS),
                      cell(Hs, Cells, activity, Act0), atom_string(Act, Act0),
                      cell(Hs, Cells, outcome, Out0),
                      ( map_activity(Act, Acts, Step) -> event_result(Step, Out0, Acts, Res) ; Step = none, Res = none ),
                      K > 0 ),
                    Evs0),
            msort(Evs0, Evs),
            findall(observed(C, S, R), member(ev(C, _, S, R, _), Evs), T0),
            exclude([observed(_, none, _)]>>true, T0, Trace),
            findall(A, member(ev(_, _, none, _, A), Evs), Un0), msort(Un0, Un), clumped(Un, UnC),
            findall(warning(activity(A), unmapped(N)), member(A-N, UnC), Diags)
        )
    ;   Trace = [], Diags = [error(file, empty_event_log)]
    ).

all_struct_actions(S, Acts) :- phrase(sa(S), Acts).
sa([]) --> [].
sa([A | R]) --> ( { A = action(_, _, _, _, _, _, _) } -> [A]
               ; { A = exclusive_branch(_, Arms) } -> sa_arms(Arms) ; [] ), sa(R).
sa_arms([]) --> [].
sa_arms([arm(_, As) | R]) --> sa(As), sa_arms(R).

%  Activity -> step: an exact step id, else verb + object (all object tokens
%  present, unique step).
map_activity(Act, Acts, Step) :-
    snake(Act, A), memberchk(action(A, _, _, _, _, _, _), Acts), !, Step = A.
map_activity(Act, Acts, Step) :-
    split_string(Act, " \t", ".,;:", Ws0), exclude(==(""), Ws0, Ws1), maplist(string_lower, Ws1, Ws),
    Ws = [W0 | Rest], resolve_verb(W0, V, _),
    exclude(article, Rest, R1),
    atomic_list_concat(R1, ' ', ObjS), snake(ObjS, Obj),
    findall(Id, member(action(Id, V, _, _, Obj, _, _), Acts), [Step]).

event_result(Step, Out0, Acts, Res) :-
    memberchk(action(Step, _, _, _, O, _, R), Acts),
    (   ( Out0 == '' ; Out0 == "" )
    ->  Res = R
    ;   atom_string(OA, Out0),
        (   sub_atom(OA, _, _, _, ':')
        ->  normalise_result(OA, O, none, Res)
        ;   snake(OA, S), atomic_list_concat([O, ':', S], Res)
        )
    ).

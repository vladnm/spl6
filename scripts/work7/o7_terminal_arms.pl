% o7_terminal_arms.pl — Work 7 O-7: terminal arms and the D1 dependency check.
%
%   swipl scripts/work7/o7_terminal_arms.pl  -> records/work7/o7/results.md (+ intact.tsv, seeded.tsv)
%
% Claim-spec: docs/sempl_next_steps.md, "O-7 claim-spec" (2026-11-15), with one amendment
% recorded before this run: the producer seed MOVES the producing step after its first
% dependent instead of deleting it (a deleted sole producer makes the object external,
% which D1 exempts by design).
:- use_module('../../src/sempl_paths').
:- use_module(sempl(slot_types)).
:- use_module(sempl(process_library_registry), [available_processes/1, process_structured_actions/2, process_module/2]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(library(readutil)).

branched(D, S) :- available_processes(Ds), member(D, Ds), catch(process_structured_actions(D, S), _, fail),
    memberchk(exclusive_branch(_, _), S).

% --- the second route: paths and D1 from the process module's own facts --------------

r2_paths(D, Ps) :-
    process_module(D, M), M:main_sequence_ids(Ids),
    findall(P, r2_path(D, M, Ids, P), Ps).

r2_path(_, _, [], []).
r2_path(D, M, [branch(G)|T], P) :- !,
    M:process_branch(G, _, Labels), member(L, Labels), M:branch_arm_steps(G, L, SIds),
    findall(S, ( member(Id, SIds), r2_step(M, Id, S) ), PA),
    (   slot_types:terminal_arm(D, G, L) -> P = PA
    ;   r2_path(D, M, T, PT), append(PA, PT, P)
    ).
r2_path(D, M, [Id|T], [S|PT]) :- r2_step(M, Id, S), r2_path(D, M, T, PT).

r2_step(M, Id, s(Id, V, O, X)) :- M:normalized_step(Id, V, _, _, O, X, _).

r2_d1(D, Vs) :-
    process_module(D, M), M:main_sequence_ids(Ids),
    findall(P, r2_path_all(M, Ids, P), All),
    findall(O, ( member(P, All), member(s(_, V, O, _), P), r2_intro(V) ), Pr0), sort(Pr0, Prod),
    r2_paths(D, Ps),
    findall(d1(Id, Dep, K), ( member(P, Ps), nth1(I, P, s(Id, V, O, X)),
                              r2_dep(V, O, X, Dep, K), atom(Dep), Dep \== none, memberchk(Dep, Prod),
                              \+ slot_types:party(D, Dep),
                              \+ ( nth1(J, P, s(_, V2, Dep, _)), J < I, r2_intro(V2) ) ), V0),
    sort(V0, Vs).

r2_path_all(_, [], []).
r2_path_all(M, [branch(G)|T], P) :- !,
    M:process_branch(G, _, Labels), member(L, Labels), M:branch_arm_steps(G, L, SIds),
    findall(S, ( member(Id, SIds), r2_step(M, Id, S) ), PA), r2_path_all(M, T, PT), append(PA, PT, P).
r2_path_all(M, [Id|T], [S|PT]) :- r2_step(M, Id, S), r2_path_all(M, T, PT).

r2_intro(V) :- verb_pattern(V, _), slot_types:first_use(V).
r2_dep(V, _, X, X, input) :- verb_pattern(V, creation).
r2_dep(V, O, _, O, object) :- verb_pattern(V, _), \+ slot_types:first_use(V).

% --- seeds -------------------------------------------------------------------------

%  Producer seed (run 3; runs 1-2 below). In arm (G, L): the first step that depends on an
%  object the arm introduces, moved to just before the arm's first introducer of that
%  object; eligible only when no step before the gate introduces it on any path. Expected:
%  exactly d1 at the moved dependent.
%  Run 1 moved the producer after its first dependent, but another introducer lay in
%  between (D1 rightly silent, 0/6). Run 2 required none in between: no arm qualifies
%  (every arm creates, then sends and receives the object), 0 seeds.
producer_seed(D, S, G, L, Id, O, Dep, S2) :-
    once(append(Pre, [exclusive_branch(G, Arms)|_], S)), member(arm(L, A), Arms),
    process_paths(Pre, PrePaths),
    nth1(I, A, action(Id, V, _, _, O, _, _)), atom(O), verb_pattern(V, _), slot_types:first_use(V),
    \+ slot_types:party(D, O),
    \+ ( nth1(K, A, action(_, VK, _, _, O, _, _)), K < I, verb_pattern(VK, _), slot_types:first_use(VK) ),
    \+ ( member(PP, PrePaths), member(action(_, VP, _, _, O, _, _), PP), verb_pattern(VP, _), slot_types:first_use(VP) ),
    nth1(J, A, DS), DS = action(Dep, VJ, _, _, OJ, XJ, _), J > I, once(slot_types:dep_of(VJ, OJ, XJ, O, _)), !,
    nth1(J, A, _, Rest), I1 is I - 1, length(P0, I1), append(P0, P1, Rest), append(P0, [DS|P1], A2),
    maplist(swap(G, L, A2), S, S2).
swap(G, L, A2, exclusive_branch(G, Arms), exclusive_branch(G, Arms2)) :- !, maplist(swap1(L, A2), Arms, Arms2).
swap(_, _, _, X, X).
swap1(L, A2, arm(L0, A0), arm(L0, A1)) :- ( L0 == L -> A1 = A2 ; A1 = A0 ).

main :-
    findall(D, branched(D, _), Ds),
    % intact, both routes
    findall(D-V, ( member(D, Ds), dependency_violations(D, V) ), R1),
    findall(D-V, ( member(D, Ds), r2_d1(D, V) ), R2),
    % the terminal cure, sandboxed: each non-primary arm declared terminal in turn
    findall(cure(D, G, L, Closed, Appeared),
            ( member(D, Ds), once(process_structured_actions(D, S)), member(exclusive_branch(G, [_|Arms]), S), member(arm(L, _), Arms),
              memberchk(D-V0, R1),
              with_terminal_override(D, [G-L], on, ( dependency_violations(D, V1), r2_d1(D, W1) )),
              ( V1 == W1 -> true ; format("route disagreement under ~w ~w ~w~n", [D, G, L]) ),
              subtract(V0, V1, Closed), subtract(V1, V0, Appeared) ), Cures),
    % producer seeds
    findall(seed(D, G, L, Id, O, Dep, Hit, New, R2Agree),
            ( member(D, Ds), once(process_structured_actions(D, S)), member(exclusive_branch(G, Arms), S), member(arm(L, _), Arms),
              producer_seed(D, S, G, L, Id, O, Dep, S2),
              dependency_violations(D, S, V0), dependency_violations(D, S2, V1), subtract(V1, V0, New),
              ( memberchk(d1(Dep, O, _), New) -> Hit = 1 ; Hit = 0 ),
              ( forall(member(d1(_, O2, _), New), O2 == O) -> R2Agree = only_object ; R2Agree = other_objects ) ), Seeds),
    sempl_path('records/work7/o7', Dir), make_directory_path(Dir),
    sempl_path('records/work7/o7/intact.tsv', IF),
    setup_call_cleanup(open(IF, write, IS),
        ( format(IS, "domain\tstep\tdepends_on\tkind~n", []),
          forall(( member(D-V, R1), member(d1(I, O, K), V) ), format(IS, "~w\t~w\t~w\t~w~n", [D, I, O, K])) ), close(IS)),
    sempl_path('records/work7/o7/seeded.tsv', SF),
    setup_call_cleanup(open(SF, write, SS),
        ( format(SS, "domain\tgate\tarm\tmoved_step\tobject\tdependent\trecalled\tnew_findings\tonly_that_object~n", []),
          forall(member(seed(D, G, L, Id, O, Dep, H, N, A), Seeds), ( length(N, NN), format(SS, "~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w~n", [D, G, L, Id, O, Dep, H, NN, A]) )) ),
        close(SS)),
    sempl_path('records/work7/o7/results.md', F),
    setup_call_cleanup(open(F, write, Out),
      ( format(Out, "# O-7 results (generated by scripts/work7/o7_terminal_arms.pl)~n~n## Intact library: D1 findings~n~n", []),
        forall(member(D-V, R1), ( length(V, N), format(Out, "- ~w: ~w ~w~n", [D, N, V]) )),
        ( R1 == R2 -> format(Out, "~nSecond route (process-file facts): **agrees** on all ~w branched processes.~n", [3]) ; format(Out, "~n**Second route DISAGREES:** ~w~n", [R2]) ),
        format(Out, "~n## Terminal cure (sandbox: each non-primary arm declared terminal in turn)~n~n| process | gate | arm | D1 closed | D1 appeared |~n|---|---|---|---|---|~n", []),
        forall(member(cure(D, G, L, C, A), Cures), format(Out, "| ~w | ~w | ~w | ~w | ~w |~n", [D, G, L, C, A])),
        length(Seeds, NS), aggregate_all(sum(H), member(seed(_, _, _, _, _, _, H, _, _), Seeds), NH),
        aggregate_all(count, member(seed(_, _, _, _, _, _, _, _, only_object), Seeds), NO),
        format(Out, "~n## Producer seeds (the first dependent moved before the arm's first introducer, per arm)~n~n~w arms seeded: the dependent recalled in **~w/~w**; new findings only about the moved object in **~w/~w**.~n~n| process | gate | arm | moved | object | dependent | recalled | new |~n|---|---|---|---|---|---|---|---|~n", [NS, NH, NS, NO, NS]),
        forall(member(seed(D, G, L, Id, O, Dep, H, N, _), Seeds), ( length(N, NN), format(Out, "| ~w | ~w | ~w | ~w | ~w | ~w | ~w | ~w |~n", [D, G, L, Id, O, Dep, H, NN]) )) ),
      close(Out)),
    read_file_to_string(F, T, []), write(T).
:- initialization(main, main).

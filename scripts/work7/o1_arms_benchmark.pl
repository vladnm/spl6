% o1_arms_benchmark.pl — Work 7 O-1: the seeded benchmark on non-primary branch arms.
%
%   swipl scripts/work7/o1_arms_benchmark.pl  -> records/work7/o1/benchmark.md, .tsv, intact.tsv
%
% Claim-spec: docs/sempl_next_steps.md, "O-1 claim-spec" (2026-11-15). For each branched
% process, each non-primary arm and each rule T1..T9: one deterministic mutation of the
% first eligible step OF THAT ARM, with B2's eligibility (scripts/work7/b2_benchmark.pl)
% restricted to the arm. The arm is taken on a path whose other gates take their first arm.
% The mutated arm replaces the arm in the structured actions. Scored by
% slot_violations_all_paths/3 (recall, precision); the primary-path checker runs on the
% same seeds for comparison.
:- use_module('../../src/sempl_paths').
:- use_module(sempl(slot_types)).
:- use_module(sempl(process_library_registry), [available_processes/1, process_structured_actions/2, process_module/2]).
:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(library(readutil)).

rules([t1, t2, t3, t4, t5, t6, t7, t8, t9]).

branched(D, S) :- available_processes(Ds), member(D, Ds), catch(process_structured_actions(D, S), _, fail),
    memberchk(exclusive_branch(_, _), S).

%  The non-primary arms: (gate, label, the arm's actions).
alt_arm(S, G, L, A) :- member(exclusive_branch(G, [_|Arms]), S), member(arm(L, A), Arms).

%  The path taking arm L at gate G, the first arm elsewhere; and the arm's position in it.
path_with(S, G, L, P) :- foldl(step_with(G, L), S, [], Rev), reverse(Rev, P0), append(P0, P).
step_with(G, L, exclusive_branch(G, Arms), Acc, [A|Acc]) :- !, memberchk(arm(L, A), Arms).
step_with(_, _, exclusive_branch(_, [arm(_, A)|_]), Acc, [A|Acc]) :- !.
step_with(_, _, X, Acc, [[X]|Acc]).

%  Replace arm L of gate G in the structured actions.
with_arm(S, G, L, A2, S2) :- maplist(swap_arm(G, L, A2), S, S2).
swap_arm(G, L, A2, exclusive_branch(G, Arms), exclusive_branch(G, Arms2)) :- !,
    maplist(swap_one(L, A2), Arms, Arms2).
swap_arm(_, _, _, X, X).
swap_one(L, A2, arm(L0, A0), arm(L0, A1)) :- ( L0 == L -> A1 = A2 ; A1 = A0 ).

entities_of(D, C, Es) :- process_module(D, M), findall(E, catch(M:process_entity(E, C), _, fail), Es0), sort(Es0, Es).
replace_nth(I, L, X, L2) :- nth1(I, L, _, R), nth1(I, L2, X, R).
first_use_index(Acts, O, I) :- nth1(I, Acts, action(_, _, _, _, O, _, _)), !.
in_arm(Ids, Id) :- memberchk(Id, Ids).

%! mutate(+Rule, +D, +ArmIds, +Acts, -Acts2, -Expected)  (B2's clauses, restricted to ArmIds)
mutate(t1, _, Ids, Acts, Acts2, v(t1, Id, verb(seeded_verb))) :-
    nth1(I, Acts, action(Id, _, A, T, O, X, R)), in_arm(Ids, Id), !,
    replace_nth(I, Acts, action(Id, seeded_verb, A, T, O, X, R), Acts2).
mutate(t2, D, Ids, Acts, Acts2, v(t2, Id, actor(Art, artifact))) :-
    entities_of(D, artifact, Arts),
    nth1(I, Acts, action(Id, V, A, T, O, X, R)), in_arm(Ids, Id), T \== A,
    member(Art, Arts), Art \== O, Art \== T, Art \== X, !,
    replace_nth(I, Acts, action(Id, V, Art, T, O, X, R), Acts2).
mutate(t3, D, Ids, Acts, Acts2, v(t3, Id, tool(P, individual_person))) :-
    entities_of(D, individual_person, Ps),
    nth1(I, Acts, action(Id, V, A, T, O, X, R)), in_arm(Ids, Id), T \== A,
    member(P, Ps), P \== A, !,
    replace_nth(I, Acts, action(Id, V, A, P, O, X, R), Acts2).
mutate(t4, D, Ids, Acts, Acts2, v(t4, Id, object(P, individual_person))) :-
    entities_of(D, individual_person, Ps), Ps = [P|_],
    nth1(I, Acts, action(Id, V, A, T, O, X, R)), in_arm(Ids, Id), atom(R),
    first_use_index(Acts, O, F), F < I,
    atomic_list_concat([O, St|_], ':', R), !,
    atomic_list_concat([P, St], ':', R2),
    replace_nth(I, Acts, action(Id, V, A, T, P, X, R2), Acts2).
mutate(t5, D, Ids, Acts, Acts2, v(t5, Id, counterpart(Art))) :-
    entities_of(D, artifact, Arts),
    nth1(I, Acts, action(Id, V, A, T, O, X, R)), in_arm(Ids, Id), verb_pattern(V, movement), X \== A,
    member(Art, Arts), Art \== A, !,
    replace_nth(I, Acts, action(Id, V, A, T, O, Art, R), Acts2).
mutate(t6, _, Ids, Acts, Acts2, v(t6, entity(seeded_untyped), untyped)) :-
    nth1(I, Acts, action(Id, V, A, _, O, X, R)), in_arm(Ids, Id), !,
    replace_nth(I, Acts, action(Id, V, A, seeded_untyped, O, X, R), Acts2).
mutate(t7, D, Ids, Acts, Acts, override(Art, v(t7, entity(Art), class(seeded_class)))) :-
    entities_of(D, artifact, Arts), member(Art, Arts),
    once(( member(action(Id, _, _, _, Art, _, _), Acts), in_arm(Ids, Id) )),
    \+ ( member(action(Id2, _, _, _, Art, _, _), Acts), \+ in_arm(Ids, Id2) ),
    \+ member(action(_, _, Art, _, _, _, _), Acts),
    \+ member(action(_, _, _, Art, _, _, _), Acts),
    \+ ( member(action(_, _, _, _, _, X, _), Acts), ( X == Art ; X = at(Art, _) ) ), !.
mutate(t8, _, Ids, Acts, Acts2, v(t8, Id, result(R2, O))) :-
    nth1(I, Acts, action(Id, V, A, T, O, X, R)), in_arm(Ids, Id), atom(R),
    atomic_list_concat([O, St|_], ':', R), !,
    atomic_list_concat([seeded_object, St], ':', R2),
    replace_nth(I, Acts, action(Id, V, A, T, O, X, R2), Acts2).
mutate(t9, D, Ids, Acts, Acts2, v(t9, UId, first_use(O, UV))) :-
    nth1(I, Acts, C), C = action(CId, CV, _, _, O, _, _), in_arm(Ids, CId), verb_pattern(CV, creation),
    first_use_index(Acts, O, I), \+ slot_types:party(D, O),
    once(( nth1(J, Acts, action(UId, UV, _, _, O, _, _)), J > I )), in_arm(Ids, UId),
    verb_pattern(UV, _), \+ slot_types:first_use(UV), !,
    nth1(I, Acts, _, Rest),
    J1 is J - 1, length(Pre, J1), append(Pre, Post, Rest), append(Pre, [C|Post], Acts2).

%  Run one seed: mutate the arm's steps on its path, put the mutated arm back.
run(D, S, G, L, A, Rule, Row) :-
    findall(Id, member(action(Id, _, _, _, _, _, _), A), Ids),
    path_with(S, G, L, P),
    slot_violations_all_paths(D, S, V0),
    flatten_process_actions(S, Prim0), slot_violations(D, Prim0, PV0),
    (   mutate(Rule, D, Ids, P, P2, Exp)
    ->  include(arm_step(Ids), P2, A2), with_arm(S, G, L, A2, S2),
        flatten_process_actions(S2, Prim2),
        (   Exp = override(E, ExpV)
        ->  with_class_override(D, E, seeded_class, ( slot_violations_all_paths(D, S2, V1), slot_violations(D, Prim2, PV1) ))
        ;   ExpV = Exp, slot_violations_all_paths(D, S2, V1), slot_violations(D, Prim2, PV1)
        ),
        subtract(V1, V0, New), length(New, NN), ( memberchk(ExpV, V1) -> Hit = 1 ; Hit = 0 ),
        subtract(PV1, PV0, PNew), ( memberchk(ExpV, PNew) -> PHit = 1 ; PHit = 0 ),
        Row = row(D, G, L, Rule, eligible, Hit, NN, PHit, ExpV, New)
    ;   Row = row(D, G, L, Rule, ineligible, 0, 0, 0, -, [])
    ).
arm_step(Ids, action(Id, _, _, _, _, _, _)) :- memberchk(Id, Ids).

main :-
    rules(Rs),
    findall(Row, ( branched(D, S), alt_arm(S, G, L, A), member(R, Rs), run(D, S, G, L, A, R, Row) ), Rows),
    sempl_path('records/work7/o1', Dir), make_directory_path(Dir),
    sempl_path('records/work7/o1/benchmark.tsv', TF),
    setup_call_cleanup(open(TF, write, T),
        ( format(T, "domain\tgate\tarm\trule\tstatus\trecalled\tnew_findings\tprimary_checker_recalled\texpected\tnew~n", []),
          forall(member(row(A1, B, C, E, F, H, I, J, K, Lx), Rows), format(T, "~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w\t~q\t~q~n", [A1, B, C, E, F, H, I, J, K, Lx])) ),
        close(T)),
    sempl_path('records/work7/o1/benchmark.md', MF),
    setup_call_cleanup(open(MF, write, M),
      ( format(M, "# O-1 seeded benchmark on non-primary branch arms (generated by scripts/work7/o1_arms_benchmark.pl)~n~n", []),
        findall(D-G-L, member(row(D, G, L, _, _, _, _, _, _, _), Rows), Arms0), sort(Arms0, Arms), length(Arms, NArms),
        format(M, "~w non-primary arms in 3 processes.~n~n| rule | eligible | all-paths recall | all-paths precision | primary-path recall |~n|---|---|---|---|---|~n", [NArms]),
        forall(member(R, Rs),
               ( findall(H-N-PH, member(row(_, _, _, R, eligible, H, N, PH, _, _), Rows), HN), length(HN, NE),
                 aggregate_all(sum(H), member(H-_-_, HN), TP), aggregate_all(sum(N), member(_-N-_, HN), NN),
                 aggregate_all(sum(PH), member(_-_-PH, HN), PT),
                 format(M, "| ~w | ~w | ~w/~w | ~w/~w | ~w/~w |~n", [R, NE, TP, NE, TP, NN, PT, NE]) )),
        findall(x, member(row(_, _, _, _, eligible, _, _, _, _, _), Rows), AE), length(AE, NAll),
        aggregate_all(sum(H), member(row(_, _, _, _, eligible, H, _, _, _, _), Rows), TPA),
        aggregate_all(sum(N), member(row(_, _, _, _, eligible, _, N, _, _, _), Rows), NNA),
        aggregate_all(sum(PH), member(row(_, _, _, _, eligible, _, _, PH, _, _), Rows), PTA),
        format(M, "~n**All rules: all-paths recall ~w/~w, precision ~w/~w; the primary-path checker recalls ~w/~w.**~n", [TPA, NAll, TPA, NNA, PTA, NAll]),
        findall(D-G-L-R, member(row(D, G, L, R, ineligible, _, _, _, _, _), Rows), In), length(In, NI),
        format(M, "~nIneligible (arm, rule) pairs: ~w.~n", [NI]) ),
      close(M)),
    sempl_path('records/work7/o1/intact.tsv', IF),
    available_processes(Ds),
    setup_call_cleanup(open(IF, write, IS),
        ( format(IS, "domain\trule\twhere\tdetail\ton_primary_path~n", []),
          forall(( member(D, Ds), slot_violations_all_paths(D, Vs), slot_violations(D, PVs), member(v(Ru, W, Dt), Vs) ),
                 ( ( memberchk(v(Ru, W, Dt), PVs) -> OnP = yes ; OnP = no ), format(IS, "~w\t~w\t~q\t~q\t~w~n", [D, Ru, W, Dt, OnP]) )) ),
        close(IS)),
    read_file_to_string(MF, Txt, []), write(Txt).
:- initialization(main, main).

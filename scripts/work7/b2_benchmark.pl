% b2_benchmark.pl — Work 7 B2: the seeded benchmark for the slot-type checker.
%
%   swipl scripts/work7/b2_benchmark.pl
%     -> records/work7/b2/benchmark.tsv, benchmark.md, intact.tsv
%
% For every process and every rule T1..T9, ONE deterministic mutation of the first
% eligible step creates one violation of that rule (claim-spec B2). Eligibility keeps
% the mutation to exactly one violation BY THE RULES' OWN SEMANTICS (stated per rule
% below); the checker is then scored on recall (the seeded (rule, where) is reported) and
% precision (the findings the mutation adds are exactly that one). Pairs with no
% eligible step are counted and listed.
:- use_module('../../src/sempl_paths').
:- use_module(sempl(slot_types)).
:- use_module(sempl(process_library_registry), [available_processes/1, process_actions/2, process_module/2]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(slot_types), [first_use_verb/1, party_class/1]).

rules([t1, t2, t3, t4, t5, t6, t7, t8, t9]).

entities_of(D, C, Es) :-
    process_module(D, M),
    findall(E, catch(M:process_entity(E, C), _, fail), Es0), sort(Es0, Es).

replace_nth(I, L, X, L2) :- nth1(I, L, _, R), nth1(I, L2, X, R).

objects_used(Acts, Os) :- findall(O, member(action(_, _, _, _, O, _, _), Acts), O0), sort(O0, Os).
first_use_index(Acts, O, I) :- nth1(I, Acts, action(_, _, _, _, O, _, _)), !.

%! mutate(+Rule, +Domain, +Acts, -Acts2, -Expected) is semidet.  first eligible step
% T1: the verb becomes undeclared. Eligible: the step is not the first use of its object
%     (else T9 would lose its judge for that object — fine — but a creation's later
%     users would then be first uses: no, T9 looks only at first appearances; the step
%     stays the first appearance and T9 is silent on undeclared verbs). Any step.
mutate(t1, _, Acts, Acts2, v(t1, Id, verb(seeded_verb))) :-
    nth1(I, Acts, action(Id, _, A, T, O, X, R)), !,
    replace_nth(I, Acts, action(Id, seeded_verb, A, T, O, X, R), Acts2).
% T2: the actor becomes an artifact of the process. Eligible: tool is not the actor
%     (else T3 would also fire), and the artifact is not in any slot of the step.
mutate(t2, D, Acts, Acts2, v(t2, Id, actor(Art, artifact))) :-
    entities_of(D, artifact, Arts),
    nth1(I, Acts, action(Id, V, A, T, O, X, R)), T \== A,
    member(Art, Arts), Art \== O, Art \== T, Art \== X, !,
    replace_nth(I, Acts, action(Id, V, Art, T, O, X, R), Acts2).
% T3: the tool becomes a person of the process who is not the actor.
mutate(t3, D, Acts, Acts2, v(t3, Id, tool(P, individual_person))) :-
    entities_of(D, individual_person, Ps),
    nth1(I, Acts, action(Id, V, A, T, O, X, R)), T \== A,
    member(P, Ps), P \== A, !,
    replace_nth(I, Acts, action(Id, V, A, P, O, X, R), Acts2).
% T4: the object becomes a person of the process; the result is renamed with it (else
%     T8). Eligible: the step is not the first use of its object (else that object's
%     later uses would become first uses, T9).
mutate(t4, D, Acts, Acts2, v(t4, Id, object(P, individual_person))) :-
    entities_of(D, individual_person, Ps), Ps = [P|_],
    nth1(I, Acts, action(Id, V, A, T, O, X, R)), atom(R),
    first_use_index(Acts, O, F), F < I,
    atomic_list_concat([O, St|_], ':', R), !,
    atomic_list_concat([P, St], ':', R2),
    replace_nth(I, Acts, action(Id, V, A, T, P, X, R2), Acts2).
% T5: a movement step's counterpart becomes an artifact of the process.
mutate(t5, D, Acts, Acts2, v(t5, Id, counterpart(Art))) :-
    entities_of(D, artifact, Arts),
    nth1(I, Acts, action(Id, V, A, T, O, X, R)), verb_pattern(V, movement), X \== A,
    member(Art, Arts), Art \== A, !,
    replace_nth(I, Acts, action(Id, V, A, T, O, Art, R), Acts2).
% T6: the tool becomes an untyped entity.
mutate(t6, _, Acts, Acts2, v(t6, entity(seeded_untyped), untyped)) :-
    nth1(I, Acts, action(Id, V, A, _, O, X, R)), !,
    replace_nth(I, Acts, action(Id, V, A, seeded_untyped, O, X, R), Acts2), Id = Id.
% T7: an artifact used only as an object gets the class seeded_class (sandbox override).
mutate(t7, D, Acts, Acts, override(Art, v(t7, entity(Art), class(seeded_class)))) :-
    entities_of(D, artifact, Arts), member(Art, Arts),
    once(member(action(_, _, _, _, Art, _, _), Acts)),
    \+ member(action(_, _, Art, _, _, _, _), Acts),
    \+ member(action(_, _, _, Art, _, _, _), Acts), !.
% T8: the result's object part is renamed.
mutate(t8, _, Acts, Acts2, v(t8, Id, result(R2, O))) :-
    nth1(I, Acts, action(Id, V, A, T, O, X, R)), atom(R),
    atomic_list_concat([O, St|_], ':', R), !,
    atomic_list_concat([seeded_object, St], ':', R2),
    replace_nth(I, Acts, action(Id, V, A, T, O, X, R2), Acts2).
% T9: the creation that first introduces an object is moved after the object's first
%     use by a step whose verb cannot introduce it.
mutate(t9, D, Acts, Acts2, v(t9, UId, first_use(O, UV))) :-
    nth1(I, Acts, C), C = action(_, CV, _, _, O, _, _), verb_pattern(CV, creation),
    first_use_index(Acts, O, I), \+ slot_types:party(D, O),
    % the object's NEXT use after its creation (revised with T9, 2026-11-11: once source
    % movements may introduce, a later non-introducing use is not the first appearance)
    once(( nth1(J, Acts, action(UId, UV, _, _, O, _, _)), J > I )),
    verb_pattern(UV, _), \+ slot_types:first_use(UV), !,
    nth1(I, Acts, _, Rest),
    J1 is J - 1, length(Pre, J1), append(Pre, Post, Rest), append(Pre, [C|Post], Acts2).

run(D, Rule, Row) :-
    once(process_actions(D, Acts)),
    slot_violations(D, Acts, V0),
    (   mutate(Rule, D, Acts, Acts2, Exp)
    ->  (   Exp = override(E, ExpV)
        ->  with_class_override(D, E, seeded_class, slot_violations(D, Acts2, V1))
        ;   ExpV = Exp, slot_violations(D, Acts2, V1)
        ),
        subtract(V1, V0, New),
        ( memberchk(ExpV, V1) -> Hit = 1 ; Hit = 0 ),
        length(New, NN),
        Row = row(D, Rule, eligible, Hit, NN, ExpV, New)
    ;   Row = row(D, Rule, ineligible, 0, 0, -, [])
    ).

main :-
    available_processes(Ds), rules(Rs),
    findall(Row, ( member(D, Ds), member(R, Rs), run(D, R, Row) ), Rows),
    sempl_path('records/work7/b2/benchmark.tsv', F),
    setup_call_cleanup(open(F, write, S),
        ( format(S, "domain\trule\tstatus\trecalled\tnew_findings\texpected\tnew~n", []),
          forall(member(row(A, B, C, E, G, H, I), Rows),
                 format(S, "~w\t~w\t~w\t~w\t~w\t~q\t~q~n", [A, B, C, E, G, H, I])) ),
        close(S)),
    sempl_path('records/work7/b2/benchmark.md', MF),
    setup_call_cleanup(open(MF, write, M),
        ( format(M, "# B2 seeded benchmark (generated by scripts/work7/b2_benchmark.pl)~n~n", []),
          format(M, "| rule | eligible | recall | precision | ineligible processes |~n|---|---|---|---|---|~n", []),
          forall(member(R, Rs),
                 ( findall(H-N, member(row(_, R, eligible, H, N, _, _), Rows), HN),
                   length(HN, NE), aggregate_all(sum(H), member(H-_, HN), TP),
                   aggregate_all(sum(N), member(_-N, HN), NN),
                   findall(D, member(row(D, R, ineligible, _, _, _, _), Rows), In), length(In, NI),
                   ( NE > 0 -> Rc is TP / NE ; Rc = 'n/a' ), ( NN > 0 -> Pr is TP / NN ; Pr = 'n/a' ),
                   format(M, "| ~w | ~w | ~w/~w (~4f) | ~w/~w (~4f) | ~w ~w |~n",
                          [R, NE, TP, NE, Rc, TP, NN, Pr, NI, In]) )),
          findall(x, member(row(_, _, eligible, _, _, _, _), Rows), AllE), length(AllE, NAll),
          aggregate_all(sum(H), member(row(_, _, eligible, H, _, _, _), Rows), TPA),
          aggregate_all(sum(N), member(row(_, _, eligible, _, N, _, _), Rows), NNA),
          format(M, "~n**All rules: recall ~w/~w, precision ~w/~w.**~n", [TPA, NAll, TPA, NNA]) ),
        close(M)),
    % the intact corpus
    sempl_path('records/work7/b2/intact.tsv', IF),
    setup_call_cleanup(open(IF, write, IS),
        ( format(IS, "domain\trule\twhere\tdetail~n", []),
          forall(( member(D, Ds), slot_violations(D, Vs), member(v(R, W, Dt), Vs) ),
                 format(IS, "~w\t~w\t~q\t~q~n", [D, R, W, Dt])) ),
        close(IS)),
    read_file_to_string(MF, T, []), write(T).
:- initialization(main, main).

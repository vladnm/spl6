% slot_types.pl — check every step's slots against their declared semantic types
%
% Work 7 B2 (docs/sempl_next_steps.md, "Work 7 step 2", pre-registered 2026-11-11).
% The rules are declared in data/slot_types.pl (module slot_type_rules); this module
% only reads them. Read-only: it changes nothing in the engine or the library.
%
% Two design rules, fixed before the seeded benchmark ran:
%   - a rule that depends on what a verb means (T5, T9) is SILENT when the verb is
%     undeclared — T1 reports that, and a checker cannot judge a meaning it lacks;
%   - T3, T4 and T5 judge classes only for typed entities — an untyped one is T6's.
%
% Exported:
%   slot_violations/2       +Domain, -Violations          [v(Rule, Where, Detail)]
%   slot_violations/3       +Domain, +Actions, -Violations (for sandboxed variants)
%   entity_class/3          +Domain, +Entity, -Class      (none | untyped | Class)
%   with_class_override/4   +Domain, +Entity, +Class, :Goal  (sandbox, restored)
%   slot_violations_all_paths/2  +Domain, -Violations     every arm of every branch (O-1)
%   slot_violations_all_paths/3  +Domain, +Structured, -Violations
%   process_paths/2         +Structured, -Paths           one flat action list per arm choice
%   process_paths/3         +Domain, +Structured, -Paths  ... ending at a terminal arm (O-7)
%   dependency_violations/2,3  +Domain[, +Structured], -Violations  D1 on every path (O-7)
%   with_terminal_override/4   +Domain, +Gate-Label list, +on|off, :Goal  (sandbox, restored)

:- module(slot_types, [slot_violations/2, slot_violations/3, entity_class/3,
                       with_class_override/4, first_use/1,
                       slot_violations_all_paths/2, slot_violations_all_paths/3, process_paths/2,
                       process_paths/3, dependency_violations/2, dependency_violations/3,
                       with_terminal_override/4, terminal_arm/3]).
:- use_module('../sempl_paths').

:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(sempl(process_library_registry), [process_actions/2, process_module/2,
                                                process_structured_actions/2]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2, agent_class_type/1]).
:- use_module(sempl_data(agent_classes), [agent_class/2]).
:- use_module(sempl_data(tool_ontology), [tool_class/2]).
:- use_module(sempl_data(slot_types), [party_class/1, instrument_class/1, first_use_verb/1,
                                        first_use_lifecycle/1]).
:- use_module(sempl(process_model), [object_lifecycle_pattern/3]).
:- use_module(sempl_data(result_conventions), [result_names/4]).

:- dynamic class_override/3.
:- dynamic terminal_override/4.     % terminal_override(Domain, Gate, Label, on|off): O-7 sandbox

%! entity_class(+Domain, +Entity, -Class) is det.
entity_class(D, E, C) :- class_override(D, E, C0), !, C = C0.
entity_class(_, none, none) :- !.
entity_class(D, E, C) :-
    atom(E), process_module(D, M), catch(M:process_entity(E, C0), _, fail), !, C = C0.
entity_class(_, E, C) :- atom(E), agent_class(E, C0), !, C = C0.
entity_class(_, E, tool) :- atom(E), tool_class(E, _), !.
entity_class(_, _, untyped).

:- meta_predicate with_class_override(+, +, +, 0).
with_class_override(D, E, C, Goal) :-
    setup_call_cleanup(asserta(class_override(D, E, C)), once(Goal),
                       retractall(class_override(D, E, C))).

party(D, E) :- entity_class(D, E, C), party_class(C).
typed(D, E) :- entity_class(D, E, C), C \== untyped.

%! slot_violations(+Domain, -Violations) is det.
slot_violations(D, Vs) :- once(process_actions(D, Acts)), slot_violations(D, Acts, Vs).

%! slot_violations_all_paths(+Domain, -Violations) is det.
%  Work 7 O-1 (claim-spec 2026-11-15): the checker on every path through the structured
%  actions, one arm chosen at each exclusive_branch/2; the union of the findings. A process
%  without structured actions has one path, its flat actions. slot_violations/2 (the
%  primary path) is unchanged.
slot_violations_all_paths(D, Vs) :-
    (   catch(process_structured_actions(D, S), _, fail) -> true
    ;   once(process_actions(D, S))
    ),
    slot_violations_all_paths(D, S, Vs).

slot_violations_all_paths(D, S, Vs) :-
    process_paths(D, S, Ps),
    findall(V, ( member(P, Ps), slot_violations(D, P, PVs), member(V, PVs) ), V0),
    sort(V0, Vs).

%! process_paths(+Structured, -Paths) is det.
process_paths(S, Ps) :- findall(P, path(S, P), Ps).

%! process_paths(+Domain, +Structured, -Paths) is det.
%  Work 7 O-7: as process_paths/2, but a path that takes a declared terminal arm ends with
%  that arm's last step (terminal_arm/2 in the process file; the sandbox override first).
process_paths(D, S, Ps) :- findall(P, tpath(D, S, P), Ps).

tpath(_, [], []).
tpath(D, [exclusive_branch(G, Arms)|T], P) :- !,
    member(arm(L, A), Arms), path(A, PA),
    (   terminal_arm(D, G, L) -> P = PA
    ;   tpath(D, T, PT), append(PA, PT, P)
    ).
tpath(D, [X|T], [X|PT]) :- tpath(D, T, PT).

%! terminal_arm(+Domain, ?Gate, ?Label) is semidet.
terminal_arm(D, G, L) :- terminal_override(D, G, L, M), !, M == on.
terminal_arm(D, G, L) :- process_module(D, M), catch(M:terminal_arm(G, L), _, fail).

:- meta_predicate with_terminal_override(+, +, +, 0).
with_terminal_override(D, GLs, Mode, Goal) :-
    setup_call_cleanup(forall(member(G-L, GLs), asserta(terminal_override(D, G, L, Mode))),
                       once(Goal),
                       forall(member(G-L, GLs), retractall(terminal_override(D, G, L, _)))).

%! dependency_violations(+Domain, -Violations) is det.
%  D1 (O-7 claim-spec): on every path, an object a step depends on - the input (aux) of a
%  creation, or the object of a step whose verb does not introduce it - must have been
%  produced earlier on that path (by a creation, a receiving or a source movement: T9's
%  first_use/1). Parties, `none` and objects no step of the process produces (external
%  inputs) are exempt. Silent on undeclared verbs. [d1(StepId, Object, input|object)]
dependency_violations(D, Vs) :-
    (   catch(process_structured_actions(D, S), _, fail) -> true
    ;   once(process_actions(D, S))
    ),
    dependency_violations(D, S, Vs).

dependency_violations(D, S, Vs) :-
    process_paths(S, All), producible(All, Prod),
    process_paths(D, S, Ps),
    findall(V, ( member(P, Ps), path_dependency(D, P, Prod, V) ), V0),
    sort(V0, Vs).

%  Objects some step of the process (any arm) introduces.
producible(Paths, Prod) :-
    findall(O, ( member(P, Paths), member(action(_, V, _, _, O, _, _), P), atom(O), introduces(V) ), O0),
    sort(O0, Prod).

introduces(V) :- verb_pattern(V, _), first_use(V).

path_dependency(D, P, Prod, V) :- dep_walk(P, D, Prod, [], V).

dep_walk([action(Id, Vb, _, _, O, X, _)|T], D, Prod, Produced, V) :-
    (   dep_of(Vb, O, X, Dep, Kind), atom(Dep), Dep \== none, memberchk(Dep, Prod),
        \+ party(D, Dep), \+ memberchk(Dep, Produced),
        V = d1(Id, Dep, Kind)
    ;   ( atom(O), introduces(Vb) -> Produced1 = [O|Produced] ; Produced1 = Produced ),
        dep_walk(T, D, Prod, Produced1, V)
    ).
dep_walk([X|T], D, Prod, Produced, V) :- X \= action(_, _, _, _, _, _, _), dep_walk(T, D, Prod, Produced, V).

dep_of(Vb, _, X, X, input) :- verb_pattern(Vb, creation).
dep_of(Vb, O, _, O, object) :- verb_pattern(Vb, _), \+ first_use(Vb).

path([], []).
path([exclusive_branch(_, Arms)|T], P) :- !,
    member(arm(_, A), Arms), path(A, PA), path(T, PT), append(PA, PT, P).
path([X|T], [X|PT]) :- path(T, PT).

%! slot_violations(+Domain, +Actions, -Violations) is det.
slot_violations(D, Acts, Vs) :-
    findall(V, ( member(A, Acts), step_violation(D, A, V) ), V1),
    findall(V, entity_violation(D, Acts, V), V2),
    findall(V, order_violation(D, Acts, V), V3),
    append([V1, V2, V3], V0), sort(V0, Vs).

% T1 verb_declared
step_violation(_, action(Id, V, _, _, _, _, _), v(t1, Id, verb(V))) :- \+ verb_pattern(V, _).
% T2 actor_can_act
step_violation(D, action(Id, _, A, _, _, _, _), v(t2, Id, actor(A, C))) :-
    entity_class(D, A, C), C \== untyped, \+ party_class(C).
% T3 tool_is_instrument
step_violation(D, action(Id, _, A, T, _, _, _), v(t3, Id, tool(T, C))) :-
    T \== A, entity_class(D, T, C), C \== untyped, C \== none,
    \+ instrument_class(C), memberchk(C, [individual_person, organization]).
% T4 object_is_not_party
step_violation(D, action(Id, _, _, _, O, _, _), v(t4, Id, object(O, C))) :-
    entity_class(D, O, C), memberchk(C, [individual_person, organization, system_component]).
% T5 movement_counterpart (silent when the verb is undeclared)
step_violation(D, action(Id, V, A, _, _, X, _), v(t5, Id, counterpart(X))) :-
    verb_pattern(V, movement), X \== A, \+ counterpart_ok(D, X).
% T8 result_names_object
step_violation(D, action(Id, _, _, _, O, _, R), v(t8, Id, result(R, O))) :-
    atom(R), atomic_list_concat([RO, _|_], ':', R), RO \== O,
    \+ result_names(D, O, RO, _).          % a declared convention (2026-11-12)

counterpart_ok(_, none) :- !.
counterpart_ok(D, at(P, _)) :- !,
    (   party(D, P) -> true
    ;   entity_class(D, P, artifact) -> true     % at(Object, Stage): approved 2026-11-12
    ;   \+ typed(D, P) ).
counterpart_ok(D, X) :- party(D, X), !.
counterpart_ok(D, X) :- \+ typed(D, X).          % untyped: T6's business

slot_entity(action(_, _, A, T, O, X, _), E) :-
    member(E0, [A, T, O, X]), ( E0 = at(E, _) -> true ; E = E0 ), atom(E), E \== none.

% T6 entity_typed — once per entity
entity_violation(D, Acts, v(t6, entity(E), untyped)) :-
    setof(E, A^( member(A, Acts), slot_entity(A, E) ), Es),
    member(E, Es), entity_class(D, E, untyped).
% T7 class_in_taxonomy — once per entity
entity_violation(D, Acts, v(t7, entity(E), class(C))) :-
    setof(E, A^( member(A, Acts), slot_entity(A, E) ), Es),
    member(E, Es), entity_class(D, E, C), C \== untyped, C \== tool, C \== none,
    \+ agent_class_type(C).

% T9 produced_before_used: the first step with object O (O not a party) must be a
% creation or a receiving movement; silent when that step's verb is undeclared.
order_violation(D, Acts, v(t9, Id, first_use(O, V))) :-
    findall(O, ( member(action(_, _, _, _, O, _, _), Acts), atom(O), O \== none ), Os0),
    sort(Os0, Os), member(O, Os), \+ party(D, O),
    once(member(action(Id, V, _, _, O, _, _), Acts)),
    verb_pattern(V, _), \+ first_use(V).

%! first_use(+Verb) is semidet.  The verb may introduce an object (T9, revised 2026-11-11).
first_use(V) :- first_use_verb(V), !.
first_use(V) :- first_use_lifecycle(S), object_lifecycle_pattern(V, S, _), !.

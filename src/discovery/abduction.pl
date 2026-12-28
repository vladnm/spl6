% abduction.pl — the abductive meta-interpreter: what would have to be true?
%
% Phase XIX / D-2 (W5-O); docs/sempl_next_steps.md "Phase XIX — Declarative
% Discovery Core"; ../AIFramework/5-Work5_Directions.md §4F item 2.
%
% A small meta-interpreter over the declared model. For a goal that does not
% follow from what is declared and observed (a step that cannot be ready, an
% observed result the process never produces), it returns the MINIMAL sets of
% assumables that would make the goal succeed. Each set is an explanation; a
% goal with none is unexplained (the hand-off to W5-B).
%
% GOALS
%   ready(StepId)              every precondition of the step holds, given the
%                              steps that have run (Executed)
%   observed(StepId, Obj:State) the step produced Obj:State
%
% OBJECT THEORY (clauses rule/3 read by solve/6; the L3 rules are the ones
% declarative_core.pl turns into ordering constraints, stated here as goals):
%   ready(S)          :- every precondition literal of S
%   precondition      done(F)       F is declared before S (step_precedes, or a
%                                   step on an earlier object in an object_sequence)
%                     exists(U)     U, used by S, has a unique creation step C ≠ S
%                     handed(O,Y,X) S is X's unique receive of O from Y, after Y's
%                                   unique send of O to X
%                     holds(X,U)    S uses U, X never creates U, and X has a unique
%                                   receive R ≠ S of U
%   exists(U)         :- done(C)
%   handed(O,Y,X)     :- done(F)    (the send)
%   holds(X,U)        :- done(R)    (X's receive)
%   done(F)           :- F has run  (or F is assumed, and then ready(F) must hold)
%   observed(S,O:St)  :- St is S's declared result                    (no assumption)
%   observed(S,O:St)  :- condition_holds(S,C,false), for an outcome(St, C, _, _)
%                        in S's outcome space (registry, plus the ingested LLM
%                        analysis when an adapter supplies one)
%
% ASSUMABLES (option assumables(Kinds), default [done]):
%   done              a step that has not run          -> done(F)
%   holds             custody of an object             -> holds(X, U)
%   exists            existence of an object           -> exists(U)
%   handed            a hand-over                      -> handed(O, Y, X)
%   condition_holds(S, C, false) is always assumable for an observed/2 goal: it
%   is the only way an alternative outcome can be explained.
%
% A literal that is provable without any assumption is never assumed (an
% explanation that assumed it would not be minimal). Explanations are
% minimised by set inclusion. Search is bounded by max_depth(D) and
% max_proofs(N); hitting a bound is reported, never silent. Read-only:
% asserts nothing.
%
% Exported predicates:
%   abduce/4        +Process, +Goal, +Options, -abduction(Result, Bound)
%                   Process = domain(D) | actions(Actions) | structured(D, Structured)
%                   Options: executed(Ids), assumables(Kinds), adapter(A),
%                            max_depth(D), max_proofs(N)
%                   Result  = proved | explained(Sets) | unexplained | unknown_step
%                   Bound   = within_bound | bound_hit(depth | proofs)
%   proves_with/4   +Process, +Goal, +Options, +Set   the goal succeeds when
%                   exactly the literals of Set may be assumed (minimality check)

:- module(abduction, [abduce/4, proves_with/4]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(sempl(process_model), [object_lifecycle_pattern/3]).
:- use_module(sempl(outcome_symmetry), [all_actions/2, result_state/3, action_outcome_space/3]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(outcome_space), [receiving_pattern/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(solution_sequences), [limit/2]).

default_option(executed([])).
default_option(assumables([done])).
default_option(adapter(adapter(none))).
default_option(max_depth(40)).
default_option(max_proofs(5000)).

option_value(Options, Opt) :-
    (   memberchk(Opt, Options) -> true
    ;   functor(Opt, N, 1), functor(D, N, 1), default_option(D), D = Opt
    ).

% ===========================================================================
% 1. Entry points
% ===========================================================================

%! abduce(+Process, +Goal, +Options, -Abduction) is det.
abduce(Process, Goal, Options, abduction(Result, Bound)) :-
    context(Process, Options, any, Ctx),
    (   \+ goal_step_known(Ctx, Goal)
    ->  Result = unknown_step, Bound = within_bound
    ;   option_value(Options, max_proofs(MaxP)),
        findall(As, limit(MaxP, solve(Goal, Ctx, [], As, 0, _)), Raw0),
        maplist(sort, Raw0, Raw),
        length(Raw0, NP),
        ctx_flag(Ctx, DepthHit),
        (   NP >= MaxP -> Bound = bound_hit(proofs)
        ;   DepthHit == true -> Bound = bound_hit(depth)
        ;   Bound = within_bound
        ),
        minimal_sets(Raw, Sets),
        (   Sets == [] -> Result = unexplained
        ;   Sets == [[]] -> Result = proved
        ;   Result = explained(Sets)
        )
    ).

%! proves_with(+Process, +Goal, +Options, +Set) is semidet.
%  Goal succeeds when only the literals in Set may be assumed.
proves_with(Process, Goal, Options, Set) :-
    context(Process, Options, only(Set), Ctx),
    once(solve(Goal, Ctx, [], _, 0, _)).

goal_step_known(Ctx, ready(S))       :- ctx_action(Ctx, S, _).
goal_step_known(Ctx, observed(S, _)) :- ctx_action(Ctx, S, _).

minimal_sets(Raw, Sets) :-
    sort(Raw, Uniq),
    include(no_proper_subset(Uniq), Uniq, Sets).

no_proper_subset(All, S) :-
    \+ ( member(T, All), T \== S, subset(T, S) ).

% ===========================================================================
% 2. Context
% ===========================================================================
%
% ctx(Name, Actions, Executed, Allowed, Options, Flag); Allowed = any (the
% option's kinds) | only(Set) (exactly these literals). Flag is a mutable
% flag(DepthHit) term set by nb_setarg when the depth bound cuts a branch.

context(Process, Options, Mode, ctx(Name, Acts, Exec, Allowed, Options, flag(false))) :-
    process_steps(Process, Name, Acts),
    option_value(Options, executed(Exec)),
    (   Mode == any -> option_value(Options, assumables(Kinds)), Allowed = kinds(Kinds)
    ;   Allowed = Mode
    ).

process_steps(domain(D), D, Acts) :- !, once(process_actions(D, Acts0)), dedupe_steps(Acts0, Acts).
process_steps(actions(A), workspace, Acts) :- !, all_actions(A, Acts0), dedupe_steps(Acts0, Acts).
process_steps(structured(D, A), D, Acts) :- all_actions(A, Acts0), dedupe_steps(Acts0, Acts).

dedupe_steps(Acts, Out) :- dedupe_steps(Acts, [], Out).
dedupe_steps([], _, []).
dedupe_steps([A | As], Seen, Out) :-
    A = action(Id, _, _, _, _, _, _),
    (   memberchk(Id, Seen) -> Out = Rest ; Out = [A | Rest] ),
    dedupe_steps(As, [Id | Seen], Rest).

ctx_action(ctx(_, Acts, _, _, _, _), S, A) :-
    A = action(S, _, _, _, _, _, _), memberchk(A, Acts).
ctx_flag(ctx(_, _, _, _, _, flag(F)), F).

% ===========================================================================
% 3. The meta-interpreter
% ===========================================================================

%! solve(+Goal, +Ctx, +As0, -As, +Depth, -Trace) is nondet.
%  As0/As accumulate assumed literals. Trace is unused by callers (kept for a
%  later derivation printer).
solve(true, _, As, As, _, true) :- !.
solve((A, B), Ctx, As0, As, D, (TA, TB)) :- !,
    solve(A, Ctx, As0, As1, D, TA),
    solve(B, Ctx, As1, As, D, TB).
solve(_, Ctx, _, _, D, _) :-
    Ctx = ctx(_, _, _, _, Opts, Flag),
    option_value(Opts, max_depth(Max)), D > Max, !,
    nb_setarg(1, Flag, true), fail.
solve(L, _, As0, As, _, assumed(L)) :-
    memberchk(L, As0), !, As = As0.
solve(L, Ctx, As0, As, D, T) :-
    abducible(L, Ctx),
    (   provable_free(L, Ctx, D) -> !, solve_rules(L, Ctx, As0, As, D, T)
    ;   !,
        (   solve_rules(L, Ctx, As0, As, D, T)
        ;   assume(L, Ctx, As0, As, D, T)
        )
    ).
solve(L, Ctx, As0, As, D, T) :-
    solve_rules(L, Ctx, As0, As, D, T).

solve_rules(L, Ctx, As0, As, D, rule(L, TB)) :-
    D1 is D + 1,
    rule(Ctx, L, Body),
    solve(Body, Ctx, As0, As, D1, TB).

%  Provable with no assumption at all.
provable_free(L, ctx(N, Acts, Ex, _, O, F), D) :-
    once(solve_rules(L, ctx(N, Acts, Ex, only([]), O, F), [], [], D, _)).

%  Assuming a step ran also commits to its having been able to run.
assume(done(F), Ctx, As0, As, D, assumed(done(F), TR)) :- !,
    D1 is D + 1,
    solve(ready(F), Ctx, [done(F) | As0], As, D1, TR).
assume(L, _, As0, [L | As0], _, assumed(L)).

abducible(L, ctx(_, _, _, only(Set), _, _)) :- !, memberchk(L, Set).
abducible(condition_holds(_, _, false), _) :- !.
abducible(L, ctx(_, _, _, kinds(Kinds), _, _)) :-
    functor(L, K, _), memberchk(K, Kinds).

% ===========================================================================
% 4. The object theory
% ===========================================================================

rule(Ctx, ready(S), Body) :-
    ctx_action(Ctx, S, A),
    findall(P, precondition(Ctx, A, P), Ps0),
    sort(Ps0, Ps),
    list_conj(Ps, Body).
rule(Ctx, done(F), true) :-
    Ctx = ctx(_, _, Exec, _, _, _), memberchk(F, Exec).
rule(Ctx, exists(U), done(C)) :-
    unique_creator(Ctx, U, C).
rule(Ctx, handed(O, Y, X), done(F)) :-
    unique_send(Ctx, O, Y, X, F).
rule(Ctx, holds(X, U), done(R)) :-
    unique_receive(Ctx, X, U, R).
rule(Ctx, observed(S, Obs), true) :-
    ctx_action(Ctx, S, action(_, _, _, _, _, _, Obs)).
rule(Ctx, observed(S, Obs), condition_holds(S, C, false)) :-
    ctx_action(Ctx, S, A),
    A = action(_, _, _, _, O, _, R),
    Obs \== R,
    result_state(Obs, Obj, St),
    Obj == O,
    Ctx = ctx(_, _, _, _, Opts, _),
    option_value(Opts, adapter(Adapter)),
    action_outcome_space(A, Adapter, Outcomes),
    findall(C0, member(outcome(St, C0, _, _), Outcomes), Cs0),
    sort(Cs0, Cs),
    member(C, Cs).

list_conj([], true).
list_conj([P], P) :- !.
list_conj([P | Ps], (P, B)) :- list_conj(Ps, B).

%  Preconditions of step S (the L2 declarations and the L3 lifecycle/custody rules).
precondition(ctx(N, Acts, _, _, _, _), action(S, _, _, _, _, _, _), done(F)) :-
    (   process_model:process_step_precedes(N, F, S)
    ;   process_model:process_step_precedes(N, F, S, _)
    ),
    F \== S,
    memberchk(action(F, _, _, _, _, _, _), Acts).
precondition(ctx(_, Acts, _, _, _, _), action(S, _, _, _, B, _, _), done(F)) :-
    (   process_model:object_sequence(A, before, B)
    ;   process_model:object_sequence(A, before, B, _)
    ),
    memberchk(action(_, _, _, _, A, _, _), Acts),
    member(action(F, _, _, _, A, _, _), Acts),
    F \== S.
precondition(Ctx, action(S, _, _, _, Obj, Aux, _), exists(U)) :-
    member(U, [Obj, Aux]), atom(U),
    unique_creator(Ctx, U, C),
    C \== S.
precondition(Ctx, action(S, P, X, _, O, Y, _), handed(O, Y, X)) :-
    receiving_pattern(P),
    unique_send(Ctx, O, Y, X, _),
    Ctx = ctx(_, Acts, _, _, _, _),
    findall(R, ( member(action(R, RP, X, _, O, Y, _), Acts), receiving_pattern(RP) ), [S]).
precondition(Ctx, action(S, P, X, _, Obj, Aux, _), holds(X, U)) :-
    \+ receiving_pattern(P),
    member(U, [Obj, Aux]), atom(U),
    unique_receive(Ctx, X, U, R),
    R \== S,
    Ctx = ctx(_, Acts, _, _, _, _),
    \+ ( member(action(_, CP, X, _, U, _, _), Acts), once(object_lifecycle_pattern(CP, creation, _)) ).

unique_creator(ctx(_, Acts, _, _, _, _), U, C) :-
    findall(I, ( member(action(I, P, _, _, U, _, _), Acts),
                 once(object_lifecycle_pattern(P, creation, _)) ), [C]).

unique_send(ctx(_, Acts, _, _, _, _), O, Y, X, F) :-
    findall(I, ( member(action(I, SP, Y, _, O, X, _), Acts),
                 verb_pattern(SP, movement), \+ receiving_pattern(SP) ), [F]).

unique_receive(ctx(_, Acts, _, _, _, _), X, U, R) :-
    findall(I, ( member(action(I, RP, X, _, U, _, _), Acts), receiving_pattern(RP) ), [R]).

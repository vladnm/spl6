% gate_execution.pl — the decision-gate rule: run a structured process under dispositions
%
% docs/sempl_next_steps.md, Deferred Backlog → "Decision-gate engine behaviour" and its
% claim-spec (2026-11-06; promoted for Phase XIII / P13-D, step 6b of the Phase XIV–XX
% table).
%
% The engine orders and repairs ONE linear path (flatten_process_actions/2 keeps the
% first arm of every branch). This layer gives the structured form its execution
% semantics, beside the engine and without changing it:
%
%   object-directed gates (confirm, approve, authorize, authenticate) attach a
%     DISPOSITION — approved | rejected | pending | blocked — to the gated object in
%     the run's fact store. A later step that needs access to the object is
%     suppressed (rejected, blocked) or deferred until a later approval (pending),
%     whoever performs it. Steps in the arm the disposition selects are exempt: they
%     are the conditional continuation.
%   branches: decline_gate(G) picks its arm from G's disposition, and so does a
%     branch with disposition-labelled arms placed directly after gate G; outcome_gate(S)
%     picks the observed outcome and records it as an ENTITY STATE; any other branch
%     takes arm(G, Label) or its first arm. Arms not taken are suppressed.
%     loop_back(G) re-runs gate G with the scenario's next disposition, bounded.
%   action-directed gates (cancel, skip, postpone, defer, escalate) rewrite the
%     remaining plan: remove the target, move it to the end, or reassign it to the
%     gate's counterpart.
%
% Dispositions and entity states are kept apart (result_kind/2): only dispositions
% act as gate preconditions. Exact gate states map to dispositions; any other gate
% state (e.g. rejected_for_change_reopen) is annotated(State) and never blocks,
% which keeps the engine's behaviour on linear rework chains. Read-only and
% deterministic: asserts nothing.
%
% Exported predicates:
%   run_gates/3       +Structured, +Options, -Run
%       Options: disposition(GateId, D | [D1, D2, ...])  per execution of the gate
%                arm(BranchId, Label)                     explicit arm choice
%                outcome(StepId, State)                   outcome_gate(StepId) arm
%                rework(GateId)                           a rejection takes the rework
%                                                         arm, not the terminal decline
%                                                         (obligation processes have
%                                                         no decline arm: always rework)
%                target(GateId, StepId)                   action-directed target
%                loop_bound(N)                            default 3
%       Run = run(executed(Ids), suppressed([s(Id, Why)]), deferred([d(Id, Why)]),
%                 dispositions([disp(Obj, D, Gate)]), states([state(Obj, St, Id)]),
%                 plan_modifications([mod(Verb, Gate, Target)]), bounds([bound_hit(G)]))
%   result_kind/2     +Action, -Kind   disposition(D) | annotated(St)
%                                      | plan_modification(Verb) | entity_state(Obj, St)
%   A postponed or deferred step runs at the end of the plan (recorded in
%   plan_modifications); `deferred` lists only steps still waiting on a pending
%   disposition when the run ends.
%   gate_disposition/2  +GateState, -D   (semidet: exact states only)

:- module(gate_execution, [run_gates/3, result_kind/2, gate_disposition/2]).
:- use_module('../sempl_paths').

:- use_module(sempl_data(cnl_ontology), [decision_gate_mode/2]).
:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate), [aggregate_all/3]).

gate_disposition(approved, approved).
gate_disposition(authorized, approved).
gate_disposition(authorised, approved).
gate_disposition(authenticated, approved).
gate_disposition(granted, approved).
gate_disposition(rejected, rejected).
gate_disposition(declined, rejected).
gate_disposition(denied, rejected).
gate_disposition(failed, rejected).
gate_disposition(unauthorized, rejected).
gate_disposition(pending, pending).
gate_disposition(blocked, blocked).

%! result_kind(+Action, -Kind) is det.
result_kind(action(_, P, _, _, O, _, R), Kind) :-
    split_result(R, O, Obj, St),
    (   decision_gate_mode(P, object_directed)
    ->  ( gate_disposition(St, D) -> Kind = disposition(D) ; Kind = annotated(St) )
    ;   decision_gate_mode(P, action_directed)
    ->  Kind = plan_modification(P)
    ;   Kind = entity_state(Obj, St)
    ).

split_result(R, O, Obj, St) :-
    (   atom(R), sub_atom(R, B, 1, A, ':')
    ->  sub_atom(R, 0, B, _, Obj), sub_atom(R, _, A, 0, St)
    ;   Obj = O, St = R
    ).

% ===========================================================================
% Run
% ===========================================================================

%! run_gates(+Structured, +Options, -Run) is det.
run_gates(Structured, Options, run(executed(Ex), suppressed(Su), deferred(De),
                                   dispositions(Di), states(St), plan_modifications(Mo),
                                   bounds(Bo))) :-
    S0 = st{exec: [], supp: [], def: [], disps: [], states: [], mods: [], bounds: [], prev: none},
    Ctx = ctx(Structured, Options, []),
    run_items(Structured, Ctx, S0, S1),
    % Steps still waiting on a pending disposition stay deferred.
    findall(d(Id, W), member(d(Id, W, _), S1.def), De0),
    reverse(S1.exec, Ex), reverse(S1.supp, Su), reverse(De0, De),
    reverse(S1.disps, Di), reverse(S1.states, St), reverse(S1.mods, Mo), reverse(S1.bounds, Bo).

run_items([], _, S, S).
run_items([Item | Rest], Ctx, S0, S) :-
    item(Item, Rest, Rest1, Ctx, S0, S1),
    run_items(Rest1, Ctx, S1.put(prev, Item), S).

% --- actions ------------------------------------------------------------------

item(A, Rest, Rest1, Ctx, S0, S) :-
    A = action(Id, P, _, _, _, _, _), !,
    (   decision_gate_mode(P, object_directed)
    ->  object_gate(A, Ctx, S0, S1, Released),
        append(Released, Rest, Rest1), S = S1
    ;   decision_gate_mode(P, action_directed)
    ->  action_gate(A, Rest, Rest1, Ctx, S0, S)
    ;   Rest1 = Rest,
        (   blocking_disposition(A, Ctx, S0, D, Obj, G)
        ->  (   D == pending
            ->  S = S0.put(def, [d(Id, pending(Obj, G), A) | S0.def])
            ;   S = S0.put(supp, [s(Id, disposition(Obj, D, G)) | S0.supp])
            )
        ;   execute(A, S0, S)
        )
    ).

item(exclusive_branch(B, Arms), Rest, Rest, Ctx, S0, S) :- !,
    choose_arm(B, Arms, Ctx, S0, Label),
    foldl(suppress_arm(B, Label), Arms, S0, S1),
    (   memberchk(arm(Label, Acts), Arms)
    ->  Ctx = ctx(All, Opts, Exempt),
        exempt_gate(B, S0, G),
        run_items(Acts, ctx(All, Opts, [G | Exempt]), S1, S2)
    ;   S2 = S1
    ),
    record_outcome(B, Label, S2, S).

item(loop_back(G), Rest, Rest1, Ctx, S0, S) :- !,
    Ctx = ctx(All, Opts, _),
    ( memberchk(loop_bound(Max), Opts) -> true ; Max = 3 ),
    aggregate_all(count, member(G, S0.exec), K),
    (   K > Max
    ->  Rest1 = Rest, S = S0.put(bounds, [bound_hit(G) | S0.bounds])
    ;   gate_and_branch(All, G, Again),
        append(Again, Rest, Rest1), S = S0
    ).

item(_, Rest, Rest, _, S, S).

execute(A, S0, S) :-
    A = action(Id, _, _, _, _, _, _),
    result_kind(A, K),
    S1 = S0.put(exec, [Id | S0.exec]),
    (   K = entity_state(Obj, St) -> S = S1.put(states, [state(Obj, St, Id) | S1.states])
    ;   S = S1
    ).

% --- object-directed gates ---------------------------------------------------

%  Record the disposition; release (approved) or suppress (rejected, blocked) the
%  steps deferred on this object.
object_gate(A, ctx(_, Opts, _), S0, S, Released) :-
    A = action(Id, _, _, _, O, _, R),
    split_result(R, O, Obj, Declared),
    aggregate_all(count, member(Id, S0.exec), K),
    scenario_state(Opts, Id, K, Declared, State),
    S1 = S0.put(exec, [Id | S0.exec]),
    (   gate_disposition(State, D)
    ->  S2 = S1.put(disps, [disp(Obj, D, Id) | S1.disps]),
        waiting_on(Obj, S2.def, Waiting, Others),
        (   D == approved
        ->  findall(W, member(d(_, _, W), Waiting), Released), S = S2.put(def, Others)
        ;   D == pending
        ->  Released = [], S = S2
        ;   findall(s(WId, disposition(Obj, D, Id)), member(d(WId, _, _), Waiting), Sup),
            append(Sup, S2.supp, Supp), Released = [], S = S2.put(def, Others).put(supp, Supp)
        )
    ;   Released = [], S = S1.put(states, [state(Obj, annotated(State), Id) | S1.states])
    ).

%  The state for the K-th (0-based) execution of gate Id.
scenario_state(Opts, Id, K, Declared, State) :-
    (   memberchk(disposition(Id, Ds), Opts)
    ->  (   is_list(Ds) -> ( nth0(K, Ds, State) -> true ; last(Ds, State) ) ; State = Ds )
    ;   State = Declared
    ).

waiting_on(Obj, Def, Waiting, Others) :-
    partition(waits_on(Obj), Def, Waiting, Others).

waits_on(Obj, d(_, pending(O, _), _)) :- process_model:same_traceable_object(O, Obj).

%  The newest disposition of an object this step needs access to, unless the gate
%  that set it is exempt (we are inside the arm it selected).
blocking_disposition(action(_, P, _, _, O, X, _), ctx(_, _, Exempt), S, D, Obj, G) :-
    process_model:use_requires_object_access(P),
    member(U, [O, X]), atom(U),
    member(disp(Obj, D, G), S.disps),
    process_model:same_traceable_object(U, Obj), !,
    \+ memberchk(G, Exempt),
    memberchk(D, [rejected, blocked, pending]).

% --- action-directed gates ---------------------------------------------------

action_gate(A, Rest, Rest1, ctx(_, Opts, _), S0, S) :-
    A = action(G, Verb, _, _, O, X, _),
    S1 = S0.put(exec, [G | S0.exec]),
    (   ( memberchk(target(G, T), Opts) -> true ; next_step_on(Rest, O, T) ),
        select(action(T, TP, TA, TT, TO, TX, TR), Rest, Others)
    ->  Target = action(T, TP, TA, TT, TO, TX, TR),
        modify(Verb, G, X, Target, Others, Rest1, Effect),
        S2 = S1.put(mods, [mod(Verb, G, T) | S1.mods]),
        (   Effect = suppressed -> S = S2.put(supp, [s(T, plan(Verb, G)) | S2.supp])
        ;   S = S2
        )
    ;   Rest1 = Rest, S = S1.put(mods, [mod(Verb, G, none) | S1.mods])
    ).

next_step_on(Rest, O, T) :-
    member(action(T, P, _, _, TO, TX, _), Rest),
    \+ decision_gate_mode(P, _),
    ( TO == O ; TX == O ), !.

modify(cancel, _, _, _, Others, Others, suppressed).
modify(skip, _, _, _, Others, Others, suppressed).
modify(postpone, _, _, T, Others, Rest, moved) :- append(Others, [T], Rest).
modify(defer, _, _, T, Others, Rest, moved) :- append(Others, [T], Rest).
modify(escalate, _, To, action(T, P, _, Tl, O, X, R), Others, [action(T, P, To, Tl, O, X, R) | Others], replaced).

% --- branches ----------------------------------------------------------------

%  The gate whose result selected the arm: the arm's steps are its continuation.
exempt_gate(decline_gate(G), _, G) :- !.
exempt_gate(outcome_gate(S), _, S) :- !.
exempt_gate(_, S, G) :-
    S.prev = action(G, P, _, _, _, _, _), decision_gate_mode(P, object_directed), !.
exempt_gate(B, _, B).

choose_arm(B, _, ctx(_, Opts, _), _, L) :- memberchk(arm(B, L), Opts), !.
choose_arm(outcome_gate(S), [arm(First, _) | _], ctx(_, Opts, _), _, L) :- !,
    ( memberchk(outcome(S, L), Opts) -> true ; L = First ).
choose_arm(decline_gate(G), Arms, ctx(_, Opts, _), S, L) :- !,
    Arms = [arm(First, _) | _],
    (   member(disp(_, D, G), S.disps)
    ->  (   D == approved -> L = approved
        ;   D == pending -> L = none
        ;   memberchk(arm(declined, _), Arms), \+ memberchk(rework(G), Opts) -> L = declined
        ;   memberchk(arm(returned_for_correction, _), Arms) -> L = returned_for_correction
        ;   L = declined
        )
    ;   L = First
    ).
%  A branch whose arms are labelled with dispositions, directly after an
%  object-directed gate, follows that gate's disposition (incident_management's
%  change_update_gate after im53). Otherwise: the first arm.
choose_arm(_, Arms, _, S, L) :-
    S.prev = action(G, P, _, _, _, _, _), decision_gate_mode(P, object_directed),
    member(disp(_, D, G), S.disps), !,
    (   member(arm(L, _), Arms), gate_disposition(L, D) -> true
    ;   Arms = [arm(L, _) | _]
    ).
choose_arm(_, [arm(First, _) | _], _, _, First).

suppress_arm(B, Label, arm(L, Acts), S0, S) :-
    (   L == Label -> S = S0
    ;   flatten_process_actions(Acts, Flat),
        findall(s(Id, branch(B, Label)), member(action(Id, _, _, _, _, _, _), Flat), Ss),
        append(Ss, S0.supp, Supp), S = S0.put(supp, Supp)
    ).

%  An outcome arm other than `intended` is an entity state of the step's object,
%  never a disposition.
record_outcome(outcome_gate(Step), Label, S0, S) :-
    Label \== intended, !,
    S = S0.put(states, [state(outcome_of(Step), Label, Step) | S0.states]).
record_outcome(_, _, S, S).

%  Gate G's action followed by its decline branch, for re-entry on loop_back(G).
gate_and_branch(All, G, [A, B]) :-
    sub_item(All, A), A = action(G, _, _, _, _, _, _), !,
    sub_item(All, B), B = exclusive_branch(decline_gate(G), _), !.

sub_item(Items, X) :- member(Y, Items), ( X = Y ; Y = exclusive_branch(_, Arms), member(arm(_, As), Arms), sub_item(As, X) ).

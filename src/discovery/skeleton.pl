% skeleton.pl — filling the skeleton: missing steps and controls (Phase XV/XVI slice)
%
% docs/sempl_next_steps.md "Phase XV/XVI slice — Filling the skeleton", pre-registered
% 2026-10-13. Phase XIV Finding 13: a blind judge found the accounting processes
% unbelievable mainly for missing WHOLE steps and controls. Four detectors, each
% with a verified proposal:
%
%   D1 decline gap      (analogy + L3)  a decision gate with no decline arm
%   D2 closure gap      (custody)       a person who sends something in and is never
%                                       told the outcome
%   D3 duties conflict  (custody)       the approver executes what they approved
%   D4 missing control  (analogy)       the richer sibling X_2 has a control, held by
%                                       a role X lacks, on an object X never has
%
% fill_process/3 applies them in the order D4, D3, D1, D2; every application is
% verified (the main path AND every arm repair bridge-free) or skipped and listed.
% Read-only with respect to the corpus: results are values, written by the caller to
% records/filled/.
%
% Exported predicates:
%   decline_gaps/3        +Domain, +Structured, -Gaps
%   closure_gaps/3        +Domain, +Structured, -Gaps
%   duty_conflicts/3      +Domain, +Structured, -Conflicts
%   missing_controls/3    +Domain, +Structured, -Controls
%   verify_structure/2    +Structured, -Verdict
%   fill_process/3        +Domain, +Structured, -Result
%   fill_suite/1          -Results

:- module(skeleton, [
    decline_gaps/3, closure_gaps/3, duty_conflicts/3, missing_controls/3,
    verify_structure/2, fill_process/3, fill_process/4, fill_suite/1, fill_suite/2,
    gate_kind/4
]).
:- use_module('../sempl_paths').

:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(outcome_space), [receiving_pattern/1]).
:- use_module(sempl(process_model), [flatten_process_actions/2, repair_process/2,
                              object_lifecycle_pattern/3]).
:- use_module(sempl(process_library_registry), [process_structured_actions/2, process_module/2,
                                         available_process/1]).
:- use_module(sempl(outcome_symmetry), [sibling_precedent/3]).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(declarative_core), [ordering_constraints_from/4]).
:- use_module(sempl_data(independence), [independence_line/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).

gate(action(_, V, _, _, _, _, _)) :- verb_pattern(V, decision_gate).
sender(V) :- verb_pattern(V, movement), \+ receiving_pattern(V).
creation(V) :- once(object_lifecycle_pattern(V, creation, _)).

%  Entity types: a transient override (set by a caller for a workspace process, e.g.
%  a revision that brings new actors; always cleared again) wins over the library
%  process module's process_entity/2.
:- dynamic entity_override/3.
entity_type(Domain, E, T) :-
    entity_override(Domain, _, _), !, entity_override(Domain, E, T).
entity_type(Domain, E, T) :-
    process_module(Domain, M), catch(M:process_entity(E, T), _, fail).

objects_of(Primary, Os) :- findall(O, member(action(_, _, _, _, O, _, _), Primary), Os0), sort(Os0, Os).
actors_of(Primary, As) :- findall(A, member(action(_, _, A, _, _, _, _), Primary), As0), sort(As0, As).

r(O, S, R) :- atomic_list_concat([O, ':', S], R).

% ===========================================================================
% D1 — decline gap
% ===========================================================================

%! decline_gaps(+Domain, +Structured, -Gaps) is det.
%  gap(GateId, Object, GateActor, Originator, Precedent)
decline_gaps(_D, S, Gaps) :-
    flatten_process_actions(S, P),
    findall(gap(G, O, A, X, Prec),
            ( nth1(K, P, Act), gate(Act), Act = action(G, _, A, _, O, _, _),
              \+ member(exclusive_branch(decline_gate(G), _), S),
              originator(P, K, A, O, X),
              ( sibling_precedent(_, rejected, Ds) -> true ; Ds = [] ),
              ( Ds == [] -> Prec = none ; Prec = precedent(Ds) ) ),
            Gaps).

%  Who must hear of a decline: whoever STARTED the object — its creator, when that
%  is not the gate actor; if the gate actor created it from a subject (a check made
%  from an application), the subject's originator; else the actor who handed it
%  over; else nobody (the notice is recorded). Corrected 2026-10-13 before any
%  judging: the first version notified the hand-off sender, so a declined customer
%  application was reported to the AR clerk, never to the customer.
originator(P, K, A, O, X) :-
    (   nth1(J, P, action(_, V, Y, _, O, _, _)), J < K, creation(V), Y \== A
    ->  X = Y
    ;   nth1(J, P, action(_, V, A, _, O, Subj, _)), J < K, creation(V), Subj \== A,
        originator(P, J, A, Subj, X0), X0 \== A
    ->  X = X0
    ;   findall(Y, ( nth1(J, P, action(_, V, Y, _, O, A, _)), J < K, sender(V), Y \== A ), Ys),
        last(Ys, X0)
    ->  X = X0
    ;   X = A
    ), !.

decline_arm(action(G, _, A, T, O, _, _), X, Arm) :-
    atomic_list_concat([O, decline_notice], '_', N),
    atomic_list_concat([G, decl, 1], '_', I1),
    r(N, generated, R1),
    (   X == A
    ->  atomic_list_concat([G, decl, 2], '_', I2), r(N, recorded, R2),
        Arm = [action(I1, generate, A, T, N, O, R1), action(I2, record, A, T, N, A, R2)]
    ;   atomic_list_concat([G, decl, 2], '_', I2), atomic_list_concat([G, decl, 3], '_', I3),
        r(N, sent, R2), r(N, received, R3),
        Arm = [action(I1, generate, A, T, N, O, R1),
               action(I2, send, A, T, N, X, R2),
               action(I3, receive, X, T, N, A, R3)]
    ).

apply_decline(gap(G, _, _, X, _), S0, S) :-
    flatten_process_actions(S0, P), memberchk(action(G, V, A, T, O, Ax, R), P),
    decline_arm(action(G, V, A, T, O, Ax, R), X, Arm),
    insert_after(S0, G, [exclusive_branch(decline_gate(G), [arm(approved, []), arm(declined, Arm)])], S).

%  With rework loops (pre-registered 2026-10-13, after Finding 14): a third arm
%  returns the object to its originator for correction and resubmission, then
%  re-enters the same gate through the structural loop_back(Gate) marker.
apply_decline_rework(gap(G, _, _, X, _), S0, S) :-
    flatten_process_actions(S0, P), memberchk(action(G, V, A, T, O, Ax, R), P),
    decline_arm(action(G, V, A, T, O, Ax, R), X, Arm),
    rework_arm(P, action(G, V, A, T, O, Ax, R), X, Rework),
    insert_after(S0, G, [exclusive_branch(decline_gate(G),
                            [arm(approved, []), arm(returned_for_correction, Rework),
                             arm(declined, Arm)])], S).

%  When the gated object is a CHECK the gate actor made from a subject (a KYC check
%  made from the application), the subject goes back for correction and the check
%  is updated before the new decision (refined 2026-10-13 before any judging: the
%  first version had the customer "modify the KYC check").
rework_arm(P, action(G, _, A, T, O, _, _), X, Arm) :-
    nth1(K, P, action(G, _, _, _, _, _, _)),
    nth1(J, P, action(_, CV, A, _, O, Subj, _)), J < K, creation(CV), Subj \== A, X \== A, !,
    maplist(numbered_id(G), [rw1, rw2, rw3, rw4, rw5, rw6], [I1, I2, I3, I4, I5, I6]),
    r(Subj, returned_for_correction, R1), r(Subj, received_for_correction, R2),
    r(Subj, corrected, R3), r(Subj, resubmitted, R4), r(Subj, received_after_correction, R5),
    r(O, updated, R6),
    Arm = [action(I1, send, A, T, Subj, X, R1),
           action(I2, receive, X, T, Subj, A, R2),
           action(I3, modify, X, T, Subj, X, R3),
           action(I4, send, X, T, Subj, A, R4),
           action(I5, receive, A, T, Subj, X, R5),
           action(I6, modify, A, T, O, Subj, R6),
           loop_back(G)].
rework_arm(_, action(G, _, A, T, O, _, _), X, Arm) :-
    maplist(numbered_id(G), [rw1, rw2, rw3, rw4, rw5], [I1, I2, I3, I4, I5]),
    (   X == A
    ->  r(O, corrected, R3),
        Arm = [action(I3, modify, A, T, O, A, R3), loop_back(G)]
    ;   r(O, returned_for_correction, R1), r(O, received_for_correction, R2),
        r(O, corrected, R3), r(O, resubmitted, R4), r(O, received_after_correction, R5),
        Arm = [action(I1, send, A, T, O, X, R1),
               action(I2, receive, X, T, O, A, R2),
               action(I3, modify, X, T, O, X, R3),
               action(I4, send, X, T, O, A, R4),
               action(I5, receive, A, T, O, X, R5),
               loop_back(G)]
    ).

% ---------------------------------------------------------------------------
% Request vs obligation (Finding 15; pre-registered 2026-10-17)
% ---------------------------------------------------------------------------

%! gate_kind(+Domain, +Primary, +GateId, -Kind) is det.
%  request    — the gated object traces back (through "created from" links) to an
%               INITIATOR: a person who created it, or an ancestor of it, and sent it
%               into the process (the D2 initiator rule). A request may be refused.
%  obligation — otherwise (a period-end reconciliation, a payroll run, an audit
%               report): it must be completed, so a decline returns for correction
%               and never ends the case.
gate_kind(D, P, G, Kind) :-
    nth1(K, P, action(G, _, _, _, O, _, _)),
    (   traces_to_initiator(D, P, K, O, [O]) -> Kind = request ; Kind = obligation ).

traces_to_initiator(D, P, K, O, _) :-
    nth1(J, P, action(_, CV, X, _, O, _, _)), J < K, creation(CV),
    entity_type(D, X, individual_person),
    nth1(J2, P, action(_, SV, X, _, O, _, _)), J2 > J, sender(SV), !.
traces_to_initiator(D, P, K, O, Seen) :-
    nth1(J, P, action(_, CV, _, _, O, Subj, _)), J < K, creation(CV),
    atom(Subj), \+ memberchk(Subj, Seen),
    traces_to_initiator(D, P, J, Subj, [Subj | Seen]), !.

% ===========================================================================
% D2 — closure gap
% ===========================================================================

%! closure_gaps(+Domain, +Structured, -Gaps)  gap(Person, Object, SentAt)
%  An INITIATOR — a person who created the object they send into the process — who
%  never receives anything afterwards. (Corrected 2026-10-13 before any judging:
%  the first version counted every sender, so an approver who handed work on was
%  "notified" by the customer.)
closure_gaps(D, S, Gaps) :-
    flatten_process_actions(S, P),
    findall(gap(X, O, Id),
            ( nth1(K, P, action(Id, V, X, _, O, _, _)), sender(V),
              entity_type(D, X, individual_person),
              nth1(J0, P, action(_, CV, X, _, O, _, _)), J0 < K, creation(CV),
              \+ ( nth1(J, P, action(_, RV, X, _, _, _, _)), J > K, receiving_pattern(RV) ),
              \+ ( nth1(J2, P, action(_, V2, X, _, _, _, _)), J2 < K, sender(V2) ) ),   % first send only
            G0),
    sort(G0, Gaps).

%  The notice comes from whoever decided: the last decision gate's actor, else the
%  last step's actor.
apply_closure(gap(X, O, _), S0, S) :-
    flatten_process_actions(S0, P),
    (   findall(G, ( member(G, P), gate(G) ), Gs), last(Gs, action(_, _, L, T, _, _, _))
    ->  true
    ;   last(P, action(_, _, L, T, _, _, _))
    ),
    L \== X,
    atomic_list_concat([O, outcome_notice], '_', N),
    atomic_list_concat([cl, X, 1], '_', I1), atomic_list_concat([cl, X, 2], '_', I2),
    atomic_list_concat([cl, X, 3], '_', I3),
    r(N, generated, R1), r(N, sent, R2), r(N, received, R3),
    append(S0, [action(I1, generate, L, T, N, L, R1),
                action(I2, send, L, T, N, X, R2),
                action(I3, receive, X, T, N, L, R3)], S).

% ===========================================================================
% D3 — segregation-of-duties conflict
% ===========================================================================

%! duty_conflicts(+Domain, +Structured, -Conflicts)
%  conflict(GateId, Approver, Object, ExecSteps, NewRole)
duty_conflicts(_D, S, Cs) :-
    flatten_process_actions(S, P),
    findall(conflict(G, A, O, Exec, Role),
            ( nth1(K, P, Act), gate(Act), Act = action(G, _, A, _, O, _, _),
              derived_after(P, K, [O], Derived),
              findall(Id, ( nth1(J, P, action(Id, V, A, _, _, Aux, _)), J > K,
                            ( creation(V) ; verb_pattern(V, process_control) ),
                            memberchk(Aux, Derived) ), Exec),
              Exec \== [],
              findall(Ob, ( member(Id, Exec), memberchk(action(Id, _, _, _, Ob, _, _), P) ), Obs),
              ( member(Ob, Obs), sub_atom(Ob, _, _, 0, '_master') -> Role = master_data_steward
              ; Role = operations_officer ) ),
            Cs).

%  Objects created (after step K) from the set, transitively.
derived_after(P, K, Set0, Set) :-
    findall(O, ( nth1(J, P, action(_, V, _, _, O, Aux, _)), J > K, creation(V),
                 memberchk(Aux, Set0), \+ memberchk(O, Set0) ), New0),
    sort(New0, New),
    (   New == [] -> Set = Set0
    ;   append(Set0, New, Set1), derived_after(P, K, Set1, Set)
    ).

apply_conflict(conflict(G, A, O, Exec, Role), S0, S) :-
    flatten_process_actions(S0, P), memberchk(action(G, _, A, T, _, _, _), P),
    atomic_list_concat([G, sod, 1], '_', I1), atomic_list_concat([G, sod, 2], '_', I2),
    r(O, sent_for_execution, R1), r(O, received_for_execution, R2),
    Hand = [action(I1, send, A, T, O, Role, R1), action(I2, receive, Role, T, O, A, R2)],
    map_actions(reassign(Exec, Role), S0, S1),
    insert_after(S1, G, Hand, S).

reassign(Exec, Role, action(Id, V, A, T, O, X, R), action(Id, V, A2, T, O, X, R)) :-
    ( memberchk(Id, Exec) -> A2 = Role ; A2 = A ).

% ===========================================================================
% D4 — missing control by fidelity-pair analogy
% ===========================================================================

%! missing_controls(+Domain, +Structured, -Controls)
%  control(Sibling, SibGate, Role, CheckObj, Subject, Holder, BeforeStep)
missing_controls(D, S, Cs) :-
    atom_concat(D, '_2', D2), available_process(D2),
    \+ sub_atom(D, _, _, 0, '_2'), !,
    flatten_process_actions(S, P), objects_of(P, Os), actors_of(P, As),
    once(process_structured_actions(D2, S2)), flatten_process_actions(S2, P2),
    findall(control(D2, G2, R, C, Subj, H, Before),
            ( nth1(K2, P2, Act2), gate(Act2), Act2 = action(G2, _, R, _, C, _, _),
              \+ memberchk(R, As), \+ memberchk(C, Os),
              nth1(J2, P2, action(_, CV, _, _, C, Aux2, _)), J2 < K2, creation(CV),
              anchor(P, Aux2, Os, Subj, H, Before) ),
            Cs0),
    one_per_check(Cs0, Cs).

missing_controls(_, _, []).

%  One control per check object (the first sibling gate on it): a second gate on
%  the same object would re-create it and duplicate step ids.
one_per_check(Cs0, Cs) :-
    foldl([C, Seen-Acc, Seen1-Acc1]>>(
              C = control(_, _, _, Obj, _, _, _),
              ( memberchk(Obj, Seen) -> Seen1 = Seen, Acc1 = Acc
              ; Seen1 = [Obj | Seen], Acc1 = [C | Acc] ) ),
          Cs0, []-[], _-Rev),
    reverse(Rev, Cs).

%  Where the control goes in X: before the first creation step that CONSUMES the
%  subject (KYC before the credit assessment; the payment authorisation before the
%  payment), held by that step's actor; failing that, before the first decision gate.
%  The subject is the sibling's input if X has it, else the first gate's object.
anchor(P, Aux2, Os, Subj, H, Before) :-
    (   memberchk(Aux2, Os) -> Subj = Aux2
    ;   member(G, P), gate(G) -> G = action(_, _, _, _, Subj, _, _)
    ;   P = [action(_, _, _, _, Subj, _, _) | _]
    ),
    (   member(action(Before, V, H, _, _, Subj, _), P), creation(V)
    ->  true
    ;   member(G2, P), gate(G2), G2 = action(Before, _, H, _, _, _, _)
    ), !.

apply_control(control(D2, _, R, C, Subj, H, Before), S0, S) :-
    flatten_process_actions(S0, P), memberchk(action(Before, _, _, T, _, _, _), P),
    atomic_list_concat([ctl, C, R], '_', Base),
    maplist(numbered_id(Base), [1, 2, 3, 4, 5, 6], [I1, I2, I3, I4, I5, I6]),
    r(Subj, sent_for_control, R1), r(Subj, received_for_control, R2), r(C, generated, R3),
    r(C, approved, R4), r(C, sent, R5), r(C, received, R6),
    Chain = [action(I1, send, H, T, Subj, R, R1),
             action(I2, receive, R, T, Subj, H, R2),
             action(I3, generate, R, T, C, Subj, R3),
             action(I4, approve, R, T, C, Subj, R4),
             action(I5, send, R, T, C, H, R5),
             action(I6, receive, H, T, C, R, R6)],
    insert_before(S0, Before, Chain, S),
    D2 = D2.

numbered_id(Base, N, Id) :- atomic_list_concat([Base, N], '_', Id).

% ===========================================================================
% Structure editing + verification
% ===========================================================================

insert_after([], _, _, []).
insert_after([X | Xs], Id, New, Out) :-
    (   X = action(Id, _, _, _, _, _, _)
    ->  append([X | New], Xs, Out)
    ;   Out = [X | Rest], insert_after(Xs, Id, New, Rest)
    ).

insert_before([], _, _, []).
insert_before([X | Xs], Id, New, Out) :-
    (   X = action(Id, _, _, _, _, _, _)
    ->  append(New, [X | Xs], Out)
    ;   Out = [X | Rest], insert_before(Xs, Id, New, Rest)
    ).

map_actions(_, [], []).
map_actions(G, [X | Xs], [Y | Ys]) :-
    (   X = action(_, _, _, _, _, _, _) -> call(G, X, Y)
    ;   X = exclusive_branch(B, Arms) -> maplist(map_arm(G), Arms, Arms1), Y = exclusive_branch(B, Arms1)
    ;   Y = X
    ),
    map_actions(G, Xs, Ys).
map_arm(G, arm(L, As), arm(L, As1)) :- map_actions(G, As, As1).

%! verify_structure(+Structured, -Verdict) is det.
%  verified | refuted(path(Which), bridges(N)). The main path and, for every
%  exclusive_branch, prefix + each non-primary arm must repair with no bridge.
%  Also the LISTED order of every path must satisfy the L3 lifecycle and custody
%  rules (declarative_core): "no bridge" alone lets repair hide a misplaced step by
%  reordering it.
verify_structure(S, Verdict) :-
    flatten_process_actions(S, P),
    findall(B-Path, branch_path(S, B, Path), Paths),
    (   bridges(P, N0), N0 > 0
    ->  Verdict = refuted(path(main), bridges(N0))
    ;   order_violations(P, V0), V0 \== []
    ->  Verdict = refuted(path(main), order(V0))
    ;   member(B-Path, Paths), bridges(Path, N), N > 0
    ->  Verdict = refuted(path(B), bridges(N))
    ;   member(B-Path, Paths), order_violations(Path, V), V \== []
    ->  Verdict = refuted(path(B), order(V))
    ;   Verdict = verified
    ).

order_violations(Path, V) :-
    ordering_constraints_from(none, Path, Ids, Cs),
    findall(c(F, T, Src), ( member(c(F, T, Src), Cs), nth0(I, Ids, F), nth0(J, Ids, T), I > J ), V).

%  A rework arm ends in loop_back(Gate): unfold the loop once — the gate runs again
%  (renamed <Gate>_round2) and the process continues after the branch.
branch_path(S, B-L, Path) :-
    append(Pre, [exclusive_branch(B, [_ | Arms]) | After], S),
    member(arm(L, ArmActs0), Arms),
    flatten_process_actions(Pre, PP),
    (   append(ArmActs, [loop_back(G)], ArmActs0)
    ->  memberchk(action(G, V, A, T, O, X, R), PP),
        atomic_list_concat([G, round2], '_', G2),
        flatten_process_actions(After, PA),
        append([PP, ArmActs, [action(G2, V, A, T, O, X, R)], PA], Path)
    ;   append(PP, ArmActs0, Path)
    ).

bridges(Acts, N) :- repair_process(Acts, R), length(Acts, A), length(R, B), N is B - A.

% ===========================================================================
% Filling
% ===========================================================================

%! fill_process(+Domain, +Structured, -Result)
%  Result = filled(Domain, Final, Applied, Skipped).
fill_process(D, S0, R) :- fill_process(D, S0, [], R).

%! fill_process(+Domain, +Structured, +Options, -Result)
%  Options: rework_loops(true) — decline gates get the returned-for-correction arm.
fill_process(D, S0, Options, Result) :-
    memberchk(synthesis(v3), Options), !,
    fill_process_v3(D, S0, Options, Result).
fill_process(D, S0, Options, Result) :-
    memberchk(synthesis(v2), Options), !,
    fill_process_v2(D, S0, Options, Result).
fill_process(D, S0, Options, filled(D, Final, Applied, Skipped)) :-
    ( memberchk(rework_loops(true), Options) -> DeclinePred = apply_decline_rework ; DeclinePred = apply_decline ),
    missing_controls(D, S0, MC),
    foldl(try_apply(apply_control, d4), MC, S0-([]-[]), S1-(A1-K1)),
    duty_conflicts(D, S1, DC),
    foldl(try_apply(apply_conflict, d3), DC, S1-(A1-K1), S2-(A2-K2)),
    decline_gaps(D, S2, DG),
    foldl(try_apply(DeclinePred, d1), DG, S2-(A2-K2), S3-(A3-K3)),
    closure_gaps(D, S0, CG),          % initiators of the ORIGINAL process only
    foldl(try_apply(apply_closure, d2), CG, S3-(A3-K3), Final-(AR-KR)),
    reverse(AR, Applied), reverse(KR, Skipped).

try_apply(Pred, Tag, Item, S0-(A-K), S-(A1-K1)) :-
    (   call(Pred, Item, S0, S1), verify_structure(S1, verified)
    ->  S = S1, A1 = [Tag-Item | A], K1 = K
    ;   S = S0, A1 = A,
        ( call(Pred, Item, S0, S2) -> verify_structure(S2, V) ; V = not_applicable ),
        K1 = [Tag-Item-V | K]
    ).

%! fill_suite(-Results) is det.  All 20 accounting processes.
fill_suite(Results) :- fill_suite([], Results).
fill_suite(Options, Results) :-
    findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds),
    findall(R, ( member(D, Ds), once(process_structured_actions(D, S)), fill_process(D, S, Options, R) ), Results).


% ===========================================================================
% Synthesis v2 (pre-registered 2026-10-18; Finding 18). Opt-in: synthesis(v2).
% ===========================================================================

fill_process_v2(D, S0, _Options, filled(D, Final, Applied, Skipped)) :-
    missing_controls(D, S0, MC),
    foldl(try_apply(apply_control, d4), MC, S0-([]-[]), S1-(A1-K1)),
    duty_conflicts(D, S1, DC),
    foldl(try_apply(apply_conflict, d3), DC, S1-(A1-K1), S2-(A2-K2)),
    decline_gaps(D, S2, DG),
    foldl(try_apply(apply_decline_rework_v2, d1), DG, S2-(A2-K2), S3-(A3-K3)),
    closure_gaps_v2(D, S0, CG),
    foldl(try_apply(apply_closure_v2(D), d2), CG, S3-(A3-K3), S4-(AR-KR)),
    retool(S0, S4, S5),
    (   verify_structure(S5, verified)
    ->  Final = S5, Extra = []
    ;   Final = S4, verify_structure(S5, V), Extra = [retool-V]
    ),
    reverse(AR, Applied), reverse(KR, Skipped0), append(Skipped0, Extra, Skipped).

% --- D1 v2: rework retraces the hand-off chain ------------------------------

apply_decline_rework_v2(gap(G, _, _, X, _), S0, S) :-
    flatten_process_actions(S0, P), memberchk(action(G, V, A, T, O, Ax, R), P),
    decline_arm(action(G, V, A, T, O, Ax, R), X, Arm),
    rework_arm_v2(P, action(G, V, A, T, O, Ax, R), X, Rework),
    insert_after(S0, G, [exclusive_branch(decline_gate(G),
                            [arm(approved, []), arm(returned_for_correction, Rework),
                             arm(declined, Arm)])], S).

%  The object to return: the subject when the gated object is a check made from it.
rework_object(P, K, A, O, X, Subj, check) :-
    nth1(J, P, action(_, CV, A, _, O, Subj, _)), J < K, creation(CV), Subj \== A, X \== A, !.
rework_object(_, _, _, O, _, O, plain).

rework_arm_v2(P, action(G, _, A, T, O, _, _), X, Arm) :-
    nth1(K, P, action(G, _, _, _, _, _, _)),
    (   X == A
    ->  r(O, corrected, R3), numbered_id(G, rw1, I1),
        Arm = [action(I1, modify, A, T, O, A, R3), loop_back(G)]
    ;   rework_object(P, K, A, O, X, Ret, Kind),
        hop_chain(P, K, Ret, A, X, Hops),                 % [X, ..., A]
        reverse(Hops, Down),                              % [A, ..., X]
        hops_steps(G, down, Ret, T, Down, 1, N1, DownSteps),
        r(Ret, corrected, RC), numbered_id(G, rw_fix, IFix),
        Fix = action(IFix, modify, X, T, Ret, X, RC),
        hops_steps(G, up, Ret, T, Hops, N1, _, UpSteps),
        (   Kind == check
        ->  r(O, updated, RU), numbered_id(G, rw_upd, IU),
            Upd = [action(IU, modify, A, T, O, Ret, RU)]
        ;   Upd = []
        ),
        append([DownSteps, [Fix], UpSteps, Upd, [loop_back(G)]], Arm)
    ).

%  The custody chain of Ret into A before step K, retraced back to X: the latest
%  send of Ret to each holder, from A back to X. No chain ending at X -> [X, A].
hop_chain(P, K, Ret, A, X, Hops) :-
    (   chain_back(P, K, Ret, A, X, [A], Back) -> Hops = Back ; Hops = [X, A] ).

chain_back(_, _, _, X, X, Acc, Acc) :- !.
chain_back(P, K, Ret, To, X, Acc, Hops) :-
    findall(J-Y, ( nth1(J, P, action(_, SV, Y, _, Ret, To, _)), J < K, sender(SV), Y \== To ), Js),
    Js \== [], last(Js, J0-Y0),
    \+ memberchk(Y0, Acc),
    chain_back(P, J0, Ret, Y0, X, [Y0 | Acc], Hops).

%  One send + receive per hop along List ([From, Next, ...]).
hops_steps(_, _, _, _, [_], N, N, []) :- !.
hops_steps(G, Dir, O, Tool, [F, T2 | Rest], N0, N, [Snd, Rcv | More]) :-
    ( Dir == down -> St1 = returned_for_correction, St2 = received_for_correction
    ; St1 = resubmitted, St2 = received_after_correction ),
    atomic_list_concat([rw, Dir, N0, s], '_', T1s), atomic_list_concat([rw, Dir, N0, r], '_', T1r),
    numbered_id(G, T1s, IS), numbered_id(G, T1r, IR),
    r(O, St1, R1), r(O, St2, R2),
    Snd = action(IS, send, F, Tool, O, T2, R1),         % tools: retool/3 gives each its own
    Rcv = action(IR, receive, T2, Tool, O, F, R2),
    N1 is N0 + 1,
    hops_steps(G, Dir, O, Tool, [T2 | Rest], N1, N, More).

% --- D2 v2: the case's initiator, told by the organisation's decision-maker ----

closure_gaps_v2(D, S, Gaps) :-
    flatten_process_actions(S, P),
    (   P = [action(_, CV, X, _, O, _, _) | _], creation(CV),
        entity_type(D, X, individual_person),
        nth1(K, P, action(Id, V, X, _, O, _, _)), sender(V), !,
        \+ ( nth1(J, P, action(_, RV, X, _, _, _, _)), J > K, receiving_pattern(RV) )
    ->  Gaps = [gap(X, O, Id)]
    ;   Gaps = []
    ).

apply_closure_v2(D, gap(X, O, _), S0, S) :-
    flatten_process_actions(S0, P),
    (   findall(L0, ( member(G, P), gate(G), G = action(_, _, L0, _, _, _, _),
                      internal_actor(D, X, L0) ), Ls), last(Ls, L)
    ->  true
    ;   findall(L0, ( member(action(_, _, L0, _, _, _, _), P), internal_actor(D, X, L0) ), Ls2),
        last(Ls2, L)
    ),
    atomic_list_concat([O, outcome_notice], '_', N),
    atomic_list_concat([cl, X, 1], '_', I1), atomic_list_concat([cl, X, 2], '_', I2),
    atomic_list_concat([cl, X, 3], '_', I3),
    r(N, generated, R1), r(N, sent, R2), r(N, received, R3),
    last(P, action(_, _, _, LT, _, _, _)),
    append(S0, [action(I1, generate, L, LT, N, L, R1),          % retool/3 gives each its own
                action(I2, send, L, LT, N, X, R2),
                action(I3, receive, X, LT, N, L, R3)], S).

internal_actor(D, X, L) :- L \== X, \+ entity_type(D, L, organization).

% --- Tools: every synthesised step uses its actor's own usual tool ------------

retool(S0, S, Out) :-
    flatten_process_actions(S0, P0),
    findall(Id, member(action(Id, _, _, _, _, _, _), P0), OrigIds),
    map_actions(retool_step(P0, OrigIds), S, Out).

retool_step(P0, OrigIds, action(Id, V, A, T, O, X, R), action(Id, V, A, T2, O, X, R)) :-
    (   memberchk(Id, OrigIds) -> T2 = T
    ;   own_tool(P0, A, T1) -> T2 = T1
    ;   T2 = T
    ).

own_tool(P0, A, T) :-
    findall(T0, member(action(_, _, A, T0, _, _, _), P0), Ts), Ts \== [],
    msort(Ts, S), clumped(S, C),
    findall(N-T1, member(T1-N, C), NTs), max_member(NMax-_, NTs),
    member(T, Ts), memberchk(T-NMax, C), !.


% ===========================================================================
% Synthesis v3 (pre-registered 2026-10-18; Finding 20). Opt-in: synthesis(v3).
% v2 plus: (1) a decision notice to the preparer after each gate; (2) rework goes
% straight back along a declared independence line instead of retracing the chain.
% ===========================================================================

fill_process_v3(D, S0, _Options, filled(D, Final, Applied, Skipped)) :-
    missing_controls(D, S0, MC),
    foldl(try_apply(apply_control, d4), MC, S0-([]-[]), S1-(A1-K1)),
    duty_conflicts(D, S1, DC),
    foldl(try_apply(apply_conflict, d3), DC, S1-(A1-K1), S2-(A2-K2)),
    decline_gaps(D, S2, DG),
    foldl(try_apply(apply_decline_rework_v3, d1), DG, S2-(A2-K2), S3-(A3-K3)),
    closure_gaps_v2(D, S0, CG),
    foldl(try_apply(apply_closure_v2(D), d2), CG, S3-(A3-K3), S4-(A4-K4)),
    findall(X, member(gap(X, _, _), CG), Initiators),
    preparer_notices(D, S4, Initiators, PN),
    foldl(try_apply(apply_preparer_notice, d2p), PN, S4-(A4-K4), S5-(AR-KR)),
    retool(S0, S5, S6),
    (   verify_structure(S6, verified)
    ->  Final = S6, Extra = []
    ;   Final = S5, verify_structure(S6, V), Extra = [retool-V]
    ),
    reverse(AR, Applied), reverse(KR, Skipped0), append(Skipped0, Extra, Skipped).

apply_decline_rework_v3(gap(G, _, _, X, _), S0, S) :-
    flatten_process_actions(S0, P), memberchk(action(G, V, A, T, O, Ax, R), P),
    decline_arm(action(G, V, A, T, O, Ax, R), X, Arm),
    (   independence_line(A, X)
    ->  rework_arm(P, action(G, V, A, T, O, Ax, R), X, Rework)      % straight back (v1 route)
    ;   rework_arm_v2(P, action(G, V, A, T, O, Ax, R), X, Rework)   % retrace the chain
    ),
    insert_after(S0, G, [exclusive_branch(decline_gate(G),
                            [arm(approved, []), arm(returned_for_correction, Rework),
                             arm(declined, Arm)])], S).

%! preparer_notices(+D, +S, +Initiators, -Notices)  notice(Gate, Preparer)
preparer_notices(D, S, Initiators, Ns) :-
    flatten_process_actions(S, P),
    findall(notice(G, Y),
            ( nth1(K, P, Act), gate(Act), Act = action(G, _, A, _, O, _, _),
              findall(Y0, ( nth1(J, P, action(_, SV, Y0, _, O, A, _)), J < K, sender(SV), Y0 \== A ), Ys),
              last(Ys, Y),
              entity_type(D, Y, individual_person),
              \+ memberchk(Y, Initiators) ),
            Ns0),
    sort(Ns0, Ns).

apply_preparer_notice(notice(G, Y), S0, S) :-
    flatten_process_actions(S0, P), memberchk(action(G, _, A, T, O, _, _), P),
    atomic_list_concat([O, decision_notice], '_', N),
    maplist(numbered_id(G), [pn1, pn2, pn3], [I1, I2, I3]),
    r(N, generated, R1), r(N, sent, R2), r(N, received, R3),
    New = [action(I1, generate, A, T, N, O, R1),
           action(I2, send, A, T, N, Y, R2),
           action(I3, receive, Y, T, N, A, R3)],
    (   append(Pre, [exclusive_branch(decline_gate(G), Arms) | Post], S0)
    ->  append([Pre, [exclusive_branch(decline_gate(G), Arms)], New, Post], S)
    ;   insert_after(S0, G, New, S)
    ).

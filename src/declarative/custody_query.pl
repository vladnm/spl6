% custody_query.pl — "why hasn't this happened?" (Phase XV / P15-A, W5-L)
%
% docs/sempl_next_steps.md "Phase XV", P15-A, and the skeleton slice (D5).
% Custody reasoning lets the machine EXPLAIN a situation, not just validate it:
% "Assembly of X has not started because the assembler does not hold part Y; step
% s7 (the warehouse sends Y) has not run." why_not/4 answers it from the L3
% lifecycle and custody rules (declarative_core: creation-before-use, custody
% hand-over, custody-before-use) and the declared step order, given which steps
% have run. Read-only and deterministic.
%
% Exported predicates:
%   why_not/4         +Process, +Executed, +StepId, -Answer
%                     Process = domain(D) | actions(Actions)
%                     Answer  = ready
%                             | blocked([blocker(missing(O), holder(H), supplier(Steps), rule(R))])
%                             | unknown_step
%   why_not_text/4    +Process, +StepId, +Answer, -Text
%   custody_stalls/4  +Process, +Log, +Options, -report(Stalls, Blocked, Handoffs)
%                     (P15-B) Log = [event(StepId, Time), ...] for one case.
%                     Options: as_of(T) (default: the last event time),
%                              normal_delay(D) (default 1),
%                              delays(Pairs) (StepId-Delay, as step_delays/3
%                              returns them) or
%                              reference_logs(Logs) (per-step maximum delay
%                              observed in clean logs, default for unseen steps
%                              the overall maximum).
%                     Stalls  = [stall(StepId, ready_since(T), waited(W), normal(N))]
%                     Blocked = [blocked(StepId, Blockers)] (not run, and
%                               explained by custody: not a stall)
%                     Handoffs = [handoff(custody, Target, unexplained_stall(
%                                Domain, StepId, context(...)))], Target ∈
%                                {outcome_symmetry, assumption_audit}
%   step_delays/3     +Process, +Log, -Pairs   StepId-Delay for every run step

:- module(custody_query, [why_not/4, why_not_text/4, custody_stalls/4, step_delays/3]).
:- use_module('../sempl_paths').

:- use_module(sempl(declarative_core), [ordering_constraints_from/4]).
:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs), [pairs_values/2]).

process_steps(domain(D), D, Acts) :- !, once(process_actions(D, Acts)).
process_steps(prepared(N, Acts, _), N, Acts) :- !.
process_steps(actions(Acts), workspace, Acts).

%  A process with its constraints computed once (for repeated queries).
prepare(Process, prepared(N, Acts, Cs)) :-
    process_steps(Process, N, Acts),
    constraints_of(Process, N, Acts, Cs).

constraints_of(prepared(_, _, Cs), _, _, Cs) :- !.
constraints_of(_, Name, Acts, Cs) :- ordering_constraints_from(Name, Acts, _, Cs).

%! why_not(+Process, +Executed, +StepId, -Answer) is det.
why_not(Process, Executed, StepId, Answer) :-
    process_steps(Process, Name, Acts),
    (   \+ memberchk(action(StepId, _, _, _, _, _, _), Acts)
    ->  Answer = unknown_step
    ;   constraints_of(Process, Name, Acts, Cs),
        findall(F-Src, ( member(c(F, StepId, Src), Cs), \+ memberchk(F, Executed) ), Missing0),
        sort(Missing0, Missing),
        (   Missing == []
        ->  Answer = ready
        ;   findall(blocker(missing(O), holder(H), supplier([F]), rule(Src)),
                    ( member(F-Src, Missing),
                      memberchk(action(F, _, _, _, FO, _, _), Acts),
                      blocked_object(Src, F, FO, StepId, Acts, O),
                      holder_now(O, Executed, Acts, H) ),
                    Bs0),
            sort(Bs0, Bs),
            Answer = blocked(Bs)
        )
    ).

%  The object the supplier step makes available to the blocked step.
blocked_object(_, _, FO, _, _, FO).

%  Who holds O among the steps that have run: the actor of the last executed step
%  that created or received it (or that sent it, before the receipt); nobody if
%  none has run.
holder_now(O, Executed, Acts, H) :-
    findall(A, ( member(action(I, _, A, _, O, _, _), Acts), memberchk(I, Executed) ), As),
    (   last(As, H0) -> H = H0 ; H = nobody ).

% ===========================================================================
% Event-log stall detection (P15-B)
% ===========================================================================
%
% Replay one case. A step becomes READY at the earliest time t (0, or an event
% time) at which why_not/4 answers `ready` for the steps run by t. A step that
% has not run by as_of(T) is
%   blocked  when custody explains it (why_not/4 answers blocked(...)), and
%   stalled  when it has been ready for longer than its normal delay: custody
%            says nothing stops it, so something undeclared does. The stall is
%            handed off to outcome symmetry (a candidate undeclared condition)
%            and to assumption identification (W5-B).
% A step ready for no longer than its normal delay is still waiting, not stalled.

%! custody_stalls(+Process, +Log, +Options, -Report) is det.
custody_stalls(Process0, Log, Options, report(Stalls, Blocked, Handoffs)) :-
    prepare(Process0, Process),
    process_steps(Process, Name, Acts),
    msort_events(Log, Events),
    run_steps(Events, Run),
    (   memberchk(as_of(AsOf), Options) -> true
    ;   last_time(Events, AsOf)
    ),
    normal_delays(Process, Options, DelayOf),
    findall(Id, ( member(action(Id, _, _, _, _, _, _), Acts), \+ memberchk(Id, Run) ), NotRun0),
    sort(NotRun0, NotRun),
    findall(blocked(S, Bs),
            ( member(S, NotRun), executed_by(Events, AsOf, Ex),
              why_not(Process, Ex, S, blocked(Bs)) ),
            Blocked),
    findall(stall(S, ready_since(T), waited(W), normal(N)),
            ( member(S, NotRun), \+ memberchk(blocked(S, _), Blocked),
              ready_time(Process, Events, AsOf, S, T),
              W is AsOf - T, call(DelayOf, S, N), W > N ),
            Stalls),
    findall(handoff(custody, Target, unexplained_stall(Name, S, context(ready_since(T), as_of(AsOf), executed(Ex)))),
            ( member(stall(S, ready_since(T), _, _), Stalls),
              executed_by(Events, AsOf, Ex),
              member(Target, [outcome_symmetry, assumption_audit]) ),
            Handoffs).

%! step_delays(+Process, +Log, -Pairs) is det.
%  For every step that ran: its time minus the time it became ready.
step_delays(Process0, Log, Pairs) :-
    prepare(Process0, Process),
    msort_events(Log, Events),
    findall(S-D, ( member(event(S, TS), Events),
                   ready_time(Process, Events, TS, S, TR),
                   D is TS - TR ),
            Pairs).

msort_events(Log, Events) :-
    findall(T-event(S, T), member(event(S, T), Log), Ps),
    keysort(Ps, Sorted),
    pairs_values(Sorted, Events).

run_steps(Events, Run) :- findall(S, member(event(S, _), Events), Run0), sort(Run0, Run).

last_time([], 0) :- !.
last_time(Events, T) :- last(Events, event(_, T)).

%  Steps that ran strictly before time T.
executed_before(Events, T, Ex) :- findall(S, ( member(event(S, TS), Events), TS < T ), Ex).
%  Steps that ran at or before time T.
executed_by(Events, T, Ex) :- findall(S, ( member(event(S, TS), Events), TS =< T ), Ex).

%  The earliest candidate time t =< Limit at which S is ready on the steps run
%  by t (for a step that ran at Limit: on the steps run strictly before it).
ready_time(Process, Events, Limit, S, T) :-
    findall(TE, ( member(event(_, TE), Events), TE < Limit ), Ts0),
    sort([0 | Ts0], Ts),
    member(T, Ts),
    executed_by(Events, T, Ex0),
    executed_before(Events, Limit, Before),
    intersection(Ex0, Before, Ex),
    why_not(Process, Ex, S, ready), !.

%  Normal delay per step: a fixed number, or the per-step maximum over clean
%  reference logs (the overall maximum for a step those logs never ran).
normal_delays(Process, Options, DelayOf) :-
    (   (   memberchk(delays(All), Options) -> true
        ;   memberchk(reference_logs(Logs), Options),
            findall(S-D, ( member(L, Logs), step_delays(Process, L, Ps), member(S-D, Ps) ), All)
        )
    ->  (   All == [] -> Max = 1 ; pairs_values(All, Vs), max_list(Vs, Max) ),
        DelayOf = reference_delay(All, Max)
    ;   (   memberchk(normal_delay(N), Options) -> true ; N = 1 ),
        DelayOf = fixed_delay(N)
    ).

fixed_delay(N, _, N).
reference_delay(All, Max, S, N) :-
    findall(D, member(S-D, All), Ds),
    (   Ds == [] -> N = Max ; max_list(Ds, N) ).

%! why_not_text(+Process, +StepId, +Answer, -Text) is det.
why_not_text(Process, StepId, Answer, Text) :-
    process_steps(Process, _, Acts),
    (   memberchk(action(StepId, V, A, _, O, _, _), Acts) -> true ; V = '?', A = '?', O = '?' ),
    words(A, AW), words(O, OW),
    (   Answer == ready
    ->  third(V, VT),
        format(atom(Text), 'Step ~w (the ~w ~w the ~w) is ready: everything it needs is in place. If it has not happened, custody does not explain why (an unexplained stall).',
               [StepId, AW, VT, OW])
    ;   Answer = blocked(Bs)
    ->  findall(T, ( member(blocker(missing(M), holder(H), supplier([F]), rule(R)), Bs),
                     memberchk(action(F, FV, FA, _, _, FX, _), Acts),
                     words(M, MW), words(FA, FAW), words(FX, FXW),
                     holder_phrase(H, M, HP), rule_phrase(R, RP),
                     third(FV, FVT),
                     format(atom(T), 'the ~w — ~w; step ~w (the ~w ~w the ~w, counterpart: the ~w) has not run (~w)',
                            [MW, HP, F, FAW, FVT, MW, FXW, RP]) ),
                Ts),
        atomic_list_concat(Ts, '; and ', TA),
        third(V, VT),
        format(atom(Text), 'Step ~w (the ~w ~w the ~w) has not started because of ~w.', [StepId, AW, VT, OW, TA])
    ;   format(atom(Text), 'Step ~w is not part of this process.', [StepId])
    ).

holder_phrase(nobody, _, 'it does not exist yet') :- !.
holder_phrase(H, _, P) :- words(H, HW), format(atom(P), 'the ~w holds it', [HW]).

rule_phrase(creation_before_use, 'it must be created before it is used').
rule_phrase(custody_handover, 'a hand-over is sent before it is received').
rule_phrase(custody_before_use, 'the actor must receive it before using it').
rule_phrase(step_precedes, 'a declared step order').
rule_phrase(object_sequence, 'a declared object order').

words(A, W) :- atomic_list_concat(Ps, '_', A), atomic_list_concat(Ps, ' ', W).

third(V, T) :-
    (   member(S, [s, sh, ch, x, z]), atom_concat(_, S, V) -> atom_concat(V, es, T)
    ;   atom_concat(B, y, V), sub_atom(B, _, 1, 0, C), \+ memberchk(C, [a, e, i, o, u]) -> atom_concat(B, ies, T)
    ;   atom_concat(V, s, T)
    ).

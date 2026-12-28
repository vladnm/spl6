% attempt_controller.pl — the discipline of attempts (P5-B, W5-I)
%
% Phase V deliverable (docs/sempl_next_steps.md "Phase V", P5-B; ../AIFramework/
% 5-Work5_Directions.md §14, §9 W5-I). Scores each (ProblemDefinition_k, Method_k)
% attempt, classifies a failure into method_mismatch | problem_misspecification |
% underspecified, and routes to refine_problem_definition (W5-C's revision
% operation, reused unmodified against problem_definition.pl's `expected` field)
% | construct_next_method (try the next registered candidate) | escalate.
%
% THE KEY DESIGN PROBLEM, SOLVED (not papered over): a single observation
% "method M produced object X but Y was expected" is, ON ITS OWN, AMBIGUOUS
% between "the METHOD was wrong" (some OTHER registered method genuinely
% produces Y) and "the QUESTION was wrong" (no registered method can ever
% produce Y). Resolving this ambiguity needs a real, checkable signal:
% `achievable_by_some_candidate/3` asks whether ANY candidate method for this
% situation actually produces the object Y — if so, the method choice is
% refutable (method_mismatch, try a different candidate); if NOT, the
% EXPECTATION itself is unachievable as stated (problem_misspecification, the
% question needs revising, not the method). This discriminator is what makes
% the controller more than a coin-flip between its two moves.
%
% HONEST SCOPE: with the CURRENT method catalog (every registered method in
% `methods_ontology.pl` is, by its own design discipline, unconditionally
% bridge-free for any Subject — "ALL 6 repair with ZERO bridges"), the
% `introduces_bridges` verdict is a LOGICALLY real but NOT currently REACHABLE
% method_mismatch trigger — no registered method today ever hits it. It is kept
% in the classifier for when a future, genuinely-incomplete constructed method
% (P5-A) is tried, not claimed as exercised by this build's tests.
%
% THE COMBINED P5-A/P5-B LOOP (Phase XXI, Phase V end-to-end demo, 2026-11-07).
% Opt-in: run_controller(Id, [construct(Adapter)], Outcome). Without the option
% every move, baseline and locked result is exactly as before. With it:
%   underspecified (zero registered methods) routes to construct_next_method
%   instead of escalate; when no REGISTERED candidate remains, the move calls
%   method_construction:construct_method/4 (the oracle adapter for determinism)
%   for the problem's situation, verified in the sandbox for the situation's
%   conclusion kind (situation_conclusion/2) — not for the problem's expectation,
%   so the question is still tested against what the new method produces. A
%   constructed method is then an ordinary attempt: run, classified (the
%   discriminator now also asks the constructed methods), refined or solved.
%   The problem's priors carry the gap evidence handed to the constructor.
%
% Exported predicates:
%   run_attempt/4                  +Id, +Version, +Method, -Verdict
%   classify_attempt/5             +Id, +Version, +Method, +Verdict, -FailureMode
%   route/2                        +FailureMode, -Move
%   refine_problem_definition/5    +Id, +Version, +Method, +Verdict, -Outcome  (gated, K2)
%   next_candidate_method/4        +Id, +Version, +Tried, -NextMethod
%   run_controller/3               +Id, +Options, -Outcome          (full controller;
%                                  option construct(Adapter) connects P5-A, below)
%   run_method_only_retry/3        +Id, +Options, -Outcome          (baseline)
%   run_problem_only_retry/3       +Id, +Options, -Outcome          (baseline)
%   controller_status/2            +Outcome, -Status
%   controller_transcript/2        +Outcome, -Events
%   controller_attempt_count/2     +Outcome, -N
%   attempt_controller_snapshot/1  -Snapshot   (non-mutation invariant)
%   print_controller_transcript/1  +Outcome

:- module(attempt_controller, [
    run_attempt/4,
    classify_attempt/5,
    route/2,
    refine_problem_definition/5,
    next_candidate_method/4,
    run_controller/3,
    run_method_only_retry/3,
    run_problem_only_retry/3,
    controller_status/2,
    controller_transcript/2,
    controller_attempt_count/2,
    attempt_controller_snapshot/1,
    print_controller_transcript/1
]).
:- use_module('../sempl_paths').

:- use_module(sempl(problem_definition),
              [problem_definition_at/3, revise_expected/3]).
:- use_module(sempl_data(methods_ontology), [method_actions/3, candidate_methods/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(method_construction),
              [construct_method/4, constructed_method/4, sandbox_verify_skeleton/5,
               situation_conclusion/2]).
:- use_module(sempl(revision_gate), [admit_revision/5]).
:- use_module(sempl(goal_operators), [propose/4, admit/3, adopt/3, situation_broader/2, method_excluded/2]).
:- use_module(library(lists)).

default_max_attempts(5).


% ---------------------------------------------------------------------------
% 1. Run one attempt
% ---------------------------------------------------------------------------

%! run_attempt(+Id, +Version, +Method, -Verdict) is det.
%  Verdict = verified(actions(Repaired))
%          | refuted(no_candidates_registered)   % zero methods exist for this situation
%          | refuted(no_such_method)             % Method isn't a constructible candidate
%          | refuted(introduces_bridges(N0,N1))  % method ran but left incomplete (honest: not
%                                                 % reachable by any CURRENT registered method)
%          | refuted(wrong_result(Actual, Expected)).
run_attempt(Id, Version, Method, Verdict) :-
    problem_definition_at(Id, Version, record(situation(Situation), expected(ExpectedObj), constraints(Cons), _)),
    candidate_methods(Situation, Cands),
    ( method_excluded(Cons, Method)          % Work 6 S2: a declared constraint (none on older problems)
    -> Verdict = refuted(constraint_excludes(excluded_method(Method)))
    ; constructed_method(Method, Situation, Skeleton, _)
    -> run_constructed(Id, Situation, Skeleton, ExpectedObj, Verdict)
    ; Cands == []
    -> Verdict = refuted(no_candidates_registered)
    ; \+ catch(method_actions(Method, Id, _), _, fail)
    -> Verdict = refuted(no_such_method)
    ; method_actions(Method, Id, Actions),
      repair_process(Actions, Repaired),
      length(Actions, N0), length(Repaired, N1),
      ( N1 =\= N0
      -> Verdict = refuted(introduces_bridges(N0, N1))
      ; last(Repaired, action(_, _, _, _, ProducedObj, _, _)),
        ( ( ProducedObj == ExpectedObj ; ExpectedObj == open )   % S2: an open slot accepts any verified conclusion
        -> Verdict = verified(actions(Repaired))
        ; Verdict = refuted(wrong_result(ProducedObj, ExpectedObj)) ) ) ).

%  A constructed method runs through the same sandbox that verified it.
run_constructed(Id, Situation, Skeleton, ExpectedObj, Verdict) :-
    situation_conclusion(Situation, Tag),
    sandbox_verify_skeleton(Situation, Id, Skeleton, Tag, SV),
    ( SV = verified(actions(Repaired))
    -> last(Repaired, action(_, _, _, _, ProducedObj, _, _)),
       ( ProducedObj == ExpectedObj
       -> Verdict = verified(actions(Repaired))
       ;  Verdict = refuted(wrong_result(ProducedObj, ExpectedObj)) )
    ;  Verdict = SV ).

% ---------------------------------------------------------------------------
% 2. Classify a failure (the discriminator)
% ---------------------------------------------------------------------------

%! classify_attempt(+Id, +Version, +Method, +Verdict, -FailureMode) is det.
classify_attempt(_Id, _Version, _Method, refuted(no_candidates_registered), underspecified) :- !.
classify_attempt(_Id, _Version, _Method, refuted(no_such_method), method_mismatch) :- !.
classify_attempt(_Id, _Version, _Method, refuted(introduces_bridges(_, _)), method_mismatch) :- !.
classify_attempt(_Id, _Version, _Method, refuted(does_not_produce(_)), method_mismatch) :- !.
classify_attempt(_Id, _Version, _Method, refuted(malformed_construction), method_mismatch) :- !.
classify_attempt(_Id, _Version, _Method, refuted(constraint_excludes(_)), over_constrained) :- !.
classify_attempt(Id, Version, _Method, refuted(wrong_result(_Actual, Expected)), FailureMode) :- !,
    problem_definition_at(Id, Version, record(situation(Situation), _, _, _)),
    candidate_methods(Situation, Cands),
    ( ( achievable_by_some_candidate(Id, Cands, Expected)
      ; achievable_by_a_constructed_method(Id, Situation, Expected) )
    -> FailureMode = method_mismatch
    ;  FailureMode = problem_misspecification ).

%! achievable_by_some_candidate(+Id, +Cands, +Expected) is semidet.
%  True iff SOME registered candidate for this situation genuinely produces
%  Expected for this Subject — the real signal that distinguishes "wrong
%  method, right question" from "question unachievable by anything registered".
achievable_by_some_candidate(Id, Cands, Expected) :-
    member(M, Cands),
    catch(method_actions(M, Id, Actions), _, fail),
    last(Actions, action(_, _, _, _, Expected, _, _)),
    !.

achievable_by_a_constructed_method(Id, Situation, Expected) :-
    constructed_method(_, Situation, Skeleton, _),
    situation_conclusion(Situation, Tag),
    sandbox_verify_skeleton(Situation, Id, Skeleton, Tag, verified(actions(R))),
    last(R, action(_, _, _, _, Expected, _, _)),
    !.

% ---------------------------------------------------------------------------
% 3. Routing + the two moves
% ---------------------------------------------------------------------------

%! route(+FailureMode, -Move) is det.
route(problem_misspecification, refine_problem_definition).
route(method_mismatch, construct_next_method).
route(underspecified, escalate).
route(over_constrained, construct_next_method).   % S2: a constraint excludes this method; try the next

%! refine_problem_definition(+Id, +Version, +Method, +Verdict, -Outcome) is det.
%  Only applicable when the attempt actually PRODUCED something (wrong_result). The
%  controller PROPOSES the observed result as the corrected expectation; since
%  2026-11-07 (Phase XX discovery K2) it no longer adopts its own revision: the
%  independent revision_gate re-derives what Method produces and admits or refuses.
%  Outcome = revised(NewVersion) | refused(Reason) | not_applicable
%  Work 6 S2: expressed as the goal operator replace_expected (same gate, same revision).
refine_problem_definition(Id, Version, Method, refuted(wrong_result(ActualObj, _)), Outcome) :- !,
    propose(replace_expected(ActualObj), Id, Version, P),
    adopt(P, Method, O),
    (   O = revised(NewVersion, _) -> Outcome = revised(NewVersion)
    ;   O = refused(Why), Outcome = refused(Why)
    ).
refine_problem_definition(_, _, _, _, not_applicable).

%! next_candidate_method(+Id, +Version, +Tried, -NextMethod) is semidet.
next_candidate_method(Id, Version, Tried, NextMethod) :-
    problem_definition_at(Id, Version, record(situation(Situation), _, _, _)),
    candidate_methods(Situation, Cands),
    member(NextMethod, Cands),
    \+ memberchk(NextMethod, Tried),
    !.

% ---------------------------------------------------------------------------
% 4. The bounded state machine (full controller + 2 single-move baselines)
% ---------------------------------------------------------------------------

%! run_controller(+Id, +Options, -Outcome) is det.
%  Policy = full: route/2 decides the move from the classified failure mode.
%  Policy = operators (Work 6 S2, opt-in via the option `operators`): the goal operators
%  relax, generalise and specialise join the two moves (goal_operators.pl).
run_controller(Id, Options, Outcome) :-
    (   memberchk(construct(Adapter), Options) -> Policy = constructive(Adapter)
    ;   memberchk(operators, Options) -> Policy = operators
    ;   Policy = full
    ),
    run_with_policy(Id, Options, Policy, Outcome).

%! run_method_only_retry(+Id, +Options, -Outcome) is det.
%  BASELINE: never revises the problem definition — always tries the next
%  candidate method, regardless of classification.
run_method_only_retry(Id, Options, Outcome) :-
    run_with_policy(Id, Options, method_only, Outcome).

%! run_problem_only_retry(+Id, +Options, -Outcome) is det.
%  BASELINE: never switches method — always revises the problem definition
%  (when mechanically possible), regardless of classification.
run_problem_only_retry(Id, Options, Outcome) :-
    run_with_policy(Id, Options, problem_only, Outcome).

run_with_policy(Id, Options, Policy, outcome(Status, Transcript)) :-
    initial_method(Id, Options, Method0),
    max_attempts_opt(Options, MaxA),
    drive(Id, 1, Method0, [], 0, MaxA, Policy, [], Status, LogOut),
    reverse(LogOut, Transcript).

initial_method(Id, Options, Method) :-
    ( member(initial_method(M), Options)
    -> Method = M
    ;  problem_definition_at(Id, 1, record(situation(S), _, _, _)),
       candidate_methods(S, Cands),
       ( Cands = [First | _] -> Method = First ; Method = none ) ).

max_attempts_opt(Options, N) :-
    ( member(max_attempts(N), Options) -> true ; default_max_attempts(N) ).

%! decide_move(+Policy, +FailureMode, -Move) is det.
decide_move(full, FailureMode, Move) :- route(FailureMode, Move).
decide_move(constructive(_), underspecified, construct_next_method) :- !.
decide_move(constructive(_), FailureMode, Move) :- route(FailureMode, Move).
decide_move(method_only, _FailureMode, construct_next_method).
decide_move(problem_only, _FailureMode, refine_problem_definition).
decide_move(operators, underspecified, goal_op(generalise)) :- !.
decide_move(operators, problem_misspecification, goal_op(specialise_or_replace)) :- !.
decide_move(operators, FailureMode, Move) :- route(FailureMode, Move).

drive(Id, Version, Method, Tried, Attempt, MaxA, Policy, LogIn, Status, LogOut) :-
    run_attempt(Id, Version, Method, Verdict),
    ( Verdict = verified(_)
    -> Status = solved(Id, Version, Method),
       LogOut = [event(solved, Id, Version, Method) | LogIn]
    ;  classify_attempt(Id, Version, Method, Verdict, FailureMode),
       LogMid = [event(attempt, Version, Method, Verdict, FailureMode) | LogIn],
       ( Attempt >= MaxA
       -> Status = escalated(budget_exhausted),
          LogOut = [event(escalate, budget_exhausted) | LogMid]
       ;  decide_move(Policy, FailureMode, Move),
          Attempt1 is Attempt + 1,
          take_move(Move, Id, Version, Method, Tried, Verdict, FailureMode, Attempt1, MaxA,
                     Policy, LogMid, Status, LogOut) ) ).

take_move(escalate, _Id, _Version, _Method, _Tried, _Verdict, FailureMode, _Attempt1, _MaxA,
          _Policy, LogMid, escalated(FailureMode), [event(escalate, FailureMode) | LogMid]).
take_move(refine_problem_definition, Id, Version, Method, Tried, Verdict, _FailureMode, Attempt1, MaxA,
          Policy, LogMid, Status, LogOut) :-
    refine_problem_definition(Id, Version, Method, Verdict, Outcome),
    (   Outcome = revised(NewVersion)
    ->  drive(Id, NewVersion, Method, Tried, Attempt1, MaxA, Policy,
              [event(refine, NewVersion), event(admitted, revision_gate, Version) | LogMid],
              Status, LogOut)
    ;   Outcome = refused(Why)
    ->  Status = escalated(revision_refused(Why)),
        LogOut = [event(escalate, revision_refused(Why)) | LogMid]
    ;   Status = escalated(cannot_refine),
        LogOut = [event(escalate, cannot_refine) | LogMid] ).
take_move(goal_op(generalise), Id, Version, _Method, _Tried, _Verdict, FailureMode, Attempt1, MaxA,
          Policy, LogMid, Status, LogOut) :- !,
    (   propose(generalise, Id, Version, P)
    ->  operator_step(P, none, Id, Attempt1, MaxA, Policy, LogMid, Status, LogOut)
    ;   Status = escalated(FailureMode), LogOut = [event(escalate, FailureMode) | LogMid]
    ).
take_move(goal_op(specialise_or_replace), Id, Version, Method, Tried, Verdict, FailureMode, Attempt1, MaxA,
          Policy, LogMid, Status, LogOut) :- !,
    problem_definition_at(Id, Version, record(situation(S), _, _, _)),
    (   situation_broader(N, S), propose(specialise(N), Id, Version, P), admit(P, Method, admitted(_))
    ->  operator_step(P, Method, Id, Attempt1, MaxA, Policy, LogMid, Status, LogOut)
    ;   take_move(refine_problem_definition, Id, Version, Method, Tried, Verdict, FailureMode, Attempt1, MaxA,
                  Policy, LogMid, Status, LogOut)
    ).
take_move(construct_next_method, Id, Version, Method, Tried, _Verdict, _FailureMode, Attempt1, MaxA,
          Policy, LogMid, Status, LogOut) :-
    ( next_candidate_method(Id, Version, [Method | Tried], NextMethod)
    -> drive(Id, Version, NextMethod, [Method | Tried], Attempt1, MaxA, Policy,
             [event(construct, NextMethod) | LogMid], Status, LogOut)
    ;  Policy == operators,
       problem_definition_at(Id, Version, record(_, _, constraints(Cons), _)),
       member(excluded_method(M), Cons), propose(relax(excluded_method(M)), Id, Version, P),
       admit(P, Method, admitted(_))
    -> operator_step(P, Method, Id, Attempt1, MaxA, Policy, LogMid, Status, LogOut)
    ;  Policy = constructive(Adapter)
    -> construct_new_method(Id, Version, Adapter, COutcome),
       ( COutcome = constructed(CId, _, Skeleton), \+ memberchk(CId, [Method | Tried])
       -> drive(Id, Version, CId, [Method | Tried], Attempt1, MaxA, Policy,
                [event(construct_new, CId, Skeleton) | LogMid], Status, LogOut)
       ;  Status = escalated(construction_failed(COutcome)),
          LogOut = [event(escalate, construction_failed(COutcome)) | LogMid] )
    ;  Status = escalated(no_candidates),
       LogOut = [event(escalate, no_candidates) | LogMid] ).

%  Work 6 S2: adopt a goal-operator proposal (its admission check runs inside adopt/3), then
%  drive the new version from its situation's first candidate (relax: the unblocked method).
operator_step(P, Method, Id, Attempt1, MaxA, Policy, LogMid, Status, LogOut) :-
    P = proposal(Op, _, _, _),
    adopt(P, Method, O),
    (   O = revised(NV, Why)
    ->  ( Op = relax(excluded_method(M)) -> Next = M
        ; problem_definition_at(Id, NV, record(situation(S2), _, _, _)), candidate_methods(S2, [Next|_]) -> true
        ; Next = none ),
        drive(Id, NV, Next, [], Attempt1, MaxA, Policy,
              [event(operator, Op, NV, Why) | LogMid], Status, LogOut)
    ;   O = refused(Why),
        Status = escalated(operator_refused(Op, Why)),
        LogOut = [event(escalate, operator_refused(Op, Why)) | LogMid]
    ).

%  P5-A for this problem's situation; the first prior is the gap evidence.
construct_new_method(Id, Version, Adapter, Outcome) :-
    problem_definition_at(Id, Version, record(situation(S), _, _, priors(Priors))),
    ( situation_conclusion(S, Tag)
    -> ( Priors = [Gap | _] -> true ; Gap = none ),
       construct_method(method_problem(Id, S, expected(Tag), gap(Gap)), Adapter, [], Outcome)
    ;  Outcome = no_conclusion_kind(S) ).

% ---------------------------------------------------------------------------
% 5. Accessors + non-mutation + reporting
% ---------------------------------------------------------------------------

controller_status(outcome(Status, _), Status).
controller_transcript(outcome(_, Transcript), Transcript).

controller_attempt_count(outcome(_, Transcript), N) :-
    include([E]>>(E = event(attempt, _, _, _, _)), Transcript, Attempts),
    length(Attempts, N).

%! attempt_controller_snapshot(-Snapshot) is det.
attempt_controller_snapshot(counts(OS, SP)) :-
    aggregate_all(count, process_model:object_sequence(_, _, _, _), OS),
    aggregate_all(count, step_pp(_, _, _), SP).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T, _).

print_controller_transcript(Outcome) :-
    controller_transcript(Outcome, Transcript),
    forall(member(Event, Transcript), format("  ~q~n", [Event])),
    controller_status(Outcome, Status),
    format("STATUS: ~q~n", [Status]).

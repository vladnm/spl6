% process_model/repair.pl — a section of the process_model module (included, not a module)
%
% Process repair: knowledge gaps turned into bridge actions.
% Loaded by `:- include` from src/kernel/process_model.pl; it shares that module's
% imports and declarations and cannot be loaded on its own.

% ============================================================================
% PROCESS REPAIR / AUTO-CORRECTION
%
% When a gap is discovered in the knowledge trace the engine can automatically
% insert a corrective "bridge" action into the process, turning detection into
% correction.  The repair loop iterates until the process converges (no new
% gaps remain) or a safety limit is reached.
%
% Correction rules
% ----------------
%   access_gap(StepId, Actor, Object, held_by(Holder), Bridge)
%     → Insert  action(bridge_<StepId>_<N>, Bridge, Holder, system,
%                      Object, Actor, Object:Bridge)
%       immediately before StepId.
%       Holder delivers Object to Actor via Bridge pattern.
%
%   existence_gap(StepId, Object, SuggestedPattern, _)
%     → Insert  action(create_<StepId>_<N>, SuggestedPattern,
%                      external_agent, system, Object, '', Object:SuggestedPattern)
%       immediately before StepId.
%       An external agent creates the object.  On the next repair pass the
%       engine will then detect an access_gap and insert a transfer too.
%
% This two-pass behaviour for existence gaps is intentional: it models that
% first something must be created (by whom?), and only then transferred.
%
% API
% ---
%   repair_process_once(+Actions, -Repaired, -InsertedCount)
%     One pass: insert one bridge per gap.  InsertedCount > 0 means the
%     process changed.
%
%   repair_process(+Actions, -Repaired)
%     Iterate repair_process_once until InsertedCount = 0 (stable) or 20
%     iterations (safety limit).  Returns the fully corrected action list.
%
%   print_repaired_process(+Original, +Repaired)
%     Summary diff: added bridge actions highlighted.
% ============================================================================

%! gap_to_bridge_action(+Gap:compound, +OrigActions:list, +Seq:integer, -BridgeAction:compound) is det.
%  Converts a knowledge gap term into the corrective action to insert.
%
%  access_gap cases (based on bridge pattern type):
%   - intake_pattern (learn, receive, …): Actor actively pulls Object
%   - delivery_pattern (send, transfer, …): Holder pushes Object to Actor
%
%  existence_gap case:
%   - transfer-type objects (external input) → external_agent
%   - generate-type objects at a send step   → AuxObject (recipient) is the creator
gap_to_bridge_action(access_gap(StepId, Actor, Object, held_by(_Holder), Bridge),
                     _OrigActions, Seq,
                     action(BId, Bridge, Actor, system, Object, '', Result)) :-
    intake_pattern(Bridge), !,
    atomic_list_concat([bridge, StepId, Seq], '_', BId),
    atomic_list_concat([Object, Bridge], ':', Result).
gap_to_bridge_action(access_gap(StepId, Actor, Object, held_by(Holder), Bridge),
                     _OrigActions, Seq,
                     action(BId, Bridge, Holder, system, Object, Actor, Result)) :-
    atomic_list_concat([bridge, StepId, Seq], '_', BId),
    atomic_list_concat([Object, Bridge], ':', Result).
gap_to_bridge_action(existence_gap(StepId, Object, SuggestedPat, _),
                     OrigActions, Seq,
                     action(BId, SuggestedPat, Creator, system, Object, '', Result)) :-
    infer_existence_gap_creator(StepId, Object, SuggestedPat, OrigActions, Creator),
    atomic_list_concat([create, StepId, Seq], '_', BId),
    atomic_list_concat([Object, SuggestedPat], ':', Result).

%! infer_existence_gap_creator(+StepId, +Object, +SuggestedPat, +Actions, -Creator) is det.
%  Determines who should be credited as the creator of a missing object.
%
%  Rules (in priority order):
%  1. transfer-type gap → external_agent (object originates outside the process)
%  2. generate-type gap at a send step where the recipient is a real actor
%       → recipient (AuxObject) is the generator  (e.g. microsoft sets the price
%          for a key before the user can send payment for it)
%  3. default → external_agent
infer_existence_gap_creator(_, _, transfer, _, external_agent) :- !.
infer_existence_gap_creator(StepId, Object, generate, Actions, AuxObject) :-
    member(action(StepId, send, _, _, Object, AuxObject, _), Actions),
    AuxObject \= '', AuxObject \= 'unspecified', AuxObject \= external_agent, !.
infer_existence_gap_creator(_, _, _, _, external_agent).

%! insert_before_step(+New:compound, +BeforeId:atom,
%!                    +ActsIn:list, -ActsOut:list) is det.
%  Inserts New immediately before the action with Id = BeforeId.
insert_before_step(New, _, [], [New]).   % fallback: append at end
insert_before_step(New, BeforeId, [A|As], [New, A|As]) :-
    A = action(BeforeId, _, _, _, _, _, _), !.
insert_before_step(New, BeforeId, [A|As], [A|Rest]) :-
    insert_before_step(New, BeforeId, As, Rest).

%! repair_process_once(+Actions:list, -Repaired:list, -Count:integer) is det.
%  Single repair pass.  Runs the knowledge trace, then for every gap inserts
%  exactly one bridge action before the offending step.
%  OrigActions is the input list at the START of this pass (before any
%  insertions).  It is forwarded to gap_to_bridge_action so that the
%  correct actor can be inferred from the surrounding context.
%  Count = number of actions added (0 means no gaps remained).
repair_process_once(Actions, Repaired, Count) :-
    build_knowledge_trace(Actions, Trace),
    repair_trace(Trace, Actions, Actions, KnowledgeRepaired, 0, KnowledgeCount),
    repair_workflow_gate_conflicts(KnowledgeRepaired, Repaired, KnowledgeCount, Count).

repair_trace([], _, Acts, Acts, C, C).
repair_trace([step_trace(_, _, _, gaps([]))|Rest], OrigActs, ActsIn, ActsOut, C0, C) :- !,
    repair_trace(Rest, OrigActs, ActsIn, ActsOut, C0, C).
repair_trace([step_trace(Id, _, _, gaps(Gaps))|Rest], OrigActs, ActsIn, ActsOut, C0, C) :-
    repair_gaps(Gaps, Id, OrigActs, ActsIn, ActsMid, C0, C1),
    repair_trace(Rest, OrigActs, ActsMid, ActsOut, C1, C).

repair_gaps([], _, _, Acts, Acts, C, C).
repair_gaps([Gap|Gaps], StepId, OrigActs, ActsIn, ActsOut, C0, C) :-
    ( gap_resolved_by_future_action(Gap, StepId, OrigActs) ->
        % A later action in the input already resolves this gap — it is a
        % phantom caused by out-of-order input, not a genuine missing step.
        repair_gaps(Gaps, StepId, OrigActs, ActsIn, ActsOut, C0, C)
    ; gap_already_bridged(Gap, ActsIn) ->
        % An earlier gap in THIS pass already inserted a bridge that produces
        % the same object (e.g. one dropped producer referenced by several
        % consumers).  Inserting a second creation would be a duplicate.
        repair_gaps(Gaps, StepId, OrigActs, ActsIn, ActsOut, C0, C)
    ;
        gap_to_bridge_action(Gap, OrigActs, C0, Bridge),
        insert_before_step(Bridge, StepId, ActsIn, ActsMid),
        C1 is C0 + 1,
        repair_gaps(Gaps, StepId, OrigActs, ActsMid, ActsOut, C1, C)
    ).

%! gap_already_bridged(+Gap:compound, +Acts:list) is semidet.
%  True when an existence gap's object is already produced by a creation action
%  present in Acts — including bridges inserted earlier in the same repair pass.
%  Prevents duplicate creation bridges when one dropped producer is referenced
%  by multiple surviving consumers.
gap_already_bridged(existence_gap(_StepId, Object, _SuggestedPat, _Reason), Acts) :-
    object_has_creation_action(Acts, Object), !.

%! gap_resolved_by_future_action(+Gap:compound, +BeforeId:atom, +Actions:list) is semidet.
%  True when the Gap detected at step BeforeId would be resolved by an action
%  that already exists AFTER BeforeId in Actions.  When this holds, the gap is
%  an ordering artefact — the needed step is present but appears later — so
%  no bridge should be inserted.
%
%  access_gap: the delivery action (Bridge pattern by Holder to Actor for
%  Object) must appear somewhere after BeforeId in Actions.
%
%  existence_gap: a creation-fundamental action for the Object must appear
%  anywhere in Actions (the whole list, not just before BeforeId, because
%  if it appears after, the process is just out of order).
gap_resolved_by_future_action(
        access_gap(_StepId, Actor, Object, held_by(Holder), _Bridge),
        BeforeId, Actions) :-
    actions_after_id(BeforeId, Actions, FutureActions),
    member(action(_, FuturePat, FutureActor, _, FutureObj, FutureAux, _),
           FutureActions),
    delivery_pattern(FuturePat),
    same_traceable_object(FutureObj, Object),
    FutureActor == Holder,
    % Support structured AuxObject: at(Actor,Location) or plain atom.
    aux_object_actor(FutureAux, FutureRecip),
    FutureRecip == Actor, !.
gap_resolved_by_future_action(
        existence_gap(_StepId, Object, _SuggestedPat, _Reason),
        _BeforeId, Actions) :-
    object_has_creation_action(Actions, Object), !.

%! actions_after_id(+Id:atom, +Actions:list, -After:list) is det.
%  Returns the suffix of Actions that appears after the action with Id=Id.
actions_after_id(_, [], []).
actions_after_id(Id, [action(Id,_,_,_,_,_,_)|Rest], Rest) :- !.
actions_after_id(Id, [_|Rest], After) :-
    actions_after_id(Id, Rest, After).

repair_workflow_gate_conflicts(Actions, Repaired, C0, C) :-
    findall(Plan,
            workflow_gate_repair_plan(Actions, Plan),
            RawPlans),
    sort(RawPlans, Plans),
    repair_workflow_gate_plans(Plans, Actions, Repaired, C0, C).

repair_workflow_gate_plans([], Actions, Actions, C, C).
repair_workflow_gate_plans([gate_repair(_, _, _, _, _, _, _, no_recovery_owner)|Rest],
                           ActionsIn, ActionsOut, C0, C) :-
    repair_workflow_gate_plans(Rest, ActionsIn, ActionsOut, C0, C).
repair_workflow_gate_plans([Plan|Rest], ActionsIn, ActionsOut, C0, C) :-
    Plan = gate_repair(_GateId, UseId, _GatePattern, _GateActor, _Initiator,
                       _Object, _State, retry_possible),
    gate_repair_actions(Plan, C0, RecoveryActions),
    insert_actions_before_step(RecoveryActions, UseId, ActionsIn, ActionsMid),
    length(RecoveryActions, Inserted),
    C1 is C0 + Inserted,
    repair_workflow_gate_plans(Rest, ActionsMid, ActionsOut, C1, C).

gate_repair_actions(
    gate_repair(GateId, _UseId, GatePattern, GateActor, Initiator, Object, State,
                retry_possible),
    Seq,
    [NotifyAction, ReviewAction, RequestAction, RetryAction]) :-
    gate_notify_action(GateId, GateActor, Initiator, Object, State, Seq, NotifyAction),
    gate_review_action(GateId, Initiator, Object, Seq, ReviewAction),
    gate_request_action(GateId, Initiator, GateActor, Object, Seq, RequestAction),
    gate_retry_action(GateId, GatePattern, GateActor, Object, Seq, RetryAction).

gate_notify_action(GateId, GateActor, Initiator, Object, State, Seq,
                   action(Id, notify, GateActor, system, Object, Initiator, Result)) :-
    atomic_list_concat([notify, GateId, Seq], '_', Id),
    atomic_list_concat([Object, State], ':', Result).

gate_review_action(GateId, Initiator, Object, Seq,
                   action(Id, review, Initiator, system, Object, '', Result)) :-
    atomic_list_concat([review, GateId, Seq], '_', Id),
    atomic_list_concat([Object, reviewed], ':', Result).

gate_request_action(GateId, Initiator, GateActor, Object, Seq,
                    action(Id, request, Initiator, system, Object, GateActor, Result)) :-
    atomic_list_concat([request, GateId, Seq], '_', Id),
    atomic_list_concat([Object, requested], ':', Result).

gate_retry_action(GateId, GatePattern, GateActor, Object, Seq,
                  action(Id, GatePattern, GateActor, system, Object, '', Result)) :-
    atomic_list_concat([retry, GateId, Seq], '_', Id),
    retry_gate_state(GatePattern, RetryState),
    atomic_list_concat([Object, RetryState], ':', Result).

retry_gate_state(authenticate, authenticated).
retry_gate_state(_, approved).

insert_actions_before_step([], _, Actions, Actions).
insert_actions_before_step([Action|Rest], StepId, ActionsIn, ActionsOut) :-
    insert_before_step(Action, StepId, ActionsIn, ActionsMid),
    insert_actions_before_step(Rest, StepId, ActionsMid, ActionsOut).

%! repair_process(+Actions:list, -Repaired:list) is det.
%  Iterates repair_process_once until the process is stable (no new gaps).
%  Capped at 20 iterations to avoid infinite loops on pathological inputs.
%
%  Position-preserving pre-sort:
%  Before the repair loop, if the input has ordering gaps (i.e., at least one
%  step requires a bridge), the input is sorted with simple_order_process/2
%  first.  This uses priority_topo_sort_full without gate validation (which
%  can fail on shuffled complete inputs).
%
%  The key property confirmed by measurement: repair_process_once inserts
%  bridge actions using insert_before_step, which does NOT disturb the
%  relative ordering of original steps.  Therefore, repairing a pre-sorted
%  list preserves the sort quality exactly.
%
%  Pre-sort is skipped when the input already has no gaps — this avoids
%  applying the sort to a correctly-ordered process (e.g. the ground-truth
%  42-step sequence) where simple_order_process may produce a slightly
%  different order and inadvertently trigger false gaps.
repair_process(Actions, Repaired) :-
    ( needs_presort(Actions) ->
        ( simple_order_process(Actions, Sorted) ->
            StartActions = Sorted
        ;
            StartActions = Actions
        )
    ;
        StartActions = Actions
    ),
    repair_loop(StartActions, Repaired, 20).

%! needs_presort(+Actions:list) is semidet.
%  True when the input is a shuffled complete process that benefits from
%  pre-sorting before gap detection.
%
%  Conditions:
%   1. At least 5 steps.  Shorter inputs are typically incomplete workflow
%      fragments (e.g. a 3-step request/approve/send flow whose retry branch is
%      missing) that are recovered by direct bridge insertion in repair_loop;
%      pre-sorting them reorders the fragment and suppresses that gate-recovery,
%      so they are left for repair_loop.  Five steps is enough structure for the
%      sort-based path to recover a shuffled-but-complete process.
%   2. At least one gap detected in the knowledge trace (a gap-free input is
%      either already ordered or gap-invisibly disordered; presorting it risks
%      inadvertently triggering false gaps / phantom bridges, so it is skipped).
%   3. Gap count ≤ the presort budget: max(N // 2, 6).  A genuinely incomplete
%      input has many gaps and should not be presorted, but the old flat N // 2
%      cap was too tight for small/medium complete-but-shuffled processes (an
%      unlucky shuffle of a complete process can transiently surface several
%      gaps); the absolute floor of 6 gives small processes headroom (Finding F1).
%
%  History: condition 1 was previously a hard `N >= 10` floor, which meant small
%  self-models (e.g. the 7-step engine_maintenance loop) NEVER presorted and so
%  recovered their own order only at chance (Finding F3).  Lowering the floor to
%  5 lets simple_order_process recover them deterministically (engine_maintenance:
%  0 ordering violations across 40 shuffles) while still excluding the short
%  workflow-gate fragments handled by repair_loop.
%
%  Note: an earlier 4th condition required every existence-gap object to have a
%  creation action in the input.  That check was order-sensitive and wrongly
%  failed whenever an unlucky shuffle surfaced an existence gap for an
%  externally-supplied object (e.g. `item`) that legitimately has no creation
%  step — skipping the pre-sort and letting repair run on the raw shuffle,
%  which collapsed ~1/3 of trials back to near-random order.  It has been
%  removed: pre-sorting only reorders the steps that are present and never
%  drops actions, so it is safe for genuinely incomplete inputs too.
needs_presort(Actions) :-
    length(Actions, N),
    N >= 5,
    build_knowledge_trace(Actions, Trace),
    findall(Gap, (member(step_trace(_,_,_,gaps(Gs)),Trace), member(Gap,Gs)), AllGaps),
    AllGaps \= [],
    presort_gap_budget(N, MaxGaps),
    length(AllGaps, GapCount),
    GapCount =< MaxGaps.

%! presort_gap_budget(+N:integer, -MaxGaps:integer) is det.
%  Maximum gap count for which pre-sorting is still attempted: half the steps,
%  but never fewer than an absolute floor of 6 so small/medium complete-but-
%  shuffled processes are not misclassified as genuinely incomplete (Finding F1).
presort_gap_budget(N, MaxGaps) :-
    Half is N // 2,
    MaxGaps is max(Half, 6).

repair_loop(Actions, Actions, 0) :- !.   % safety cap
repair_loop(Actions, Repaired, N) :-
    N > 0,
    repair_process_once(Actions, Candidate, Count),
    ( Count =:= 0 ->
        Repaired = Actions          % converged — no changes made
    ;
        N1 is N - 1,
        repair_loop(Candidate, Repaired, N1)
    ).

%! print_repaired_process(+Original:list, +Repaired:list) is det.
%  Prints a diff-style summary: inserted bridge actions are marked with [+].
print_repaired_process(Original, Repaired) :-
    length(Original, OrigLen),
    length(Repaired, NewLen),
    Added is NewLen - OrigLen,
    format("~nProcess corrected: ~w actions -> ~w actions (~w bridge(s) inserted)~n",
           [OrigLen, NewLen, Added]),
    maplist(arg(1), Original, OrigIds),
    forall(
        member(action(Id, Pat, Actor, _Tool, Object, _Aux, _Result), Repaired),
        ( ( memberchk(Id, OrigIds) ->
              format("    ~w  ~w  ~w  ~w~n", [Id, Pat, Actor, Object])
          ;
              format("  [+] ~w  ~w  ~w  ~w~n", [Id, Pat, Actor, Object])
          )
        )
    ).

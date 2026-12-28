% discovery_driver.pl — Discovery Driver control loop (Phase II, DD0)
%
% Discovery Phase II — DD0 (docs/sempl_next_steps.md "Discovery Phase II — The
% Discovery Driver"). This is the governed closed-loop state machine:
%
%   inject → represent → run → detect-gap → specify → ask → ingest+verify
%            → { success | iterate (bounded) | escalate }
%
% DD0 SCOPE. The loop closes end-to-end against a deterministic ORACLE (no live
% model, no network). It reuses existing SEMPL machinery:
%   * represent  — methods_ontology:incomplete_method_expansion/3 builds a method
%                  instance with a missing producer (the "method chosen but a step
%                  is missing" state). A complete method (no missing step) solves
%                  on the first run.
%   * run        — process_model:repair_process/2; a SYNTHESISED bridge means the
%                  engine had to invent a step = the missing step the Driver must
%                  obtain from the model rather than accept as a phantom.
%   * specify    — discovery_request:make_request/4 (typed request + key).
%   * ask        — llm_adapter:llm_query/3 (oracle).
%   * ingest     — discovery_request:ingest_response/2 (parse + normalise +
%                  boundary validation, typed verdict; DD2).
%   * verify     — sandbox_verify/4: re-run repair with the returned chain appended
%                  to a COPY of the process and confirm it repairs CLEANLY (the gap
%                  object is produced, no phantom bridge remains, and the engine's
%                  synthesised-bridge count strictly drops). This is
%                  verify-before-adopt in a transient sandbox (DD3), asserting
%                  nothing live.
%   * adopt      — a verified candidate becomes a discovery_adoption/6 record for
%                  the human-review queue (DD3 adoption gate); it is appended to the
%                  WORKING process for the next iteration but never written to the
%                  live ontology. write_driver_adoptions/2 persists the queue on
%                  demand (data/discovery_adoptions.pl).
%
% NON-MUTATION INVARIANT. The whole loop is PURE with respect to the live
% ontology: represent/run/verify operate on action/7 LISTS and read-only
% repair_process; nothing is asserted or retracted. tests/test_discovery_driver.pl
% snapshots the ontology before/after and asserts byte-identical.
%
% OUTCOME
%   outcome(Status, FinalActions, Transcript)
%     Status = solved | escalated(Reason)
%     Reason in { budget_exhausted, no_response, unverified_response,
%                 cannot_represent, low_confidence(Level), no_progress,
%                 engine_deficiency(Kind) }
%       (DD4: low_confidence(Level) — the process is structurally complete but
%        under the policy's confidence floor / carries too many unresolved
%        assumptions, so it escalates to the human; no_progress — the strict-
%        progress guard tripped, making the no-unbounded-iteration property
%        explicit.)
%       (DD6: engine_deficiency(Kind) — the deficiency was in SEMPL itself (e.g.
%        an out-of-vocabulary verb the model legitimately needs). With self_correct
%        enabled the Driver verifies the fix in a transient sandbox and QUEUES a
%        human-gated amendment instead of blaming the model.)
%     Transcript = list of event(Stage, Detail) in chronological order (ground,
%                  so it prints byte-stable).

:- module(discovery_driver, [
    run_driver/4,             % +Problem, +Adapter, +Options, -Outcome
    run_driver/2,             % +Problem, -Outcome   (default oracle adapter + options)
    formulate_request/4,      % +Problem, +Process, +Gap, -Request   (DD1)
    discovery_request_for/2,  % +Problem, -Request                   (DD1 probe)
    driver_status/2,          % +Outcome, -Status
    driver_actions/2,         % +Outcome, -FinalActions
    driver_transcript/2,      % +Outcome, -Events
    driver_adoptions/2,       % +Outcome, -Adoptions   (DD3 candidate adoptions)
    driver_confidence/2,      % +Outcome, -Confidence  (DD4 run confidence)
    driver_unresolved/2,      % +Outcome, -Assumptions (DD4 unresolved assumptions)
    driver_amendments/2,      % +Outcome, -Amendments  (DD6 self-correction queue)
    write_driver_adoptions/1, % +Outcome                (DD3 queue writer)
    write_driver_adoptions/2, % +Outcome, +File
    write_driver_amendments/1,% +Outcome                (DD6 amendment queue writer)
    write_driver_amendments/2,% +Outcome, +File
    transcript_string/2,      % +Outcome, -String   (byte-stable rendering)
    print_driver_transcript/1,% +Outcome
    run_orchestrator/4,       % +Task, +Adapter, +Options, -Orchestration  (DD7)
    run_orchestrator/2,       % +Task, -Orchestration
    orchestration_status/2,   % +Orchestration, -Status
    orchestration_winner/2,   % +Orchestration, -Winner
    orchestration_attempts/2, % +Orchestration, -Summary
    orchestration_solution/2, % +Orchestration, -Outcome  (winning sub-run)
    orchestration_transcript/2,% +Orchestration, -Events
    orchestration_string/2    % +Orchestration, -String   (byte-stable rendering)
]).
:- use_module('../sempl_paths').

:- use_module(sempl(discovery_request),
              [make_request/4, ingest_response/2]).
:- use_module(sempl(llm_adapter), [llm_query/3, default_adapter/1]).
:- use_module(sempl_data(methods_ontology),
              [incomplete_method_expansion/3, method_actions/3,
               method_skeleton/2, candidate_methods/2]).
:- use_module(sempl_data(agent_classes), [valid_actor/1]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(explain), [explain_action/3]).
:- use_module(sempl(heldout_dropout), [dropout_process/2]).
:- use_module(sempl_data(cnl_ontology), [is_creation/1]).
:- use_module(library(lists)).

% ===========================================================================
% Entry points
% ===========================================================================

%! run_driver(+Problem, -Outcome) is det.
%  Convenience: default oracle adapter, default options.
run_driver(Problem, Outcome) :-
    default_adapter(Adapter),
    run_driver(Problem, Adapter, [], Outcome).

%! run_driver(+Problem, +Adapter, +Options, -Outcome) is det.
%  Problem  = problem(Subject:atom, Situation:atom, Method:atom).
%  Options  = list; supported: max_attempts(N) (default 3), confidence_floor(L)
%             (DD4), max_unresolved(N) (DD4), self_correct(Bool) (DD6, default
%             false — route ontology deficiencies to a queued amendment).
run_driver(Problem, Adapter, Options, outcome(Status, Final, Transcript)) :-
    driver_policy(Options, Policy),
    Ev0 = [event(inject, Problem)],
    (   represent(Problem, Process0)
    ->  Ev1 = [event(represent, ids(Process0)) | Ev0],
        drive_loop(Process0, Problem, Adapter, Policy, 0, control([], none),
                   Ev1, Status, Final, EvOut),
        reverse(EvOut, Transcript)
    ;   Status = escalated(cannot_represent),
        Final = [],
        reverse(Ev0, Transcript)
    ).

% ===========================================================================
% DD4 — iteration controller: policy, success predicate, confidence/uncertainty
% ===========================================================================

%! driver_policy(+Options, -Policy) is det.
%  Policy = policy(MaxAttempts, ConfidenceFloor, MaxUnresolved, SelfCorrect).
%    max_attempts(N)     default 3      — iteration budget (bounds the loop; no
%                                         unbounded iteration).
%    confidence_floor(L) default medium — minimum acceptable run confidence
%                                         (high | medium | low).
%    max_unresolved(N)   default 0      — unresolved assumptions tolerated on the
%                                         solution path before escalating to the
%                                         human (coping with uncertainty).
%    self_correct(Bool)  default false  — when true, an ontology deficiency (an
%                                         out-of-vocabulary verb) is routed to a
%                                         sandbox-verified, human-gated amendment
%                                         instead of blaming the model (DD6).
driver_policy(Options, policy(MaxA, Floor, MaxU, SelfCorrect)) :-
    ( memberchk(max_attempts(A), Options), integer(A)
    -> MaxA = A ; MaxA = 3 ),
    ( memberchk(confidence_floor(F), Options), memberchk(F, [high, medium, low])
    -> Floor = F ; Floor = medium ),
    ( memberchk(max_unresolved(U), Options), integer(U), U >= 0
    -> MaxU = U ; MaxU = 0 ),
    ( memberchk(self_correct(SC), Options), memberchk(SC, [true, false])
    -> SelfCorrect = SC ; SelfCorrect = false ).

%! goal_reached(+Bridges) is semidet.
%  The success predicate: the process reaches its goal exactly when repair
%  synthesises NO bridges — every consumed object has an upstream producer, so the
%  method instance is complete and no missing step remains.
goal_reached(Bridges) :- Bridges == [].

%! made_progress(+PrevN, +N) is semidet.
%  Strict-progress termination guard: each iteration must leave strictly fewer
%  synthesised bridges than the previous one (`none` = first iteration). The
%  sandbox already guarantees a strict drop before adoption; this makes the
%  no-unbounded-iteration property explicit and independent of that guarantee.
made_progress(none, _) :- !.
made_progress(PrevN, N) :- integer(PrevN), N < PrevN.

%! run_confidence(+Unresolved, +MaxU, -Confidence) is det.
%  Qualitative, byte-stable run confidence:
%    high   — solved with no unresolved assumptions;
%    medium — solved but carrying unresolved assumptions within the budget MaxU;
%    low    — unresolved assumptions exceed the budget (the loop presumed more
%             ungated ontology than the policy accepts).
run_confidence(Unresolved, MaxU, Confidence) :-
    length(Unresolved, U),
    (   U > MaxU -> Confidence = low
    ;   U > 0    -> Confidence = medium
    ;   Confidence = high
    ).

level_rank(low, 1).
level_rank(medium, 2).
level_rank(high, 3).

%! confidence_acceptable(+Confidence, +Floor) is semidet.
confidence_acceptable(Confidence, Floor) :-
    level_rank(Confidence, RC), level_rank(Floor, RF), RC >= RF.

%! finish_solved(+Policy, +Unresolved, +Repaired, +EvIn, -Status, -Final, -EvOut) is det.
%  The success predicate holds (goal reached). Assess confidence from the
%  unresolved-assumption load and SOLVE only when it clears the policy floor;
%  otherwise escalate the structurally-complete-but-under-certain result to the
%  human (deterministic uncertainty handling).
finish_solved(policy(_, Floor, MaxU, _), Unresolved, Repaired, EvIn,
              Status, Final, EvOut) :-
    run_confidence(Unresolved, MaxU, Confidence),
    (   confidence_acceptable(Confidence, Floor)
    ->  Status = solved,
        Final = Repaired,
        EvOut = [event(success, ids(Repaired)),
                 event(confidence, Confidence),
                 event(uncertainty, unresolved(Unresolved)),
                 event(run, clean) | EvIn]
    ;   Status = escalated(low_confidence(Confidence)),
        Final = Repaired,
        EvOut = [event(escalate, low_confidence(Confidence)),
                 event(confidence, Confidence),
                 event(uncertainty, unresolved(Unresolved)) | EvIn]
    ).

% ===========================================================================
% represent — build the (possibly incomplete) method instance
% ===========================================================================

%! represent(+Problem, -Process) is semidet.
%  Prefer the incomplete expansion (the missing-step scenario the Driver exists
%  to resolve); fall back to the complete expansion (solves on first run).
%  Phase IV / LG-3 (V-b): a recover_step/dropout problem is a held-out case — a
%  registered domain with one step removed (heldout_dropout.pl).
represent(problem(Case, recover_step, dropout), Process) :-
    !,
    dropout_process(Case, Process).
represent(problem(Subject, _Situation, Method), Process) :-
    (   incomplete_method_expansion(Method, Subject, Process)
    ->  true
    ;   method_actions(Method, Subject, Process)
    ).

% ===========================================================================
% drive_loop — the bounded state machine
% ===========================================================================

drive_loop(Process, Problem, Adapter, Policy, Attempt, Ctrl, EvIn,
           Status, Final, EvOut) :-
    run_step(Process, Repaired, Bridges),
    length(Bridges, N),
    Ctrl = control(Unresolved, PrevN),
    (   goal_reached(Bridges)
    ->  finish_solved(Policy, Unresolved, Repaired, EvIn, Status, Final, EvOut)
    ;   \+ made_progress(PrevN, N)
    ->  Status = escalated(no_progress),
        Final = Process,
        EvOut = [event(escalate, no_progress) | EvIn]
    ;   gap_from_bridges(Process, Bridges, Gap),
        EvGap = [event(run, gap(Gap)) | EvIn],
        Policy = policy(MaxA, _, _, _),
        (   Attempt >= MaxA
        ->  Status = escalated(budget_exhausted),
            Final = Process,
            EvOut = [event(escalate, budget_exhausted) | EvGap]
        ;   ask_and_adopt(Process, Problem, Adapter, Policy, Attempt, N, Ctrl,
                          Gap, EvGap, Status, Final, EvOut)
        )
    ).

%! ask_and_adopt(...) is det.
%  specify → ask → ingest+verify → adopt+iterate | escalate. A candidate that the
%  transient sandbox VERIFIES is recorded as a human-review adoption
%  (event(candidate, discovery_adoption/6)); its carried typed ontology deltas are
%  accumulated as UNRESOLVED assumptions (DD4 uncertainty state) before the loop
%  iterates. Nothing is asserted live. N (the current synthesised-bridge count) is
%  threaded as the next iteration's strict-progress baseline.
ask_and_adopt(Process, Problem, Adapter, Policy, Attempt, N, Ctrl,
              Gap, EvIn, Status, Final, EvOut) :-
    formulate_request(Problem, Process, Gap, Request),
    EvSpec = [event(specify, Gap) | EvIn],
    (   llm_query(Adapter, Request, Response)
    ->  EvAsk = [event(ask, responded) | EvSpec],
        ingest_outcome(Process, Gap, Response, Result),
        (   Result = adopted(Adopted, Deltas, Evidence)
        ->  adoption_id(Problem, Gap, Attempt, AdId),
            Adoption = discovery_adoption(AdId, Problem, Gap,
                           chain(Adopted), deltas(Deltas),
                           verification(sandbox_driver, Evidence, verified)),
            append(Process, Adopted, Process1),
            length(Adopted, K),
            Attempt1 is Attempt + 1,
            Ctrl = control(Unresolved, _PrevN),
            append(Unresolved, Deltas, Unresolved1),
            EvAdopt = [event(adopt, chain_len(K)),
                       event(candidate, Adoption),
                       event(verify, verified(Evidence)) | EvAsk],
            drive_loop(Process1, Problem, Adapter, Policy, Attempt1,
                       control(Unresolved1, N), EvAdopt, Status, Final, EvOut)
        ;   Result = rejected(Reason),
            handle_rejection(Reason, Process, Problem, Gap, Response, Policy,
                             EvAsk, Status, Final, EvOut)
        )
    ;   Status = escalated(no_response),
        Final = Process,
        EvOut = [event(escalate, no_response) | EvSpec]
    ).

% ===========================================================================
% DD6 — introspection-driven self-correction (engine/ontology deficiencies)
% ===========================================================================

%! handle_rejection(+Reason, +Process, +Problem, +Gap, +Response, +Policy, +EvAsk,
%!                  -Status, -Final, -EvOut) is det.
%  A rejected response is EITHER the model's fault (default: escalate
%  unverified_response) OR evidence that SEMPL's OWN vocabulary is deficient. When
%  self_correct is enabled and the rejection is an out-of-vocabulary verb, route it
%  to the self-correction machinery: verify (in a transient sandbox) that ADDING the
%  verb makes the otherwise-effective answer ingest AND verify, then queue a
%  human-gated pattern_mapping amendment. Nothing is applied to the live ontology.
handle_rejection(ingest(out_of_vocabulary(Verb)), Process, Problem, Gap, Response,
                 policy(_, _, _, true), EvAsk, Status, Final, EvOut) :-
    self_correct_vocabulary(Process, Gap, Response, Verb, Problem,
                            Amendment, Evidence),
    !,
    Status = escalated(engine_deficiency(pattern_mapping(Verb))),
    Final = Process,
    EvOut = [event(escalate, engine_deficiency(pattern_mapping(Verb))),
             event(amendment, Amendment),
             event(verify_amendment, verified(Evidence)),
             event(self_correct, out_of_vocabulary(Verb)) | EvAsk].
handle_rejection(Reason, Process, _Problem, _Gap, _Response, _Policy, EvAsk,
                 escalated(unverified_response), Process,
                 [event(escalate, unverified_response),
                  event(reject, Reason) | EvAsk]).

%! self_correct_vocabulary(+Process, +Gap, +Response, +Verb, +Problem,
%!                         -Amendment, -Evidence) is semidet.
%  Succeeds iff Verb is genuinely unknown AND transiently registering it lets the
%  model's chain ingest and pass the sandbox (i.e. the deficiency is SEMPL's
%  vocabulary, not the answer). The registration is retracted on exit via
%  setup_call_cleanup, so the live ontology is unchanged; only a review-file
%  amendment is produced.
self_correct_vocabulary(Process, Gap, Response, Verb, Problem,
                        Amendment, Evidence) :-
    ensure_verb_dynamic,
    \+ cnl_ontology:verb_pattern(Verb, _),
    setup_call_cleanup(
        assertz(cnl_ontology:verb_pattern(Verb, info_processing)),
        ingest_outcome(Process, Gap, Response, adopted(_Safe, _Deltas, Evidence)),
        retract(cnl_ontology:verb_pattern(Verb, info_processing))),
    amendment_for_verb(Problem, Gap, Verb, Amendment).

ensure_verb_dynamic :- dynamic(cnl_ontology:verb_pattern/2).

%! amendment_for_verb(+Problem, +Gap, +Verb, -Amendment) is det.
%  A human-review pattern_mapping amendment (Phase-4 schema) proposing to add the
%  verb to the vocabulary, with driver provenance.
amendment_for_verb(problem(Subject, _Situation, Method), step(_V, Object), Verb,
                   proposed_amendment(Id, pattern_mapping, Verb,
                       provenance(discovery_driver,
                                  evidence(Subject, Method, Object),
                                  Justification))) :-
    atomic_list_concat([ddpm, Subject, Method, Verb], '__', Id),
    format(atom(Justification),
           'driver self-correction: the sandbox-verified answer for ~w (~w) uses verb ~w, absent from the vocabulary',
           [Subject, Method, Verb]).

% ===========================================================================
% run — repair and surface synthesised bridges
% ===========================================================================
%! run_step(+Process, -Repaired, -Bridges) is det.
%  Bridges = actions present after repair but absent from Process (the engine's
%  synthesised steps = evidence that a step is missing).
run_step(Process, Repaired, Bridges) :-
    repair_process(Process, Repaired),
    process_ids(Process, Ids),
    findall(action(Id, V, A, T, O, X, R),
            ( member(action(Id, V, A, T, O, X, R), Repaired),
              \+ memberchk(Id, Ids) ),
            Bridges).

process_ids(Process, Ids) :-
    findall(Id, member(action(Id, _, _, _, _, _, _), Process), Ids).

%! gap_from_bridges(+Process, +Bridges, -Gap) is det.
%  The gap is the object a bridge produces that a step in Process consumes (in its
%  Object slot) with no upstream producer. Gap = step(ConsumerVerb, Object).
gap_from_bridges(Process, Bridges, step(ConsumerVerb, Object)) :-
    member(action(_, _, _, _, Object, _, _), Bridges),
    member(action(_, ConsumerVerb, _, _, Object, _, _), Process),
    !.
gap_from_bridges(_Process, [action(_, _, _, _, Object, _, _) | _], step(generate, Object)).

% ===========================================================================
% specify (DD1) — formulate the precise, fully-contextualised typed request
% ===========================================================================

%! formulate_request(+Problem, +Process, +Gap, -Request) is det.
%  DD1 request formulation. From the "method chosen but missing a step" state,
%  build a discovery_request whose Context names: the situation, the chosen method
%  and its verb skeleton, the EXPECTED missing producer (verb + object + result
%  slot recovered from the method's complete expansion), the process-so-far, the
%  agent's working memory (objects already available), and the ordering CONSTRAINTS
%  that bear on the gap object (via explain.pl provenance). Deterministic; asserts
%  nothing.
formulate_request(problem(Subject, Situation, Method), Process, Gap, Request) :-
    Gap = step(_ConsumerVerb, Object),
    expected_producer(Method, Subject, Object, Expected),
    method_skeleton_of(Method, Skeleton),
    available_objects(Process, Available),
    gap_constraints(Process, Gap, Constraints),
    Context = context(
        situation(Situation),
        method_spec(Method, Skeleton, Expected),
        process_so_far(Process),
        memory(Available),
        constraints(Constraints)),
    make_request(problem(Subject, Situation, Method), Gap, Context, Request).

%! discovery_request_for(+Problem, -Request) is semidet.
%  Public DD1 probe: represent the problem, run/repair, detect the gap, and
%  formulate the request the driver would put to the model. Succeeds only when a
%  gap is present (a complete method leaves nothing to ask). Asserts nothing.
discovery_request_for(Problem, Request) :-
    represent(Problem, Process),
    run_step(Process, _Repaired, Bridges),
    Bridges \== [],
    gap_from_bridges(Process, Bridges, Gap),
    formulate_request(Problem, Process, Gap, Request).

%! expected_producer(+Method, +Subject, +Object, -Expected) is det.
%  Recover the exact missing producer from the method's COMPLETE expansion: the
%  action that produces Object, as expected(Verb, Object, ResultSlot). Falls back
%  to a generate/unknown spec if the method does not name the object.
expected_producer(Method, Subject, Object,
                  expected(Verb, Object, Result)) :-
    method_actions(Method, Subject, Full),
    member(action(_, Verb, _, _, Object, _, Result), Full),
    !.
expected_producer(_Method, _Subject, Object,
                  expected(generate, Object, unknown)).

%! method_skeleton_of(+Method, -Skeleton) is det.
method_skeleton_of(Method, Skeleton) :-
    ( once(method_skeleton(Method, Skeleton0)) -> Skeleton = Skeleton0
    ; Skeleton = [] ).

%! available_objects(+Process, -Objects) is det.
%  The agent's working memory: the objects the process-so-far already PRODUCES
%  (object slot of a creation-pattern action, per cnl_ontology:is_creation/1). The
%  missing gap object is absent by construction — that is what makes it the gap.
available_objects(Process, Objects) :-
    findall(O,
            ( member(action(_, V, _, _, O, _, _), Process), is_creation(V) ),
            Os),
    sort(Os, Objects).

%! gap_constraints(+Process, +Gap, -Constraints) is det.
%  The ordering constraints that bear on the gap object, taken from the engine's
%  own derivation (explain.pl) of the consumer step within the repaired process.
%  Reusing explain provenance states the gap in the engine's vocabulary; asserts
%  nothing.
gap_constraints(Process, step(ConsumerVerb, Object), Constraints) :-
    run_step(Process, Repaired, _Bridges),
    process_ids(Process, InputIds),
    (   member(Consumer, Repaired),
        Consumer = action(_, ConsumerVerb, _, _, Object, _, _)
    ->  explain_action(Consumer, context(Repaired, InputIds),
                       explanation(_, _, _, _, Constraints))
    ;   Constraints = []
    ).

% ===========================================================================
% ingest + verify (boundary validation → transient sandbox → adoption gate)
% ===========================================================================

%! ingest_outcome(+Process, +Gap, +Response, -Result) is det.
%  DD2 ingestion (parse + normalise + boundary, typed verdict) then the DD3
%  transient sandbox. Result is one of:
%    adopted(SafeChain, Deltas, Evidence)  — verified, ready for the adoption gate
%    rejected(ingest(Reason))              — failed boundary validation
%    rejected(sandbox(Reason))             — passed ingestion but failed the sandbox
%  Typed ontology deltas are carried but NOT applied — nothing live pre-sandbox.
ingest_outcome(Process, Gap, Response, Result) :-
    ingest_response(Response, Verdict),
    (   Verdict = ingested(chain(Safe), deltas(Deltas))
    ->  sandbox_verify(Process, Gap, Safe, SandboxVerdict),
        (   SandboxVerdict = verified(Evidence)
        ->  Result = adopted(Safe, Deltas, Evidence)
        ;   SandboxVerdict = refuted(Reason),
            Result = rejected(sandbox(Reason))
        )
    ;   Verdict = rejected(IngestReason),
        Result = rejected(ingest(IngestReason))
    ).

%! sandbox_verify(+Process, +Gap, +Chain, -Verdict) is det.
%  Verify-before-adopt in a transient sandbox, asserting NOTHING live: append the
%  candidate chain to a COPY of the process and re-run repair. A candidate is
%  `verified` only when it repairs CLEANLY —
%    (1) reaches the sub-goal: the gap object is produced (in the chain) and repair
%        no longer synthesises a bridge for it, AND
%    (2) introduces no phantom bridges: adopting the chain strictly REDUCES the
%        engine's synthesised-bridge count (a chain that leaves a dangling
%        reference would make repair invent a new bridge and is refuted).
%  Verdict = verified(metric_delta(bridges, Before, After)) | refuted(Reason),
%  Reason in { does_not_produce(Object), gap_remains(Object), introduces_bridges(Bs) }.
sandbox_verify(Process, step(_Verb, Object), Chain, Verdict) :-
    run_step(Process, _Repaired0, BridgesBefore),
    length(BridgesBefore, NBefore),
    (   \+ member(action(_, _, _, _, Object, _, _), Chain)
    ->  Verdict = refuted(does_not_produce(Object))
    ;   append(Process, Chain, Process1),
        run_step(Process1, _Repaired1, BridgesAfter),
        length(BridgesAfter, NAfter),
        (   member(action(_, _, _, _, Object, _, _), BridgesAfter)
        ->  Verdict = refuted(gap_remains(Object))
        ;   NAfter >= NBefore
        ->  Verdict = refuted(introduces_bridges(BridgesAfter))
        ;   Verdict = verified(metric_delta(bridges, NBefore, NAfter))
        )
    ).

%! adoption_id(+Problem, +Gap, +Attempt, -Id) is det.
%  Deterministic, stable id for a candidate adoption (drives idempotent writing).
adoption_id(problem(Subject, _Situation, Method), step(_Verb, Object), Attempt, Id) :-
    atomic_list_concat([da, Subject, Method, Object, Attempt], '__', Id).

% ===========================================================================
% Outcome accessors + byte-stable transcript
% ===========================================================================

driver_status(outcome(Status, _, _), Status).
driver_actions(outcome(_, Final, _), Final).
driver_transcript(outcome(_, _, Events), Events).

%! driver_adoptions(+Outcome, -Adoptions) is det.
%  The sandbox-verified candidate adoptions recorded during the run, in
%  chronological order. Each is a discovery_adoption/6 term destined for the
%  human-review queue; none is applied to the live ontology.
driver_adoptions(outcome(_Status, _Final, Events), Adoptions) :-
    findall(Adoption, member(event(candidate, Adoption), Events), Adoptions).

%! driver_confidence(+Outcome, -Confidence) is det.
%  The run confidence recorded when the success predicate was assessed
%  (high | medium | low), or `unknown` if the run escalated before reaching it.
driver_confidence(outcome(_Status, _Final, Events), Confidence) :-
    ( member(event(confidence, C), Events) -> Confidence = C ; Confidence = unknown ).

%! driver_unresolved(+Outcome, -Assumptions) is det.
%  The unresolved assumptions/hypotheses (carried ontology deltas) at the point
%  the run terminated, or [] if none were recorded.
driver_unresolved(outcome(_Status, _Final, Events), Assumptions) :-
    ( member(event(uncertainty, unresolved(U)), Events) -> Assumptions = U ; Assumptions = [] ).

%! driver_amendments(+Outcome, -Amendments) is det.
%  The sandbox-verified engine/ontology amendments the run proposed (each a
%  proposed_amendment/4 term for the human-review queue). Empty unless self_correct
%  was enabled and an ontology deficiency was detected; none is applied live.
driver_amendments(outcome(_Status, _Final, Events), Amendments) :-
    findall(A, member(event(amendment, A), Events), Amendments).

% ===========================================================================
% DD3 adoption gate — write verified candidates to the human-review queue
% ===========================================================================

%! write_driver_adoptions(+Outcome) is det.
write_driver_adoptions(Outcome) :-
    driver_adoptions_file(File),
    write_driver_adoptions(Outcome, File).

%! write_driver_adoptions(+Outcome, +File) is det.
%  Append each verified candidate adoption not already in File (by Id). Idempotent;
%  asserts NOTHING into the live ontology — the queue is a human-review file only.
write_driver_adoptions(Outcome, File) :-
    driver_adoptions(Outcome, Adoptions),
    file_adoption_ids(File, ExistingIds),
    include(adoption_not_in(ExistingIds), Adoptions, New),
    (   New == []
    ->  true
    ;   setup_call_cleanup(
            open(File, append, Stream),
            forall(member(A, New), format(Stream, '~q.~n', [A])),
            close(Stream)
        )
    ).

driver_adoptions_file(F) :- sempl_path('data/discovery_adoptions.pl', F).

adoption_not_in(Ids, discovery_adoption(Id, _, _, _, _, _)) :- \+ memberchk(Id, Ids).

file_adoption_ids(File, Ids) :-
    (   exists_file(File)
    ->  setup_call_cleanup(open(File, read, Stream),
                           read_adoption_ids(Stream, Ids),
                           close(Stream))
    ;   Ids = []
    ).

read_adoption_ids(Stream, Ids) :-
    read_term(Stream, Term, []),
    (   Term == end_of_file
    ->  Ids = []
    ;   ( Term = discovery_adoption(Id, _, _, _, _, _) -> Ids = [Id|Rest] ; Ids = Rest ),
        read_adoption_ids(Stream, Rest)
    ).

% ===========================================================================
% DD6 self-correction gate — queue verified amendments to the review file
% ===========================================================================

%! write_driver_amendments(+Outcome) is det.
write_driver_amendments(Outcome) :-
    driver_amendments_file(File),
    write_driver_amendments(Outcome, File).

%! write_driver_amendments(+Outcome, +File) is det.
%  Append each verified amendment not already in File (by Id) to the human-review
%  queue (data/proposed_amendments.pl schema). Idempotent; asserts NOTHING into the
%  live ontology.
write_driver_amendments(Outcome, File) :-
    driver_amendments(Outcome, Amendments),
    file_amendment_ids(File, ExistingIds),
    include(amendment_not_in(ExistingIds), Amendments, New),
    (   New == []
    ->  true
    ;   setup_call_cleanup(
            open(File, append, Stream),
            forall(member(A, New), format(Stream, '~q.~n', [A])),
            close(Stream)
        )
    ).

driver_amendments_file(F) :- sempl_path('data/proposed_amendments.pl', F).

amendment_not_in(Ids, proposed_amendment(Id, _, _, _)) :- \+ memberchk(Id, Ids).

file_amendment_ids(File, Ids) :-
    (   exists_file(File)
    ->  setup_call_cleanup(open(File, read, Stream),
                           read_amendment_ids(Stream, Ids),
                           close(Stream))
    ;   Ids = []
    ).

read_amendment_ids(Stream, Ids) :-
    read_term(Stream, Term, []),
    (   Term == end_of_file
    ->  Ids = []
    ;   ( Term = proposed_amendment(Id, _, _, _) -> Ids = [Id|Rest] ; Ids = Rest ),
        read_amendment_ids(Stream, Rest)
    ).

%! transcript_string(+Outcome, -String) is det.
%  Deterministic, ground rendering of the transcript (one event per line). Used by
%  tests to assert byte-stability across runs.
transcript_string(outcome(Status, _Final, Events), String) :-
    with_output_to(string(String),
        ( forall(member(Ev, Events), format("~q~n", [Ev])),
          format("status(~q)~n", [Status]) )).

print_driver_transcript(Outcome) :-
    transcript_string(Outcome, S),
    write(S).

% ===========================================================================
% DD7 — multi-method / multi-agent orchestration
% ===========================================================================
%
% A TASK names only a subject + situation; the orchestrator enumerates the
% candidate methods for that situation (methods_ontology:candidate_methods/2 — the
% D8 process-variability set), dispatches each to a distinct semantic AGENT (a
% reasoning role validated against data/agent_classes.pl), runs the DD0–DD6 driver
% for each, and SELECTS the first candidate whose sub-run is verified/solved.
% Deterministic: candidates are sorted, agents assigned in a fixed order, and the
% winner is the first solved in candidate order.
%
%   orchestration(Status, Winner, Attempts, Transcript)
%     Status     = solved(Method) | escalated(no_method)
%     Winner     = winner(Method, Agent, Outcome) | none
%     Attempts   = [attempt(Method, Agent, SubStatus, Outcome), ...]
%     Transcript = ground event list (byte-stable)

%! run_orchestrator(+Task, -Orchestration) is det.
%  Convenience: default oracle adapter, default options.
run_orchestrator(Task, Orchestration) :-
    default_adapter(Adapter),
    run_orchestrator(Task, Adapter, [], Orchestration).

%! run_orchestrator(+Task, +Adapter, +Options, -Orchestration) is det.
%  Task = task(Subject:atom, Situation:atom).
run_orchestrator(task(Subject, Situation), Adapter, Options,
                 orchestration(Status, Winner, Attempts, Transcript)) :-
    candidate_methods(Situation, Methods),
    assign_agents(Methods, Assignments),
    Ev0 = [event(candidates, Methods),
           event(orchestrate, task(Subject, Situation))],
    run_attempts(Assignments, Subject, Situation, Adapter, Options,
                 Attempts, Ev0, Ev1),
    select_winner(Attempts, Winner, Status),
    winner_events(Status, Winner, Ev1, Ev2),
    reverse(Ev2, Transcript).

%! assign_agents(+Methods, -Assignments) is det.
%  Pair each candidate method with a semantic agent from the reasoning pool
%  (round-robin, deterministic). Every agent is validated as a legitimate actor
%  (agent_classes governance: only true agents may act).
assign_agents(Methods, Assignments) :-
    orchestration_agent_pool(Pool),
    include(valid_actor, Pool, Agents),
    assign_agents_(Methods, Agents, 0, Assignments).

assign_agents_([], _, _, []).
assign_agents_([M | Ms], Agents, I, [attempt(M, Agent) | Rest]) :-
    length(Agents, NA), NA > 0,
    Idx is I mod NA,
    nth0(Idx, Agents, Agent),
    I1 is I + 1,
    assign_agents_(Ms, Agents, I1, Rest).

%! orchestration_agent_pool(-Agents) is det.
%  SEMPL's own reasoning-module agents (all system_component / valid actors in
%  data/agent_classes.pl): the "team" the orchestrator dispatches methods to.
orchestration_agent_pool([llm_client, self_inspect, causal_grapher,
                          topo_sorter, repair_loop, process_model]).

%! run_attempts(+Assignments, +Subject, +Situation, +Adapter, +Options,
%!              -Attempts, +EvIn, -EvOut) is det.
%  Run the driver once per candidate method (each by its assigned agent) and
%  record every verdict — the orchestrator tries them all, then selects.
run_attempts([], _, _, _, _, [], Ev, Ev).
run_attempts([attempt(Method, Agent) | Rest], Subject, Situation, Adapter, Options,
             [attempt(Method, Agent, SubStatus, Outcome) | RestA], EvIn, EvOut) :-
    run_driver(problem(Subject, Situation, Method), Adapter, Options, Outcome),
    driver_status(Outcome, SubStatus),
    Ev1 = [event(attempt, tried(Method, Agent, SubStatus)) | EvIn],
    run_attempts(Rest, Subject, Situation, Adapter, Options, RestA, Ev1, EvOut).

%! select_winner(+Attempts, -Winner, -Status) is det.
%  The winner is the FIRST candidate (in candidate order) whose sub-run solved.
select_winner(Attempts, winner(Method, Agent, Outcome), solved(Method)) :-
    member(attempt(Method, Agent, solved, Outcome), Attempts),
    !.
select_winner(_Attempts, none, escalated(no_method)).

winner_events(solved(Method), winner(Method, Agent, _), EvIn,
              [event(orchestrate_result, solved(Method)),
               event(select, winner(Method, Agent)) | EvIn]).
winner_events(escalated(no_method), none, EvIn,
              [event(orchestrate_result, escalated(no_method)) | EvIn]).

% --- orchestration accessors ---

orchestration_status(orchestration(Status, _, _, _), Status).

%! orchestration_winner(+Orchestration, -Winner) is det.
%  Winner = winner(Method, Agent) | none.
orchestration_winner(orchestration(_, Winner, _, _), Result) :-
    ( Winner = winner(Method, Agent, _) -> Result = winner(Method, Agent)
    ; Result = none ).

%! orchestration_solution(+Orchestration, -Outcome) is semidet.
%  The winning sub-run's full driver Outcome (fails if no method solved).
orchestration_solution(orchestration(_, winner(_, _, Outcome), _, _), Outcome).

%! orchestration_attempts(+Orchestration, -Summary) is det.
%  Summary = [Method-Agent-SubStatus, ...] in candidate order.
orchestration_attempts(orchestration(_, _, Attempts, _), Summary) :-
    findall(M-A-S, member(attempt(M, A, S, _), Attempts), Summary).

orchestration_transcript(orchestration(_, _, _, Transcript), Transcript).

%! orchestration_string(+Orchestration, -String) is det.
%  Byte-stable rendering (one event per line + status), for determinism tests.
orchestration_string(orchestration(Status, _, _, Events), String) :-
    with_output_to(string(String),
        ( forall(member(Ev, Events), format("~q~n", [Ev])),
          format("status(~q)~n", [Status]) )).

% live_generator_eval.pl — Phase IV / LG-1: live-generator evaluation harness
%
% docs/sempl_next_steps.md "Phase IV — Live-Generator Validation" (LG-1: the
% evaluation harness + record/replay wiring that LG-2 (V-a ablation) and LG-3
% (V-b held-out resolution) reuse). Standalone (NOT wired into tests/run_tests.pl,
% the live path stays off the guardrail hot path):
%   swipl -q -g "consult('tests/live_generator_eval'),(run_live_generator_eval_tests->halt(0);halt(1))" -t "halt(1)"
%
% WHAT LG-1 BUILDS
%   * degrade_request/2 — the DEGRADED context: strips method_spec skeleton/expected,
%     process_so_far, memory and constraints, keeping only the problem + gap identity
%     (so request_key/2 and the record/replay key are unchanged).
%   * eval_cell/6 — one (Problem, Mode, Seed) cell: RECORD the generator's answer via
%     adapter(live,[generator(G),record(File)]), then REPLAY it from File via
%     adapter(replay, File) and score the REPLAY only (replay-derived numbers).
%   * eval_mode/6 — metrics over problems x seeds: first-try valid-chain rate
%     (passes discovery_request:ingest_response/2), output variance (distinct
%     returned chains / N, averaged per problem), sandbox-verify rate (the unmodified
%     discovery_driver reaches `solved` with max_attempts(1)).
%
% HONESTY — THE SCRIPTED STAND-IN HAS NO EVIDENTIAL WEIGHT
%   scripted_generator/3 is a deterministic stand-in used ONLY to validate the harness
%   plumbing (record -> replay -> metrics, determinism, non-mutation). Its numbers are
%   NOT a measurement of any model and MUST NOT be cited as the V-a result. LG-2 swaps
%   in a real, pinned-model generator (e.g. llm_adapter:copilot_generator/2, opt-in via
%   env) behind the SAME hook; only its recorded transcripts yield reportable numbers.

:- module(live_generator_eval,
          [ run_live_generator_eval_tests/0,
            degrade_request/2,          % +FullRequest, -DegradedRequest
            eval_cell/6,                % +Problem, +Mode, +Seed, +Generator, +File, -Cell
            eval_mode/6,                % +Problems, +Mode, +Seeds, +Generator, +Dir, -Metrics
            scripted_generator/3,       % +Seed-tagged request hook (stand-in)
            recorded_generator/3,       % LG-2: replays verbatim recorded model replies
            recorded_generator/4,       % LG-3: +Dir, replays recorded replies from Dir
            lg3_prompt/2,               % LG-3: +Request, -Prompt (schema + vocabulary)
            va3_problems/1,             % LG-3 V-a' problem set
            vb_cell/5,                  % LG-3 V-b: +Case, +Seed, +Generator, +File, -Cell
            vb_eval/4,                  % LG-3 V-b: +Seeds, +Generator, +Dir, -Summary
            lg3_dir/2                   % +Part (va | vb), -Dir
          ]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- use_module(sempl(discovery_request),
              [request_key/2, request_expected/2, request_gap/2, request_process_so_far/2,
               request_problem/2, make_request/4, valid_request/1,
               ingest_response/2, make_response/2, response_chain/2]).
:- use_module(sempl(discovery_driver),
              [discovery_request_for/2, run_driver/4, driver_status/2,
               driver_adoptions/2, driver_transcript/2]).
:- use_module(sempl(heldout_dropout),
              [heldout_case/3, heldout_cases/1, heldout_problem/2, heldout_step/2,
               dropout_process/2, f_verified/2, dropout_eligible/2]).
:- use_module('../data/cnl_ontology', [verb_pattern/2]).
:- use_module(sempl(llm_adapter), [llm_query/3, clear_oracle/0]).
:- use_module(sempl(discovery_proposal), [warm_corpus/0, discovery_snapshot/1]).

% ===========================================================================
% Degraded context
% ===========================================================================

%! degrade_request(+Full, -Degraded) is det.
%  Strip the compositional context (method spec, process-so-far, memory,
%  constraints); keep problem + gap so the dispatch key is identical.
degrade_request(discovery_request(Problem, Gap, context(Sit, method_spec(M, _, expected(_, O, _)), _, _, _)),
                discovery_request(Problem, Gap,
                    context(Sit, method_spec(M, [], expected(generate, O, unknown)),
                            process_so_far([]), memory([]), constraints([])))).

% ===========================================================================
% One cell: record via the live adapter, score from the replay
% ===========================================================================

%! eval_cell(+Problem, +Mode, +Seed, +Generator, +File, -Cell) is semidet.
%  Mode = full | degraded. Cell = cell(Problem, Mode, Seed, Valid, Chain, Verified)
%  with Valid in {true,false}, Chain the RAW returned chain (so variance also counts distinct invalid outputs), Verified
%  in {true,false}. The generator is called under adapter(live, ...) ONCE (recording
%  to File); everything scored is read back through adapter(replay, File).
eval_cell(Problem, Mode, Seed, Generator, File, cell(Problem, Mode, Seed, Valid, Chain, Verified)) :-
    discovery_request_for(Problem, Full),
    mode_request(Mode, Full, Request),
    ( exists_file(File) -> delete_file(File) ; true ),
    Hook = live_generator_eval:call_seeded(Generator, Seed, Mode),
    once(llm_query(adapter(live, [generator(Hook), record(File)]), Request, _)),
    clear_oracle,
    once(llm_query(adapter(replay, File), Request, Response)),
    ingest_response(Response, Verdict),
    response_chain(Response, Chain),
    ( Verdict = ingested(_, _) -> Valid = true ; Valid = false ),
    clear_oracle,
    run_driver(Problem, adapter(replay, File), [max_attempts(1)], Outcome),
    clear_oracle,
    ( driver_status(Outcome, solved) -> Verified = true ; Verified = false ).

mode_request(full, R, R).
mode_request(degraded, Full, Degraded) :- degrade_request(Full, Degraded).

:- public call_seeded/5.
call_seeded(Generator, Seed, Mode, Request, Response) :-
    call(Generator, seed(Seed, Mode), Request, Response).

% ===========================================================================
% Metrics over problems x seeds
% ===========================================================================

%! eval_mode(+Problems, +Mode, +Seeds, +Generator, +Dir, -Metrics) is det.
%  Metrics = metrics(Mode, N, ValidRate, Variance, VerifyRate). Transcripts are
%  written under Dir (one file per cell).
eval_mode(Problems, Mode, Seeds, Generator, Dir, metrics(Mode, N, ValidRate, Variance, VerifyRate)) :-
    findall(Cell,
            ( member(P, Problems), member(S, Seeds),
              cell_file(Dir, P, Mode, S, File),
              once(eval_cell(P, Mode, S, Generator, File, Cell)) ),
            Cells),
    length(Cells, N),
    N > 0,
    include([cell(_,_,_,true,_,_)]>>true, Cells, Valids), length(Valids, NV),
    include([cell(_,_,_,_,_,true)]>>true, Cells, Verifs), length(Verifs, NF),
    ValidRate is NV / N,
    VerifyRate is NF / N,
    length(Problems, NP), length(Seeds, NS),
    findall(V, ( member(P, Problems), problem_variance(P, Cells, NS, V) ), Vs),
    sum_list(Vs, Sum),
    Variance is Sum / NP,
    NP > 0.

problem_variance(P, Cells, NS, V) :-
    findall(Chain, member(cell(P, _, _, _, Chain, _), Cells), Chains),
    sort(Chains, Distinct),
    length(Distinct, ND),
    V is ND / NS.

cell_file(Dir, problem(Subject, Situation, Method), Mode, S, File) :-
    format(atom(File), '~w/~w_~w_~w_~w_~w.pl',
           [Dir, Subject, Situation, Method, Mode, S]).

% ===========================================================================
% Scripted stand-in generator (harness validation ONLY — see header)
% ===========================================================================

%! scripted_generator(+SeedMode, +Request, -Response) is semidet.
%  FULL context: reads the expected producer from method_spec and returns it.
%  DEGRADED: expected is the `unknown` stub, so the stand-in varies by seed
%  (one correct-ish, one out-of-vocabulary, one wrong-object). Deterministic.
scripted_generator(seed(Seed, _Mode), Request, Response) :-
    request_expected(Request, expected(Verb, Object, Result)),
    request_problem(Request, problem(Subject, _, _)),
    atomic_list_concat([Subject, reasoner], '_', Agent),
    (   Result \== unknown
    ->  Chain = [action(Object, Verb, Agent, Agent, Object, Agent, Result)]
    ;   Variant is Seed mod 3,
        degraded_chain(Variant, Subject, Agent, Object, Chain)
    ),
    make_response(Chain, Response).

degraded_chain(0, _, Agent, Object, [action(deg_ok, generate, Agent, Agent, Object, Agent, 'x:y')]).
degraded_chain(1, _, Agent, Object, [action(deg_oov, conjure, Agent, Agent, Object, Agent, 'x:y')]).
degraded_chain(2, _, Agent, _, [action(deg_wrong, generate, Agent, Agent, some_other_object, Agent, 'x:y')]).

% ===========================================================================
% LG-2 — recorded real-model replies (tests/fixtures/driver/live_lg2/)
% ===========================================================================

%! recorded_generator(+SeedMode, +Request, -Response) is semidet.
%  Serves the VERBATIM reply a pinned Copilot model gave for this (subject, mode,
%  seed) cell, parsed exactly as the live hook would (llm_adapter:reply_to_response/2
%  -> term_string, no goal execution). Fails if the reply is missing or unparseable.
recorded_generator(seed(Seed, Mode), Request, Response) :-
    request_problem(Request, problem(Subject, _, _)),
    live_dir(Dir),
    format(atom(File), '~w/~w_~w_~w.txt', [Dir, Subject, Mode, Seed]),
    exists_file(File),
    read_file_to_string(File, Text, []),
    llm_adapter:reply_to_response(Text, Response).

:- dynamic live_dir_/1.
:- prolog_load_context(directory, D),
   atomic_list_concat([D, '/fixtures/driver/live_lg2'], L),
   assertz(live_dir_(L)).
live_dir(D) :- live_dir_(D).

% ===========================================================================
% LG-3 — schema-preserving prompt, directory replay, V-b held-out scoring
% ===========================================================================
% docs/sempl_next_steps.md, Phase IV, "LG-3 claim-spec" (pre-registered before
% capture). Recorded replies live in tests/fixtures/driver/live_lg3/{va,vb}/ and are
% produced ONLY by the opt-in tests/lg3_capture.pl; everything here is offline.

%! lg3_prompt(+Request, -Prompt) is det.
%  LG-2's request_prompt/2 text plus the explicit output schema and the SEMPL verb
%  vocabulary, so FULL and DEGRADED differ ONLY in compositional context.
lg3_prompt(Request, Prompt) :-
    llm_adapter:request_prompt(Request, Base),
    findall(V, verb_pattern(V, _), Vs0),
    sort(Vs0, Vs),
    atomic_list_concat(Vs, ', ', VocabAtom),
    format(atom(Prompt),
           '~w~n~nOutput schema: each chain element is action(Id, Verb, Actor, Tool, \c
Object, Aux, \'slot:value\') where Id is a fresh lowercase atom unique within the \c
chain, Verb is one verb from the SEMPL vocabulary below, Actor, Tool and Object are \c
lowercase atoms, Aux is a lowercase atom (the input object or holder) or \c
at(Holder, Location), and the last argument is a quoted \'slot:value\' atom.~n\c
SEMPL verb vocabulary: ~w.',
           [Base, VocabAtom]).

%! recorded_generator(+Dir, +SeedMode, +Request, -Response) is semidet.
%  Serves the verbatim recorded reply <Dir>/<subject>_<mode>_<seed>.txt, parsed
%  exactly as the live hook would (strict term_string, no execution).
recorded_generator(Dir, seed(Seed, Mode), Request, Response) :-
    request_problem(Request, problem(Subject, _, _)),
    format(atom(File), '~w/~w_~w_~w.txt', [Dir, Subject, Mode, Seed]),
    exists_file(File),
    read_file_to_string(File, Text, []),
    llm_adapter:reply_to_response(Text, Response).

:- dynamic lg3_root_/1.
:- prolog_load_context(directory, D),
   atomic_list_concat([D, '/fixtures/driver/live_lg3'], L),
   assertz(lg3_root_(L)).

%! lg3_dir(+Part, -Dir) is det.  Part = va | vb.
lg3_dir(Part, Dir) :-
    lg3_root_(Root),
    atomic_list_concat([Root, '/', Part], Dir).

%! va3_problems(-Problems) is det.  V-a' problem set (pre-registered).
va3_problems([ problem(moon, explain_observation, analogy),
               problem(earth, explain_observation, analogy),
               problem(comet, explain_observation, analogy),
               problem(tide, explain_observation, analogy),
               problem(eclipse, explain_observation, analogy),
               problem(pendulum, explain_observation, analogy) ]).

%! vb_cell(+Case, +Seed, +Generator, +File, -Cell) is semidet.
%  One V-b call: RECORD the generator's answer for the held-out case's DD1 request,
%  then score ONLY the replay. Cell =
%    vb_cell(Case, Seed, Valid, Status, FVerified, Solved, Fidelity, Outcome)
%  Valid      — the reply passes ingest_response/2;
%  Status     — the Driver status at max_attempts(1) over the replay adapter;
%  FVerified  — when solved, every adopted chain strictly lowers F (f_verified/2);
%  Solved     — Status == solved and FVerified == true (the pre-registered call bar);
%  Fidelity   — fidelity(ActorMatch, AuxMatch) of the adopted producer of the gap
%               object against the held-out step (none when nothing was adopted);
%  Outcome    — solved | rejected(ingest(R)) | rejected(sandbox(R)) |
%               rejected(f_gate) | escalated(Reason).
vb_cell(Case, Seed, Generator, File,
        vb_cell(Case, Seed, Valid, Status, FVerified, Solved, Fidelity, Outcome)) :-
    heldout_problem(Case, Problem),
    discovery_request_for(Problem, Request),
    ( exists_file(File) -> delete_file(File) ; true ),
    Hook = live_generator_eval:call_seeded(Generator, Seed, full),
    (   once(llm_query(adapter(live, [generator(Hook), record(File)]), Request, _))
    ->  vb_scored_cell(Case, Seed, Problem, Request, File,
                       Valid, Status, FVerified, Solved, Fidelity, Outcome)
    ;   % Pre-registered: a reply that is not one bare chain term (or no reply at
        % all) is an INVALID, unsolved call — counted, never dropped.
        Valid = false, Status = escalated(no_response), FVerified = false,
        Solved = false, Fidelity = none, Outcome = rejected(unparseable_reply)
    ).

vb_scored_cell(Case, _Seed, Problem, Request, File,
               Valid, Status, FVerified, Solved, Fidelity, Outcome) :-
    clear_oracle,
    once(llm_query(adapter(replay, File), Request, Response)),
    ingest_response(Response, Verdict),
    ( Verdict = ingested(_, _) -> Valid = true ; Valid = false ),
    clear_oracle,
    run_driver(Problem, adapter(replay, File), [max_attempts(1)], DriverOut),
    clear_oracle,
    driver_status(DriverOut, Status),
    driver_adoptions(DriverOut, Adoptions),
    findall(C, member(discovery_adoption(_, _, _, chain(C), _, _), Adoptions), Chains),
    append(Chains, Adopted),
    (   Status == solved
    ->  ( f_verified(Case, Adopted) -> FVerified = true ; FVerified = false )
    ;   FVerified = false
    ),
    ( Status == solved, FVerified == true -> Solved = true ; Solved = false ),
    cell_fidelity(Case, Adopted, Fidelity),
    cell_outcome(Status, FVerified, DriverOut, Outcome).

cell_fidelity(_Case, [], none) :- !.
cell_fidelity(Case, Adopted, fidelity(ActorMatch, AuxMatch)) :-
    heldout_step(Case, action(_, _, GA, _, GO, GX, _)),
    (   member(action(_, _, A, _, GO, X, _), Adopted)
    ->  ( A == GA -> ActorMatch = true ; ActorMatch = false ),
        ( X == GX -> AuxMatch = true ; AuxMatch = false )
    ;   ActorMatch = false, AuxMatch = false
    ).

cell_outcome(solved, true, _, solved) :- !.
cell_outcome(solved, false, _, rejected(f_gate)) :- !.
cell_outcome(_, _, DriverOut, rejected(Reason)) :-
    driver_transcript(DriverOut, Events),
    memberchk(event(reject, Reason), Events), !.
cell_outcome(escalated(Reason), _, _, escalated(Reason)).

%! vb_eval(+Seeds, +Generator, +Dir, -Summary) is det.
%  Runs every held-out case x seed. Summary =
%    vb_summary(Cells, cases(Solved, Total), calls(SolvedCalls, NCalls))
%  with a case solved iff >= 2 of its 3 calls solve it (pre-registered; for other
%  seed counts, a strict majority of its calls).
vb_eval(Seeds, Generator, Dir,
        vb_summary(Cells, cases(NSolvedCases, NCases), calls(NSolvedCalls, NCalls))) :-
    heldout_cases(Cases),
    findall(Cell,
            ( member(Case, Cases), member(S, Seeds),
              format(atom(File), '~w/~w_full_~w.pl', [Dir, Case, S]),
              once(vb_cell(Case, S, Generator, File, Cell)) ),
            Cells),
    length(Cells, NCalls),
    include([vb_cell(_,_,_,_,_,true,_,_)]>>true, Cells, SolvedCells),
    length(SolvedCells, NSolvedCalls),
    length(Seeds, NS),
    findall(Case,
            ( member(Case, Cases),
              aggregate_all(count, member(vb_cell(Case,_,_,_,_,true,_,_), Cells), K),
              K * 2 > NS ),
            SolvedCases),
    length(SolvedCases, NSolvedCases),
    length(Cases, NCases).

%! heldout_generator(+SeedMode, +Request, -Response) is semidet.
%  Plumbing stand-in ONLY: answers with the held-out step itself (fresh id). Has no
%  evidential weight; it proves a perfect answer is scored as solved + F-verified.
heldout_generator(_SeedMode, Request, Response) :-
    request_problem(Request, problem(Case, recover_step, dropout)),
    heldout_step(Case, action(_, V, A, T, O, X, R)),
    make_response([action(standin_1, V, A, T, O, X, R)], Response).

%! filler_generator(+SeedMode, +Request, -Response) is semidet.
%  Plumbing stand-in ONLY: the trivial `generate Object` filler eligibility (4) rules out.
filler_generator(_SeedMode, Request, Response) :-
    request_gap(Request, step(_, O)),
    make_response([action(standin_2, generate, someone, someone, O, someone, 'x:y')],
                  Response).

% ===========================================================================
% Tests
% ===========================================================================

run_live_generator_eval_tests :- run_tests([live_generator_eval, lg3_harness, lg3_measured]).

problems([ problem(moon, explain_observation, analogy),
           problem(earth, explain_observation, analogy),
           problem(comet, explain_observation, analogy) ]).

tmp_dir(Dir) :-
    tmp_file(lg_eval, Base),
    atom_concat(Base, '_dir', Dir),
    ( exists_directory(Dir) -> true ; make_directory(Dir) ).

:- begin_tests(live_generator_eval).

test(degrade_keeps_dispatch_key_and_is_valid) :-
    problems([P|_]),
    discovery_request_for(P, Full),
    degrade_request(Full, Deg),
    request_key(Full, K), request_key(Deg, K),
    valid_request(Deg),
    request_expected(Deg, expected(generate, _, unknown)),
    request_gap(Full, G), request_gap(Deg, G).

test(full_context_scores_perfect_with_zero_variance_per_problem) :-
    problems(Ps), tmp_dir(Dir),
    eval_mode(Ps, full, [0,1,2], scripted_generator, Dir,
              metrics(full, 9, Valid, Variance, Verify)),
    Valid =:= 1, Verify =:= 1,
    abs(Variance - 1/3) < 1.0e-9.

test(degraded_context_is_measurably_worse_on_valid_and_verify_rates) :-
    problems(Ps), tmp_dir(Dir),
    eval_mode(Ps, degraded, [0,1,2], scripted_generator, Dir,
              metrics(degraded, 9, Valid, Variance, Verify)),
    abs(Valid - 2/3) < 1.0e-9,
    abs(Verify - 1/3) < 1.0e-9,
    Variance =:= 1.0.

test(record_then_replay_is_deterministic) :-
    problems([P|_]), tmp_dir(Dir),
    cell_file(Dir, P, full, 7, F1),
    eval_cell(P, full, 7, scripted_generator, F1, C1),
    read_file_string(F1, S1),
    eval_cell(P, full, 7, scripted_generator, F1, C2),
    read_file_string(F1, S2),
    C1 == C2, S1 == S2.

test(live_failure_yields_no_cell_and_writes_no_transcript) :-
    problems([P|_]), tmp_dir(Dir),
    cell_file(Dir, P, full, 9, F),
    assertion(\+ eval_cell(P, full, 9, always_fails, F, _)),
    assertion(\+ exists_file(F)).

test(evaluation_asserts_nothing_into_the_live_ontology) :-
    warm_corpus,
    discovery_snapshot(Before),
    problems(Ps), tmp_dir(Dir),
    eval_mode(Ps, degraded, [0,1,2], scripted_generator, Dir, _),
    discovery_snapshot(After),
    Before == After.

always_fails(_, _, _) :- fail.

read_file_string(File, String) :-
    setup_call_cleanup(open(File, read, S), read_string(S, _, String), close(S)).

test(lg2_recorded_model_replies_replay_deterministically) :-
    problems(Ps), tmp_dir(Dir),
    eval_mode(Ps, full, [0,1,2], recorded_generator, Dir, M1),
    eval_mode(Ps, full, [0,1,2], recorded_generator, Dir, M2),
    M1 == M2.

% LG-2 / V-a MEASURED (replay-derived; Claude Sonnet 5, N=3 x 3 problems per mode).
test(lg2_V_a_full_context_beats_degraded_on_all_three_metrics) :-
    problems(Ps), tmp_dir(Dir),
    eval_mode(Ps, full, [0,1,2], recorded_generator, Dir,
              metrics(full, 9, VF, XF, SF)),
    eval_mode(Ps, degraded, [0,1,2], recorded_generator, Dir,
              metrics(degraded, 9, VD, XD, SD)),
    print_message(informational, format("LG-2: FULL valid=~w var=~w verify=~w | DEGRADED valid=~w var=~w verify=~w", [VF,XF,SF,VD,XD,SD])),
    VF > VD, SF > SD, XF < XD.

:- end_tests(live_generator_eval).

% ===========================================================================
% LG-3 harness tests — offline plumbing only (stand-in generators carry NO
% evidential weight; the measured V-a'/V-b tests are added after capture).
% ===========================================================================

:- begin_tests(lg3_harness).

test(heldout_set_is_frozen_at_29_cases_with_resolvable_steps) :-
    heldout_cases(Cases),
    length(Cases, 29),
    forall(member(C, Cases), once(heldout_step(C, _))).

test(every_frozen_case_still_satisfies_the_eligibility_rule) :-
    forall(heldout_case(C, D, _),
           ( once(heldout_step(C, Step)), dropout_eligible(D, Step) )).

test(deterministic_loop_cannot_solve_any_heldout_case) :-
    clear_oracle,
    forall(heldout_case(C, _, _),
           ( heldout_problem(C, P),
             run_driver(P, adapter(oracle), [], Out),
             driver_status(Out, escalated(no_response)) )).

test(request_never_contains_the_heldout_step) :-
    forall(heldout_case(C, _, Id),
           ( heldout_problem(C, P),
             discovery_request_for(P, Req),
             request_process_so_far(Req, SoFar),
             \+ memberchk(action(Id, _, _, _, _, _, _), SoFar),
             heldout_step(C, action(_, _, _, _, O, _, _)),
             request_gap(Req, step(_, O)) )).

test(perfect_answer_stand_in_solves_every_case_with_full_fidelity) :-
    tmp_dir(Dir),
    vb_eval([0], heldout_generator, Dir,
            vb_summary(Cells, cases(29, 29), calls(29, 29))),
    forall(member(Cell, Cells),
           Cell = vb_cell(_, _, true, solved, true, true, fidelity(true, true), solved)).

test(trivial_filler_stand_in_solves_no_case) :-
    tmp_dir(Dir),
    vb_eval([0], filler_generator, Dir, vb_summary(_, cases(0, 29), calls(0, 29))).

test(vb_record_then_replay_is_deterministic) :-
    tmp_dir(Dir),
    atomic_list_concat([Dir, '/det.pl'], F),
    once(vb_cell(bank_reconciliation, 0, heldout_generator, F, C1)),
    read_file_to_string(F, S1, []),
    once(vb_cell(bank_reconciliation, 0, heldout_generator, F, C2)),
    read_file_to_string(F, S2, []),
    C1 == C2, S1 == S2.

test(vb_evaluation_asserts_nothing_into_the_live_ontology) :-
    warm_corpus,
    discovery_snapshot(Before),
    tmp_dir(Dir),
    vb_eval([0], heldout_generator, Dir, _),
    discovery_snapshot(After),
    Before == After.

test(lg3_prompt_states_schema_and_vocabulary_in_both_arms) :-
    problems([P|_]),
    discovery_request_for(P, Full),
    degrade_request(Full, Deg),
    lg3_prompt(Full, PF), lg3_prompt(Deg, PD),
    forall(member(Prompt, [PF, PD]),
           ( sub_atom(Prompt, _, _, _, 'Output schema: each chain element is action('),
             sub_atom(Prompt, _, _, _, 'SEMPL verb vocabulary: '),
             sub_atom(Prompt, _, _, _, generate) )).

:- end_tests(lg3_harness).

% ===========================================================================
% LG-3 MEASURED — replay-derived from tests/fixtures/driver/live_lg3/ (claude-sonnet-5,
% captured 2026-10-04/05; see PROVENANCE.md there). Locks the recorded results.
% ===========================================================================

:- begin_tests(lg3_measured).

test(all_pre_registered_cells_were_captured_from_the_pinned_model) :-
    lg3_dir(va, VA), lg3_dir(vb, VB),
    directory_files(VA, FA), include([F]>>file_name_extension(_, txt, F), FA, TA), length(TA, 120),
    directory_files(VB, FB), include([F]>>file_name_extension(_, txt, F), FB, TB), length(TB, 87),
    file_directory_name(VA, Root),
    atomic_list_concat([Root, '/manifest.pl'], Manifest),
    setup_call_cleanup(open(Manifest, read, S), read_all_terms(S, Terms), close(S)),
    length(Terms, 207),
    forall(member(T, Terms),
           T = capture(_, _, _, _, model("claude-sonnet-5"), stop_reason("end_turn"), _, _)).

read_all_terms(S, Terms) :-
    read_term(S, T, []),
    ( T == end_of_file -> Terms = [] ; Terms = [T | Rest], read_all_terms(S, Rest) ).

% V-a' (pre-registered margins: valid delta >= 0.20, verify delta >= 0.20, lower variance).
% Measured: valid 58/60 vs 58/60 (delta 0 — FAILS criterion 1), verify 54/60 vs 0/60
% (passes), variance 0.65 vs 0.983 (passes). V-a' therefore does NOT pass as registered.
test(va_prime_measured_schema_closes_validity_gap_context_drives_verification) :-
    va3_problems(Ps), numlist(0, 9, Seeds), lg3_dir(va, D), tmp_dir(T),
    eval_mode(Ps, full, Seeds, recorded_generator(D), T, metrics(full, 60, VF, XF, SF)),
    eval_mode(Ps, degraded, Seeds, recorded_generator(D), T, metrics(degraded, 60, VD, XD, SD)),
    abs(VF - 58/60) < 1.0e-9, abs(VD - 58/60) < 1.0e-9,
    abs(SF - 54/60) < 1.0e-9, SD =:= 0,
    abs(XF - 0.65) < 1.0e-9, abs(XD - 59/60) < 1.0e-9,
    \+ VF - VD >= 0.20,
    SF - SD >= 0.20,
    XF < XD.

% V-b (pre-registered bar: >= 15 of 29 cases solved, a case solved iff >= 2 of 3
% calls reach `solved` AND strictly lower F). Measured: 16/29 cases, 47/87 calls.
test(vb_measured_meets_the_pre_registered_bar_with_zero_live_mutation) :-
    lg3_dir(vb, D), tmp_dir(T),
    warm_corpus, discovery_snapshot(Before),
    vb_eval([0, 1, 2], recorded_generator(D), T,
            vb_summary(Cells, cases(16, 29), calls(47, 87))),
    discovery_snapshot(After),
    Before == After,
    16 >= 15,
    findall(O, member(vb_cell(_, _, _, _, _, _, _, O), Cells), Os),
    aggregate_all(count, member(rejected(f_gate), Os), 8),
    aggregate_all(count, member(rejected(unparseable_reply), Os), 3),
    aggregate_all(count, member(rejected(sandbox(_)), Os), 22),
    aggregate_all(count, member(rejected(ingest(_)), Os), 6),
    aggregate_all(count, member(escalated(budget_exhausted), Os), 1),
    aggregate_all(count, member(vb_cell(_, _, _, _, _, true, fidelity(true, true), _), Cells), 42).

test(vb_measured_replay_is_deterministic) :-
    lg3_dir(vb, D), tmp_dir(T1), tmp_dir(T2),
    vb_eval([0, 1, 2], recorded_generator(D), T1, S1),
    vb_eval([0, 1, 2], recorded_generator(D), T2, S2),
    S1 == S2.

:- end_tests(lg3_measured).

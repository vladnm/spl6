% test_discovery_driver.pl — Discovery Driver DD0 tests
%
% Discovery Phase II — DD0. Validates the oracle-driven loop end-to-end:
%   * the loop CLOSES on a seeded fixture (method missing a step → ask oracle →
%     verify → adopt → re-run → success),
%   * it ESCALATES deterministically (no response / unverifiable response /
%     budget exhausted),
%   * BOUNDARY VALIDATION rejects out-of-vocabulary chains,
%   * the transcript is byte-stable across runs,
%   * the run asserts NOTHING into the live ontology (snapshot before == after).

:- module(test_discovery_driver, [run_discovery_driver_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(discovery_driver),
              [run_driver/4, run_driver/2, driver_status/2, driver_actions/2,
               driver_transcript/2, driver_adoptions/2, write_driver_adoptions/2,
               driver_confidence/2, driver_unresolved/2,
               driver_amendments/2, write_driver_amendments/2,
               run_orchestrator/4, orchestration_status/2, orchestration_winner/2,
               orchestration_attempts/2, orchestration_solution/2,
               orchestration_string/2,
               transcript_string/2, discovery_request_for/2]).
:- use_module(sempl(discovery_request),
              [validate_chain/2, request_key/2, request_situation/2,
               request_method/2, request_skeleton/2, request_expected/2,
               request_memory/2, request_constraints/2, valid_request/1,
               make_response/2, make_response/3, ingest_response/2,
               response_chain/2, response_deltas/2]).
:- use_module(sempl(llm_adapter),
              [clear_oracle/0, load_oracle_fixture/1, copilot_generator/2,
               local_generator/2, local_messages/2, local_model/1]).
:- use_module(sempl(discovery_proposal),
              [warm_corpus/0, discovery_snapshot/1]).
:- use_module(driver_benchmark, []).

:- dynamic fixture_dir/1.
:- ( prolog_load_context(directory, D)
   -> retractall(fixture_dir(_)), assertz(fixture_dir(D))
   ;  true ).

fixture_file(File) :-
    fixture_dir(D),
    atomic_list_concat([D, '/fixtures/driver/oracle_responses.pl'], File).

ensure_fixture :-
    clear_oracle,
    fixture_file(File),
    load_oracle_fixture(File).

% DD5 test generator: a deterministic stand-in for the live model. Given a
% request it returns the same chain the oracle fixture would, simulating a live
% Copilot answer so record/replay can be exercised without a network.
driver_live_stub(Request, Response) :-
    request_key(Request, Key),
    stub_answer(Key, Response).

stub_answer(key(moon, analogy, moon_source_case), Response) :-
    make_response([action(drv_moon_source_case, generate, moon_reasoner,
                          moon_reasoner, moon_source_case, moon_reasoner,
                          'source_case:recalled')], Response).
stub_answer(key(uncertain_subject, analogy, uncertain_subject_source_case), Response) :-
    make_response([action(drv_uncertain_source_case, generate,
                          uncertain_subject_reasoner, uncertain_subject_reasoner,
                          uncertain_subject_source_case, uncertain_subject_reasoner,
                          'source_case:recalled')],
                  [delta(verb_pattern, [conjecture, creation])], Response).

% DD5 helper: count oracle fixture terms recorded in a transcript file.
recorded_count(File, N) :-
    setup_call_cleanup(
        open(File, read, S),
        read_recorded_fixture_terms(S, Terms),
        close(S)),
    length(Terms, N).

read_recorded_fixture_terms(S, Terms) :-
    read_term(S, T, []),
    (   T == end_of_file
    ->  Terms = []
    ;   ( ( T = oracle_response(_,_,_) ; T = oracle_response(_,_) )
        ->  Terms = [T|Rest] ; Terms = Rest ),
        read_recorded_fixture_terms(S, Rest)
    ).

run_discovery_driver_tests :-
    run_tests(discovery_driver),
    run_tests(discovery_request_formulation),
    run_tests(discovery_response_ingestion),
    run_tests(discovery_driver_adoption),
    run_tests(discovery_driver_control),
    run_tests(discovery_driver_recordreplay),
    run_tests(discovery_driver_selfcorrect),
    run_tests(discovery_driver_orchestration),
    run_tests(driver_benchmark).

:- begin_tests(discovery_driver).

% The seeded analogy problem closes the loop: the engine surfaces the missing
% source_case producer, the oracle supplies it, verification passes, and re-run
% repairs cleanly.
test(oracle_loop_closes) :-
    ensure_fixture,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    driver_status(Outcome, Status),
    assertion(Status == solved),
    driver_actions(Outcome, Final),
    % the adopted producer for moon_source_case is present in the final process
    assertion(memberchk(action(_, generate, _, _, moon_source_case, _, _), Final)).

% No canned answer for this subject → the loop escalates to the human.
test(escalates_without_oracle_response) :-
    clear_oracle,
    run_driver(problem(comet, explain_observation, analogy), Outcome),
    driver_status(Outcome, Status),
    assertion(Status == escalated(no_response)).

% Boundary validation: an out-of-vocabulary verb is rejected; an in-vocabulary
% well-formed chain passes.
test(boundary_rejects_out_of_vocabulary) :-
    assertion(\+ validate_chain(
        [action(b, hack_the_planet, a, a, o, a, 'r:s')], _)),
    assertion(validate_chain(
        [action(g, generate, r, r, o, r, 'o:made')], _)).

% Boundary validation: an oversized chain is rejected.
test(boundary_rejects_oversized_chain) :-
    numlist(1, 20, Ns),
    maplist([N, action(Id, generate, r, r, o, r, 'o:made')]>>
                atom_concat(s, N, Id),
            Ns, Big),
    assertion(\+ validate_chain(Big, _)).

% A well-formed but INEFFECTIVE answer (does not produce the gap object) passes
% the boundary but fails the sandbox → verify-before-adopt escalates.
test(unverified_response_escalates) :-
    ensure_fixture,
    run_driver(problem(ineffective_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    driver_status(Outcome, Status),
    assertion(Status == escalated(unverified_response)).

% An out-of-vocabulary answer is rejected at the boundary → escalates.
test(unsafe_response_escalates) :-
    ensure_fixture,
    run_driver(problem(unsafe_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    driver_status(Outcome, Status),
    assertion(Status == escalated(unverified_response)).

% A zero-attempt budget escalates even though the oracle could answer.
test(budget_exhausted_escalates) :-
    ensure_fixture,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(0)], Outcome),
    driver_status(Outcome, Status),
    assertion(Status == escalated(budget_exhausted)).

% The transcript is byte-stable across identical runs.
test(transcript_is_deterministic) :-
    ensure_fixture,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], O1),
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], O2),
    transcript_string(O1, S1),
    transcript_string(O2, S2),
    assertion(S1 == S2).

% The whole loop asserts NOTHING into the live ontology.
test(asserts_nothing_into_live_ontology) :-
    warm_corpus,
    discovery_snapshot(Before),
    ensure_fixture,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], _),
    run_driver(problem(comet, explain_observation, analogy), _),
    run_driver(problem(ineffective_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], _),
    discovery_snapshot(After),
    assertion(Before == After).

:- end_tests(discovery_driver).

% ===========================================================================
% DD1 — request formulation (context specification)
% ===========================================================================

:- begin_tests(discovery_request_formulation).

% The formulated request names the exact missing-object spec: the dispatch key,
% the expected producer (verb + object + result slot recovered from the method's
% complete expansion), the method and its skeleton, and the situation.
test(request_names_exact_spec) :-
    discovery_request_for(problem(moon, explain_observation, analogy), Req),
    request_key(Req, Key),
    assertion(Key == key(moon, analogy, moon_source_case)),
    request_expected(Req, Expected),
    assertion(Expected == expected(generate, moon_source_case, 'source_case:recalled')),
    request_method(Req, Method),
    assertion(Method == analogy),
    request_skeleton(Req, Skeleton),
    assertion(Skeleton == [compare, detect, review]),
    request_situation(Req, Situation),
    assertion(Situation == explain_observation),
    assertion(valid_request(Req)).

% The request carries ordering constraints (from explain.pl provenance) that name
% the gap object.
test(request_constraints_name_gap_object) :-
    discovery_request_for(problem(moon, explain_observation, analogy), Req),
    request_constraints(Req, Constraints),
    assertion(Constraints \== []),
    term_string(Constraints, S),
    assertion(sub_string(S, _, _, _, "moon_source_case")).

% Agent memory lists the objects already produced upstream; the missing gap
% object is absent (that is what makes it the gap).
test(request_memory_excludes_gap_includes_produced) :-
    discovery_request_for(problem(moon, explain_observation, analogy), Req),
    request_memory(Req, Available),
    assertion(memberchk(moon_target_case, Available)),
    assertion(\+ memberchk(moon_source_case, Available)).

% Request formulation is deterministic across runs.
test(request_is_deterministic) :-
    discovery_request_for(problem(moon, explain_observation, analogy), R1),
    discovery_request_for(problem(moon, explain_observation, analogy), R2),
    assertion(R1 == R2).

% For several seeded subjects the request names the exact per-subject missing
% producer — confirming the formulation generalises beyond the single fixture.
test(request_generalises_across_subjects) :-
    forall(
        member(Subject, [moon, earth, comet]),
        ( discovery_request_for(problem(Subject, explain_observation, analogy), Req),
          atom_concat(Subject, '_source_case', Obj),
          request_key(Req, key(Subject, analogy, Obj)),
          request_expected(Req, expected(generate, Obj, 'source_case:recalled')) )).

:- end_tests(discovery_request_formulation).

% ===========================================================================
% DD2 — response ingestion (parse + normalise + typed rejection)
% ===========================================================================

:- begin_tests(discovery_response_ingestion).

% A well-formed chain-only response is ingested with empty deltas.
test(ingests_valid_chain) :-
    make_response([action(a1, generate, r, r, o, r, 'o:made')], Resp),
    ingest_response(Resp, Verdict),
    assertion(Verdict == ingested(chain([action(a1, generate, r, r, o, r, 'o:made')]),
                                  deltas([]))).

% Normalisation coerces string slots to atoms.
test(normalises_string_slots) :-
    make_response([action("a1", "generate", "r", "r", "o", "r", "o:made")], Resp),
    ingest_response(Resp, ingested(chain([Step]), deltas([]))),
    assertion(Step == action(a1, generate, r, r, o, r, 'o:made')).

% Normalisation rewrites the Holder-Location pair convention to at/2.
test(normalises_aux_pair_to_at) :-
    make_response([action(a1, generate, r, r, o, holder - loc, 'o:made')], Resp),
    ingest_response(Resp, ingested(chain([Step]), deltas([]))),
    assertion(Step = action(_, _, _, _, _, at(holder, loc), _)).

% Out-of-vocabulary verbs are rejected with a typed reason.
test(rejects_out_of_vocabulary) :-
    make_response([action(a1, hack_the_planet, r, r, o, r, 'o:x')], Resp),
    ingest_response(Resp, Verdict),
    assertion(Verdict == rejected(out_of_vocabulary(hack_the_planet))).

% Oversized chains are rejected.
test(rejects_oversized_chain) :-
    numlist(1, 20, Ns),
    findall(action(Id, generate, r, r, o, r, 'o:made'),
            ( member(N, Ns), atom_concat(s, N, Id) ),
            Big),
    make_response(Big, Resp),
    ingest_response(Resp, Verdict),
    assertion(Verdict == rejected(oversized_chain)).

% Malformed steps (not action/7) are rejected.
test(rejects_malformed_step) :-
    make_response([not_an_action], Resp),
    ingest_response(Resp, rejected(Reason)),
    assertion(Reason = malformed_step(_)).

% Duplicate step ids are rejected.
test(rejects_duplicate_step_id) :-
    make_response([action(a1, generate, r, r, o1, r, 'o1:made'),
                   action(a1, generate, r, r, o2, r, 'o2:made')], Resp),
    ingest_response(Resp, Verdict),
    assertion(Verdict == rejected(duplicate_step_id(a1))).

% A non-response term is rejected as malformed.
test(rejects_non_response) :-
    ingest_response(garbage, Verdict),
    assertion(Verdict == rejected(malformed_response)).

% An empty chain is rejected.
test(rejects_empty_chain) :-
    make_response([], Resp),
    ingest_response(Resp, Verdict),
    assertion(Verdict == rejected(empty_chain)).

% Typed ontology deltas on the whitelist are ingested and normalised; they are
% carried by the verdict, not adopted (nothing live).
test(ingests_typed_deltas) :-
    make_response([action(a1, generate, r, r, o, r, 'o:made')],
                  [delta(verb_pattern, ["estimate", "creation"])], Resp),
    ingest_response(Resp, ingested(chain(_), deltas(Deltas))),
    assertion(Deltas == [delta(verb_pattern, [estimate, creation])]),
    response_deltas(Resp, Raw),
    assertion(Raw == [delta(verb_pattern, ["estimate", "creation"])]).

% A delta with an unknown kind is rejected.
test(rejects_unknown_delta_kind) :-
    make_response([action(a1, generate, r, r, o, r, 'o:made')],
                  [delta(launch_missiles, [now])], Resp),
    ingest_response(Resp, rejected(Reason)),
    assertion(Reason = malformed_delta(_)).

% Ingestion is deterministic across runs.
test(ingestion_is_deterministic) :-
    make_response([action(a1, generate, r, r, o, r, 'o:made')], Resp),
    ingest_response(Resp, V1),
    ingest_response(Resp, V2),
    assertion(V1 == V2).

:- end_tests(discovery_response_ingestion).

% ===========================================================================
% DD3 — transient sandbox verification + adoption gate (human-review queue)
% ===========================================================================

:- begin_tests(discovery_driver_adoption).

% A solved run records exactly one sandbox-verified candidate adoption naming the
% gap object, with a bridge-count reduction as evidence.
test(solved_run_records_verified_adoption) :-
    ensure_fixture,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    driver_status(Outcome, solved),
    driver_adoptions(Outcome, Adoptions),
    assertion(Adoptions = [_]),
    Adoptions = [Adoption],
    Adoption = discovery_adoption(_Id, problem(moon, explain_observation, analogy),
                   step(_, moon_source_case), chain(Chain), deltas([]),
                   verification(sandbox_driver, metric_delta(bridges, Before, After),
                                verified)),
    assertion(memberchk(action(_, generate, _, _, moon_source_case, _, _), Chain)),
    assertion(Before > After).

% The verify event and candidate event appear in the transcript (observability).
test(transcript_records_verify_and_candidate) :-
    ensure_fixture,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    driver_transcript(Outcome, Events),
    assertion(memberchk(event(verify, verified(_)), Events)),
    assertion(memberchk(event(candidate, discovery_adoption(_,_,_,_,_,_)), Events)).

% An ineffective answer (wrong object) is refuted by the sandbox → no adoption,
% and the rejection reason is recorded as a sandbox refutation.
test(ineffective_answer_no_adoption) :-
    ensure_fixture,
    run_driver(problem(ineffective_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    driver_status(Outcome, escalated(unverified_response)),
    driver_adoptions(Outcome, Adoptions),
    assertion(Adoptions == []),
    driver_transcript(Outcome, Events),
    assertion(memberchk(event(reject, sandbox(_)), Events)).

% An out-of-vocabulary answer is rejected at ingestion → no adoption, and the
% rejection reason is recorded as an ingestion refutation.
test(unsafe_answer_ingest_reject) :-
    ensure_fixture,
    run_driver(problem(unsafe_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    driver_adoptions(Outcome, Adoptions),
    assertion(Adoptions == []),
    driver_transcript(Outcome, Events),
    assertion(memberchk(event(reject, ingest(out_of_vocabulary(_))), Events)).

% The adoption-queue writer is idempotent (two writes → one record) and asserts
% nothing into the live ontology.
test(writer_is_idempotent_and_non_destructive) :-
    warm_corpus,
    discovery_snapshot(Before),
    ensure_fixture,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    tmp_file_stream(text, TmpFile, S), close(S),
    write_driver_adoptions(Outcome, TmpFile),
    count_file_adoptions(TmpFile, N1),
    write_driver_adoptions(Outcome, TmpFile),
    count_file_adoptions(TmpFile, N2),
    assertion(N1 == 1),
    assertion(N2 == 1),
    discovery_snapshot(After),
    assertion(Before == After),
    catch(delete_file(TmpFile), _, true).

% helper: count discovery_adoption/6 terms written to a file
count_file_adoptions(File, N) :-
    setup_call_cleanup(
        open(File, read, S),
        read_adoption_terms(S, Terms),
        close(S)),
    length(Terms, N).

read_adoption_terms(S, Terms) :-
    read_term(S, T, []),
    (   T == end_of_file
    ->  Terms = []
    ;   ( T = discovery_adoption(_,_,_,_,_,_) -> Terms = [T|Rest] ; Terms = Rest ),
        read_adoption_terms(S, Rest)
    ).

:- end_tests(discovery_driver_adoption).

% ===========================================================================
% DD4 — iteration controller: termination, budget, confidence + uncertainty
% ===========================================================================

:- begin_tests(discovery_driver_control).

% Success predicate: a solved run reports high confidence and no unresolved
% assumptions; the DD4 accessors read them back.
test(solved_reports_high_confidence) :-
    ensure_fixture,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    driver_status(Outcome, solved),
    driver_confidence(Outcome, Confidence),
    assertion(Confidence == high),
    driver_unresolved(Outcome, Unresolved),
    assertion(Unresolved == []).

% Uncertainty: a sandbox-VERIFIED chain that also carries an ungated ontology
% delta is an unresolved assumption; under the default zero budget the loop
% escalates to the human as low confidence (verify-before-adopt still held — the
% candidate is recorded — but the ontology change must be adjudicated).
test(unresolved_assumption_escalates_low_confidence) :-
    ensure_fixture,
    run_driver(problem(uncertain_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    driver_status(Outcome, Status),
    assertion(Status == escalated(low_confidence(low))),
    driver_unresolved(Outcome, Unresolved),
    assertion(Unresolved == [delta(verb_pattern, [conjecture, creation])]),
    driver_adoptions(Outcome, Adoptions),
    assertion(Adoptions = [_]).

% Uncertainty budget: tolerating one unresolved assumption lets the same run
% solve, at reduced (medium) confidence, carrying the assumption for review.
test(tolerated_assumption_solves_at_medium_confidence) :-
    ensure_fixture,
    run_driver(problem(uncertain_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3), max_unresolved(1)], Outcome),
    driver_status(Outcome, solved),
    driver_confidence(Outcome, Confidence),
    assertion(Confidence == medium),
    driver_unresolved(Outcome, Unresolved),
    assertion(Unresolved == [delta(verb_pattern, [conjecture, creation])]).

% The confidence-floor knob: demanding HIGH confidence rejects the medium-
% confidence (assumption-carrying) result even within the unresolved budget.
test(confidence_floor_rejects_medium) :-
    ensure_fixture,
    run_driver(problem(uncertain_subject, explain_observation, analogy),
               adapter(oracle),
               [max_attempts(3), max_unresolved(1), confidence_floor(high)],
               Outcome),
    driver_status(Outcome, Status),
    assertion(Status == escalated(low_confidence(medium))).

% Budget enforcement: a zero-attempt budget terminates deterministically with a
% budget_exhausted escalation (no unbounded iteration), byte-stable across runs.
test(budget_enforced_and_deterministic) :-
    ensure_fixture,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(0)], O1),
    run_driver(problem(moon, explain_observation, analogy),
               adapter(oracle), [max_attempts(0)], O2),
    driver_status(O1, escalated(budget_exhausted)),
    transcript_string(O1, S1),
    transcript_string(O2, S2),
    assertion(S1 == S2).

% Accessor defaults: an escalation that never reached the success predicate has
% no recorded confidence/uncertainty; the accessors default cleanly.
test(accessors_default_when_absent) :-
    clear_oracle,
    run_driver(problem(comet, explain_observation, analogy), Outcome),
    driver_status(Outcome, escalated(no_response)),
    driver_confidence(Outcome, Confidence),
    assertion(Confidence == unknown),
    driver_unresolved(Outcome, Unresolved),
    assertion(Unresolved == []).

% The DD4 control paths assert NOTHING into the live ontology (the carried
% ontology deltas are proposals, never applied).
test(control_loop_asserts_nothing) :-
    warm_corpus,
    discovery_snapshot(Before),
    ensure_fixture,
    run_driver(problem(uncertain_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], _),
    run_driver(problem(uncertain_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3), max_unresolved(1)], _),
    discovery_snapshot(After),
    assertion(Before == After).

:- end_tests(discovery_driver_control).

% ===========================================================================
% DD5 — live adapter (opt-in) + record/replay
% ===========================================================================

:- begin_tests(discovery_driver_recordreplay).

% The live adapter closes the loop through an INJECTED generator hook (a
% deterministic stand-in for the live model), with no oracle fixture loaded.
test(live_adapter_solves_via_injected_generator) :-
    clear_oracle,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(live, [generator(test_discovery_driver:driver_live_stub)]),
               [max_attempts(3)], Outcome),
    driver_status(Outcome, solved),
    driver_confidence(Outcome, Confidence),
    assertion(Confidence == high).

% A live call is RECORDED as a fixture term and REPLAYED byte-for-byte: the two
% transcripts are identical (the DD5 acceptance bar).
test(live_record_replays_byte_for_byte) :-
    clear_oracle,
    tmp_file_stream(text, F, S), close(S),
    run_driver(problem(moon, explain_observation, analogy),
               adapter(live, [generator(test_discovery_driver:driver_live_stub),
                              record(F)]),
               [max_attempts(3)], O1),
    driver_status(O1, solved),
    transcript_string(O1, S1),
    recorded_count(F, N),
    assertion(N == 1),
    clear_oracle,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(replay, F), [max_attempts(3)], O2),
    driver_status(O2, solved),
    transcript_string(O2, S2),
    assertion(S1 == S2),
    catch(delete_file(F), _, true).

% Recording is idempotent: two live runs record ONE fixture per request key.
test(live_record_is_idempotent) :-
    clear_oracle,
    tmp_file_stream(text, F, S), close(S),
    run_driver(problem(moon, explain_observation, analogy),
               adapter(live, [generator(test_discovery_driver:driver_live_stub),
                              record(F)]),
               [max_attempts(3)], _),
    clear_oracle,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(live, [generator(test_discovery_driver:driver_live_stub),
                              record(F)]),
               [max_attempts(3)], _),
    recorded_count(F, N),
    assertion(N == 1),
    catch(delete_file(F), _, true).

% A delta-carrying live answer records the 3-arg fixture form and replays the
% carried unresolved assumption byte-for-byte.
test(live_record_replays_deltas_byte_for_byte) :-
    clear_oracle,
    tmp_file_stream(text, F, S), close(S),
    run_driver(problem(uncertain_subject, explain_observation, analogy),
               adapter(live, [generator(test_discovery_driver:driver_live_stub),
                              record(F)]),
               [max_attempts(3), max_unresolved(1)], O1),
    driver_status(O1, solved),
    driver_unresolved(O1, U1),
    assertion(U1 == [delta(verb_pattern, [conjecture, creation])]),
    transcript_string(O1, S1),
    clear_oracle,
    run_driver(problem(uncertain_subject, explain_observation, analogy),
               adapter(replay, F), [max_attempts(3), max_unresolved(1)], O2),
    driver_unresolved(O2, U2),
    assertion(U2 == U1),
    transcript_string(O2, S2),
    assertion(S1 == S2),
    catch(delete_file(F), _, true).

% The live adapter is OPT-IN: with no generator hook it cannot answer, so the
% loop escalates gracefully rather than erroring.
test(live_adapter_without_generator_escalates) :-
    clear_oracle,
    run_driver(problem(moon, explain_observation, analogy),
               adapter(live, []), [max_attempts(3)], Outcome),
    driver_status(Outcome, escalated(no_response)).

% The reference Copilot hook is offline-safe: with no endpoint/token in the
% environment it fails cleanly (never touches the network, needs no secret).
test(copilot_generator_is_offline_safe) :-
    clear_oracle,
    discovery_request_for(problem(moon, explain_observation, analogy), Request),
    assertion(\+ copilot_generator(Request, _)).

% The local-model hook is opt-in too: no SEMPL_LOCAL_ENDPOINT => no network call.
test(local_generator_is_offline_safe,
     [setup(unsetenv('SEMPL_LOCAL_ENDPOINT'))]) :-
    clear_oracle,
    discovery_request_for(problem(moon, explain_observation, analogy), Request),
    assertion(\+ local_generator(Request, _)),
    local_messages(hello, Result),
    assertion(Result == error(no_local_endpoint)).

% The local generator is pinned and kept apart from the claude-sonnet-5 baseline.
test(local_model_is_pinned_and_separate) :-
    local_model(M),
    assertion(sub_atom(M, _, _, _, '@815b83c0df8ffd1d1b5244cf75fd6ef14fca9ef9')),
    llm_adapter:anthropic_model(A),
    assertion(M \== A).

test(local_reply_code_fence_is_stripped) :-
    llm_adapter:strip_code_fence('```prolog\nchain([a])\n```', B1),
    assertion(B1 == 'chain([a])'),
    llm_adapter:strip_code_fence('chain([a])', B2),
    assertion(B2 == 'chain([a])').

:- end_tests(discovery_driver_recordreplay).

% ===========================================================================
% DD6 — introspection-driven self-correction (engine/ontology deficiencies)
% ===========================================================================

:- begin_tests(discovery_driver_selfcorrect).

% Default (self_correct off): an out-of-vocabulary verb is treated as the model's
% problem — the run escalates unverified_response and proposes NO amendment.
test(self_correct_off_by_default) :-
    ensure_fixture,
    run_driver(problem(novel_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3)], Outcome),
    driver_status(Outcome, escalated(unverified_response)),
    driver_amendments(Outcome, As),
    assertion(As == []).

% With self_correct enabled, an ontology deficiency (an out-of-vocabulary verb the
% model legitimately needs) yields a sandbox-VERIFIED, human-gated amendment queued
% to the review file, with ZERO live-ontology mutation and no verb leak.
test(engine_deficiency_yields_verified_queued_amendment) :-
    warm_corpus,
    discovery_snapshot(Before),
    ensure_fixture,
    run_driver(problem(novel_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3), self_correct(true)], Outcome),
    driver_status(Outcome, Status),
    assertion(Status == escalated(engine_deficiency(pattern_mapping(conjecture)))),
    driver_amendments(Outcome, As),
    assertion(As = [proposed_amendment(_, pattern_mapping, conjecture,
                                       provenance(discovery_driver, _, _))]),
    % the transiently registered verb was retracted (no live mutation)
    assertion(\+ cnl_ontology:verb_pattern(conjecture, _)),
    discovery_snapshot(After),
    assertion(Before == After),
    % the queue writer is idempotent (two writes -> one record)
    tmp_file_stream(text, TmpFile, S), close(S),
    write_driver_amendments(Outcome, TmpFile),
    count_file_amendments(TmpFile, N1),
    write_driver_amendments(Outcome, TmpFile),
    count_file_amendments(TmpFile, N2),
    assertion(N1 == 1),
    assertion(N2 == 1),
    catch(delete_file(TmpFile), _, true).

% The verification gate is real: an out-of-vocabulary answer that does NOT close
% the gap is refuted even after adding the verb, so self-correction falls back to
% the ordinary unverified_response escalation and queues nothing.
test(non_verifiable_deficiency_falls_back) :-
    ensure_fixture,
    run_driver(problem(stubborn_subject, explain_observation, analogy),
               adapter(oracle), [max_attempts(3), self_correct(true)], Outcome),
    driver_status(Outcome, escalated(unverified_response)),
    driver_amendments(Outcome, As),
    assertion(As == []).

% helper: count proposed_amendment/4 terms written to a file
count_file_amendments(File, N) :-
    setup_call_cleanup(
        open(File, read, S),
        read_proposed_amendment_terms(S, Terms),
        close(S)),
    length(Terms, N).

read_proposed_amendment_terms(S, Terms) :-
    read_term(S, T, []),
    (   T == end_of_file
    ->  Terms = []
    ;   ( T = proposed_amendment(_,_,_,_) -> Terms = [T|Rest] ; Terms = Rest ),
        read_proposed_amendment_terms(S, Rest)
    ).

:- end_tests(discovery_driver_selfcorrect).

% ===========================================================================
% DD7 — multi-method / multi-agent orchestration
% ===========================================================================

:- begin_tests(discovery_driver_orchestration).

% The milestone: a task that requires MORE THAN ONE method. analogy (first
% candidate) has no oracle answer and escalates; the orchestrator tries the next
% candidate, elimination, which solves — and selects it as the verified winner.
test(orchestrator_solves_by_trying_multiple_methods) :-
    ensure_fixture,
    run_orchestrator(task(comet, explain_observation), adapter(oracle), [], Orc),
    orchestration_status(Orc, Status),
    assertion(Status == solved(elimination)),
    orchestration_winner(Orc, winner(WM, WA)),
    assertion(WM == elimination),
    assertion(agent_classes:valid_actor(WA)),
    orchestration_attempts(Orc, Attempts),
    assertion(Attempts = [analogy-_-escalated(no_response),
                          elimination-_-solved]),
    orchestration_solution(Orc, Sol),
    driver_status(Sol, solved).

% When several candidates verify, the orchestrator PREFERS the first in candidate
% order (analogy before elimination).
test(orchestrator_prefers_first_verified_method) :-
    ensure_fixture,
    run_orchestrator(task(moon, explain_observation), adapter(oracle), [], Orc),
    orchestration_status(Orc, solved(analogy)),
    orchestration_winner(Orc, winner(analogy, _)).

% Every candidate is dispatched to a DISTINCT, valid semantic agent.
test(orchestrator_dispatches_to_distinct_valid_agents) :-
    ensure_fixture,
    run_orchestrator(task(comet, explain_observation), adapter(oracle), [], Orc),
    orchestration_attempts(Orc, Attempts),
    findall(A, member(_-A-_, Attempts), Agents),
    forall(member(A, Agents), assertion(agent_classes:valid_actor(A))),
    sort(Agents, Uniq),
    length(Agents, N),
    length(Uniq, N).

% No candidate method for a situation -> deterministic no_method escalation.
test(orchestrator_escalates_when_no_candidate_method) :-
    ensure_fixture,
    run_orchestrator(task(comet, no_such_situation), adapter(oracle), [], Orc),
    orchestration_status(Orc, escalated(no_method)),
    orchestration_winner(Orc, none),
    orchestration_attempts(Orc, []).

% The orchestration transcript is byte-stable across runs.
test(orchestration_is_deterministic) :-
    ensure_fixture,
    run_orchestrator(task(comet, explain_observation), adapter(oracle), [], O1),
    run_orchestrator(task(comet, explain_observation), adapter(oracle), [], O2),
    orchestration_string(O1, S1),
    orchestration_string(O2, S2),
    assertion(S1 == S2).

% Orchestration asserts NOTHING into the live ontology (all sub-runs are pure).
test(orchestration_asserts_nothing) :-
    warm_corpus,
    discovery_snapshot(Before),
    ensure_fixture,
    run_orchestrator(task(comet, explain_observation), adapter(oracle), [], _),
    run_orchestrator(task(moon, explain_observation), adapter(oracle), [], _),
    discovery_snapshot(After),
    assertion(Before == After).

% FE-3: the orchestrator can SELECT and solve a discovery via a COMPOSITE method.
% The composite analogy_then_elimination expands bridge-free, so its sub-run
% solves with no oracle — a discovery CONSTRUCTED from composed methods.
test(orchestrator_solves_via_composite_method) :-
    ensure_fixture,
    run_orchestrator(task(cometZ, explain_and_confirm), adapter(oracle), [], Orc),
    orchestration_status(Orc, Status),
    assertion(Status == solved(analogy_then_elimination)),
    orchestration_winner(Orc, winner(WM, WA)),
    assertion(WM == analogy_then_elimination),
    assertion(agent_classes:valid_actor(WA)).

:- end_tests(discovery_driver_orchestration).

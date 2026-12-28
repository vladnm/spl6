% outcome_capture.pl — Phase XIV / P14-B: OPT-IN live capture of outcome analyses
%
% docs/sempl_next_steps.md, Phase XIV, P14-B. Asks the pinned live model, once per
% distinct (verb, object) pair of the accounting suite (accounting-1 + accounting-2),
% what else that well-specified action can result in. It is never run by any test
% suite; tests REPLAY what it records.
%
%   Dry run (no network; prints counts and one sample prompt):
%     swipl -q -g "consult('scripts/outcome_capture'),outcome_capture:dry_run,halt"
%   Capture (needs ANTHROPIC_API_KEY in the environment; resumable — pairs already in
%   the manifest are skipped):
%     swipl -q -g "consult('scripts/outcome_capture'),run_outcome_capture,halt"
%
% GENERATOR (pinned): llm_adapter:anthropic_messages/2 — Anthropic Messages API,
% model llm_adapter:anthropic_model/1 (claude-sonnet-5, the Phase IV model), one user
% message, no system prompt, no tools, provider-default sampling. Prompt =
% outcome_symmetry:outcome_prompt/2, unchanged from Phase XIII.
%
% REPRESENTATIVE ACTION. One call per key(Pattern, Object) — the key the outcome
% oracle is indexed by. The action sent is the FIRST well-specified occurrence of
% that pair (domains in sorted order, steps in process order); its actor, tool and
% counterpart are recorded in the manifest so the context of every answer is known.
%
% OUTPUT (tests/fixtures/outcome_symmetry/live_accounting/)
%   raw/<pattern>__<object>.txt  — the verbatim reply
%   outcomes.pl                  — outcome_oracle_response(Key, Outcomes) for every
%                                  reply that PARSES (validation happens at replay,
%                                  so the rejection rate stays measurable)
%   manifest.pl                  — one capture/9 term per call:
%     capture(Key, Domain, Action, model(Returned), stop_reason(R),
%             usage(InputTokens, OutputTokens), parse(ok | unparseable | error(E)),
%             outcomes(N), captured(Timestamp))
%
% SECRETS: the key is read by llm_adapter at call time and sent only as the
% x-api-key header; it is never written to any output.

:- module(outcome_capture, [run_outcome_capture/0, run_outcome_capture/1, dry_run/0, capture_keys/1,
                            run_match_capture/0, run_refinement_capture/0,
                            run_kind_capture/0, kind_dry_run/0,
                            run_refinement_capture/1, run_kind_capture/1,
                            match_candidates/4]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_library_registry), [process_module/2, process_actions/2]).
:- use_module(sempl(outcome_symmetry), [well_specified_action/1, outcome_request/2,
                                          outcome_request_key/2, registry_outcomes/2,
                                          analyse_action_outcomes/3, match_observed_state/5,
                                          refine_action_outcomes/3, clear_outcome_oracle/0,
                                          classify_conditions/3,
                                          load_outcome_oracle_fixture/1]).
:- use_module(sempl(llm_adapter), [anthropic_messages/2, anthropic_model/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(filesex), [make_directory_path/1]).

:- dynamic out_root/1.
:- ( prolog_load_context(directory, D)
   -> retractall(out_root(_)),
      atomic_list_concat([D, '/../tests/fixtures/outcome_symmetry/live_accounting'], R),
      assertz(out_root(R))
   ;  true ).

out_file(Name, File) :- out_root(R), atomic_list_concat([R, '/', Name], File).

%! accounting_domain(?Domain) is nondet.
accounting_domain(D) :-
    process_module(D, M),
    module_property(M, file(F)),
    sub_atom(F, _, _, _, '/accounting-').

%! capture_keys(-Pairs) is det.
%  Pairs = [Key-(Domain-Action), ...], one per distinct key(Pattern, Object), sorted
%  by key, each with its first well-specified occurrence.
capture_keys(Pairs) :-
    findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds),
    findall(key(P, O)-(D-A),
            ( member(D, Ds), once(process_actions(D, Acts)),
              member(A, Acts), A = action(_, P, _, _, O, _, _),
              well_specified_action(A) ),
            All),
    first_per_key(All, Pairs0),
    keysort(Pairs0, Pairs).

first_per_key(All, Firsts) :- first_per_key(All, [], Firsts).
first_per_key([], _, []).
first_per_key([K-V | Rest], Seen, Out) :-
    (   memberchk(K, Seen)
    ->  Out = Out1
    ;   Out = [K-V | Out1]
    ),
    first_per_key(Rest, [K | Seen], Out1).

prompt_for(Action, Prompt) :-
    outcome_request(Action, Request),
    outcome_symmetry:outcome_prompt(Request, Prompt).

%! dry_run is det.
dry_run :-
    capture_keys(Pairs),
    length(Pairs, N),
    findall(D, member(_-(D-_), Pairs), Ds0), sort(Ds0, Ds), length(Ds, ND),
    done_keys(Done), length(Done, NDone),
    anthropic_model(Model),
    format("Outcome capture (dry run): ~w keys from ~w accounting domains; ~w already captured.~n",
           [N, ND, NDone]),
    format("Model: ~w~n~n", [Model]),
    Pairs = [K-(D1-A1) | _],
    prompt_for(A1, Prompt),
    format("Sample — ~q from ~w:~n~w~n", [K, D1, Prompt]).

%! run_outcome_capture is det.
%! run_outcome_capture(+Run) is det.
%  Run a (the original, 2026-10-07: outcomes.pl / manifest.pl / raw/) or a repeat
%  run b, c, ... (outcomes_<run>.pl / manifest_<run>.pl / raw_<run>/) — same prompt,
%  same pinned model. Repeats exist because single-run outcome labels are unstable
%  (Phase XIV Finding 11); P14-C/D confirms an outcome only when runs agree.
run_outcome_capture :- run_outcome_capture(a).
run_outcome_capture(Run) :-
    out_root(Root),
    run_names(Run, RawName, _, _),
    atomic_list_concat([Root, '/', RawName], RawDir),
    make_directory_path(RawDir),
    capture_keys(Pairs),
    done_keys(Run, Done),
    exclude(key_done(Done), Pairs, Todo),
    length(Pairs, N), length(Todo, NT),
    format("Outcome capture (run ~w): ~w keys, ~w to do.~n", [Run, N, NT]),
    foldl(capture_one(Run), Todo, 1, _),
    format("Done.~n").

run_names(a, raw, 'outcomes.pl', 'manifest.pl') :- !.
run_names(R, Raw, O, M) :-
    atomic_list_concat([raw_, R], Raw),
    atomic_list_concat([outcomes_, R, '.pl'], O),
    atomic_list_concat([manifest_, R, '.pl'], M).

key_done(Done, K-_) :- memberchk(K, Done).

capture_one(Run, Key-(Domain-Action), I, I1) :-
    I1 is I + 1,
    run_names(Run, RawName, OutName, ManName),
    prompt_for(Action, Prompt),
    anthropic_messages(Prompt, Result),
    (   Result = ok(Text, Model, Stop, In, Out)
    ->  write_raw(RawName, Key, Text),
        (   outcome_symmetry:reply_outcomes_term(Text, outcomes(L))
        ->  Parse = ok, length(L, NO),
            append_term(OutName, outcome_oracle_response(Key, L))
        ;   Parse = unparseable, NO = 0
        ),
        timestamp(T),
        append_term(ManName,
                    capture(Key, Domain, Action, model(Model), stop_reason(Stop),
                            usage(In, Out), parse(Parse), outcomes(NO), captured(T))),
        format("  [~w] ~q ~w (~w outcomes)~n", [I, Key, Parse, NO])
    ;   Result = error(E),
        format("  [~w] ~q ERROR ~q — not recorded, rerun to retry~n", [I, Key, E])
    ).

write_raw(RawName, key(P, O), Text) :-
    out_root(R),
    atomic_list_concat([R, '/', RawName, '/', P, '__', O, '.txt'], F),
    setup_call_cleanup(open(F, write, S), write(S, Text), close(S)).

append_term(Name, Term) :-
    out_file(Name, F),
    once(setup_call_cleanup(open(F, append, S), format(S, '~q.~n', [Term]), close(S))).

done_keys(Keys) :- done_keys(a, Keys).
done_keys(Run, Keys) :-
    run_names(Run, _, _, ManName),
    out_file(ManName, F),
    (   exists_file(F)
    ->  setup_call_cleanup(open(F, read, S), read_keys(S, Keys), close(S))
    ;   Keys = []
    ).

read_keys(S, Keys) :-
    read_term(S, T, []),
    (   T == end_of_file -> Keys = []
    ;   ( T = capture(K, _, _, _, _, _, _, _, _) -> Keys = [K | R] ; Keys = R ),
        read_keys(S, R)
    ).

timestamp(T) :- get_time(Now), format_time(atom(T), '%FT%T%z', Now).

% ===========================================================================
% P14-B2 — live capture of the constrained match choices and refinement links
% ===========================================================================
%
%   swipl -q -g "consult('scripts/outcome_capture'),run_match_capture,halt"
%   swipl -q -g "consult('scripts/outcome_capture'),run_refinement_capture,halt"
%
% Both load the recorded outcome analyses first and run with prefer_oracle(true),
% so the model is asked ONLY the new question (a match choice, or a refinement
% list); recorded outcome answers are never re-asked. Answers are appended to
% live_accounting/matches.pl and live_accounting/refinements.pl (idempotent per
% key; resumable).

live_adapter(RecordName, adapter(live, [generator(outcome_symmetry:outcome_llm_generator),
                                        prefer_oracle(true), record(F)])) :-
    out_file(RecordName, F).

load_recorded_outcomes :- load_recorded_outcomes(v1).

%  Versioned recordings. v1 = the 7-kind / pre-`duplicated` registry (2026-10-07/08);
%  v2 = after the S-6 revision (2026-10-11). A v2 capture loads ONLY the shared
%  outcome and match answers plus the v2 files, so prefer_oracle(true) can never
%  reuse a v1 answer that was given against the old registry.
version_files(v1, ['refinements.pl', 'kinds.pl']).
version_files(v2, ['refinements_v2.pl', 'kinds_v2.pl']).
%  v3 = after the second S-6 revision (`unauthorized`, `late`; 2026-11-07): the
%  measured-effect re-run, same model and prompts, against the revised registry.
version_files(v3, ['refinements_v3.pl', 'kinds_v3.pl']).

load_recorded_outcomes(Version) :-
    clear_outcome_oracle,
    out_file('outcomes.pl', F), load_outcome_oracle_fixture(F),
    version_files(Version, VFs),
    forall(member(N, ['matches.pl' | VFs]),
           ( out_file(N, G), ( exists_file(G) -> load_outcome_oracle_fixture(G) ; true ) )).

benchmark_file(F) :-
    out_root(R),
    atomic_list_concat([R, '/../matching_benchmark.pl'], F).

%! match_candidates(+Domain, +StepId, -Action, -Candidates) is det.
%  Registry outcomes plus the recorded (validated) live outcomes of the step's action.
match_candidates(Domain, StepId, Action, Candidates) :-
    once(process_actions(Domain, Acts)),
    memberchk(action(StepId, P, A, T, O, Aux, R), Acts),
    Action = action(StepId, P, A, T, O, Aux, R),
    registry_outcomes(Action, ROs),
    (   analyse_action_outcomes(Action, adapter(oracle), ingested(LOs)) -> true ; LOs = [] ),
    append(ROs, LOs, Candidates).

run_match_capture :-
    load_recorded_outcomes,
    benchmark_file(BF),
    setup_call_cleanup(open(BF, read, S), read_cases(S, Cases), close(S)),
    live_adapter('matches.pl', Adapter),
    forall(member(match_case(Id, D, Step, Obs, _), Cases),
           ( match_candidates(D, Step, Action, Cs),
             match_observed_state(Action, Obs, Cs, Adapter, Res),
             format("  ~w ~w -> ~q~n", [Id, Obs, Res]) )).

read_cases(S, Cs) :-
    read_term(S, T, []),
    ( T == end_of_file -> Cs = [] ; Cs = [T | R], read_cases(S, R) ).

run_refinement_capture :- run_refinement_capture(v1).
run_refinement_capture(Version) :-
    load_recorded_outcomes(Version),
    capture_keys(Pairs),
    version_files(Version, [RF, _]),
    live_adapter(RF, Adapter),
    length(Pairs, N),
    format("Refinement capture: ~w keys.~n", [N]),
    foldl(refine_one(Adapter), Pairs, 1, _),
    format("Done.~n").

refine_one(Adapter, Key-(_-Action), I, I1) :-
    I1 is I + 1,
    refine_action_outcomes(Action, Adapter, V),
    (   V = ingested(Ps) -> length(Ps, K), format("  [~w] ~q ingested ~w links~n", [I, Key, K])
    ;   format("  [~w] ~q ~q~n", [I, Key, V])
    ).

% ===========================================================================
% Phase XVIII / S-1 — live typing of conditions with the L3 condition kinds
% ===========================================================================
%
%   swipl -q -g "consult('scripts/outcome_capture'),kind_dry_run,halt"
%   swipl -q -g "consult('scripts/outcome_capture'),run_kind_capture,halt"
%
% One call per key: the key's distinct validated conditions, typed with one kind
% each (or unclassified). Recorded to live_accounting/kinds.pl; resumable.

kind_dry_run :-
    load_recorded_outcomes,
    capture_keys(Pairs),
    Pairs = [_-(_-A) | _],
    outcome_symmetry:analyse_action_outcomes(A, adapter(oracle), ingested(LOs)),
    findall(C, member(outcome(_, C, _, _), LOs), Cs0), sort(Cs0, Conds),
    findall(K-D, condition_kinds:condition_kind(K, D), KDs),
    outcome_matching:kinds_prompt(kinds_request(A, conditions(Conds), kinds(KDs)), P),
    length(Pairs, N),
    format("Kind capture (dry run): ~w keys.~nSample prompt:~n~w~n", [N, P]).

run_kind_capture :- run_kind_capture(v1).
run_kind_capture(Version) :-
    load_recorded_outcomes(Version),
    capture_keys(Pairs),
    version_files(Version, [_, KF]),
    live_adapter(KF, Adapter),
    length(Pairs, N),
    format("Kind capture: ~w keys.~n", [N]),
    foldl(kind_one(Adapter), Pairs, 1, _),
    format("Done.~n").

kind_one(Adapter, Key-(_-Action), I, I1) :-
    I1 is I + 1,
    classify_conditions(Action, Adapter, V),
    (   V = ingested(Ps) -> length(Ps, K), format("  [~w] ~q ingested ~w kinds~n", [I, Key, K])
    ;   format("  [~w] ~q ~q~n", [I, Key, V])
    ).

% llm_adapter.pl — Discovery Driver LLM adapter (typed interface + deterministic oracle)
%
% Discovery Phase II — DD0/DD5. The driver talks to the model ONLY through this
% typed interface, never directly to a network or a raw API. DD0 ships a
% deterministic ORACLE backend so the whole loop is testable offline and
% byte-stable. DD5 adds an opt-in LIVE adapter behind the SAME llm_query/3
% interface plus RECORD/REPLAY: a live call can be recorded as an oracle fixture
% term, and a recorded transcript can be replayed to reproduce the run
% byte-for-byte offline.
%
% INTERFACE
%   llm_query(+Adapter, +Request, -Response)
%     Adapter = adapter(oracle)          — DD0 deterministic backend (this file).
%               adapter(replay, File)    — DD5 replay: answer from a recorded
%                                          transcript file (seeds the oracle store).
%               adapter(live, Options)   — DD5 opt-in live backend. Options:
%                   generator(Goal)  a hook called as call(Goal, Request, Response)
%                                    that performs the ACTUAL model call. ALL
%                                    network + secret handling lives in the hook,
%                                    OUTSIDE this deterministic core and outside
%                                    the model context. Missing/failing hook =>
%                                    llm_query fails (driver escalates no_response).
%                   record(File)     optional; append the answer as an oracle
%                                    fixture term so the call replays deterministically.
%     Request / Response are the discovery_request typed terms.
%   llm_query/3 FAILS (never throws) when a backend cannot answer.
%
% SECRETS
%   No credential is ever stored in this module, passed through the model, or
%   written to a transcript. The live generator hooks (copilot_generator/2,
%   local_generator/2) read their endpoint (+ token) from the ENVIRONMENT and are
%   opt-in: with no
%   environment configured it fails cleanly, so offline runs never touch it.
%   llm_query/3 FAILS (does not error) when the backend has no answer — the
%   driver treats failure as "no response" and escalates to the human.
%
% ORACLE STORE
%   Canned answers are dynamic facts oracle_response(Key, Chain), keyed by
%   discovery_request:request_key/2 = key(Subject, Method, Object). They are
%   populated either programmatically (register_oracle_response/2) or from a
%   fixture file of bare oracle_response/2 terms (load_oracle_fixture/1).
%
% SECURITY
%   The oracle never executes the loaded terms; it only unifies a stored Chain
%   into a response. All validation of that Chain happens downstream in
%   discovery_request:validate_chain/2 before anything is adopted.

:- module(llm_adapter, [
    llm_query/3,                 % +Adapter, +Request, -Response
    default_adapter/1,           % -Adapter
    register_oracle_response/2,  % +Key, +Chain
    register_oracle_response/3,  % +Key, +Chain, +Deltas
    load_oracle_fixture/1,       % +File
    clear_oracle/0,
    oracle_response/2,           % ?Key, ?Chain          (inspection)
    oracle_response/3,           % ?Key, ?Chain, ?Deltas  (inspection)
    copilot_generator/2,         % +Request, -Response   (DD5 live hook skeleton)
    local_generator/2,           % +Request, -Response   (local open-weight model hook)
    llm_text_completion/2,       % +Prompt, -Text        (raw live completion, ENV secrets)
    anthropic_messages/2,        % +Prompt, -Result      (Anthropic Messages API, pinned model)
    anthropic_messages/3,        % +Prompt, +Options, -Result  (model(M), max_tokens(N))
    anthropic_model/1,           % -Model                (the pinned model id)
    local_messages/2,            % +Prompt, -Result      (local OpenAI-style endpoint, pinned model)
    local_messages/3,            % +Prompt, +Options, -Result
    local_model/1                % -Model                (the pinned local model label)
]).
:- use_module('../sempl_paths').

:- use_module(sempl(discovery_request), [request_key/2, make_response/2, make_response/3]).
:- use_module(library(lists)).
:- use_module(library(http/http_open)).
:- use_module(library(json)).
:- use_module(library(readutil)).
:- use_module(library(time), [call_with_time_limit/2]).

:- dynamic oracle_response/2.
:- dynamic oracle_response/3.
:- dynamic replay_loaded/1.

%! default_adapter(-Adapter) is det.
%  The DD0 deterministic backend.
default_adapter(adapter(oracle)).

% ===========================================================================
% Typed interface
% ===========================================================================

%! llm_query(+Adapter, +Request, -Response) is semidet.
%  Dispatch a request to a backend. Succeeds with a typed Response, or fails when
%  the backend has no canned answer for the request key.
llm_query(adapter(oracle), Request, Response) :-
    request_key(Request, Key),
    oracle_lookup(Key, Response),
    !.

% DD5 replay: answer from a recorded transcript (seeds the oracle store once).
llm_query(adapter(replay, File), Request, Response) :-
    ensure_replay_loaded(File),
    request_key(Request, Key),
    oracle_lookup(Key, Response),
    !.

% DD5 live: delegate to the opt-in generator hook, then optionally record.
llm_query(adapter(live, Options), Request, Response) :-
    request_key(Request, Key),
    live_response(Options, Request, Response),
    once(maybe_record(Options, Key, Response)),
    !.

%! oracle_lookup(+Key, -Response) is semidet.
%  Prefer a delta-carrying answer (oracle_response/3) over a chain-only one
%  (oracle_response/2); both are canned data, never executed.
oracle_lookup(Key, Response) :-
    oracle_response(Key, Chain, Deltas),
    !,
    make_response(Chain, Deltas, Response).
oracle_lookup(Key, Response) :-
    oracle_response(Key, Chain),
    make_response(Chain, Response).

% ===========================================================================
% Oracle store management
% ===========================================================================

%! register_oracle_response(+Key, +Chain) is det.
%  Register (or replace) the canned chain for a request key.
register_oracle_response(Key, Chain) :-
    retractall(oracle_response(Key, _)),
    assertz(oracle_response(Key, Chain)).

%! register_oracle_response(+Key, +Chain, +Deltas) is det.
%  Register (or replace) a delta-carrying canned answer for a request key.
register_oracle_response(Key, Chain, Deltas) :-
    retractall(oracle_response(Key, _, _)),
    assertz(oracle_response(Key, Chain, Deltas)).

%! clear_oracle is det.
clear_oracle :-
    retractall(oracle_response(_, _)),
    retractall(oracle_response(_, _, _)),
    retractall(replay_loaded(_)).

%! load_oracle_fixture(+File) is det.
%  Load bare oracle_response(Key, Chain). terms from a fixture file WITHOUT
%  consulting it as code (read_term only — the terms are data, never executed).
load_oracle_fixture(File) :-
    setup_call_cleanup(
        open(File, read, In),
        read_oracle_terms(In),
        close(In)).

read_oracle_terms(In) :-
    read_term(In, Term, []),
    (   Term == end_of_file
    ->  true
    ;   ( Term = oracle_response(Key, Chain, Deltas)
        ->  register_oracle_response(Key, Chain, Deltas)
        ;   Term = oracle_response(Key, Chain)
        ->  register_oracle_response(Key, Chain)
        ;   true                       % ignore non-oracle_response terms safely
        ),
        read_oracle_terms(In)
    ).

% ===========================================================================
% DD5 — replay (seed oracle from a recorded transcript)
% ===========================================================================

%! ensure_replay_loaded(+File) is det.
%  Load a recorded transcript into the oracle store once per session.
ensure_replay_loaded(File) :-
    ( replay_loaded(File)
    -> true
    ;  load_oracle_fixture(File),
       assertz(replay_loaded(File)) ).

% ===========================================================================
% DD5 — live adapter (opt-in; network + secrets live in the generator hook)
% ===========================================================================

%! live_response(+Options, +Request, -Response) is semidet.
%  Call the injected generator hook and accept only a well-formed typed response.
%  Any missing/failing/malformed hook result FAILS (never throws) so the driver
%  escalates gracefully as no_response.
live_response(Options, Request, Response) :-
    memberchk(generator(Gen), Options),
    catch(once(call(Gen, Request, Raw)), _, fail),
    valid_live_response(Raw, Response).

valid_live_response(discovery_response(chain(C)),
                    discovery_response(chain(C))) :-
    is_list(C).
valid_live_response(discovery_response(chain(C), deltas(D)),
                    discovery_response(chain(C), deltas(D))) :-
    is_list(C), is_list(D).

% ===========================================================================
% DD5 — record (append the answer as a replayable oracle fixture term)
% ===========================================================================

%! maybe_record(+Options, +Key, +Response) is det.
maybe_record(Options, Key, Response) :-
    ( memberchk(record(File), Options)
    -> record_response(File, Key, Response)
    ;  true ).

%  Mirror the response arity so a reloaded fixture reproduces the SAME response
%  term byte-for-byte (chain-only -> /2; delta-carrying -> /3).
record_response(File, Key, discovery_response(chain(Chain))) :- !,
    append_oracle_fixture_term(File, oracle_response(Key, Chain)).
record_response(File, Key, discovery_response(chain(Chain), deltas(Deltas))) :- !,
    append_oracle_fixture_term(File, oracle_response(Key, Chain, Deltas)).

%! append_oracle_fixture_term(+File, +Term) is det.
%  Idempotent append (one fixture per request key). Writes ground terms with
%  format('~q.~n') so the transcript is byte-stable and re-loadable via read_term.
append_oracle_fixture_term(File, Term) :-
    Term =.. [oracle_response, Key | _],
    ( recorded_key(File, Key)
    -> true
    ;  setup_call_cleanup(
           open(File, append, S),
           format(S, '~q.~n', [Term]),
           close(S)) ).

recorded_key(File, Key) :-
    exists_file(File),
    setup_call_cleanup(
        open(File, read, S),
        read_recorded_keys(S, Keys),
        close(S)),
    memberchk(Key, Keys).

read_recorded_keys(S, Keys) :-
    read_term(S, T, []),
    (   T == end_of_file
    ->  Keys = []
    ;   ( T = oracle_response(K, _, _) -> Keys = [K|Rest]
        ; T = oracle_response(K, _)    -> Keys = [K|Rest]
        ; Keys = Rest ),
        read_recorded_keys(S, Rest)
    ).

% ===========================================================================
% DD5 — live Copilot generator (opt-in reference hook; secrets from ENV)
% ===========================================================================

%! copilot_generator(+Request, -Response) is semidet.
%  Reference live hook. Reads endpoint + token from the ENVIRONMENT (never from
%  code, logs, or the model), POSTs the request, and parses the reply into a typed
%  discovery_response. OPT-IN: with SEMPL_LLM_ENDPOINT / SEMPL_LLM_TOKEN unset it
%  fails cleanly, so offline test/CI runs never reach the network. The returned
%  chain is still boundary-validated downstream (discovery_request:ingest_response/2)
%  before anything is adopted. Adjust request/response shaping to your provider.
copilot_generator(Request, Response) :-
    request_prompt(Request, Prompt),
    copilot_endpoint_completion(Prompt, ReplyText),
    reply_to_response(ReplyText, Response).

%! copilot_endpoint_completion(+Prompt, -Text) is semidet.
%  The Copilot hook's OWN backend: SEMPL_LLM_ENDPOINT + SEMPL_LLM_TOKEN only. It
%  never falls back to another provider, so the hook stays offline-safe whenever
%  its endpoint is unset (tests/test_discovery_driver.pl
%  copilot_generator_is_offline_safe), even when ANTHROPIC_API_KEY is set.
copilot_endpoint_completion(Prompt, Text) :-
    getenv('SEMPL_LLM_ENDPOINT', Endpoint),
    getenv('SEMPL_LLM_TOKEN', Token),
    catch(copilot_http_reply(Endpoint, Token, Prompt, Text), _, fail).

%! llm_text_completion(+Prompt, -Text) is semidet.
%  The raw live completion shared by every live hook (discovery chains here,
%  outcome analysis in outcome_symmetry.pl). Backend, chosen from the ENVIRONMENT:
%    1. SEMPL_LLM_BACKEND=local                   -> local_messages/2 (explicit opt-in);
%    2. SEMPL_LLM_ENDPOINT + SEMPL_LLM_TOKEN set  -> the generic endpoint above;
%    3. otherwise ANTHROPIC_API_KEY set           -> anthropic_messages/2.
%  Nothing set, or the call fails => fails cleanly, never throws.
llm_text_completion(Prompt, Text) :-
    getenv('SEMPL_LLM_BACKEND', local),
    !,
    local_messages(Prompt, ok(Text, _Model, _Stop, _In, _Out)).
llm_text_completion(Prompt, Text) :-
    getenv('SEMPL_LLM_ENDPOINT', _),
    getenv('SEMPL_LLM_TOKEN', _),
    !,
    copilot_endpoint_completion(Prompt, Text).
llm_text_completion(Prompt, Text) :-
    anthropic_messages(Prompt, ok(Text, _Model, _Stop, _In, _Out)).

% ===========================================================================
% Anthropic Messages API (opt-in; same call shape as tests/lg3_capture.pl)
% ===========================================================================

%  Pinned generator (the Phase IV model, kept for the Phase XIV capture).
anthropic_model('claude-sonnet-5').
anthropic_endpoint('https://api.anthropic.com/v1/messages').
anthropic_api_version('2023-06-01').
anthropic_max_tokens(2000).
anthropic_max_retries(4).
%  A hard wall-clock limit per call. http_open's timeout(300) did not stop two
%  observed hangs (2026-10-13: the P14 repeat-run capture and the P14-E judge both
%  froze for 30+ minutes with no error); exceeding this limit is a retryable failure.
anthropic_wall_limit(180).

%! anthropic_messages(+Prompt, -Result) is det.
%  Result = ok(Text, Model, StopReason, InputTokens, OutputTokens) | error(Why).
%  One user message, no system prompt, no tools, provider-default sampling. Only
%  `text` content blocks are kept, concatenated. The key is read from
%  ANTHROPIC_API_KEY at call time and sent only as the x-api-key header; it is
%  never written anywhere. Retries rate-limit / overload / server errors with a
%  fixed backoff. No key => error(no_api_key), no network access.
anthropic_messages(Prompt, Result) :-
    anthropic_messages(Prompt, [], Result).

%! anthropic_messages(+Prompt, +Options, -Result) is det.
%  As /2 with Options model(M) (default: the pinned anthropic_model/1),
%  max_tokens(N) and wall_limit(Secs) (default anthropic_wall_limit/1). Used where a DIFFERENT model is required on purpose, e.g. the
%  Phase XIV P14-E believability judge; every caller records the model it used.
anthropic_messages(Prompt, Options, Result) :-
    (   getenv('ANTHROPIC_API_KEY', Key), Key \== ''
    ->  anthropic_max_retries(Max),
        anthropic_call(Key, Prompt, Options, 0, Max, Result)
    ;   Result = error(no_api_key)
    ).

anthropic_call(Key, Prompt, Options, Attempt, Max, Result) :-
    ( memberchk(wall_limit(Limit), Options) -> true ; anthropic_wall_limit(Limit) ),
    catch(call_with_time_limit(Limit, anthropic_post(Key, Prompt, Options, Status, Dict)),
          _, (Status = exception, Dict = none)),
    (   Status == 200
    ->  ( anthropic_result(Dict, R) -> Result = R ; Result = error(malformed_reply) )
    ;   anthropic_retryable(Status), Attempt < Max
    ->  Wait is 10 * (Attempt + 1),
        sleep(Wait),
        Attempt1 is Attempt + 1,
        anthropic_call(Key, Prompt, Options, Attempt1, Max, Result)
    ;   ( is_dict(Dict), get_dict(error, Dict, E), get_dict(message, E, Msg)
        ->  Result = error(status(Status, Msg))
        ;   Result = error(status(Status))
        )
    ).

anthropic_retryable(429).
anthropic_retryable(500).
anthropic_retryable(502).
anthropic_retryable(503).
anthropic_retryable(529).
anthropic_retryable(exception).

anthropic_post(Key, Prompt, Options, Status, Dict) :-
    ( memberchk(model(Model), Options) -> true ; anthropic_model(Model) ),
    ( memberchk(max_tokens(MaxTokens), Options) -> true ; anthropic_max_tokens(MaxTokens) ),
    anthropic_endpoint(URL), anthropic_api_version(Version),
    Body = _{model: Model, max_tokens: MaxTokens,
             messages: [_{role: user, content: Prompt}]},
    with_output_to(string(BodyString), json_write_dict(current_output, Body, [])),
    setup_call_cleanup(
        http_open(URL, In,
                  [ method(post),
                    post(string('application/json', BodyString)),
                    request_header('x-api-key'=Key),
                    request_header('anthropic-version'=Version),
                    status_code(Status),
                    timeout(300) ]),
        json_read_dict(In, Dict),
        close(In)).

anthropic_result(Dict, ok(Text, Model, Stop, In, Out)) :-
    get_dict(content, Dict, Blocks),
    findall(T, ( member(B, Blocks), get_dict(type, B, "text"), get_dict(text, B, T) ), Ts),
    atomic_list_concat(Ts, Text),
    get_dict(model, Dict, Model),
    get_dict(stop_reason, Dict, Stop),
    get_dict(usage, Dict, Usage),
    get_dict(input_tokens, Usage, In),
    get_dict(output_tokens, Usage, Out).

% ===========================================================================
% Local open-weight model (opt-in; OpenAI-style /v1/chat/completions)
% ===========================================================================
%
%  A SEPARATE generator from the claude-sonnet-5 baseline: every result carries
%  local_model/1 as its model, so captures from the two never mix. Served by
%  mlx_lm.server on this machine; inference is local, so this path needs no key.

%  Pinned generator: Hugging Face repo @ revision. The served model id must
%  contain this revision, or the call refuses (error(model_mismatch(Id))).
local_model('mlx-community/Qwen3.8-27B-8bit@815b83c0df8ffd1d1b5244cf75fd6ef14fca9ef9').
local_model_revision('815b83c0df8ffd1d1b5244cf75fd6ef14fca9ef9').
local_max_tokens(2000).
local_seed(42).
local_max_retries(1).
%  A dense 27B decodes at ~15 tok/s on the Mac Studio, so a long reply plus
%  prefill can far exceed the 180 s that suits the hosted API.
local_wall_limit(900).

%! local_generator(+Request, -Response) is semidet.
%  Live discovery hook for the local model; same contract as copilot_generator/2.
%  OPT-IN: with SEMPL_LOCAL_ENDPOINT unset it fails cleanly, never touching the
%  network.
local_generator(Request, Response) :-
    request_prompt(Request, Prompt),
    local_messages(Prompt, ok(Text, _Model, _Stop, _In, _Out)),
    strip_code_fence(Text, Bare),
    reply_to_response(Bare, Response).

%! local_messages(+Prompt, -Result) is det.
%  Result = ok(Text, Model, StopReason, InputTokens, OutputTokens) | error(Why),
%  the same shape as anthropic_messages/2. Base URL from SEMPL_LOCAL_ENDPOINT
%  (e.g. http://127.0.0.1:8080); unset => error(no_local_endpoint). Sampling is
%  fixed: temperature 0 and seed local_seed/1. Model thinking is off by default.
local_messages(Prompt, Result) :-
    local_messages(Prompt, [], Result).

%! local_messages(+Prompt, +Options, -Result) is det.
%  Options: max_tokens(N), wall_limit(Secs), seed(S), thinking(true|false).
local_messages(Prompt, Options, Result) :-
    (   getenv('SEMPL_LOCAL_ENDPOINT', Base), Base \== ''
    ->  (   catch(local_served_model(Base, Served), _, fail)
        ->  local_model_revision(Rev),
            (   sub_atom(Served, _, _, _, Rev)
            ->  local_max_retries(Max),
                local_call(Base, Served, Prompt, Options, 0, Max, Result)
            ;   Result = error(model_mismatch(Served))
            )
        ;   Result = error(local_endpoint_unreachable)
        )
    ;   Result = error(no_local_endpoint)
    ).

local_served_model(Base, Id) :-
    atom_concat(Base, '/v1/models', URL),
    setup_call_cleanup(
        http_open(URL, In, [timeout(10)]),
        json_read_dict(In, Dict),
        close(In)),
    get_dict(data, Dict, [M|_]),
    get_dict(id, M, IdS),
    atom_string(Id, IdS).

local_call(Base, Served, Prompt, Options, Attempt, Max, Result) :-
    ( memberchk(wall_limit(Limit), Options) -> true ; local_wall_limit(Limit) ),
    catch(call_with_time_limit(Limit, local_post(Base, Served, Prompt, Options, Status, Dict)),
          _, (Status = exception, Dict = none)),
    (   Status == 200
    ->  ( local_result(Dict, R) -> Result = R ; Result = error(malformed_reply) )
    ;   Status == exception, Attempt < Max
    ->  Attempt1 is Attempt + 1,
        local_call(Base, Served, Prompt, Options, Attempt1, Max, Result)
    ;   Result = error(status(Status))
    ).

local_post(Base, Served, Prompt, Options, Status, Dict) :-
    ( memberchk(max_tokens(MaxTokens), Options) -> true ; local_max_tokens(MaxTokens) ),
    ( memberchk(seed(Seed), Options) -> true ; local_seed(Seed) ),
    ( memberchk(thinking(Think), Options) -> true ; Think = false ),
    ( memberchk(wall_limit(Limit), Options) -> true ; local_wall_limit(Limit) ),
    atom_concat(Base, '/v1/chat/completions', URL),
    Body = _{model: Served, max_tokens: MaxTokens, temperature: 0, seed: Seed,
             chat_template_kwargs: _{enable_thinking: Think},
             messages: [_{role: user, content: Prompt}]},
    with_output_to(string(BodyString), json_write_dict(current_output, Body, [])),
    setup_call_cleanup(
        http_open(URL, In,
                  [ method(post),
                    post(string('application/json', BodyString)),
                    status_code(Status),
                    timeout(Limit) ]),
        json_read_dict(In, Dict),
        close(In)).

%  The model is reported as the pinned label, not the served path, so records
%  stay comparable across machines.
local_result(Dict, ok(Text, Model, Stop, In, Out)) :-
    get_dict(choices, Dict, [C|_]),
    get_dict(message, C, M),
    get_dict(content, M, Text0),
    split_string(Text0, "", " \t\n", [Trimmed]),
    atom_string(Text, Trimmed),
    get_dict(finish_reason, C, Stop),
    get_dict(usage, Dict, Usage),
    get_dict(prompt_tokens, Usage, In),
    get_dict(completion_tokens, Usage, Out),
    local_model(Model).

%! strip_code_fence(+Text, -Bare) is det.
%  Drop a surrounding ```...``` fence (with optional language tag) if present.
strip_code_fence(Text, Bare) :-
    split_string(Text, "\n", "", Lines),
    Lines = [First|Rest],
    sub_string(First, 0, 3, _, "```"),
    append(Body, [Last], Rest),
    sub_string(Last, 0, 3, _, "```"),
    !,
    atomic_list_concat(Body, '\n', Bare).
strip_code_fence(Text, Text).

%! request_prompt(+Request, -Prompt) is det.
request_prompt(Request, Prompt) :-
    format(atom(Prompt),
           'You are a SEMPL discovery generator. Reply with EXACTLY one Prolog \c
term of the form chain([...]) or chain([...], deltas([...])) and nothing \c
else. Request: ~q',
           [Request]).

%! copilot_http_reply(+Endpoint, +Token, +Prompt, -ReplyText) is semidet.
copilot_http_reply(Endpoint, Token, Prompt, ReplyText) :-
    atom_concat('Bearer ', Token, Bearer),
    with_output_to(string(Body),
                   json_write(current_output, json([prompt=Prompt]), [])),
    setup_call_cleanup(
        http_open(Endpoint, Stream,
                  [ method(post),
                    request_header('Authorization'=Bearer),
                    request_header('Content-Type'='application/json'),
                    post(atom(Body)) ]),
        ( read_stream_to_codes(Stream, Codes), string_codes(Raw, Codes) ),
        close(Stream)),
    reply_text_field(Raw, ReplyText).

%! reply_text_field(+Raw, -Text) is det.
%  Extract the model's text from a JSON reply (tolerant of common shapes); fall
%  back to the raw body when it is already the bare term text.
reply_text_field(Raw, Text) :-
    catch(( setup_call_cleanup(open_string(Raw, S),
                               json_read_dict(S, Dict),
                               close(S)),
            reply_content(Dict, Text) ),
          _, fail),
    !.
reply_text_field(Raw, Raw).

reply_content(Dict, Text) :- get_dict(content, Dict, Text), !.
reply_content(Dict, Text) :- get_dict(response, Dict, Text), !.
reply_content(Dict, Text) :-
    get_dict(choices, Dict, [C|_]),
    get_dict(message, C, M),
    get_dict(content, M, Text).

%! reply_to_response(+Text, -Response) is semidet.
%  Parse the model text into a typed response. term_string/2 READS the term (no
%  goal execution); the chain is boundary-validated downstream before adoption.
reply_to_response(Text, Response) :-
    catch(term_string(Term, Text), _, fail),
    chain_term_response(Term, Response).

chain_term_response(chain(Chain), Response) :-
    is_list(Chain), !,
    make_response(Chain, Response).
chain_term_response(chain(Chain, deltas(Deltas)), Response) :-
    is_list(Chain), is_list(Deltas), !,
    make_response(Chain, Deltas, Response).

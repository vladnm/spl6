% lg3_capture.pl — Phase IV / LG-3: OPT-IN live capture of generator replies
%
% docs/sempl_next_steps.md, Phase IV, "LG-3 claim-spec" (pre-registered). This is
% the ONLY file in the repository that talks to a live model, and it is never run by
% any test suite. It records verbatim replies that tests/live_generator_eval.pl then
% REPLAYS offline; every reported number is replay-derived.
%
%   Dry run (no network; prints cell counts and one sample prompt):
%     swipl -q -g "consult('tests/lg3_capture'),lg3_capture:dry_run(vb),halt"
%   Capture (needs ANTHROPIC_API_KEY in the environment; resumable — cells that
%   already have a reply file are skipped):
%     swipl -q -g "consult('tests/lg3_capture'),run_lg3_capture(va),halt"
%     swipl -q -g "consult('tests/lg3_capture'),run_lg3_capture(vb),halt"
%
% GENERATOR (pre-registered): Anthropic Messages API, model claude-sonnet-5,
% provider-default sampling (no temperature), no tools, no system prompt, one
% independent call per cell, max_tokens 16000. Prompt = live_generator_eval:
% lg3_prompt/2. Only `text` content blocks are kept, concatenated, written verbatim.
%
% SECRETS: the key is read from ANTHROPIC_API_KEY at call time and sent only as the
% x-api-key header. It is never written to a reply, the manifest, or any message.
%
% OUTPUT
%   tests/fixtures/driver/live_lg3/<part>/<subject>_<mode>_<seed>.txt — verbatim reply
%   tests/fixtures/driver/live_lg3/manifest.pl — one capture/8 term per recorded call:
%     capture(Part, Subject, Mode, Seed, model(Returned), stop_reason(R),
%             usage(InputTokens, OutputTokens), captured(Timestamp)).

:- module(lg3_capture, [run_lg3_capture/1, dry_run/1]).
:- use_module('../src/sempl_paths').

:- use_module(library(http/http_open)).
:- use_module(library(http/json)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(live_generator_eval,
              [lg3_prompt/2, va3_problems/1, degrade_request/2, lg3_dir/2]).
:- use_module(sempl(heldout_dropout), [heldout_cases/1, heldout_problem/2]).
:- use_module(sempl(discovery_driver), [discovery_request_for/2]).

model('claude-sonnet-5').
max_tokens(16000).
endpoint('https://api.anthropic.com/v1/messages').
api_version('2023-06-01').
max_retries(5).

% ---------------------------------------------------------------------------
% Cells (pre-registered sizes: V-a' 6 problems x 2 arms x 10; V-b 29 cases x 3)
% ---------------------------------------------------------------------------

%! cell(+Part, -Cell) is nondet.  Cell = cell(Subject, Mode, Seed, Request).
cell(va, cell(Subject, Mode, Seed, Request)) :-
    va3_problems(Problems),
    member(Problem, Problems),
    Problem = problem(Subject, _, _),
    discovery_request_for(Problem, Full),
    member(Mode, [full, degraded]),
    ( Mode == full -> Request = Full ; degrade_request(Full, Request) ),
    between(0, 9, Seed).
cell(vb, cell(Case, full, Seed, Request)) :-
    heldout_cases(Cases),
    member(Case, Cases),
    heldout_problem(Case, Problem),
    discovery_request_for(Problem, Request),
    between(0, 2, Seed).

reply_file(Part, Subject, Mode, Seed, File) :-
    lg3_dir(Part, Dir),
    format(atom(File), '~w/~w_~w_~w.txt', [Dir, Subject, Mode, Seed]).

manifest_file(File) :-
    lg3_dir(va, VaDir),
    file_directory_name(VaDir, Root),
    atomic_list_concat([Root, '/manifest.pl'], File).

% ---------------------------------------------------------------------------
% Dry run (offline)
% ---------------------------------------------------------------------------

%! dry_run(+Part) is det.
dry_run(Part) :-
    findall(C, cell(Part, C), Cells),
    length(Cells, N),
    include(pending(Part), Cells, Pending),
    length(Pending, NP),
    format("~w: ~w cells, ~w pending~n", [Part, N, NP]),
    (   Cells = [cell(S, M, Seed, Req) | _]
    ->  lg3_prompt(Req, Prompt),
        atom_length(Prompt, L),
        format("sample prompt (~w ~w ~w, ~w chars):~n~w~n", [S, M, Seed, L, Prompt])
    ;   true ).

pending(Part, cell(S, M, Seed, _)) :-
    reply_file(Part, S, M, Seed, File),
    \+ exists_file(File).

% ---------------------------------------------------------------------------
% Capture
% ---------------------------------------------------------------------------

%! run_lg3_capture(+Part) is det.  Part = va | vb.
run_lg3_capture(Part) :-
    (   api_key(_)
    ->  true
    ;   format(user_error, "ANTHROPIC_API_KEY is not set; nothing captured.~n", []),
        fail
    ),
    lg3_dir(Part, Dir),
    make_directory_path(Dir),
    findall(C, cell(Part, C), Cells),
    include(pending(Part), Cells, Pending),
    length(Pending, NP),
    format("~w: ~w pending cells~n", [Part, NP]),
    catch(forall(nth1(I, Pending, Cell), capture_cell(Part, I, NP, Cell)),
          lg3_abort(Why),
          ( format(user_error, "aborted: ~w (no further calls made)~n", [Why]),
            fail )).

capture_cell(Part, I, N, cell(Subject, Mode, Seed, Request)) :-
    lg3_prompt(Request, Prompt),
    (   call_api(Prompt, Result)
    ->  true
    ;   Result = error(no_result)
    ),
    (   Result = ok(Text, Model, StopReason, In, Out)
    ->  reply_file(Part, Subject, Mode, Seed, File),
        setup_call_cleanup(open(File, write, S, [encoding(utf8)]),
                           write(S, Text),
                           close(S)),
        timestamp(T),
        append_manifest(capture(Part, Subject, Mode, Seed, model(Model),
                                stop_reason(StopReason), usage(In, Out),
                                captured(T))),
        format("[~w/~w] ~w ~w ~w: ~w (~w out tokens)~n",
               [I, N, Subject, Mode, Seed, StopReason, Out])
    ;   format(user_error, "[~w/~w] ~w ~w ~w: not recorded (~q)~n",
               [I, N, Subject, Mode, Seed, Result]),
        ( fatal(Result) -> throw(lg3_abort(Result)) ; true )
    ).

%  Authentication / permission / billing errors will not resolve by retrying the
%  next cell: abort the whole capture at the first one.
fatal(error(status(Status, _))) :- memberchk(Status, [400, 401, 403, 404]).

append_manifest(Term) :-
    manifest_file(File),
    setup_call_cleanup(open(File, append, S, [encoding(utf8)]),
                       format(S, '~q.~n', [Term]),
                       close(S)).

timestamp(T) :-
    get_time(Now),
    format_time(atom(T), '%FT%T%z', Now).

api_key(Key) :-
    getenv('ANTHROPIC_API_KEY', Key),
    Key \== ''.

%! call_api(+Prompt, -Result) is det.
%  Result = ok(Text, Model, StopReason, InputTokens, OutputTokens) | error(Why).
%  Retries rate-limit / overload / server errors with a fixed backoff.
call_api(Prompt, Result) :-
    max_retries(Max),
    call_api(Prompt, 0, Max, Result).

call_api(Prompt, Attempt, Max, Result) :-
    catch(post_messages(Prompt, Status, Dict), E, (Status = exception, Dict = E)),
    (   Status == 200
    ->  response_result(Dict, Result)
    ;   retryable(Status), Attempt < Max
    ->  Wait is 20 * (Attempt + 1),
        format(user_error, "  status ~w, retrying in ~ws~n", [Status, Wait]),
        sleep(Wait),
        Attempt1 is Attempt + 1,
        call_api(Prompt, Attempt1, Max, Result)
    ;   Status == exception
    ->  Result = error(exception)
    ;   error_type(Dict, Type),
        Result = error(status(Status, Type))
    ).

retryable(429).
retryable(500).
retryable(502).
retryable(503).
retryable(529).
retryable(exception).

post_messages(Prompt, Status, Dict) :-
    api_key(Key),
    model(Model), max_tokens(MaxTokens), endpoint(URL), api_version(Version),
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
                    timeout(900) ]),
        json_read_dict(In, Dict),
        close(In)).

response_result(Dict, ok(Text, Model, StopReason, In, Out)) :-
    get_dict(content, Dict, Blocks),
    findall(T, ( member(B, Blocks), get_dict(type, B, "text"), get_dict(text, B, T) ), Ts),
    atomic_list_concat(Ts, Text),
    get_dict(model, Dict, Model),
    get_dict(stop_reason, Dict, StopReason),
    get_dict(usage, Dict, Usage),
    get_dict(input_tokens, Usage, In),
    get_dict(output_tokens, Usage, Out).

error_type(Dict, Type-Message) :-
    is_dict(Dict),
    get_dict(error, Dict, E),
    get_dict(type, E, Type),
    ( get_dict(message, E, Message) -> true ; Message = "" ), !.
error_type(_, unknown).

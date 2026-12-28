% api.pl — the semantic contract: a versioned request/response interface to SEMPL
%
% The first productization step (docs/architecture.md). Callers in any language talk
% to the engine through this contract, never through Prolog terms or predicates, so
% the engine can sit behind a port, an HTTP service or an embedding without its
% callers depending on its internals.
%
% Request  (a JSON object):
%   {"op": <operation>, "params": {...}, "id": <optional caller id>,
%    "deadline_ms": <optional, default 10000>}
% Response (a JSON object, always — the call never fails or throws):
%   {"contract": "0.1", "op": ..., "id": ..., "status": <status>, "result": {...},
%    "error": <text, only when status is not ok>, "engine": <commit>,
%    "knowledge": <hash>, "elapsed_ms": N}
%
% Status is explicit, never inferred from failure:
%   ok               the operation completed; result holds the answer
%   not_found        a named process or step does not exist
%   invalid_request  malformed request, unknown op, missing or ill-typed parameter
%   timeout          the deadline passed; nothing is known about the answer
%   error            the engine raised an exception (its text is in "error")
%
% Every answer that rests on the closed-world reading says so ("reading":
% "closed_world"): a step reported blocked is blocked by what the process DECLARES,
% not shown impossible in the world. "Not declared" is never presented as "false".
%
% Operations (contract 0.1):
%   version       {}                                   -> contract, engine, knowledge
%   processes     {}                                   -> {"processes": [names]}
%   explain_step  {"process", "step", "executed"?}     -> ready | blocked with blockers
%                 executed defaults to every step listed before "step"
%   determinacy   {"process"}                          -> models, open pairs, bits
%
% Transports: api_request/2 (dict -> dict), api_json/2 (JSON text -> JSON text),
% api_serve_lines/0 (JSON Lines over stdin/stdout, the framing an Erlang port or a
% Python subprocess uses) and api_serve_http/1 (POST /api, one request per call).
% Read-only: no operation changes the library, the ontology or any file.
%
% Exported predicates:
%   api_request/2      +RequestDict, -ResponseDict
%   api_json/2         +RequestText, -ResponseText
%   api_serve_lines/0
%   api_serve_http/1   +Port
%   contract_version/1 -Version

:- module(api, [api_request/2, api_json/2, api_serve_lines/0, api_serve_http/1,
                contract_version/1]).
:- use_module('../sempl_paths').

:- use_module(library(http/json)).
:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(time), [call_with_time_limit/2]).
:- use_module(library(sha), [sha_hash/3, hash_atom/2]).
:- use_module(library(readutil)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(custody_query), [why_not/4]).
:- use_module(sempl(declarative_core), [determinacy/3]).

contract_version('0.1').
default_deadline_ms(10000).

% ---------------------------------------------------------------------------
% The envelope
% ---------------------------------------------------------------------------

%! api_request(+Request:dict, -Response:dict) is det.
api_request(Req, Resp) :-
    get_time(T0),
    contract_version(CV),
    ( get_dict(id, Req, Id) -> true ; Id = null ),
    ( get_dict(op, Req, Op0), atom_string(Op, Op0) -> true ; Op = null ),
    ( get_dict(params, Req, P) -> true ; P = _{} ),
    deadline(Req, Ms),
    (   \+ is_dict(P)
    ->  Out = invalid_request('params must be an object')
    ;   Op == null
    ->  Out = invalid_request('missing op')
    ;   \+ operation(Op)
    ->  format(atom(Why), 'unknown op ~w', [Op]), Out = invalid_request(Why)
    ;   Secs is Ms / 1000,
        catch(call_with_time_limit(Secs, once(run(Op, P, Out))), E, caught(E, Out))
    ),
    envelope(Out, Status, Result, Error),
    engine_version(Eng), knowledge_version(Kn),
    get_time(T1), El is round((T1 - T0) * 1000),
    Resp0 = _{contract: CV, op: Op, id: Id, status: Status, result: Result,
              engine: Eng, knowledge: Kn, elapsed_ms: El},
    ( Error == none -> Resp = Resp0 ; Resp = Resp0.put(error, Error) ).

caught(time_limit_exceeded, timeout) :- !.
caught(E, error(Text)) :- message_to_codes_text(E, Text).

message_to_codes_text(E, Text) :-
    ( catch(message_to_codes(E, _, Codes), _, fail) -> atom_codes(Text, Codes)
    ; format(atom(Text), '~q', [E]) ).

envelope(ok(R), ok, R, none).
envelope(not_found(Why), not_found, null, Why).
envelope(invalid_request(Why), invalid_request, null, Why).
envelope(timeout, timeout, null, 'deadline passed before the answer was complete').
envelope(error(Why), error, null, Why).

deadline(Req, Ms) :-
    (   get_dict(deadline_ms, Req, D), integer(D), D > 0 -> Ms = D
    ;   default_deadline_ms(Ms) ).

% ---------------------------------------------------------------------------
% Operations
% ---------------------------------------------------------------------------

operation(version).
operation(processes).
operation(explain_step).
operation(determinacy).

run(version, _, ok(_{contract: CV, engine: E, knowledge: K})) :-
    contract_version(CV), engine_version(E), knowledge_version(K).

run(processes, _, ok(_{processes: Ps})) :-
    findall(S, ( available_process(P), atom_string(P, S) ), Ps0), sort(Ps0, Ps).

run(explain_step, P, Out) :-
    (   param_atom(P, process, Proc), param_atom(P, step, Step)
    ->  (   \+ available_process(Proc)
        ->  format(atom(W), 'no process ~w', [Proc]), Out = not_found(W)
        ;   once(process_actions(Proc, Acts)),
            (   \+ memberchk(action(Step, _, _, _, _, _, _), Acts)
            ->  format(atom(W), 'no step ~w in ~w', [Step, Proc]), Out = not_found(W)
            ;   executed(P, Acts, Step, Ex, ExOut),
                (   ExOut = invalid(Why) -> Out = invalid_request(Why)
                ;   why_not(domain(Proc), Ex, Step, Answer),
                    explain_result(Answer, Step, Ex, Out)
                )
            )
        )
    ;   Out = invalid_request('explain_step needs "process" and "step" (strings)')
    ).

run(determinacy, P, Out) :-
    (   param_atom(P, process, Proc)
    ->  (   \+ available_process(Proc)
        ->  format(atom(W), 'no process ~w', [Proc]), Out = not_found(W)
        ;   determinacy(Proc, [], R),
            determinacy_result(R, Out)
        )
    ;   Out = invalid_request('determinacy needs "process" (string)')
    ).

%  The steps already run: given, or every step listed before the asked one.
executed(P, Acts, Step, Ex, ok) :-
    \+ get_dict(executed, P, _), !,
    findall(I, ( nth1(K, Acts, action(I, _, _, _, _, _, _)),
                 nth1(KS, Acts, action(Step, _, _, _, _, _, _)), K < KS ), Ex).
executed(P, _, _, Ex, ok) :-
    get_dict(executed, P, L), is_list(L), maplist(text_atom, L, Ex), !.
executed(_, _, _, [], invalid('"executed" must be a list of step ids')).

explain_result(ready, Step, Ex, ok(_{step: S, executed: E, state: "ready",
                                     reading: "closed_world"})) :-
    atom_string(Step, S), maplist(atom_string, Ex, E).
explain_result(blocked(Bs), Step, Ex, ok(_{step: S, executed: E, state: "blocked",
                                           reading: "closed_world", blockers: Js})) :-
    atom_string(Step, S), maplist(atom_string, Ex, E), maplist(blocker_json, Bs, Js).
explain_result(Other, _, _, error(T)) :-
    \+ memberchk(Other, [ready]), Other \= blocked(_),
    format(atom(T), 'unexpected answer ~q', [Other]).

blocker_json(blocker(missing(O), holder(H), supplier(Sup), rule(R)),
             _{missing: Os, holder: Hs, suppliers: Ss, rule: Rs}) :- !,
    term_string(O, Os), term_string(H, Hs), maplist(term_string, Sup, Ss), term_string(R, Rs).
blocker_json(B, _{blocker: S}) :- term_string(B, S).

determinacy_result(determinacy(_, steps(N), constraints(NC, _), ground_truth(violations(V)),
                               cycle(Cycle), open_pairs(K, P, _), models(Exact, _), log2(L), _),
                   ok(_{steps: N, constraints: NC, open_pairs: K, pairs: P,
                        models: M, bits: Bits, contradictory: Contra,
                        ground_truth_violations: NV, reading: "closed_world"})) :-
    ( Exact = exact(X) -> M = X ; M = null ),
    ( number(L) -> Bits is round(L * 1000) / 1000 ; Bits = null ),
    ( Cycle == none -> Contra = false ; Contra = true ),
    length(V, NV).

param_atom(P, Key, A) :- get_dict(Key, P, V), text_atom(V, A).
text_atom(V, A) :- ( string(V) ; atom(V) ), !, atom_string(A, V).

% ---------------------------------------------------------------------------
% Versions: which engine, and which knowledge, an answer is about
% ---------------------------------------------------------------------------

:- dynamic version_cache/2.

engine_version(V) :- version_cache(engine, V), !.
engine_version(V) :-
    root_dir(Root),
    format(atom(Cmd), 'git -C "~w" rev-parse --short HEAD 2>/dev/null', [Root]),
    (   catch(setup_call_cleanup(open(pipe(Cmd), read, S), read_line_to_string(S, L), close(S)), _, fail),
        string(L), L \== ""
    ->  V = L ; V = "unknown" ),
    assertz(version_cache(engine, V)).

%  A hash of every declaration file: the data layer and the process library.
knowledge_version(V) :- version_cache(knowledge, V), !.
knowledge_version(V) :-
    root_dir(Root),
    atomic_list_concat([Root, '/data/*.pl'], G1),
    atomic_list_concat([Root, '/process_library/*/*.pl'], G2),
    expand_file_name(G1, F1), expand_file_name(G2, F2),
    append(F1, F2, Fs0), msort(Fs0, Fs),
    foldl(add_file, Fs, "", All),
    sha_hash(All, H, [algorithm(sha1)]), hash_atom(H, A),
    sub_atom(A, 0, 12, _, Short), atom_string(Short, V),
    assertz(version_cache(knowledge, V)).

add_file(F, Acc, Out) :- read_file_to_string(F, S, []), string_concat(Acc, S, Out).

root_dir(Root) :-
    sempl_root(Root).

% ---------------------------------------------------------------------------
% Transports
% ---------------------------------------------------------------------------

%! api_json(+RequestText, -ResponseText) is det.
api_json(In, Out) :-
    (   catch(atom_json_dict(In, Req, [value_string_as(string)]), _, fail), is_dict(Req)
    ->  api_request(Req, Resp)
    ;   api_request(_{op: "invalid", params: "not an object"}, Resp0),
        Resp = Resp0.put(_{op: null, status: invalid_request, error: 'request is not a JSON object'})
    ),
    with_output_to(string(Out), json_write_dict(current_output, Resp, [width(0)])).

%! api_serve_lines is det.  One JSON request per input line, one response per line.
api_serve_lines :-
    read_line_to_string(user_input, L),
    (   L == end_of_file -> true
    ;   ( L == "" -> true ; api_json(L, R), format("~w~n", [R]), flush_output ),
        api_serve_lines ).

%! api_serve_http(+Port) is det.  POST /api with a JSON request body.
:- http_handler(root(api), http_api, [method(post)]).

api_serve_http(Port) :- http_server(http_dispatch, [port(Port)]).

http_api(Request) :-
    catch(http_read_json_dict(Request, Req, [value_string_as(string)]), _, Req = bad),
    (   is_dict(Req) -> api_request(Req, Resp)
    ;   api_request(_{op: "invalid"}, Resp0),
        Resp = Resp0.put(_{op: null, status: invalid_request, error: 'body is not a JSON object'})
    ),
    reply_json_dict(Resp).

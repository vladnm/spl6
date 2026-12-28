% discovery_request.pl — Discovery Driver typed request/response schemas + boundary validation
%
% Discovery Phase II — DD0 (docs/sempl_next_steps.md "Discovery Phase II — The
% Discovery Driver"). This module owns the *typed interface* the driver and the
% LLM adapter speak: the request SEMPL formulates when a method is chosen but a
% step is missing, and the response (an action/7 sub-chain) the model returns.
%
% DESIGN INVARIANT — BOUNDARY VALIDATION (security).
%   The model is a Level-1 generator behind a typed adapter. Nothing the model
%   returns is ever asserted or evaluated raw. Every response passes through
%   validate_chain/2, which:
%     * bounds the chain size (no unbounded ingestion),
%     * enforces the action/7 shape on every step (no malformed terms),
%     * whitelists each verb against the live verb registry
%       (cnl_ontology:verb_pattern/2) — out-of-vocabulary verbs are rejected,
%     * requires every slot to be atomic (no nested goals / callable injection).
%   A chain that fails ANY check is rejected (the predicate fails); only a
%   normalised, in-vocabulary chain is handed on to the sandbox (DD3 / D2).
%
% TYPES
%   discovery_request(Problem, Gap, Context)
%     Problem  = problem(Subject:atom, Situation:atom, Method:atom)
%     Gap      = step(ConsumerVerb:atom, MissingObject:atom)
%     Context  = context(
%                  situation(Situation:atom),
%                  method_spec(Method:atom, Skeleton:list(atom),
%                              expected(ProducerVerb:atom, Object:atom,
%                                       ResultSlot:atomic)),
%                  process_so_far(SoFar:list(action/7)),
%                  memory(Available:list(atom)),
%                  constraints(Constraints:list))
%   discovery_response(chain(Chain:list(action/7)))
%   discovery_response(chain(Chain:list(action/7)), deltas(Deltas:list(delta/2)))
%
% DD2 — response ingestion. ingest_response/2 parses a response into a normalised
% action/7 sub-chain plus typed, bounded ontology deltas, returning a typed
% verdict (ingested(...) | rejected(Reason)). It REJECTS anything malformed,
% oversized, or out-of-vocabulary; NORMALISES the rest (string slots → atoms, the
% Holder-Location pair convention → at/2); and adopts NOTHING — deltas are carried
% as typed proposals for the sandbox/self-correction stage, never asserted here.
% A delta is delta(Kind, Args) with Kind on a small whitelist and Args a short
% list of atoms — a tagged, ground, bounded proposal that is never executed.
%
% DD1 — request formulation. The Context carries the *precise, fully-contextualised*
% specification the engine hands the model: the situation, the chosen method and its
% verb skeleton, the EXPECTED missing producer (verb + object + result slot recovered
% from the method's complete expansion), the process-so-far, the agent's working
% memory (objects already available), and the ordering CONSTRAINTS that bear on the
% gap object — these last reuse explain.pl provenance so the request states the gap
% in the engine's own derivation vocabulary.
%
% The oracle/live adapter dispatches on request_key/2 = key(Subject, Method,
% MissingObject) — the minimal stable identity of "this method needs this object".

:- module(discovery_request, [
    make_request/4,         % +Problem, +Gap, +Context, -Request
    request_key/2,          % +Request, -Key
    request_problem/2,      % +Request, -Problem
    request_gap/2,          % +Request, -Gap
    request_context/2,      % +Request, -Context
    request_situation/2,    % +Request, -Situation
    request_method/2,       % +Request, -Method
    request_skeleton/2,     % +Request, -Skeleton
    request_expected/2,     % +Request, -expected(Verb, Object, ResultSlot)
    request_process_so_far/2, % +Request, -SoFar
    request_memory/2,       % +Request, -Available
    request_constraints/2,  % +Request, -Constraints
    valid_request/1,        % +Request
    make_response/2,        % +Chain, -Response
    make_response/3,        % +Chain, +Deltas, -Response
    response_chain/2,       % +Response, -Chain
    response_deltas/2,      % +Response, -Deltas
    valid_response/1,       % +Response
    validate_chain/2,       % +Chain, -SafeChain   (boundary validation)
    normalize_chain/2,      % +RawChain, -SafeChain (boundary + coercion)
    ingest_response/2,      % +Response, -Verdict   (DD2 ingestion)
    max_chain_length/1,     % -N
    max_delta_count/1       % -N
]).
:- use_module('../sempl_paths').

:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(library(lists)).

% ===========================================================================
% 1. Request construction / accessors
% ===========================================================================

%! make_request(+Problem, +Gap, +Context, -Request) is det.
make_request(Problem, Gap, Context, discovery_request(Problem, Gap, Context)).

%! request_problem(+Request, -Problem) is det.
request_problem(discovery_request(Problem, _, _), Problem).

%! request_gap(+Request, -Gap) is det.
request_gap(discovery_request(_, Gap, _), Gap).

%! request_context(+Request, -Context) is det.
request_context(discovery_request(_, _, Context), Context).

%! request_situation(+Request, -Situation) is semidet.
request_situation(Request, Situation) :-
    request_context(Request, Context),
    arg_field(Context, situation(Situation)).

%! request_method(+Request, -Method) is semidet.
request_method(Request, Method) :-
    request_context(Request, Context),
    arg_field(Context, method_spec(Method, _, _)).

%! request_skeleton(+Request, -Skeleton) is semidet.
request_skeleton(Request, Skeleton) :-
    request_context(Request, Context),
    arg_field(Context, method_spec(_, Skeleton, _)).

%! request_expected(+Request, -Expected) is semidet.
%  Expected = expected(ProducerVerb, Object, ResultSlot).
request_expected(Request, Expected) :-
    request_context(Request, Context),
    arg_field(Context, method_spec(_, _, Expected)).

%! request_process_so_far(+Request, -SoFar) is semidet.
request_process_so_far(Request, SoFar) :-
    request_context(Request, Context),
    arg_field(Context, process_so_far(SoFar)).

%! request_memory(+Request, -Available) is semidet.
request_memory(Request, Available) :-
    request_context(Request, Context),
    arg_field(Context, memory(Available)).

%! request_constraints(+Request, -Constraints) is semidet.
request_constraints(Request, Constraints) :-
    request_context(Request, Context),
    arg_field(Context, constraints(Constraints)).

%! arg_field(+Context, ?Field) is semidet.
%  Pick the named field out of the (fixed-arity) context record.
arg_field(context(Field, _, _, _, _), Field) :- !.
arg_field(context(_, Field, _, _, _), Field) :- !.
arg_field(context(_, _, Field, _, _), Field) :- !.
arg_field(context(_, _, _, Field, _), Field) :- !.
arg_field(context(_, _, _, _, Field), Field).

%! request_key(+Request, -Key) is det.
%  The stable dispatch identity used by the adapter (oracle / live).
request_key(discovery_request(problem(Subject, _Situation, Method),
                              step(_Verb, Object), _Context),
            key(Subject, Method, Object)).

%! valid_request(+Request) is semidet.
valid_request(discovery_request(problem(S, Si, M), step(V, O), Context)) :-
    atom(S), atom(Si), atom(M),
    atom(V), atom(O),
    valid_context(Context).

%! valid_context(+Context) is semidet.
valid_context(context(situation(Situation),
                      method_spec(Method, Skeleton, expected(EV, EO, _ER)),
                      process_so_far(SoFar),
                      memory(Available),
                      constraints(Constraints))) :-
    atom(Situation), atom(Method), is_list(Skeleton),
    atom(EV), atom(EO),
    is_list(SoFar), is_list(Available), is_list(Constraints).

% ===========================================================================
% 2. Response construction / accessors
% ===========================================================================

%! make_response(+Chain, -Response) is det.
make_response(Chain, discovery_response(chain(Chain))).

%! make_response(+Chain, +Deltas, -Response) is det.
make_response(Chain, Deltas, discovery_response(chain(Chain), deltas(Deltas))).

%! response_chain(+Response, -Chain) is det.
response_chain(discovery_response(chain(Chain)), Chain).
response_chain(discovery_response(chain(Chain), _), Chain).

%! response_deltas(+Response, -Deltas) is det.
%  Chain-only responses carry no deltas.
response_deltas(discovery_response(chain(_)), []).
response_deltas(discovery_response(chain(_), deltas(Deltas)), Deltas).

%! valid_response(+Response) is semidet.
%  Structurally a response wrapping a chain that passes boundary validation.
valid_response(Response) :-
    response_chain(Response, Chain),
    validate_chain(Chain, _).

% ===========================================================================
% 3. Boundary validation (the security gate)
% ===========================================================================

%! max_chain_length(-N) is det.
%  Upper bound on an ingested chain — caps a hostile / runaway response.
max_chain_length(16).

%! validate_chain(+Chain, -SafeChain) is semidet.
%  Succeeds (with SafeChain = the normalised chain) iff Chain is a bounded list
%  of well-formed, in-vocabulary action/7 steps. Fails on anything malformed,
%  oversized, or out-of-vocabulary. Asserts / evaluates NOTHING.
validate_chain(Chain, SafeChain) :-
    is_list(Chain),
    Chain \== [],
    length(Chain, Len),
    max_chain_length(Max),
    Len =< Max,
    maplist(validate_step, Chain),
    SafeChain = Chain.

%! validate_step(+Step) is semidet.
validate_step(action(Id, Verb, Actor, Tool, Object, Aux, Result)) :-
    atom(Id),
    atom(Verb),
    known_verb(Verb),
    atom(Actor),
    atomic(Tool),
    atom(Object),
    atomic_slot(Aux),
    atomic(Result).

%! known_verb(+Verb) is semidet.
%  Whitelist: the verb must be registered in the live verb ontology. This is the
%  out-of-vocabulary rejection that stops the model inventing arbitrary callables.
known_verb(Verb) :-
    verb_pattern(Verb, _).

%! atomic_slot(+Slot) is semidet.
%  The Aux slot is either a plain atom or the at(Holder, Location) convention.
atomic_slot(Slot) :- atom(Slot), !.
atomic_slot(at(H, L)) :- atom(H), atom(L).

% ===========================================================================
% 4. Response ingestion (DD2) — parse + normalise + typed rejection
% ===========================================================================

%! max_delta_count(-N) is det.
%  Upper bound on the typed ontology deltas a single response may carry.
max_delta_count(8).

%! ingest_response(+Response, -Verdict) is det.
%  The DD2 boundary. Verdict is one of:
%    ingested(chain(SafeChain), deltas(SafeDeltas))  — normalised + bounded
%    rejected(Reason)                                — Reason names the failure
%  Reason in { malformed_response, empty_chain, oversized_chain,
%              out_of_vocabulary(Verb), duplicate_step_id(Id), malformed_step(Step),
%              oversized_deltas, malformed_delta(Delta) }.
%  Pure: asserts / evaluates NOTHING (coercion is type-only, never a call).
ingest_response(Response, Verdict) :-
    (   parse_response(Response, RawChain, RawDeltas)
    ->  ingest_parsed(RawChain, RawDeltas, Verdict)
    ;   Verdict = rejected(malformed_response)
    ).

%! parse_response(+Response, -Chain, -Deltas) is semidet.
parse_response(discovery_response(chain(Chain)), Chain, []).
parse_response(discovery_response(chain(Chain), deltas(Deltas)), Chain, Deltas).

ingest_parsed(RawChain, RawDeltas, Verdict) :-
    (   \+ is_list(RawChain)             -> Verdict = rejected(malformed_response)
    ;   RawChain == []                   -> Verdict = rejected(empty_chain)
    ;   max_chain_length(Max),
        length(RawChain, Len), Len > Max -> Verdict = rejected(oversized_chain)
    ;   \+ is_list(RawDeltas)            -> Verdict = rejected(malformed_response)
    ;   max_delta_count(DMax),
        length(RawDeltas, DLen), DLen > DMax -> Verdict = rejected(oversized_deltas)
    ;   normalize_steps(RawChain, [], SafeChain, ChainResult),
        (   ChainResult = error(Reason)
        ->  Verdict = rejected(Reason)
        ;   normalize_delta_list(RawDeltas, SafeDeltas, DeltaResult),
            (   DeltaResult = error(DReason)
            ->  Verdict = rejected(DReason)
            ;   Verdict = ingested(chain(SafeChain), deltas(SafeDeltas))
            )
        )
    ).

%! normalize_chain(+RawChain, -SafeChain) is semidet.
%  Boundary + coercion in one step: succeeds with the normalised chain iff the raw
%  chain is bounded, well-formed, in-vocabulary, and id-unique. Fails otherwise.
normalize_chain(RawChain, SafeChain) :-
    is_list(RawChain),
    RawChain \== [],
    length(RawChain, Len),
    max_chain_length(Max),
    Len =< Max,
    normalize_steps(RawChain, [], SafeChain, ok).

%! normalize_steps(+Raw, +SeenIds, -Safe, -Result) is det.
%  Walks the chain; Result = ok | error(Reason). Stops at the first bad step and
%  reports a typed reason; rejects duplicate step ids.
normalize_steps([], _Seen, [], ok).
normalize_steps([Raw | Rest], Seen, Out, Result) :-
    (   normalize_step(Raw, Norm)
    ->  Norm = action(Id, _, _, _, _, _, _),
        (   memberchk(Id, Seen)
        ->  Out = [], Result = error(duplicate_step_id(Id))
        ;   normalize_steps(Rest, [Id | Seen], Out0, R0),
            (   R0 = ok
            ->  Out = [Norm | Out0], Result = ok
            ;   Out = [], Result = R0
            )
        )
    ;   step_reject_reason(Raw, Reason),
        Out = [], Result = error(Reason)
    ).

%! normalize_step(+Raw, -Norm) is semidet.
%  Coerce each slot to its canonical type; fail if a slot is not coercible or the
%  verb is out of vocabulary. Coercion is pure (atom_string / structural only).
normalize_step(action(Id, Verb, Actor, Tool, Object, Aux, Result),
               action(Id2, Verb2, Actor2, Tool2, Object2, Aux2, Result2)) :-
    coerce_atom(Id, Id2),
    coerce_atom(Verb, Verb2), known_verb(Verb2),
    coerce_atom(Actor, Actor2),
    coerce_atomic(Tool, Tool2),
    coerce_atom(Object, Object2),
    coerce_aux(Aux, Aux2),
    coerce_atomic(Result, Result2).

%! step_reject_reason(+Raw, -Reason) is det.
step_reject_reason(action(_, V0, _, _, _, _, _), out_of_vocabulary(V)) :-
    coerce_atom(V0, V),
    \+ known_verb(V), !.
step_reject_reason(Raw, malformed_step(Raw)).

% --- slot coercion (type-only; never evaluates) -----------------------------

coerce_atom(X, X)  :- atom(X), !.
coerce_atom(S, A)  :- string(S), !, atom_string(A, S).

coerce_atomic(X, X) :- atom(X), !.
coerce_atomic(S, A) :- string(S), !, atom_string(A, S).
coerce_atomic(X, X) :- number(X).

coerce_aux(at(H, L), at(H2, L2)) :- coerce_atom(H, H2), coerce_atom(L, L2), !.
coerce_aux(H - L,    at(H2, L2)) :- coerce_atom(H, H2), coerce_atom(L, L2), !.
coerce_aux(X, A)                 :- coerce_atom(X, A).

% --- typed ontology deltas --------------------------------------------------

%! valid_delta_kind(?Kind) is nondet.
%  The whitelist of ontology-delta kinds a response may propose. Each is a tagged,
%  bounded, ground proposal — never asserted by the ingestion stage.
valid_delta_kind(verb_pattern).
valid_delta_kind(object_class).
valid_delta_kind(object_lifecycle).

%! normalize_delta_list(+Raw, -Safe, -Result) is det.
normalize_delta_list([], [], ok).
normalize_delta_list([Raw | Rest], Out, Result) :-
    (   normalize_delta(Raw, Norm)
    ->  normalize_delta_list(Rest, Out0, R0),
        (   R0 = ok -> Out = [Norm | Out0], Result = ok
        ;   Out = [], Result = R0
        )
    ;   Out = [], Result = error(malformed_delta(Raw))
    ).

%! normalize_delta(+Raw, -Norm) is semidet.
normalize_delta(delta(Kind, Args), delta(Kind, Args2)) :-
    valid_delta_kind(Kind),
    is_list(Args),
    Args \== [],
    length(Args, N), N =< 3,
    maplist(coerce_atom, Args, Args2).

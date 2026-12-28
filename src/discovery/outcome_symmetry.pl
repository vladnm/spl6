% outcome_symmetry.pl — outcome-symmetry discovery (Phase XIII / P13-C, P13-D; W5-K)
%
% docs/sempl_next_steps.md "Phase XIII — Outcome-Symmetry Discovery";
% ../AIFramework/5-Work5_Directions.md §4C (Direction G).
%
% An action/7 declares its INTENDED Result. When an observed result differs, the
% symmetry "we get what we intended" is NOT violated: the same lawful action ran
% under a condition the process never declared (C'), and yielded the result that
% belongs to it (R'). This module turns that reading into a discovery method that
% does not start from a sibling process (the analogy route), but from the action's
% own outcome space:
%
%   1. DETECT   — outcome_deviations/3: observed results that differ from the
%                 declared Result and that the process does not yet handle.
%   2. CLASSIFY — classify_deviation/4: new_symmetry(Outcome) when the outcome
%                 space explains the observed state, anomaly(Why) otherwise.
%                 The outcome space is the generic registry (data/outcome_space.pl)
%                 FIRST; an LLM analysis of the well-specified action is consulted
%                 ONLY when the registry cannot explain the observation. An
%                 unexplained outcome is routed to assumption identification
%                 (W5-B) — never silently absorbed into the process.
%   3. EXTEND   — extend_process/5: a check step for the condition before the
%                 action, plus an outcome gate (exclusive_branch/2, the existing
%                 structured-branch form) whose primary arm is the intended path
%                 and whose added arm handles R'.
%   4. VERIFY   — verify_extension/4: sandbox repair of the primary path AND the
%                 alternative path must both be bridge-free, and the primary path
%                 must be the original process plus only the check step.
%   5. ADOPT    — discover_outcome_conditions/5: an extension is adopted (in the
%                 returned structure only — nothing is asserted) iff it verifies
%                 AND the outcome free energy strictly drops. Each adoption is a
%                 human-gated `outcome_condition` proposed_amendment.
%
% OUTCOME FREE ENERGY. F = complexity + surprise, in the free_energy.pl form:
%   complexity = number of declared outcome conditions (absorbed arms);
%   surprise   = number of trace observations the process does not handle.
% Absorbing a condition costs +1 complexity and removes its n observations, so
% F strictly drops iff n >= 2: a single observation does not earn a structural
% branch (the Occam threshold; §4C G4 "not every outcome deserves a branch").
%
% LLM ANALYSIS (if required). analyse_action_outcomes/3 asks a generator what
% else this exact, well-specified action can result in. Backends mirror
% llm_adapter.pl: adapter(none) | adapter(oracle) | adapter(replay, File) |
% adapter(live, [generator(Goal), record(File)]). The oracle store is a separate,
% dedicated one (as in method_construction.pl), because llm_adapter:llm_query/3
% is hard-wired to the discovery_request shape. Every answer is boundary-
% validated (bounded size, snake_case atoms, whitelisted handling class) before
% use; nothing returned by a generator is asserted or executed.
%
% Read-only with respect to the live ontology: the only dynamic store this module
% writes is its own outcome oracle.
%
% Exported predicates:
%   result_state/3                  +Result, -Object, -State
%   action_outcome_key/2            +Action, -FundamentalKey
%   registry_outcomes/2             +Action, -Outcomes
%   well_specified_action/1         +Action
%   outcome_request/2               +Action, -Request
%   outcome_request_key/2           +Request, -Key
%   ingest_outcome_response/3       +Action, +Response, -Verdict
%   analyse_action_outcomes/3       +Action, +Adapter, -Verdict
%   action_outcome_space/3          +Action, +Adapter, -Outcomes
%   all_actions/2                   +Structured, -Actions
%   handled_states/3                +Structured, +StepId, -States
%   outcome_deviations/3            +Structured, +Trace, -Deviations
%   classify_deviation/4            +Structured, +Deviation, +Adapter, -Class
%   sibling_precedent/3             +Pattern, +State, -Domains
%   unhandled_outcomes/2            +Structured, -Facets
%   extend_process/5                +Structured, +StepId, +Outcome, +Options, -Extended
%   verify_extension/4              +Structured, +Extended, +StepId-State, -Verdict
%   outcome_free_energy/3           +Structured, +Trace, -FE
%   discover_outcome_conditions/5   +Domain, +Structured, +Trace, +Adapter, -Report
%   outcome_amendments/3            +Domain, +Report, -Amendments
%   write_outcome_amendments/2      +Amendments, +File
%   outcome_llm_generator/2         +Request, -Response   (live hook; ENV secrets)
%   load_outcome_oracle_fixture/1   +File
%   clear_outcome_oracle/0
%   outcome_oracle_response/2       ?Key, ?Outcomes        (inspection)
%   outcome_symmetry_snapshot/1     -Snapshot   (non-mutation invariant)
%   print_outcome_discovery_report/1 +Report

:- module(outcome_symmetry, [
    result_state/3,
    action_outcome_key/2,
    registry_outcomes/2,
    well_specified_action/1,
    outcome_request/2,
    outcome_request_key/2,
    ingest_outcome_response/3,
    analyse_action_outcomes/3,
    action_outcome_space/3,
    all_actions/2,
    handled_states/3,
    outcome_deviations/3,
    classify_deviation/4,
    sibling_precedent/3,
    unhandled_outcomes/2,
    extend_process/5,
    verify_extension/4,
    outcome_free_energy/3,
    discover_outcome_conditions/5,
    outcome_amendments/3,
    write_outcome_amendments/2,
    outcome_llm_generator/2,
    match_observed_state/5,
    refine_action_outcomes/3,
    outcome_refinement/3,
    surface_outcomes/2,
    match_oracle_response/2,
    refinement_oracle_response/2,
    kind_oracle_response/2,
    classify_conditions/3,
    condition_kind_of/3,
    load_outcome_oracle_fixture/1,
    clear_outcome_oracle/0,
    outcome_oracle_response/2,
    outcome_symmetry_snapshot/1,
    print_outcome_discovery_report/1
]).
:- use_module('../sempl_paths').

:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(outcome_space), [
    alternative_outcome/4, pattern_alternative_outcome/4, receiving_pattern/1,
    handling_class/1, handling_rejoins/1]).
:- use_module(sempl(process_model), [repair_process/2, flatten_process_actions/2]).
:- use_module(sempl(process_library_registry), [available_process/1, process_structured_actions/2]).
:- use_module(sempl(llm_adapter), [llm_text_completion/2]).
:- use_module(sempl(outcome_matching), [lexical_match/4, match_prompt/2, ingest_match_choice/3,
                                 parse_choice_text/2, refine_prompt/2,
                                 ingest_refinements/4, parse_refines_text/2,
                                 kinds_prompt/2, ingest_kinds/4, parse_kinds_text/2]).
:- use_module(sempl_data(condition_kinds), [condition_kind/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate), [aggregate_all/3]).

:- dynamic outcome_oracle_response/2.
:- dynamic match_oracle_response/2.
:- dynamic refinement_oracle_response/2.
:- dynamic kind_oracle_response/2.
:- dynamic outcome_replay_loaded/1.

max_llm_outcomes(8).
max_atom_length(40).

% ===========================================================================
% 1. Results, keys, and the registry outcome space
% ===========================================================================

%! result_state(+Result, -Object, -State) is det.
%  'email:bounced' -> email, bounced. A Result with no ':' has Object ''.
result_state(Result, Object, State) :-
    atom(Result),
    (   sub_atom(Result, B, 1, A, ':')
    ->  sub_atom(Result, 0, B, _, Object),
        sub_atom(Result, _, A, 0, State)
    ;   Object = '', State = Result
    ), !.

%! action_outcome_key(+Action, -Key) is semidet.
%  The registry key: the action's fundamental type, with the receiving end of a
%  movement distinguished (movement_in).
action_outcome_key(action(_, P, _, _, _, _, _), movement_in) :-
    receiving_pattern(P), !.
action_outcome_key(action(_, P, _, _, _, _, _), F) :-
    verb_pattern(P, F), !.

%! registry_outcomes(+Action, -Outcomes) is det.
%  outcome(State, Condition, Handling, registry) for every registered
%  alternative: pattern-specific first, then the fundamental type's.
registry_outcomes(Action, Outcomes) :-
    Action = action(_, P, _, _, _, _, _),
    findall(outcome(S, C, H, registry), pattern_alternative_outcome(P, S, C, H), PO),
    (   action_outcome_key(Action, K)
    ->  findall(outcome(S, C, H, registry), alternative_outcome(K, S, C, H), FO)
    ;   FO = []
    ),
    append(PO, FO, All),
    dedupe_outcomes(All, Outcomes).

dedupe_outcomes(Os, Deduped) :- dedupe_outcomes(Os, [], Deduped).
dedupe_outcomes([], _, []).
dedupe_outcomes([O | Os], Seen, Out) :-
    O = outcome(S, _, _, _),
    (   memberchk(S, Seen)
    ->  Out = Rest
    ;   Out = [O | Rest]
    ),
    dedupe_outcomes(Os, [S | Seen], Rest).

% ===========================================================================
% 2. LLM analysis of a well-specified action (consulted only if required)
% ===========================================================================

%! well_specified_action(+Action) is semidet.
%  Every slot is a ground atom, the pattern is a registered verb, and the Result
%  names the action's own Object with a non-empty state. Only such an action is
%  sent for analysis: an underspecified one would make the question ill-posed.
well_specified_action(action(Id, P, A, T, O, Aux, R)) :-
    maplist(atom, [Id, P, A, T, O, Aux, R]),
    verb_pattern(P, _),
    result_state(R, O, State),
    State \== ''.

%! outcome_request(+Action, -Request) is det.
outcome_request(Action, outcome_request(Action, intended(State), fundamental(K), known(Known))) :-
    Action = action(_, _, _, _, _, _, R),
    result_state(R, _, State),
    ( action_outcome_key(Action, K) -> true ; K = unknown ),
    registry_outcomes(Action, ROs),
    findall(S, member(outcome(S, _, _, _), ROs), Known).

%! outcome_request_key(+Request, -Key) is det.
%  Keyed by pattern and object: what can go wrong when THIS object is moved /
%  created / decided by THIS verb, independent of the step id or process.
outcome_request_key(outcome_request(action(_, P, _, _, O, _, _), _, _, _), key(P, O)).

%! analyse_action_outcomes(+Action, +Adapter, -Verdict) is det.
%  Verdict = ingested(Outcomes) | rejected(Why) | not_well_specified
%          | no_analysis | no_response.
analyse_action_outcomes(Action, Adapter, Verdict) :-
    (   \+ well_specified_action(Action)
    ->  Verdict = not_well_specified
    ;   Adapter == adapter(none)
    ->  Verdict = no_analysis
    ;   outcome_request(Action, Request),
        (   outcome_query(Adapter, Request, Response)
        ->  ingest_outcome_response(Action, Response, Verdict)
        ;   Verdict = no_response
        )
    ).

%! ingest_outcome_response(+Action, +Response, -Verdict) is det.
%  Boundary validation, strict: one bad element rejects the whole answer.
ingest_outcome_response(Action, Response, Verdict) :-
    Action = action(_, _, _, _, _, _, R),
    result_state(R, _, Intended),
    (   Response = outcome_response(outcomes(Raw)), is_list(Raw)
    ->  (   max_llm_outcomes(Max), length(Raw, N), N > Max
        ->  Verdict = rejected(oversized_response)
        ;   ingest_elements(Raw, Intended, [], Outcomes, Bad)
        ->  ( Bad == none -> Verdict = ingested(Outcomes) ; Verdict = rejected(Bad) )
        ;   Verdict = rejected(malformed_response)
        )
    ;   Verdict = rejected(malformed_response)
    ).

ingest_elements([], _, _, [], none).
ingest_elements([E | Es], Intended, Seen, Out, Bad) :-
    (   E = outcome(S0, C0, H0),
        snake_atom(S0, S), snake_atom(C0, C), snake_atom(H0, H)
    ->  (   \+ handling_class(H)
        ->  Out = [], Bad = bad_handling(H)
        ;   S == Intended
        ->  ingest_elements(Es, Intended, Seen, Out, Bad)      % not an alternative
        ;   memberchk(S, Seen)
        ->  ingest_elements(Es, Intended, Seen, Out, Bad)      % duplicate
        ;   Out = [outcome(S, C, H, llm) | Rest],
            ingest_elements(Es, Intended, [S | Seen], Rest, Bad)
        )
    ;   Out = [], Bad = bad_element(E)
    ).

%! snake_atom(+X, -A) is semidet.  [a-z][a-z0-9_]*, bounded length.
snake_atom(X, A) :-
    ( atom(X) -> A = X ; string(X) -> atom_string(A, X) ; fail ),
    atom_length(A, L), L > 0, max_atom_length(Max), L =< Max,
    atom_codes(A, [C0 | Cs]),
    code_type(C0, lower),
    forall(member(C, Cs), ( code_type(C, lower) ; code_type(C, digit) ; C =:= 0'_ )).

%! action_outcome_space(+Action, +Adapter, -Outcomes) is det.
%  Registry outcomes, plus the LLM's domain-specific ones when an analysis is
%  available for this well-specified action.
action_outcome_space(Action, Adapter, Outcomes) :-
    registry_outcomes(Action, ROs),
    (   analyse_action_outcomes(Action, Adapter, ingested(LOs))
    ->  append(ROs, LOs, All), dedupe_outcomes(All, Outcomes)
    ;   Outcomes = ROs
    ).

% --- backends ---------------------------------------------------------------
%
% Three request kinds share one adapter discipline (oracle | replay | live with
% optional record): outcome analysis (outcome_request), the constrained match
% choice (match_request, P14-B2) and refinement links (refine_request, P14-B2).
% Each kind has its own dispatch key and oracle store; a recorded fixture may hold
% all three term kinds. Live option prefer_oracle(true) answers from the store when
% it already has the key, and calls the generator only on a miss.

kind_key(outcome_request(A, I, F, K), Key) :- outcome_request_key(outcome_request(A, I, F, K), Key).
kind_key(match_request(action(_, P, _, _, O, _, _), observed(S), _), match(P, O, S)).
kind_key(refine_request(action(_, P, _, _, O, _, _), _, _), refine(P, O)).
kind_key(kinds_request(action(_, P, _, _, O, _, _), _, _), kinds(P, O)).

stored_answer(key(P, O), outcome_response(outcomes(L))) :-
    outcome_oracle_response(key(P, O), L).
stored_answer(match(P, O, S), match_response(choice(C))) :-
    match_oracle_response(match(P, O, S), C).
stored_answer(refine(P, O), refine_response(refines(Pairs))) :-
    refinement_oracle_response(refine(P, O), Pairs).
stored_answer(kinds(P, O), kinds_response(kinds(Pairs))) :-
    kind_oracle_response(kinds(P, O), Pairs).

fixture_term(key(P, O), outcome_response(outcomes(L)),
             outcome_oracle_response(key(P, O), L)).
fixture_term(match(P, O, S), match_response(choice(C)),
             match_oracle_response(match(P, O, S), C)).
fixture_term(refine(P, O), refine_response(refines(Pairs)),
             refinement_oracle_response(refine(P, O), Pairs)).
fixture_term(kinds(P, O), kinds_response(kinds(Pairs)),
             kind_oracle_response(kinds(P, O), Pairs)).

well_formed_response(outcome_response(outcomes(L))) :- is_list(L).
well_formed_response(match_response(choice(C))) :- atom(C).
well_formed_response(refine_response(refines(Pairs))) :- is_list(Pairs).
well_formed_response(kinds_response(kinds(Pairs))) :- is_list(Pairs).

outcome_query(adapter(oracle), Request, Response) :-
    kind_key(Request, Key),
    stored_answer(Key, Response), !.
outcome_query(adapter(replay, File), Request, Response) :-
    (   outcome_replay_loaded(File) -> true
    ;   load_outcome_oracle_fixture(File), assertz(outcome_replay_loaded(File))
    ),
    outcome_query(adapter(oracle), Request, Response).
outcome_query(adapter(live, Options), Request, Response) :-
    memberchk(prefer_oracle(true), Options),
    outcome_query(adapter(oracle), Request, Response), !.
outcome_query(adapter(live, Options), Request, Response) :-
    memberchk(generator(Gen), Options),
    kind_key(Request, Key),
    catch(once(call(Gen, Request, Response)), _, fail),
    well_formed_response(Response),
    fixture_term(Key, Response, Term),
    (   memberchk(record(File), Options)
    ->  record_fixture_term(File, Term)
    ;   true
    ),
    store_fixture_term(Term), !.

%! outcome_llm_generator(+Request, -Response) is semidet.
%  Reference live hook for all three request kinds: prompt ->
%  llm_adapter:llm_text_completion/2 (credentials from the ENVIRONMENT; none =>
%  fails cleanly) -> parse. Parsing READS a term or an atom (no goal execution);
%  validation happens in the ingest step of each kind.
outcome_llm_generator(Request, outcome_response(outcomes(L))) :-
    Request = outcome_request(_, _, _, _), !,
    outcome_prompt(Request, Prompt),
    llm_text_completion(Prompt, Text),
    reply_outcomes_term(Text, outcomes(L)).
outcome_llm_generator(Request, match_response(choice(C))) :-
    Request = match_request(_, _, _), !,
    match_prompt(Request, Prompt),
    llm_text_completion(Prompt, Text),
    parse_choice_text(Text, C).
outcome_llm_generator(Request, kinds_response(kinds(Pairs))) :-
    Request = kinds_request(_, _, _), !,
    kinds_prompt(Request, Prompt),
    llm_text_completion(Prompt, Text),
    parse_kinds_text(Text, kinds(Pairs)).
outcome_llm_generator(Request, refine_response(refines(Pairs))) :-
    Request = refine_request(_, _, _),
    refine_prompt(Request, Prompt),
    llm_text_completion(Prompt, Text),
    parse_refines_text(Text, refines(Pairs)).

outcome_prompt(outcome_request(action(_, P, A, T, O, Aux, _), intended(State),
                               fundamental(K), known(Known)), Prompt) :-
    format(atom(Prompt),
'You analyse what can go wrong when a well-specified action is performed.\n\c
Action: actor `~w`, using tool `~w`, performs `~w` on object `~w` (counterpart or input: `~w`).\n\c
Intended result: `~w` becomes `~w`. Fundamental type: ~w.\n\c
Generic alternative results already known: ~w.\n\c
List up to 6 OTHER results this exact action can have in practice. For each give\n\c
outcome(State, Condition, Handling) where State is a snake_case atom naming the\n\c
observed result for `~w` (for example bounced), Condition is a snake_case atom\n\c
naming the precondition whose failure produces it (for example recipient_exists),\n\c
and Handling is one of retry, correct, notify, escalate, abort.\n\c
Reply with EXACTLY one Prolog term of the form outcomes([...]) and nothing else.',
           [A, T, P, O, Aux, O, State, K, Known, O]).

reply_outcomes_term(Text, Term) :-
    (   string(Text) -> S = Text ; atom_string(Text, S) ),
    sub_string(S, B, _, _, "outcomes("), !,
    sub_string(S, B, _, 0, Tail0),
    last_close_paren(Tail0, Tail),
    catch(term_string(Term, Tail), _, fail),
    Term = outcomes(_).

last_close_paren(S, Out) :-
    findall(I, sub_string(S, I, 1, _, ")"), Is),
    last(Is, Last), Len is Last + 1,
    sub_string(S, 0, Len, _, Out).

%! record_fixture_term(+File, +Term) is det.
%  Idempotent append: one term per (kind, key); ~q so the file reloads exactly.
record_fixture_term(File, Term) :-
    Term =.. [F, Key | _],
    (   recorded_fixture_key(File, F, Key)
    ->  true
    ;   once(setup_call_cleanup(open(File, append, S),
                                format(S, '~q.~n', [Term]),
                                close(S)))
    ).

recorded_fixture_key(File, F, Key) :-
    exists_file(File),
    setup_call_cleanup(open(File, read, S), read_fixture_keys(S, Keys), close(S)),
    memberchk(F-Key, Keys).

read_fixture_keys(S, Keys) :-
    read_term(S, T, []),
    (   T == end_of_file -> Keys = []
    ;   (   compound(T), T =.. [F, K | _], fixture_functor(F)
        ->  Keys = [F-K | Rest]
        ;   Keys = Rest
        ),
        read_fixture_keys(S, Rest)
    ).

fixture_functor(outcome_oracle_response).
fixture_functor(match_oracle_response).
fixture_functor(refinement_oracle_response).
fixture_functor(kind_oracle_response).

%! store_fixture_term(+Term) is det.  Replace-by-key in the matching store.
store_fixture_term(outcome_oracle_response(K, L)) :-
    retractall(outcome_oracle_response(K, _)), assertz(outcome_oracle_response(K, L)).
store_fixture_term(match_oracle_response(K, C)) :-
    retractall(match_oracle_response(K, _)), assertz(match_oracle_response(K, C)).
store_fixture_term(refinement_oracle_response(K, P)) :-
    retractall(refinement_oracle_response(K, _)), assertz(refinement_oracle_response(K, P)).
store_fixture_term(kind_oracle_response(K, P)) :-
    retractall(kind_oracle_response(K, _)), assertz(kind_oracle_response(K, P)).

%! load_outcome_oracle_fixture(+File) is det.
%  read_term only — the terms are data, never consulted or executed. Loads all
%  three kinds; other terms are ignored.
load_outcome_oracle_fixture(File) :-
    setup_call_cleanup(open(File, read, S), read_outcome_oracle_terms(S), close(S)).

read_outcome_oracle_terms(S) :-
    read_term(S, T, []),
    (   T == end_of_file -> true
    ;   ( compound(T), T =.. [F, _, _], fixture_functor(F) -> store_fixture_term(T) ; true ),
        read_outcome_oracle_terms(S)
    ).

clear_outcome_oracle :-
    retractall(outcome_oracle_response(_, _)),
    retractall(match_oracle_response(_, _)),
    retractall(refinement_oracle_response(_, _)),
    retractall(kind_oracle_response(_, _)),
    retractall(outcome_replay_loaded(_)).

% --- P14-B2: matching an observed state, and refinement links ----------------

%! match_observed_state(+Action, +State, +Candidates, +Adapter, -Result) is det.
%  Result = exact(Outcome) | matched(Method, Outcome) | none(Why), where
%  Method ∈ {lexical, llm}. Order: exact name, lexical normalisation, then — only if
%  still unresolved and an adapter is available — an LLM choice constrained to the
%  candidate states or `none`, boundary-validated.
match_observed_state(Action, State, Candidates, Adapter, Result) :-
    (   member(O, Candidates), O = outcome(State, _, _, _)
    ->  Result = exact(O)
    ;   lexical_match(Action, State, Candidates, O)
    ->  Result = matched(lexical, O)
    ;   Candidates == []
    ->  Result = none(no_candidates)
    ;   Adapter == adapter(none)
    ->  Result = none(no_analysis)
    ;   findall(S, member(outcome(S, _, _, _), Candidates), States),
        (   outcome_query(Adapter, match_request(Action, observed(State), candidates(States)), Resp)
        ->  ingest_match_choice(States, Resp, V),
            (   V = matched(C), memberchk(outcome(C, Cd, H, P), Candidates)
            ->  Result = matched(llm, outcome(C, Cd, H, P))
            ;   V == none
            ->  Result = none(llm_none)
            ;   Result = none(V)
            )
        ;   Result = none(no_response)
        )
    ).

%! refine_action_outcomes(+Action, +Adapter, -Verdict) is det.
%  Links each LLM outcome of Action to the generic registry outcome it refines.
%  Verdict = ingested(Pairs) | rejected(Why) | no_outcomes | no_response.
refine_action_outcomes(Action, Adapter, Verdict) :-
    (   analyse_action_outcomes(Action, Adapter, ingested(LOs)), LOs \== []
    ->  findall(S, member(outcome(S, _, _, _), LOs), Specific),
        registry_outcomes(Action, ROs),
        findall(G, member(outcome(G, _, _, _), ROs), Generic),
        Req = refine_request(Action, specific(Specific), generic(Generic)),
        (   outcome_query(Adapter, Req, Resp)
        ->  ingest_refinements(Specific, Generic, Resp, Verdict)
        ;   Verdict = no_response
        )
    ;   Verdict = no_outcomes
    ).

%! classify_conditions(+Action, +Adapter, -Verdict) is det.
%  Phase XVIII / S-1: types each distinct condition of Action's validated LLM
%  outcomes with ONE L3 condition kind (data/condition_kinds.pl) or unclassified.
%  Verdict = ingested(Cond-Kind pairs) | rejected(Why) | no_outcomes | no_response.
classify_conditions(Action, Adapter, Verdict) :-
    (   analyse_action_outcomes(Action, Adapter, ingested(LOs)), LOs \== []
    ->  findall(C, member(outcome(_, C, _, _), LOs), Cs0), sort(Cs0, Conds),
        findall(K-D, condition_kind(K, D), KDs),
        findall(K, member(K-_, KDs), Kinds),
        Req = kinds_request(Action, conditions(Conds), kinds(KDs)),
        (   outcome_query(Adapter, Req, Resp)
        ->  ingest_kinds(Conds, Kinds, Resp, Verdict)
        ;   Verdict = no_response
        )
    ;   Verdict = no_outcomes
    ).

%! condition_kind_of(?Key, ?Condition, ?Kind) is nondet.
%  From the loaded kind store: key(P, O), a live condition, and its L3 kind.
condition_kind_of(key(P, O), C, K) :-
    kind_oracle_response(kinds(P, O), Pairs),
    member(C-K, Pairs).

%! outcome_refinement(?Key, ?Specific, ?Generic) is nondet.
%  From the loaded refinement store: key(P, O), the specific state, and the generic
%  registry state it refines (or unclassified).
outcome_refinement(key(P, O), S, G) :-
    refinement_oracle_response(refine(P, O), Pairs),
    member(S-G, Pairs).

%! surface_outcomes(+Action, -Outcomes) is det.
%  The outcome space the failure surface is measured over. Registry outcomes by
%  default; when refinement links are loaded for the action's key, its validated
%  specific outcomes REPLACE the generic outcomes they refine (generic outcomes
%  with no refinement stay), so a generic facet is never double-counted.
surface_outcomes(Action, Outcomes) :-
    Action = action(_, P, _, _, O, _, _),
    registry_outcomes(Action, ROs),
    (   refinement_oracle_response(refine(P, O), Pairs),
        outcome_oracle_response(key(P, O), Raw),
        ingest_outcome_response(Action, outcome_response(outcomes(Raw)), ingested(LOs)),
        findall(S, member(outcome(S, _, _, _), LOs), Specific),
        findall(G, member(outcome(G, _, _, _), ROs), Generic),
        ingest_refinements(Specific, Generic, refine_response(refines(Pairs)), ingested(_))
    ->  findall(G, ( member(_-G, Pairs), G \== unclassified ), Refined),
        exclude(refined_generic(Refined), ROs, Kept),
        append(Kept, LOs, Outcomes)
    ;   Outcomes = ROs
    ).

refined_generic(Refined, outcome(S, _, _, _)) :- memberchk(S, Refined).

% ===========================================================================
% 3. Structured processes: actions, outcome gates, handled states
% ===========================================================================

%! all_actions(+Structured, -Actions) is det.
%  Every distinct action/7 in the structured list, including every arm of every
%  exclusive_branch/2. A handler shared by several arms is counted once.
all_actions(Structured, Actions) :-
    phrase(walk_actions(Structured), Raw),
    list_to_set(Raw, Actions).

walk_actions([]) --> [].
walk_actions([A | Rest]) -->
    (   { A = action(_, _, _, _, _, _, _) } -> [A]
    ;   { A = exclusive_branch(_, Arms) } -> walk_arms(Arms)
    ;   []
    ),
    walk_actions(Rest).

walk_arms([]) --> [].
walk_arms([arm(_, Acts) | Arms]) --> walk_actions(Acts), walk_arms(Arms).

%! handled_states(+Structured, +StepId, -States) is det.
%  The alternative outcomes of StepId the process already handles (the
%  non-primary arm labels of its outcome gate).
handled_states(Structured, StepId, States) :-
    (   find_gate(Structured, outcome_gate(StepId), Arms)
    ->  findall(L, ( member(arm(L, _), Arms), L \== intended ), States)
    ;   States = []
    ).

find_gate([exclusive_branch(G, Arms) | _], G, Arms) :- !.
find_gate([exclusive_branch(_, Arms) | _], G, Found) :-
    member(arm(_, Acts), Arms), find_gate(Acts, G, Found), !.
find_gate([_ | Rest], G, Arms) :- find_gate(Rest, G, Arms).

find_action(Structured, Id, Action) :-
    all_actions(Structured, Acts),
    memberchk(action(Id, P, A, T, O, Aux, R), Acts),
    Action = action(Id, P, A, T, O, Aux, R).

% ===========================================================================
% 4. Detect + classify
% ===========================================================================

%! outcome_deviations(+Structured, +Trace, -Deviations) is det.
%  Trace = [observed(Run, StepId, Result), ...]. Deviations, sorted by step and
%  state: deviation(StepId, Object, State, Count) for every observed result that
%  differs from the step's declared Result and is NOT already handled by an arm.
outcome_deviations(Structured, Trace, Deviations) :-
    findall(StepId-Obj-State,
            ( member(observed(_, StepId, Observed), Trace),
              unhandled_observation(Structured, StepId, Observed, Obj, State) ),
            Keys),
    msort(Keys, Sorted),
    clumped_pairs(Sorted, Deviations).

unhandled_observation(Structured, StepId, Observed, Obj, State) :-
    result_state(Observed, Obj, State),
    (   find_action(Structured, StepId, action(_, _, _, _, _, _, R))
    ->  R \== Observed,
        handled_states(Structured, StepId, Handled),
        \+ memberchk(State, Handled)
    ;   true                                   % unknown step: always surprising
    ).

clumped_pairs([], []).
clumped_pairs([K | Ks], [deviation(S, O, St, N) | Ds]) :-
    K = S-O-St,
    take_same(Ks, K, 1, N, Rest),
    clumped_pairs(Rest, Ds).

take_same([K | Ks], K, N0, N, Rest) :- !, N1 is N0 + 1, take_same(Ks, K, N1, N, Rest).
take_same(Rest, _, N, N, Rest).

%! classify_deviation(+Structured, +Deviation, +Adapter, -Class) is det.
%  Class = new_symmetry(outcome(State, Condition, Handling, Provenance))
%        | anomaly(Why)   Why ∈ {unknown_step, object_mismatch, unexplained}.
%  Provenance is registry | llm for an exact name match, and
%  matched(Method, CanonicalState, registry | llm) when the observed name was
%  matched to a known outcome by a different name (P14-B2) — never silently.
%  Order: registry (exact, then lexical); only if unresolved, the LLM outcome
%  analysis (exact, then lexical over registry + LLM outcomes); only if still
%  unresolved, the constrained LLM match choice; otherwise an anomaly.
classify_deviation(Structured, deviation(StepId, Obj, State, _N), Adapter, Class) :-
    (   \+ find_action(Structured, StepId, _)
    ->  Class = anomaly(unknown_step)
    ;   find_action(Structured, StepId, Action),
        Action = action(_, _, _, _, O, _, _),
        (   Obj \== O
        ->  Class = anomaly(object_mismatch)
        ;   registry_outcomes(Action, ROs),
            match_observed_state(Action, State, ROs, adapter(none), R1),
            R1 \= none(_)
        ->  match_class(State, R1, Class)
        ;   registry_outcomes(Action, ROs),
            (   analyse_action_outcomes(Action, Adapter, ingested(LOs)) -> true ; LOs = [] ),
            append(ROs, LOs, All),
            match_observed_state(Action, State, All, Adapter, R2),
            R2 \= none(_)
        ->  match_class(State, R2, Class)
        ;   Class = anomaly(unexplained)
        )
    ).

match_class(State, exact(outcome(State, C, H, P)), new_symmetry(outcome(State, C, H, P))).
match_class(State, matched(M, outcome(Canon, C, H, P)),
            new_symmetry(outcome(State, C, H, matched(M, Canon, P)))).

%! sibling_precedent(+Pattern, +State, -Domains) is det.
%  The analogy route: corpus processes that already carry this outcome — an
%  action of the same pattern whose Result state is State, or an
%  exclusive_branch arm labelled State. [] = sibling-free.
sibling_precedent(Pattern, State, Domains) :-
    findall(D,
            ( available_process(D),
              catch(process_structured_actions(D, SA), _, fail),
              (   all_actions(SA, Acts),
                  member(action(_, Pattern, _, _, _, _, R), Acts),
                  result_state(R, _, State)
              ;   find_arm_label(SA, State)
              ) ),
            Ds),
    sort(Ds, Domains).

find_arm_label([exclusive_branch(_, Arms) | _], L) :- memberchk(arm(L, _), Arms), !.
find_arm_label([exclusive_branch(_, Arms) | _], L) :-
    member(arm(_, Acts), Arms), find_arm_label(Acts, L), !.
find_arm_label([_ | Rest], L) :- find_arm_label(Rest, L).

%! unhandled_outcomes(+Structured, -Facets) is det.
%  The static failure surface (registry outcome space): facet(StepId, State,
%  Condition, Handling) for every registered alternative outcome of every action
%  that no arm handles. Ordered by action walk order, then registry order.
unhandled_outcomes(Structured, Facets) :-
    all_actions(Structured, Acts),
    findall(facet(Id, S, C, H),
            ( member(A, Acts), A = action(Id, _, _, _, _, _, _),
              surface_outcomes(A, Os),
              handled_states(Structured, Id, Handled),
              member(outcome(S, C, H, _), Os),
              \+ memberchk(S, Handled) ),
            Facets).

% ===========================================================================
% 5. Extend: check step + outcome gate with a handling arm
% ===========================================================================

%! extend_process(+Structured, +StepId, +Outcome, +Options, -Extended) is semidet.
%  Fails if StepId is absent or the outcome is already handled.
%  Options: handlers(per_branch) (default) | handlers(shared) — shared mode routes
%  notify/escalate/abort for the same actor to ONE shared exception handler
%  (the same action terms in every arm), instead of a fresh handler per branch.
extend_process(Structured, StepId, outcome(State, Cond, Handling, _Prov), Options, Extended) :-
    find_action(Structured, StepId, Action),
    handled_states(Structured, StepId, Handled),
    \+ memberchk(State, Handled),
    check_step(Action, Cond, Check),
    all_actions(Structured, Existing),
    ( memberchk(Check, Existing) -> Checks = [] ; Checks = [Check] ),
    handler_actions(Action, State, Handling, Options, Handler),
    extend_list(Structured, StepId, Checks, arm(State, Handler), Extended, Done),
    Done == true.

extend_list([], _, _, _, [], false).
extend_list([A | Rest], StepId, Check, Arm, Out, Done) :-
    (   A = action(StepId, _, _, _, _, _, _)
    ->  (   Rest = [exclusive_branch(outcome_gate(StepId), Arms0) | After]
        ->  append(Arms0, [Arm], Arms),
            Gate = exclusive_branch(outcome_gate(StepId), Arms)
        ;   After = Rest,
            Gate = exclusive_branch(outcome_gate(StepId), [arm(intended, []), Arm])
        ),
        append(Check, [A, Gate | After], Out),
        Done = true
    ;   A = exclusive_branch(G, Arms0)
    ->  extend_arms(Arms0, StepId, Check, Arm, Arms, D1),
        (   D1 == true
        ->  Out = [exclusive_branch(G, Arms) | Rest], Done = true
        ;   Out = [A | Out1], extend_list(Rest, StepId, Check, Arm, Out1, Done)
        )
    ;   Out = [A | Out1],
        extend_list(Rest, StepId, Check, Arm, Out1, Done)
    ).

extend_arms([], _, _, _, [], false).
extend_arms([arm(L, Acts) | Arms], StepId, Check, Arm, Out, Done) :-
    extend_list(Acts, StepId, Check, Arm, Acts1, D1),
    (   D1 == true
    ->  Out = [arm(L, Acts1) | Arms], Done = true
    ;   Out = [arm(L, Acts) | Out1],
        extend_arms(Arms, StepId, Check, Arm, Out1, Done)
    ).

%! check_step(+Action, +Cond, -Check) is det.
%  A review of the condition before the action. A creation action reviews its
%  input (Aux) — its own object does not exist yet.
check_step(action(Id, P, A, T, O, Aux, _), Cond, action(CId, review, A, T, CO, Aux, CR)) :-
    atomic_list_concat([Id, chk, Cond], '_', CId),
    (   verb_pattern(P, creation) -> CO = Aux ; CO = O ),
    atomic_list_concat([CO, ':', Cond, '_checked'], CR).

%! handler_actions(+Action, +State, +Handling, +Options, -Actions) is det.
handler_actions(action(Id, P, A, T, O, Aux, R), State, retry, _, [H1]) :- !,
    result_state(R, _, Int),
    hid(Id, State, 1, I1),
    atomic_list_concat([O, ':', Int, '_on_retry'], R1),
    H1 = action(I1, P, A, T, O, Aux, R1).
handler_actions(action(Id, P, A, T, O, Aux, R), State, correct, _, [H1, H2]) :- !,
    result_state(R, _, Int),
    source_object(action(Id, P, A, T, O, Aux, R), Src),
    atomic_list_concat([O, State, correction], '_', Corr),
    hid(Id, State, 1, I1), hid(Id, State, 2, I2),
    atomic_list_concat([Corr, ':generated'], R1),
    atomic_list_concat([O, ':', Int, '_after_correction'], R2),
    H1 = action(I1, generate, A, T, Corr, Src, R1),
    H2 = action(I2, P, A, T, O, Aux, R2).
handler_actions(action(_, _, A, T, _, _, _), _State, Handling, Options, [H1, H2]) :-
    memberchk(handlers(shared), Options), !,
    atomic_list_concat([A, exception, Handling], '_', Exc),
    atomic_list_concat([A, exh, Handling, 1], '_', I1),
    atomic_list_concat([A, exh, Handling, 2], '_', I2),
    atomic_list_concat([Exc, ':generated'], R1),
    atomic_list_concat([Exc, ':recorded'], R2),
    H1 = action(I1, generate, A, T, Exc, A, R1),
    H2 = action(I2, record, A, T, Exc, A, R2).
handler_actions(Action, State, Handling, _, Handler) :-
    memberchk(Handling, [notify, escalate]), !,
    Action = action(Id, _, A, T, O, _, _),
    source_object(Action, Src),
    ( Handling == notify -> Kind = notice ; Kind = escalation ),
    atomic_list_concat([O, State, Kind], '_', Obj),
    hid(Id, State, 1, I1), hid(Id, State, 2, I2),
    atomic_list_concat([Obj, ':generated'], R1),
    atomic_list_concat([Obj, ':recorded'], R2),
    Handler = [action(I1, generate, A, T, Obj, Src, R1),
               action(I2, record,   A, T, Obj, A,   R2)].
handler_actions(Action, State, abort, _, [action(I1, record, A, T, Src, A, R1)]) :-
    Action = action(Id, _, A, T, _, _, _),
    source_object(Action, Src),
    hid(Id, State, 1, I1),
    atomic_list_concat([Src, ':closed_after_', State], R1).

source_object(action(_, P, _, _, O, Aux, _), Src) :-
    ( verb_pattern(P, creation) -> Src = Aux ; Src = O ).

hid(StepId, State, N, Id) :- atomic_list_concat([StepId, State, h, N], '_', Id).

% ===========================================================================
% 6. Verify (sandbox) and the outcome free energy
% ===========================================================================

%! verify_extension(+Structured, +Extended, +StepId-State, -Verdict) is det.
%  verified(paths(Primary, Alternative)) | refuted(Why).
verify_extension(Structured, Extended, StepId-State, Verdict) :-
    flatten_process_actions(Structured, P0),
    flatten_process_actions(Extended, P1),
    (   \+ primary_is_original_plus_checks(P0, P1)
    ->  Verdict = refuted(primary_path_changed)
    ;   \+ append(_, [action(StepId, _, _, _, _, _, _) | _], P1)
    ->  Verdict = refuted(step_not_on_primary_path)
    ;   find_gate(Extended, outcome_gate(StepId), Arms),
        memberchk(arm(State, Handler), Arms),
        append(Before, [Step | After], P1),
        Step = action(StepId, _, _, _, _, _, _), !,
        find_action(Extended, StepId, action(_, _, _, _, _, _, _)),
        arm_handling(Handler, Rejoins),
        (   Rejoins == true
        ->  append([Before, [Step], Handler, After], Alt)
        ;   append([Before, [Step], Handler], Alt)
        ),
        (   bridges(P1, N1), N1 > 0
        ->  Verdict = refuted(introduces_bridges(primary, N1))
        ;   bridges(Alt, N2), N2 > 0
        ->  Verdict = refuted(introduces_bridges(alternative, N2))
        ;   Verdict = verified(paths(P1, Alt))
        )
    ).

%  A handler rejoins the process iff it ends by repeating the gated action
%  (retry / correct); the record-based handlers end the path.
arm_handling(Handler, Rejoins) :-
    last(Handler, action(_, P, _, _, _, _, _)),
    ( P == record -> Rejoins = false ; Rejoins = true ).

primary_is_original_plus_checks(P0, P1) :-
    exclude(is_check_step, P1, Stripped),
    exclude(is_check_step, P0, Orig),
    Stripped == Orig.

is_check_step(action(Id, review, _, _, _, _, R)) :-
    sub_atom(Id, _, _, _, '_chk_'),
    sub_atom(R, _, _, 0, '_checked').

bridges(Actions, N) :-
    repair_process(Actions, Repaired),
    length(Actions, N0), length(Repaired, N1),
    N is N1 - N0.

%! outcome_free_energy(+Structured, +Trace, -FE) is det.
%  FE = fe(F, complexity(C), surprise(S)); F = C + S (see module header).
outcome_free_energy(Structured, Trace, fe(F, complexity(C), surprise(S))) :-
    absorbed_conditions(Structured, C),
    outcome_deviations(Structured, Trace, Devs),
    aggregate_all(sum(N), member(deviation(_, _, _, N), Devs), S),
    F is C + S.

absorbed_conditions(Structured, C) :-
    phrase(walk_gates(Structured), Gates),
    aggregate_all(count,
                  ( member(exclusive_branch(outcome_gate(_), Arms), Gates),
                    member(arm(L, _), Arms), L \== intended ),
                  C).

walk_gates([]) --> [].
walk_gates([A | Rest]) -->
    (   { A = exclusive_branch(_, Arms) }
    ->  [A], walk_gate_arms(Arms)
    ;   []
    ),
    walk_gates(Rest).
walk_gate_arms([]) --> [].
walk_gate_arms([arm(_, Acts) | Arms]) --> walk_gates(Acts), walk_gate_arms(Arms).

% ===========================================================================
% 7. The discovery loop (read-only: returns a report, asserts nothing)
% ===========================================================================

%! discover_outcome_conditions(+Domain, +Structured, +Trace, +Adapter, -Report) is det.
%  Report = outcome_report(Domain, Final, Findings, FE0, FE1). Each finding is
%  finding(StepId, Object, State, Count, Class, Decision, Precedent) where
%  Decision ∈ adopted(Condition) | not_adopted(Why) | routed(assumption_audit, _)
%  and Precedent ∈ sibling_free | precedent(Domains) | n_a.
discover_outcome_conditions(Domain, Structured, Trace, Adapter, Report) :-
    outcome_free_energy(Structured, Trace, FE0),
    outcome_deviations(Structured, Trace, Devs),
    foldl(discover_one(Domain, Trace, Adapter), Devs, Findings, Structured, Final),
    outcome_free_energy(Final, Trace, FE1),
    Report = outcome_report(Domain, Final, Findings, FE0, FE1).

discover_one(Domain, Trace, Adapter, Dev, Finding, S0, S1) :-
    Dev = deviation(StepId, Obj, State, N),
    classify_deviation(S0, Dev, Adapter, Class),
    (   Class = new_symmetry(Outcome)
    ->  find_action(S0, StepId, action(_, P, _, _, _, _, _)),
        sibling_precedent(P, State, Domains),
        ( Domains == [] -> Prec = sibling_free ; Prec = precedent(Domains) ),
        decide(S0, StepId, Outcome, Trace, Decision, S1)
    ;   Class = anomaly(Why),
        Prec = n_a,
        Decision = routed(assumption_audit,
                          hidden_assumption_candidate(Domain, StepId, Obj, State, Why)),
        S1 = S0
    ),
    Finding = finding(StepId, Obj, State, N, Class, Decision, Prec).

decide(S0, StepId, Outcome, Trace, Decision, S1) :-
    Outcome = outcome(State, Cond, _, _),
    (   extend_process(S0, StepId, Outcome, [], Ext)
    ->  verify_extension(S0, Ext, StepId-State, V),
        (   V = verified(_)
        ->  outcome_free_energy(S0, Trace, fe(F0, _, _)),
            outcome_free_energy(Ext, Trace, fe(F1, _, _)),
            (   F1 < F0
            ->  Decision = adopted(Cond), S1 = Ext
            ;   Decision = not_adopted(insufficient_evidence(F0, F1)), S1 = S0
            )
        ;   Decision = not_adopted(V), S1 = S0
        )
    ;   Decision = not_adopted(extension_failed), S1 = S0
    ).

% ===========================================================================
% 8. Human-gated proposals
% ===========================================================================

%! outcome_amendments(+Domain, +Report, -Amendments) is det.
outcome_amendments(Domain, outcome_report(_, _, Findings, _, _), Amendments) :-
    findall(proposed_amendment(Id, outcome_condition,
                add_outcome_condition(Domain, StepId, Cond, State, Handling),
                provenance(outcome_symmetry,
                           evidence(observed(N), source(Prov), Prec),
                           Justification)),
            ( member(finding(StepId, Obj, State, N, new_symmetry(outcome(State, Cond, Handling, Prov)),
                             adopted(Cond), Prec), Findings),
              atomic_list_concat([oc, Domain, StepId, State], '__', Id),
              format(atom(Justification),
                     'Step ~w of ~w was observed ~w times to leave ~w as ~w instead of its intended result. This is the same action under an undeclared condition (~w false). Declare the condition: check ~w before the step and handle ~w by ~w.',
                     [StepId, Domain, N, Obj, State, Cond, Cond, State, Handling]) ),
            Amendments).

%! write_outcome_amendments(+Amendments, +File) is det.  Idempotent append.
write_outcome_amendments(Amendments, File) :-
    (   exists_file(File)
    ->  setup_call_cleanup(open(File, read, In), read_amendment_ids(In, Existing), close(In))
    ;   Existing = []
    ),
    exclude(amendment_present(Existing), Amendments, New),
    (   New == [] -> true
    ;   setup_call_cleanup(open(File, append, S),
                           forall(member(A, New), format(S, '~q.~n', [A])),
                           close(S))
    ).

amendment_present(Existing, proposed_amendment(Id, _, _, _)) :- memberchk(Id, Existing).

read_amendment_ids(In, Ids) :-
    read_term(In, T, []),
    (   T == end_of_file -> Ids = []
    ;   ( T = proposed_amendment(Id, _, _, _) -> Ids = [Id | Rest] ; Ids = Rest ),
        read_amendment_ids(In, Rest)
    ).

% ===========================================================================
% 9. Non-mutation invariant + reporting
% ===========================================================================

%! outcome_symmetry_snapshot(-Snapshot) is det.
%  The shared ontology/corpus stores; this module's own outcome oracle is
%  deliberately excluded (populating it is its purpose).
outcome_symmetry_snapshot(counts(OS, SP)) :-
    aggregate_all(count, process_model:object_sequence(_, _, _, _), OS),
    aggregate_all(count, step_pp(_, _, _), SP).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T, _).

%! print_outcome_discovery_report(+Report) is det.
print_outcome_discovery_report(outcome_report(Domain, _, Findings, FE0, FE1)) :-
    format("OUTCOME-SYMMETRY DISCOVERY — ~w~n", [Domain]),
    forall(member(finding(StepId, Obj, State, N, Class, Decision, Prec), Findings),
           format("  ~w  ~w:~w  x~w~n      class=~q~n      decision=~q~n      precedent=~q~n",
                  [StepId, Obj, State, N, Class, Decision, Prec])),
    format("  F before: ~q~n  F after:  ~q~n", [FE0, FE1]).

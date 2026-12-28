% outcome_matching.pl — outcome-state matching (Phase XIV / P14-B2, W5-K)
%
% docs/sempl_next_steps.md "Phase XIV", P14-B2. The live capture (P14-B) showed
% that real outcome names do not share a vocabulary: the model says
% `payment_rejected` where the seeded trace says `rejected_by_bank`, and none of
% its 1,152 states coincides with a generic registry state. Exact-name matching is
% therefore too brittle. This module supplies the two missing links, as PURE,
% deterministic logic (no store, no network — the LLM round-trips are made by
% outcome_symmetry.pl, which records them for replay):
%
%   1. MATCHING an observed state to one of an action's known outcomes, in order:
%        exact name -> lexical normalisation -> an LLM choice CONSTRAINED to the
%        listed outcomes or `none` (boundary-validated here).
%      Lexical matching is deliberately conservative: content tokens are stemmed,
%      tokens that cannot discriminate (the object's own name, the intended state,
%      stopwords) are removed, and a match needs a UNIQUE best candidate sharing at
%      least one content token. A tie is never broken lexically.
%   2. REFINEMENT links from each specific (LLM) outcome to the generic registry
%      outcome it is a case of, or `unclassified` — also an LLM choice constrained
%      to the listed generic outcomes, boundary-validated here.
%
% Exported predicates:
%   outcome_tokens/2         +State, -Stems
%   content_tokens/3         +Action, +State, -Stems   (non-discriminating removed)
%   lexical_match/4          +Action, +Observed, +Candidates, -Outcome
%   match_prompt/2           +MatchRequest, -Prompt
%   ingest_match_choice/3    +Candidates, +Raw, -Verdict
%   parse_choice_text/2      +Text, -Atom
%   refine_prompt/2          +RefineRequest, -Prompt
%   ingest_refinements/4     +Specific, +Generic, +Raw, -Verdict
%   parse_refines_text/2     +Text, -Term
%   kinds_prompt/2           +KindsRequest, -Prompt          (Phase XVIII / S-1)
%   ingest_kinds/4           +Conditions, +Kinds, +Raw, -Verdict
%   parse_kinds_text/2       +Text, -Term

:- module(outcome_matching, [
    outcome_tokens/2,
    content_tokens/3,
    lexical_match/4,
    match_prompt/2,
    ingest_match_choice/3,
    parse_choice_text/2,
    refine_prompt/2,
    ingest_refinements/4,
    parse_refines_text/2,
    kinds_prompt/2,
    ingest_kinds/4,
    parse_kinds_text/2
]).

:- use_module(library(lists)).
:- use_module(library(apply)).

% ===========================================================================
% 1. Lexical normalisation
% ===========================================================================

%! outcome_tokens(+State, -Stems) is det.
%  Split on '_', stem each token, drop stopwords; result sorted, duplicates removed.
outcome_tokens(State, Stems) :-
    atomic_list_concat(Parts, '_', State),
    exclude(==(''), Parts, Parts1),
    exclude(stopword, Parts1, Words),
    maplist(stem, Words, Stems0),
    sort(Stems0, Stems).

stopword(W) :- memberchk(W, [a, an, the, by, to, of, for, from, at, in, on, as,
                             and, or, not, is, was, be, been, with, into, after]).

%! stem(+Word, -Stem) is det.
%  A small, CONSISTENT stemmer: both sides of a comparison go through it, so it
%  needs agreement, not linguistic correctness.
stem(W, S) :- irregular(W, S0), !, S = S0.
stem(W, S) :-
    atom_length(W, L),
    (   suffix(W, ies, B), L >= 5 -> atom_concat(B, y, S1)
    ;   suffix(W, ied, B), L >= 5 -> atom_concat(B, y, S1)
    ;   suffix(W, ing, B), L >= 6 -> S1 = B
    ;   suffix(W, ed, B),  L >= 5 -> S1 = B
    ;   suffix(W, ion, B), L >= 7 -> S1 = B
    ;   suffix(W, s, B),   L >= 4, \+ suffix(W, ss, _) -> S1 = B
    ;   S1 = W
    ),
    (   suffix(S1, e, B2), atom_length(S1, L1), L1 >= 4 -> S = B2 ; S = S1 ).

suffix(W, Suf, Base) :- atom_concat(Base, Suf, W), Base \== ''.

irregular(sent, send).
irregular(lost, lose).
irregular(paid, pay).
irregular(held, hold).
irregular(sold, sell).
irregular(made, make).
irregular(done, do).
irregular(gone, go).

%! content_tokens(+Action, +State, -Stems) is det.
%  Tokens of State minus those that cannot tell outcomes of THIS action apart:
%  the tokens of the action's object name, of its intended state, and polarity
%  words that say only THAT something went wrong, not WHICH situation it is.
content_tokens(action(_, _, _, _, O, _, R), State, Stems) :-
    outcome_tokens(State, All),
    outcome_tokens(O, ObjT),
    (   sub_atom(R, B, 1, _, ':') -> B1 is B + 1, sub_atom(R, B1, _, 0, Int) ; Int = R ),
    outcome_tokens(Int, IntT),
    subtract(All, ObjT, T1),
    subtract(T1, IntT, T2),
    exclude(polarity_token, T2, Stems).

%  Stems of words that mark failure without identifying it.
polarity_token(T) :- memberchk(T, [miss, wrong, fail, error, invalid, incorrect, bad]).

%! lexical_match(+Action, +Observed, +Candidates, -Outcome) is semidet.
%  Candidates are outcome(State, Cond, Handling, Prov) terms. Succeeds with the
%  UNIQUE candidate sharing the most (>= 1) content tokens with Observed; fails on
%  no overlap or a tie.
lexical_match(Action, Observed, Candidates, Outcome) :-
    content_tokens(Action, Observed, OT),
    OT \== [],
    findall(N-O,
            ( member(O, Candidates), O = outcome(S, _, _, _), S \== Observed,
              content_tokens(Action, S, ST),
              intersection(OT, ST, Shared), length(Shared, N), N >= 1 ),
            Scored),
    Scored \== [],
    keysort(Scored, Asc), reverse(Asc, [Best-Outcome | Rest]),
    \+ memberchk(Best-_, Rest).

% ===========================================================================
% 2. Constrained LLM choice: match an observed state to a listed outcome
% ===========================================================================

%! match_prompt(+Request, -Prompt) is det.
%  Request = match_request(Action, observed(State), candidates(States)).
match_prompt(match_request(action(_, P, A, T, O, Aux, R), observed(State), candidates(Cs)), Prompt) :-
    format(atom(Prompt),
'An action was performed and its result was observed.\n\c
Action: actor `~w`, using tool `~w`, performs `~w` on object `~w` (counterpart or input: `~w`).\n\c
Intended result: `~w`.\n\c
Observed result for `~w`: `~w`.\n\c
Known possible results of this action: ~w.\n\c
Which ONE known result is the observed result the same situation as (a different\n\c
name for the same thing)? If none of them is the same situation, answer none.\n\c
Reply with EXACTLY one atom from the list above, or none, and nothing else.',
           [A, T, P, O, Aux, R, O, State, Cs]).

%! parse_choice_text(+Text, -Atom) is semidet.
%  The reply's single atom: surrounding whitespace, quotes, backticks and a final
%  full stop are stripped; anything else (a sentence, a term) fails.
parse_choice_text(Text, Atom) :-
    ( string(Text) -> S0 = Text ; atom_string(Text, S0) ),
    split_string(S0, "", " \t\n\r`'\".", [S1]),
    string_lower(S1, S2),
    S2 \== "",
    string_codes(S2, Cs),
    forall(member(C, Cs), ( code_type(C, lower) ; code_type(C, digit) ; C =:= 0'_ )),
    atom_string(Atom, S2).

%! ingest_match_choice(+Candidates, +Raw, -Verdict) is det.
%  Raw = match_response(choice(X)). Verdict = matched(X) | none | rejected(Why).
ingest_match_choice(Candidates, Raw, Verdict) :-
    (   Raw = match_response(choice(X)), atom(X)
    ->  (   X == none -> Verdict = none
        ;   memberchk(X, Candidates) -> Verdict = matched(X)
        ;   Verdict = rejected(not_a_candidate(X))
        )
    ;   Verdict = rejected(malformed_response)
    ).

% ===========================================================================
% 3. Refinement links: specific outcome -> generic registry outcome
% ===========================================================================

%! refine_prompt(+Request, -Prompt) is det.
%  Request = refine_request(Action, specific(States), generic(States)).
refine_prompt(refine_request(action(_, P, A, T, O, Aux, R), specific(Ss), generic(Gs)), Prompt) :-
    format(atom(Prompt),
'An action has generic possible failure results and more specific ones.\n\c
Action: actor `~w`, using tool `~w`, performs `~w` on object `~w` (counterpart or input: `~w`).\n\c
Intended result: `~w`.\n\c
Generic failure results: ~w.\n\c
Specific failure results: ~w.\n\c
For EACH specific result, name the ONE generic result it is a particular case of,\n\c
or unclassified if it is a case of none of them.\n\c
Reply with EXACTLY one Prolog term refines([Specific-Generic, ...]) listing every\n\c
specific result once, and nothing else.',
           [A, T, P, O, Aux, R, Gs, Ss]).

%! parse_refines_text(+Text, -Term) is semidet.
parse_refines_text(Text, Term) :-
    ( string(Text) -> S = Text ; atom_string(Text, S) ),
    sub_string(S, B, _, _, "refines("), !,
    sub_string(S, B, _, 0, Tail0),
    findall(I, sub_string(Tail0, I, 1, _, ")"), Is), last(Is, Last),
    Len is Last + 1, sub_string(Tail0, 0, Len, _, Tail),
    catch(term_string(Term, Tail), _, fail),
    Term = refines(_).

%! ingest_refinements(+Specific, +Generic, +Raw, -Verdict) is det.
%  Raw = refine_response(refines(Pairs)). Every specific state exactly once, every
%  target a listed generic state or `unclassified`; one bad pair rejects all.
ingest_refinements(Specific, Generic, Raw, Verdict) :-
    (   Raw = refine_response(refines(Pairs)), is_list(Pairs)
    ->  (   maplist(valid_pair(Specific, Generic), Pairs)
        ->  pairs_keys(Pairs, Ks), msort(Ks, SKs), msort(Specific, SS),
            (   SKs == SS
            ->  Verdict = ingested(Pairs)
            ;   Verdict = rejected(specific_set_mismatch)
            )
        ;   member(Bad, Pairs), \+ valid_pair(Specific, Generic, Bad)
        ->  Verdict = rejected(bad_pair(Bad))
        ;   Verdict = rejected(malformed_response)
        )
    ;   Verdict = rejected(malformed_response)
    ).

valid_pair(Specific, Generic, S-G) :-
    atom(S), atom(G),
    memberchk(S, Specific),
    ( G == unclassified -> true ; memberchk(G, Generic) ).

% ===========================================================================
% 4. Condition kinds (Phase XVIII / S-1): type each condition with one L3 kind
% ===========================================================================

%! kinds_prompt(+Request, -Prompt) is det.
%  Request = kinds_request(Action, conditions(Conds), kinds(Kind-Definition pairs)).
kinds_prompt(kinds_request(action(_, P, A, T, O, Aux, R), conditions(Cs), kinds(KDs)), Prompt) :-
    findall(Line, ( member(K-D, KDs), format(atom(Line), '  ~w: ~w', [K, D]) ), Lines),
    atomic_list_concat(Lines, '\n', KindText),
    format(atom(Prompt),
'Each condition below is a precondition whose failure makes an action go wrong.\n\c
Action: actor `~w`, using tool `~w`, performs `~w` on object `~w` (counterpart or input: `~w`).\n\c
Intended result: `~w`.\n\c
Conditions: ~w.\n\c
Kinds of precondition:\n~w\n\c
For EACH condition, name the ONE kind it is, or unclassified if it is none of them.\n\c
Reply with EXACTLY one Prolog term kinds([Condition-Kind, ...]) listing every\n\c
condition once, and nothing else.',
           [A, T, P, O, Aux, R, Cs, KindText]).

%! parse_kinds_text(+Text, -Term) is semidet.
parse_kinds_text(Text, Term) :-
    ( string(Text) -> S = Text ; atom_string(Text, S) ),
    sub_string(S, B, _, _, "kinds("), !,
    sub_string(S, B, _, 0, Tail0),
    findall(I, sub_string(Tail0, I, 1, _, ")"), Is), last(Is, Last),
    Len is Last + 1, sub_string(Tail0, 0, Len, _, Tail),
    catch(term_string(Term, Tail), _, fail),
    Term = kinds(_).

%! ingest_kinds(+Conditions, +Kinds, +Raw, -Verdict) is det.
%  Raw = kinds_response(kinds(Pairs)). Same strict discipline as refinements:
%  every condition exactly once; every kind listed or `unclassified`.
ingest_kinds(Conditions, Kinds, kinds_response(kinds(Pairs)), Verdict) :- !,
    ingest_refinements(Conditions, Kinds, refine_response(refines(Pairs)), Verdict).
ingest_kinds(_, _, _, rejected(malformed_response)).

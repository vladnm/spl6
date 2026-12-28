% test_outcome_matching.pl — Phase XIV / P14-B2 regression suite
%
% Verifies src/outcome_matching.pl and the matching path of src/outcome_symmetry.pl:
% an observed state is matched to a known outcome by exact name, then lexical
% normalisation, then an LLM choice constrained to the listed outcomes or `none`;
% refinement links tie specific (live) outcomes to the generic registry outcome
% they refine. LLM answers are REPLAYED from the live capture
% (tests/fixtures/outcome_symmetry/live_accounting/{outcomes,matches,refinements}.pl,
% claude-sonnet-5, 2026-10-07) — no network. Standalone:
%   swipl -q -g "consult('tests/test_outcome_matching'),(run_outcome_matching_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_outcome_matching, [run_outcome_matching_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(outcome_matching)).
:- use_module(sempl(outcome_symmetry)).
:- use_module('../scripts/outcome_capture', [match_candidates/4]).
:- use_module('../scripts/outcome_live_report', [refinement_stats/1, refined_suite_surface/2,
                                                 refinement_stats/2, refined_suite_surface/3]).

:- dynamic fixture_dir/1.
:- ( prolog_load_context(directory, D)
   -> retractall(fixture_dir(_)), assertz(fixture_dir(D))
   ;  true ).

fixture(Rel, F) :-
    fixture_dir(D),
    atomic_list_concat([D, '/fixtures/outcome_symmetry/', Rel], F).

load_live :-
    clear_outcome_oracle,
    forall(member(N, ['live_accounting/outcomes.pl', 'live_accounting/matches.pl',
                      'live_accounting/refinements.pl']),
           ( fixture(N, F), ( exists_file(F) -> load_outcome_oracle_fixture(F) ; true ) )).

cases(Cs) :-
    fixture('matching_benchmark.pl', F),
    setup_call_cleanup(open(F, read, S), read_terms(S, Cs), close(S)).
read_terms(S, Ts) :-
    read_term(S, T, []),
    ( T == end_of_file -> Ts = [] ; Ts = [T | R], read_terms(S, R) ).

%  run_case(+Case, -Predicted) — Predicted = Canonical state | none.
run_case(match_case(_, D, Step, Obs, _), Pred, Method) :-
    match_candidates(D, Step, Action, Cs),
    match_observed_state(Action, Obs, Cs, adapter(oracle), R),
    (   R = matched(Method, outcome(C, _, _, _)) -> Pred = C
    ;   R = exact(outcome(C, _, _, _)) -> Pred = C, Method = exact
    ;   Pred = none, Method = none
    ).

correct(one_of(L), P) :- memberchk(P, L).
correct(none, none).

pay(action(ex5, send, expense_system, expense_system, expense_payment, employee, 'expense_payment:sent')).

cands(States, Cs) :- findall(outcome(S, c, retry, llm), member(S, States), Cs).

run_outcome_matching_tests :- run_tests(outcome_matching).

:- begin_tests(outcome_matching).

% --- lexical normalisation --------------------------------------------------

test(stemming_is_consistent_across_inflections) :-
    outcome_tokens(rejected_by_bank, A), outcome_tokens(payment_rejected, B),
    intersection(A, B, [reject]).

test(object_and_intended_state_tokens_do_not_count) :-
    pay(P), content_tokens(P, sent_payment_late, T), T == [lat].

test(polarity_words_do_not_count_as_evidence) :-
    pay(P), content_tokens(P, amount_missing, T), T == [amount].

test(lexical_match_requires_a_unique_best_candidate) :-
    pay(P),
    cands([bank_rejected, bank_delayed], Cs),
    \+ lexical_match(P, bank_problem, Cs, _).

test(lexical_match_never_matches_on_polarity_alone) :-
    pay(P),
    cands([missing_cost_center], Cs),
    \+ lexical_match(P, exchange_rate_missing, Cs, _).

% --- boundary validation of the constrained choice --------------------------

test(choice_outside_the_list_is_rejected) :-
    ingest_match_choice([a, b], match_response(choice(c)), V),
    V == rejected(not_a_candidate(c)).

test(choice_none_is_accepted) :-
    ingest_match_choice([a, b], match_response(choice(none)), V), V == none.

test(choice_text_is_parsed_as_a_single_atom_only) :-
    parse_choice_text("  `duplicate_payment`.\n", A), A == duplicate_payment,
    \+ parse_choice_text("I think duplicate_payment", _).

test(refinements_must_cover_every_specific_state_once) :-
    ingest_refinements([s1, s2], [g1], refine_response(refines([s1-g1])), V),
    V == rejected(specific_set_mismatch).

test(refinement_target_outside_the_generic_list_is_rejected) :-
    ingest_refinements([s1], [g1], refine_response(refines([s1-made_up])), V),
    V == rejected(bad_pair(s1-made_up)).

test(refinement_may_be_unclassified) :-
    ingest_refinements([s1, s2], [g1], refine_response(refines([s1-g1, s2-unclassified])), V),
    V == ingested([s1-g1, s2-unclassified]).

% --- THE SEEDED BENCHMARK (P14-B2 acceptance), replayed ---------------------

test(seeded_benchmark_precision_and_recall_are_one) :-
    load_live, cases(Cs),
    findall(E-P, ( member(C, Cs), C = match_case(_, _, _, _, E), run_case(C, P, _) ), Rs),
    include([E-P]>>(P \== none), Rs, Made),
    include([E-P]>>correct(E, P), Made, Right),
    length(Made, NM), length(Right, NR), NM == NR,          % precision 1.0
    include([E-_]>>(E \== none), Rs, Expect), length(Expect, NE),
    NR == NE,                                               % recall 1.0
    forall(member(none-P, Rs), P == none).                  % unrelated stay unmatched

test(lexical_cases_need_no_llm_and_synonyms_do) :-
    load_live, cases(Cs),
    findall(Id-M, ( member(C, Cs), C = match_case(Id, _, _, _, _), run_case(C, _, M) ), IMs),
    findall(Id, member(Id-lexical, IMs), Lex), msort(Lex, [m01, m02, m05, m09, m10]),
    findall(Id, member(Id-llm, IMs), Llm), msort(Llm, [m03, m04, m08, m11, m13, m15]).

test(without_an_adapter_unresolved_names_stay_unmatched) :-
    load_live,
    match_candidates(expense_reimbursement, ex5, A, Cs),
    match_observed_state(A, paid_twice, Cs, adapter(none), R),
    R == none(no_analysis).

% --- refinement links (P14-B2), replayed -----------------------------------

manifest_action(Key, Action) :-
    fixture('live_accounting/manifest.pl', F),
    setup_call_cleanup(open(F, read, S), read_terms(S, Caps), close(S)),
    memberchk(capture(Key, _, Action, _, _, _, _, _, _), Caps).

test(refinement_capture_counts) :-
    refinement_stats(refinements(NK, NL, NU, _)),
    NK == 191, NL == 1146, NU == 263.

test(invented_refinement_target_is_rejected_at_use) :-
    load_live,
    manifest_action(key(send, customer_verification), A),
    refine_action_outcomes(A, adapter(oracle), V),
    V = rejected(bad_pair(_ - blocked_compliance_unclassified)).

test(refined_space_replaces_the_generic_outcomes_it_refines) :-
    load_live,
    match_candidates(expense_reimbursement, ex5, A, _),
    surface_outcomes(A, Os),
    memberchk(outcome(payment_rejected, recipient_account_invalid, correct, llm), Os),
    once(outcome_refinement(key(send, expense_payment), payment_rejected, G)),
    G \== unclassified,
    \+ memberchk(outcome(G, _, _, registry), Os).

test(rejected_refinement_falls_back_to_the_registry_space) :-
    load_live,
    manifest_action(key(send, customer_verification), A),
    surface_outcomes(A, Os),
    forall(member(outcome(_, _, _, P), Os), P == registry).

% Registry space 878 -> 1,260 after the S-6 revision added `duplicated`
% (2026-10-11); the refined space is measured on the v2 links recorded against the
% revised registry (v1 links against it give 2,755, not a meaningful pairing).
% 1,260 / 2,433 before the 2026-11-07 S-6 adoption of `unauthorized` and `late` (the
% registry space and the refined space both grow by the two classes' facets).
test(refined_suite_surface_is_locked) :-
    refined_suite_surface(v2, registry(C0, fs(V0, S0, _)), refined(C1, fs(V1, S1, _))),
    C0 = coverage(0, 1964, _), V0 == 386, S0 == 1964,
    C1 = coverage(0, 3137, _), V1 == 386, S1 == 3137.

test(v2_refinement_capture_counts) :-
    refinement_stats(v2, refinements(NK, NL, NU, ByG)),
    NK == 192, NL == 1152, NU == 306,
    memberchk(duplicated-186, ByG).

:- end_tests(outcome_matching).

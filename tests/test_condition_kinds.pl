% test_condition_kinds.pl — Phase XVIII / S-1 regression suite
%
% The L3 condition taxonomy (data/condition_kinds.pl) applied to the live
% accounting conditions: one recorded constrained-choice call per key
% (tests/fixtures/outcome_symmetry/live_accounting/kinds.pl, claude-sonnet-5,
% 2026-10-08), replayed offline through the strict ingest. Acceptance: >= 95% of
% live conditions classified. Standalone:
%   swipl -q -g "consult('tests/test_condition_kinds'),(run_condition_kinds_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_condition_kinds, [run_condition_kinds_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(outcome_matching), [ingest_kinds/4]).
:- use_module(sempl(outcome_symmetry)).
:- use_module('../scripts/outcome_live_report', [kind_stats/1, kind_stats/2]).
:- use_module(library(lists)).

run_condition_kinds_tests :- run_tests(condition_kinds).

unclassified_conditions(Us) :-
    kind_stats(_),                         % loads the live stores
    findall(C, ( kind_oracle_response(_, Ps), member(C-unclassified, Ps) ), Us).

no_repeat_marker(C) :-
    member(M, [idempot, already, duplicate, prior, existing]),
    sub_atom(C, _, _, _, M), !.

:- begin_tests(condition_kinds).

test(capture_counts_are_locked) :-
    kind_stats(kinds(NK, NRej, NC, NU, _)),
    NK == 192, NRej == 0, NC == 1149, NU == 24.

test(at_least_95_percent_of_live_conditions_are_classified) :-
    kind_stats(kinds(_, _, NC, NU, _)),
    (NC - NU) / NC >= 0.95.

test(every_kind_is_used_by_live_conditions) :-
    kind_stats(v2, kinds(_, _, _, _, ByK)),
    forall(condition_kinds:condition_kind(K, _), ( memberchk(K-N, ByK), N > 0 )).

test(live_evidence_fills_the_kinds_the_registry_lacks) :-
    kind_stats(kinds(_, _, _, _, ByK)),
    memberchk(authority-A, ByK), A >= 100,
    memberchk(timing-T, ByK), T >= 100.

test(unclassified_conditions_are_almost_all_no_repeat_checks) :-
    unclassified_conditions(Us),
    include(no_repeat_marker, Us, Rep),
    length(Us, 24), length(Rep, 22).

test(invented_kind_is_rejected) :-
    ingest_kinds([c1], [existence, validity], kinds_response(kinds([c1-mood])), V),
    V == rejected(bad_pair(c1-mood)).

test(missing_condition_is_rejected) :-
    ingest_kinds([c1, c2], [existence], kinds_response(kinds([c1-existence])), V),
    V == rejected(specific_set_mismatch).

% --- v2: after adding `uniqueness` (Phase XVIII S-6, 2026-10-11) ---------------

test(v2_typing_leaves_three_conditions_unclassified) :-
    kind_stats(v2, kinds(NK, NRej, NC, NU, ByK)),
    NK == 192, NRej == 0, NC == 1149, NU == 3,
    memberchk(uniqueness-190, ByK).

test(uniqueness_conditions_were_mostly_filed_under_validity_before) :-
    fixture_terms('kinds.pl', T1), fixture_terms('kinds_v2.pl', T2),
    findall(K1, ( member(kind_oracle_response(K, P1), T1),
                  member(kind_oracle_response(K, P2), T2),
                  member(C-K1, P1), memberchk(C-uniqueness, P2) ), From),
    msort(From, S), clumped(S, Cl),
    memberchk(validity-117, Cl), memberchk(unclassified-22, Cl).

fixture_terms(Name, Terms) :-
    module_property(test_condition_kinds, file(F)),
    file_directory_name(F, D),
    atomic_list_concat([D, '/fixtures/outcome_symmetry/live_accounting/', Name], P),
    read_file_to_terms(P, Terms, []).

:- end_tests(condition_kinds).

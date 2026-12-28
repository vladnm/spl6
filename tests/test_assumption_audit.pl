% test_assumption_audit.pl — P6-B regression suite (Phase VI, W5-B)
%
% Verifies src/assumption_audit.pl's four identification signals
% (docs/sempl_next_steps.md "Phase VI" P6-B; ../AIFramework/5-Work5_Directions.md
% §3/C1, §9 W5-B):
%   1. mus_2cycle/3 names the EXACT MUS (the two contradicting facts) on BOTH
%      of P6-A's precedent-free seeds — the acceptance bar this phase exists to
%      meet — reusing tests/test_precedent_free_benchmark.pl's exported seed
%      data as the fixture (that file was built expecting this reuse).
%   2. recurring_boundary_assumption/1 reproduces the already-measured FE-4
%      result (engine_source / engine_execution flagged boundary(gap_invisible_
%      disorder); sales is NOT flagged) — a regression lock, not a new claim.
%   3. sibling_anomaly/1 reproduces the already-measured V2a result (the sole
%      corpus gap is expense_reimbursement) — a regression lock.
%   4. l2_treated_as_l3/3 is exercised against the live corpus and locked at its
%      measured count (2026-09-30: 33 single-domain-supported pairs; re-measured
%      35 after P5-C's discovery_process self-model added two unqualified
%      object_sequence facts — attempt->verdict, verdict->failure_mode — that only
%      it exercises).
%
% Standalone (like every other Phase-VI/D0-D2/FE harness; NOT wired into
% tests/run_tests.pl for this phase):
%   swipl -q -g "consult('tests/test_assumption_audit'),(run_assumption_audit_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_assumption_audit, [run_assumption_audit_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(assumption_audit)).
:- use_module(sempl(boundary), []).
:- use_module(sempl(control_audit), []).
:- use_module('test_precedent_free_benchmark',
              [seed/1, seed_actions/2, seed_contested_pair/4, seed_candidate_fact/3]).
:- use_module(library(lists)).
:- use_module(library(plunit)).

run_assumption_audit_tests :- run_tests(assumption_audit).

warm :- forall(available_process(D), ignore(process_actions(D, _))).

:- begin_tests(assumption_audit).

% --- The P6-A acceptance bar: exact MUS naming on both precedent-free seeds ---

test(mus_2cycle_names_the_exact_seed_contradiction, [setup(warm)]) :-
    forall(seed(S),
           ( seed_candidate_fact(S, correct, CorrectFact),
             seed_candidate_fact(S, wrong,   WrongFact),
             setup_call_cleanup(
                 ( assertz(process_model:CorrectFact), assertz(process_model:WrongFact) ),
                 findall(Kind-F1-F2, assumption_audit:mus_2cycle(Kind, F1, F2), Found),
                 ( retract(process_model:CorrectFact), retract(process_model:WrongFact) )),
             assertion(Found == [process_step_precedes-CorrectFact-WrongFact]) )).

% Precision: with only ONE seed's facts asserted at a time, no OTHER domain's
% facts are ever swept in as spurious MUS members (corpus has zero pre-existing
% 2-cycles — proven by test_precedent_free_benchmark's own corpus-wide audit).
test(mus_2cycle_reports_nothing_when_only_one_fact_is_asserted, [setup(warm)]) :-
    forall(seed(S),
           ( seed_candidate_fact(S, correct, CorrectFact),
             setup_call_cleanup(
                 assertz(process_model:CorrectFact),
                 findall(Kind-F1-F2, assumption_audit:mus_2cycle(Kind, F1, F2), Found),
                 retract(process_model:CorrectFact)),
             assertion(Found == []) )).

% --- Signal 2: recurring boundary assumption (FE-4 regression) --------------

test(recurring_boundary_assumption_reproduces_fe4_result, [setup(warm)]) :-
    findall(D, recurring_boundary_assumption(D), Found0), sort(Found0, Found),
    assertion(memberchk(engine_source, Found)),
    assertion(memberchk(engine_execution, Found)),
    assertion(\+ memberchk(sales, Found)).

% --- Signal 3: sibling anomaly (V2a regression) -----------------------------

test(sibling_anomaly_reproduces_v2a_result, [setup(warm)]) :-
    findall(D, sibling_anomaly(gap(D, disbursement, approve, _)), Found0),
    sort(Found0, Found),
    assertion(Found == [expense_reimbursement]).

% --- Signal 4: L2-treated-as-L3 (measured corpus count) ---------------------

test(l2_treated_as_l3_matches_measured_corpus_count, [setup(warm)]) :-
    findall(A-B, l2_treated_as_l3(A, B, _), Found),
    length(Found, N),
    assertion(N =:= 35).

test(l2_treated_as_l3_supporting_domains_are_genuine_singletons, [setup(warm)]) :-
    forall(l2_treated_as_l3(_, _, Ds), (length(Ds, 1), Ds = [D], available_process(D))).

% --- Aggregate report + non-mutation invariant ------------------------------

test(report_aggregates_all_four_signals, [setup(warm)]) :-
    assumption_audit_report(report(mus(MUS), boundary(BD), sibling(SG), l2_as_l3(L2))),
    assertion(is_list(MUS)),
    assertion(is_list(BD)),
    assertion(is_list(SG)),
    assertion(is_list(L2)).

test(asserts_nothing_into_live_ontology, [setup(warm)]) :-
    assumption_audit_snapshot(Before),
    once(assumption_audit_report(_)),
    forall(seed(S),
           ( seed_candidate_fact(S, correct, CorrectFact),
             seed_candidate_fact(S, wrong,   WrongFact),
             setup_call_cleanup(
                 ( assertz(process_model:CorrectFact), assertz(process_model:WrongFact) ),
                 once(findall(_, assumption_audit:mus_2cycle(_, _, _), _)),
                 ( retract(process_model:CorrectFact), retract(process_model:WrongFact) )) )),
    assumption_audit_snapshot(After),
    assertion(Before == After).

:- end_tests(assumption_audit).

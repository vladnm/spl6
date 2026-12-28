% test_method_construction.pl — Phase V / P5-A (W5-H) regression suite
%
% Verifies src/method_construction.pl: a constructed method solves a seeded
% problem with ZERO registered candidate methods, verified bridge-free in the
% sandbox, and promotion requires independently solving a SECOND instance
% WITHOUT re-asking the generator (docs/sempl_next_steps.md "Phase V", P5-A;
% ../AIFramework/5-Work5_Directions.md §13, §9 W5-H). Standalone (like every
% other Phase-VI/VII/D0-D2/FE harness; NOT wired into tests/run_tests.pl):
%   swipl -q -g "consult('tests/test_method_construction'),(run_method_construction_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_method_construction, [run_method_construction_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(method_construction),
              [construct_method/4, promote_constructed_method/3,
               constructed_method/4, promoted_method/1,
               ingest_method_response/2,
               method_construction_snapshot/1,
               load_method_oracle_fixture/1, clear_method_oracle/0]).
:- use_module(sempl(assumption_audit), [sibling_anomaly/1, l2_treated_as_l3/3]).
:- use_module('../data/methods_ontology', [candidate_methods/2]).

:- dynamic fixture_dir/1.
:- ( prolog_load_context(directory, D)
   -> retractall(fixture_dir(_)), assertz(fixture_dir(D))
   ;  true ).

fixture_file(File) :-
    fixture_dir(D),
    atomic_list_concat([D, '/fixtures/method_construction/oracle_responses.pl'], File).

ensure_fixture :-
    clear_method_oracle,
    fixture_file(File),
    load_method_oracle_fixture(File).

run_method_construction_tests :- run_tests(method_construction).

:- begin_tests(method_construction).

% --- The seeded situation genuinely has no registered method ---------------

test(diagnose_anomaly_has_zero_registered_candidate_methods) :-
    candidate_methods(diagnose_anomaly, []).

% --- Boundary validation: out-of-vocabulary verb is rejected, not adopted --

test(construct_method_rejects_an_out_of_vocabulary_skeleton) :-
    ensure_fixture,
    construct_method(
        method_problem(anyone, unsafe_situation, expected(diagnosis), gap(none)),
        adapter(oracle), [], Outcome),
    Outcome == rejected(out_of_vocabulary(hack_the_ontology)).

% --- THE ACCEPTANCE BAR: constructed method solves a seeded problem no ------
% registered method fills, grounded in a REAL assumption_audit signal --------

test(construct_method_solves_the_seeded_problem_with_no_registered_method) :-
    once(( ensure_fixture,
           sibling_anomaly(Gap),
           construct_method(
               method_problem(expense_case, diagnose_anomaly, expected(diagnosis), gap(Gap)),
               adapter(oracle), [], Outcome),
           Outcome = constructed(Id, diagnose_anomaly, [compare, detect, confirm]),
           constructed_method(Id, diagnose_anomaly, [compare, detect, confirm], _) )).

% --- Promotion: a SECOND, independent instance, grounded in a DIFFERENT real
% assumption_audit signal, verified WITHOUT re-asking the generator ---------

test(promotion_solves_a_second_independent_instance_without_reasking) :-
    once(( ensure_fixture,
           sibling_anomaly(Gap1),
           construct_method(
               method_problem(expense_case, diagnose_anomaly, expected(diagnosis), gap(Gap1)),
               adapter(oracle), [], constructed(Id, _, _)),
           l2_treated_as_l3(ObjA, ObjB, SupportingDomains),
           Gap2 = l2(ObjA, ObjB, SupportingDomains),
           clear_method_oracle,   % prove no re-ask: the oracle store is now EMPTY
           promote_constructed_method(Id,
               method_problem(engine_source_case, diagnose_anomaly, expected(diagnosis), gap(Gap2)),
               Verdict),
           Verdict == promoted(Id),
           promoted_method(Id) )).

% --- The boundary validator itself: every rejection reason is reachable ----

test(ingest_method_response_validates_each_rejection_reason) :-
    ingest_method_response(not_a_response, rejected(malformed_response)),
    ingest_method_response(method_response(skeleton(not_a_list)), rejected(malformed_response)),
    ingest_method_response(method_response(skeleton([])), rejected(empty_skeleton)),
    length(TooLong, 9),
    maplist(=(compare), TooLong),
    ingest_method_response(method_response(skeleton(TooLong)), rejected(oversized_skeleton)),
    ingest_method_response(method_response(skeleton([compare, hack_the_ontology])),
                           rejected(out_of_vocabulary(hack_the_ontology))),
    ingest_method_response(method_response(skeleton([compare, detect, confirm])),
                           ingested(skeleton([compare, detect, confirm]))).

% --- Honest scope note (NOT a test to fabricate): with this module's generic
% skeleton expander (mirrors methods_ontology.pl's own generic method_actions/3
% clause), a skeleton that PASSES the vocabulary boundary is guaranteed to
% verify bridge-free and produce its tagged conclusion — the same "ALL methods
% repair with ZERO bridges" guarantee the 5 existing D8/D9 skeleton methods
% already carry. The genuine discriminating gate is upstream, at the boundary
% (the out-of-vocabulary test above) — not a downstream sandbox refutation this
% mechanism cannot actually reach. Stated here rather than a fabricated test.

% --- Idempotent construction (same problem twice -> same Id, no duplicate) -

test(reconstructing_the_same_problem_is_idempotent) :-
    once(( ensure_fixture,
           sibling_anomaly(Gap),
           Problem = method_problem(expense_case, diagnose_anomaly, expected(diagnosis), gap(Gap)),
           construct_method(Problem, adapter(oracle), [], constructed(Id, _, _)),
           construct_method(Problem, adapter(oracle), [], constructed(Id, _, _)),
           findall(x, constructed_method(Id, _, _, _), Xs),
           length(Xs, 1) )).

% --- Non-mutation ------------------------------------------------------------

test(asserts_nothing_into_the_shared_corpus) :-
    once(( ensure_fixture,
           method_construction_snapshot(Before),
           sibling_anomaly(Gap1),
           construct_method(
               method_problem(snapshot_case, diagnose_anomaly, expected(diagnosis), gap(Gap1)),
               adapter(oracle), [], constructed(Id, _, _)),
           l2_treated_as_l3(ObjA, ObjB, SupportingDomains),
           promote_constructed_method(Id,
               method_problem(snapshot_case_2, diagnose_anomaly, expected(diagnosis),
                               gap(l2(ObjA, ObjB, SupportingDomains))),
               _),
           method_construction_snapshot(After),
           Before == After )).

:- end_tests(method_construction).

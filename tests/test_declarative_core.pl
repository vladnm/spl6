% test_declarative_core.pl — Phase XIX / D-1 regression suite (src/declarative_core.pl)
%
% Model counting over DECLARED ordering knowledge (step_precedes, object_sequence)
% plus the L3 lifecycle and custody rules: exact counting cross-checked by CLP(FD),
% soundness against every ground truth, the sales contradiction it surfaced, and
% the algorithm-versus-declarations agreement (docs/sempl_next_steps.md
% "Phase XIX", D-1). Standalone (the corpus run takes ~60 s):
%   swipl -q -g "consult('tests/test_declarative_core'),(run_declarative_core_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_declarative_core, [run_declarative_core_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(declarative_core)).
:- use_module(sempl(outcome_symmetry), [outcome_symmetry_snapshot/1]).

:- dynamic corpus_cache/1.

corpus(Rs) :- corpus_cache(Rs), !.
corpus(Rs) :- determinacy_corpus([], Rs), assertz(corpus_cache(Rs)).

report(D, R) :- corpus(Rs), memberchk(determinacy(D, _, _, _, _, _, _, _, _), Rs),
                member(R, Rs), R = determinacy(D, _, _, _, _, _, _, _, _), !.

run_declarative_core_tests :- run_tests(declarative_core).

:- begin_tests(declarative_core).

% --- counting is exact, and agrees with CLP(FD) ------------------------------

test(chain_has_one_model) :-
    count_extensions(3, [0, 1, 2], 1000, C), C == exact(1),
    clp_count(3, [0-1, 1-2], 100, D), D == exact(1).

test(antichain_has_n_factorial_models) :-
    count_extensions(4, [0, 0, 0, 0], 1000, C), C == exact(24),
    clp_count(4, [], 100, D), D == exact(24).

test(two_independent_chains_interleave) :-
    % 0<1, 2<3 : C(4,2) = 6 interleavings
    count_extensions(4, [0, 1, 0, 4], 1000, C), C == exact(6),
    clp_count(4, [0-1, 2-3], 100, D), D == exact(6).

test(state_bound_is_reported_not_silent) :-
    count_extensions(10, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], 5, C), C == bound_hit.

test(exact_and_clp_counts_agree_wherever_both_are_exact) :-
    corpus(Rs),
    forall(member(determinacy(_, _, _, _, _, _, models(exact(E), exact(L)), _, _), Rs), E =:= L).

% --- the expense process (worked case) ---------------------------------------

test(expense_process_is_nearly_determined_by_its_declarations) :-
    report(expense_reimbursement,
           determinacy(_, steps(8), constraints(10, BS), ground_truth(violations([])),
                       cycle(none), open_pairs(4, 28, Open), models(exact(6), exact(6)), _, _)),
    BS == [creation_before_use-7, custody_before_use-1, custody_handover-2],
    msort(Open, [ex5-ex7, ex5-ex8, ex6-ex7, ex6-ex8]).

% --- soundness: every ground truth satisfies every declared/derived constraint.
%     Until 2026-10-11 two authored sales facts (sr14->sr11, sr17->sr11) contradicted
%     object_sequence and the ground truth (Finding 9); they were reversed, and the
%     corpus is now contradiction-free. -------------------------------------------

test(every_ground_truth_satisfies_every_constraint) :-
    corpus(Rs),
    forall(member(determinacy(_, _, _, ground_truth(violations(V)), cycle(C), _, _, _, _), Rs),
           ( V == [], C == none )).

test(corrected_sales_is_consistent_and_highly_determined) :-
    report(sales, determinacy(_, steps(42), _, ground_truth(violations([])), cycle(none),
                              open_pairs(25, 861, _), _, _, repair(agreement(0, 75, 75, [])))).

test(engine_self_models_are_fully_determined) :-
    report(engine_maintenance, determinacy(_, _, _, _, _, open_pairs(0, _, _), models(exact(1), _), _, _)),
    report(discovery_process,  determinacy(_, _, _, _, _, open_pairs(0, _, _), models(exact(1), _), _, _)).

% --- algorithm versus declarations (locked: 3 seeds, deterministic) ----------

test(repair_respects_authored_facts_far_more_than_derived_l3_rules) :-
    corpus(Rs),
    findall(S-N, ( member(determinacy(_, _, _, _, _, _, _, _, repair(agreement(_, _, _, BS))), Rs),
                   member(S-N, BS) ), L),
    findall(S-T, ( member(S, [step_precedes, object_sequence, creation_before_use,
                              custody_handover, custody_before_use]),
                   aggregate_all(sum(N), member(S-N, L), T) ), Totals),
    % Before the custody edges were added to the repair graph (2026-10-11):
    % [2, 29, 407, 134, 311]. After: the L3 violations fall, the authored ones do not.
    % 2026-11-07, Phase XX K2 (the hand-over to the revision gate in discovery_process):
    % [2, 29, 364, 116, 181] -> [5, 28, 365, 116, 181]; every discovery_process break is
    % on a shuffle the boundary flags as gap-invisible disorder (test_capstone).
    % 2026-11-11, Work 7 B2 T9 fix (incident_management im65 and rna_transport rn20
    % re-authored as generate; human-approved defect fix): [5, 28, 365, 116, 181] ->
    % [5, 28, 368, 116, 175]; the authored counts do not move, the L3 ones fall by 3.
    Totals == [step_precedes-5, object_sequence-28, creation_before_use-368,
               custody_handover-116, custody_before_use-175].

% --- read-only + deterministic -----------------------------------------------

test(determinacy_asserts_nothing) :-
    outcome_symmetry_snapshot(S0),
    determinacy(expense_reimbursement, [], _),
    outcome_symmetry_snapshot(S1),
    S0 == S1.

test(determinacy_is_deterministic) :-
    determinacy(general_ledger_posting, [], R1),
    determinacy(general_ledger_posting, [], R2),
    R1 == R2.

:- end_tests(declarative_core).

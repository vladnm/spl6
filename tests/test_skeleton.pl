% test_skeleton.pl — Phase XV/XVI skeleton slice regression suite (src/skeleton.pl)
%
% The four detectors of missing steps and controls (pre-registered 2026-10-13):
% decline gaps (D1), closure gaps (D2), segregation-of-duties conflicts (D3) and
% missing controls by fidelity-pair analogy (D4), applied to the 20 accounting
% processes and verified (main path and every arm repair bridge-free, and the
% listed order satisfies the L3 rules). Offline; nothing asserted. Standalone:
%   swipl -q -g "consult('tests/test_skeleton'),(run_skeleton_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_skeleton, [run_skeleton_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(skeleton)).
:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(sempl(process_library_registry), [process_structured_actions/2]).
:- use_module(sempl(outcome_symmetry), [outcome_symmetry_snapshot/1]).
:- use_module('../data/cnl_ontology', [verb_pattern/2]).
:- use_module(sempl(believability), []).

:- dynamic cache/1.
suite(Rs) :- cache(Rs), !.
suite(Rs) :- fill_suite(Rs), assertz(cache(Rs)).
filled(D, F, A, K) :- suite(Rs), memberchk(filled(D, F, A, K), Rs).

%  The correction is made by an actor who only receives the application LATER (the
%  master-data steward): custody-before-use must refute the unfolded rework path.
%  (A resubmission received by the wrong actor is NOT detectable: the application is
%  informational, so the approver keeps a copy after returning it — telling the
%  corrected version from the old copy needs versioning, the deferred P15-E family.)
wrong_resubmit(action(I, modify, customer, T, customer_application, X, R),
               action(I, modify, master_data_steward, T, customer_application, X, R)) :- !.
wrong_resubmit(A, A).

run_skeleton_tests :- run_tests(skeleton).

:- begin_tests(skeleton).

test(every_original_gate_gets_a_verified_decline_arm) :-
    suite(Rs),
    aggregate_all(count, ( member(filled(D, _, _, _), Rs), once(process_structured_actions(D, S)),
                           flatten_process_actions(S, P), member(action(_, V, _, _, _, _, _), P),
                           verb_pattern(V, decision_gate) ), NG),
    NG == 30,
    forall(( member(filled(D, F, _, _), Rs), once(process_structured_actions(D, S)),
             flatten_process_actions(S, P), member(action(G, V, _, _, _, _, _), P), verb_pattern(V, decision_gate) ),
           memberchk(exclusive_branch(decline_gate(G), [arm(approved, []), arm(declined, _)]), F)).

test(a_declined_application_is_reported_to_the_customer_who_applied) :-
    filled(customer_onboarding, F, _, _),
    memberchk(exclusive_branch(decline_gate(cu8), [_, arm(declined, Arm)]), F),
    memberchk(action(_, receive, customer, _, customer_application_decline_notice, finance_manager, _), Arm).

test(kyc_and_sanctions_screening_are_imported_from_the_richer_siblings) :-
    filled(customer_onboarding, _, A1, _),
    memberchk(d4-control(customer_onboarding_2, co8, compliance_officer, kyc_check, customer_application, _, _), A1),
    filled(vendor_onboarding, _, A2, _),
    memberchk(d4-control(vendor_onboarding_2, va8, compliance_officer, sanctions_screening, vendor_application, _, _), A2).

test(the_expense_approval_v2a_found_is_found_again_by_d4) :-
    filled(expense_reimbursement, _, A, _),
    memberchk(d4-control(expense_reimbursement_2, et12, cost_center_manager, expense_report, expense_claim, _, _), A).

test(approver_no_longer_executes_what_they_approved) :-
    filled(customer_onboarding, F, A, _),
    memberchk(d3-conflict(cu8, finance_manager, customer_application, Exec, master_data_steward), A),
    msort(Exec, [cu10, cu11, cu9]),
    flatten_process_actions(F, P),
    forall(member(Id, Exec), memberchk(action(Id, _, master_data_steward, _, _, _, _), P)).

test(unverifiable_proposals_are_refused_not_forced) :-
    filled(order_to_cash, _, _, K),
    K = [d3-conflict(_, _, _, _, _)-refuted(path(main), bridges(3))].

test(the_initiator_hears_the_outcome_from_whoever_decided) :-
    filled(customer_onboarding, F, _, _),
    flatten_process_actions(F, P),
    memberchk(action(_, send, finance_manager, _, customer_application_outcome_notice, customer, _), P).

test(every_filled_process_verifies_on_every_path) :-
    suite(Rs),
    forall(member(filled(_, F, _, _), Rs), verify_structure(F, verified)).

test(a_misplaced_insertion_is_refuted_by_the_order_check) :-
    once(process_structured_actions(expense_reimbursement, S)),
    S = [A1 | Rest],
    Bad = [action(z1, send, expense_system, expense_system, expense_payment, employee, 'expense_payment:sent'),
           action(z2, receive, employee, expense_system, expense_payment, expense_system, 'expense_payment:received'),
           A1 | Rest],
    verify_structure(Bad, V), V \== verified.

test(filling_asserts_nothing_and_is_deterministic) :-
    outcome_symmetry_snapshot(S0),
    fill_suite(R1), fill_suite(R2), R1 == R2,
    outcome_symmetry_snapshot(S1), S0 == S1.

% --- rework loops (pre-registered 2026-10-13) --------------------------------------

test(every_decline_gate_gets_a_verified_rework_loop) :-
    fill_suite([rework_loops(true)], Rs),
    aggregate_all(count, ( member(filled(_, F, _, _), Rs),
                           member(exclusive_branch(decline_gate(G), [arm(approved, []), arm(returned_for_correction, RA), arm(declined, _)]), F),
                           last(RA, loop_back(G)) ), N),
    N == 34,
    forall(member(filled(_, F, _, _), Rs), verify_structure(F, verified)).

test(a_check_is_corrected_through_its_subject) :-
    once(process_structured_actions(customer_onboarding, S)),
    fill_process(customer_onboarding, S, [rework_loops(true)], filled(_, F, _, _)),
    member(exclusive_branch(decline_gate(G), [_, arm(returned_for_correction, RA), _]), F),
    sub_atom(G, 0, _, _, ctl_kyc_check), !,
    memberchk(action(_, modify, customer, _, customer_application, _, _), RA),
    memberchk(action(_, modify, compliance_officer, _, kyc_check, _, _), RA).

test(a_broken_loop_is_refuted_by_the_unfolded_path) :-
    once(process_structured_actions(customer_onboarding, S)),
    fill_process(customer_onboarding, S, [rework_loops(true)], filled(_, F, _, _)),
    % resubmit to the wrong actor: the gate actor then decides on an object it never received back
    skeleton:map_actions(test_skeleton:wrong_resubmit, F, Bad),
    verify_structure(Bad, V), V \== verified.

% --- the pre-registered evaluation, replayed (claude-opus-5-5, 240 judgments, all
%     20 processes complete; records/filled/eval/judgments.pl) ----------------

test(skeleton_evaluation_is_locked_and_fails_all_three_margins) :-
    module_property(test_skeleton, file(F)), file_directory_name(F, T),
    atomic_list_concat([T, '/../records/filled/eval'], E),
    believability:version_means(E, [o, f, fb, fc], Means, Ds),
    length(Ds, 20),
    memberchk(o-O, Means), memberchk(f-Fi, Means), memberchk(fb-FB, Means), memberchk(fc-FC, Means),
    abs(O - 2.8167) < 0.001, abs(Fi - 2.6167) < 0.001, abs(FB - 2.1667) < 0.001, FC =:= 2.0,
    Fi - O < 0.5, FB - Fi < 0, FB - FC < 0.5.

test(rework_evaluation_is_locked_and_fails_its_three_margins) :-
    module_property(test_skeleton, file(F)), file_directory_name(F, T),
    atomic_list_concat([T, '/../records/filled/eval'], E),
    believability:version_means(E, [o, f, fr], Means, Ds),
    length(Ds, 20),
    memberchk(o-O, Means), memberchk(f-Fi, Means), memberchk(fr-FR, Means),
    abs(FR - 2.7833) < 0.001,
    FR - Fi < 0.3, FR - O < 0,               % H7 and H8 fail
    FR > Fi.                                  % but rework recovers most of the loss

% --- request vs obligation (pre-registered 2026-10-17) ------------------------------

test(classification_is_unanimous_and_splits_the_suite_in_half) :-
    module_property(test_skeleton, file(F)), file_directory_name(F, T),
    atomic_list_concat([T, '/../records/filled/eval/process_kinds.pl'], KF),
    read_file_to_terms(KF, Ts, []), length(Ts, 60),
    findall(D, member(process_kind_run(D, _, _, _), Ts), Ds0), sort(Ds0, Ds),
    forall(member(D, Ds), ( findall(L, member(process_kind_run(D, _, _, label(L)), Ts), [L1, L2, L3]),
                            L1 == L2, L2 == L3 )),
    aggregate_all(count, ( member(D, Ds), member(process_kind_run(D, 1, _, label(obligation)), Ts) ), NO),
    NO == 10.

test(obligation_rule_result_is_locked) :-
    module_property(test_skeleton, file(F)), file_directory_name(F, T),
    atomic_list_concat([T, '/../records/filled/eval/judgments.pl'], JF),
    read_file_to_terms(JF, Ts, []),
    Obl = [bank_reconciliation, bank_reconciliation_2, general_ledger_posting_2,
           internal_controls_audit, internal_controls_audit_2, month_end_close,
           month_end_close_2, payroll, payroll_2],
    forall(( member(D, Obl), member(judgment(D, fro, _, _, score(S), _), Ts) ), S == 3),
    aggregate_all(count, ( member(D, Obl), member(judgment(D, fro, _, _, _, _), Ts) ), 27).

:- end_tests(skeleton).

% test_accounting2_suite.pl — accounting-2 (WAND-taxonomy-grounded) sibling suite
%
% Verifies the process_library/accounting-2/ family — the SAME 10 target
% workflows as process_library/accounting-1/ (domains suffixed `_2`), each
% grounded in a small slice of the WAND accounting taxonomy vocabulary
% (permission: WAND, Inc. — Ross A. Leher, CEO — see
% process_library/accounting-2/procure_to_pay.pl header). Checks:
%   * every accounting-2 process registers and repairs bridge-free (a fixpoint);
%   * the four accounting-2 sub-ledgers all produce journal_entry, and
%     general_ledger_posting_2 consumes it (same backbone as accounting-1);
%   * ALL FOUR accounting-2 disbursement processes carry an approval control —
%     INCLUDING expense_reimbursement_2, which unlike its accounting-1
%     original sibling does NOT have the deliberate control gap (V2a's target);
%   * accounting-2's master-data/audit/close processes produce their expected
%     master records / reports;
%   * each accounting-2 sibling has strictly MORE control-verb steps than its
%     accounting-1 original counterpart — the measurable "taxonomy adds
%     controls" claim from _wand_experiment/results/for_wand.md, now locked
%     as a regression, across the FULL 10-process parity set.
%
% Wired into tests/run_tests.pl.

:- module(test_accounting2_suite, [run_accounting2_suite_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry)).
:- use_module(library(lists)).
:- use_module(library(plunit)).

run_accounting2_suite_tests :- run_tests(accounting2_suite).

warm :- forall(available_process(D), ignore(process_actions(D, _))).

accounting2_domains([procure_to_pay_2, order_to_cash_2, expense_reimbursement_2,
                     payroll_2, general_ledger_posting_2, vendor_onboarding_2,
                     customer_onboarding_2, bank_reconciliation_2,
                     month_end_close_2, internal_controls_audit_2]).

% original(Accounting2Domain, Accounting1Domain): the accounting-1 sibling
% each accounting-2 model compares against.
original(procure_to_pay_2,          procure_to_pay).
original(order_to_cash_2,           order_to_cash).
original(expense_reimbursement_2,   expense_reimbursement).
original(payroll_2,                 payroll).
original(general_ledger_posting_2,  general_ledger_posting).
original(vendor_onboarding_2,       vendor_onboarding).
original(customer_onboarding_2,     customer_onboarding).
original(bank_reconciliation_2,     bank_reconciliation).
original(month_end_close_2,         month_end_close).
original(internal_controls_audit_2, internal_controls_audit).

control_verb(approve).
control_verb(authorize).
control_verb(compare).
control_verb(review).

is_original(GT, action(Id, _, _, _, _, _, _)) :-
    memberchk(action(Id, _, _, _, _, _, _), GT).

produces_object(Domain, Obj) :-
    once(process_actions(Domain, GT)),
    memberchk(action(_, generate, _, _, Obj, _, _), GT).

has_step(Domain, Verb, Obj) :-
    once(process_actions(Domain, GT)),
    memberchk(action(_, Verb, _, _, Obj, _, _), GT).

has_verb(Domain, Verb) :-
    once(process_actions(Domain, GT)),
    memberchk(action(_, Verb, _, _, _, _, _), GT).

control_step_count(Domain, N) :-
    once(process_actions(Domain, GT)),
    findall(Id, (member(action(Id, V, _, _, _, _, _), GT), control_verb(V)), L),
    length(L, N).

:- begin_tests(accounting2_suite).

test(all_accounting2_domains_registered, [setup(warm)]) :-
    accounting2_domains(Ds),
    forall(member(D, Ds), assertion(available_process(D))).

test(every_accounting2_process_repairs_bridge_free, [setup(warm)]) :-
    accounting2_domains(Ds),
    forall(member(D, Ds),
           ( once(process_actions(D, GT)),
             once(repair_process(GT, R)),
             exclude(is_original(GT), R, Bridges),
             assertion(Bridges == []) )).

test(accounting2_sub_ledgers_produce_and_gl_consumes_journal_entry, [setup(warm)]) :-
    forall(member(D, [procure_to_pay_2, order_to_cash_2,
                      expense_reimbursement_2, payroll_2]),
           assertion(produces_object(D, journal_entry))),
    assertion(has_step(general_ledger_posting_2, receive, journal_entry)).

% Unlike the accounting-1 original, the accounting-2 sibling closes the
% deliberate control gap: expense_reimbursement_2 DOES carry an approval.
test(all_accounting2_disbursement_processes_are_controlled, [setup(warm)]) :-
    forall(member(D, [procure_to_pay_2, order_to_cash_2,
                      expense_reimbursement_2, payroll_2]),
           assertion(has_verb(D, approve))).

test(accounting2_master_data_processes_produce_master_records, [setup(warm)]) :-
    assertion(produces_object(vendor_onboarding_2, vendor_master_record)),
    assertion(produces_object(customer_onboarding_2, customer_master_record)),
    assertion(produces_object(customer_onboarding_2, credit_limit)).

test(accounting2_bank_reconciliation_matches_and_approves, [setup(warm)]) :-
    assertion(has_verb(bank_reconciliation_2, compare)),
    assertion(has_verb(bank_reconciliation_2, approve)).

test(accounting2_month_end_close_references_subledger_outputs, [setup(warm)]) :-
    assertion(has_step(month_end_close_2, receive, journal_entry)),
    assertion(has_step(month_end_close_2, receive, reconciliation)),
    assertion(produces_object(month_end_close_2, financial_statement)).

test(accounting2_internal_controls_audit_produces_a_report, [setup(warm)]) :-
    assertion(produces_object(internal_controls_audit_2, audit_report)),
    assertion(has_verb(internal_controls_audit_2, compare)).

% The measurable claim: grounding in the taxonomy strictly increases control
% depth over the plain-prompt original for every sibling pair, across the
% FULL 10-process parity set.
test(accounting2_siblings_have_more_controls_than_originals, [setup(warm)]) :-
    forall(original(Acc2, Orig),
           ( control_step_count(Acc2, WN),
             control_step_count(Orig, ON),
             assertion(WN > ON) )).

:- end_tests(accounting2_suite).

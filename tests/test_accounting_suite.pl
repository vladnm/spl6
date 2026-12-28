% test_accounting_suite.pl — V1 accounting company suite regression
%
% Verifies the inter-referable accounting workflow family:
%   * every process in the suite registers and repairs bridge-free (a fixpoint);
%   * the four sub-ledger processes all produce the shared `journal_entry` object,
%     and the general-ledger posting process consumes it — the cross-process
%     backbone that makes the family a network rather than isolated models;
%   * the control-topology that V2a will exploit: the payment-bearing processes
%     procure_to_pay / order_to_cash / payroll each carry an `approve` control,
%     while expense_reimbursement (a payment-bearing sibling) deliberately does
%     NOT — the missing internal control the cross-process audit is meant to
%     discover by analogy.
%
% Wired into tests/run_tests.pl.

:- module(test_accounting_suite, [run_accounting_suite_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry)).
:- use_module(library(lists)).
:- use_module(library(plunit)).

run_accounting_suite_tests :- run_tests(accounting_suite).

warm :- forall(available_process(D), ignore(process_actions(D, _))).

suite_domains([procure_to_pay, order_to_cash, payroll,
               expense_reimbursement, general_ledger_posting,
               vendor_onboarding, customer_onboarding, bank_reconciliation,
               month_end_close, internal_controls_audit,
               tax_payment, grant_disbursement,
               employee_onboarding, gl_account_onboarding]).

% Payment-bearing processes that carry an approval control.
control_processes([procure_to_pay, order_to_cash, payroll,
                   tax_payment, grant_disbursement]).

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

:- begin_tests(accounting_suite).

test(all_domains_registered, [setup(warm)]) :-
    suite_domains(Ds),
    forall(member(D, Ds), assertion(available_process(D))).

test(every_process_repairs_bridge_free, [setup(warm)]) :-
    suite_domains(Ds),
    forall(member(D, Ds),
           ( once(process_actions(D, GT)),
             once(repair_process(GT, R)),
             exclude(is_original(GT), R, Bridges),
             assertion(Bridges == []) )).

% The shared-object backbone: the four sub-ledgers all PRODUCE journal_entry, and
% the GL posting process CONSUMES (receives) it.
test(sub_ledgers_produce_and_gl_consumes_journal_entry, [setup(warm)]) :-
    forall(member(D, [procure_to_pay, order_to_cash, payroll, expense_reimbursement]),
           assertion(produces_object(D, journal_entry))),
    assertion(has_step(general_ledger_posting, receive, journal_entry)).

% The control topology for V2a: the payment processes carry an approval control.
test(control_processes_have_an_approval_control, [setup(warm)]) :-
    control_processes(Ps),
    forall(member(P, Ps), assertion(has_verb(P, approve))).

% The V2a target: expense_reimbursement IS a payment-bearing process (it produces
% an expense_payment and a journal_entry) yet has NO approval or match control
% between claim and payment — the deliberate control gap to be discovered.
test(expense_reimbursement_has_the_deliberate_control_gap, [setup(warm)]) :-
    assertion(produces_object(expense_reimbursement, expense_payment)),
    assertion(produces_object(expense_reimbursement, journal_entry)),
    assertion(\+ has_verb(expense_reimbursement, approve)),
    assertion(\+ has_verb(expense_reimbursement, compare)).

% Master-data processes produce the master records the transactional processes
% reference (the master-data -> transaction cross-process link).
test(master_data_processes_produce_master_records, [setup(warm)]) :-
    assertion(produces_object(vendor_onboarding, vendor_master)),
    assertion(produces_object(customer_onboarding, customer_master)),
    assertion(produces_object(customer_onboarding, credit_limit)),
    assertion(produces_object(employee_onboarding, employee_master)),
    assertion(produces_object(gl_account_onboarding, gl_account_master)).

% The V2a-strengthening disbursement siblings each carry the approval control
% (an approve gates the payment) and post to the shared journal_entry backbone.
test(added_disbursement_siblings_are_controlled, [setup(warm)]) :-
    forall(member(D, [tax_payment, grant_disbursement]),
           ( assertion(has_verb(D, approve)),
             assertion(produces_object(D, journal_entry)) )).

% Bank reconciliation carries its matching + approval control.
test(bank_reconciliation_matches_and_approves, [setup(warm)]) :-
    assertion(has_verb(bank_reconciliation, compare)),
    assertion(has_verb(bank_reconciliation, approve)).

% The capstone: month-end close references the sub-ledger + reconciliation
% outputs (the shared objects) and produces the financial statement.
test(month_end_close_references_subledger_outputs, [setup(warm)]) :-
    assertion(has_step(month_end_close, receive, journal_entry)),
    assertion(has_step(month_end_close, receive, reconciliation)),
    assertion(produces_object(month_end_close, financial_statement)).

% The internal-controls audit issues a report and tests controls.
test(internal_controls_audit_produces_a_report, [setup(warm)]) :-
    assertion(produces_object(internal_controls_audit, audit_report)),
    assertion(has_verb(internal_controls_audit, compare)).

:- end_tests(accounting_suite).

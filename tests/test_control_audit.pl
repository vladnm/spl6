% test_control_audit.pl — V2a regression: cross-process control-gap discovery
%
% Verifies the capstone discovery of the accounting-suite validation track: the
% audit identifies the disbursement processes, finds — by cross-process analogy —
% the one (expense_reimbursement) that lacks the approval control its siblings
% share, names the specific missing control, verifies in a sandbox that adding it
% closes the gap bridge-free, and queues a human-gated amendment without touching
% the live system.
%
% Wired into tests/run_tests.pl.

:- module(test_control_audit, [run_control_audit_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry)).
:- use_module(sempl(control_audit)).
:- use_module(library(lists)).
:- use_module(library(plunit)).

run_control_audit_tests :- run_tests(control_audit).

warm :- forall(available_process(D), ignore(process_actions(D, _))).

snapshot(counts(OS, SP)) :-
    aggregate_all(count, process_model:object_sequence(_, _, _, _), OS),
    aggregate_all(count, step_pp(_, _, _), SP).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T, _).

count_amendments(File, N) :-
    ( exists_file(File)
    ->  setup_call_cleanup(open(File, read, S), read_count(S, 0, N), close(S))
    ;   N = 0 ).
read_count(S, Acc, N) :-
    catch(read_term(S, T, []), _, T = err),
    ( T == end_of_file -> N = Acc
    ; ( T = proposed_amendment(_, _, _, _) -> Acc1 is Acc + 1 ; Acc1 = Acc ),
      read_count(S, Acc1, N) ).

:- begin_tests(control_audit).

% The three disbursement processes are identified; order_to_cash (receipts) and
% the non-payment processes are not.
test(disbursement_processes_identified, [setup(warm)]) :-
    findall(D, disbursement_process(D), Ds0), sort(Ds0, Ds),
    assertion(Ds == [expense_reimbursement, expense_reimbursement_2, grant_disbursement,
                     payroll, payroll_2, procure_to_pay, procure_to_pay_2, tax_payment]),
    assertion(\+ disbursement_process(order_to_cash)),
    assertion(\+ disbursement_process(order_to_cash_2)),
    assertion(\+ disbursement_process(general_ledger_posting)),
    assertion(\+ disbursement_process(general_ledger_posting_2)).

test(controlled_siblings_have_the_approval_control, [setup(warm)]) :-
    controlled_processes(C),
    assertion(C == [expense_reimbursement_2, grant_disbursement, payroll, payroll_2,
                    procure_to_pay, procure_to_pay_2, tax_payment]),
    assertion(has_approval_control(procure_to_pay)),
    assertion(has_approval_control(payroll)),
    assertion(has_approval_control(tax_payment)),
    assertion(has_approval_control(grant_disbursement)),
    assertion(has_approval_control(procure_to_pay_2)),
    assertion(has_approval_control(payroll_2)),
    assertion(has_approval_control(expense_reimbursement_2)),
    assertion(\+ has_approval_control(expense_reimbursement)).

% The discovery: exactly one control gap, named correctly, attributed to the
% controlled siblings by analogy. Note the accounting-1 ORIGINAL
% expense_reimbursement is still the sole gap: its accounting-2 sibling closes
% exactly this gap (see test_accounting2_suite.pl), so it now joins the
% controlled set.
test(exactly_one_control_gap_discovered_by_analogy, [setup(warm)]) :-
    control_gaps(Gaps),
    assertion(Gaps = [expense_reimbursement-_]),
    once(control_gap(expense_reimbursement,
                gap(missing_control(approve, GatedObject),
                    analogy(controlled_siblings(Siblings), shared_control(approve))))),
    assertion(GatedObject == expense_claim),
    assertion(Siblings == [expense_reimbursement_2, grant_disbursement, payroll, payroll_2,
                           procure_to_pay, procure_to_pay_2, tax_payment]).

% The synthesised control verifies in the sandbox: the amended process repairs
% bridge-free and now gates the payment behind the approval.
test(synthesised_control_verifies_and_closes_the_gap, [setup(warm)]) :-
    verify_control_gap(expense_reimbursement, Verdict),
    assertion(Verdict == verified(control_closes_gap(expense_reimbursement))).

% The proposed amendment is a well-formed, human-gated control_gap proposal.
test(amendment_is_well_formed_control_gap, [setup(warm)]) :-
    findall(A, candidate_control_amendment(A), As),
    assertion(As = [_]),
    As = [proposed_amendment(Id, control_gap, Term, provenance(control_audit, _, Just))],
    assertion(Id == 'cg__expense_reimbursement__expense_claim'),
    assertion(Term == add_control(expense_reimbursement, approve, expense_claim)),
    assertion(atom(Just)),
    assertion(sub_atom(Just, _, _, _, 'independent approval')).

% Idempotent, non-destructive queue write.
test(queue_write_is_idempotent_and_non_destructive, [setup(warm)]) :-
    tmp_file_stream(text, Tmp, S0), close(S0),
    write_control_amendments(Tmp),
    count_amendments(Tmp, N1),
    write_control_amendments(Tmp),
    count_amendments(Tmp, N2),
    assertion(N1 =:= 1),
    assertion(N2 =:= 1),
    catch(delete_file(Tmp), _, true).

% The whole audit (diagnose + name + verify) asserts nothing into the live system.
test(audit_asserts_nothing_live, [setup(warm)]) :-
    snapshot(Before),
    control_gaps(_),
    ignore(verify_control_gap(expense_reimbursement, _)),
    findall(_, candidate_control_amendment(_), _),
    snapshot(After),
    assertion(Before == After).

:- end_tests(control_audit).

% heldout_dropout.pl — Phase IV / LG-3 (V-b): held-out domain step dropout
%
% docs/sempl_next_steps.md "Phase IV — Live-Generator Validation", LG-3 claim-spec.
% A held-out case drops ONE step from a registered process_library domain. The
% engine's repair then synthesises a bridge for that step's Object — it names the
% missing fact exactly — but the deterministic loop has no answer for it (no oracle
% entry, and the engine's own bridge does not close the gap). The Discovery Driver
% asks a generator for the producing step; the held-out step itself is never shown.
%
% ELIGIBILITY (frozen 2026-10-04, before any LG-3 capture). A step S of domain D is
% eligible iff, with S removed from D's ground truth:
%   (1) repair synthesises a bridge whose Object is S's Object;
%   (2) re-adding S closes the process FULLY (repair synthesises no bridge at all,
%       as the Driver's success predicate requires within one attempt) and free
%       energy strictly drops — a perfect answer CAN solve it;
%   (3) the engine's own synthesised bridge for that Object, resubmitted as the
%       answer, does NOT pass — the deterministic loop cannot close it itself;
%   (4) a trivial `generate Object` filler does NOT pass — the gate is not vacuous;
%   (5) the Driver's named gap (discovery_driver:gap_from_bridges/3 — the first
%       bridge whose Object a remaining step consumes) is S's Object, so the
%       request asks for exactly the held-out fact.
% The case for each domain is the MIDDLE eligible step in ground-truth order.
% Excluded domains: engine_maintenance (ground truth not a rest fixpoint, F3),
% shuffle_test (a test fixture); aristarchus_heliocentric, customer_onboarding,
% discovery_process, engine_source, fraud_detection, incident_management and
% rna_transport have no eligible step. |H| = 29.
%
% FREE ENERGY GATE. F = C + S with C = free_energy:complexity/2 (fixed per domain)
% and S = free_energy:surprise/3 against the domain ground truth, so "F strictly
% lower" is "surprise strictly lower". surprise/3 counts a step as a bridge by id
% prefix (bridge_, create_, notify_, review_, request_, retry_): a generator step
% whose id carries such a prefix is counted as a phantom — a conservative bias that
% can only cause a false rejection, never a false adoption.
%
% Read-only: nothing is asserted into the live ontology.

:- module(heldout_dropout, [
    heldout_case/3,          % ?Case, ?Domain, ?StepId
    heldout_cases/1,         % -Cases
    heldout_problem/2,       % +Case, -Problem
    heldout_step/2,          % +Case, -Step
    dropout_process/2,       % +Case, -Process
    dropout_free_energy/3,   % +Case, +Process, -F
    f_verified/2,            % +Case, +Chain
    dropout_eligible/2       % +Domain, +Step   (the eligibility rule)
]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(free_energy), [surprise/3, complexity/2]).
:- use_module(library(lists)).

%! heldout_case(?Case, ?Domain, ?StepId) is nondet.
%  The frozen held-out set H (see header). Case ids equal domain ids.
heldout_case(antibiotic_resistance, antibiotic_resistance, an19).   % generate surviving_genome, 4 eligible
heldout_case(bank_reconciliation, bank_reconciliation, br6).   % generate reconciliation, 2 eligible
heldout_case(bank_reconciliation_2, bank_reconciliation_2, br6).   % generate reconciling_item, 2 eligible
heldout_case(clinical_trials, clinical_trials, ct32).   % generate interim_analysis_result, 7 eligible
heldout_case(customer_onboarding_2, customer_onboarding_2, co18).   % generate customer_verification, 3 eligible
heldout_case(employee_onboarding, employee_onboarding, eo9).   % generate employee_master, 2 eligible
heldout_case(engine_execution, engine_execution, ee9).   % generate repaired_actions, 3 eligible
heldout_case(expense_reimbursement, expense_reimbursement, ex4).   % generate expense_payment, 3 eligible
heldout_case(expense_reimbursement_2, expense_reimbursement_2, et18).   % generate expense_payment, 3 eligible
heldout_case(general_ledger_posting, general_ledger_posting, gl1).   % generate journal_entry, 1 eligible
heldout_case(general_ledger_posting_2, general_ledger_posting_2, gl4).   % generate ledger_account, 3 eligible
heldout_case(gl_account_onboarding, gl_account_onboarding, ga9).   % generate gl_account_master, 2 eligible
heldout_case(grant_disbursement, grant_disbursement, gr10).   % generate grant_payment, 4 eligible
heldout_case(internal_controls_audit, internal_controls_audit, ia1).   % generate control_sample, 1 eligible
heldout_case(internal_controls_audit_2, internal_controls_audit_2, ia6).   % generate control_finding, 3 eligible
heldout_case(month_end_close, month_end_close, mc4).   % generate reconciliation, 3 eligible
heldout_case(month_end_close_2, month_end_close_2, mc7).   % generate trial_balance, 4 eligible
heldout_case(order_to_cash, order_to_cash, oc16).   % generate journal_entry, 2 eligible
heldout_case(order_to_cash_2, order_to_cash_2, ot25).   % generate customer_receipt, 4 eligible
heldout_case(payroll, payroll, pay10).   % generate salary_payment, 3 eligible
heldout_case(payroll_2, payroll_2, pt15).   % generate payroll_run, 5 eligible
heldout_case(procure_to_pay, procure_to_pay, pr16).   % generate three_way_match, 6 eligible
heldout_case(procure_to_pay_2, procure_to_pay_2, tb35).   % generate payment_run, 6 eligible
heldout_case(product_recall, product_recall, pr51).   % generate management_report, 2 eligible
heldout_case(sales, sales, sr18).   % generate credit_info, 11 eligible
heldout_case(tax_payment, tax_payment, tx10).   % generate tax_payment, 4 eligible
heldout_case(vendor_onboarding, vendor_onboarding, vo9).   % generate vendor_master, 2 eligible
heldout_case(vendor_onboarding_2, vendor_onboarding_2, va17).   % generate vendor_verification, 3 eligible
heldout_case(windows, windows, wrn28).   % generate payment_record, 4 eligible

%! heldout_cases(-Cases) is det.
heldout_cases(Cases) :-
    findall(C, heldout_case(C, _, _), Cases).

%! heldout_problem(+Case, -Problem) is det.
heldout_problem(Case, problem(Case, recover_step, dropout)).

%! heldout_step(+Case, -Step) is semidet.
heldout_step(Case, Step) :-
    heldout_case(Case, Domain, Id),
    process_actions(Domain, GT),
    Step = action(Id, _, _, _, _, _, _),
    memberchk(Step, GT).

%! dropout_process(+Case, -Process) is semidet.
%  The domain ground truth with the held-out step removed (ground-truth order).
dropout_process(Case, Process) :-
    heldout_case(Case, Domain, Id),
    process_actions(Domain, GT),
    exclude([action(I, _, _, _, _, _, _)]>>(I == Id), GT, Process).

%! dropout_free_energy(+Case, +Process, -F) is det.
dropout_free_energy(Case, Process, F) :-
    heldout_case(Case, Domain, _),
    complexity(Domain, C),
    surprise(Domain, Process, S),
    F is C + S.

%! f_verified(+Case, +Chain) is semidet.
%  Adopting Chain strictly lowers free energy versus the dropped process.
f_verified(Case, Chain) :-
    dropout_process(Case, Dropped),
    dropout_free_energy(Case, Dropped, F0),
    append(Dropped, Chain, Adopted),
    dropout_free_energy(Case, Adopted, F1),
    F1 < F0.

% ---------------------------------------------------------------------------
% The eligibility rule (used to verify the frozen set; see header (1)-(4))
% ---------------------------------------------------------------------------

%! dropout_eligible(+Domain, +Step) is semidet.
dropout_eligible(Domain, Step) :-
    process_actions(Domain, GT),
    Step = action(_, V, A, T, O, X, R),
    memberchk(Step, GT),
    exclude(==(Step), GT, Dropped),
    bridges(Dropped, Bs),
    named_gap(Dropped, Bs, O),
    member(action(_, BV, BA, BT, O, BX, BR), Bs), !,
    closes(Domain, Dropped, [action(heldout_1, V, A, T, O, X, R)]),
    \+ passes(Domain, Dropped, O, [action(filler_1, BV, BA, BT, O, BX, BR)]),
    \+ passes(Domain, Dropped, O, [action(filler_2, generate, someone, someone, O, someone, 'x:y')]).

%  Mirrors discovery_driver:gap_from_bridges/3 (kept local: no driver dependency).
named_gap(Process, Bridges, Object) :-
    (   member(action(_, _, _, _, G, _, _), Bridges),
        member(action(_, _, _, _, G, _, _), Process)
    ->  Object == G
    ;   Bridges = [action(_, _, _, _, G, _, _) | _],
        Object == G
    ).

bridges(Process, Bridges) :-
    once(repair_process(Process, Repaired)),
    findall(Id, member(action(Id, _, _, _, _, _, _), Process), Ids),
    findall(A, ( member(A, Repaired), A = action(I, _, _, _, _, _, _),
                 \+ memberchk(I, Ids) ), Bridges).

closes(Domain, Dropped, Chain) :-
    append(Dropped, Chain, P1),
    bridges(P1, []),
    surprise(Domain, Dropped, S0),
    surprise(Domain, P1, S1),
    S1 < S0.

passes(Domain, Dropped, Object, Chain) :-
    bridges(Dropped, B0), length(B0, N0),
    append(Dropped, Chain, P1),
    bridges(P1, B1), length(B1, N1),
    \+ member(action(_, _, _, _, Object, _, _), B1),
    N1 < N0,
    surprise(Domain, Dropped, S0),
    surprise(Domain, P1, S1),
    S1 < S0.

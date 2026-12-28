% test_custody_query.pl — Phase XV / P15-A (D5) regression suite (src/custody_query.pl)
%
% why_not/4 on a seeded benchmark: for every step S of the accounting and sales
% processes and every step F it directly depends on (L3 lifecycle and custody
% rules), run "everything before S except F" and ask why S has not started. Ground
% truth is the withheld step, independent of the query. Acceptance: precision and
% recall 1.0; with nothing withheld the answer is `ready`. Standalone:
%   swipl -q -g "consult('tests/test_custody_query'),(run_custody_query_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_custody_query, [run_custody_query_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(custody_query)).
:- use_module(sempl(declarative_core), [ordering_constraints/3]).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(process_library_registry), [process_actions/2]).

domains(Ds) :- findall(D, accounting_domain(D), Ds0), sort([sales | Ds0], Ds).

trial(D, S, F, Before) :-
    domains(Ds), member(D, Ds),
    ordering_constraints(D, Ids, Cs),
    nth0(K, Ids, S), length(Before0, K), append(Before0, _, Ids),
    member(c(F, S, _), Cs), memberchk(F, Before0),
    Before = Before0.

run_custody_query_tests :- run_tests(custody_query).

:- begin_tests(custody_query).

test(withheld_supplier_is_named_with_precision_and_recall_one) :-
    findall(t(D, S, F, Ex), ( trial(D, S, F, Before), exclude(==(F), Before, Ex) ), Ts),
    length(Ts, N), N > 500,
    forall(member(t(D, S, F, Ex), Ts),
           ( why_not(domain(D), Ex, S, blocked(Bs)),
             forall(member(blocker(_, _, supplier(Sup), _), Bs), Sup == [F]),   % precision
             memberchk(blocker(_, _, supplier([F]), _), Bs) )).                 % recall

test(nothing_withheld_means_ready) :-
    domains(Ds),
    forall(( member(D, Ds), ordering_constraints(D, Ids, _), nth0(K, Ids, S),
             length(Before, K), append(Before, _, Ids) ),
           why_not(domain(D), Before, S, ready)).

test(the_explanation_reads_as_a_sentence) :-
    why_not(domain(expense_reimbursement), [ex1, ex2], ex4, A),
    A = blocked([blocker(missing(expense_claim), holder(employee), supplier([ex3]), rule(custody_before_use))]),
    why_not_text(domain(expense_reimbursement), ex4, A, T),
    sub_atom(T, 0, _, _, 'Step ex4 (the expense system generates the expense payment) has not started because of the expense claim').

test(unknown_step_is_reported) :-
    why_not(domain(expense_reimbursement), [], nope, unknown_step).

% --- P15-B: event-log stall detection ------------------------------------------
%
% A clean log runs the ground-truth order, step k at time k. A seeded log withholds
% one step S for an UNDECLARED reason: S and every step that depends on it
% (transitively, by the declared constraints) do not run, and every other step runs
% at its clean time. Observed at as_of(N + 1). Normal delays come from the clean
% log. Ground truth: S is the only stall, its dependents are blocked (explained by
% custody), and the hand-off names S. On the clean log nothing is flagged.

clean_log(Ids, Log) :- findall(event(S, T), nth1(T, Ids, S), Log).

descendants(Cs, S, Ds) :- closure_from(Cs, [S], [S], Ds).
closure_from(_, [], Seen, Seen).
closure_from(Cs, [X | Xs], Seen, Out) :-
    findall(Y, ( member(c(X, Y, _), Cs), \+ memberchk(Y, Seen) ), Ys0), sort(Ys0, Ys),
    append(Seen, Ys, Seen1), append(Xs, Ys, Q),
    closure_from(Cs, Q, Seen1, Out).

stall_trial(D, S, Seeded, Opts) :-
    domains(Ds), member(D, Ds),
    ordering_constraints(D, Ids, Cs),
    clean_log(Ids, Clean), length(Ids, N), AsOf is N + 1,
    step_delays(domain(D), Clean, Delays),
    member(S, Ids),
    descendants(Cs, S, Gone),
    exclude([event(X, _)]>>memberchk(X, Gone), Clean, Seeded),
    Opts = [as_of(AsOf), delays(Delays)].

test(seeded_stall_is_flagged_with_precision_and_recall_one) :-
    findall(t(D, S, L, O), stall_trial(D, S, L, O), Ts), length(Ts, N), N > 200,
    forall(member(t(D, S, L, O), Ts),
           ( custody_stalls(domain(D), L, O, report(Stalls, _, Hs)),
             findall(X, member(stall(X, _, _, _), Stalls), [S]),
             findall(T-X, member(handoff(custody, T, unexplained_stall(D, X, _)), Hs), Ts1),
             Ts1 == [outcome_symmetry-S, assumption_audit-S] )).

test(dependents_of_a_stall_are_blocked_not_stalled) :-
    stall_trial(expense_reimbursement, ex3, L, O), !,
    custody_stalls(domain(expense_reimbursement), L, O, report(Stalls, Blocked, _)),
    findall(X, member(stall(X, _, _, _), Stalls), [ex3]),
    memberchk(blocked(ex4, [blocker(missing(expense_claim), _, supplier([ex3]), _)]), Blocked).

test(clean_log_flags_nothing) :-
    domains(Ds),
    forall(( member(D, Ds), ordering_constraints(D, Ids, _) ),
           ( clean_log(Ids, L), length(Ids, N), AsOf is N + 1,
             custody_stalls(domain(D), L, [as_of(AsOf), reference_logs([L])], report([], [], [])) )).

test(a_step_within_its_normal_delay_is_waiting_not_stalled) :-
    ordering_constraints(expense_reimbursement, Ids, _), clean_log(Ids, Clean),
    last(Clean, event(S, T)), once(append(L, [_], Clean)),
    custody_stalls(domain(expense_reimbursement), L, [as_of(T), normal_delay(100)], report([], [], [])),
    custody_stalls(domain(expense_reimbursement), L, [as_of(T), normal_delay(0)], report([stall(S, _, _, _)], [], _)).

:- end_tests(custody_query).

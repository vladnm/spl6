% test_continual.pl — Phase XXI W5-D: learning as monotone free-energy improvement
%
% The history: the model's recorded states (data/continual_history.pl) give 704
% same-case transitions on covered domains, 21 falls and 4 rises, all four accepted
% by the human (data/accepted_regressions.pl, 2026-11-07); one domain changed its
% own ground truth (a different case, not forgetting). The gate: a revision passes
% iff F rises on no covered case and falls on its target. Seeded checks use a REAL
% forgetting mechanism — an object_sequence fact is global:
%   (ii)  benign:     "journal_entry before trial_balance" lowers F on all four
%                     library processes that use both objects -> accepted;
%   (i)   forgetting: "trial_balance before financial_statement" helps
%                     month_end_close_2, but a held-out variant of month_end_close in
%                     which the statement comes first gets worse -> rejected;
%   (iii) order:      two benign facts applied in either order give the same F.
% Standalone:
%   swipl -q -g "consult('tests/test_continual'),(run_continual_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_continual, [run_continual_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(continual)).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).

has(Acts, O) :- memberchk(action(_, _, _, _, O, _, _), Acts).

users(A, B, Ds) :-
    findall(D, ( available_process(D), once(process_actions(D, X)), has(X, A), has(X, B) ), Ds0),
    sort(Ds0, Ds).

vec(Ds, V) :- findall(D-S, ( member(D, Ds), once(process_actions(D, A)), actions_surprise(A, S) ), V).

%  A held-out case where B precedes A: every step on B of a real process moved to
%  just before its first step on A.
reversed(A, B, Acts, V) :-
    partition(on_object(B), Acts, BB, Rest),
    once(nth1(K, Rest, action(_, _, _, _, A, _, _))), K0 is K - 1,
    length(Pre, K0), append(Pre, Post, Rest), append([Pre, BB, Post], V).

on_object(B, action(_, _, _, _, B, _, _)).

run_continual_tests :- run_tests(continual).

:- begin_tests(continual).

test(the_recorded_history_is_locked) :-
    history(H), length(H, 11),
    transitions(T), length(T, 704),
    aggregate_all(count, ( member(t(_, _, _, _, V1, V2), T), V1 - V2 > 1.0e-9 ), 21),
    rises(Acc, Unacc), length(Acc, 4), Unacc == [],
    forall(member(rise(C, _, _, _, _), Acc), C == '7cb1529'),
    changed_cases(Ch), Ch == [changed('8bd156a', aristarchus_heliocentric)].

test(the_gate_rejects_any_rise_and_requires_an_improvement) :-
    continual_gate([a-2, b-3], [a-1, b-3], accept(improves([a]))),
    continual_gate([a-2, b-3], [a-1, b-4], reject(rises([b]))),
    continual_gate([a-2, b-3], [a-2, b-3], reject(no_improvement)),
    continual_gate([a-2, b-3], [a-2, b-2], a, reject(target_not_improved)).

test(a_benign_global_fact_is_accepted) :-
    users(journal_entry, trial_balance, Ds),
    Ds == [general_ledger_posting, general_ledger_posting_2, month_end_close, month_end_close_2],
    vec(Ds, V0), with_object_sequence(journal_entry, trial_balance, vec(Ds, V1)),
    continual_gate(V0, V1, general_ledger_posting, accept(improves(Imp))),
    Imp == Ds.

%  The seed was searched, not assumed: a fact that only re-states what an L3 rule
%  already enforces (journal_entry before trial_balance: a trial balance is created
%  from journal entries) does not hurt even a fully reversed variant. "trial_balance
%  before financial_statement" helps month_end_close_2 and makes the reversed
%  month_end_close forget (one of 12 such cases found, 2026-11-07).
test(a_fact_that_makes_another_case_forget_is_rejected) :-
    users(trial_balance, financial_statement, Ds),
    once(process_actions(month_end_close, A)), reversed(trial_balance, financial_statement, A, Var),
    vec(Ds, V0), actions_surprise(Var, Sv0),
    with_object_sequence(trial_balance, financial_statement,
        ( vec(Ds, V1), actions_surprise(Var, Sv1) )),
    Sv1 > Sv0,
    append(V0, [reversed_month_end_close-Sv0], B), append(V1, [reversed_month_end_close-Sv1], Af),
    continual_gate(B, Af, month_end_close_2, reject(rises(Up))),
    memberchk(reversed_month_end_close, Up).

test(revisions_commute) :-
    users(journal_entry, trial_balance, D1), users(purchase_requisition, three_way_match, D2),
    union(D1, D2, Ds),
    with_object_sequence(journal_entry, trial_balance,
        with_object_sequence(purchase_requisition, three_way_match, vec(Ds, Va))),
    with_object_sequence(purchase_requisition, three_way_match,
        with_object_sequence(journal_entry, trial_balance, vec(Ds, Vb))),
    Va == Vb.

test(seeded_facts_are_always_retracted) :-
    with_object_sequence(journal_entry, trial_balance, true),
    \+ process_model:object_sequence(journal_entry, before, trial_balance).

:- end_tests(continual).

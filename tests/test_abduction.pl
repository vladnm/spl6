% test_abduction.pl — Phase XIX / D-2 regression suite (src/abduction.pl)
%
% The abductive meta-interpreter must re-derive, from goals alone:
%   (a) the withheld supplier steps of the P15-A benchmark: for every step S of
%       the accounting and sales processes and every step F it directly depends
%       on, run "everything before S except F" and abduce ready(S). Ground truth
%       is the withheld step. Acceptance: the step-level explanations are exactly
%       [[done(F)]] (precision and recall 1.0), and agree with why_not/4;
%   (b) the seeded missing conditions of the Phase XIII benchmark
%       (tests/fixtures/outcome_symmetry/benchmark.pl): every expected condition
%       is the abduced one, and the anomaly has no explanation.
% Every returned set is minimal (no proper subset proves the goal), and the
% bounds are reported. Standalone:
%   swipl -q -g "consult('tests/test_abduction'),(run_abduction_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_abduction, [run_abduction_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(sempl(abduction)).
:- use_module(sempl(custody_query), [why_not/4]).
:- use_module(sempl(declarative_core), [ordering_constraints/3]).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(outcome_symmetry), [clear_outcome_oracle/0, load_outcome_oracle_fixture/1,
                                          result_state/3]).
:- use_module(sempl(process_library_registry), [process_structured_actions/2]).

:- dynamic fixture_dir/1.
:- ( prolog_load_context(directory, D)
   -> retractall(fixture_dir(_)), assertz(fixture_dir(D))
   ;  true ).

fixture(Name, File) :-
    fixture_dir(D),
    atomic_list_concat([D, '/fixtures/outcome_symmetry/', Name], File).

domains(Ds) :- findall(D, accounting_domain(D), Ds0), sort([sales | Ds0], Ds).

trial(D, S, F, Ex) :-
    domains(Ds), member(D, Ds),
    ordering_constraints(D, Ids, Cs),
    nth0(K, Ids, S), length(Before, K), append(Before, _, Ids),
    member(c(F, S, _), Cs), memberchk(F, Before),
    exclude(==(F), Before, Ex).

trials(Ts) :- findall(t(D, S, F, Ex), trial(D, S, F, Ex), Ts0), sort(Ts0, Ts).

% --- Phase XIII cases ---------------------------------------------------------

os_cases(Cs) :-
    fixture('benchmark.pl', F),
    setup_call_cleanup(open(F, read, S), read_cases(S, Cs), close(S)).

read_cases(S, Cs) :-
    read_term(S, T, []),
    ( T == end_of_file -> Cs = [] ; Cs = [T | R], read_cases(S, R) ).

case_process(actions(A), D, structured(D, A)).
case_process(domain(D), _, structured(D, A)) :- process_structured_actions(D, A).

with_oracle(Goal) :-
    setup_call_cleanup(( clear_outcome_oracle, fixture('llm_outcomes.pl', F),
                         load_outcome_oracle_fixture(F) ),
                       Goal,
                       clear_outcome_oracle).

%  The observation of each expected state in a case's trace.
case_expectation(Name, P, Step, Obs, Cond) :-
    os_cases(Cs),
    member(os_case(Name, process(P0), trace(Trace), truth(Truth)), Cs),
    once(case_process(P0, Name, P)),
    member(expect(Step, State, Cond, _), Truth),
    once(( member(observed(_, Step, Obs), Trace), result_state(Obs, _, State) )).

expectations(Es) :-
    findall(e(N, P, S, O, C), case_expectation(N, P, S, O, C), Es),
    length(Es, K), K >= 8.

run_abduction_tests :- run_tests(abduction).

:- begin_tests(abduction).

test(withheld_supplier_is_abduced_with_precision_and_recall_one) :-
    trials(Ts), length(Ts, N), N > 500,
    forall(member(t(D, S, F, Ex), Ts),
           ( abduce(domain(D), ready(S), [executed(Ex)], abduction(explained(Sets), within_bound)),
             Sets == [[done(F)]] )).

test(abduction_agrees_with_why_not_on_every_trial) :-
    trials(Ts),
    forall(member(t(D, S, _, Ex), Ts),
           ( why_not(domain(D), Ex, S, blocked(Bs)),
             findall([done(F)], member(blocker(_, _, supplier([F]), _), Bs), W0), sort(W0, W),
             abduce(domain(D), ready(S), [executed(Ex)], abduction(explained(Sets), _)),
             Sets == W )).

test(nothing_withheld_means_proved) :-
    domains(Ds),
    forall(( member(D, Ds), ordering_constraints(D, Ids, _), nth0(K, Ids, S),
             length(Before, K), append(Before, _, Ids) ),
           abduce(domain(D), ready(S), [executed(Before)], abduction(proved, within_bound))).

test(two_withheld_steps_need_both) :-
    abduce(domain(expense_reimbursement), ready(ex4), [executed([ex1])],
           abduction(explained(Sets), within_bound)),
    memberchk(Set, Sets), subset([done(ex2), done(ex3)], Set).

test(fact_level_explanations_are_minimal) :-
    trials(Ts0), length(Ts0, N0), Step is max(1, N0 // 40),
    findall(T, ( nth1(I, Ts0, T), I mod Step =:= 0 ), Ts),
    Opts0 = [assumables([done, holds, exists, handed])],
    forall(member(t(D, S, _, Ex), Ts),
           ( Opts = [executed(Ex) | Opts0],
             abduce(domain(D), ready(S), Opts, abduction(explained(Sets), within_bound)),
             forall(member(Set, Sets),
                    ( proves_with(domain(D), ready(S), Opts, Set),
                      forall(select(_, Set, Smaller), \+ proves_with(domain(D), ready(S), Opts, Smaller)) )) )).

test(custody_gap_has_a_fact_level_alternative) :-
    abduce(domain(expense_reimbursement), ready(ex4),
           [executed([ex1, ex2]), assumables([done, holds])], abduction(explained(Sets), _)),
    Sets == [[done(ex3)], [holds(expense_system, expense_claim)]].

test(seeded_missing_conditions_are_abduced) :-
    with_oracle(
        ( expectations(Es),
          forall(( member(e(Name, P, Step, Obs, Cond), Es), Cond \== anomaly ),
               ( abduce(P, observed(Step, Obs), [adapter(adapter(oracle))],
                        abduction(explained(Sets), within_bound)),
                 ( memberchk([condition_holds(Step, Cond, false)], Sets) -> true
                 ; format(user_error, '~w ~w ~w: ~q~n', [Name, Step, Obs, Sets]), fail ) )) )).

test(registry_cases_need_no_llm) :-
    expectations(Es),
    forall(( member(Name, [parcel_shipping, application_approval]),
             member(e(Name, P, Step, Obs, Cond), Es) ),
           ( abduce(P, observed(Step, Obs), [], abduction(explained(Sets), _)),
             memberchk([condition_holds(Step, Cond, false)], Sets) )).

test(the_anomaly_is_unexplained) :-
    with_oracle(
        ( expectations(Es),
          findall(Name, member(e(Name, _, _, _, anomaly), Es), [email_delivery]),
          forall(member(e(_, P, Step, Obs, anomaly), Es),
                 abduce(P, observed(Step, Obs), [adapter(adapter(oracle))], abduction(unexplained, _))) )).

test(the_intended_result_is_proved) :-
    os_cases(Cs), memberchk(os_case(email_delivery, process(P0), _, _), Cs),
    case_process(P0, email_delivery, P),
    abduce(P, observed(e2, 'email:sent'), [], abduction(proved, within_bound)).

test(unknown_step_is_reported) :-
    abduce(domain(expense_reimbursement), ready(nope), [], abduction(unknown_step, within_bound)).

test(depth_bound_is_reported_not_silent) :-
    abduce(domain(expense_reimbursement), ready(ex5), [max_depth(1)], abduction(_, bound_hit(depth))).

test(abduction_asserts_nothing) :-
    findall(C, clause(process_model:process_step_precedes(_, _, _), C), Before),
    abduce(domain(expense_reimbursement), ready(ex5), [], _),
    findall(C, clause(process_model:process_step_precedes(_, _, _), C), After),
    Before == After.

:- end_tests(abduction).

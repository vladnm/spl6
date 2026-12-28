% test_outcome_live_accounting.pl — Phase XIV / P14-B replay suite
%
% Locks what the LIVE outcome capture (scripts/outcome_capture.pl, claude-sonnet-5,
% 2026-10-07; tests/fixtures/outcome_symmetry/live_accounting/) measured, replayed
% offline — no network. Includes the vocabulary-mismatch finding: the live model
% names the expense bank rejection `payment_rejected`, not the stand-in's
% `rejected_by_bank`, so exact-name matching turns the Phase XIII expense case into
% an anomaly on live answers. Standalone:
%   swipl -q -g "consult('tests/test_outcome_live_accounting'),(run_outcome_live_accounting_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_outcome_live_accounting, [run_outcome_live_accounting_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(outcome_symmetry)).
:- use_module(sempl(process_library_registry), [process_structured_actions/2]).
:- use_module('../scripts/outcome_live_report', [live_capture_stats/1]).

:- dynamic fixture_dir/1.
:- ( prolog_load_context(directory, D)
   -> retractall(fixture_dir(_)), assertz(fixture_dir(D))
   ;  true ).

live_file(Name, F) :-
    fixture_dir(D),
    atomic_list_concat([D, '/fixtures/outcome_symmetry/live_accounting/', Name], F).

load_live :-
    clear_outcome_oracle,
    live_file('outcomes.pl', F),
    load_outcome_oracle_fixture(F).

manifest(Caps) :-
    live_file('manifest.pl', F),
    setup_call_cleanup(open(F, read, S), read_terms(S, Caps), close(S)).
read_terms(S, Ts) :-
    read_term(S, T, []),
    ( T == end_of_file -> Ts = [] ; Ts = [T | R], read_terms(S, R) ).

expense_trace([observed(r1, ex5, 'expense_payment:sent'),
               observed(r2, ex5, 'expense_payment:rejected_by_bank'),
               observed(r3, ex5, 'expense_payment:sent'),
               observed(r4, ex5, 'expense_payment:rejected_by_bank')]).

run_outcome_live_accounting_tests :- run_tests(outcome_live_accounting).

:- begin_tests(outcome_live_accounting).

test(capture_is_complete_on_one_pinned_model) :-
    manifest(Caps),
    length(Caps, 196),
    forall(member(capture(_, _, _, model(M), stop_reason(R), _, parse(P), _, _), Caps),
           ( M == "claude-sonnet-5", R == "end_turn", P == ok )).

test(boundary_validation_at_replay) :-
    live_capture_stats(stats(196, 196, Ing, rejected(Rej, Reasons), NOut, NDom)),
    Ing == 192, Rej == 4,
    % every rejection is an over-long (> 40 char) snake_case atom, nothing else
    forall(member(rejected(bad_element(outcome(S, C, H))), Reasons),
           ( atom_length(S, LS), atom_length(C, LC), ( LS > 40 ; LC > 40 ),
             memberchk(H, [retry, correct, notify, escalate, abort]) )),
    % NDom was 1152 before the S-6 revision; 26 live states now coincide with a
    % registry state name (the new `duplicated` class among them).
    % 1126 after `duplicated`; 1120 after `unauthorized` and `late` (2026-11-07):
    % six more live states now coincide with a registry state name.
    NOut == 1152, NDom == 1120.

test(model_always_fills_the_six_outcome_quota) :-
    manifest(Caps),
    forall(member(capture(_, _, _, _, _, _, _, outcomes(N), _), Caps), N == 6).

test(live_answer_names_the_bank_rejection_differently_from_the_stand_in) :-
    load_live,
    outcome_oracle_response(key(send, expense_payment), L),
    memberchk(outcome(payment_rejected, recipient_account_invalid, correct), L),
    \+ memberchk(outcome(rejected_by_bank, _, _), L).

% Before P14-B2 this case became anomaly(unexplained) on the live answer (exact-name
% matching; recorded in the Phase XIV status). With the matching step it is matched
% LEXICALLY, reported as such, and adopted with F strictly lower.
test(expense_case_on_the_live_answer_is_matched_and_adopted) :-
    load_live,
    once(process_structured_actions(expense_reimbursement, A)),
    expense_trace(T),
    discover_outcome_conditions(expense_reimbursement, A, T, adapter(oracle),
                                outcome_report(_, _, [F], fe(F0, _, _), fe(F1, _, _))),
    F = finding(ex5, expense_payment, rejected_by_bank, 2,
                new_symmetry(outcome(rejected_by_bank, recipient_account_invalid, correct,
                                     matched(lexical, payment_rejected, llm))),
                adopted(recipient_account_invalid), sibling_free),
    F1 < F0.

test(replay_is_deterministic) :-
    live_capture_stats(S1), live_capture_stats(S2), S1 == S2.

:- end_tests(outcome_live_accounting).

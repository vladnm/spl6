% test_outcome_symmetry.pl — Phase XIII / P13-A, P13-C, P13-D regression suite
%
% Verifies src/outcome_symmetry.pl against the P13-A benchmark
% (tests/fixtures/outcome_symmetry/benchmark.pl): a non-intended result is read
% as an undeclared condition, named from the registry first and from an LLM
% analysis of the well-specified action only when required, absorbed as a
% verified check-and-handle extension iff the outcome free energy strictly drops,
% and routed to assumption identification when nothing explains it
% (docs/sempl_next_steps.md "Phase XIII"; ../AIFramework/5-Work5_Directions.md §4C).
% Standalone (NOT wired into tests/run_tests.pl):
%   swipl -q -g "consult('tests/test_outcome_symmetry'),(run_outcome_symmetry_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_outcome_symmetry, [run_outcome_symmetry_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(outcome_symmetry)).
:- use_module(sempl(process_library_registry), [process_structured_actions/2, process_actions/2]).
:- use_module(sempl(process_model), [flatten_process_actions/2]).

:- dynamic fixture_dir/1.
:- dynamic hook_calls/1.
:- ( prolog_load_context(directory, D)
   -> retractall(fixture_dir(_)), assertz(fixture_dir(D))
   ;  true ).

fixture(Name, File) :-
    fixture_dir(D),
    atomic_list_concat([D, '/fixtures/outcome_symmetry/', Name], File).

ensure_oracle :-
    clear_outcome_oracle,
    fixture('llm_outcomes.pl', F),
    load_outcome_oracle_fixture(F).

os_case(Name, Structured, Trace, Truth) :-
    fixture('benchmark.pl', F),
    setup_call_cleanup(open(F, read, S), read_cases(S, Cs), close(S)),
    memberchk(os_case(Name, process(P), trace(Trace), truth(Truth)), Cs),
    once(case_process(P, Structured)).

read_cases(S, Cs) :-
    read_term(S, T, []),
    ( T == end_of_file -> Cs = [] ; Cs = [T | R], read_cases(S, R) ).

case_process(actions(A), A).
case_process(domain(D), A) :- process_structured_actions(D, A).

case_domain(Name, Domain) :-
    fixture('benchmark.pl', F),
    setup_call_cleanup(open(F, read, S), read_cases(S, Cs), close(S)),
    memberchk(os_case(Name, process(P), _, _), Cs),
    ( P = domain(Domain) -> true ; Domain = Name ).

run_case(Name, Adapter, Report) :-
    os_case(Name, A, T, _),
    case_domain(Name, D),
    discover_outcome_conditions(D, A, T, Adapter, Report).

%  Ground truth agreement for one case.
truth_holds(Name, Report) :-
    os_case(Name, _, _, Truth),
    Report = outcome_report(_, _, Findings, _, _),
    forall(member(expect(Step, State, Cond, adopted), Truth),
           memberchk(finding(Step, _, State, _, _, adopted(Cond), _), Findings)),
    forall(member(expect(Step, State, Cond, not_adopted), Truth),
           ( memberchk(finding(Step, _, State, _, new_symmetry(outcome(State, Cond, _, _)),
                               not_adopted(_), _), Findings) )),
    forall(member(expect(Step, State, anomaly, routed), Truth),
           memberchk(finding(Step, _, State, _, anomaly(_), routed(assumption_audit, _), _), Findings)),
    forall(member(precedent(Step, State, sibling_free), Truth),
           memberchk(finding(Step, _, State, _, _, _, sibling_free), Findings)),
    forall(member(precedent(Step, State, has_precedent), Truth),
           memberchk(finding(Step, _, State, _, _, _, precedent([_ | _])), Findings)).

%  A live hook that counts its calls and answers from the oracle store.
counting_hook(Request, Response) :-
    retract(hook_calls(N0)), N is N0 + 1, assertz(hook_calls(N)),
    outcome_request_key(Request, Key),
    outcome_oracle_response(Key, L),
    Response = outcome_response(outcomes(L)).

reset_hook :- retractall(hook_calls(_)), assertz(hook_calls(0)).

email_send(action(e2, send, sender, mail_client, email, recipient, 'email:sent')).

run_outcome_symmetry_tests :- run_tests(outcome_symmetry).

:- begin_tests(outcome_symmetry).

% --- parsing + well-specification ------------------------------------------

test(result_state_splits_object_and_state) :-
    result_state('email:stuck_in_outbox', O, S),
    O == email, S == stuck_in_outbox.

test(well_specified_action_accepts_a_fully_ground_action) :-
    email_send(A), well_specified_action(A).

test(well_specified_action_rejects_an_unbound_slot) :-
    \+ well_specified_action(action(e2, send, sender, _, email, recipient, 'email:sent')).

test(well_specified_action_rejects_a_result_about_another_object) :-
    \+ well_specified_action(action(e2, send, sender, mail_client, email, recipient, 'invoice:sent')).

test(underspecified_action_is_never_sent_for_analysis) :-
    ensure_oracle,
    analyse_action_outcomes(action(e2, send, sender, _, email, recipient, 'email:sent'),
                            adapter(oracle), V),
    V == not_well_specified.

test(adapter_none_performs_no_analysis) :-
    email_send(A), analyse_action_outcomes(A, adapter(none), V), V == no_analysis.

% --- boundary validation of an LLM answer ----------------------------------

test(llm_answer_with_unlisted_handling_class_is_rejected) :-
    ensure_oracle,
    analyse_action_outcomes(action(m1, send, a, t, malicious_object, b, 'malicious_object:sent'),
                            adapter(oracle), V),
    V == rejected(bad_handling(delete_the_ontology)).

test(llm_answer_with_non_snake_case_state_is_rejected) :-
    email_send(A),
    ingest_outcome_response(A, outcome_response(outcomes([outcome('Drop Table', c, retry)])), V),
    V = rejected(bad_element(_)).

test(llm_answer_that_is_oversized_is_rejected) :-
    email_send(A),
    numlist(1, 9, Ns),
    findall(outcome(S, c, retry), ( member(N, Ns), atom_concat(s, N, S) ), L),
    ingest_outcome_response(A, outcome_response(outcomes(L)), V),
    V == rejected(oversized_response).

test(llm_answer_drops_the_intended_state_and_duplicates) :-
    email_send(A),
    ingest_outcome_response(A, outcome_response(outcomes(
        [outcome(sent, c, retry), outcome(bounced, recipient_exists, correct),
         outcome("bounced", other, retry)])), V),
    V == ingested([outcome(bounced, recipient_exists, correct, llm)]).

test(reply_text_with_surrounding_prose_is_parsed_as_a_term_only) :-
    outcome_symmetry:reply_outcomes_term(
        "Here you go:\n```prolog\noutcomes([outcome(bounced, recipient_exists, correct)])\n```",
        T),
    T == outcomes([outcome(bounced, recipient_exists, correct)]).

test(outcome_space_unions_registry_and_llm_outcomes) :-
    ensure_oracle, email_send(A),
    action_outcome_space(A, adapter(oracle), Os),
    memberchk(outcome(returned, receiver_exists, correct, registry), Os),
    memberchk(outcome(bounced, recipient_exists, correct, llm), Os).

% --- THE BENCHMARK (P13-A acceptance bar) ----------------------------------

test(email_case_matches_ground_truth) :-
    ensure_oracle,
    run_case(email_delivery, adapter(oracle), R),
    truth_holds(email_delivery, R).

test(expense_case_matches_ground_truth_on_the_real_accounting_domain) :-
    ensure_oracle,
    run_case(expense_disbursement, adapter(oracle), R),
    truth_holds(expense_disbursement, R).

test(parcel_case_matches_ground_truth) :-
    ensure_oracle,
    run_case(parcel_shipping, adapter(oracle), R),
    truth_holds(parcel_shipping, R).

test(approval_case_matches_ground_truth_with_a_sibling_precedent) :-
    ensure_oracle,
    run_case(application_approval, adapter(oracle), R),
    truth_holds(application_approval, R),
    R = outcome_report(_, _, [finding(a4, _, rejected, _, _, _, precedent(Ds))], _, _),
    memberchk(clinical_trials, Ds).

test(sibling_free_outcomes_have_no_precedent_anywhere_in_the_corpus) :-
    sibling_precedent(send, rejected_by_bank, D1), D1 == [],
    sibling_precedent(send, bounced, D2), D2 == [].

% --- the LLM is consulted only if required ---------------------------------

test(registry_explained_case_never_calls_the_llm) :-
    ensure_oracle, reset_hook,
    run_case(parcel_shipping, adapter(live, [generator(test_outcome_symmetry:counting_hook)]), R),
    hook_calls(0),
    truth_holds(parcel_shipping, R).

test(domain_specific_case_calls_the_llm_and_reaches_the_same_result) :-
    ensure_oracle, reset_hook,
    run_case(email_delivery, adapter(live, [generator(test_outcome_symmetry:counting_hook)]), R),
    hook_calls(N), N > 0,
    truth_holds(email_delivery, R).

test(without_llm_domain_specific_outcomes_become_anomalies_not_extensions) :-
    run_case(email_delivery, adapter(none), R),
    R = outcome_report(_, _, Fs, _, _),
    forall(member(finding(_, _, _, _, _, D, _), Fs), D = routed(assumption_audit, _)).

test(live_answers_are_recorded_and_replay_identically,
     [setup(tmp_file_stream(text, F, S0)), cleanup(delete_file(F))]) :-
    close(S0),
    ensure_oracle, reset_hook,
    run_case(email_delivery,
             adapter(live, [generator(test_outcome_symmetry:counting_hook), record(F)]), R1),
    clear_outcome_oracle,
    run_case(email_delivery, adapter(replay, F), R2),
    R1 == R2.

% --- adoption discipline ---------------------------------------------------

test(a_single_observation_does_not_earn_a_branch) :-
    ensure_oracle,
    run_case(email_delivery, adapter(oracle), R),
    R = outcome_report(_, _, Fs, _, _),
    memberchk(finding(e2, _, delayed, 1, _, not_adopted(insufficient_evidence(F0, F1)), _), Fs),
    F1 >= F0.

test(every_adoption_strictly_lowers_outcome_free_energy) :-
    ensure_oracle,
    forall(member(C, [email_delivery, expense_disbursement, parcel_shipping, application_approval]),
           ( run_case(C, adapter(oracle), outcome_report(_, _, _, fe(F0, _, _), fe(F1, _, _))),
             F1 < F0 )).

test(adopted_extension_verifies_on_both_paths) :-
    os_case(email_delivery, A, _, _),
    extend_process(A, e2, outcome(bounced, recipient_exists, correct, llm), [], E),
    verify_extension(A, E, e2-bounced, V),
    V = verified(paths(Primary, Alt)),
    length(Primary, 4), length(Alt, 6).

test(extension_that_changes_the_primary_path_is_refuted) :-
    os_case(email_delivery, A, _, _),
    extend_process(A, e2, outcome(bounced, recipient_exists, correct, llm), [], E),
    E = [_ | Rest],
    verify_extension(A, Rest, e2-bounced, V),
    V == refuted(primary_path_changed).

test(already_handled_outcome_cannot_be_absorbed_twice) :-
    os_case(email_delivery, A, _, _),
    extend_process(A, e2, outcome(bounced, recipient_exists, correct, llm), [], E),
    \+ extend_process(E, e2, outcome(bounced, recipient_exists, correct, llm), [], _).

test(expense_extension_adds_only_the_check_to_the_primary_path) :-
    ensure_oracle,
    run_case(expense_disbursement, adapter(oracle), outcome_report(_, Final, _, _, _)),
    once(process_actions(expense_reimbursement, Orig)),
    flatten_process_actions(Final, Primary),
    length(Orig, N0), length(Primary, N1), N1 =:= N0 + 1,
    memberchk(action(ex5_chk_payee_account_valid, review, _, _, expense_payment, _, _), Primary).

% --- proposals, non-mutation, determinism ----------------------------------

test(each_adoption_becomes_one_human_gated_amendment,
     [setup(tmp_file_stream(text, F, S0)), cleanup(delete_file(F))]) :-
    close(S0),
    ensure_oracle,
    run_case(email_delivery, adapter(oracle), R),
    outcome_amendments(email_delivery, R, Am),
    length(Am, 2),
    forall(member(A, Am), A = proposed_amendment(_, outcome_condition, add_outcome_condition(_, _, _, _, _), _)),
    write_outcome_amendments(Am, F),
    write_outcome_amendments(Am, F),
    setup_call_cleanup(open(F, read, In), read_cases(In, Written), close(In)),
    length(Written, 2).

test(discovery_does_not_mutate_the_ontology_or_the_corpus) :-
    ensure_oracle,
    outcome_symmetry_snapshot(S0),
    once(process_actions(expense_reimbursement, A0)),
    forall(member(C, [email_delivery, expense_disbursement, parcel_shipping, application_approval]),
           run_case(C, adapter(oracle), _)),
    outcome_symmetry_snapshot(S1),
    once(process_actions(expense_reimbursement, A1)),
    S0 == S1, A0 == A1.

test(discovery_is_deterministic) :-
    ensure_oracle,
    run_case(email_delivery, adapter(oracle), R1),
    run_case(email_delivery, adapter(oracle), R2),
    R1 == R2.

test(static_failure_surface_lists_every_unhandled_registry_outcome) :-
    os_case(email_delivery, A, _, _),
    unhandled_outcomes(A, Fs),
    % 7 before the S-6 revision (2026-10-11); +1 `duplicated` facet on each of the
    % three steps (creation, movement, movement_in) = 10; +1 `unauthorized` and
    % +1 `late` on each (2026-11-07) = 16.
    length(Fs, 16),
    memberchk(facet(e2, returned, receiver_exists, correct), Fs).

:- end_tests(outcome_symmetry).

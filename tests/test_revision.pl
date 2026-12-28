% test_revision.pl — follow-up 3 regression suite (src/revision.pl, scripts/revise_run.pl)
%
% LLM revisions of the 20 accounting processes, blind to the judge (pre-registered
% 2026-10-17): strict SEMPL validation, medoid selection, workspace copies only, and
% the recorded judgments of R and RF (claude-opus-5-5), all replayed offline.
% Standalone:
%   swipl -q -g "consult('tests/test_revision'),(run_revision_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_revision, [run_revision_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(revision)).
:- use_module(sempl(skeleton), [verify_structure/2]).
:- use_module(sempl(believability), [version_means/4]).
:- use_module('../scripts/revise_run', []).
:- use_module(sempl(pairwise), []).

root(R) :- module_property(test_revision, file(F)), file_directory_name(F, T), atomic_list_concat([T, '/..'], R).
path(Rel, P) :- root(R), atomic_list_concat([R, '/', Rel], P).

stored(D, Status, Acts) :-
    atomic_list_concat(['examples/accounting_revised/', D, '.pl'], Rel), path(Rel, F),
    read_file_to_terms(F, Ts, []),
    memberchk(revision_status(D, Status, _), Ts), memberchk(revised_process(D, Acts), Ts).

domains(Ds) :- path('examples/accounting_revised', Dir), directory_files(Dir, Fs),
    findall(D, ( member(F, Fs), atom_concat(D, '.pl', F) ), Ds0), sort(Ds0, Ds).

id(A, A).

run_revision_tests :- run_tests(revision).

:- begin_tests(revision).

test(twelve_of_twenty_processes_are_revised) :-
    domains(Ds), length(Ds, 20),
    aggregate_all(count, ( member(D, Ds), stored(D, revised(_), _) ), N), N == 12.

test(every_stored_revision_verifies) :-
    domains(Ds),
    forall(( member(D, Ds), stored(D, revised(_), A) ), verify_structure(A, verified)).

test(validation_rejects_a_custody_break) :-
    validate_revision([action(s1, send, a, t, x, b, 'x:sent'), action(s2, receive, b, t, x, a, 'x:received'),
                       action(s0, generate, a, t, x, a, 'x:generated')], [], V),
    V = invalid(_).

test(medoid_picks_the_most_typical_run) :-
    A = [action(1, generate, a, t, x, a, r), action(2, send, a, t, x, b, r)],
    B = [action(1, generate, a, t, x, a, r), action(2, send, a, t, x, b, r), action(3, receive, b, t, x, a, r)],
    C = [action(1, generate, a, t, y, a, r)],
    medoid([1-A, 2-B, 3-C], Sel-_), Sel == 1.

test(revision_evaluation_is_locked_and_fails_all_three_margins) :-
    path('records/revised/eval', E),
    version_means(E, [r, rf], Means, Ds), length(Ds, 20),
    memberchk(r-R, Means), memberchk(rf-RF, Means),
    abs(R - 2.95) < 0.001, abs(RF - 2.7167) < 0.001,
    path('records/revised/eval/judgments.pl', JF), read_file_to_terms(JF, Ts, []),
    forall(member(judgment(_, _, _, _, score(S), _), Ts), S =< 3).          % no judgment above 3

% --- synthesis v2 (pre-registered 2026-10-18) ----------------------------------------

test(every_rf2_structure_verifies) :-
    domains(Ds),
    forall(member(D, Ds), ( revise_run:rf2_structure(D, S), verify_structure(S, verified) )).

test(rework_retraces_the_hand_off_chain_and_uses_each_actors_tool) :-
    revise_run:rf2_structure(vendor_onboarding, S),
    member(exclusive_branch(decline_gate(_), [_, arm(returned_for_correction, RA), _]), S),
    memberchk(action(_, receive, procurement_officer, _, vendor_application, finance_manager, _), RA),
    memberchk(action(_, modify, vendor, vendor_portal, vendor_application, _, _), RA), !.

test(no_counterpart_organisation_sends_a_closure_notice) :-
    domains(Ds),
    forall(( member(D, Ds), revise_run:rf2_structure(D, S), revise_run:revised(D, _, Ents, _),
             skeleton:map_actions(test_revision:id, S, S),
             member(action(I, generate, L, _, N, _, _), S), sub_atom(N, _, _, 0, '_outcome_notice') ),
           ( \+ memberchk(L-organization, Ents), I = I )).

% --- pairwise preference (pre-registered 2026-10-18), replayed ------------------------

test(pairwise_results_are_locked_and_pass_both_margins) :-
    path('records/revised/eval/pairwise.pl', F),
    pairwise:pair_stats(F, pa, r, stats(n(NA), preferred(r, KA), rate(RA), position_a_rate(PAa), unparsed(UA))),
    NA == 47, KA == 47, UA == 1, RA >= 0.60, abs(PAa - 0.5) < 0.05,
    pairwise:pair_stats(F, pb, rf2, stats(n(NB), preferred(rf2, KB), rate(RB), position_a_rate(PAb), unparsed(UB))),
    NB == 80, KB == 78, UB == 0, RB >= 0.60, abs(PAb - 0.5) < 0.05.

test(an_identical_pair_splits_evenly) :-
    path('records/revised/eval/versions/general_ledger_posting_rf2.txt', F1),
    path('records/revised/eval/versions/general_ledger_posting_r.txt', F2),
    read_file_to_string(F1, S1, []), read_file_to_string(F2, S2, []), S1 == S2,
    path('records/revised/eval/pairwise.pl', F), read_file_to_terms(F, Ts, []),
    aggregate_all(count, member(pair_judgment(pb, general_ledger_posting, _, _, _, preferred(rf2), _), Ts), 2).

test(length_control_and_v1_v2_results_are_locked) :-
    path('records/revised/eval/pairwise.pl', F),
    pairwise:pair_stats(F, pc, rf2, stats(n(NC), preferred(rf2, KC), rate(RC), _, unparsed(UC))),
    NC == 80, KC == 78, UC == 0, RC >= 0.60,
    pairwise:pair_stats(F, pd, rf2, stats(n(ND), preferred(rf2, KD), rate(RD), _, unparsed(UD))),
    ND == 69, KD == 50, UD == 11, RD >= 0.60.

% --- synthesis v3 (pre-registered 2026-10-18, follows Finding 20) ---------------------

test(every_rf3_structure_verifies) :-
    domains(Ds), length(Ds, 20),
    forall(member(D, Ds), ( revise_run:rf3_structure(D, S), verify_structure(S, verified) )).

test(rework_goes_straight_back_along_an_independence_line) :-
    revise_run:rf3_structure(internal_controls_audit_2, S),
    test_revision:flatten_arms(S, Arms), memberchk(returned_for_correction-Rw, Arms),
    \+ memberchk(action(_, _, finance_manager, _, audit_report, _, _), Rw),
    memberchk(action(_, send, audit_committee, _, audit_report, auditor, _), Rw).

test(preparer_notices_are_locked) :-
    domains(Ds),
    aggregate_all(count, ( member(D, Ds), revise_run:rf3_structure(D, S),
                           skeleton:map_actions(test_revision:id, S, S),
                           member(action(_, generate, _, _, N, _, _), S),
                           sub_atom(N, _, _, 0, '_decision_notice') ), K),
    K == 36,
    revise_run:rf3_structure(general_ledger_posting, G), revise_run:rf2_structure(general_ledger_posting, G).

test(v3_pairwise_results_are_locked_and_pass_both_margins) :-
    path('records/revised/eval/pairwise.pl', F),
    pairwise:pair_stats(F, pe, rf3, stats(n(NE), preferred(rf3, KE), rate(RE), _, unparsed(UE))),
    NE == 58, KE == 35, UE == 18, RE >= 0.60,
    pairwise:pair_stats(F, pf, rf3, stats(n(NF), preferred(rf3, KF), rate(RF), _, unparsed(UF))),
    NF == 73, KF == 63, UF == 7, RF >= 0.60.

test(truncated_judgments_are_retried_once_and_the_correction_is_locked) :-
    path('records/revised/eval/pairwise.pl', F), read_file_to_terms(F, Ts, []),
    findall(x, ( member(pair_retry(_, _, _, _, _, _, stop(_, St)), Ts), atom_string(end_turn, St) ), Rs), length(Rs, 25),
    test_revision:corrected(Ts, pe, all, 47, 76), test_revision:corrected(Ts, pf, all, 69, 80),
    test_revision:corrected(Ts, pe, others, 39, 68), test_revision:corrected(Ts, pf, others, 61, 68).

:- end_tests(revision).

finding20(bank_reconciliation). finding20(general_ledger_posting). finding20(internal_controls_audit_2).

%  Corrected preference for Tag: each unparsed judgment replaced by its retry.
corrected(Ts, Tag, Which, K, N) :-
    findall(P, ( member(pair_judgment(Tag, D, R, _, choice(C0), preferred(P0), _), Ts),
                 ( Which == others -> \+ finding20(D) ; true ),
                 ( C0 == unparsed -> memberchk(pair_retry(Tag, D, R, _, _, preferred(P), _), Ts) ; P = P0 ),
                 P \== unparsed ), Ps),
    length(Ps, N), aggregate_all(count, member(rf3, Ps), K).

flatten_arms(S, Arms) :-
    findall(L-A, ( member(exclusive_branch(_, As), S), member(arm(L, A), As) ), Arms).

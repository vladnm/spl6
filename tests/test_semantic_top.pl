% test_semantic_top.pl — Phase XVIII S-4 (L3 provenance) and S-5 (L3 coherence of L1 answers)
%
% S-4  every natural finding of Phases XIII–XVI carries l3_basis/1; the utilisation
%      table per method, current against the pre-S-3 baseline, is locked.
% S-5  the pre-registered coherence rules (r1–r5) flag a seeded incoherent answer
%      for each rule and pass coherent ones; the report over the three recorded live
%      runs is locked; the check flags and never changes ingestion.
% Standalone:
%   swipl -q -g "consult('tests/test_semantic_top'),(run_semantic_top_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_semantic_top, [run_semantic_top_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(l3_provenance)).
:- use_module(sempl(coherence)).
:- use_module(sempl(l3_revision_evidence), []).
:- use_module(sempl(outcome_symmetry), [ingest_outcome_response/3]).

run_semantic_top_tests :- run_tests(semantic_top).

:- begin_tests(semantic_top).

% S-4 -----------------------------------------------------------------------------

test(every_finding_carries_an_l3_basis) :-
    forall(member(M, [current, pre_s3]),
           ( phase_findings(M, Fs), Fs \== [],
             forall(member(F, Fs), ( F = finding(_, _, _, l3_basis(B)), is_list(B),
                                     forall(member(X, B), X = l3(_, _)) )) )).

test(the_finding_inventory_is_locked) :-
    phase_findings(current, Fs),
    findall(S, member(finding(_, S, _, _), Fs), S0), msort(S0, S1), clumped(S1, C),
    C == [p13_benchmark-8, p14_absorbed-652, p16b_lifecycle-1, p16c_role-3, v2a_control_gap-1,
          p16d_outcome(analogy_only)-49, p16d_outcome(confirmed)-53,
          skeleton(closure)-24, skeleton(decline)-30, skeleton(duty)-5, skeleton(fidelity_control)-4].

test(utilisation_against_the_pre_s3_baseline_is_locked) :-
    semantic_top_utilisation(pre_s3, Pre), semantic_top_utilisation(current, Now),
    memberchk(util(analogy, n(35), with_basis(34), _, _), Pre),
    memberchk(util(analogy, n(141), with_basis(141), _, _), Now),
    memberchk(util(custody, n(29), with_basis(29), _, _), Now),
    memberchk(util(outcome_symmetry, n(660), with_basis(655), _, components(Cs)), Now),
    memberchk(condition_kind-654, Cs).

test(the_v2a_gap_had_no_l3_basis_before_s3_and_has_one_now) :-
    phase_findings(pre_s3, Pre), phase_findings(current, Now),
    memberchk(finding(analogy, v2a_control_gap, Id, l3_basis([])), Pre),
    memberchk(finding(analogy, v2a_control_gap, Id, l3_basis(B)), Now), B \== [],
    memberchk(l3(agent_class, _), B).

test(llm_named_conditions_stand_on_no_l3_fact) :-
    phase_findings(current, Fs),
    findall(Id, member(finding(outcome_symmetry, p13_benchmark, Id, l3_basis([])), Fs), E),
    E == ['email_delivery/e2/bounced', 'email_delivery/e2/delayed',
          'email_delivery/e2/stuck_in_outbox', 'expense_disbursement/ex5/rejected_by_bank'].

% S-5 -----------------------------------------------------------------------------

test(one_seeded_incoherent_answer_per_rule_is_flagged) :-
    forall(coherence_rule(Id, H, K, _), answer_verdict(H, K, incoherent(Id))),
    aggregate_all(count, coherence_rule(_, _, _, _), 5).

test(coherent_answers_pass) :-
    forall(member(H-K, [correct-validity, escalate-capacity, retry-capacity, notify-existence,
                        escalate-authority, correct-existence, notify-uniqueness, retry-timing]),
           answer_verdict(H, K, coherent)),
    answer_verdict(retry, made_up_kind, untyped).

test(the_report_over_the_recorded_runs_is_locked) :-
    coherence_report(coherence(Runs, Flagged)),
    % after the reviewed R2 revision (2026-11-06); the pre-registered run gave
    % a 55 / b 4 / c 6, 65 flags (r2 43 on run a)
    Runs == [run(a, answers(1176), typed(1152), incoherent(31), by_rule([r1-4, r2-19, r3-7, r4-1])),
             run(b, answers(1176), typed(72), incoherent(0), by_rule([])),
             run(c, answers(1176), typed(79), incoherent(4), by_rule([r2-2, r3-2]))],
    length(Flagged, 35).

test(the_reviewed_r2_exemption_covers_transient_failures_only) :-
    answer_verdict(send, corrupted_in_transit, data_integrity, retry, validity, coherent),
    answer_verdict(approve, approval_conflict, concurrent_modification, retry, validity, coherent),
    answer_verdict(compare, partial_match, identity_fields_incomplete, retry, validity, incoherent(r2)),
    answer_verdict(send, corrupted, data_integrity, retry, existence, incoherent(r1)).

test(the_check_flags_and_never_changes_ingestion) :-
    A = action(s1, send, clerk, erp, invoice, customer, 'invoice:sent'),
    ingest_outcome_response(A, outcome_response(outcomes([outcome(corrupted, data_integrity, retry)])), V),
    V = ingested([_]).

% S-6 -----------------------------------------------------------------------------

test(s6_candidate_evidence_is_locked) :-
    l3_revision_evidence:candidate_evidence(unauthorized, evidence(_, links(57, of(306)), states(25), processes(P1), families(F), _, _, _)),
    length(P1, 19), F == ['accounting-1', 'accounting-2'],
    l3_revision_evidence:candidate_evidence(late, evidence(_, links(45, of(306)), states(18), processes(P2), families(F), _, _, _)),
    length(P2, 17),
    l3_revision_evidence:candidate_evidence(transient, evidence(_, links(43, of(306)), states(28), processes(P3), families(F), _, _, _)),
    length(P3, 16).

:- end_tests(semantic_top).

% test_review.pl — Phase XVII / R4 (review, apply) and R5 (export) regression suite
%
% Acceptance of the R4/R5 claim-spec in docs/sempl_next_steps.md (2026-11-06):
%   1. accept -> apply -> re-analyse end to end on the worked example; the
%      re-analysis lists the applied proposals as resolved;
%   2. every proposal kind applies and is verified (no more repair bridges than
%      before): custody_order, missing_step, control_gap, outcome_condition;
%   3. rejected and pending proposals are never applied; an unknown id is refused
%      and nothing is written;
%   4. round trip: table and BPMN export read back through intake give the same
%      structured process (worked example, applied example, all RF3 structures);
%   5. deterministic: apply and export twice give identical results;
%   6. nothing asserted; the corpus untouched.
% Standalone:
%   swipl -q -g "consult('tests/test_review'),(run_review_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_review, [run_review_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- use_module(library(filesex), [directory_file_path/3, make_directory_path/1, delete_directory_and_contents/1]).
:- use_module(sempl(review)).
:- use_module(sempl(export)).
:- use_module(sempl(intake), [intake/3, intake_events/4]).
:- use_module(sempl(analyse), [analyse/3]).
:- use_module(sempl(report), [write_reports/4, report_blocks/3]).
:- use_module(sempl(process_model), [flatten_process_actions/2, repair_process/2]).
:- use_module('../scripts/revise_run', [rf3_structure/2]).

:- dynamic example_dir/1.
:- ( prolog_load_context(directory, D)
   -> retractall(example_dir(_)), atomic_list_concat([D, '/../examples/intake'], E), assertz(example_dir(E))
   ;  true ).

example(Name, F) :- example_dir(D), directory_file_path(D, Name, F).

%  A fresh analysis directory for the worked example (CSV + event log, --llm none).
with_analysis(Goal) :-
    tmp_file(sempl_review, Dir), make_directory_path(Dir),
    setup_call_cleanup(true,
        ( analyse_into(Dir), once(call(Goal, Dir)) ),
        delete_directory_and_contents(Dir)).

analyse_into(Dir) :-
    example('purchase_to_pay.csv', CSV), example('purchase_to_pay_events.csv', Log),
    intake(table(CSV), W, _), W = workspace(_, S, _),
    intake_events(Log, S, Trace, _),
    analyse(W, [trace(Trace), adapter(adapter(none))], R),
    write_reports(R, W, meta(none, [], log), Dir).

decide(Dir, Id, D) :- record_decision(Dir, Id, D, '', '2026-11-06T00:00:00+00:00').

bridges_of(S, N) :-
    flatten_process_actions(S, P), findall(I, member(action(I, _, _, _, _, _, _), P), Ids),
    once(repair_process(P, R)),
    aggregate_all(count, ( member(action(I, _, _, _, _, _, _), R), \+ memberchk(I, Ids) ), N).

roundtrip(Fmt, Name, S, S2) :-
    tmp_file(sempl_rt, Dir), make_directory_path(Dir),
    (   Fmt == (table) -> table_csv(S, Txt), Ext = csv ; bpmn_xml(Name, S, Txt), Ext = bpmn ),
    file_name_extension(Name, Ext, B), directory_file_path(Dir, B, F),
    setup_call_cleanup(open(F, write, St), write(St, Txt), close(St)),
    Spec =.. [Fmt, F],
    intake(Spec, workspace(_, S2, _), _),
    delete_directory_and_contents(Dir).

run_review_tests :- run_tests(review).

:- begin_tests(review).

% 1. ------------------------------------------------------------------------------

test(accept_apply_reanalyse_end_to_end) :-
    with_analysis([Dir]>>(
        decide(Dir, co__purchase_to_pay__r9__r10, accepted),
        decide(Dir, cg__purchase_to_pay__disbursement__approve, accepted),
        decide(Dir, cg__purchase_to_pay__verification__compare, rejected),
        apply_accepted(Dir, W2, Results, Changes),
        Results = [applied(co__purchase_to_pay__r9__r10, moved(r9, before(r10))),
                   applied(cg__purchase_to_pay__disbursement__approve, control(approve, supplier_invoice, by(finance_manager), before(r10)))],
        W2 = workspace(purchase_to_pay, S2, applied(table(_), Dir, Ids)),
        Ids == [co__purchase_to_pay__r9__r10, cg__purchase_to_pay__disbursement__approve],
        sub_atom(Changes, _, _, _, 'step r9 now comes before step r10'),
        directory_file_path(Dir, 'analysis.pl', PF), read_file_to_terms(PF, [Prev], []),
        analyse(W2, [adapter(adapter(none))], Now),
        Now = analysis(_, _, steps(15), _, NowProps),
        \+ memberchk(proposed_amendment(co__purchase_to_pay__r9__r10, _, _, _), NowProps),
        \+ memberchk(proposed_amendment(cg__purchase_to_pay__disbursement__approve, _, _, _), NowProps),
        report_blocks(Now, meta(none, [], none, compare(Prev, Ids, [cg__purchase_to_pay__verification__compare-'']) ), Bs),
        memberchk(h2('Changes since the previous analysis'), Bs),
        memberchk(ul(Items), Bs),
        memberchk('Resolved: co__purchase_to_pay__r9__r10 — applied and no longer proposed.', Items),
        memberchk('Still proposed, rejected in the previous review: cg__purchase_to_pay__verification__compare.', Items),
        bridges_of(S2, 0) )).

test(review_status_reflects_the_last_decision) :-
    with_analysis([Dir]>>(
        decide(Dir, co__purchase_to_pay__r9__r10, rejected),
        decide(Dir, co__purchase_to_pay__r9__r10, accepted),
        review_status(Dir, Rows),
        memberchk(row(co__purchase_to_pay__r9__r10, custody_order, accepted, '', _), Rows),
        memberchk(row(cg__purchase_to_pay__disbursement__approve, control_gap, pending, '', _), Rows) )).

% 2. ------------------------------------------------------------------------------

test(missing_step_is_inserted_where_repair_placed_it) :-
    S = [action(m1, generate, clerk, erp, invoice, clerk, 'invoice:generated'),
         action(m4, approve, approver, erp, invoice, clerk, 'invoice:approved')],
    flatten_process_actions(S, P), once(repair_process(P, R)),
    member(B, R), B = action(BId, _, _, _, _, _, _), \+ memberchk(action(BId, _, _, _, _, _, _), S), !,
    apply_proposals(workspace(w, S, x),
                    [proposed_amendment(ms1, missing_step, add_step(w, B), provenance(repair, inferred_bridge, ''))],
                    workspace(w, S2, x), [applied(ms1, inserted(BId, before(m4)))]),
    bridges_of(S, NB0), NB0 > 0, bridges_of(S2, 0).

test(outcome_condition_is_absorbed_as_a_verified_branch) :-
    S = [action(w1, generate, warehouse, wms, parcel, warehouse, 'parcel:packed'),
         action(w2, ship, warehouse, courier, parcel, customer, 'parcel:shipped'),
         action(w3, receive, customer, courier, parcel, warehouse, 'parcel:received')],
    apply_proposals(workspace(w, S, x),
        [proposed_amendment(oc1, outcome_condition, add_outcome_condition(w, w2, receiver_exists, returned, correct),
                            provenance(outcome_symmetry, e, ''))],
        workspace(w, S2, x), [applied(oc1, outcome_branch(w2, returned, receiver_exists, correct))]),
    memberchk(exclusive_branch(outcome_gate(w2), [arm(intended, []), arm(returned, _)]), S2),
    bridges_of(S2, 0).

test(an_already_satisfied_order_is_skipped_not_reapplied) :-
    S = [action(a1, generate, x, t, doc, x, 'doc:generated'), action(a2, send, x, t, doc, y, 'doc:sent')],
    apply_proposals(workspace(w, S, x),
        [proposed_amendment(c1, custody_order, order(w, a1, a2), provenance(custody, r, ''))],
        workspace(w, S, x), [skipped(c1, already_satisfied)]).

test(a_control_with_no_candidate_is_skipped_with_its_reason) :-
    with_analysis([Dir]>>(
        decide(Dir, cg__purchase_to_pay__reporting_reconciliation__compare, accepted),
        apply_accepted(Dir, _, [skipped(cg__purchase_to_pay__reporting_reconciliation__compare,
                                        no_candidate(reporting_reconciliation, compare))], Ch),
        sub_atom(Ch, _, _, _, 'not applied') )).

% 3. ------------------------------------------------------------------------------

test(rejected_and_pending_proposals_are_never_applied) :-
    with_analysis([Dir]>>(
        decide(Dir, co__purchase_to_pay__r9__r10, rejected),
        apply_accepted(Dir, W2, [], _),
        load_out(Dir, W, _), W = workspace(_, S, _), W2 = workspace(_, S, applied(_, _, [])) )).

test(an_unknown_id_is_refused_and_nothing_is_written) :-
    with_analysis([Dir]>>(
        catch(decide(Dir, no_such_id, accepted), error(unknown_proposal(no_such_id), _), true),
        directory_file_path(Dir, 'review_log.pl', LF), \+ exists_file(LF) )).

% 4. ------------------------------------------------------------------------------

test(worked_example_round_trips_through_table_and_bpmn) :-
    example('purchase_to_pay.csv', CSV), intake(table(CSV), workspace(_, S, _), _),
    forall(member(F, [(table), bpmn]), ( roundtrip(F, purchase_to_pay, S, S2), S2 == S )).

test(applied_example_round_trips_through_table_and_bpmn) :-
    with_analysis([Dir]>>(
        decide(Dir, co__purchase_to_pay__r9__r10, accepted),
        decide(Dir, cg__purchase_to_pay__disbursement__approve, accepted),
        apply_accepted(Dir, workspace(_, S, _), _, _),
        forall(member(F, [(table), bpmn]), ( roundtrip(F, purchase_to_pay, S, S2), S2 == S )) )).

test(every_rf3_structure_round_trips_with_branches_and_loops) :-
    revise_run:domains(Ds), length(Ds, 20),
    findall(D, ( member(D, Ds), rf3_structure(D, S),
                 member(exclusive_branch(_, Arms), S), member(arm(_, As), Arms), last(As, loop_back(_)) ), WithLoops0),
    sort(WithLoops0, WithLoops), WithLoops \== [],
    forall(member(D, Ds),
           ( rf3_structure(D, S),
             forall(member(F, [(table), bpmn]), ( roundtrip(F, D, S, S2), S2 == S )) )).

% 5. ------------------------------------------------------------------------------

test(apply_and_export_are_deterministic) :-
    with_analysis([Dir]>>(
        decide(Dir, co__purchase_to_pay__r9__r10, accepted),
        decide(Dir, cg__purchase_to_pay__disbursement__approve, accepted),
        apply_accepted(Dir, W1, R1, C1), apply_accepted(Dir, W2, R2, C2),
        W1 == W2, R1 == R2, C1 == C2,
        write_applied(Dir, W1, C1),
        export_out(Dir, [table, bpmn, dot, changes], _),
        directory_file_path(Dir, export, ED),
        findall(F-T, ( member(B, ['purchase_to_pay.csv', 'purchase_to_pay.bpmn', 'purchase_to_pay.dot', 'changes.md']),
                       directory_file_path(ED, B, F), read_file_to_string(F, T, []) ), First),
        export_out(Dir, [table, bpmn, dot, changes], _),
        forall(member(F-T, First), ( read_file_to_string(F, T2, []), T2 == T )) )).

% 6. ------------------------------------------------------------------------------

test(review_and_export_assert_nothing) :-
    findall(C, clause(process_model:process_step_precedes(_, _, _), C), Before),
    with_analysis([Dir]>>(
        decide(Dir, cg__purchase_to_pay__disbursement__approve, accepted),
        apply_accepted(Dir, W, _, Ch), write_applied(Dir, W, Ch),
        export_out(Dir, [table, bpmn], _) )),
    findall(C, clause(process_model:process_step_precedes(_, _, _), C), After),
    Before == After.

:- end_tests(review).

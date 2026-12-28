% test_intake.pl — Phase XVII / R1 regression suite (src/intake.pl)
%
% Four intake formats into one validated workspace process, with errors that name
% the row and column (table, events), the element (bpmn) or the step (text). The
% text path replays a recorded live translation (claude-sonnet-5, 2026-10-11).
% Nothing is asserted; the library corpus is untouched. Standalone:
%   swipl -q -g "consult('tests/test_intake'),(run_intake_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_intake, [run_intake_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(intake)).
:- use_module(sempl(outcome_symmetry), [outcome_symmetry_snapshot/1]).

:- dynamic root_dir/1.
:- ( prolog_load_context(directory, D) -> retractall(root_dir(_)), assertz(root_dir(D)) ; true ).

ex(Name, F) :- root_dir(D), atomic_list_concat([D, '/../examples/intake/', Name], F).
fx(Name, F) :- root_dir(D), atomic_list_concat([D, '/fixtures/intake/', Name], F).

tmp_with(Content, Ext, F) :-
    tmp_file_stream(text, F0, S), close(S),
    atomic_list_concat([F0, '.', Ext], F),
    setup_call_cleanup(open(F, write, O), write(O, Content), close(O)).

ids(Acts, Ids) :- findall(I, member(action(I, _, _, _, _, _, _), Acts), Ids).

run_intake_tests :- run_tests(intake).

:- begin_tests(intake).

% --- step table ----------------------------------------------------------------

test(table_reads_the_worked_example) :-
    ex('purchase_to_pay.csv', F),
    intake(table(F), workspace(purchase_to_pay, Acts, table(F)), Diags),
    length(Acts, 12),
    memberchk(action(r10, generate, accounts_payable, erp, payment, supplier_invoice, 'payment:generated'), Acts),
    Diags == [warning(row(2), column(verb), mapped_synonym(create, generate))].

test(table_defaults_tool_input_and_result) :-
    tmp_with("id,verb,actor,object\ns1,send,Clerk,Invoice\n", csv, F),
    intake(table(F), workspace(_, [A], _), []),
    A == action(s1, send, clerk, clerk, invoice, clerk, 'invoice:sent').

test(unknown_verb_names_row_column_and_nearest_verbs) :-
    tmp_with("id,verb,actor,object\ns1,sned,clerk,invoice\n", csv, F),
    intake(table(F), W, Diags),
    W == none,
    Diags = [error(row(2), column(verb), unknown_verb(sned, nearest(Sugs)))],
    memberchk(send, Sugs).

test(missing_required_column_is_reported) :-
    tmp_with("id,verb,object\ns1,send,invoice\n", csv, F),
    intake(table(F), none, [error(header, missing_columns([actor]))]).

test(empty_required_cell_and_duplicate_id_are_reported) :-
    tmp_with("id,verb,actor,object\ns1,send,,invoice\ns2,send,a,x\ns2,receive,b,x\n", csv, F),
    intake(table(F), none, Diags),
    memberchk(error(row(2), column(actor), empty_required_cell), Diags),
    memberchk(error(row(4), column(id), duplicate_step_id(s2)), Diags).

% --- BPMN ------------------------------------------------------------------------

test(bpmn_tasks_lanes_and_branch) :-
    ex('purchase_to_pay.bpmn', F),
    intake(bpmn(F), workspace(_, S, _), Diags),
    \+ memberchk(error(_, _), Diags),
    memberchk(exclusive_branch(gw_match, Arms), S),
    Arms = [arm(matches, M), arm(mismatch, X)],
    ids(M, [t_gen_pay, t_send_pay]),
    ids(X, [t_gen_dispute, t_send_dispute, t_recv_dispute]),   % message-only follower joins its arm
    memberchk(action(t_send_po, send, buyer, buyer, purchase_order, supplier, 'purchase_order:sent'), S),
    memberchk(action(t_recv_po, receive, supplier, supplier, purchase_order, buyer, _), S).

test(bpmn_unmapped_element_is_listed_not_dropped) :-
    tmp_with("<?xml version=\"1.0\"?><bpmn:definitions xmlns:bpmn=\"http://www.omg.org/spec/BPMN/20100524/MODEL\"><bpmn:process id=\"p\"><bpmn:task id=\"t1\" name=\"Send invoice to customer\"/><bpmn:subProcess id=\"sp1\"/></bpmn:process></bpmn:definitions>", bpmn, F),
    intake(bpmn(F), workspace(_, [A], _), Diags),
    A = action(t1, send, actor, actor, invoice, customer, 'invoice:sent'),
    memberchk(warning(element(sp1), unmapped(subProcess)), Diags).

test(bpmn_unknown_task_verb_is_an_error_naming_the_task) :-
    tmp_with("<?xml version=\"1.0\"?><bpmn:definitions xmlns:bpmn=\"http://www.omg.org/spec/BPMN/20100524/MODEL\"><bpmn:process id=\"p\"><bpmn:task id=\"t1\" name=\"Frobnicate the ledger\"/></bpmn:process></bpmn:definitions>", bpmn, F),
    intake(bpmn(F), none, [error(element(t1), unknown_verb(_, task_name(_), nearest(_)))]).

% --- text (replayed live translation) --------------------------------------------

test(text_replay_gives_validated_steps_with_unquoted_results_accepted) :-
    ex('purchase_to_pay.txt', F), fx('purchase_to_pay_text_reply.txt', R),
    intake(text(F, adapter(replay, R)), workspace(_, Acts, _), Diags),
    \+ memberchk(error(_, _), Diags),
    length(Acts, 13),
    memberchk(action(s12, receive, supplier, bank_portal, payment, accounts_payable, 'payment:received'), Acts).

test(text_out_of_vocabulary_verb_names_the_step) :-
    tmp_with("chain([action(s1,send,a,a,x,b,'x:sent'), action(s2,teleport,b,b,x,a,'x:teleported')])", txt, R),
    ex('purchase_to_pay.txt', F),
    intake(text(F, adapter(replay, R)), none, Diags),
    memberchk(error(step(2), unknown_verb(teleport, nearest(_))), Diags).

test(text_without_a_language_model_is_refused) :-
    ex('purchase_to_pay.txt', F),
    intake(text(F, adapter(none)), none, [error(text, llm_required_for_text_intake)]).

% --- event log --------------------------------------------------------------------

test(event_log_maps_activities_and_lists_the_unmapped) :-
    ex('purchase_to_pay.csv', F), ex('purchase_to_pay_events.csv', L),
    intake(table(F), workspace(_, Acts, _), _),
    intake_events(L, Acts, Trace, Diags),
    length(Trace, 16),
    findall(C, member(observed(C, r11, 'payment:rejected_by_bank'), Trace), Cs), Cs == [c2, c3],
    Diags == [warning(activity('Call supplier'), unmapped(2))].

test(event_log_missing_column_is_reported) :-
    tmp_with("case,activity\nc1,Send payment\n", csv, L),
    ex('purchase_to_pay.csv', F), intake(table(F), workspace(_, Acts, _), _),
    intake_events(L, Acts, [], [error(header, missing_columns([timestamp]))]).

% --- isolation --------------------------------------------------------------------

test(intake_asserts_nothing_and_leaves_the_corpus_untouched) :-
    outcome_symmetry_snapshot(S0),
    ex('purchase_to_pay.bpmn', F), intake(bpmn(F), _, _),
    ex('purchase_to_pay.csv', G), intake(table(G), _, _),
    outcome_symmetry_snapshot(S1),
    S0 == S1.

:- end_tests(intake).

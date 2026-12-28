:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module(sempl(meta_semantic), [extract_transition_chain/2, signature_frequency/2, process_transition_chain/2, compare_process_recurring_transition_patterns/2, process_broadcast_transition_patterns/2, compare_process_broadcast_transition_patterns/2, shared_transition_motifs/2, shared_broadcast_transition_motifs/2, process_specific_transition_motifs/2, compare_process_transition_motifs/2, windows_research_transition_chain/1, windows_research_signature_frequency/1, sales_research_transition_chain/1, sales_research_signature_frequency/1, fraud_detection_transition_chain/1, fraud_detection_signature_frequency/1, incident_management_transition_chain/1, incident_management_signature_frequency/1, product_recall_transition_chain/1, product_recall_signature_frequency/1]).

:- begin_tests(meta_semantic).

test(extract_transition_chain_tracks_adjacent_patterns) :-
    Actions = [
        action(a1, send, alice, email, message, bob, 'message:sent'),
        action(a2, receive, bob, email, message, alice, 'message:received'),
        action(a3, monitor, bob, system, message, bob, 'message:monitored')
    ],
    once(extract_transition_chain(Actions, Chain)),
    Chain = [
        transition(a1, send, a2, receive, 'oa-cc-ao-t0-r0'),
        transition(a2, receive, a3, monitor, 'aa-t0-cc-o0-r0')
    ].

test(signature_frequency_counts_signatures) :-
    Chain = [
        transition(a1, send, a2, receive, known_one),
        transition(a2, receive, a3, monitor, known_two),
        transition(a3, monitor, a4, compare, known_two)
    ],
    once(signature_frequency(Chain, Frequencies)),
    Frequencies = [known_one-1, known_two-2].

test(windows_research_transition_chain_is_extractable) :-
    once(windows_research_transition_chain(Chain)),
    Chain \= [],
    once(member(transition(wrn1, transfer, wrn2, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(wrn5, monitor, wrn6, compare, 'aa-tt-cc-o0-r0'), Chain)).

test(windows_research_signature_frequency_reports_known_signatures) :-
    once(windows_research_signature_frequency(Frequencies)),
    once(member('oa-cc-ao-t0-r0'-_, Frequencies)),
    once(member('aa-t0-cc-o0-r0'-_, Frequencies)).

test(sales_research_transition_chain_is_extractable) :-
    once(sales_research_transition_chain(Chain)),
    Chain \= [],
    once(member(transition(sr1, transfer, sr2, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(sr24, send, sr25, receive, 'oa-cc-ao-t0-r0'), Chain)).

test(sales_research_signature_frequency_reports_known_signatures) :-
    once(sales_research_signature_frequency(Frequencies)),
    once(member('oa-cc-ao-t0-r0'-_, Frequencies)),
    once(member('aa-t0-co-o0-r0'-_, Frequencies)).

test(fraud_detection_transition_chain_is_extractable) :-
    once(fraud_detection_transition_chain(Chain)),
    Chain \= [],
    once(member(transition(fd2, send, fd3, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(fd17, monitor, fd18, compare, 'aa-tt-cc-o0-r0'), Chain)).

test(fraud_detection_signature_frequency_reports_known_signatures) :-
    once(fraud_detection_signature_frequency(Frequencies)),
    once(member('oa-cc-ao-t0-r0'-_, Frequencies)),
    once(member('aa-tt-c0-oa-r0'-_, Frequencies)).

test(incident_management_transition_chain_is_extractable) :-
    once(incident_management_transition_chain(Chain)),
    Chain \= [],
    % Linear main-sequence transitions
    once(member(transition(im15h, review, im15h1, approve, 'a0-t0-cc-oo-r0'), Chain)),
    once(member(transition(im15h1, approve, im15h2, generate, 'aa-tt-c0-co-r0'), Chain)),
    % Gate entry: approved arm already tested above; verify rejected arm entry (im15h → im15i)
    once(member(transition(im15h, review, im15i, approve, _), Chain)),
    % Gate exit: approved arm last step → next main-sequence action
    once(member(transition(im15h6, modify, im16, _, _), Chain)),
    % Intra-arm transitions for rejected arm
    once(member(transition(im15i, approve, im15i1, send, 'aa-t0-c0-o0-rc'), Chain)),
    % Linear broadcast transitions
    once(member(transition(im23b, send, im23c, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(im23f, send, im23g, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(im23j, receive, im23k, send, 'a0-t0-c0-oa-r0'), Chain)),
    once(member(transition(im23p, send, im23q, receive, 'oa-cc-ao-t0-r0'), Chain)),
    % problem_reopen_gate: entry to both arms from im52
    once(member(transition(im52, approve, im52a, send, 'aa-t0-c0-o0-rc'), Chain)),
    once(member(transition(im52, approve, im52d, approve, _), Chain)),
    % problem_reopen_gate: exit from rejected arm to im53 (no longer cross-arm to im52d)
    once(member(transition(im52c, review, im53, _, _), Chain)),
    % change_update_gate: entry to both arms from im53
    once(member(transition(im53, approve, im53a, send, 'aa-t0-c0-o0-rc'), Chain)),
    once(member(transition(im53, approve, im53f, approve, _), Chain)),
    % change_update_gate: intra-arm and exit transitions
    once(member(transition(im53c, review, im53d, send, 'aa-tt-cc-o0-r0'), Chain)),
    once(member(transition(im53e, receive, im54, _, _), Chain)),
    % Linear post-gate transitions
    once(member(transition(im39, send, im40, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(im45, notify, im46, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(im55b, approve, im55c, send, 'aa-t0-c0-o0-rc'), Chain)),
    once(member(transition(im59, review, im60, approve, 'a0-t0-cc-oo-r0'), Chain)).

test(incident_management_signature_frequency_reports_known_signatures) :-
    once(incident_management_signature_frequency(Frequencies)),
    once(member('oa-cc-ao-t0-r0'-_, Frequencies)),
    once(member('a0-t0-c0-oa-r0'-_, Frequencies)).

test(product_recall_transition_chain_is_extractable) :-
    once(product_recall_transition_chain(Chain)),
    Chain \= [],
    % Defect intake and legal assessment linear transitions
    once(member(transition(pr2, send, pr3, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(pr6, send, pr7, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(pr10, send, pr11, receive, 'oa-cc-ao-t0-r0'), Chain)),
    % recall_decision_gate: entry to rejected arm from pr11
    once(member(transition(pr11, receive, pr12r, approve, _), Chain)),
    % recall_decision_gate: entry to approved arm from pr11
    once(member(transition(pr11, receive, pr12a, approve, _), Chain)),
    % Broadcast transitions after gate
    once(member(transition(pr14, generate, pr15, send, _), Chain)),
    once(member(transition(pr15, send, pr16, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(pr20, generate, pr21, send, _), Chain)),
    once(member(transition(pr21, send, pr22, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(pr26, generate, pr27, send, _), Chain)),
    once(member(transition(pr27, send, pr28, receive, 'oa-cc-ao-t0-r0'), Chain)),
    % Restoration broadcast transitions
    once(member(transition(pr43, send, pr44, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(pr45, send, pr46, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(pr47, send, pr48, receive, 'oa-cc-ao-t0-r0'), Chain)),
    once(member(transition(pr49, send, pr50, receive, 'oa-cc-ao-t0-r0'), Chain)).

test(product_recall_signature_frequency_reports_known_signatures) :-
    once(product_recall_signature_frequency(Frequencies)),
    once(member('oa-cc-ao-t0-r0'-_, Frequencies)).

test(process_transition_chain_routes_product_recall) :-
    once(process_transition_chain(product_recall, Chain)),
    Chain \= [].

test(product_recall_broadcast_patterns_are_substantial) :-
    once(process_broadcast_transition_patterns(product_recall, BroadcastPatterns)),
    BroadcastPatterns \= [],
    % product_recall should have heavy send-receive due to 4-party broadcast fan-outs
    once(member(send-receive-_, BroadcastPatterns)).

test(compare_process_recurring_transition_patterns_reports_incident_model) :-
    once(compare_process_recurring_transition_patterns([incident_management], Comparison)),
    once(member(process_patterns(incident_management, IncidentPatterns), Comparison)),
    once(member(send-receive-35, IncidentPatterns)),
    once(member(receive-generate-14, IncidentPatterns)),
    once(member(generate-send-22, IncidentPatterns)),
    once(member(review-approve-5, IncidentPatterns)),
    once(member(approve-generate-4, IncidentPatterns)),
    once(member(approve-send-5, IncidentPatterns)),
    once(member(receive-send-6, IncidentPatterns)).

test(process_broadcast_transition_patterns_filters_to_broadcast_pairs) :-
    once(process_broadcast_transition_patterns(incident_management, BroadcastPatterns)),
    BroadcastPatterns = [generate-send-22, receive-generate-14, receive-send-6, send-receive-35].

test(compare_process_broadcast_transition_patterns_reports_cross_process_broadcast_profile) :-
    once(compare_process_broadcast_transition_patterns([windows, sales, incident_management], Comparison)),
    once(member(process_patterns(windows, WindowsBroadcast), Comparison)),
    once(member(process_patterns(sales, SalesBroadcast), Comparison)),
    once(member(process_patterns(incident_management, IncidentBroadcast), Comparison)),
    WindowsBroadcast = [generate-send-3, receive-generate-3, receive-send-2, send-receive-6],
    SalesBroadcast = [generate-send-9, receive-generate-8, receive-send-2, send-receive-12],
    IncidentBroadcast = [generate-send-22, receive-generate-14, receive-send-6, send-receive-35].

test(shared_broadcast_transition_motifs_reports_shared_broadcast_pairs) :-
    once(shared_broadcast_transition_motifs([windows, sales, incident_management], Shared)),
    once(member(motif(generate-send, [windows-3, sales-9, incident_management-22]), Shared)),
    once(member(motif(receive-generate, [windows-3, sales-8, incident_management-14]), Shared)),
    once(member(motif(receive-send, [windows-2, sales-2, incident_management-6]), Shared)),
    once(member(motif(send-receive, [windows-6, sales-12, incident_management-35]), Shared)).

test(compare_process_recurring_transition_patterns_reports_financial_model) :-
    once(compare_process_recurring_transition_patterns([windows, sales, fraud_detection], Comparison)),
    once(member(process_patterns(fraud_detection, FraudPatterns), Comparison)),
    once(member(send-receive-12, FraudPatterns)),
    once(member(receive-generate-8, FraudPatterns)),
    once(member(generate-send-8, FraudPatterns)).

test(compare_process_recurring_transition_patterns_reports_both_models) :-
    once(compare_process_recurring_transition_patterns([windows, sales], Comparison)),
    once(member(process_patterns(windows, WindowsPatterns), Comparison)),
    once(member(process_patterns(sales, SalesPatterns), Comparison)),
    once(member(send-receive-6, WindowsPatterns)),
    once(member(receive-send-2, WindowsPatterns)),
    once(member(send-receive-12, SalesPatterns)),
    once(member(receive-send-2, SalesPatterns)).

test(shared_transition_motifs_reports_cross_process_pairs) :-
    once(shared_transition_motifs([windows, sales], Shared)),
    once(member(motif(generate-send, [windows-3, sales-9]), Shared)),
    once(member(motif(receive-generate, [windows-3, sales-8]), Shared)),
    once(member(motif(receive-send, [windows-2, sales-2]), Shared)),
    once(member(motif(send-receive, [windows-6, sales-12]), Shared)).

test(process_specific_transition_motifs_separates_model_specific_pairs) :-
    once(process_specific_transition_motifs([windows, sales], Specific)),
    once(member(process_motifs(windows, WindowsSpecific), Specific)),
    once(member(process_motifs(sales, SalesSpecific), Specific)),
    once(member(generate-generate-2, WindowsSpecific)),
    once(member(generate-review-2, WindowsSpecific)),
    once(member(review-generate-2, WindowsSpecific)),
    SalesSpecific = [].

test(compare_process_transition_motifs_returns_shared_and_specific_views) :-
    once(compare_process_transition_motifs([windows, sales], motif_analysis(Shared, Specific))),
    once(member(motif(send-receive, [windows-6, sales-12]), Shared)),
    once(member(process_motifs(windows, WindowsSpecific), Specific)),
    once(member(generate-generate-2, WindowsSpecific)).

:- end_tests(meta_semantic).

run_meta_semantic_tests :-
    run_tests(meta_semantic).
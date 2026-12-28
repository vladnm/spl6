:- use_module(library(plunit), [run_tests/1]).
:- use_module('../data/transition_signatures', [transition_signature/3, transition_slot_map/4, transition_signature_for_actions/3, transition_slot_map_for_actions/4, all_transition_signatures/1, signature_fundamental_pair/3]).

:- begin_tests(transition_signatures).

% NOTE: update the count below whenever new signatures are added to
% data/transition_signatures.pl (currently 30, as of 2026-06-05).
test(registry_exposes_all_known_transition_signatures) :-
    once(all_transition_signatures(Signatures)),
    length(Signatures, 30),
    once(member(sig(send, receive, 'oa-cc-ao-t0-r0'), Signatures)),
    once(member(sig(receive, monitor, 'aa-t0-cc-o0-r0'), Signatures)),
    once(member(sig(approve, send, 'aa-t0-c0-o0-rc'), Signatures)),
    once(member(sig(activate, install, 'aa-t0-cc-o0-r0'), Signatures)),
    once(member(sig(receive, review, 'aa-tt-cc-o0-r0'), Signatures)),
    once(member(sig(approve, generate, 'aa-tt-c0-co-r0'), Signatures)),
    once(member(sig(request, receive, 'oa-cc-ao-t0-r0'), Signatures)),
    once(member(sig(generate, generate, 'aa-tt-c0-co-r0'), Signatures)).

test(slot_map_registry_exposes_all_known_connections) :-
    % NOTE: update the count below whenever slot maps change in
    % data/transition_signatures.pl (currently 76, as of 2026-06-05).
    once(findall(map(From, To, SourceSlot, TargetSlot),
                 transition_slot_map(From, To, SourceSlot, TargetSlot),
                 SlotMaps)),
    length(SlotMaps, 76),
    once(member(map(send, receive, 3, 0), SlotMaps)),
    once(member(map(approve, send, 4, 2), SlotMaps)),
    once(member(map(receive, activate, 2, 1), SlotMaps)),
    once(member(map(activate, install, 2, 2), SlotMaps)),
    once(member(map(review, approve, 3, 3), SlotMaps)),
    once(member(map(approve, generate, 2, 3), SlotMaps)),
    once(member(map(request, receive, 0, 3), SlotMaps)),
    once(member(map(generate, generate, 2, 3), SlotMaps)).

test(signature_and_slot_maps_stay_aligned_for_key_transitions) :-
    once(transition_signature(send, authenticate, 'oa-cc-ao-t0-r0')),
    once(findall(SourceSlot-TargetSlot,
                 transition_slot_map(send, authenticate, SourceSlot, TargetSlot),
                 SendAuthenticateMaps)),
    SendAuthenticateMaps = [3-0, 2-2, 0-3],
    once(transition_signature(receive, generate, 'aa-t0-co-o0-r0')),
    once(findall(SourceSlot-TargetSlot,
                 transition_slot_map(receive, generate, SourceSlot, TargetSlot),
                 ReceiveGenerateMaps)),
    ReceiveGenerateMaps = [0-0, 2-3],
    once(transition_signature(receive, review, 'aa-tt-cc-o0-r0')),
    once(findall(SourceSlot-TargetSlot,
                 transition_slot_map(receive, review, SourceSlot, TargetSlot),
                 ReceiveReviewMaps)),
    ReceiveReviewMaps = [0-0, 1-1, 2-2],
    once(transition_signature(approve, generate, 'aa-tt-c0-co-r0')),
    once(findall(SourceSlot-TargetSlot,
                 transition_slot_map(approve, generate, SourceSlot, TargetSlot),
                 ApproveGenerateMaps)),
    ApproveGenerateMaps = [0-0, 1-1, 2-3],
    once(transition_signature(request, receive, 'oa-cc-ao-t0-r0')),
    once(findall(SourceSlot-TargetSlot,
                 transition_slot_map(request, receive, SourceSlot, TargetSlot),
                 RequestReceiveMaps)),
    RequestReceiveMaps = [3-0, 2-2, 0-3],
    once(transition_signature(generate, generate, 'aa-tt-c0-co-r0')),
    once(findall(SourceSlot-TargetSlot,
                 transition_slot_map(generate, generate, SourceSlot, TargetSlot),
                 GenerateGenerateMaps)),
    GenerateGenerateMaps = [0-0, 1-1, 2-3].

    test(action_local_resolution_splits_mixed_pattern_pairs) :-
        ReviewSendFrom = action(a1, review, level1_consultant, incident_management_system,
                    status_update, incident_record, 'status_update:reviewed'),
        ReviewSendTo = action(a2, send, level1_consultant, incident_management_system,
                     incident_record, incident_owner, 'incident_record:assigned'),
        once(transition_signature_for_actions(ReviewSendFrom, ReviewSendTo, ReviewSendSignature)),
        ReviewSendSignature = 'aa-tt-c0-oc-r0',
        once(findall(SourceSlot-TargetSlot,
               transition_slot_map_for_actions(ReviewSendFrom, ReviewSendTo,
                                SourceSlot, TargetSlot),
               ReviewSendMaps)),
        ReviewSendMaps = [0-0, 1-1, 3-2],
        ReceiveSendFrom = action(a3, receive, service_owner, incident_management_system,
                     major_incident_notice, incident_management_coordinator,
                     'major_incident_notice:received'),
        ReceiveSendTo = action(a4, send, incident_management_coordinator, incident_management_system,
                      major_incident_notice, client,
                      'major_incident_notice:sent_to_client'),
        once(transition_signature_for_actions(ReceiveSendFrom, ReceiveSendTo, ReceiveSendSignature)),
        ReceiveSendSignature = 'a0-tt-cc-oa-r0',
        WindowsPayFrom = action(wrn25, pay, customer, credit_card,
                                home_premium_license, retail_store, 'license:paid'),
        WindowsPayTo = action(wrn26, send, payment_gateway, payment_gateway,
                              payment_authorization, accounting_system, 'payment_authorization:sent'),
        once(transition_signature_for_actions(WindowsPayFrom, WindowsPayTo, WindowsPaySignature)),
        WindowsPaySignature = 'a0-t0-c0-o0-r0',
        \+ transition_slot_map_for_actions(WindowsPayFrom, WindowsPayTo, _, _),
        RnaCompareFrom = action(rn7, compare, donor_regulatory_network, donor_regulatory_network,
                                inflammatory_cue, packaging_threshold, 'cue:above_threshold'),
        RnaCompareTo = action(rn8, generate, donor_nucleus, donor_nucleus,
                              pri_mirna, donor_genome, 'pri_mirna:generated'),
        once(transition_signature_for_actions(RnaCompareFrom, RnaCompareTo, RnaCompareSignature)),
        RnaCompareSignature = 'a0-t0-c0-o0-r0',
        IncidentBranchFrom = action(im15h6, modify, level1_consultant, incident_management_system,
                                    incident_record, fast_resolution_record, 'incident_record:closed_by_level1'),
        IncidentBranchTo = action(im15i, approve, client, client,
                                  status_update, resolution_notice, 'status_update:rejected_fast_resolution'),
        once(transition_signature_for_actions(IncidentBranchFrom, IncidentBranchTo, IncidentBranchSignature)),
        IncidentBranchSignature = 'a0-t0-c0-o0-r0',
        \+ transition_signature_for_actions(
            action(a5, foo, alice, tool_a, object_a, aux_a, 'object_a:foo'),
            action(a6, bar, bob, tool_b, object_b, aux_b, 'object_b:bar'),
            _).

% Every canonical transition_signature/3 entry must have a
% signature_fundamental_pair/3 entry so the introspection layer can tag it.
test(every_canonical_signature_has_fundamental_pair_tag) :-
    findall(From-To,
            ( transition_signature(From, To, _),
              \+ signature_fundamental_pair(From, To, _)
            ),
            Untagged),
    Untagged = [].

% Key spot-checks: verify fundamental-pair classifications are semantically correct.
test(fundamental_pair_spot_checks_are_semantically_correct) :-
    once(signature_fundamental_pair(send,         receive,      movement-movement)),
    once(signature_fundamental_pair(generate,     offer,        creation-movement)),
    once(signature_fundamental_pair(offer,        learn,        movement-perception)),
    once(signature_fundamental_pair(send,         authenticate, movement-decision_gate)),
    once(signature_fundamental_pair(authenticate, approve,      decision_gate-decision_gate)),
    once(signature_fundamental_pair(approve,      generate,     decision_gate-creation)),
    once(signature_fundamental_pair(receive,      activate,     movement-process_control)),
    once(signature_fundamental_pair(activate,     install,      process_control-movement)),
    % Synonymous source-to-receptor pairs must share the same fundamental type:
    once(signature_fundamental_pair(send,     receive,  movement-movement)),
    once(signature_fundamental_pair(notify,   receive,  movement-movement)),
    once(signature_fundamental_pair(request,  receive,  movement-movement)),
    once(signature_fundamental_pair(transfer, receive,  movement-movement)).

:- end_tests(transition_signatures).

run_transition_signatures_tests :-
    run_tests(transition_signatures).
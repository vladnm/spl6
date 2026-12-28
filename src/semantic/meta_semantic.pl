:- module(meta_semantic, [
    process_transition_chain/2,
    process_signature_frequency/2,
    process_recurring_transition_patterns/2,
    process_broadcast_transition_patterns/2,
    compare_process_recurring_transition_patterns/2,
    compare_process_broadcast_transition_patterns/2,
    shared_transition_motifs/2,
    shared_broadcast_transition_motifs/2,
    process_specific_transition_motifs/2,
    compare_process_transition_motifs/2,
    extract_transition_chain/2,
    chain_signatures/2,
    signature_frequency/2,
    recurring_transition_patterns/2,
    windows_research_transition_chain/1,
    windows_research_signature_frequency/1,
    sales_research_transition_chain/1,
    sales_research_signature_frequency/1,
    fraud_detection_transition_chain/1,
    fraud_detection_signature_frequency/1,
    incident_management_transition_chain/1,
    incident_management_signature_frequency/1,
    product_recall_transition_chain/1,
    product_recall_signature_frequency/1
]).
:- use_module('../sempl_paths').

:- use_module(library(lists)).
:- use_module(sempl(process_library_registry), [process_structured_actions/2]).
:- use_module(sempl_data(transition_signatures)).

process_transition_chain(Process, Chain) :-
    process_structured_actions(Process, Actions),
    extract_transition_chain(Actions, Chain).

process_signature_frequency(Process, Frequencies) :-
    process_transition_chain(Process, Chain),
    signature_frequency(Chain, Frequencies).

process_recurring_transition_patterns(Process, Recurring) :-
    process_transition_chain(Process, Chain),
    recurring_transition_patterns(Chain, Recurring).

process_broadcast_transition_patterns(Process, BroadcastPatterns) :-
    process_recurring_transition_patterns(Process, Recurring),
    include(broadcast_transition_pattern, Recurring, BroadcastPatterns).

compare_process_recurring_transition_patterns(Processes, Comparison) :-
    maplist(process_patterns_entry, Processes, Comparison).

compare_process_broadcast_transition_patterns(Processes, Comparison) :-
    maplist(process_broadcast_patterns_entry, Processes, Comparison).

shared_transition_motifs(Processes, Shared) :-
    compare_process_recurring_transition_patterns(Processes, Comparison),
    shared_transition_motifs_from_comparison(Comparison, Shared).

shared_broadcast_transition_motifs(Processes, Shared) :-
    compare_process_broadcast_transition_patterns(Processes, Comparison),
    shared_transition_motifs_from_comparison(Comparison, Shared).

process_specific_transition_motifs(Processes, Specific) :-
    compare_process_recurring_transition_patterns(Processes, Comparison),
    process_specific_transition_motifs_from_comparison(Comparison, Specific).

compare_process_transition_motifs(Processes, motif_analysis(Shared, Specific)) :-
    compare_process_recurring_transition_patterns(Processes, Comparison),
    shared_transition_motifs_from_comparison(Comparison, Shared),
    process_specific_transition_motifs_from_comparison(Comparison, Specific).

process_patterns_entry(Process, process_patterns(Process, Recurring)) :-
    once(process_recurring_transition_patterns(Process, Recurring)).

process_broadcast_patterns_entry(Process, process_patterns(Process, BroadcastPatterns)) :-
    once(process_broadcast_transition_patterns(Process, BroadcastPatterns)).

broadcast_transition_pattern(Pair-_) :-
    broadcast_pattern_pair(Pair).

broadcast_pattern_pair(send-receive).
broadcast_pattern_pair(receive-send).
broadcast_pattern_pair(generate-send).
broadcast_pattern_pair(receive-generate).

shared_transition_motifs_from_comparison(Comparison, Shared) :-
    all_recurring_pairs(Comparison, Pairs),
    include(shared_in_all_processes(Comparison), Pairs, SharedPairs),
    findall(motif(Pair, Counts),
            ( member(Pair, SharedPairs),
              motif_process_counts(Pair, Comparison, Counts)
            ),
            Shared).

process_specific_transition_motifs_from_comparison(Comparison, Specific) :-
    findall(process_motifs(Process, SpecificPatterns),
            ( member(process_patterns(Process, Recurring), Comparison),
              include(process_specific_pattern(Comparison), Recurring, SpecificPatterns)
            ),
            Specific).

all_recurring_pairs(Comparison, Pairs) :-
    findall(Pair,
            ( member(process_patterns(_, Recurring), Comparison),
              member(Pair-_, Recurring)
            ),
            RawPairs),
    sort(RawPairs, Pairs).

shared_in_all_processes(Comparison, Pair) :-
    forall(member(process_patterns(_, Recurring), Comparison),
           member(Pair-_, Recurring)).

motif_process_counts(Pair, Comparison, Counts) :-
    findall(Process-Count,
            ( member(process_patterns(Process, Recurring), Comparison),
              member(Pair-Count, Recurring)
            ),
            Counts).

process_specific_pattern(Comparison, Pair-_) :-
    \+ shared_in_all_processes(Comparison, Pair).

%! extract_transition_chain(+Actions:list, -Chain:list) is det.
%  Derives an ordered list of transition/5 terms from a structured action list.
%  Handles both plain action/7 terms and exclusive_branch/2 terms.  For each
%  exclusive_branch, all arms are traversed so that the frequency analysis
%  captures the complete transition signature profile across all possible paths.

% Empty or singleton list — no adjacent pairs.
extract_transition_chain([], []).
extract_transition_chain([_], []).

% Two adjacent plain actions.
extract_transition_chain([A1, A2|Rest],
                         [transition(Id1, P1, Id2, P2, Sig)|Chain]) :-
    A1 = action(Id1, P1, _, _, _, _, _),
    A2 = action(Id2, P2, _, _, _, _, _),
    !,
    ( transition_signature_for_actions(A1, A2, Sig) -> true ; Sig = unknown ),
    extract_transition_chain([A2|Rest], Chain).

% Plain action followed by an exclusive_branch.
% Generates: entry transitions (gate → first step of each arm),
%            intra-arm transitions for every arm, and
%            exit transitions (last step of each arm → next main-sequence action).
extract_transition_chain([A1, exclusive_branch(_GateId, Arms)|Rest], Chain) :-
    A1 = action(_, _, _, _, _, _, _),
    !,
    % Entry: gate action → first step of each arm.
    findall(EntryT,
            ( member(arm(_, [FirstArm|_]), Arms),
              arm_transition(A1, FirstArm, EntryT)
            ),
            EntryTs),
    % Intra-arm: all transitions within each arm.
    findall(ArmChain,
            ( member(arm(_, ArmActions), Arms),
              extract_transition_chain(ArmActions, ArmChain)
            ),
            IntraChains),
    append(IntraChains, IntraFlat),
    % Exit: last step of each arm → first action after the branch.
    ( Rest = [NextAction|_], NextAction = action(_, _, _, _, _, _, _) ->
        findall(ExitT,
                ( member(arm(_, ArmActions), Arms),
                  ArmActions \= [],
                  last(ArmActions, LastArm),
                  arm_transition(LastArm, NextAction, ExitT)
                ),
                ExitTs)
    ;
        ExitTs = []
    ),
    append([EntryTs, IntraFlat, ExitTs], BranchChain),
    extract_transition_chain(Rest, RestChain),
    append(BranchChain, RestChain, Chain).

% Standalone exclusive_branch at the head (rare, defensive).
extract_transition_chain([exclusive_branch(_GateId, Arms)|Rest], Chain) :-
    !,
    findall(ArmChain,
            ( member(arm(_, ArmActions), Arms),
              extract_transition_chain(ArmActions, ArmChain)
            ),
            IntraChains),
    append(IntraChains, IntraFlat),
    extract_transition_chain(Rest, RestChain),
    append(IntraFlat, RestChain, Chain).

%! arm_transition(+A1:compound, +A2:compound, -T:compound) is det.
%  Builds a single transition/5 term between two action/7 terms.
arm_transition(A1, A2, transition(Id1, P1, Id2, P2, Sig)) :-
    A1 = action(Id1, P1, _, _, _, _, _),
    A2 = action(Id2, P2, _, _, _, _, _),
    ( transition_signature_for_actions(A1, A2, Sig) -> true ; Sig = unknown ).

chain_signatures(Chain, Signatures) :-
    findall(Signature,
            member(transition(_, _, _, _, Signature), Chain),
            Signatures).

signature_frequency(Chain, Frequencies) :-
    chain_signatures(Chain, Signatures),
    msort(Signatures, Sorted),
    pack_counts(Sorted, Frequencies).

recurring_transition_patterns(Chain, Recurring) :-
    findall(P1-P2,
            member(transition(_, P1, _, P2, _), Chain),
            PatternPairs),
    msort(PatternPairs, Sorted),
    pack_counts(Sorted, Counts),
    include(recurring_count, Counts, Recurring).

recurring_count(_-Count) :-
    Count > 1.

pack_counts([], []).
pack_counts([Item|Rest], [Item-Count|Packed]) :-
    count_same(Rest, Item, 1, Count, Tail),
    pack_counts(Tail, Packed).

count_same([], _Item, Acc, Acc, []).
count_same([Item|Rest], Item, Acc, Count, Tail) :-
    !,
    Acc1 is Acc + 1,
    count_same(Rest, Item, Acc1, Count, Tail).
count_same(Rest, _Item, Acc, Acc, Rest).

windows_research_transition_chain(Chain) :-
    process_transition_chain(windows, Chain).

windows_research_signature_frequency(Frequencies) :-
    process_signature_frequency(windows, Frequencies).

sales_research_transition_chain(Chain) :-
    process_transition_chain(sales, Chain).

sales_research_signature_frequency(Frequencies) :-
    process_signature_frequency(sales, Frequencies).

fraud_detection_transition_chain(Chain) :-
    process_transition_chain(fraud_detection, Chain).

fraud_detection_signature_frequency(Frequencies) :-
    process_signature_frequency(fraud_detection, Frequencies).

incident_management_transition_chain(Chain) :-
    process_transition_chain(incident_management, Chain).

incident_management_signature_frequency(Frequencies) :-
    process_signature_frequency(incident_management, Frequencies).

product_recall_transition_chain(Chain) :-
    process_transition_chain(product_recall, Chain).

product_recall_signature_frequency(Frequencies) :-
    process_signature_frequency(product_recall, Frequencies).
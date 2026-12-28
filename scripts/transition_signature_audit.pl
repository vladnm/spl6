:- use_module('../src/sempl_paths').
:- use_module(library(lists)).

:- load_files(sempl(process_model), [if(not_loaded), imports([])]).
:- load_files('../data/transition_signatures.pl', [if(not_loaded), imports([])]).
:- load_files('../process_library/windows/windows.pl', [if(not_loaded), imports([])]).
:- load_files('../process_library/sales/sales.pl', [if(not_loaded), imports([])]).
:- load_files('../process_library/rna_transport/rna_transport.pl', [if(not_loaded), imports([])]).
:- load_files('../process_library/fraud_detection/fraud_detection.pl', [if(not_loaded), imports([])]).
:- load_files('../process_library/incident_management/incident_management.pl', [if(not_loaded), imports([])]).
:- load_files('../process_library/product_recall/product_recall.pl', [if(not_loaded), imports([])]).

main :-
    current_prolog_flag(argv, Argv),
    select_processes(Argv, Processes),
    audit_processes(Processes, Reports),
    print_audit_summary(Reports),
    ( has_unresolved_transitions(Reports) -> halt(1) ; halt(0) ).

select_processes([], [windows, sales, rna_transport, fraud_detection, incident_management, product_recall]).
select_processes(Names, Processes) :-
    maplist(atom_string, Processes, Names),
    forall(member(Process, Processes),
           known_process(Process)).

known_process(windows).
known_process(sales).
known_process(rna_transport).
known_process(fraud_detection).
known_process(incident_management).
known_process(product_recall).

audit_processes(Processes, Reports) :-
    maplist(audit_process, Processes, Reports).

audit_process(Process,
              report(Process, Total, GenericCount, InferredCount, UnresolvedTransitions)) :-
    process_actions(Process, Actions),
    process_model:repair_process(Actions, RepairedActions),
    adjacent_transitions(RepairedActions, Transitions),
    classify_transitions(Transitions, GenericTransitions, InferredTransitions, UnresolvedTransitions),
    length(Transitions, Total),
    length(GenericTransitions, GenericCount),
    length(InferredTransitions, InferredCount).

process_actions(windows, Actions) :-
    process_library_windows:normalized_actions(Actions).
process_actions(sales, Actions) :-
    process_library_sales:normalized_actions(Actions).
process_actions(rna_transport, Actions) :-
    process_library_rna_transport:normalized_actions(Actions).
process_actions(fraud_detection, Actions) :-
    process_library_fraud_detection:normalized_actions(Actions).
process_actions(incident_management, FlatActions) :-
    process_library_incident_management:normalized_actions(StructuredActions),
    process_model:flatten_process_actions(StructuredActions, FlatActions).
process_actions(product_recall, FlatActions) :-
    process_library_product_recall:normalized_actions(StructuredActions),
    process_model:flatten_process_actions(StructuredActions, FlatActions).

adjacent_transitions([], []).
adjacent_transitions([_], []).
adjacent_transitions([FromAction, ToAction|Rest],
                     [transition(FromAction, ToAction)|Transitions]) :-
    adjacent_transitions([ToAction|Rest], Transitions).

classify_transitions([], [], [], []).
classify_transitions([transition(FromAction, ToAction)|Rest],
                     GenericTransitions, InferredTransitions, UnresolvedTransitions) :-
    FromAction = action(FromId, FromPattern, _, _, _, _, _),
    ToAction = action(ToId, ToPattern, _, _, _, _, _),
    ( transition_signatures:transition_signature(FromPattern, ToPattern, Signature) ->
        GenericTransitions = [generic(FromId, FromPattern, ToId, ToPattern, Signature)|GenericRest],
        InferredTransitions = InferredRest,
        UnresolvedTransitions = UnresolvedRest
    ; transition_signatures:transition_signature_for_actions(FromAction, ToAction, Signature) ->
        GenericTransitions = GenericRest,
        InferredTransitions = [inferred(FromId, FromPattern, ToId, ToPattern, Signature)|InferredRest],
        UnresolvedTransitions = UnresolvedRest
    ; GenericTransitions = GenericRest,
      InferredTransitions = InferredRest,
      UnresolvedTransitions = [unresolved(FromId, FromPattern, ToId, ToPattern)|UnresolvedRest]
    ),
    classify_transitions(Rest, GenericRest, InferredRest, UnresolvedRest).

print_audit_summary(Reports) :-
    length(Reports, ProcessCount),
    format('Transition-signature audit scanned ~w process(es).~n', [ProcessCount]),
    forall(member(report(Process, Total, GenericCount, InferredCount, Unresolved), Reports),
           ( length(Unresolved, UnresolvedCount),
             format('~w: total=~w generic=~w inferred=~w unresolved=~w~n',
                    [Process, Total, GenericCount, InferredCount, UnresolvedCount])
           )),
    print_unresolved_summary(Reports).

print_unresolved_summary(Reports) :-
    collect_unresolved_pairs(Reports, PairCounts, Examples),
    ( PairCounts = [] ->
        writeln('No unresolved adjacent transitions detected.')
    ; writeln('Unresolved adjacent pattern pairs:'),
      forall(member(Count-(Process:FromPattern->ToPattern), PairCounts),
             format('  ~w  ~w  ~w -> ~w~n', [Count, Process, FromPattern, ToPattern])),
      writeln('Example unresolved transitions:'),
      forall(member(example(Process, FromId, FromPattern, ToId, ToPattern), Examples),
             format('  ~w  ~w:~w -> ~w:~w~n',
                    [Process, FromId, FromPattern, ToId, ToPattern]))
    ).

collect_unresolved_pairs(Reports, PairCounts, Examples) :-
    findall(Process:FromPattern->ToPattern,
            ( member(report(Process, _, _, _, Unresolved), Reports),
              member(unresolved(_, FromPattern, _, ToPattern), Unresolved)
            ),
            RawPairs),
    msort(RawPairs, SortedPairs),
    pack_counts(SortedPairs, PairCounts),
    findall(example(Process, FromId, FromPattern, ToId, ToPattern),
            ( member(report(Process, _, _, _, Unresolved), Reports),
              member(unresolved(FromId, FromPattern, ToId, ToPattern), Unresolved)
            ),
            RawExamples),
    sort(RawExamples, SortedExamples),
    limit_examples(SortedExamples, Examples).

limit_examples(Examples, Limited) :-
    length(Prefix, 10),
    append(Prefix, _Rest, Examples), !,
    Limited = Prefix.
limit_examples(Examples, Examples).

pack_counts([], []).
pack_counts([Item|Rest], [Count-Item|Packed]) :-
    count_same(Rest, Item, 1, Count, Tail),
    pack_counts(Tail, Packed).

count_same([], _Item, Acc, Acc, []).
count_same([Item|Rest], Item, Acc, Count, Tail) :-
    !,
    Acc1 is Acc + 1,
    count_same(Rest, Item, Acc1, Count, Tail).
count_same(Rest, _Item, Acc, Acc, Rest).

has_unresolved_transitions(Reports) :-
    member(report(_, _, _, _, Unresolved), Reports),
    Unresolved \= [].

:- initialization(main, main).
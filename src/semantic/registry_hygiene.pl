:- module(registry_hygiene, [
    registry_hygiene_report/2,
    print_registry_hygiene_report/1,
    has_registry_hygiene_failures/1
]).
:- use_module('../sempl_paths').

:- use_module(library(lists)).
:- use_module(sempl(process_library_registry), [process_actions/2]).

:- load_files(sempl(process_model), [if(not_loaded), imports([])]).
:- load_files(sempl_data(patterns), [if(not_loaded), imports([])]).
:- load_files(sempl_data(transition_signatures), [if(not_loaded), imports([])]).

registry_hygiene_report(Processes, report(Processes, PatternReport, TransitionReport)) :-
    collect_corpus(Processes, Corpus),
    pattern_hygiene(Corpus, PatternReport),
    transition_hygiene(Corpus, TransitionReport).

has_registry_hygiene_failures(report(_, PatternReport, _TransitionReport)) :-
    pattern_hygiene_failures(PatternReport), !.
has_registry_hygiene_failures(report(_, _, TransitionReport)) :-
    transition_hygiene_failures(TransitionReport).

print_registry_hygiene_report(report(Processes, PatternReport, TransitionReport)) :-
    length(Processes, ProcessCount),
    format('Registry hygiene audit scanned ~w process(es).~n', [ProcessCount]),
    print_pattern_hygiene(PatternReport),
    print_transition_hygiene(TransitionReport).

collect_corpus(Processes, Corpus) :-
    findall(process(Process, RepairedActions),
            ( member(Process, Processes),
              process_actions(Process, Actions),
              process_model:repair_process(Actions, RepairedActions)
            ),
            Corpus).

pattern_hygiene(Corpus,
                pattern_hygiene(UsedPatterns, MissingPatterns, StalePatterns,
                                DuplicateCanonicalAtoms, DuplicateSurfaceLabels)) :-
    used_pattern_atoms(Corpus, UsedPatterns),
    registry_pattern_atoms(RawCanonicalMappings, RegistryPatterns),
    registry_pattern_labels(RawSurfaceMappings, _RegistryLabels),
    subtract(UsedPatterns, RegistryPatterns, MissingPatterns),
    subtract(RegistryPatterns, UsedPatterns, StalePatterns),
    duplicate_canonical_atoms(RawCanonicalMappings, DuplicateCanonicalAtoms),
    duplicate_surface_labels(RawSurfaceMappings, DuplicateSurfaceLabels).

used_pattern_atoms(Corpus, UsedPatterns) :-
    findall(Pattern,
            ( member(process(_, Actions), Corpus),
              member(action(_, Pattern, _, _, _, _, _), Actions)
            ),
            RawPatterns),
    sort(RawPatterns, UsedPatterns).

registry_pattern_atoms(RawMappings, RegistryPatterns) :-
    findall(Code-Pattern, patterns:pattern_atom(Code, Pattern), RawMappings),
    findall(Pattern, member(_-Pattern, RawMappings), RawPatterns),
    sort(RawPatterns, RegistryPatterns).

registry_pattern_labels(RawMappings, Labels) :-
    findall(Code-Label, patterns:pattern(Code, Label), RawMappings),
    findall(Label, member(_-Label, RawMappings), RawLabels),
    sort(RawLabels, Labels).

duplicate_canonical_atoms(RawMappings, Duplicates) :-
    setof(Pattern, Code^(member(Code-Pattern, RawMappings)), Patterns),
    findall(duplicate_canonical_atom(Pattern, Codes),
            ( member(Pattern, Patterns),
              findall(Code, member(Code-Pattern, RawMappings), RawCodes),
              sort(RawCodes, Codes),
              length(Codes, Count),
              Count > 1
            ),
            Duplicates), !.
duplicate_canonical_atoms(_, []).

duplicate_surface_labels(RawMappings, Duplicates) :-
    setof(Label, Code^(member(Code-Label, RawMappings)), Labels),
    findall(duplicate_surface_label(Label, Codes),
            ( member(Label, Labels),
              findall(Code, member(Code-Label, RawMappings), RawCodes),
              sort(RawCodes, Codes),
              length(Codes, Count),
              Count > 1
            ),
            Duplicates), !.
duplicate_surface_labels(_, []).

transition_hygiene(Corpus,
                   transition_hygiene(ObservedSummary,
                                      DuplicateRegistryEntries,
                                      ConflictingRegistryPairs,
                                      StaleRegistryEntries,
                                      MissingSlotMapPairs,
                                      OrphanSlotMapPairs,
                                      DuplicateSlotMaps,
                                      MixedContextPairs,
                                      RecurringPairs)) :-
    observed_transitions(Corpus, ObservedTransitions),
    observed_summary(ObservedTransitions, ObservedSummary),
    registry_transition_entries(RawRegistryEntries, RegistryEntries),
    registry_slot_map_entries(RawSlotMaps, SlotMapPairs),
    duplicate_exact_entries(RawRegistryEntries, DuplicateRegistryEntries),
    conflicting_registry_pairs(RegistryEntries, ConflictingRegistryPairs),
    stale_registry_entries(RegistryEntries, ObservedTransitions, StaleRegistryEntries),
    missing_slot_map_pairs(RegistryEntries, SlotMapPairs, MissingSlotMapPairs),
    orphan_slot_map_pairs(RegistryEntries, SlotMapPairs, OrphanSlotMapPairs),
    duplicate_exact_entries(RawSlotMaps, DuplicateSlotMaps),
    mixed_context_pairs(ObservedTransitions, MixedContextPairs),
    recurring_pair_signatures(ObservedTransitions, RecurringPairs).

observed_transitions(Corpus, ObservedTransitions) :-
    findall(observed(Process, FromId, FromPattern, ToId, ToPattern, Signature, Kind),
            ( member(process(Process, Actions), Corpus),
              adjacent_transitions(Actions, Transitions),
              member(transition(FromAction, ToAction), Transitions),
              FromAction = action(FromId, FromPattern, _, _, _, _, _),
              ToAction = action(ToId, ToPattern, _, _, _, _, _),
              resolve_transition_kind(FromAction, ToAction, Signature, Kind)
            ),
            ObservedTransitions).

adjacent_transitions([], []).
adjacent_transitions([_], []).
adjacent_transitions([FromAction, ToAction|Rest],
                     [transition(FromAction, ToAction)|Transitions]) :-
    adjacent_transitions([ToAction|Rest], Transitions).

resolve_transition_kind(action(_, FromPattern, _, _, _, _, _),
                        action(_, ToPattern, _, _, _, _, _),
                        Signature,
                        generic) :-
    transition_signatures:transition_signature(FromPattern, ToPattern, Signature), !.
resolve_transition_kind(FromAction, ToAction, Signature, local) :-
    transition_signatures:transition_signature_for_actions(FromAction, ToAction, Signature), !.
resolve_transition_kind(_, _, unknown, unresolved).

observed_summary(ObservedTransitions,
                 observed_summary(GenericCount, LocalCount, UnresolvedCount)) :-
    include(is_generic_transition, ObservedTransitions, GenericTransitions),
    include(is_local_transition, ObservedTransitions, LocalTransitions),
    include(is_unresolved_transition, ObservedTransitions, UnresolvedTransitions),
    length(GenericTransitions, GenericCount),
    length(LocalTransitions, LocalCount),
    length(UnresolvedTransitions, UnresolvedCount).

is_generic_transition(observed(_, _, _, _, _, _, generic)).
is_local_transition(observed(_, _, _, _, _, _, local)).
is_unresolved_transition(observed(_, _, _, _, _, _, unresolved)).

registry_transition_entries(RawEntries, RegistryEntries) :-
    findall(sig(FromPattern, ToPattern, Signature),
            transition_signatures:transition_signature(FromPattern, ToPattern, Signature),
            RawEntries),
    sort(RawEntries, RegistryEntries).

registry_slot_map_entries(RawEntries, SlotMapPairs) :-
    findall(map(FromPattern, ToPattern, SourceSlot, TargetSlot),
            transition_signatures:transition_slot_map(FromPattern, ToPattern, SourceSlot, TargetSlot),
            RawEntries),
    findall(pair(FromPattern, ToPattern),
            member(map(FromPattern, ToPattern, _, _), RawEntries),
            RawPairs),
    sort(RawPairs, SlotMapPairs).

duplicate_exact_entries(RawEntries, Duplicates) :-
    msort(RawEntries, SortedEntries),
    duplicate_run_entries(SortedEntries, Duplicates).

duplicate_run_entries([], []).
duplicate_run_entries([Entry|Rest], Duplicates) :-
    take_same_entries(Rest, Entry, 1, Count, Tail),
    ( Count > 1 ->
        Duplicates = [duplicate_entry(Entry, Count)|More]
    ;   Duplicates = More
    ),
    duplicate_run_entries(Tail, More).

take_same_entries([], _Entry, Count, Count, []).
take_same_entries([Entry|Rest], Entry, Acc, Count, Tail) :-
    !,
    Acc1 is Acc + 1,
    take_same_entries(Rest, Entry, Acc1, Count, Tail).
take_same_entries(Rest, _Entry, Count, Count, Rest).

conflicting_registry_pairs(RegistryEntries, Conflicts) :-
    setof(pair(FromPattern, ToPattern),
          Signature^(member(sig(FromPattern, ToPattern, Signature), RegistryEntries)),
          Pairs),
    findall(conflicting_pair(FromPattern, ToPattern, Signatures),
            ( member(pair(FromPattern, ToPattern), Pairs),
              findall(Signature,
                      member(sig(FromPattern, ToPattern, Signature), RegistryEntries),
                      RawSignatures),
              sort(RawSignatures, Signatures),
              length(Signatures, Count),
              Count > 1
            ),
            Conflicts), !.
conflicting_registry_pairs(_, []).

stale_registry_entries(RegistryEntries, ObservedTransitions, StaleEntries) :-
    findall(stale_signature(FromPattern, ToPattern, Signature),
            ( member(sig(FromPattern, ToPattern, Signature), RegistryEntries),
              \+ member(observed(_, _, FromPattern, _, ToPattern, Signature, _), ObservedTransitions)
            ),
            StaleEntries).

missing_slot_map_pairs(RegistryEntries, SlotMapPairs, MissingPairs) :-
    findall(missing_slot_map_pair(FromPattern, ToPattern),
            ( member(sig(FromPattern, ToPattern, _), RegistryEntries),
              \+ member(pair(FromPattern, ToPattern), SlotMapPairs)
            ),
            RawMissing),
    sort(RawMissing, MissingPairs).

orphan_slot_map_pairs(RegistryEntries, SlotMapPairs, OrphanPairs) :-
    findall(orphan_slot_map_pair(FromPattern, ToPattern),
            ( member(pair(FromPattern, ToPattern), SlotMapPairs),
              \+ member(sig(FromPattern, ToPattern, _), RegistryEntries)
            ),
            RawOrphans),
    sort(RawOrphans, OrphanPairs).

mixed_context_pairs(ObservedTransitions, MixedPairs) :-
    include(resolved_transition, ObservedTransitions, ResolvedTransitions),
    setof(pair(FromPattern, ToPattern),
          Process^FromId^ToId^Signature^Kind^
          member(observed(Process, FromId, FromPattern, ToId, ToPattern, Signature, Kind), ResolvedTransitions),
          Pairs),
    findall(mixed_context_pair(FromPattern, ToPattern, Variants),
            ( member(pair(FromPattern, ToPattern), Pairs),
              pair_signature_variants(ResolvedTransitions, FromPattern, ToPattern, Variants),
              length(Variants, VariantCount),
              VariantCount > 1
            ),
            MixedPairs), !.
mixed_context_pairs(_, []).

resolved_transition(observed(_, _, _, _, _, _, generic)).
resolved_transition(observed(_, _, _, _, _, _, local)).

pair_signature_variants(ObservedTransitions, FromPattern, ToPattern, Variants) :-
    setof(Signature,
          Process^FromId^ToId^Kind^
          member(observed(Process, FromId, FromPattern, ToId, ToPattern, Signature, Kind), ObservedTransitions),
          Signatures),
    findall(variant(Signature, Count, Processes),
            ( member(Signature, Signatures),
              findall(Process,
                      member(observed(Process, _, FromPattern, _, ToPattern, Signature, _), ObservedTransitions),
                      RawProcesses),
              length(RawProcesses, Count),
              sort(RawProcesses, Processes)
            ),
            Variants).

recurring_pair_signatures(ObservedTransitions, RecurringPairs) :-
    include(resolved_transition, ObservedTransitions, ResolvedTransitions),
    setof(pair_signature(FromPattern, ToPattern, Signature),
          Process^FromId^ToId^Kind^
          member(observed(Process, FromId, FromPattern, ToId, ToPattern, Signature, Kind), ResolvedTransitions),
          PairSignatures),
    findall(recurring_pair_signature(FromPattern, ToPattern, Signature, Count, Processes),
            ( member(pair_signature(FromPattern, ToPattern, Signature), PairSignatures),
              findall(Process,
                      member(observed(Process, _, FromPattern, _, ToPattern, Signature, _), ResolvedTransitions),
                      RawProcesses),
              length(RawProcesses, Count),
              Count > 1,
              sort(RawProcesses, Processes)
            ),
            RecurringPairs), !.
recurring_pair_signatures(_, []).

pattern_hygiene_failures(pattern_hygiene(_UsedPatterns, MissingPatterns, StalePatterns,
                                        DuplicateCanonicalAtoms, DuplicateSurfaceLabels)) :-
    ( MissingPatterns \= []
    ; StalePatterns \= []
    ; DuplicateCanonicalAtoms \= []
    ; DuplicateSurfaceLabels \= []
    ).

transition_hygiene_failures(transition_hygiene(_ObservedSummary,
                                               DuplicateRegistryEntries,
                                               ConflictingRegistryPairs,
                                               StaleRegistryEntries,
                                               MissingSlotMapPairs,
                                               OrphanSlotMapPairs,
                                               DuplicateSlotMaps,
                                               _MixedContextPairs,
                                               _RecurringPairs)) :-
    ( DuplicateRegistryEntries \= []
    ; ConflictingRegistryPairs \= []
    ; StaleRegistryEntries \= []
    ; MissingSlotMapPairs \= []
    ; OrphanSlotMapPairs \= []
    ; DuplicateSlotMaps \= []
    ).

print_pattern_hygiene(pattern_hygiene(UsedPatterns, MissingPatterns, StalePatterns,
                                      DuplicateCanonicalAtoms, DuplicateSurfaceLabels)) :-
    length(UsedPatterns, UsedCount),
    length(MissingPatterns, MissingCount),
    length(StalePatterns, StaleCount),
    length(DuplicateCanonicalAtoms, DuplicateAtomCount),
    length(DuplicateSurfaceLabels, DuplicateLabelCount),
    format('Pattern registry: used=~w missing=~w stale=~w duplicate_atoms=~w duplicate_labels=~w~n',
           [UsedCount,
        MissingCount,
        StaleCount,
        DuplicateAtomCount,
        DuplicateLabelCount]),
    print_simple_list('Missing canonical pattern atoms', MissingPatterns),
    print_simple_list('Stale canonical pattern atoms', StalePatterns),
    print_duplicate_canonical_atoms(DuplicateCanonicalAtoms),
    print_duplicate_surface_labels(DuplicateSurfaceLabels).

print_transition_hygiene(transition_hygiene(observed_summary(GenericCount, LocalCount, UnresolvedCount),
                                            DuplicateRegistryEntries,
                                            ConflictingRegistryPairs,
                                            StaleRegistryEntries,
                                            MissingSlotMapPairs,
                                            OrphanSlotMapPairs,
                                            DuplicateSlotMaps,
                                            MixedContextPairs,
                                            RecurringPairs)) :-
                            length(StaleRegistryEntries, StaleCount),
                            length(ConflictingRegistryPairs, ConflictCount),
                            length(DuplicateRegistryEntries, DuplicateEntryCount),
                            length(MissingSlotMapPairs, MissingSlotMapCount),
                            length(OrphanSlotMapPairs, OrphanSlotMapCount),
                            length(DuplicateSlotMaps, DuplicateSlotMapCount),
                            length(MixedContextPairs, MixedContextCount),
                            length(RecurringPairs, RecurringCount),
    format('Transition registry: observed_generic=~w observed_local=~w unresolved=~w stale=~w conflicts=~w duplicate_entries=~w missing_slot_maps=~w orphan_slot_maps=~w duplicate_slot_maps=~w mixed_context_pairs=~w recurring_pairs=~w~n',
           [GenericCount,
            LocalCount,
            UnresolvedCount,
                                StaleCount,
                                ConflictCount,
                                DuplicateEntryCount,
                                MissingSlotMapCount,
                                OrphanSlotMapCount,
                                DuplicateSlotMapCount,
                                MixedContextCount,
                                RecurringCount]),
    print_term_list('Duplicate registry entries', DuplicateRegistryEntries),
    print_term_list('Conflicting registry pairs', ConflictingRegistryPairs),
    print_term_list('Stale generic transition signatures', StaleRegistryEntries),
    print_term_list('Missing slot-map pairs', MissingSlotMapPairs),
    print_term_list('Orphan slot-map pairs', OrphanSlotMapPairs),
    print_term_list('Duplicate slot maps', DuplicateSlotMaps),
    print_mixed_context_pairs(MixedContextPairs),
    print_recurring_pairs(RecurringPairs).

print_simple_list(_Title, []).
print_simple_list(Title, Items) :-
    Items \= [],
    format('~w:~n', [Title]),
    forall(member(Item, Items),
           format('  - ~w~n', [Item])).

print_term_list(_Title, []).
print_term_list(Title, Terms) :-
    Terms \= [],
    format('~w:~n', [Title]),
    forall(member(Term, Terms),
           format('  - ~q~n', [Term])).

print_duplicate_canonical_atoms([]).
print_duplicate_canonical_atoms(Duplicates) :-
    format('Duplicate canonical pattern atoms:~n', []),
    forall(member(duplicate_canonical_atom(Pattern, Codes), Duplicates),
           format('  - ~w <= ~w~n', [Pattern, Codes])).

print_duplicate_surface_labels([]).
print_duplicate_surface_labels(Duplicates) :-
    format('Duplicate surface labels:~n', []),
    forall(member(duplicate_surface_label(Label, Codes), Duplicates),
           format('  - ~w <= ~w~n', [Label, Codes])).

print_mixed_context_pairs([]).
print_mixed_context_pairs(MixedPairs) :-
    format('Mixed-context transition pairs:~n', []),
    forall(member(mixed_context_pair(FromPattern, ToPattern, Variants), MixedPairs),
           ( format('  - ~w -> ~w~n', [FromPattern, ToPattern]),
             forall(member(variant(Signature, Count, Processes), Variants),
                    format('      ~w  count=~w  processes=~w~n', [Signature, Count, Processes]))
           )).

print_recurring_pairs([]).
print_recurring_pairs(RecurringPairs) :-
    format('Recurring same-signature pairs:~n', []),
    forall(member(recurring_pair_signature(FromPattern, ToPattern, Signature, Count, Processes), RecurringPairs),
           format('  - ~w -> ~w  ~w  count=~w  processes=~w~n',
                  [FromPattern, ToPattern, Signature, Count, Processes])).

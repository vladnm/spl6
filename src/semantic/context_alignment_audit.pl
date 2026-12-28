:- module(context_alignment_audit, [
    context_alignment_audit_report/2,
    context_alignment_audit_report/3,
    context_alignment_audit_report_for_paths/2,
    generate_research_dump_paths/2,
    print_context_alignment_audit_report/1,
    has_context_alignment_mismatches/1
]).
:- use_module('../sempl_paths').

:- use_module(library(lists)).
:- use_module(sempl(process_library_registry), [available_processes/1, process_log_dir_name/2, resolve_process_selection/2]).
:- use_module(sempl(process_library_runner), [run_process_session/2]).

context_alignment_audit_report(Selections, Report) :-
    context_alignment_audit_report(Selections, [], Report).

context_alignment_audit_report(Selections, Options, Report) :-
    ( option_enabled(refresh, Options) ->
        generate_research_dump_paths(Selections, DumpPaths)
    ; dump_paths_for_selections(Selections, DumpPaths)
    ),
    context_alignment_audit_report_for_paths(DumpPaths, Report).

option_enabled(Name, Options) :-
    memberchk(Name=true, Options), !.
option_enabled(Name, Options) :-
    memberchk(Name, Options).

generate_research_dump_paths(Selections, DumpPaths) :-
    selected_research_processes(Selections, Processes),
    maplist(generate_process_dump_path, Processes, RawDumpPaths),
    sort(RawDumpPaths, DumpPaths).

generate_process_dump_path(Process, DumpPath) :-
    process_dump_glob(Process, Glob),
    expand_file_name(Glob, BeforePaths),
    run_process_session(Process, _GeneratedDumpPath),
    expand_file_name(Glob, AfterPaths),
    subtract(AfterPaths, BeforePaths, NewPaths),
    select_generated_dump_path(AfterPaths, NewPaths, DumpPath).

process_dump_glob(Process, Glob) :-
    process_log_dir_name(Process, LogDir),
    format(atom(Glob), 'logs/~w/*-agent_memory.pl', [LogDir]).

select_generated_dump_path(_AfterPaths, [DumpPath], DumpPath) :- !.
select_generated_dump_path(_AfterPaths, NewPaths, DumpPath) :-
    NewPaths \= [],
    sort(NewPaths, SortedNewPaths),
    last(SortedNewPaths, DumpPath), !.
select_generated_dump_path(AfterPaths, [], DumpPath) :-
    sort(AfterPaths, SortedPaths),
    last(SortedPaths, DumpPath).

context_alignment_audit_report_for_paths(DumpPaths,
                                         report(DumpCount,
                                                ProcessSummaries,
                                                MismatchCounts,
                                                MismatchExamples)) :-
    maplist(read_dump_report, DumpPaths, DumpReports),
    length(DumpReports, DumpCount),
    process_summaries(DumpReports, ProcessSummaries),
    collect_mismatch_entries(DumpReports, MismatchEntries),
    mismatch_counts(MismatchEntries, MismatchCounts),
    mismatch_examples(MismatchEntries, MismatchExamples).

has_context_alignment_mismatches(report(_, _, MismatchCounts, _)) :-
    MismatchCounts \= [].

print_context_alignment_audit_report(report(DumpCount,
                                            ProcessSummaries,
                                            MismatchCounts,
                                            MismatchExamples)) :-
    format('Context-alignment audit scanned ~w dump(s).~n', [DumpCount]),
    ( DumpCount =:= 0 ->
        writeln('No agent-memory dump artifacts found under logs/.')
    ; forall(member(process_summary(Process, ProcessDumpCount, MatchCount,
                                    CompatibleCount, MismatchCount, UndeclaredCount),
                   ProcessSummaries),
             format('~w: dumps=~w match=~w compatible_mixed=~w mismatch=~w no_declared=~w~n',
                    [Process, ProcessDumpCount, MatchCount, CompatibleCount, MismatchCount, UndeclaredCount])),
      print_mismatch_summary(MismatchCounts, MismatchExamples)
    ).

dump_paths_for_selections([], DumpPaths) :-
    expand_file_name('logs/*/*-agent_memory.pl', RawDumpPaths),
    sort(RawDumpPaths, DumpPaths).
dump_paths_for_selections(Selections, DumpPaths) :-
    findall(Path,
            ( member(Selection, Selections),
              selection_dump_glob(Selection, Glob),
              expand_file_name(Glob, SelectionPaths),
              member(Path, SelectionPaths)
            ),
            RawDumpPaths),
    sort(RawDumpPaths, DumpPaths).

selection_dump_glob(Selection, Glob) :-
    resolve_process_selection(Selection, Domain),
    process_log_dir_name(Domain, LogDir),
    format(atom(Glob), 'logs/~w/*-agent_memory.pl', [LogDir]).

selected_research_processes([], Processes) :-
    available_processes(Processes).
selected_research_processes(Selections, Processes) :-
    maplist(resolve_process_selection, Selections, RawProcesses),
    sort(RawProcesses, Processes).

read_dump_report(Path,
                 dump_report(Path, Process, Alignments,
                             counts(MatchCount, CompatibleCount, MismatchCount, UndeclaredCount))) :-
    setup_call_cleanup(
        open(Path, read, Stream),
        read_dump_terms(Stream, unknown, [], Process, Alignments),
        close(Stream)
    ),
    alignment_outcome_count(Alignments, match, MatchCount),
    alignment_outcome_count(Alignments, compatible_mixed, CompatibleCount),
    alignment_outcome_count(Alignments, mismatch, MismatchCount),
    alignment_outcome_count(Alignments, no_declared_context, UndeclaredCount).

read_dump_terms(Stream, ProcessIn, AlignmentsIn, ProcessOut, AlignmentsOut) :-
    read_term(Stream, Term, []),
    ( Term == end_of_file ->
        ProcessOut = ProcessIn,
        AlignmentsOut = AlignmentsIn
    ; update_dump_state(Term, ProcessIn, AlignmentsIn, ProcessNext, AlignmentsNext),
      read_dump_terms(Stream, ProcessNext, AlignmentsNext, ProcessOut, AlignmentsOut)
    ).

update_dump_state(process_domain(Process), _ProcessIn, Alignments, Process, Alignments) :- !.
update_dump_state(step_context_alignment(NewAlignments), Process, AlignmentsIn, Process, AlignmentsOut) :-
    !,
    append(AlignmentsIn, NewAlignments, AlignmentsOut).
update_dump_state(_, Process, Alignments, Process, Alignments).

alignment_outcome_count(Alignments, Outcome, Count) :-
    include(alignment_has_outcome(Outcome), Alignments, MatchingAlignments),
    length(MatchingAlignments, Count).

alignment_has_outcome(Outcome, step_context_alignment(_, _, _, _, outcome(Outcome))).

process_summaries(DumpReports, ProcessSummaries) :-
    findall(Process, member(dump_report(_, Process, _, _), DumpReports), RawProcesses),
    sort(RawProcesses, Processes),
    maplist(process_summary(DumpReports), Processes, ProcessSummaries).

process_summary(DumpReports, Process,
                process_summary(Process, DumpCount, MatchCount,
                                CompatibleCount, MismatchCount, UndeclaredCount)) :-
    include(dump_report_for_process(Process), DumpReports, ProcessReports),
    length(ProcessReports, DumpCount),
    sum_process_counts(ProcessReports, MatchCount, CompatibleCount, MismatchCount, UndeclaredCount).

dump_report_for_process(Process, dump_report(_, Process, _, _)).

sum_process_counts(ProcessReports, MatchCount, CompatibleCount, MismatchCount, UndeclaredCount) :-
    findall(Match, member(dump_report(_, _, _, counts(Match, _, _, _)), ProcessReports), MatchCounts),
    findall(Compatible, member(dump_report(_, _, _, counts(_, Compatible, _, _)), ProcessReports), CompatibleCounts),
    findall(Mismatch, member(dump_report(_, _, _, counts(_, _, Mismatch, _)), ProcessReports), MismatchCounts),
    findall(Undeclared, member(dump_report(_, _, _, counts(_, _, _, Undeclared)), ProcessReports), UndeclaredCounts),
    sum_list(MatchCounts, MatchCount),
    sum_list(CompatibleCounts, CompatibleCount),
    sum_list(MismatchCounts, MismatchCount),
    sum_list(UndeclaredCounts, UndeclaredCount).

collect_mismatch_entries(DumpReports, MismatchEntries) :-
    findall(mismatch_entry(Process, Object, Path, StepId, Pattern, DeclaredContexts, RuntimeKind),
            ( member(dump_report(Path, Process, Alignments, _), DumpReports),
              member(step_context_alignment(StepId,
                                            action(Pattern, _Actor, Object, _AuxObject, _Result),
                                            declared(DeclaredContexts, _DeclaredStatus),
                                            runtime(RuntimeKind, _RuntimeBasis),
                                            outcome(mismatch)),
                     Alignments)
            ),
            MismatchEntries).

mismatch_counts(MismatchEntries, MismatchCounts) :-
    findall(Process-Object,
            member(mismatch_entry(Process, Object, _, _, _, _, _), MismatchEntries),
            RawPairs),
    msort(RawPairs, SortedPairs),
    pack_mismatch_counts(SortedPairs, MismatchCounts).

pack_mismatch_counts([], []).
pack_mismatch_counts([Process-Object|Rest], [mismatch_count(Process, Object, Count)|Counts]) :-
    count_same_pair(Rest, Process-Object, 1, Count, Tail),
    pack_mismatch_counts(Tail, Counts).

count_same_pair([], _Pair, Acc, Acc, []).
count_same_pair([Pair|Rest], Pair, Acc, Count, Tail) :-
    !,
    Acc1 is Acc + 1,
    count_same_pair(Rest, Pair, Acc1, Count, Tail).
count_same_pair(Rest, _Pair, Acc, Acc, Rest).

mismatch_examples(MismatchEntries, LimitedExamples) :-
    sort(MismatchEntries, SortedExamples),
    limit_examples(SortedExamples, LimitedExamples).

limit_examples(Examples, LimitedExamples) :-
    length(LimitedExamples, 10),
    append(LimitedExamples, _Rest, Examples), !.
limit_examples(Examples, Examples).

print_mismatch_summary([], _) :-
    writeln('No declared/runtime context mismatches detected.').
print_mismatch_summary(MismatchCounts, MismatchExamples) :-
    writeln('Declared/runtime context mismatches by process and object:'),
    forall(member(mismatch_count(Process, Object, Count), MismatchCounts),
           format('  ~w  ~w  ~w~n', [Count, Process, Object])),
    writeln('Example mismatches:'),
    forall(member(mismatch_entry(Process, Object, Path, StepId, Pattern, DeclaredContexts, RuntimeKind),
                  MismatchExamples),
           format('  ~w  ~w  ~w  ~w:~w  declared=~q runtime=~w~n',
                  [Process, Object, Path, StepId, Pattern, DeclaredContexts, RuntimeKind])).
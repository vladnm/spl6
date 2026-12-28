:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module(sempl(context_alignment_audit)).

:- begin_tests(context_alignment_audit).

cleanup_generated_session_artifacts(DumpPath) :-
    file_directory_name(DumpPath, Dir),
    file_base_name(DumpPath, FileName),
    atom_concat(BaseName, '-agent_memory.pl', FileName),
    cleanup_if_exists(DumpPath),
    cleanup_session_artifact(Dir, BaseName, log),
    cleanup_session_view_artifact(Dir, BaseName, input, dot),
    cleanup_session_view_artifact(Dir, BaseName, input, png),
    cleanup_session_view_artifact(Dir, BaseName, corrected, dot),
    cleanup_session_view_artifact(Dir, BaseName, corrected, png),
    cleanup_session_view_artifact(Dir, BaseName, delta, dot),
    cleanup_session_view_artifact(Dir, BaseName, delta, png),
    cleanup_session_view_artifact(Dir, BaseName, slotflow, dot),
    cleanup_session_view_artifact(Dir, BaseName, slotflow, png).

cleanup_session_artifact(Dir, BaseName, Ext) :-
    format(atom(FileName), '~w.~w', [BaseName, Ext]),
    directory_file_path(Dir, FileName, Path),
    cleanup_if_exists(Path).

cleanup_session_view_artifact(Dir, BaseName, Suffix, Ext) :-
    format(atom(FileName), '~w-~w.~w', [BaseName, Suffix, Ext]),
    directory_file_path(Dir, FileName, Path),
    cleanup_if_exists(Path).

cleanup_if_exists(Path) :-
    ( exists_file(Path) -> catch(delete_file(Path), _, true) ; true ).

test(report_summarizes_mismatch_and_undeclared_outcomes) :-
    tmp_file_stream(text, DumpPath1, Stream1),
    tmp_file_stream(text, DumpPath2, Stream2),
    once(setup_call_cleanup(
        true,
        ( portray_clause(Stream1, process_domain(sales)),
          portray_clause(Stream1,
                         step_context_alignment([
                             step_context_alignment(sr4,
                                                    action(send, retail_store, item_quote, customer, 'item_quote:sent'),
                                                    declared(declared_context([sales], [informational]), declared),
                                                    runtime(informational, explicit_process_library_context(explicit_context([sales], informational))),
                                                    outcome(match)),
                             step_context_alignment(sr35,
                                                    action(send, retail_store, item, shipper, 'item:sent_to_shipper'),
                                                    declared(declared_context([sales], [informational]), declared),
                                                    runtime(physical, possession_delta(item, send, [gained(shipper, item)])),
                                                    outcome(mismatch)),
                             step_context_alignment(sr37,
                                                    action(deliver, shipper, item, customer, 'item:delivered'),
                                                    declared(declared_context([sales], [mixed]), declared),
                                                    runtime(physical, possession_delta(item, deliver, [gained(customer, item)])),
                                                    outcome(compatible_mixed))
                         ])),
          close(Stream1),
          portray_clause(Stream2, process_domain(windows)),
          portray_clause(Stream2,
                         step_context_alignment([
                             step_context_alignment(a1,
                                                    action(send, user, for_key, microsoft, 'for_key:sent'),
                                                    declared([], undeclared),
                                                    runtime(informational, knowledge_only_context(for_key, send, no_process_context_evidence)),
                                                    outcome(no_declared_context))
                         ])),
          close(Stream2),
          context_alignment_audit_report_for_paths([DumpPath1, DumpPath2], Report),
          Report = report(2, ProcessSummaries, MismatchCounts, MismatchExamples),
          member(process_summary(sales, 1, 1, 1, 1, 0), ProcessSummaries),
          member(process_summary(windows, 1, 0, 0, 0, 1), ProcessSummaries),
          MismatchCounts = [mismatch_count(sales, item, 1)],
          MismatchExamples = [mismatch_entry(sales, item, DumpPath1, sr35, send, declared_context([sales], [informational]), physical)]
        ),
        ( catch(close(Stream1), _, true),
          catch(close(Stream2), _, true),
          catch(delete_file(DumpPath1), _, true),
          catch(delete_file(DumpPath2), _, true)
        )
    )).

test(has_context_alignment_mismatches_is_false_without_mismatch) :-
    Report = report(1,
                    [process_summary(sales, 1, 1, 0, 0, 0)],
                    [],
                    []),
    \+ has_context_alignment_mismatches(Report).

test(generate_research_dump_paths_creates_new_sales_dump) :-
    setup_call_cleanup(
        true,
                once(( generate_research_dump_paths([sales], [DumpPath]),
                             exists_file(DumpPath),
                             sub_atom(DumpPath, _, _, _, 'logs/sales_research/'),
                             sub_atom(DumpPath, _, _, _, '-agent_memory.pl')
                         )),
                ( nonvar(DumpPath) -> cleanup_generated_session_artifacts(DumpPath) ; true )
    ).

:- end_tests(context_alignment_audit).

run_context_alignment_audit_tests :-
    run_tests(context_alignment_audit).
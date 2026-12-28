% Focused visualizer regressions for DOT output generation.

:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(readutil), [read_file_to_string/3]).
:- use_module(sempl(process_visualizer), [generate_dot_file/4, create_session_views/2, generate_slotflow_dot/3, view_label/2]).
:- use_module(sempl(process_model), [build_agent_memory_trace/2]).
:- use_module(sempl(session_logger), [session_open/2, session_close/1, session_base_name/2, session_artifact_dir/2, session_artifact_path/4]).
:- use_module('../process_library/windows/windows.pl', []).
:- use_module('../process_library/rna_transport/rna_transport.pl', []).

:- begin_tests(process_visualizer).

test(helper_predicates_cover_labels_colors_and_entities) :-
    Actions = [
        action(a1, send, alice, email_system, message, bob, 'message:sent'),
        action(a2, approve, bob, review_tool, proposal, '', 'proposal:approved'),
        action(a3, generate, alice, system, report, '', 'report:generated')
    ],
    once(view_label(corrected, 'Corrected — repaired')),
    once(process_visualizer:format_edge_label(send, 3, 'send\\n3')),
    once(process_visualizer:format_object_name(item_quote, 'item quote')),
    once(process_visualizer:get_action_color(approve, gold)),
    once(process_visualizer:get_action_color(unknown_pattern, gray)),
    once(process_visualizer:extract_actors_and_tools(Actions, Actors, Tools)),
    Actors = [alice, bob],
    Tools = [email_system, review_tool, system],
    once(process_visualizer:create_actor_group_from_actions(Actions, alice, actor_group(alice, [email_system, system]))),
    once(process_visualizer:extract_all_entities(Actions, EntityActors, Objects, EntityTools)),
    EntityActors = [alice, bob],
    Objects = [message, proposal, report],
    EntityTools = [email_system, review_tool, system],
    once(process_visualizer:collect_patterns_used(Actions, PatternPairs)),
    PatternPairs = [apr()-approve, gen()-generate, snd()-send].

test(corrected_view_marks_unreachable_gate_action) :-
    tmp_file_stream(text, DotPath, Stream),
    close(Stream),
    once(setup_call_cleanup(
        true,
        ( Actions = [
              action(g1, approve, gateway, system, payment, '', 'payment:rejected'),
              action(g2, send, gateway, system, payment, store, 'payment:sent')
          ],
          generate_dot_file(testcase, Actions, DotPath, 'Corrected — repaired'),
          read_file_to_string(DotPath, Dot, []),
          once(sub_string(Dot, _, _, _, 'UNREACHABLE')),
          once(sub_string(Dot, _, _, _, 'firebrick')),
          once(sub_string(Dot, _, _, _, 'label="send\\n2\\nUNREACHABLE"'))
        ),
        catch(delete_file(DotPath), _, true)
    )).

test(object_names_are_formatted_with_spaces_in_dot_output) :-
    tmp_file_stream(text, DotPath, Stream),
    close(Stream),
    once(setup_call_cleanup(
        true,
        ( Actions = [
              action(a1, create, store, sales_system, item_quote, '', 'item_quote:created')
          ],
          generate_dot_file(testcase, Actions, DotPath, input),
          read_file_to_string(DotPath, Dot, []),
          once(sub_string(Dot, _, _, _, '"item quote"'))
        ),
        catch(delete_file(DotPath), _, true)
    )).

test(slotflow_generation_emits_signature_edges_and_legend) :-
    tmp_file_stream(text, DotPath, Stream),
    close(Stream),
    once(setup_call_cleanup(
        true,
        ( Actions = [
              action(a1, receive, user, gui, application, launch_server, 'application:received'),
              action(a2, execute, user, streaming_agent, application, computer, 'application:executed'),
              action(a3, install, user, streaming_agent, application, computer, 'application:installed')
          ],
          generate_slotflow_dot(testcase, Actions, DotPath),
          read_file_to_string(DotPath, Dot, []),
          once(sub_string(Dot, _, _, _, 'subgraph cluster_legend')),
          once(sub_string(Dot, _, _, _, 'a1:0 -> a2:0')),
          once(sub_string(Dot, _, _, _, 'a2:0 -> a3:0')),
          once(sub_string(Dot, _, _, _, 'leg_user'))
        ),
        catch(delete_file(DotPath), _, true)
    )).

test(slotflow_generation_marks_missing_transition_signatures) :-
    tmp_file_stream(text, DotPath, Stream),
    close(Stream),
    once(setup_call_cleanup(
        true,
        ( Actions = [
              action(a1, foo, alice, tool_a, object_a, aux_a, 'object_a:foo'),
              action(a2, bar, bob, tool_b, object_b, aux_b, 'object_b:bar')
          ],
          generate_slotflow_dot(testcase, Actions, DotPath),
          read_file_to_string(DotPath, Dot, []),
          once(sub_string(Dot, _, _, _, 'Missing transition signatures: 1')),
          once(sub_string(Dot, _, _, _, 'slotflow inconsistency')),
          once(sub_string(Dot, _, _, _, 'a1:4 -> a2:0')),
          once(sub_string(Dot, _, _, _, 'missing foo->bar'))
        ),
        catch(delete_file(DotPath), _, true)
    )).

test(step_context_alignment_marks_declared_match_for_research_entity) :-
    AgentMemoryTrace = [
        agent_memory_step(sr4,
                          action(send, retail_store, item_quote, customer, 'item_quote:sent'),
                          context(informational,
                                  knowledge_only_context(item_quote, send, explicit_process_library_context(explicit_context([sales], informational))),
                                  cnl_reference('AIFramework/CNL_Publication_Draft.md',
                                                '4.9 Physical vs. Informational Local Contexts')),
                          pre([]),
                          post([]),
                          gaps([]))
    ],
    once(process_visualizer:build_step_context_alignments(AgentMemoryTrace, Alignments)),
    % item_quote is declared informational in both the sales and shuffle_test
    % process libraries, so the aggregated declared-domain list is
    % [sales, shuffle_test] (as of 2026-06-18, after the shuffle_test corpus
    % was added).  The match outcome is unaffected.
    Alignments = [
        step_context_alignment(sr4,
                               action(send, retail_store, item_quote, customer, 'item_quote:sent'),
                               declared(declared_context([sales, shuffle_test], [informational]), declared),
                               runtime(informational, knowledge_only_context(item_quote, send, explicit_process_library_context(explicit_context([sales], informational)))),
                               outcome(match))
    ].

test(step_context_alignment_marks_repaired_windows_research_contexts_as_matches) :-
    process_library_windows:normalized_actions(Actions),
    once(build_agent_memory_trace(Actions, AgentMemoryTrace)),
    once(process_visualizer:build_step_context_alignments(AgentMemoryTrace, Alignments)),
    once(member(step_context_alignment(wrn5,
                                       action(monitor, warehouse, vista_dvd, warehouse, 'stock:monitored'),
                                       declared(declared_context([windows], [physical]), declared),
                                       runtime(physical, _),
                                       outcome(match)),
                Alignments)),
    once(member(step_context_alignment(wrn6,
                                       action(compare, warehouse, vista_dvd, stock_threshold, 'stock:below_threshold'),
                                       declared(declared_context([windows], [physical]), declared),
                                       runtime(physical, _),
                                       outcome(match)),
                Alignments)),
    once(member(step_context_alignment(wrn37,
                                       action(install, customer, home_premium_license, customer_computer, 'license:installed'),
                                       declared(declared_context([windows], [informational]), declared),
                                       runtime(informational, _),
                                       outcome(match)),
                Alignments)).

test(step_context_alignment_marks_repaired_rna_transport_contexts_as_matches) :-
    process_library_rna_transport:normalized_actions(Actions),
    once(build_agent_memory_trace(Actions, AgentMemoryTrace)),
    once(process_visualizer:build_step_context_alignments(AgentMemoryTrace, Alignments)),
    once(member(step_context_alignment(rn33,
                                       action(connect, recipient_membrane, exosome, recipient_endosome, 'exosome:docked'),
                                       declared(declared_context([rna_transport], [physical]), declared),
                                       runtime(physical, _),
                                       outcome(match)),
                Alignments)),
    once(member(step_context_alignment(rn37,
                                       action(review, recipient_regulatory_network, endocytic_vesicle, recipient_cell, 'vesicle:reviewed'),
                                       declared(declared_context([rna_transport], [physical]), declared),
                                       runtime(physical, _),
                                       outcome(match)),
                Alignments)),
    once(member(step_context_alignment(rn53,
                                       action(review, recipient_regulatory_network, silencing_complex, target_mrna, 'silencing_complex:reviewed'),
                                       declared(declared_context([rna_transport], [physical]), declared),
                                       runtime(physical, _),
                                       outcome(match)),
                Alignments)).

test(create_session_views_writes_expected_windows_artifacts) :-
    session_open(windows, Session),
    session_base_name(Session, BaseName),
    session_artifact_dir(Session, ArtifactDir),
    atomic_list_concat([BaseName, '-', input], InputStem),
    atomic_list_concat([BaseName, '-', corrected], CorrectedStem),
    atomic_list_concat([BaseName, '-', slotflow], SlotflowStem),
    atomic_list_concat([BaseName, '-', agent_memory], DumpStem),
    session_artifact_path(Session, BaseName, log, LogPath),
    session_artifact_path(Session, InputStem, dot, InputDot),
    session_artifact_path(Session, CorrectedStem, dot, CorrectedDot),
    session_artifact_path(Session, SlotflowStem, dot, SlotflowDot),
    session_artifact_path(Session, DumpStem, pl, DumpPath),
    session_artifact_path(Session, InputStem, png, InputPng),
    session_artifact_path(Session, CorrectedStem, png, CorrectedPng),
    session_artifact_path(Session, SlotflowStem, png, SlotflowPng),
    once(setup_call_cleanup(
        true,
                ( with_output_to(string(_),
                            ( create_session_views(Session, windows),
                                session_close(Session)
                            )),
          exists_directory(ArtifactDir),
          exists_file(LogPath),
          exists_file(InputDot),
          exists_file(CorrectedDot),
          exists_file(SlotflowDot),
                    exists_file(DumpPath),
          exists_file(InputPng),
          exists_file(CorrectedPng),
          exists_file(SlotflowPng),
          read_file_to_string(LogPath, LogText, []),
                    read_file_to_string(DumpPath, DumpText, []),
          once(sub_string(LogText, _, _, _, 'PATTERNS USED')),
                    once(sub_string(LogText, _, _, _, 'REPAIR SUMMARY')),
                    once(sub_string(LogText, _, _, _, 'DOT PRE-REVIEW')),
                    once(sub_string(LogText, _, _, _, 'AGENT MEMORY TRACE')),
                    once(sub_string(LogText, _, _, _, 'CNL ALIGNMENT REFERENCE')),
                    once(sub_string(LogText, _, _, _, 'DECLARED ENTITY CONTEXTS')),
                    once(sub_string(LogText, _, _, _, 'No bridge actions were added (delta view skipped).')),
                    once(sub_string(DumpText, _, _, _, 'cnl_alignment_reference')),
                    once(sub_string(DumpText, _, _, _, 'declared_entity_contexts')),
                    once(sub_string(DumpText, _, _, _, 'step_context_alignment')),
                    once(sub_string(DumpText, _, _, _, 'outcome(match)')),
                    once(sub_string(DumpText, _, _, _, 'agent_memory_trace')),
                    once(sub_string(DumpText, _, _, _, 'CNL_Publication_Draft.md'))
        ),
        ( catch(delete_file(LogPath), _, true),
          catch(delete_file(InputDot), _, true),
          catch(delete_file(CorrectedDot), _, true),
          catch(delete_file(SlotflowDot), _, true),
                    catch(delete_file(DumpPath), _, true),
          catch(delete_file(InputPng), _, true),
          catch(delete_file(CorrectedPng), _, true),
          catch(delete_file(SlotflowPng), _, true)
        )
        )).

:- end_tests(process_visualizer).

run_process_visualizer_tests :-
    run_tests(process_visualizer).
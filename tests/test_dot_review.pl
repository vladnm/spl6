:- use_module('../src/sempl_paths').
:- use_module(library(plunit), [run_tests/1]).
:- use_module(sempl(dot_review), [review_dot_file/2]).

:- begin_tests(dot_review).

test(valid_dot_has_no_findings) :-
    tmp_file_stream(text, DotPath, Stream),
    once(setup_call_cleanup(
        true,
        ( format(Stream, 'digraph ok {~n', []),
          format(Stream, '  label="ok";~n', []),
          format(Stream, '  a -> b [label="send\\n1"];~n', []),
          format(Stream, '}~n', []),
          close(Stream),
          once(review_dot_file(DotPath, Findings)),
          Findings = []
        ),
        catch(delete_file(DotPath), _, true)
    )).

test(inconsistent_dot_reports_findings) :-
    tmp_file_stream(text, SeedPath, SeedStream),
    close(SeedStream),
    atomic_list_concat([SeedPath, '-delta.dot'], DotPath),
    once(setup_call_cleanup(
        open(DotPath, write, Stream),
        ( format(Stream, 'digraph bad {~n', []),
          format(Stream, '  label="bad";~n', []),
          format(Stream, '  a -> b [color=firebrick, label="send\\n1\\nUNREACHABLE"];~n', []),
          format(Stream, '  b -> c [label="send\\n1\\nUNREACHABLE"];~n', []),
          format(Stream, '}~n', []),
          close(Stream),
          once(review_dot_file(DotPath, Findings)),
          once(member(unreachable_marker_outside_corrected_view(DotPath), Findings)),
          once(member(duplicate_edge_labels(DotPath, ['send\\n1\\nUNREACHABLE']), Findings))
        ),
        catch(delete_file(DotPath), _, true)
    )).

:- end_tests(dot_review).

run_dot_review_tests :-
    run_tests(dot_review).
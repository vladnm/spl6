:- use_module('../src/sempl_paths').
:- use_module(sempl(dot_review)).

main :-
    current_prolog_flag(argv, Argv),
    collect_target_paths(Argv, DotPaths),
    ( DotPaths = [] ->
        writeln('No DOT files found for pre-review.'),
        halt(0)
    ; review_dot_files(DotPaths, Findings),
      print_review_summary(DotPaths, Findings),
      ( Findings = [] -> halt(0) ; halt(1) )
    ).

collect_target_paths([], DotPaths) :-
    expand_file_name('logs/*/*.dot', LoggedDots),
    expand_file_name('test_results/*.dot', TestDots),
    append(LoggedDots, TestDots, AllDots),
    sort(AllDots, DotPaths).
collect_target_paths(Paths, DotPaths) :-
    findall(DotPath,
            ( member(Path, Paths),
              target_dot_path(Path, DotPath)
            ),
            DotPaths0),
    sort(DotPaths0, DotPaths).

target_dot_path(Path, Path) :-
    exists_file(Path),
    file_name_extension(_, dot, Path).
target_dot_path(Path, DotPath) :-
    exists_directory(Path),
    atomic_list_concat([Path, '/*.dot'], Pattern),
    expand_file_name(Pattern, DotPaths),
    member(DotPath, DotPaths).

print_review_summary(DotPaths, Findings) :-
    length(DotPaths, FileCount),
    format('DOT pre-review scanned ~w file(s).~n', [FileCount]),
    ( Findings = [] ->
        writeln('No inconsistencies detected.')
    ; forall(member(file_findings(Path, FileFindings), Findings),
             ( format('~w~n', [Path]),
               forall(member(Finding, FileFindings),
                      format('  - ~w~n', [Finding]))
             ))
    ).

:- initialization(main, main).
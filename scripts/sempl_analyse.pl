% sempl_analyse.pl — `sempl analyse` command line (Phase XVII / R2)
%
%   swipl -q scripts/sempl_analyse.pl -- <process-file> [options]
%   (or scripts/sempl analyse <process-file> [options])
%
% <process-file>   .csv (step table) | .bpmn / .xml (BPMN 2.0) | .txt (procedure text)
%                  | .pl (a saved workspace, e.g. OUT/applied/workspace.pl after
%                  `sempl apply`: the report then opens with the changes since the
%                  analysis it was applied to, and is written next to it by default)
% Options:
%   --format table|bpmn|text   override the format chosen from the extension
%   --log FILE                 event log CSV (case, activity, timestamp[, resource][, outcome])
%   --llm none                 no language model (default; nothing leaves the machine)
%   --llm replay:FILE          replay recorded language-model answers from FILE
%   --llm live                 ask the live model (ANTHROPIC_API_KEY or SEMPL_LLM_*);
%                              every answer is recorded to OUT/llm_record.pl
%   --text-reply FILE          for .txt input: replay a recorded translation
%   --out DIR                  output directory (default results/<process-name>)
%
% Writes OUT/report.html, OUT/report.md, OUT/proposals.pl, OUT/analysis.pl, OUT/workspace.pl and the
% diagram. Exit 0 on success, 1 when intake reports errors (they are printed).
% Read-only with respect to the process library and the ontology.

:- use_module('../src/sempl_paths').
:- use_module(sempl(intake)).
:- use_module(sempl(analyse)).
:- use_module(sempl(report)).
:- use_module(sempl(review), [review_decisions/2]).
:- use_module(sempl(outcome_symmetry), [outcome_llm_generator/2, load_outcome_oracle_fixture/1]).
:- use_module(library(filesex), [make_directory_path/1, directory_file_path/3]).
:- use_module(library(lists)).

:- initialization(main, main).

main :-
    current_prolog_flag(argv, Argv0),
    ( Argv0 = [analyse | Argv] -> true ; Argv = Argv0 ),
    (   Argv = [File | Opts]
    ->  run(File, Opts)
    ;   usage, halt(2)
    ).

usage :-
    format(user_error, "usage: sempl analyse <process.csv|.bpmn|.txt> [--log events.csv] [--llm none|replay:FILE|live] [--text-reply FILE] [--out DIR]~n", []).

opt(Opts, Key, V) :- append(_, [Key, V | _], Opts), !.

run(File, Opts) :-
    file_name_extension(Base0, Ext0, File), file_base_name(Base0, Base), downcase_atom(Ext0, Ext),
    ( opt(Opts, '--format', F) -> Format = F ; ext_format(Ext, Format) ),
    (   Format == workspace
    ->  read_saved_workspace(File, W0, Name, DefaultOut)
    ;   snake(Base, Name), atomic_list_concat([results, '/', Name], DefaultOut)
    ),
    ( opt(Opts, '--out', OutDir) -> true ; OutDir = DefaultOut ),
    make_directory_path(OutDir),
    llm_adapter(Opts, OutDir, Adapter, AdapterLabel0),
    (   Format == text
    ->  ( opt(Opts, '--text-reply', TR) -> TA = adapter(replay, TR)
        ; Adapter = adapter(live, _) -> directory_file_path(OutDir, 'text_reply.txt', TRF), TA = adapter(live, [record(TRF)])
        ; TA = adapter(none) ),
        Spec = text(File, TA),
        text_label(TA, TL),
        format(atom(AdapterLabel), 'the steps were translated from text by a language model (~w); analysis: ~w', [TL, AdapterLabel0])
    ;   Format == workspace
    ->  Spec = saved(W0), AdapterLabel = AdapterLabel0
    ;   Spec =.. [Format, File],
        AdapterLabel = AdapterLabel0
    ),
    (   Spec = saved(W) -> Diags = [] ; intake(Spec, W, Diags) ),
    print_diags(Diags),
    (   W == none
    ->  format(user_error, "Intake failed: fix the errors above and run again.~n", []), halt(1)
    ;   true
    ),
    W = workspace(_, Structured, _),
    (   opt(Opts, '--log', Log)
    ->  intake_events(Log, Structured, Trace, EDiags), print_diags(EDiags),
        length(Trace, NT), format(atom(EventsLabel), '~w (~w mapped events)', [Log, NT]),
        AOpts = [trace(Trace), adapter(Adapter)], append(Diags, EDiags, AllDiags)
    ;   EventsLabel = none, AOpts = [adapter(Adapter)], AllDiags = Diags
    ),
    analyse(W, AOpts, Report),
    (   W = workspace(_, _, applied(_, PrevDir, Applied)),
        directory_file_path(PrevDir, 'analysis.pl', PrevF), exists_file(PrevF),
        read_file_to_terms(PrevF, [Prev], [])
    ->  review_decisions(PrevDir, Ds),
        findall(I-N, member(I-decision(rejected, note(N), _), Ds), Rejected),
        Meta = meta(AdapterLabel, AllDiags, EventsLabel, compare(Prev, Applied, Rejected))
    ;   Meta = meta(AdapterLabel, AllDiags, EventsLabel)
    ),
    write_reports(Report, W, Meta, OutDir),
    Report = analysis(_, _, steps(NS), _, Props), length(Props, NP),
    format("Analysed ~w (~w steps). ~w proposal(s). Report: ~w/report.html~n", [Name, NS, NP, OutDir]),
    halt(0).

ext_format(csv, table) :- !.
ext_format(bpmn, bpmn) :- !.
ext_format(xml, bpmn) :- !.
ext_format(txt, text) :- !.
ext_format(md, text) :- !.
ext_format(pl, workspace) :- !.
ext_format(E, _) :- format(user_error, "Unknown file type .~w (use --format).~n", [E]), halt(2).

llm_adapter(Opts, OutDir, Adapter, Label) :-
    (   opt(Opts, '--llm', L)
    ->  (   L == none -> Adapter = adapter(none), Label = 'none (nothing left this machine)'
        ;   L == live
        ->  directory_file_path(OutDir, 'llm_record.pl', Rec),
            Adapter = adapter(live, [generator(outcome_symmetry:outcome_llm_generator), prefer_oracle(true), record(Rec)]),
            format(atom(Label), 'live, every answer recorded to ~w', [Rec])
        ;   atom_concat('replay:', F, L)
        ->  Adapter = adapter(replay, F), format(atom(Label), 'replayed from ~w', [F])
        ;   format(user_error, "Unknown --llm value ~w~n", [L]), halt(2)
        )
    ;   Adapter = adapter(none), Label = 'none (nothing left this machine)'
    ).

print_diags(Ds) :-
    forall(member(error(W, M), Ds), format(user_error, "ERROR   ~q: ~q~n", [W, M])),
    forall(member(error(R, C, M), Ds), format(user_error, "ERROR   ~q ~q: ~q~n", [R, C, M])),
    forall(member(warning(W, M), Ds), format(user_error, "warning ~q: ~q~n", [W, M])),
    forall(member(warning(R, C, M), Ds), format(user_error, "warning ~q ~q: ~q~n", [R, C, M])).

%  A saved workspace: OUT/workspace.pl or OUT/applied/workspace.pl. An applied one
%  is re-analysed next to itself (OUT/applied/) by default.
read_saved_workspace(File, W, Name, DefaultOut) :-
    (   catch(read_file_to_terms(File, [W], []), _, fail), W = workspace(Name, _, _)
    ->  file_directory_name(File, DefaultOut)
    ;   format(user_error, "~w does not hold one workspace(Name, Process, Source) term.~n", [File]), halt(1)
    ).

text_label(adapter(replay, F), L) :- !, format(atom(L), 'translation replayed from ~w', [F]).
text_label(adapter(live, [record(F)]), L) :- !, format(atom(L), 'live, recorded to ~w', [F]).
text_label(_, 'no translation available').

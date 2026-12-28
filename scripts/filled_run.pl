% filled_run.pl — skeleton slice driver (Phase XV/XVI, pre-registered 2026-10-13)
%
%   swipl -q -g "consult('scripts/filled_run'),run_fill,halt"        fill + versions (offline)
%   swipl -q -g "consult('scripts/filled_run'),run_judge(f),halt"    judge one version (LIVE)
%   swipl -q -g "consult('scripts/filled_run'),run_stats,halt"       H4-H6 (offline)
%
% Versions: o (original), f (filled), fb (filled + P14-C/D branches recomputed on f),
% fc (filled + control branches, P14 permutation rule, seed 1). Outputs in
% records/filled/ (<domain>.pl, summary.md) and records/filled/eval/.

:- module(filled_run, [run_fill/0, run_judge/1, run_stats/0, filled_versions/1, filled_dir/1,
                        rework_versions/1, run_rework/0, run_judge_rework/0, run_judge_rework/1, run_stats_rework/0,
                        run_classify/0, process_kind/2, run_fro/0, run_judge_fro/0, run_stats_fro/0]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(skeleton)).
:- use_module(sempl(believable)).
:- use_module(sempl(believability)).
:- use_module(sempl(fragility_surface), []).
:- use_module(sempl(llm_adapter), []).
:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(sempl(process_library_registry), [process_structured_actions/2]).
:- use_module(library(filesex), [make_directory_path/1, directory_file_path/3]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pcre), [re_match/2]).
:- use_module(library(readutil)).

filled_dir(D) :-
    module_property(filled_run, file(F)), file_directory_name(F, S),
    atomic_list_concat([S, '/../records/filled'], D).
eval_dir(E) :- filled_dir(D), directory_file_path(D, eval, E).

%! filled_versions(-Versions) is det.  [v(Domain, Version, Text), ...]
filled_versions(Versions) :-
    fill_suite(Fs),
    load_believable_evidence,
    findall(D-S0-F-Bs, ( member(filled(D, F, _, _), Fs), once(process_structured_actions(D, S0)),
                         extend_structure(D, F, believable(_, _, _, Abs, _, _, _)),
                         findall(b(Id, St, C, H), member(cand(_, _, Id, St, C, H, _, _, _), Abs), Bs) ),
            Items),
    findall(D-P-Bs, ( member(D-_-F-Bs, Items), flatten_process_actions(F, P) ), CItems),
    believability:control_branches(CItems, Controls),
    findall(v(D, V, T),
            ( member(D-S0-F-Bs, Items), memberchk(D-CBs, Controls),
              actors(F, Acts),
              member(V-S-B, [o-S0-[], f-F-[], fb-F-Bs, fc-F-CBs]),
              render_structured(D, S, B, Acts, T) ),
            Versions).

actors(S, Acts) :-
    findall(A, ( sub_action(S, action(_, _, A, _, _, _, _)) ), As0),
    findall(T, ( sub_action(S, action(_, _, _, T, _, _, _)) ), Ts0),
    append(As0, Ts0, All), sort(All, Acts).
sub_action(S, A) :- member(X, S), ( X = action(_, _, _, _, _, _, _) -> A = X
                                  ; X = exclusive_branch(_, Arms), member(arm(_, As), Arms), sub_action(As, A) ).

run_fill :-
    filled_dir(D), make_directory_path(D),
    fill_suite(Fs),
    forall(member(filled(Dom, F, App, Sk), Fs),
           ( atomic_list_concat([Dom, '.pl'], N), directory_file_path(D, N, P),
             once(setup_call_cleanup(open(P, write, S), (
                 format(S, '% ~w — filled skeleton (Phase XV/XVI slice). PROPOSALS, not adopted.~n', [Dom]),
                 format(S, '~q.~n', [filled_process(Dom, F)]),
                 forall(member(A, App), format(S, '~q.~n', [applied(Dom, A)])),
                 forall(member(K, Sk), format(S, '~q.~n', [skipped(Dom, K)])) ), close(S))) )),
    filled_versions(Vs),
    eval_dir(E), directory_file_path(E, versions, VD), make_directory_path(VD),
    forall(member(v(Dom, V, T), Vs),
           ( atomic_list_concat([Dom, '_', V, '.txt'], N), directory_file_path(VD, N, P),
             once(setup_call_cleanup(open(P, write, S), write(S, T), close(S))) )),
    length(Fs, NF), length(Vs, NV),
    format("Filled ~w processes; wrote ~w versions to ~w~n", [NF, NV, VD]).

run_judge(Version) :-
    filled_versions(Vs0),
    findall(v(D, Version, T), member(v(D, Version, T), Vs0), Vs),   % no yall: it can drop the captured Version
    eval_dir(E), judge_all(Vs, E, []).

run_stats :-
    eval_dir(E),
    version_means(E, [o, f, fb, fc], Means, Ds),
    memberchk(o-O, Means), memberchk(f-F, Means), memberchk(fb-FB, Means), memberchk(fc-FC, Means),
    length(Ds, ND),
    H4 is F - O, H5 is FB - F, H6 is FB - FC,
    pf(H4 >= 0.5, P4), pf(H5 >= 0, P5), pf(H6 >= 0.5, P6),
    format("Skeleton slice evaluation — complete-case over ~w processes~n", [ND]),
    format("  mean  O ~3f  F ~3f  FB ~3f  FC ~3f~n", [O, F, FB, FC]),
    format("  H4  F - O   = ~3f (>= 0.5) ~w~n", [H4, P4]),
    format("  H5  FB - F  = ~3f (>= 0)   ~w~n", [H5, P5]),
    format("  H6  FB - FC = ~3f (>= 0.5) ~w~n", [H6, P6]).

pf(G, pass) :- call(G), !.
pf(_, fail).

% ===========================================================================
% Rework loops (pre-registered 2026-10-13): version fr, judged against the
% recorded o and f judgments in the same eval/ record.
% ===========================================================================

%! rework_versions(-Versions) is det.  [v(Domain, fr, Text), ...]
rework_versions(Versions) :-
    fill_suite([rework_loops(true)], Fs),
    findall(v(D, fr, T), ( member(filled(D, F, _, _), Fs), actors(F, Acts),
                           render_structured(D, F, [], Acts, T) ), Versions).

run_rework :-
    rework_versions(Vs),
    eval_dir(E), directory_file_path(E, versions, VD), make_directory_path(VD),
    forall(member(v(Dom, V, T), Vs),
           ( atomic_list_concat([Dom, '_', V, '.txt'], N), directory_file_path(VD, N, P),
             once(setup_call_cleanup(open(P, write, S), write(S, T), close(S))) )),
    length(Vs, NV), format("Wrote ~w rework versions~n", [NV]).

run_judge_rework :-
    rework_versions(Vs), eval_dir(E), judge_all(Vs, E, []).

run_stats_rework :-
    eval_dir(E),
    version_means(E, [o, f, fr], Means, Ds),
    memberchk(o-O, Means), memberchk(f-F, Means), memberchk(fr-FR, Means),
    length(Ds, ND),
    H7 is FR - F, H8 is FR - O,
    pf(H7 >= 0.3, P7), pf(H8 >= 0, P8),
    decline_ends_count(E, fr, NFR), decline_ends_count(E, f, NF),
    pf(NFR =< 17, P9),
    format("Rework-loop evaluation — complete-case over ~w processes~n", [ND]),
    format("  mean  O ~3f  F ~3f  FR ~3f~n", [O, F, FR]),
    format("  H7  FR - F = ~3f (>= 0.3) ~w~n", [H7, P7]),
    format("  H8  FR - O = ~3f (>= 0)   ~w~n", [H8, P8]),
    format("  H9  'decline ends the case' in FR: ~w of 60 (F: ~w; <= 17) ~w~n", [NFR, NF, P9]).

%  The Finding 14 theme regex, over the recorded raw replies of one version.
decline_ends_count(E, V, N) :-
    directory_file_path(E, judgments_raw, RD),
    directory_files(RD, Fs),
    atomic_list_concat(['_', V, '_'], Mid),
    findall(F, ( member(F, Fs), sub_atom(F, _, _, _, Mid),
                 \+ ( V == f, ( sub_atom(F, _, _, _, '_fb_') ; sub_atom(F, _, _, _, '_fc_') ; sub_atom(F, _, _, _, '_fr_') ) ),
                 directory_file_path(RD, F, P), read_file_to_string(P, S0, []),
                 string_lower(S0, S),
                 re_match("decline[sd]? (?:end|terminat)|ends the case|no (?:rework|resubmission)"/i, S) ),
            Hits),
    length(Hits, N).

%  Part K of 3 (processes by index mod 3), so three judge processes can run at once.
run_judge_rework(K) :-
    rework_versions(Vs0),
    findall(V, ( nth0(I, Vs0, V), I mod 3 =:= K ), Vs),
    eval_dir(E), judge_all(Vs, E, []).

% ===========================================================================
% Request vs obligation (pre-registered 2026-10-17, follows Finding 15)
% ===========================================================================

kind_definition('A REQUEST process exists because someone asks the organisation for something (to be onboarded, reimbursed, supplied, paid or approved), and the organisation may refuse. An OBLIGATION process is work the organisation must complete regardless (a scheduled or mandatory control, close, reconciliation, payroll or audit): it may be corrected or escalated, but it cannot simply be abandoned.').

kind_prompt(Text, Prompt) :-
    kind_definition(Def),
    format(atom(Prompt), '~w\n\nHere is a process:\n\n~w\n\nIs this a REQUEST process or an OBLIGATION process?\nReply with EXACTLY one word: request or obligation.', [Def, Text]).

kinds_file(F) :- eval_dir(E), directory_file_path(E, 'process_kinds.pl', F).

%! run_classify is det.  3 runs per process with the pinned generator; resumable.
run_classify :-
    eval_dir(E), directory_file_path(E, versions, VD),
    kinds_file(KF),
    ( exists_file(KF) -> read_file_to_terms(KF, Done0, []) ; Done0 = [] ),
    findall(D-R, member(process_kind_run(D, R, _, _), Done0), Done),
    findall(D, fragility_surface:accounting_domain(D), Ds0), sort(Ds0, Ds),
    forall(( member(D, Ds), between(1, 3, R), \+ memberchk(D-R, Done) ),
           ( atomic_list_concat([D, '_o.txt'], N), directory_file_path(VD, N, VF),
             read_file_to_string(VF, Text, []),
             kind_prompt(Text, Prompt),
             llm_adapter:anthropic_messages(Prompt, [max_tokens(10)], Res),
             (   Res = ok(Reply, Model, _, _, _)
             ->  parse_kind(Reply, L),
                 once(setup_call_cleanup(open(KF, append, S),
                      format(S, '~q.~n', [process_kind_run(D, R, model(Model), label(L))]), close(S))),
                 format("  ~w #~w: ~w~n", [D, R, L])
             ;   format("  ~w #~w ERROR ~q~n", [D, R, Res])
             ) )).

parse_kind(Reply, L) :-
    split_string(Reply, "", " \t\n\r.`'\"", [S0]), string_lower(S0, S),
    ( S == "request" -> L = request ; S == "obligation" -> L = obligation ; atom_string(A, S), L = invalid(A) ).

%! process_kind(+Domain, -Label) is semidet.  Majority over the recorded runs.
process_kind(D, L) :-
    kinds_file(KF), read_file_to_terms(KF, Ts, []),
    findall(X, ( member(process_kind_run(D, _, _, label(X)), Ts), memberchk(X, [request, obligation]) ), Xs),
    msort(Xs, S), clumped(S, C), member(L-N, C), length(Xs, T), N * 2 > T, !.

%! fro_structure(+Domain, +FR, -FRO) is det.
%  Obligation processes lose the terminal `declined` arm of every decline gate.
fro_structure(D, FR, FRO) :-
    (   process_kind(D, obligation)
    ->  skeleton:map_actions(filled_run:keep, FR, FR1),
        maplist(drop_declined, FR1, FRO)
    ;   FRO = FR
    ).
keep(A, A).
drop_declined(exclusive_branch(decline_gate(G), Arms), exclusive_branch(decline_gate(G), Arms1)) :- !,
    exclude([arm(declined, _)]>>true, Arms, Arms1).
drop_declined(X, X).

fro_versions(Versions) :-
    fill_suite([rework_loops(true)], Fs),
    findall(v(D, fro, T), ( member(filled(D, F, _, _), Fs), fro_structure(D, F, FRO),
                            verify_structure(FRO, verified),
                            actors(FRO, Acts), render_structured(D, FRO, [], Acts, T) ), Versions).

%  Processes whose FRO text differs from the recorded FR text.
changed_domains(Vs, Ds) :-
    eval_dir(E), directory_file_path(E, versions, VD),
    findall(D, ( member(v(D, fro, T), Vs),
                 atomic_list_concat([D, '_fr.txt'], N), directory_file_path(VD, N, F),
                 read_file_to_string(F, S, []), atom_string(T, TS), TS \== S ), Ds).

run_fro :-
    fro_versions(Vs), changed_domains(Vs, Ds),
    eval_dir(E), directory_file_path(E, versions, VD),
    forall(( member(v(D, fro, T), Vs), memberchk(D, Ds) ),
           ( atomic_list_concat([D, '_fro.txt'], N), directory_file_path(VD, N, P),
             once(setup_call_cleanup(open(P, write, S), write(S, T), close(S))) )),
    length(Vs, NV), length(Ds, ND),
    format("FRO: ~w processes verified; ~w changed (obligations): ~w~n", [NV, ND, Ds]).

run_judge_fro :-
    fro_versions(Vs0), changed_domains(Vs0, Ds),
    findall(v(D, fro, T), ( member(v(D, fro, T), Vs0), memberchk(D, Ds) ), Vs),
    eval_dir(E), judge_all(Vs, E, []).

run_stats_fro :-
    eval_dir(E), directory_file_path(E, 'judgments.pl', JF), read_file_to_terms(JF, Ts, []),
    fro_versions(Vs), changed_domains(Vs, Obl),
    findall(D, fragility_surface:accounting_domain(D), All0), sort(All0, All),
    mean_of(Ts, Obl, fro, MFRO), mean_of(Ts, Obl, fr, MFR),
    H10 is MFRO - MFR, pf(H10 >= 0.3, P10),
    theme_in(E, Obl, fro, NFRO), theme_in(E, Obl, fr, NFR), Lim is NFR // 3, pf(NFRO =< Lim, P11),
    %  overall: FRO = recorded FR judgments for unchanged (request) processes
    findall(S, ( member(D, All), ( memberchk(D, Obl) -> V = fro ; V = fr ),
                 member(judgment(D, V, _, _, score(S), _), Ts), integer(S) ), SAll),
    sum_list(SAll, Sum), length(SAll, NA), MAll is Sum / NA,
    mean_of(Ts, All, o, MO), H12 is MAll - MO, pf(H12 >= 0, P12),
    length(Obl, NO),
    format("Request vs obligation — ~w obligation processes re-judged~n", [NO]),
    format("  obligations: FR ~3f  FRO ~3f   H10 ~3f (>= 0.3) ~w~n", [MFR, MFRO, H10, P10]),
    format("  'decline ends the case' in obligations: FR ~w  FRO ~w   H11 (<= ~w) ~w~n", [NFR, NFRO, Lim, P11]),
    format("  all 20: FRO ~3f  O ~3f   H12 ~3f (>= 0) ~w~n", [MAll, MO, H12, P12]).

mean_of(Ts, Ds, V, M) :-
    findall(S, ( member(D, Ds), member(judgment(D, V, _, _, score(S), _), Ts), integer(S) ), Ss),
    ( Ss == [] -> M = 0 ; sum_list(Ss, Sum), length(Ss, N), M is Sum / N ).

theme_in(E, Ds, V, N) :-
    directory_file_path(E, judgments_raw, RD), directory_files(RD, Fs),
    findall(F, ( member(D, Ds), between(1, 3, R), atomic_list_concat([D, '_', V, '_', R, '.txt'], F),
                 memberchk(F, Fs), directory_file_path(RD, F, P), read_file_to_string(P, S0, []),
                 string_lower(S0, S),
                 re_match("decline[sd]? (?:end|terminat)|ends the case|no (?:rework|resubmission)"/i, S) ), Hits),
    length(Hits, N).

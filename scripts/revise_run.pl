% revise_run.pl — follow-up 3 driver (revised source processes, pre-registered 2026-10-17)
%
%   swipl -q -g "consult('scripts/revise_run'),run_revise,halt"      3 LLM revisions per process (LIVE, resumable)
%   swipl -q -g "consult('scripts/revise_run'),run_select,halt"      validate + medoid -> examples/accounting_revised/
%   swipl -q -g "consult('scripts/revise_run'),run_versions,halt"    render R and RF
%   swipl -q -g "consult('scripts/revise_run'),run_judge(r),halt"    judge one version (LIVE)
%   swipl -q -g "consult('scripts/revise_run'),run_stats,halt"       H13-H15

:- module(revise_run, [run_revise/0, run_revise/1, run_retruncated/0, rf2_structure/2, rf3_structure/2, run_select/0, run_versions/0, run_judge/1, run_stats/0, rf_structure/2]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(revision)).
:- use_module(sempl(skeleton)).
:- use_module(sempl(believability)).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(sempl(llm_adapter), [anthropic_messages/3]).
:- use_module('filled_run', [process_kind/2]).
:- use_module(library(filesex), [make_directory_path/1, directory_file_path/3]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).

root(R) :- module_property(revise_run, file(F)), file_directory_name(F, S), atomic_list_concat([S, '/..'], R).
path(Rel, P) :- root(R), atomic_list_concat([R, '/', Rel], P).
runs_dir(D) :- path('records/revised/runs', D).
eval_dir(D) :- path('records/revised/eval', D).
store_dir(D) :- path('examples/accounting_revised', D).

domains(Ds) :- findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds).

run_revise :- forall(between(1, 3, R), run_revise(R)).
run_revise(R) :-
    runs_dir(RD), make_directory_path(RD), domains(Ds),
    forall(( member(D, Ds),
             atomic_list_concat([D, '_', R, '.txt'], N), directory_file_path(RD, N, F),
             \+ exists_file(F) ),
           ( once(process_actions(D, A)), revision_prompt(D, A, P),
             anthropic_messages(P, [max_tokens(8000)], Res),
             (   Res = ok(Text, Model, Stop, In, Out)
             ->  once(setup_call_cleanup(open(F, write, S), write(S, Text), close(S))),
                 path('records/revised/runs/manifest.pl', MF),
                 once(setup_call_cleanup(open(MF, append, S2),
                      format(S2, '~q.~n', [revision_run(D, R, model(Model), stop(Stop), usage(In, Out))]), close(S2))),
                 format("  ~w #~w: ~w (~w tokens out)~n", [D, R, Stop, Out])
             ;   format("  ~w #~w ERROR ~q~n", [D, R, Res])
             ) )).

%! run_select is det.  Validate every run; keep the medoid of the valid ones.
run_select :-
    runs_dir(RD), store_dir(SD), make_directory_path(SD), domains(Ds),
    forall(member(D, Ds),
           ( findall(R-A-E-V, ( between(1, 3, R), atomic_list_concat([D, '_', R, '.txt'], N),
                                directory_file_path(RD, N, F), exists_file(F),
                                read_file_to_string(F, Txt, []),
                                parse_revision(Txt, A, E, Dg), validate_revision(A, Dg, V) ), Runs),
             findall(R-A, member(R-A-_-valid, Runs), Valid),
             findall(R-V, member(R-_-_-V, Runs), Verdicts),
             length(Valid, NV),
             (   NV >= 2
             ->  medoid(Valid, Sel-SA), memberchk(Sel-SA-SE-valid, Runs), Status = revised(Sel)
             ;   once(process_actions(D, SA)), SE = [], Status = not_revised
             ),
             atomic_list_concat([D, '.pl'], FN), directory_file_path(SD, FN, OF),
             once(setup_call_cleanup(open(OF, write, S), (
                 format(S, '% ~w — LLM revision (claude-sonnet-5, blind to the judge). Workspace copy; NOT in process_library/.~n', [D]),
                 format(S, '~q.~n', [revision_status(D, Status, verdicts(Verdicts))]),
                 format(S, '~q.~n', [revised_process(D, SA)]),
                 format(S, '~q.~n', [revised_entities(D, SE)]) ), close(S))),
             length(SA, NS), once(process_actions(D, OA)), length(OA, NO),
             format("~w: ~w valid of ~w; ~w; ~w -> ~w steps; verdicts ~q~n", [D, NV, 3, Status, NO, NS, Verdicts]) )).

revised(D, Acts, Ents, Status) :-
    store_dir(SD), atomic_list_concat([D, '.pl'], FN), directory_file_path(SD, FN, F),
    read_file_to_terms(F, Ts, []),
    memberchk(revision_status(D, Status, _), Ts), memberchk(revised_process(D, Acts), Ts),
    memberchk(revised_entities(D, Ents), Ts).

%! rf_structure(+Domain, -RF) is det.  R through the full pipeline.
rf_structure(D, RF) :-
    revised(D, Acts, Ents, _),
    setup_call_cleanup(
        forall(member(N-T, Ents), assertz(skeleton:entity_override(D, N, T))),
        ( fill_process(D, Acts, [rework_loops(true)], filled(_, F, _, _)),
          filled_run:fro_structure(D, F, RF) ),
        retractall(skeleton:entity_override(D, _, _))).

actors(S, Acts) :-
    findall(X, ( sub_action(S, action(_, _, A, T, _, _, _)), member(X, [A, T]) ), Xs), sort(Xs, Acts).
sub_action(S, A) :- member(X, S), ( X = action(_, _, _, _, _, _, _) -> A = X
                                  ; X = exclusive_branch(_, Arms), member(arm(_, As), Arms), sub_action(As, A) ).

versions(Vs) :-
    domains(Ds),
    findall(v(D, V, T), ( member(D, Ds), revised(D, R, _, _), rf_structure(D, RF),
                          member(V-S, [r-R, rf-RF]), actors(S, Acts),
                          render_structured(D, S, [], Acts, T) ), Vs).

run_versions :-
    versions(Vs), eval_dir(E), directory_file_path(E, versions, VD), make_directory_path(VD),
    forall(member(v(D, V, T), Vs),
           ( atomic_list_concat([D, '_', V, '.txt'], N), directory_file_path(VD, N, P),
             once(setup_call_cleanup(open(P, write, S), write(S, T), close(S))) )),
    domains(Ds), forall(member(D, Ds), ( rf_structure(D, RF), verify_structure(RF, V), V == verified -> true
                                       ; format("  RF of ~w does not verify~n", [D]) )),
    length(Vs, NV), format("Wrote ~w versions~n", [NV]).

run_judge(Version) :-
    versions(Vs0), findall(v(D, Version, T), member(v(D, Version, T), Vs0), Vs),
    eval_dir(E), judge_all(Vs, E, []).

run_stats :-
    eval_dir(E), version_means(E, [r, rf], Means, Ds), memberchk(r-R, Means), memberchk(rf-RF, Means),
    path('records/filled/eval/judgments.pl', OF), read_file_to_terms(OF, OTs, []),
    findall(S, ( member(D, Ds), member(judgment(D, o, _, _, score(S), _), OTs), integer(S) ), Os),
    sum_list(Os, OSum), length(Os, NO), O is OSum / NO,
    directory_file_path(E, 'judgments.pl', JF), read_file_to_terms(JF, Ts, []),
    findall(S, ( member(D, Ds), member(judgment(D, rf, _, _, score(S), _), Ts), integer(S) ), RFs),
    include([X]>>(X >= 4), RFs, Hi), length(Hi, NH), length(RFs, NRF), Share is NH / NRF,
    H13 is R - O, H14 is RF - R,
    pf(H13 >= 0.3, P13), pf(H14 >= 0, P14), pf(Share >= 0.25, P15),
    length(Ds, ND),
    format("Revised source processes — complete-case over ~w processes~n", [ND]),
    format("  mean  O ~3f (recorded)  R ~3f  RF ~3f~n", [O, R, RF]),
    format("  H13  R - O  = ~3f (>= 0.3)  ~w~n", [H13, P13]),
    format("  H14  RF - R = ~3f (>= 0)    ~w~n", [H14, P14]),
    format("  H15  RF judgments >= 4: ~w of ~w (~3f; >= 0.25) ~w~n", [NH, NRF, Share, P15]).

pf(G, pass) :- call(G), !.
pf(_, fail).

%! run_retruncated is det.
%  Infrastructure correction (recorded): replies that stopped at the harness's
%  max_tokens(8000) cap were cut off, not judged invalid by content. Re-run exactly
%  those calls with max_tokens(16000) (the LG-3 setting); keep the truncated reply
%  as <d>_<r>_truncated.txt.
run_retruncated :-
    path('records/revised/runs/manifest.pl', MF), read_file_to_terms(MF, Ts, []),
    runs_dir(RD),
    forall(member(revision_run(D, R, _, stop("max_tokens"), _), Ts),
           ( atomic_list_concat([D, '_', R, '.txt'], N), directory_file_path(RD, N, F),
             atomic_list_concat([D, '_', R, '_truncated.txt'], NT), directory_file_path(RD, NT, FT),
             ( exists_file(FT) -> true ; rename_file(F, FT) ),
             (   exists_file(F) -> true
             ;   once(process_actions(D, A)), revision_prompt(D, A, P),
                 anthropic_messages(P, [max_tokens(16000), wall_limit(600)], Res),
                 (   Res = ok(Text, Model, Stop, In, Out)
                 ->  once(setup_call_cleanup(open(F, write, S), write(S, Text), close(S))),
                     once(setup_call_cleanup(open(MF, append, S2),
                          format(S2, '~q.~n', [revision_rerun(D, R, model(Model), stop(Stop), usage(In, Out))]), close(S2))),
                     format("  ~w #~w: ~w (~w tokens out)~n", [D, R, Stop, Out])
                 ;   format("  ~w #~w ERROR ~q~n", [D, R, Res])
                 ) ) )).

% ===========================================================================
% Synthesis v2 + pairwise preference (pre-registered 2026-10-18)
% ===========================================================================

rf2_structure(D, RF2) :-
    revised(D, Acts, Ents, _),
    setup_call_cleanup(
        forall(member(N-T, Ents), assertz(skeleton:entity_override(D, N, T))),
        ( fill_process(D, Acts, [rework_loops(true), synthesis(v2)], filled(_, F, _, _)),
          filled_run:fro_structure(D, F, RF2) ),
        retractall(skeleton:entity_override(D, _, _))).

rf3_structure(D, RF3) :-
    revised(D, Acts, Ents, _),
    setup_call_cleanup(
        forall(member(N-T, Ents), assertz(skeleton:entity_override(D, N, T))),
        ( fill_process(D, Acts, [rework_loops(true), synthesis(v3)], filled(_, F, _, _)),
          filled_run:fro_structure(D, F, RF3) ),
        retractall(skeleton:entity_override(D, _, _))).

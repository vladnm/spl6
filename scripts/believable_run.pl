% believable_run.pl — Phase XIV P14-C/D/E driver
%
%   swipl -q -g "consult('scripts/believable_run'),run_extend,halt"      P14-C/D (offline)
%   swipl -q -g "consult('scripts/believable_run'),run_judge,halt"       P14-E judge (LIVE)
%   swipl -q -g "consult('scripts/believable_run'),run_stats,halt"       P14-E stats (offline)
%
% Outputs to records/believable/: <domain>.pl, summary.md, versions/<d>_<v>.txt,
% judgments.pl (+ judgments_raw/). The judge is opt-in and resumable; stats replay
% from judgments.pl.

:- module(believable_run, [run_extend/0, run_judge/0, run_judge/1, run_stats/0, out_dir/1]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(believable)).
:- use_module(sempl(believability)).
:- use_module(library(filesex), [make_directory_path/1, directory_file_path/3]).
:- use_module(library(lists)).

out_dir(D) :-
    module_property(believable_run, file(F)), file_directory_name(F, S),
    atomic_list_concat([S, '/../records/believable'], D).

run_extend :-
    believable_suite([], Rs), out_dir(D), write_believable(Rs, D),
    write_versions(Rs, D),
    directory_file_path(D, 'summary.md', SF), read_file_to_string(SF, S, []), write(S).

write_versions(Rs, D) :-
    versions(Rs, Vs),
    directory_file_path(D, versions, VD), make_directory_path(VD),
    forall(member(v(Dom, V, T), Vs),
           ( atomic_list_concat([Dom, '_', V, '.txt'], N), directory_file_path(VD, N, F),
             once(setup_call_cleanup(open(F, write, St), write(St, T), close(St))) )).

run_judge :-
    believable_suite([], Rs), versions(Rs, Vs), out_dir(D),
    judge_all(Vs, D, []),
    run_stats.

%  One version only (o | e | c), so the three can run in parallel processes.
run_judge(Version) :-
    believable_suite([], Rs), versions(Rs, Vs0),
    findall(v(D, Version, T), member(v(D, Version, T), Vs0), Vs),   % no yall: it can drop the captured Version
    out_dir(D), judge_all(Vs, D, []).

run_stats :-
    out_dir(D), judgment_stats(D, St), print_stats(St).

print_stats(stats(means(O, E, C), h1(D1, P1), h2(D2, P2), per_domain(Rows), wins(W, T, L), n(N), unparsed(U))) :-
    format("P14-E — ~w judgments (~w unparsed)~n", [N, U]),
    format("  mean score  O ~3f   E ~3f   C ~3f~n", [O, E, C]),
    format("  H1  E - O = ~3f  (>= 1.0)  ~w~n", [D1, P1]),
    format("  H2  E - C = ~3f  (>= 0.5)  ~w~n", [D2, P2]),
    format("  per process: E > O in ~w, tie ~w, E < O in ~w~n", [W, T, L]),
    forall(member(row(Dom, Mo, Me, Mc), Rows), format("    ~w~t~28| O ~2f  E ~2f  C ~2f~n", [Dom, Mo, Me, Mc])).

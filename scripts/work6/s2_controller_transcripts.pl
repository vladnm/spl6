% s2_controller_transcripts.pl — Work 6 S2 acceptance 1: the controller's outcomes on every
% existing seed (test_attempt_controller's mixed set and the Phase V/XXI demo), written as
% canonical terms. Run once BEFORE the operator refactor (-> before.txt) and once after
% (-> after.txt); acceptance 1 requires the two files to be byte-identical.
%   swipl scripts/work6/s2_controller_transcripts.pl <before|after>
:- use_module('../../src/sempl_paths').
:- use_module('../../tests/test_attempt_controller', []).
:- use_module('../../tests/test_phase_v_demo', []).
:- use_module(sempl(attempt_controller)).
:- use_module(sempl(revision_gate), [reset_revision_decisions/0]).

runs(Rows) :-
    test_attempt_controller:ensure_seeds,
    findall(r(Id, P, O),
            ( member(Id, [misspec_case, misspec_case2, mismatch_case, mismatch_case2, underspecified_case]),
              member(P-G, [full-run_controller, method_only-run_method_only_retry, problem_only-run_problem_only_retry]),
              test_attempt_controller:ensure_seeds, reset_revision_decisions,
              ( test_attempt_controller:seed(Id, _, _, Start, _, _, _) -> Opts = [initial_method(Start)] ; Opts = [] ),
              call(G, Id, Opts, O) ), Rows0),
    test_phase_v_demo:demo(D), append(Rows0, [r(demo_case, constructive, D)], Rows).

main :-
    current_prolog_flag(argv, [Tag|_]), runs(Rows),
    format(atom(Rel), 'records/work6/s2/transcripts_~w.txt', [Tag]), sempl_path(Rel, F),
    setup_call_cleanup(open(F, write, S), forall(member(R, Rows), ( write_canonical(S, R), nl(S) )), close(S)),
    length(Rows, N), format("~w runs -> ~w~n", [N, F]).
:- initialization(main, main).

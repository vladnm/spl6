% benchmark_guardrails.pl
%
% Phase 6A item 1: deterministic benchmark guardrails for CI.
%
% Invariants enforced:
%   1) Terminal dropout precision remains 1.000 for
%      engine_execution, engine_maintenance, sales.
%   2) Shuffle phantom bridges for engine_execution remain 0.
%   3) Shuffle ordering errors for engine_maintenance remain 0.
%   4) Discovery (D0) declarative precision remains >= 0.90 and the discovery
%      harness asserts NOTHING into the live ontology (live mutation = 0).
%
% Output:
%   - Human-readable stdout summary
%   - Machine-readable JSON summary in
%     test_results/benchmark_guardrails_summary.json
%
% Exit code:
%   - 0 when all invariants hold and two consecutive runs are deterministic
%   - 1 otherwise

:- use_module('../src/sempl_paths').
:- use_module(library(lists),   [numlist/3, sum_list/2]).
:- use_module(library(filesex), [make_directory_path/1]).
:- use_module('../tests/test_shuffle_harness',
              [domain_ground_truth/2, seeded_shuffle_trial/4]).
:- use_module('../tests/test_dropout_harness',
              [strategy_dropout_trial/6]).
:- use_module('../tests/test_discovery_harness',
              [discovery_summary/2, live_ontology_snapshot/1, warm_corpus/0]).
:- use_module('../tests/driver_benchmark', [driver_benchmark_row/1]).
:- use_module(sempl(continual), []).
:- use_module('../tests/test_control_ablation',
              [control_ablation_summary/1, control_repair_rate/1, baseline_comparison/1]).

% ---------------------------------------------------------------------------
% Configuration
% ---------------------------------------------------------------------------

trial_count(40).
dropout_k(2).
domains([engine_execution, engine_maintenance, sales]).
summary_file('test_results/benchmark_guardrails_summary.json').
discovery_trials(8).
discovery_precision_floor(0.90).

% Pre-registered control-ablation bars (V2a repeatable benchmark).
control_detection_floor(0.95).
control_naming_floor(0.85).
control_specificity_floor(0.95).
control_repair_floor(0.95).

% ---------------------------------------------------------------------------
% Main
% ---------------------------------------------------------------------------

main :-
    benchmark_summary(S1),
    benchmark_summary(S2),
    (   S1 == S2
    ->  true
    ;   print_error('Non-deterministic benchmark summary across consecutive runs.'),
        print_summary(S1),
        print_summary(S2),
        halt(1)
    ),
    write_summary_file(S1),
    print_summary(S1),
    print_continual_guard,
    (   guardrails_ok(S1), guard_continual
    ->  format('BENCHMARK GUARDRAILS: PASS~n', []),
        halt(0)
    ;   format('BENCHMARK GUARDRAILS: FAIL~n', []),
        halt(1)
    ).

:- initialization(main, main).

% ---------------------------------------------------------------------------
% Summary computation
% ---------------------------------------------------------------------------

benchmark_summary(summary(ShuffleRows, DropoutRows, DiscoveryRow, DriverRow, ControlRow)) :-
    domains(Ds),
    maplist(shuffle_row, Ds, ShuffleRows),
    maplist(dropout_row, Ds, DropoutRows),
    discovery_guard_row(DiscoveryRow),
    driver_benchmark_row(DriverRow),
    control_guard_row(ControlRow).

%! control_guard_row(-Row) is det.
%  Row = control(N, Detection, Naming, Specificity, Repair, FalsePositive,
%                StatisticalNaming). The blind control-ablation benchmark (V2a):
%  detection/naming/specificity over N seeded injections (18 as of Item 3, Paper
%  4a v2 — 4 disbursement/8 master-data/3 verification/3 reporting-reconciliation),
%  the reconstruct-and-reverify repair rate, the intact-suite false-positive flag,
%  and the statistical baseline's naming rate (the head-to-head the naming bar
%  must beat).
control_guard_row(control(N, DetR, NamR, SpecR, RepairR, FP, StatNam)) :-
    warm_corpus,
    control_ablation_summary(summary(N, DetR, NamR, SpecR, FP)),
    control_repair_rate(rate(_, RepairR)),
    baseline_comparison(comparison(_Sempl, _Chance, rates(_, _, StatNam), _Llm)).

%! discovery_guard_row(-Row) is det.
%  Row = discovery(NPerKind, DeclRecall, DeclPrecision, LiveMutation).
%  LiveMutation is 0 iff the discovery harness restored every ablated fact
%  (the asserts-nothing-into-the-live-ontology safety invariant). The corpus is
%  warmed first so the lazy-loaded multifile hooks are not mistaken for a leak.
discovery_guard_row(discovery(N, DeclRecall, DeclPrecision, LiveMutation)) :-
    discovery_trials(N),
    warm_corpus,
    live_ontology_snapshot(Before),
    discovery_summary(N,
        summary(_Rows, aggregate(_, _, declarative(DeclRecall, DeclPrecision)))),
    live_ontology_snapshot(After),
    ( Before == After -> LiveMutation = 0 ; LiveMutation = 1 ).

shuffle_row(Domain, shuffle(Domain, Trials, PhantomTotal, OrderingTotal, MissingTotal)) :-
    trial_count(Trials),
    domain_ground_truth(Domain, GT),
    numlist(1, Trials, Seeds),
    findall(BC-VC-MC,
            ( member(Seed, Seeds),
              seeded_shuffle_trial(GT, Seed, Seed, trial_result(_, _, Diff)),
              Diff = diff(bridges(BC, _), missing(MC, _), phantom(_, _), order_violations(VC, _))
            ),
            Triples),
    sums_from_triples(Triples, PhantomTotal, OrderingTotal, MissingTotal).

dropout_row(Domain, terminal(Domain, Trials, K, MeanPrecision, MeanRecall)) :-
    trial_count(Trials),
    dropout_k(K),
    domain_ground_truth(Domain, GT),
    numlist(1, Trials, Seeds),
    findall(P-R,
            ( member(Seed, Seeds),
              strategy_dropout_trial(GT, K, terminal, Seed, Seed,
                  trial_result(_, _, metrics(recall(R), precision(P), _, _, _), _))
            ),
            Pairs),
    means_from_pairs(Pairs, MeanPrecision, MeanRecall).

sums_from_triples(Triples, SumB, SumV, SumM) :-
    findall(B, member(B-_-_, Triples), Bs),
    findall(V, member(_-V-_, Triples), Vs),
    findall(M, member(_-_-M, Triples), Ms),
    sum_list(Bs, SumB),
    sum_list(Vs, SumV),
    sum_list(Ms, SumM).

means_from_pairs(Pairs, MeanP, MeanR) :-
    findall(P, member(P-_, Pairs), Ps),
    findall(R, member(_-R, Pairs), Rs),
    mean(Ps, MeanP),
    mean(Rs, MeanR).

mean([], 0.0).
mean(List, Mean) :-
    sum_list(List, Sum),
    length(List, N),
    N > 0,
    Mean is Sum / N.

% ---------------------------------------------------------------------------
% Guards
% ---------------------------------------------------------------------------

guardrails_ok(summary(ShuffleRows, DropoutRows, DiscoveryRow, DriverRow, ControlRow)) :-
    guard_terminal_precision(DropoutRows),
    guard_engine_execution_phantom_zero(ShuffleRows),
    guard_engine_maintenance_ordering_zero(ShuffleRows),
    guard_discovery(DiscoveryRow),
    guard_driver(DriverRow),
    guard_control(ControlRow).

%  W5-D (Phase XXI): no F rise on an unchanged, covered case across the recorded
%  history of the model (data/continual_history.pl) that a human has not accepted
%  (data/accepted_regressions.pl). Read from the record, so it adds no run time.
guard_continual :- continual:rises(_, []).

print_continual_guard :-
    continual:rises(A, U), length(A, NA), length(U, NU),
    (   NU =:= 0
    ->  format('GUARD continual_unaccepted_regressions: PASS (value=0; accepted=~w)~n', [NA])
    ;   format('GUARD continual_unaccepted_regressions: FAIL (value=~w; accepted=~w)~n', [NU, NA])
    ).

guard_terminal_precision(DropoutRows) :-
    forall(member(D, [engine_execution, engine_maintenance, sales]),
           ( member(terminal(D, _, _, P, _), DropoutRows),
             is_exact_one(P)
           )).

guard_engine_execution_phantom_zero(ShuffleRows) :-
    member(shuffle(engine_execution, _, Phantom, _, _), ShuffleRows),
    Phantom =:= 0.

guard_engine_maintenance_ordering_zero(ShuffleRows) :-
    member(shuffle(engine_maintenance, _, _, Ordering, _), ShuffleRows),
    Ordering =:= 0.

guard_discovery(discovery(_, _, DeclPrecision, LiveMutation)) :-
    discovery_precision_floor(Floor),
    DeclPrecision >= Floor - 1.0e-9,
    LiveMutation =:= 0.

%! guard_driver(+DriverRow) is semidet.
%  Every problem labelled solvable must solve, and the whole Driver benchmark must
%  assert nothing into the live ontology.
guard_driver(driver(_, SolvableSolved, Solvable, LiveMutation, _, _, _, _)) :-
    Solvable > 0,
    SolvableSolved =:= Solvable,
    LiveMutation =:= 0.

%! guard_control(+ControlRow) is semidet.
%  The V2a control-ablation benchmark: detection/naming/specificity/repair clear
%  their pre-registered floors, the intact suite has zero false positives, and
%  SEMPL strictly beats the statistical baseline on naming (the anomaly is named,
%  not merely counted).
guard_control(control(_, DetR, NamR, SpecR, RepairR, FP, StatNam)) :-
    Eps is 1.0e-9,
    control_detection_floor(DF),    DetR    >= DF - Eps,
    control_naming_floor(NF),       NamR    >= NF - Eps,
    control_specificity_floor(SF),  SpecR   >= SF - Eps,
    control_repair_floor(RF),       RepairR >= RF - Eps,
    FP =:= 0,
    NamR > StatNam + Eps.

is_exact_one(X) :-
    Eps is 1.0e-9,
    abs(X - 1.0) =< Eps.

% ---------------------------------------------------------------------------
% Output
% ---------------------------------------------------------------------------

print_summary(summary(ShuffleRows, DropoutRows, DiscoveryRow, DriverRow, ControlRow)) :-
    format('~n=== Benchmark Guardrails Summary ===~n', []),
    format('Shuffle:~n', []),
    forall(member(shuffle(D, T, B, V, M), ShuffleRows),
           format('  ~w (N=~w): phantom_bridges=~w ordering_errors=~w missing_steps=~w~n',
                  [D, T, B, V, M])),
    format('Dropout (terminal strategy):~n', []),
    forall(member(terminal(D, T, K, P, R), DropoutRows),
           format('  ~w (N=~w, K=~w): mean_precision=~6f mean_recall=~6f~n',
                  [D, T, K, P, R])),
    DiscoveryRow = discovery(DN, DRecall, DPrecision, DLive),
    format('Discovery (D0, ~w targets/kind, declarative):~n', [DN]),
    format('  mean_precision=~6f mean_recall=~6f live_mutation=~w~n',
           [DPrecision, DRecall, DLive]),
    DriverRow = driver(DrTotal, DrSolvSolved, DrSolvable, DrLive,
                       DrSolvRate, DrOverall, DrMeanAtt, DrIntervene),
    format('Discovery Driver (DD8, ~w seeded problems):~n', [DrTotal]),
    format('  solvable_solved=~w/~w success_rate=~6f overall_success=~6f mean_attempts_to_solve=~6f intervention_rate=~6f live_mutation=~w~n',
           [DrSolvSolved, DrSolvable, DrSolvRate, DrOverall, DrMeanAtt, DrIntervene, DrLive]),
    ControlRow = control(CN, CDet, CNam, CSpec, CRepair, CFP, CStatNam),
    format('Control-ablation (V2a, ~w blind injections):~n', [CN]),
    format('  detection=~6f naming=~6f specificity=~6f repair=~6f false_positive=~w statistical_naming=~6f~n',
           [CDet, CNam, CSpec, CRepair, CFP, CStatNam]),
    nl,
    print_guard('terminal_precision_engine_execution',
                member(terminal(engine_execution, _, _, P1, _), DropoutRows), P1),
    print_guard('terminal_precision_engine_maintenance',
                member(terminal(engine_maintenance, _, _, P2, _), DropoutRows), P2),
    print_guard('terminal_precision_sales',
                member(terminal(sales, _, _, P3, _), DropoutRows), P3),
    print_guard_int('shuffle_engine_execution_phantom_zero',
                    member(shuffle(engine_execution, _, B, _, _), ShuffleRows), B, 0),
    print_guard_int('shuffle_engine_maintenance_ordering_zero',
                    member(shuffle(engine_maintenance, _, _, V, _), ShuffleRows), V, 0),
    print_guard_floor('discovery_declarative_precision_floor',
                      DPrecision, DiscoveryRow),
    print_guard_int('discovery_no_live_mutation', true, DLive, 0),
    print_guard_int('driver_solvable_all_solved', true, DrSolvSolved, DrSolvable),
    print_guard_int('driver_no_live_mutation', true, DrLive, 0),
    print_guard_ge('control_detection_floor', CDet, control_detection_floor),
    print_guard_ge('control_naming_floor', CNam, control_naming_floor),
    print_guard_ge('control_specificity_floor', CSpec, control_specificity_floor),
    print_guard_ge('control_repair_floor', CRepair, control_repair_floor),
    print_guard_int('control_no_false_positive', true, CFP, 0),
    print_guard_beats('control_naming_beats_statistical', CNam, CStatNam).

print_guard_ge(Name, Value, FloorPred) :-
    G =.. [FloorPred, Floor], call(G),
    ( Value >= Floor - 1.0e-9
    -> format('GUARD ~w: PASS (value=~6f, floor=~4f)~n', [Name, Value, Floor])
    ;  format('GUARD ~w: FAIL (value=~6f, floor=~4f)~n', [Name, Value, Floor])
    ).

print_guard_beats(Name, Value, Baseline) :-
    ( Value > Baseline + 1.0e-9
    -> format('GUARD ~w: PASS (sempl=~6f > baseline=~6f)~n', [Name, Value, Baseline])
    ;  format('GUARD ~w: FAIL (sempl=~6f, baseline=~6f)~n', [Name, Value, Baseline])
    ).

print_guard_floor(Name, Value, discovery(_, _, _, _)) :-
    discovery_precision_floor(Floor),
    ( Value >= Floor - 1.0e-9
    -> format('GUARD ~w: PASS (value=~6f, floor=~4f)~n', [Name, Value, Floor])
    ;  format('GUARD ~w: FAIL (value=~6f, floor=~4f)~n', [Name, Value, Floor])
    ).

print_guard(Name, FetchGoal, Value) :-
    ( call(FetchGoal), is_exact_one(Value)
    -> format('GUARD ~w: PASS (value=~6f)~n', [Name, Value])
    ;  format('GUARD ~w: FAIL (value=~6f)~n', [Name, Value])
    ).

print_guard_int(Name, FetchGoal, Value, Expect) :-
    ( call(FetchGoal), Value =:= Expect
    -> format('GUARD ~w: PASS (value=~w)~n', [Name, Value])
    ;  format('GUARD ~w: FAIL (value=~w, expected=~w)~n', [Name, Value, Expect])
    ).

print_error(Msg) :-
    format(user_error, 'ERROR: ~w~n', [Msg]).

write_summary_file(summary(ShuffleRows, DropoutRows, DiscoveryRow, DriverRow, ControlRow)) :-
    summary_file(File),
    ensure_parent_dir(File),
    setup_call_cleanup(
        open(File, write, Stream),
        write_json_summary(Stream, ShuffleRows, DropoutRows, DiscoveryRow, DriverRow, ControlRow),
        close(Stream)
    ).

ensure_parent_dir(File) :-
    atom_chars(File, Chars),
    append(DirChars, [_Slash|_Tail], Chars),
    reverse(Chars, Rev),
    append(_FileRev, ['/'|DirRev], Rev),
    reverse(DirRev, DirChars),
    atom_chars(Dir, DirChars),
    make_directory_path(Dir).

write_json_summary(Stream, ShuffleRows, DropoutRows, DiscoveryRow, DriverRow, ControlRow) :-
    format(Stream, '{~n', []),
    format(Stream, '  "shuffle": [~n', []),
    write_shuffle_json(Stream, ShuffleRows),
    format(Stream, '  ],~n', []),
    format(Stream, '  "dropout_terminal": [~n', []),
    write_dropout_json(Stream, DropoutRows),
    format(Stream, '  ],~n', []),
    DiscoveryRow = discovery(DN, DRecall, DPrecision, DLive),
    format(Stream, '  "discovery": {"targets_per_kind":~w,"declarative_mean_precision":~6f,"declarative_mean_recall":~6f,"live_mutation":~w},~n',
           [DN, DPrecision, DRecall, DLive]),
    DriverRow = driver(DrTotal, DrSolvSolved, DrSolvable, DrLive,
                       DrSolvRate, DrOverall, DrMeanAtt, DrIntervene),
    format(Stream, '  "driver": {"seeded_problems":~w,"solvable_solved":~w,"solvable":~w,"solvable_success_rate":~6f,"overall_success_rate":~6f,"mean_attempts_to_solve":~6f,"intervention_rate":~6f,"live_mutation":~w},~n',
           [DrTotal, DrSolvSolved, DrSolvable, DrSolvRate, DrOverall, DrMeanAtt, DrIntervene, DrLive]),
    ControlRow = control(CN, CDet, CNam, CSpec, CRepair, CFP, CStatNam),
    format(Stream, '  "control_ablation": {"injections":~w,"detection":~6f,"naming":~6f,"specificity":~6f,"repair":~6f,"false_positive":~w,"statistical_naming":~6f}~n',
           [CN, CDet, CNam, CSpec, CRepair, CFP, CStatNam]),
    format(Stream, '}~n', []).

write_shuffle_json(_Stream, []) :- !.
write_shuffle_json(Stream, [shuffle(D, T, B, V, M)]) :-
    format(Stream,
           '    {"domain":"~w","trials":~w,"phantom_bridges":~w,"ordering_errors":~w,"missing_steps":~w}~n',
           [D, T, B, V, M]).
write_shuffle_json(Stream, [shuffle(D, T, B, V, M)|Rest]) :-
    format(Stream,
           '    {"domain":"~w","trials":~w,"phantom_bridges":~w,"ordering_errors":~w,"missing_steps":~w},~n',
           [D, T, B, V, M]),
    write_shuffle_json(Stream, Rest).

write_dropout_json(_Stream, []) :- !.
write_dropout_json(Stream, [terminal(D, T, K, P, R)]) :-
    format(Stream,
           '    {"domain":"~w","trials":~w,"k":~w,"mean_precision":~6f,"mean_recall":~6f}~n',
           [D, T, K, P, R]).
write_dropout_json(Stream, [terminal(D, T, K, P, R)|Rest]) :-
    format(Stream,
           '    {"domain":"~w","trials":~w,"k":~w,"mean_precision":~6f,"mean_recall":~6f},~n',
           [D, T, K, P, R]),
    write_dropout_json(Stream, Rest).

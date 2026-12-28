% ===========================================================================
% Ablation experiment: entropy reduction vs declarative-ontology footprint.
%
% Measures, over 40 seeded random permutations of the 42-step sales ground
% truth, the Kendall-tau order-violation count under progressively reduced
% ontologies.  Quantifies how much of the chaos->order entropy collapse is
% supplied by domain-general engine inference vs. authored declarative facts.
%
% Run:
%   swipl -g "consult('tests/ablation_entropy.pl'), run_ablation, halt" \
%         tests/test_shuffle_harness.pl
% ===========================================================================

:- use_module(library(random)).

%! bench(-Avg, -Min, -Max) is det.
%  Runs the engine over 40 seeded shuffles and aggregates violation counts.
bench(Avg, Mn, Mx) :-
    test_shuffle_harness:ground_truth(GT),
    findall(V,
        ( between(1, 40, S),
          set_random(seed(S)),
          random_permutation(GT, Sh),
          once(process_model:repair_process(Sh, R)),
          test_shuffle_harness:diff_with_gt(GT, R,
              diff(_, _, _, order_violations(V, _)))
        ), Vs),
    sum_list(Vs, Sum), length(Vs, L), Avg is Sum / L,
    min_list(Vs, Mn), max_list(Vs, Mx).

%! raw_baseline(-Avg, -Min, -Max) is det.
%  Violation count of the *unprocessed* shuffle (engine disabled) — the
%  chaos baseline against which entropy reduction is measured.
raw_baseline(Avg, Mn, Mx) :-
    test_shuffle_harness:ground_truth(GT),
    findall(V,
        ( between(1, 40, S),
          set_random(seed(S)),
          random_permutation(GT, Sh),
          test_shuffle_harness:diff_with_gt(GT, Sh,
              diff(_, _, _, order_violations(V, _)))
        ), Vs),
    sum_list(Vs, Sum), length(Vs, L), Avg is Sum / L,
    min_list(Vs, Mn), max_list(Vs, Mx).

count_pred(Pred/Arity, N) :-
    functor(Head, Pred, Arity),
    findall(1, process_model:Head, L), length(L, N).

report(Label, Avg, Mn, Mx) :-
    format("~w~t~45|avg=~2f  min=~w  max=~w~n", [Label, Avg, Mn, Mx]).

run_ablation :-
    nl,
    format("=== Ablation: entropy reduction vs ontology footprint ===~n~n"),

    % Footprint of the declarative residue (domain-specific authored facts).
    count_pred(object_sequence/4, NObjSeq),
    count_pred(process_step_precedes/3, NStep3),
    count_pred(process_step_precedes/4, NStep4),
    count_pred(result_state_precedes/2, NState),
    NStep is NStep3 + NStep4,
    format("Authored object_sequence facts:        ~w~n", [NObjSeq]),
    format("Authored process_step_precedes facts:  ~w~n", [NStep]),
    format("Engine result_state_precedes facts:    ~w (domain-general)~n~n", [NState]),

    % Theoretical input entropy.
    format("Input ordering entropy  H = log2(42!) ~~ 169 bits~n~n"),

    % --- Condition 0: chaos baseline (engine off) ---
    raw_baseline(A0, Mn0, Mx0),
    report("0. Raw shuffle (engine disabled)", A0, Mn0, Mx0),

    % --- Condition 1: full ontology ---
    bench(A1, Mn1, Mx1),
    report("1. Full engine + ontology", A1, Mn1, Mx1),

    % --- Condition 2: minus authored object_sequence ONLY ---
    findall(os(A,B,C,D), retract(process_model:object_sequence(A,B,C,D)), SavedOS),
    bench(A2, Mn2, Mx2),
    report("2.  - object_sequence only", A2, Mn2, Mx2),
    forall(member(os(A,B,C,D), SavedOS),
           assertz(process_model:object_sequence(A,B,C,D))),

    % --- Condition 3: minus authored process_step_precedes ONLY ---
    findall(sp3(A,B,C),
            retract(process_model:process_step_precedes(A,B,C)), SavedSP3),
    findall(sp4(A,B,C,D),
            retract(process_model:process_step_precedes(A,B,C,D)), SavedSP4),
    bench(A3, Mn3, Mx3),
    report("3.  - process_step_precedes only", A3, Mn3, Mx3),

    % --- Condition 4: minus BOTH authored layers (engine-only) ---
    findall(os(A,B,C,D), retract(process_model:object_sequence(A,B,C,D)), SavedOS2),
    bench(A4, Mn4, Mx4),
    report("4.  - both (domain-general engine only)", A4, Mn4, Mx4),

    % --- Restore all retracted facts ---
    forall(member(os(A,B,C,D), SavedOS2),
           assertz(process_model:object_sequence(A,B,C,D))),
    forall(member(sp3(A,B,C), SavedSP3),
           assertz(process_model:process_step_precedes(A,B,C))),
    forall(member(sp4(A,B,C,D), SavedSP4),
           assertz(process_model:process_step_precedes(A,B,C,D))),

    nl,
    format("Reduction by full system:  ~2f -> ~2f violations~n", [A0, A1]),
    PctEngine is (A0 - A4) / A0 * 100,
    PctFull   is (A0 - A1) / A0 * 100,
    format("Engine-only collapse:      ~2f%% of disorder removed (Level 3 patterns + lifecycle)~n", [PctEngine]),
    format("Full-system collapse:      ~2f%% of disorder removed~n", [PctFull]),
    nl.

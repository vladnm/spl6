% test_shuffle_harness.pl
%
% Chaos-engineering harness for engine hardening.
%
% Strategy
% --------
% 1. Load the canonical 42-step sales process as ground truth (GT).
% 2. Randomly permute the GT actions to simulate a fully disordered input
%    (as if an LLM produced valid steps but in an unknown order).
% 3. Run the engine's repair_process/2 on the shuffled list.
% 4. Compare the result to GT:
%      - How many phantom bridge actions were injected?
%      - How many GT steps are missing from the output?
%      - How many ordering violations remain (A before B in GT but B before A in output)?
% 5. Classify each trial as: perfect_recovery / phantom_bridges / ordering_error /
%    missing_steps / normalization_failed / combined.
% 6. Aggregate N trials, print a summary report, and emit a prioritised
%    engine-hardening action plan derived from the failure profile.
%
% Usage (from SWI-Prolog top level):
%   ?- [tests/test_shuffle_harness].
%   ?- run_shuffle_report.           % 10 trials (default)
%   ?- run_shuffle_report(20).       % N trials
%
% Unit tests (plunit):
%   ?- run_tests(shuffle_harness).

:- module(test_shuffle_harness, [
    run_shuffle_report/0,
    run_shuffle_report/1,
    run_shuffle_report_for/2,
    run_shuffle_report_for/3,
    domain_ground_truth/2,
    seeded_shuffle_trial/4,
    shuffle_trial/3,
    diff_with_gt/3,
    classify_diff/2,
    generate_hardening_plan/2,
    list_unconstrained_pairs/0,
    list_unconstrained_pairs/1,
    unconstrained_pairs/2,
    run_diagnostic_trial/0,
    run_diagnostic_trial/1
]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit),  [run_tests/1, begin_tests/1, end_tests/1]).
:- use_module(library(lists),   [numlist/3, nth1/3, last/2]).
:- use_module(library(random),  [random_permutation/2]).
:- use_module(sempl(process_model),
              [repair_process/2, order_process/3, verify_process_knowledge/2,
               delivery_pattern/1, lifecycle_stage/2,
               same_traceable_object/2, effective_object_sequence/3]).
:- use_module('../data/time_ontology', [temporal_constraint/4]).
:- use_module('../data/object_ontology', [hasPart/2]).
:- use_module(sempl(process_library_registry), [process_actions/2]).
% Load shuffle_test AFTER process_model so its multifile contributions
% (object_sequence/4, process_step_precedes/4, etc.) are registered in the
% already-initialised process_model module.
:- use_module('../process_library/shuffle_test/shuffle_test.pl', []).

% ============================================================================
% 1. GROUND TRUTH
% ============================================================================

%! ground_truth(-GT:list) is det.
%  Returns the canonical 42-step ordered action list.
ground_truth(GT) :-
    process_library_shuffle_test:normalized_actions(GT).

% ============================================================================
% 2. SHUFFLE
% ============================================================================

%! shuffle_actions(+Actions:list, -Shuffled:list) is det.
%  Produces a random permutation using SWI-Prolog's library(random).
shuffle_actions(Actions, Shuffled) :-
    random_permutation(Actions, Shuffled).

% ============================================================================
% 3. SINGLE TRIAL
% ============================================================================

%! shuffle_trial(+GroundTruth:list, +TrialNum:integer, -Result:compound) is det.
%
%  Result = trial_result(TrialNum, Classification, Diff)
%    where Diff = diff(bridges/2, missing/2, phantom/2, order_violations/2)
%
%  On engine error the trial is recorded as normalization_failed.
shuffle_trial(GroundTruth, TrialNum, trial_result(TrialNum, Classification, Diff)) :-
    shuffle_actions(GroundTruth, Shuffled),
    (   catch(repair_process(Shuffled, Normalized), Error,
              ( format("Trial ~w: repair_process/2 threw ~w~n", [TrialNum, Error]),
                fail ))
    ->  diff_with_gt(GroundTruth, Normalized, Diff),
        classify_diff(Diff, Classification)
    ;   Diff = diff(bridges(0, []), missing(0, []), phantom(0, []), order_violations(0, [])),
        Classification = normalization_failed
    ).

% ============================================================================
% 4. DIFF: compare normalized output to ground truth
% ============================================================================

%! diff_with_gt(+GT:list, +Norm:list, -Diff:compound) is det.
%
%  Diff components:
%    bridges(Count, List)         - bridge/create actions added by the engine
%    missing(Count, Ids)          - GT step IDs absent from Norm original steps
%    phantom(Count, List)         - original-looking steps in Norm not in GT
%    order_violations(Count, Pairs) - pairs (Id1,Id2) where GT has Id1<Id2
%                                     but Norm has Id2 before Id1
diff_with_gt(GT, Norm, Diff) :-
    % Separate injected bridge actions from original steps
    partition(is_bridge_action, Norm, Bridges, NormOriginal),

    % GT step IDs
    maplist(action_id, GT, GTIds),

    % Original-step IDs in Norm
    maplist(action_id, NormOriginal, NormOrigIds),

    % Missing: GT steps whose ID does not appear in Norm
    include(missing_from(NormOrigIds), GTIds, MissingIds),

    % Phantom: Norm original steps whose ID does not appear in GT
    include(missing_from(GTIds), NormOrigIds, PhantomIds),

    % Ordering violations among GT steps that both GT and Norm contain
    intersection(GTIds, NormOrigIds, SharedIds),
    findall(pair(Id1, Id2),
            ordering_violation(GT, NormOriginal, SharedIds, Id1, Id2),
            OrderViolations),

    length(Bridges,        BC),
    length(MissingIds,     MC),
    length(PhantomIds,     PC),
    length(OrderViolations, VC),

    Diff = diff(
        bridges(BC, Bridges),
        missing(MC, MissingIds),
        phantom(PC, PhantomIds),
        order_violations(VC, OrderViolations)
    ).

%! is_bridge_action(+Action:compound) is semidet.
%  True for actions whose ID was synthesised by the repair engine
%  (IDs starting with 'bridge_', 'create_', 'notify_', 'review_',
%   'request_', or 'retry_').
is_bridge_action(action(Id, _, _, _, _, _, _)) :-
    atom_string(Id, S),
    (   sub_string(S, 0, _, _, "bridge_")
    ;   sub_string(S, 0, _, _, "create_")
    ;   sub_string(S, 0, _, _, "notify_")
    ;   sub_string(S, 0, _, _, "review_")
    ;   sub_string(S, 0, _, _, "request_")
    ;   sub_string(S, 0, _, _, "retry_")
    ), !.

action_id(action(Id, _, _, _, _, _, _), Id).

missing_from(List, Elem) :- \+ memberchk(Elem, List).

%! ordering_violation(+GT, +Norm, +SharedIds, -Id1, -Id2) is nondet.
%  Generates pairs where GT order is Id1<Id2 but Norm has Id2 before Id1.
ordering_violation(GT, Norm, SharedIds, Id1, Id2) :-
    member(Id1, SharedIds),
    member(Id2, SharedIds),
    Id1 \= Id2,
    id_position(Id1, GT,   P1GT),
    id_position(Id2, GT,   P2GT),
    P1GT < P2GT,                        % Id1 before Id2 in GT
    id_position(Id1, Norm, P1N),
    id_position(Id2, Norm, P2N),
    P1N > P2N.                          % Id2 before Id1 in Norm — violation

id_position(Id, Actions, Pos) :-
    nth1(Pos, Actions, action(Id, _, _, _, _, _, _)), !.

% ============================================================================
% 5. CLASSIFICATION
% ============================================================================

%! classify_diff(+Diff:compound, -Class:atom_or_compound) is det.
%
%  Classes (priority order — first matching rule wins):
%    normalization_failed              engine threw or returned empty
%    perfect_recovery                  zero defects
%    missing_steps(N)                  GT steps absent from output
%    phantom_steps(N)                  unexpected non-bridge steps
%    phantom_bridges_only(N)           only bridge injections, correct order
%    ordering_error_only(N)            wrong order, no phantom bridges
%    combined(bridges:N, violations:V) both phantom bridges and order errors
classify_diff(
    diff(bridges(BC, _), missing(MC, _), phantom(PC, _), order_violations(VC, _)),
    Class) :-
    (   MC > 0                -> Class = missing_steps(MC)
    ;   PC > 0                -> Class = phantom_steps(PC)
    ;   BC =:= 0, VC =:= 0   -> Class = perfect_recovery
    ;   BC > 0, VC =:= 0     -> Class = phantom_bridges_only(BC)
    ;   BC =:= 0, VC > 0     -> Class = ordering_error_only(VC)
    ;                            Class = combined(bridges(BC), violations(VC))
    ).

% ============================================================================
% 6. RUN N TRIALS
% ============================================================================

%! run_shuffle_report is det.  Runs 10 trials.
run_shuffle_report :- run_shuffle_report(10).

%! run_shuffle_report(+N:integer) is det.
%  Runs N shuffle trials, prints per-trial results, then the aggregate
%  summary, and finally the engine-hardening action plan.
run_shuffle_report(N) :-
    ground_truth(GT),
    length(GT, GTLen),
    numlist(1, N, TrialNums),
    format("~n~`=t~60|~n"),
    format(" SHUFFLE CHAOS HARNESS — ~w trials on ~w-step process~n", [N, GTLen]),
    format("~`=t~60|~n~n"),
    maplist(run_and_print_trial(GT), TrialNums, Results),
    nl,
    print_aggregate_report(Results, N),
    nl,
    collect_failure_classes(Results, Classes),
    generate_hardening_plan(Classes, Plan),
    print_hardening_plan(Plan).

run_and_print_trial(GT, TrialNum, Result) :-
    shuffle_trial(GT, TrialNum, Result),
    print_trial_line(Result).

% ----------------------------------------------------------------------------
% 6b. DOMAIN-PARAMETRIZED, SEEDED REPORT (self-model harness, plan Phase 2)
% ----------------------------------------------------------------------------

%! domain_ground_truth(+Domain:atom, -GT:list) is det.
%  Loads any registered process-library domain's flattened action list as the
%  shuffle ground truth (e.g. engine_execution, sales, rna_transport).
domain_ground_truth(Domain, GT) :-
    process_actions(Domain, GT).

%! seeded_shuffle_trial(+GT:list, +Seed:integer, +TrialNum:integer, -Result) is det.
%  Like shuffle_trial/3 but sets a deterministic RNG seed first so the trial is
%  reproducible across runs (Seed maps 1:1 to a fixed permutation).
seeded_shuffle_trial(GT, Seed, TrialNum, Result) :-
    set_random(seed(Seed)),
    shuffle_trial(GT, TrialNum, Result).

%! run_shuffle_report_for(+Domain:atom, +N:integer) is det.
%  Seeded N-trial shuffle report on a named process-library domain.
run_shuffle_report_for(Domain, N) :-
    domain_ground_truth(Domain, GT),
    run_shuffle_report_for(Domain, GT, N).

%! run_shuffle_report_for(+Label:atom, +GT:list, +N:integer) is det.
%  Seeded N-trial shuffle report on an explicit ground-truth list. Seeds are
%  1..N so the full run is reproducible; prints the failing seeds explicitly so
%  brittle permutations can be replayed in isolation.
run_shuffle_report_for(Label, GT, N) :-
    length(GT, GTLen),
    numlist(1, N, Seeds),
    format("~n~`=t~60|~n"),
    format(" SEEDED SHUFFLE HARNESS — ~w trials on ~w (~w steps)~n", [N, Label, GTLen]),
    format("~`=t~60|~n~n"),
    maplist(run_and_print_seeded_trial(GT), Seeds, Results),
    nl,
    print_aggregate_report(Results, N),
    nl,
    findall(S,
            ( member(S, Seeds),
              nth1(S, Results, trial_result(_, Class, _)),
              Class \= perfect_recovery ),
            FailingSeeds),
    ( FailingSeeds == [] ->
        format("  Failing seeds: none~n")
    ;   format("  Failing seeds: ~w~n", [FailingSeeds])
    ),
    nl,
    collect_failure_classes(Results, Classes),
    generate_hardening_plan(Classes, Plan),
    print_hardening_plan(Plan).

run_and_print_seeded_trial(GT, Seed, Result) :-
    seeded_shuffle_trial(GT, Seed, Seed, Result),
    print_trial_line(Result).

%! print_trial_line(+Result:compound) is det.
print_trial_line(trial_result(N, Class, Diff)) :-
    Diff = diff(bridges(BC, _), missing(MC, _), phantom(PC, _), order_violations(VC, _)),
    format("  Trial ~`0t~2|~w: class=~w  bridges=~w missing=~w phantom=~w violations=~w~n",
           [N, Class, BC, MC, PC, VC]).

% ============================================================================
% 7. AGGREGATE REPORT
% ============================================================================

%! print_aggregate_report(+Results:list, +N:integer) is det.
print_aggregate_report(Results, N) :-
    format("~`-t~60|~n"),
    format(" AGGREGATE SUMMARY (~w trials)~n", [N]),
    format("~`-t~60|~n"),

    include(is_perfect(Results), Results, Perfect),
    length(Perfect, PerfectCount),

    collect_failure_classes(Results, AllClasses),
    msort(AllClasses, SortedClasses),
    group_classes(SortedClasses, Grouped),

    format("  Perfect recoveries : ~w / ~w~n", [PerfectCount, N]),
    format("  Failure classes:~n"),
    forall(member(class(C, Cnt), Grouped),
           format("    ~w  x ~w~n", [Cnt, C])),

    % Metric totals
    findall(BC,
            member(trial_result(_, _, diff(bridges(BC,_),_,_,_)), Results),
            AllBC),
    findall(VC,
            member(trial_result(_, _, diff(_,_,_,order_violations(VC,_))), Results),
            AllVC),
    findall(MC,
            member(trial_result(_, _, diff(_,missing(MC,_),_,_)), Results),
            AllMC),
    sum_list(AllBC, TotalBC), sum_list(AllVC, TotalVC), sum_list(AllMC, TotalMC),
    format("~n  Cumulative phantom bridges  : ~w~n", [TotalBC]),
    format("  Cumulative ordering errors  : ~w~n", [TotalVC]),
    format("  Cumulative missing steps    : ~w~n", [TotalMC]),
    format("~`-t~60|~n").

is_perfect(Results, trial_result(_, perfect_recovery, _)) :-
    member(trial_result(_, perfect_recovery, _), Results).

collect_failure_classes(Results, Classes) :-
    findall(C,
            (member(trial_result(_, C, _), Results), C \= perfect_recovery),
            Classes).

%! group_classes(+SortedClasses:list, -Grouped:list) is det.
group_classes([], []).
group_classes([C|Rest], [class(C, Count)|Tail]) :-
    include(=(C), [C|Rest], Same),
    exclude(=(C), Rest, Different),
    length(Same, Count),
    group_classes(Different, Tail).

sum_list([], 0).
sum_list([H|T], Sum) :- sum_list(T, S1), Sum is H + S1.

% ============================================================================
% 8. HARDENING ACTION PLAN
% ============================================================================

%! generate_hardening_plan(+FailureClasses:list, -Plan:list) is det.
%
%  Maps observed failure classes to concrete engine-hardening action items.
%  Each item is action_item(Priority, Category, Description).
%  Priority: 1=critical, 2=high, 3=medium, 4=low.
generate_hardening_plan(Classes, Plan) :-
    findall(Item, hardening_action(Classes, Item), RawPlan),
    sort(RawPlan, Plan).

% Rule: phantom bridges present → ordering must precede gap detection
hardening_action(Classes,
    action_item(1, order_before_gap_detection,
        'repair_process_once currently builds its knowledge trace on the raw \c
         (unordered) input list. Shuffled steps trigger false existence/access \c
         gaps that produce phantom bridge insertions. Fix: call order_process/2 \c
         first; only run build_knowledge_trace on the ordered list.')) :-
    has_phantom_bridges(Classes).

% Rule: ordering errors remain after repair → transition signature gaps
hardening_action(Classes,
    action_item(2, extend_transition_signatures,
        'Some send/receive pairs (or generate/send or approve/pay chains) lack \c
         a registered transition_signature/3 entry. The enhanced_order_process \c
         falls back to simple_order_process which cannot anchor those pairs, \c
         leaving violations. Fix: identify pattern-pairs that produce ordering \c
         violations and add their signatures to data/transition_signatures.pl.')) :-
    has_ordering_errors(Classes).

% Rule: missing steps → engine drops steps under certain shuffle configurations
hardening_action(Classes,
    action_item(1, step_count_invariant,
        'The engine produced fewer steps than the input after repair. This \c
         indicates a step was silently dropped during reordering or bridge \c
         insertion. Fix: add a postcondition assertion in repair_process/2 \c
         that the output contains at least as many original-ID steps as the \c
         input (bridge IDs are additional, never replacements).')) :-
    has_missing_steps(Classes).

% Rule: normalization failures → ordering conflicts triggered on shuffled input
hardening_action(Classes,
    action_item(2, pre_pass_conflict_resolution,
        'order_process/3 returned failure(workflow_gate_conflict) on a shuffled \c
         but structurally complete input. The conflict arose because a terminal \c
         gate state was detected before the gated step was seen. Fix: add a \c
         pre-pass that resolves gate-conflict false positives when the full \c
         action set is known to be complete (e.g., both the gate and its \c
         downstream consumer exist in the input).')) :-
    has_normalization_failures(Classes).

% Rule: any failure → add shuffle regression to CI
hardening_action(Classes,
    action_item(3, ci_shuffle_regression,
        'Add a plunit test that runs shuffle_trial/3 with a fixed random seed \c
         and asserts perfect_recovery. A fixed seed makes the test deterministic \c
         for CI. The seed should be chosen as the first seed that reveals the \c
         highest-priority failure class so it stays meaningful after engine \c
         fixes.')) :-
    Classes \= [].

% Rule: combined failures → per-chain analysis
hardening_action(Classes,
    action_item(3, per_chain_failure_analysis,
        'Some trials show combined phantom-bridge + ordering-error failures. \c
         Decompose by causal chain (send/receive, generate/send/receive, \c
         approve/pay). Identify which chain types produce violations most \c
         frequently. This will guide which transition signatures to add first.')) :-
    has_combined(Classes).

% --- helpers ---
has_phantom_bridges(Classes) :-
    member(C, Classes),
    (C = phantom_bridges_only(_) ; C = combined(bridges(_), _)), !.

has_ordering_errors(Classes) :-
    member(C, Classes),
    (C = ordering_error_only(_) ; C = combined(_, violations(_))), !.

has_missing_steps(Classes) :-
    member(missing_steps(_), Classes), !.

has_normalization_failures(Classes) :-
    member(normalization_failed, Classes), !.

has_combined(Classes) :-
    member(combined(_, _), Classes), !.

% ============================================================================
% 9. PRINT HARDENING PLAN
% ============================================================================

print_hardening_plan([]) :-
    format("~n  (No failures detected — engine is robust to this shuffle set.)~n").
print_hardening_plan(Plan) :-
    Plan \= [],
    format("~`=t~60|~n"),
    format(" ENGINE HARDENING ACTION PLAN~n"),
    format("~`=t~60|~n"),
    forall(member(action_item(P, Cat, Desc), Plan),
           ( format("~n  [P~w] ~w~n", [P, Cat]),
             print_wrapped(Desc, 4, 56) )).

%! print_wrapped(+Text:atom, +Indent:int, +Width:int) is det.
print_wrapped(Text, Indent, Width) :-
    atom_string(Text, S),
    split_string(S, " ", "", Words),
    IndentAtom is Indent,
    print_words(Words, IndentAtom, Width, 0).

print_words([], _, _, _) :- nl.
print_words([W|Rest], Indent, Width, Col) :-
    string_length(W, WLen),
    NewCol is Col + WLen + 1,
    ( Col =:= 0 ->
        tab(Indent), write(W), print_words(Rest, Indent, Width, WLen)
    ; NewCol > Width ->
        nl, tab(Indent), write(W), print_words(Rest, Indent, Width, WLen)
    ;
        write(' '), write(W), print_words(Rest, Indent, Width, NewCol)
    ).

% ============================================================================
% 10. PLUNIT REGRESSION TESTS
% ============================================================================

:- begin_tests(shuffle_harness).

% Sanity: ground truth loads and has exactly 42 steps.
test(ground_truth_has_42_steps) :-
    ground_truth(GT),
    length(GT, 42).

% Sanity: repair of already-ordered GT adds no bridges.
test(ordered_gt_repairs_to_same_length) :-
    ground_truth(GT),
    repair_process(GT, Repaired),
    length(GT, L),
    length(Repaired, L).

% Structural: diff of GT against itself is all zeros.
test(diff_of_gt_with_itself_is_zero) :-
    ground_truth(GT),
    diff_with_gt(GT, GT, Diff),
    Diff = diff(bridges(0,_), missing(0,_), phantom(0,_), order_violations(0,_)).

% Structural: classify a perfect diff as perfect_recovery.
test(classify_zero_diff_as_perfect) :-
    Diff = diff(bridges(0,[]), missing(0,[]), phantom(0,[]), order_violations(0,[])),
    classify_diff(Diff, perfect_recovery).

% Structural: classify a bridge-only diff correctly.
test(classify_bridge_only_diff) :-
    Diff = diff(bridges(3,[_,_,_]), missing(0,[]), phantom(0,[]), order_violations(0,[])),
    classify_diff(Diff, phantom_bridges_only(3)).

% Structural: classify missing-steps diff.
test(classify_missing_steps_diff) :-
    Diff = diff(bridges(0,[]), missing(2,[sr1,sr2]), phantom(0,[]), order_violations(0,[])),
    classify_diff(Diff, missing_steps(2)).

% Behavioral: shuffling the GT always produces 42 actions.
test(shuffle_preserves_length) :-
    ground_truth(GT),
    shuffle_actions(GT, Shuffled),
    length(Shuffled, 42).

% Behavioral: a single trial always returns a valid result term.
test(single_trial_returns_result_term) :-
    ground_truth(GT),
    shuffle_trial(GT, 1, Result),
    Result = trial_result(1, _Class, _Diff).

% Behavioral: hardening plan generated for known failure classes.
test(hardening_plan_from_phantom_bridges) :-
    Classes = [phantom_bridges_only(5)],
    generate_hardening_plan(Classes, Plan),
    once(member(action_item(1, order_before_gap_detection, _), Plan)).

test(hardening_plan_from_ordering_errors) :-
    Classes = [ordering_error_only(3)],
    generate_hardening_plan(Classes, Plan),
    once(member(action_item(2, extend_transition_signatures, _), Plan)).

test(hardening_plan_always_includes_ci_regression_for_any_failure) :-
    Classes = [phantom_bridges_only(1)],
    generate_hardening_plan(Classes, Plan),
    once(member(action_item(3, ci_shuffle_regression, _), Plan)).

:- end_tests(shuffle_harness).

run_shuffle_harness_tests :-
    run_tests(shuffle_harness).

% ============================================================================
% DIAGNOSTIC TRIAL — manual analysis of a single shuffle failure
% ============================================================================
%
% Usage:
%   ?- run_diagnostic_trial.          % one trial, full output
%   ?- run_diagnostic_trial(12).      % first 12 violations shown, rest counted
%
% Prints:
%   1. Shuffled input (42 steps in random order)
%   2. Engine output after repair_process/2 (original steps only, no bridges)
%   3. Bridge actions inserted by the engine
%   4. Each ordering violation: GT position A < B but engine placed B before A
%      — with pattern types, object names, and what graph edge is missing

%! run_diagnostic_trial is det.  Shows all violations.
run_diagnostic_trial :- run_diagnostic_trial(all).

%! run_diagnostic_trial(+MaxViolations:integer_or_all) is det.
run_diagnostic_trial(MaxViolations) :-
    ground_truth(GT),
    shuffle_actions(GT, Shuffled),
    repair_process(Shuffled, Normalized),
    partition(is_bridge_action, Normalized, Bridges, NormOriginal),

    format("~n~`=t~60|~n"),
    format(" DIAGNOSTIC TRIAL~n"),
    format("~`=t~60|~n"),

    % 1 — Shuffled input
    format("~n--- SHUFFLED INPUT (42 steps, random order) ---~n"),
    print_step_table(Shuffled),

    % 2 — Engine output (original steps only)
    format("~n--- ENGINE OUTPUT (original steps, after repair) ---~n"),
    print_step_table(NormOriginal),

    % 3 — Bridges inserted
    length(Bridges, BLen),
    format("~n--- BRIDGES INSERTED BY ENGINE (~w) ---~n", [BLen]),
    ( BLen =:= 0 ->
        format("  (none)~n")
    ;
        maplist([action(Id,Pat,Actor,_,Obj,Aux,_)]>>
                format("  [+] ~w  ~w  ~w  ~w  → ~w~n", [Id, Pat, Actor, Obj, Aux]),
                Bridges)
    ),

    % 4 — Ordering violations with causal explanation
    maplist(action_id, GT, GTIds),
    maplist(action_id, NormOriginal, NormIds),
    intersection(GTIds, NormIds, SharedIds),
    findall(viol(Id1,Id2,Pat1,Pat2,Obj1,Obj2,Actor1,Actor2,AuxObj1),
            ( ordering_violation(GT, NormOriginal, SharedIds, Id1, Id2),
              member(action(Id1, Pat1, Actor1, _, Obj1, AuxObj1, _), GT),
              member(action(Id2, Pat2, Actor2, _, Obj2, _, _), GT)
            ),
            AllViols),
    length(AllViols, ViolCount),
    format("~n--- ORDERING VIOLATIONS (~w total) ---~n", [ViolCount]),
    format("  Format: GT-pos(A→B)  PatA(IdA,ObjA)  →  PatB(IdB,ObjB)  | diagnosis~n~n"),
    ( MaxViolations = all -> ShowN = ViolCount ; ShowN = MaxViolations ),
    numlist(1, ShowN, Indices),
    forall(
        ( nth1(I, AllViols, V), member(I, Indices) ),
        print_violation(V, GT, NormOriginal)
    ),
    ( ViolCount > ShowN ->
        Remaining is ViolCount - ShowN,
        format("  ... (~w more violations not shown)~n", [Remaining])
    ; true ),

    % 5 — Summary by pattern pair
    findall(Pat1-Pat2,
            member(viol(_,_,Pat1,Pat2,_,_,_,_,_), AllViols),
            PP0),
    msort(PP0, PP), sort(PP, UPP),
    format("~n--- VIOLATION SUMMARY BY PATTERN PAIR ---~n"),
    forall(member(Pair, UPP),
           ( findall(x, member(Pair, PP), Xs), length(Xs, C),
             format("  ~w  x  ~w~n", [C, Pair]) )),
    format("~`=t~60|~n").

%! print_step_table(+Actions:list) is det.
%  Prints a compact table: Pos  Id  Pattern  Actor  Object  AuxObj
print_step_table(Actions) :-
    format("  ~`-t~55|~n"),
    format("  Pos  Id       Pat       Actor            Object~n"),
    format("  ~`-t~55|~n"),
    forall(nth1(Pos, Actions, action(Id, Pat, Actor, _, Obj, _, _)),
           format("  ~w~t~5|  ~w~t~12|  ~w~t~22|  ~w~t~38|  ~w~n",
                  [Pos, Id, Pat, Actor, Obj])),
    format("  ~`-t~55|~n").

%! print_violation(+Viol:compound, +GT:list, +Norm:list) is det.
%  Prints one violation with positions, patterns, objects, and a causal diagnosis.
print_violation(viol(Id1,Id2,Pat1,Pat2,Obj1,Obj2,Actor1,Actor2,AuxObj1),
                GT, Norm) :-
    id_position(Id1, GT,   PG1), id_position(Id2, GT,   PG2),
    id_position(Id1, Norm, PN1), id_position(Id2, Norm, PN2),
    diagnose_violation(Pat1, Pat2, Obj1, Obj2, Actor1, Actor2, AuxObj1, Diagnosis),
    format("  GT(~w→~w) NORM(~w→~w): ~w(~w,~w) → ~w(~w,~w)~n",
           [PG1, PG2, PN1, PN2, Pat1, Id1, Obj1, Pat2, Id2, Obj2]),
    format("    Diagnosis: ~w~n~n", [Diagnosis]).

%! diagnose_violation(+Pat1,+Pat2,+Obj1,+Obj2,+Actor1,+Actor2,+Aux1,-Diagnosis) is det.
%  Produces a human-readable explanation of why this pair is wrong-direction.
diagnose_violation(Pat1, Pat2, Obj1, Obj2, Actor1, _Actor2, AuxObj1, Diagnosis) :-
    process_model:same_traceable_object(Obj1, Obj2),
    !,
    % Same object — should be caught by object-level edges
    ( process_model:delivery_pattern(Pat1),
      process_model:aux_object_actor(AuxObj1, Actor1) ->
        Diagnosis = 'SAME_ACTOR_DELIVERY: AuxActor edge exists but lost to conflict resolution'
    ; causal_link(Pat1, Pat2, _, _) ->
        format(atom(Diagnosis), 'CAUSAL_LINK: ~w→~w link exists but graph edge lost to conflict resolution', [Pat1, Pat2])
    ;
        format(atom(Diagnosis), 'SAME_OBJECT_NO_EDGE: no causal_link(~w,~w) and no signature edge', [Pat1, Pat2])
    ).
diagnose_violation(Pat1, Pat2, Obj1, Obj2, _Actor1, _Actor2, _AuxObj1, Diagnosis) :-
    % Different objects — cross-chain violation
    ( effective_object_sequence(Obj1, before, Obj2) ->
        format(atom(Diagnosis),
               'CROSS_CHAIN_CONSTRAINED: object_sequence(~w,before,~w) declared but edge lost to conflict resolution',
               [Obj1, Obj2])
    ; process_model:hasPart(Obj2, Obj1) ->
        format(atom(Diagnosis),
               'HASPAT_CONSTRAINED: hasPart(~w,~w) declared but compositional edge lost',
               [Obj2, Obj1])
    ; temporal_constraint(Pat1, Pat2, precedes, _) ->
        format(atom(Diagnosis),
               'TEMPORAL_CONSTRAINED: temporal_constraint(~w,~w,precedes) declared but objects differ',
               [Pat1, Pat2])
    ;
        format(atom(Diagnosis),
               'CROSS_CHAIN_UNCONSTRAINED: ~w(~w)→~w(~w) — no object_sequence, no hasPart, no causal path',
               [Pat1, Obj1, Pat2, Obj2])
    ).

causal_link(P1, P2, _, _) :- process_model:causal_link(P1, P2, _, _).
effective_object_sequence(A, before, B) :- process_model:effective_object_sequence(A, before, B).
temporal_constraint(P1, P2, T, B) :- time_ontology:temporal_constraint(P1, P2, T, B).

% ============================================================================
% UNCONSTRAINED PAIR ANALYSIS
% ============================================================================
%
% An "unconstrained pair" is a pair (A, B) where:
%   - A appears before B in the ground-truth order
%   - There is no directed path A → ... → B in the full causal graph
%     built on the ground-truth actions
%
% Such pairs have a 50% probability of being in the wrong relative order
% after any random shuffle, because no edge (direct or transitive) forces
% the topological sort to respect the GT ordering.
%
% Usage:
%   ?- list_unconstrained_pairs.           % all pairs, grouped by chain category
%   ?- list_unconstrained_pairs(compact).  % count summary only

%! unconstrained_pairs(+GT:list, -Pairs:list) is det.
%  Finds pairs where the resolved causal graph retains the WRONG direction —
%  i.e. GT has A before B but the resolved graph has edge B→A (or no edge A→B).
%  These are the pairs that will always produce ordering violations after shuffle.
unconstrained_pairs(GT, WrongPairs) :-
    process_model:build_causal_graph(GT, ResolvedGraph),
    maplist(arg(1), GT, GTIds),
    findall(pair(IdA, IdB, PatA, PatB, ObjA, ObjB),
        (   nth1(PosA, GT, action(IdA, PatA, _, _, ObjA, _, _)),
            nth1(PosB, GT, action(IdB, PatB, _, _, ObjB, _, _)),
            PosA < PosB,
            % backward edge exists in resolved graph: sort places B before A
            ( member(edge(IdB, IdA, _), ResolvedGraph)
            % OR no forward edge and no path (genuinely unconstrained)
            ; ( \+ member(edge(IdA, IdB, _), ResolvedGraph),
                \+ graph_reachable(IdA, IdB, ResolvedGraph, GTIds) )
            )
        ),
        WrongPairs).

%! graph_reachable(+From:atom, +To:atom, +Graph:list, +AllNodes:list) is semidet.
%  True when there is a directed path From → ... → To in Graph.
%  Uses iterative BFS to avoid deep recursion on large graphs.
graph_reachable(From, To, Graph, _AllNodes) :-
    bfs_reachable([From], To, Graph, [From]).

bfs_reachable(Frontier, To, Graph, _Visited) :-
    member(To, Frontier), !.
bfs_reachable(Frontier, To, Graph, Visited) :-
    findall(Next,
            (member(Node, Frontier),
             member(edge(Node, Next, _), Graph),
             \+ member(Next, Visited)),
            NextNodes0),
    sort(NextNodes0, NextNodes),
    NextNodes \= [],
    append(Visited, NextNodes, NewVisited),
    bfs_reachable(NextNodes, To, Graph, NewVisited).

%! list_unconstrained_pairs is det.  Prints full report.
list_unconstrained_pairs :- list_unconstrained_pairs(full).

%! list_unconstrained_pairs(+Mode:atom) is det.
%  Mode = full | compact
list_unconstrained_pairs(Mode) :-
    ground_truth(GT),
    length(GT, N),
    TotalPairs is N * (N - 1) // 2,
    unconstrained_pairs(GT, Pairs),
    length(Pairs, UnconstCount),
    ConstCount is TotalPairs - UnconstCount,
    format("~n~`=t~60|~n"),
    format(" UNCONSTRAINED PAIR ANALYSIS (GT = ~w steps)~n", [N]),
    format("~`=t~60|~n"),
    format("  Total ordered pairs   : ~w~n", [TotalPairs]),
    format("  Constrained (path exists): ~w  (~1f%)~n",
           [ConstCount, 100.0*ConstCount/TotalPairs]),
    format("  Unconstrained (no path)  : ~w  (~1f%)~n",
           [UnconstCount, 100.0*UnconstCount/TotalPairs]),
    format("~`-t~60|~n"),
    ( Mode = full ->
        % Group by pattern-pair type for actionable insight
        format("  Unconstrained pairs by (PatA, PatB):~n"),
        findall(PatA-PatB,
                member(pair(_, _, PatA, PatB, _, _), Pairs),
                RawPatPairs),
        msort(RawPatPairs, SortedPP),
        group_pairs_by_key(SortedPP, GroupedPP),
        forall(member(Pat-Members, GroupedPP),
               format("    ~w  x ~w~n", [length_of(Members), Pat])),
        nl,
        format("  Unconstrained pairs (IdA → IdB | ObjA → ObjB):~n"),
        forall(member(pair(IdA, IdB, PatA, PatB, ObjA, ObjB), Pairs),
               format("    ~w(~w) → ~w(~w)  |  ~w → ~w~n",
                      [PatA, IdA, PatB, IdB, ObjA, ObjB]))
    ;   true
    ),
    format("~`=t~60|~n").

length_of(List) :- length(List, _).  % placeholder used in format string

%! group_pairs_by_key(+SortedPairs:list, -Grouped:list) is det.
group_pairs_by_key([], []).
group_pairs_by_key([K-V|Rest], [K-[V|More]|Tail]) :-
    take_while_key(K, Rest, More, Remaining),
    group_pairs_by_key(Remaining, Tail).

take_while_key(_, [], [], []).
take_while_key(K, [K-V|Rest], [V|More], Remaining) :-
    !,
    take_while_key(K, Rest, More, Remaining).
take_while_key(_, Rest, [], Rest).

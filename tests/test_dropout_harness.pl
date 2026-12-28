% test_dropout_harness.pl
%
% Robustness Harness II — Action Dropout & Bridge Recovery (plan §4b).
%
% Companion to tests/test_shuffle_harness.pl. The shuffle harness stresses the
% *disorder* axis (valid steps, wrong order); this harness stresses the
% orthogonal *incompleteness* axis (correct order, missing steps): it randomly
% REMOVES actions from a ground-truth process and measures how well the engine's
% gap-detection + bridge-insertion machinery reconstructs them.
%
% Why this is a stronger signal than shuffle: removal is a *labeled* perturbation.
% The engine never sees which steps were dropped, but the harness knows exactly,
% so dropout yields true PRECISION / RECALL of the inserted bridges against the
% known-removed set (not just a Kendall-tau violation count).
%
% Distinct from tests/ablation_entropy.pl, which ablates the *ontology footprint*
% (how many authored facts), not input actions. This harness ablates input
% actions — hence "dropout", never "ablation".
%
% Usage (from SWI-Prolog top level):
%   ?- [tests/test_dropout_harness].
%   ?- run_dropout_report_for(sales, 3, 20).        % K=3, 20 seeded trials
%   ?- run_degradation_curve(engine_execution, 10). % sweep K=1..N, 10 trials each
%   ?- run_combined_report(engine_maintenance, 2, 20). % shuffle + dropout
%   ?- print_reconstructibility(engine_execution).  % recall ceiling
%
% Unit tests (plunit):
%   ?- run_tests(dropout_harness).

:- module(test_dropout_harness, [
    domain_ground_truth/2,
    apply_dropout/6,
    dropout_trial/4,
    strategy_dropout_trial/6,
    combined_trial/6,
    diff_dropout/4,
    correspondence_grade/3,
    reconstructible_actions/2,
    reconstructibility_ceiling/2,
    trial_metrics/2,
    run_dropout_report_for/3,
    run_dropout_report_for/4,
    run_degradation_curve/2,
    run_combined_report/3,
    print_reconstructibility/1,
    run_dropout_harness_tests/0
]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit),  [run_tests/1, begin_tests/1, end_tests/1]).
:- use_module(library(lists),
              [numlist/3, nth1/3, last/2, subtract/3, max_list/2, sum_list/2]).
:- use_module(library(random),  [random_permutation/2]).
:- use_module(sempl(process_model),
              [repair_process/2, lifecycle_stage/2, delivery_pattern/1,
               same_traceable_object/2]).
:- use_module(sempl(process_library_registry), [process_actions/2]).

% ============================================================================
% 1. GROUND TRUTH (domain-parametrized, like the Phase-2 shuffle report)
% ============================================================================

%! domain_ground_truth(+Domain:atom, -GT:list) is det.
%  Flattened action/7 list for any registered process-library domain
%  (sales, engine_execution, engine_maintenance, rna_transport, ...).
domain_ground_truth(Domain, GT) :-
    process_actions(Domain, GT), !.

action_id(action(Id, _, _, _, _, _, _), Id).

% ============================================================================
% 2. BRIDGE DETECTION (shared definition with the shuffle harness)
% ============================================================================

%! is_bridge_action(+Action) is semidet.
%  True for actions whose ID was synthesised by the repair engine.
is_bridge_action(action(Id, _, _, _, _, _, _)) :-
    atom_string(Id, S),
    (   sub_string(S, 0, _, _, "bridge_")
    ;   sub_string(S, 0, _, _, "create_")
    ;   sub_string(S, 0, _, _, "notify_")
    ;   sub_string(S, 0, _, _, "review_")
    ;   sub_string(S, 0, _, _, "request_")
    ;   sub_string(S, 0, _, _, "retry_")
    ), !.

% ============================================================================
% 3. REMOVAL STRATEGIES (increasing difficulty, plan §4b)
% ============================================================================
%
%  apply_dropout(+Strategy, +Seed, +GT, +K, -Kept, -Removed)
%    Kept   = GT with the removed actions deleted, IN GT ORDER (correct order,
%             missing steps — the pure incompleteness axis).
%    Removed= the action terms that were deleted (the labeled answer key).
%
%  Strategies:
%    uniform         — K random actions (baseline degradation curve)
%    sub_chain       — a whole contiguous object chain (cross-chain inference)
%    boundary        — start / goal / gate steps (most consequential)
%    bridge_eligible — only patterns the engine HAS bridge rules for
%    terminal        — only patterns the engine has NO bridge rules for

apply_dropout(Strategy, Seed, GT, K, Kept, Removed) :-
    set_random(seed(Seed)),
    removal_pool(Strategy, GT, Pool),
    select_random_k(Pool, K, Removed),
    maplist(action_id, Removed, RemovedIds),
    exclude([A]>>( action_id(A, Id), memberchk(Id, RemovedIds) ), GT, Kept).

%! removal_pool(+Strategy, +GT, -Pool) is det.
%  The candidate actions a strategy is allowed to remove.
removal_pool(uniform, GT, GT) :- !.
removal_pool(bridge_eligible, GT, Pool) :- !,
    include(bridge_eligible_action, GT, Pool).
removal_pool(terminal, GT, Pool) :- !,
    exclude(bridge_eligible_action, GT, Pool).
removal_pool(boundary, GT, Pool) :- !,
    boundary_actions(GT, Pool).
removal_pool(sub_chain, GT, Pool) :- !,
    sub_chain_actions(GT, Pool).
removal_pool(_, GT, GT).

%! bridge_eligible_action(+Action) is semidet.
%  The engine carries bridge rules for delivery patterns (send/receive/...) and
%  for creation-stage patterns; those are the dropouts it can in principle repair.
bridge_eligible_action(action(_, Pat, _, _, _, _, _)) :-
    ( delivery_pattern(Pat) -> true ; lifecycle_stage(Pat, creation) ).

%! boundary_actions(+GT, -Boundary) is det.
%  Start (first), goal (last), and workflow-gate source steps.
boundary_actions(GT, Boundary) :-
    GT = [First|_],
    last(GT, Last),
    gate_source_ids(GT, GateIds),
    findall(A,
            ( member(A, GT),
              action_id(A, Id),
              ( A == First ; A == Last ; memberchk(Id, GateIds) ) ),
            Boundary0),
    ( Boundary0 == [] -> Boundary = GT ; Boundary = Boundary0 ).

gate_source_ids(GT, GateIds) :-
    ( catch(process_model:build_workflow_gate_edges(GT, Edges), _, fail)
    -> findall(Src, member(edge(Src, _, _), Edges), GateIds0),
       sort(GateIds0, GateIds)
    ;  GateIds = []
    ).

%! sub_chain_actions(+GT, -Chain) is det.
%  All actions touching the most-recurring object (a whole object chain).
sub_chain_actions(GT, Chain) :-
    findall(Obj, member(action(_, _, _, _, Obj, _, _), GT), Objs0),
    msort(Objs0, Objs),
    most_frequent(Objs, Target),
    include([action(_, _, _, _, O, _, _)]>>same_traceable_object(O, Target),
            GT, Chain0),
    ( Chain0 == [] -> Chain = GT ; Chain = Chain0 ).

most_frequent(SortedList, Best) :-
    findall(Count-Elem,
            ( member(Elem, SortedList),
              include(==(Elem), SortedList, Same),
              length(Same, Count) ),
            Pairs0),
    sort(0, @>=, Pairs0, [Count-Best|_]),
    Count > 0.

%! select_random_k(+Pool, +K, -Selected) is det.
%  Up to K elements chosen at random (deterministic under the caller's seed).
select_random_k(Pool, K, Selected) :-
    length(Pool, N),
    ( K >= N
    -> Selected = Pool
    ;  random_permutation(Pool, Perm),
       length(Selected, K),
       append(Selected, _, Perm)
    ).

% ============================================================================
% 4. SINGLE TRIAL
% ============================================================================

%! dropout_trial(+GT, +K, +TrialNum, -Result) is det.
%  Uniform-removal trial (TrialNum doubles as the RNG seed for reproducibility).
dropout_trial(GT, K, TrialNum, Result) :-
    strategy_dropout_trial(GT, K, uniform, TrialNum, TrialNum, Result).

%! strategy_dropout_trial(+GT, +K, +Strategy, +Seed, +TrialNum, -Result) is det.
%
%  Result = trial_result(TrialNum, dropout(K, Strategy), Metrics, Diff)
%    Metrics = metrics(recall(R), precision(P),
%                      recovered(Rec), removed(Rem), bridges(B))
%    Diff    = diff_dropout(removed(RemovedIds), bridges(BridgeIds),
%                           grades(Grades), unfilled(UnfilledIds))
strategy_dropout_trial(GT, K, Strategy, Seed, TrialNum,
        trial_result(TrialNum, dropout(K, Strategy), Metrics, Diff)) :-
    apply_dropout(Strategy, Seed, GT, K, Kept, Removed),
    ( catch(repair_process(Kept, Repaired), Error,
            ( format("Trial ~w: repair_process/2 threw ~w~n", [TrialNum, Error]),
              fail ))
    -> diff_dropout(Removed, Repaired, GT, Diff),
       trial_metrics(Diff, Metrics)
    ;  Diff = diff_dropout(removed([]), bridges([]), grades([]), unfilled([])),
       Metrics = metrics(recall(0.0), precision(0.0),
                         recovered(0), removed(0), bridges(0))
    ).

%! combined_trial(+GT, +K, +Strategy, +Seed, +TrialNum, -Result) is det.
%  The realistic LLM-output stressor: drop K actions AND shuffle the survivors
%  (disordered *and* incomplete). Same Result shape as a dropout trial.
combined_trial(GT, K, Strategy, Seed, TrialNum,
        trial_result(TrialNum, combined(K, Strategy), Metrics, Diff)) :-
    apply_dropout(Strategy, Seed, GT, K, Kept, Removed),
    set_random(seed(Seed)),
    random_permutation(Kept, Shuffled),
    ( catch(repair_process(Shuffled, Repaired), Error,
            ( format("Trial ~w: repair_process/2 threw ~w~n", [TrialNum, Error]),
              fail ))
    -> diff_dropout(Removed, Repaired, GT, Diff),
       trial_metrics(Diff, Metrics)
    ;  Diff = diff_dropout(removed([]), bridges([]), grades([]), unfilled([])),
       Metrics = metrics(recall(0.0), precision(0.0),
                         recovered(0), removed(0), bridges(0))
    ).

% ============================================================================
% 5. DIFF: grade inserted bridges against the known-removed set
% ============================================================================

%! diff_dropout(+Removed, +Repaired, +GT, -Diff) is det.
%
%  Partitions Repaired into engine-inserted bridges vs surviving originals, then
%  grades each removed action by the best corresponding bridge.
diff_dropout(Removed, Repaired, _GT,
        diff_dropout(removed(RemovedIds), bridges(BridgeIds),
                     grades(Grades), unfilled(UnfilledIds))) :-
    include(is_bridge_action, Repaired, Bridges),
    maplist(action_id, Removed, RemovedIds),
    maplist(action_id, Bridges, BridgeIds),
    findall(grade(Id, G),
            ( member(R, Removed),
              action_id(R, Id),
              correspondence_grade(R, Bridges, G) ),
            Grades),
    findall(Id,
            member(grade(Id, none), Grades),
            UnfilledIds).

%! correspondence_grade(+RemovedAction, +Bridges, -Grade) is det.
%
%  Grade (best over all bridges), exploiting the action role structure:
%    exact          — a bridge on the same Object with the same surface Pattern
%    lifecycle_match— same Object, same lifecycle stage, different surface pattern
%    object_only    — bridge touches the right Object but a different stage
%    none           — no bridge touches the object (gap left unfilled)
correspondence_grade(action(_, RPat, _, _, RObj, _, _), Bridges, Grade) :-
    findall(G,
            ( member(action(_, BPat, _, _, BObj, _, _), Bridges),
              bridge_grade(RPat, RObj, BPat, BObj, G) ),
            Gs),
    best_grade(Gs, Grade).

bridge_grade(RPat, RObj, BPat, BObj, Grade) :-
    same_traceable_object(RObj, BObj),
    ( RPat == BPat                       -> Grade = exact
    ; same_lifecycle_stage(RPat, BPat)   -> Grade = lifecycle_match
    ;                                       Grade = object_only
    ).

same_lifecycle_stage(P1, P2) :-
    pattern_stage(P1, S),
    pattern_stage(P2, S).

%! pattern_stage(+Pattern, -Stage) is det.  Total over patterns.
pattern_stage(P, S) :- lifecycle_stage(P, S), !.
pattern_stage(P, delivery) :- delivery_pattern(P), !.
pattern_stage(_, transformation).

best_grade(Gs, Best) :-
    findall(R-G, ( member(G, Gs), grade_rank(G, R) ), Ranked),
    ( Ranked == []
    -> Best = none
    ;  sort(0, @>=, Ranked, [_-Best|_])
    ).

grade_rank(exact,           3).
grade_rank(lifecycle_match, 2).
grade_rank(object_only,     1).
grade_rank(none,            0).

% ============================================================================
% 6. METRICS
% ============================================================================

%! trial_metrics(+Diff, -Metrics) is det.
%
%  recall    = removed actions with an exact/lifecycle_match bridge ÷ removed
%  precision = corresponding bridges ÷ all inserted bridges
%              (a bridge corresponds if it grades >= object_only for some removed
%               action; precision = 1.0 when no bridges were inserted)
trial_metrics(
        diff_dropout(removed(RemovedIds), bridges(BridgeIds), grades(Grades), _),
        metrics(recall(Recall), precision(Precision),
                recovered(Recovered), removed(Rem), bridges(B))) :-
    length(RemovedIds, Rem),
    length(BridgeIds, B),
    include(recovered_grade, Grades, RecoveredGrades),
    length(RecoveredGrades, Recovered),
    ( Rem =:= 0 -> Recall = 1.0 ; Recall is Recovered / Rem ),
    corresponding_bridge_count(Grades, B, Corresponding),
    ( B =:= 0 -> Precision = 1.0 ; Precision is Corresponding / B ).

recovered_grade(grade(_, exact)).
recovered_grade(grade(_, lifecycle_match)).

%! corresponding_bridge_count(+Grades, +TotalBridges, -Corresponding) is det.
%  Number of inserted bridges that correspond to a removed action. Capped at the
%  count of non-none grades (one corresponding bridge per matched removal) and at
%  the total bridges actually inserted.
corresponding_bridge_count(Grades, TotalBridges, Corresponding) :-
    include([grade(_, G)]>>(G \== none), Grades, Matched),
    length(Matched, M),
    Corresponding is min(M, TotalBridges).

% ============================================================================
% 7. RECONSTRUCTIBILITY FRONTIER (the recall ceiling)
% ============================================================================
%
%  A removed action is only recoverable if it leaves a RESIDUAL TRACE in the
%  surviving context: its object is still referenced by another action, or it
%  participates in a declared precedence constraint with a surviving neighbour.
%  An action whose object appears nowhere else is information-theoretically
%  unrecoverable — removing it leaves no demand for the engine to detect.
%  Measuring achieved recall against this ceiling separates *engine weakness*
%  from *impossibility*.

%! reconstructible_actions(+GT, -Classified) is det.
%  Classified = list of recon(Id, Bool, Reason).
reconstructible_actions(GT, Classified) :-
    findall(recon(Id, Bool, Reason),
            ( member(A, GT),
              action_id(A, Id),
              A = action(_, _, _, _, Obj, _, _),
              ( residual_trace(Id, Obj, GT)        -> Bool = true,  Reason = object_recurs
              ; declared_precedence_neighbor(Id, GT) -> Bool = true, Reason = declared_precedence
              ;                                       Bool = false, Reason = no_residual_trace )
            ),
            Classified).

residual_trace(Id, Obj, GT) :-
    member(action(OtherId, _, _, _, OObj, _, _), GT),
    OtherId \== Id,
    same_traceable_object(Obj, OObj), !.

declared_precedence_neighbor(Id, GT) :-
    maplist(action_id, GT, Ids),
    ( catch(process_model:process_step_precedes(_, Id, B, _), _, fail),
      memberchk(B, Ids)
    ; catch(process_model:process_step_precedes(_, A, Id, _), _, fail),
      memberchk(A, Ids)
    ), !.

%! reconstructibility_ceiling(+GT, -Ceiling) is det.
%  Fraction of GT actions that leave a residual trace (the recall upper bound).
reconstructibility_ceiling(GT, Ceiling) :-
    reconstructible_actions(GT, Classified),
    length(Classified, N),
    include([recon(_, true, _)]>>true, Classified, Recon),
    length(Recon, R),
    ( N =:= 0 -> Ceiling = 1.0 ; Ceiling is R / N ).

% ============================================================================
% 8. REPORTS
% ============================================================================

%! run_dropout_report_for(+Domain, +K, +N) is det.  Uniform strategy.
run_dropout_report_for(Domain, K, N) :-
    run_dropout_report_for(Domain, K, uniform, N).

%! run_dropout_report_for(+Domain, +K, +Strategy, +N) is det.
%  N seeded trials removing K actions by Strategy; prints per-trial lines and an
%  aggregate (mean recall / precision) plus the reconstructibility ceiling.
run_dropout_report_for(Domain, K, Strategy, N) :-
    domain_ground_truth(Domain, GT),
    length(GT, GTLen),
    reconstructibility_ceiling(GT, Ceiling),
    numlist(1, N, Seeds),
    format("~n~`=t~64|~n"),
    format(" DROPOUT HARNESS — ~w  (~w steps)  K=~w  strategy=~w  ~w trials~n",
           [Domain, GTLen, K, Strategy, N]),
    format("~`=t~64|~n~n"),
    maplist(run_and_print_dropout(GT, K, Strategy), Seeds, Results),
    nl,
    print_dropout_aggregate(Results, N, Ceiling).

run_and_print_dropout(GT, K, Strategy, Seed, Result) :-
    strategy_dropout_trial(GT, K, Strategy, Seed, Seed, Result),
    print_dropout_line(Result).

print_dropout_line(trial_result(N, _, Metrics, _)) :-
    Metrics = metrics(recall(R), precision(P),
                      recovered(Rec), removed(Rem), bridges(B)),
    format("  Trial ~`0t~2|~w: recall=~3f precision=~3f  (recovered ~w/~w, bridges ~w)~n",
           [N, R, P, Rec, Rem, B]).

print_dropout_aggregate(Results, N, Ceiling) :-
    format("~`-t~64|~n"),
    format(" AGGREGATE (~w trials)~n", [N]),
    format("~`-t~64|~n"),
    findall(R, member(trial_result(_, _, metrics(recall(R), _, _, _, _), _), Results), Rs),
    findall(P, member(trial_result(_, _, metrics(_, precision(P), _, _, _), _), Results), Ps),
    mean(Rs, MeanR),
    mean(Ps, MeanP),
    format("  Mean bridge recall    : ~3f~n", [MeanR]),
    format("  Mean bridge precision : ~3f~n", [MeanP]),
    format("  Reconstructibility ceiling (recall upper bound) : ~3f~n", [Ceiling]),
    ( Ceiling > 0 -> Frac is MeanR / Ceiling ; Frac = 1.0 ),
    format("  Achieved / ceiling    : ~3f  (1.0 = engine saturates the recoverable set)~n",
           [Frac]),
    format("~`-t~64|~n").

mean([], 0.0).
mean(List, Mean) :- List \= [], sum_list(List, Sum), length(List, N), Mean is Sum / N.

%! run_degradation_curve(+Domain, +N) is det.
%  Sweep K = 1..GTLen-1, N seeded uniform trials each; prints the
%  recovery-quality-vs-fraction-removed curve (the "knee" = robustness ceiling).
run_degradation_curve(Domain, N) :-
    domain_ground_truth(Domain, GT),
    length(GT, GTLen),
    reconstructibility_ceiling(GT, Ceiling),
    MaxK is GTLen - 1,
    numlist(1, MaxK, Ks),
    format("~n~`=t~64|~n"),
    format(" DEGRADATION CURVE — ~w  (~w steps, ~w trials/K)~n", [Domain, GTLen, N]),
    format(" Reconstructibility ceiling = ~3f~n", [Ceiling]),
    format("~`=t~64|~n"),
    format("    K   frac    mean-recall  mean-precision~n"),
    format("  ~`-t~40|~n"),
    numlist(1, N, Seeds),
    forall(member(K, Ks),
           ( findall(Result,
                     ( member(Seed, Seeds),
                       strategy_dropout_trial(GT, K, uniform, Seed, Seed, Result) ),
                     Results),
             findall(R, member(trial_result(_, _, metrics(recall(R), _, _, _, _), _), Results), Rs),
             findall(P, member(trial_result(_, _, metrics(_, precision(P), _, _, _), _), Results), Ps),
             mean(Rs, MeanR), mean(Ps, MeanP),
             Frac is K / GTLen,
             format("  ~t~w~5|   ~3f    ~3f        ~3f~n", [K, Frac, MeanR, MeanP]) )),
    format("  ~`-t~40|~n").

%! run_combined_report(+Domain, +K, +N) is det.
%  Combined shuffle + dropout stressor (disordered AND incomplete).
run_combined_report(Domain, K, N) :-
    domain_ground_truth(Domain, GT),
    length(GT, GTLen),
    reconstructibility_ceiling(GT, Ceiling),
    numlist(1, N, Seeds),
    format("~n~`=t~64|~n"),
    format(" COMBINED SHUFFLE+DROPOUT — ~w  (~w steps)  K=~w  ~w trials~n",
           [Domain, GTLen, K, N]),
    format("~`=t~64|~n~n"),
    maplist(run_and_print_combined(GT, K), Seeds, Results),
    nl,
    print_dropout_aggregate(Results, N, Ceiling).

run_and_print_combined(GT, K, Seed, Result) :-
    combined_trial(GT, K, uniform, Seed, Seed, Result),
    print_dropout_line(Result).

%! print_reconstructibility(+Domain) is det.
%  Per-action reconstructibility classification + the ceiling.
print_reconstructibility(Domain) :-
    domain_ground_truth(Domain, GT),
    reconstructible_actions(GT, Classified),
    reconstructibility_ceiling(GT, Ceiling),
    format("~n~`=t~64|~n"),
    format(" RECONSTRUCTIBILITY — ~w~n", [Domain]),
    format("~`=t~64|~n"),
    forall(member(recon(Id, Bool, Reason), Classified),
           format("  ~w~t~12|  ~w~t~8+  ~w~n", [Id, Bool, Reason])),
    format("  ~`-t~40|~n"),
    format("  Ceiling (recall upper bound) : ~3f~n", [Ceiling]),
    format("~`=t~64|~n").

% ============================================================================
% 9. PLUNIT REGRESSION TESTS
% ============================================================================

:- begin_tests(dropout_harness).

% Sanity: a registered domain loads as a non-empty action list.
test(ground_truth_loads) :-
    domain_ground_truth(sales, GT),
    GT \= [],
    is_list(GT).

% Removing K actions leaves exactly N-K originals in Kept, in GT order.
test(dropout_removes_exactly_k) :-
    domain_ground_truth(sales, GT),
    length(GT, N),
    apply_dropout(uniform, 1, GT, 3, Kept, Removed),
    length(Removed, 3),
    KeptLen is N - 3,
    length(Kept, KeptLen).

% Kept preserves ground-truth order (subsequence of GT).
test(kept_is_subsequence_of_gt) :-
    domain_ground_truth(engine_execution, GT),
    apply_dropout(uniform, 2, GT, 4, Kept, _),
    maplist(action_id, GT, GTIds),
    maplist(action_id, Kept, KeptIds),
    is_subsequence(KeptIds, GTIds).

% A trial returns a well-formed result term.
test(trial_returns_result_term) :-
    domain_ground_truth(sales, GT),
    dropout_trial(GT, 2, 1, Result),
    Result = trial_result(1, dropout(2, uniform), metrics(_,_,_,_,_), diff_dropout(_,_,_,_)).

% Recall and precision are always in [0,1].
test(metrics_in_unit_interval) :-
    domain_ground_truth(sales, GT),
    dropout_trial(GT, 3, 7, trial_result(_, _, Metrics, _)),
    Metrics = metrics(recall(R), precision(P), _, _, _),
    R >= 0.0, R =< 1.0,
    P >= 0.0, P =< 1.0.

% Grading: a bridge on the same object with the same pattern grades `exact`.
test(grade_exact_same_pattern_same_object) :-
    Removed = action(x1, send, a, t, parcel, aux, 'parcel:sent'),
    Bridges = [action(bridge_0, send, a, t, parcel, aux, 'parcel:sent')],
    correspondence_grade(Removed, Bridges, exact).

% Grading: same object, same lifecycle stage, different surface pattern.
test(grade_lifecycle_match) :-
    Removed  = action(x1, generate, a, t, report, aux, 'report:made'),
    Bridges  = [action(create_0, create, a, t, report, aux, 'report:made')],
    correspondence_grade(Removed, Bridges, lifecycle_match).

% Grading: no bridge touches the object → `none`.
test(grade_none_when_no_bridge) :-
    Removed = action(x1, send, a, t, parcel, aux, 'parcel:sent'),
    correspondence_grade(Removed, [], none).

% Reconstructibility: classification covers every GT action with a reason.
test(reconstructibility_covers_all_actions) :-
    domain_ground_truth(engine_execution, GT),
    reconstructible_actions(GT, Classified),
    length(GT, N),
    length(Classified, N),
    forall(member(recon(_, Bool, _), Classified), memberchk(Bool, [true, false])).

% Reconstructibility ceiling is a probability.
test(reconstructibility_ceiling_is_probability) :-
    domain_ground_truth(sales, GT),
    reconstructibility_ceiling(GT, C),
    C >= 0.0, C =< 1.0.

% Combined trial (shuffle + dropout) returns a well-formed result.
test(combined_trial_returns_result) :-
    domain_ground_truth(engine_execution, GT),
    combined_trial(GT, 2, uniform, 5, 5, Result),
    Result = trial_result(5, combined(2, uniform), metrics(_,_,_,_,_), _).

% Removing zero actions: recall is the empty-set convention (1.0), no unfilled.
test(zero_dropout_is_trivially_perfect) :-
    domain_ground_truth(sales, GT),
    dropout_trial(GT, 0, 1, trial_result(_, _, metrics(recall(R), _, _, _, _), Diff)),
    R =:= 1.0,
    Diff = diff_dropout(_, _, _, unfilled([])).

:- end_tests(dropout_harness).

run_dropout_harness_tests :-
    run_tests(dropout_harness).

% ----------------------------------------------------------------------------
% small list helpers
% ----------------------------------------------------------------------------

is_subsequence([], _).
is_subsequence([X|Xs], [X|Ys]) :- !, is_subsequence(Xs, Ys).
is_subsequence([X|Xs], [_|Ys]) :- is_subsequence([X|Xs], Ys).

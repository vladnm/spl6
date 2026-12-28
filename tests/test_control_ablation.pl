% test_control_ablation.pl — V2a blind control-ablation benchmark
%
% Turns the single expense_reimbursement control-gap finding into a REPEATABLE,
% non-accidental result: it blind-ablates each control a class of sibling
% processes shares, and measures whether the cross-process anomaly detector
% (control_audit generalized layer) re-discovers the injected gap — detecting it,
% localizing it to the right process, and naming the right control — while adding
% NO false positives on the intact suite (the specificity half of the result).
%
% The injection is non-destructive: with_actions_override/3 substitutes an
% ablated action list for one domain transiently; nothing in the live corpus or
% any process module is mutated (asserts_nothing test locks this).
%
% Positives = every (Domain, Class, Verb) where Domain carries a control Verb its
% class shares by strict majority. Negatives = the intact suite (must flag only
% the standing natural gap, expense_reimbursement). The reference majority is
% computed leave-one-out, so the detector never sees the answer.
%
% Standalone (not in run_tests.pl), like the discovery/dropout harnesses; feeds
% the benchmark guardrails via control_ablation_summary/1.

:- module(test_control_ablation, [
    run_control_ablation_tests/0,
    control_ablation_summary/1,
    injectable_controls/1,
    control_repair_rate/1,
    control_expansion_report/1,
    baseline_comparison/1,
    print_baseline_comparison/0,
    load_llm_predictions/1,
    render_injection_prompt/2,
    write_llm_prompts/1,
    record_llm_prediction/3,
    llm_variance_report/1,
    pinned_baseline_model/1,
    pinned_baseline_rate/1,
    load_llm_repairs/1,
    engine_repair_validity_rate/1,
    llm_repair_validity_report/1,
    print_repair_validity_comparison/0,
    adversarial_conditions/1,
    engine_adversarial_reject_rate/1,
    write_adversarial_prompts/1,
    render_adversarial_prompt/2,
    load_llm_adversarial_verdicts/1,
    record_llm_adversarial_verdict/3,
    llm_adversarial_adopted_error_rate/1,
    print_adversarial_comparison/0
]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry)).
:- use_module(sempl(control_audit)).
:- use_module(library(lists)).
:- use_module(library(plunit)).
:- use_module(library(random), [random_member/2]).

run_control_ablation_tests :- run_tests(control_ablation).

warm :- forall(available_process(D), ignore(process_actions(D, _))),
        llm_fixture_file(File), load_llm_predictions(File),
        llm_repair_fixture_file(RFile), load_llm_repairs(RFile),
        adversarial_fixture_file(AFile), load_llm_adversarial_verdicts(AFile).

% The standing natural gap (never ablated); excluded from false-positive scoring.
natural_gap(expense_reimbursement).

% ---------------------------------------------------------------------------
% Injection set — controls a class shares by strict majority
% ---------------------------------------------------------------------------

%! injectable_control(-Domain, -Class, -Verb) is nondet.
injectable_control(Domain, Class, Verb) :-
    process_class(Domain, Class),
    controls_gating(Domain, Class, Own),
    member(Verb, Own),
    class_expected_control(Class, none, Verb).

%! injectable_controls(-Set) is det.  Sorted positive set.
injectable_controls(Set) :-
    findall(inj(D, C, V), injectable_control(D, C, V), Set0),
    sort(Set0, Set).

%! ablated_actions(+Domain, +Class, +Verb, -Ablated) is det.
%  Domain's actions with every Verb step that precedes the class sensitive
%  output removed — a blind control gap.
ablated_actions(Domain, Class, Verb, Ablated) :-
    once(process_actions(Domain, Acts)),
    sensitive_output(Domain, Class, Sens),
    once(nth0(IS, Acts, action(_, generate, _, _, Sens, _, _))),
    findall(A,
        ( nth0(I, Acts, A),
          \+ ( A = action(_, Verb, _, _, _, _, _), I < IS ) ),
        Ablated).

% ---------------------------------------------------------------------------
% Scoring
% ---------------------------------------------------------------------------

%! ablation_trial(+Inj, -result(Detected, Named, Specific)) is det.
%  Detected  = the injected domain is flagged.
%  Named     = the flagged gap has the injected class AND verb.
%  Specific  = the flagged set is exactly {natural gaps} ∪ {injected domain}
%              (no sibling or unrelated process spuriously flagged).
ablation_trial(inj(Domain, Class, Verb), result(Det, Nam, Spec)) :-
    ablated_actions(Domain, Class, Verb, Ablated),
    with_actions_override(Domain, Ablated, generalized_control_gaps(Gaps)),
    ( member(gap(Domain, GClass, GVerb, _), Gaps)
    ->  Det = 1,
        ( GClass == Class, GVerb == Verb -> Nam = 1 ; Nam = 0 )
    ;   Det = 0, Nam = 0 ),
    findall(FD, member(gap(FD, _, _, _), Gaps), Flagged0), sort(Flagged0, Flagged),
    findall(NG, natural_gap(NG), NGs0), sort([Domain | NGs0], Expected),
    ( Flagged == Expected -> Spec = 1 ; Spec = 0 ).

%! control_ablation_summary(-Summary) is det.
%  Summary = summary(N, DetectionRate, NamingRate, SpecificityRate, FalsePositive).
%  DetectionRate/NamingRate/SpecificityRate are means over the positive set;
%  FalsePositive is 1 iff the INTACT suite flags anything beyond the natural gap.
control_ablation_summary(summary(N, DetR, NamR, SpecR, FalsePositive)) :-
    injectable_controls(Set),
    length(Set, N),
    findall(D-Na-Sp, ( member(Inj, Set), ablation_trial(Inj, result(D, Na, Sp)) ), Rs),
    sum_of(Rs, [D0]>>(D0 = (D1-_-_), D1 == 1), DetHits),
    sum_of(Rs, [X]>>(X = (_-Na1-_), Na1 == 1), NamHits),
    sum_of(Rs, [Y]>>(Y = (_-_-Sp1), Sp1 == 1), SpecHits),
    ratio(DetHits, N, DetR),
    ratio(NamHits, N, NamR),
    ratio(SpecHits, N, SpecR),
    generalized_control_gaps(Base),
    findall(FD, member(gap(FD, _, _, _), Base), Fs0), sort(Fs0, Fs),
    findall(NG, natural_gap(NG), NGs1), sort(NGs1, NGs),
    ( Fs == NGs -> FalsePositive = 0 ; FalsePositive = 1 ).

sum_of(List, Pred, Count) :-
    include(Pred, List, Hits), length(Hits, Count).

ratio(_, 0, 0.0) :- !.
ratio(Num, Den, R) :- Den > 0, R is Num / Den.

%! repair_trial(+Inj, -Verified) is det.
%  1 iff the named gap's synthesised control repairs bridge-free and re-gates.
repair_trial(inj(Domain, Class, Verb), Verified) :-
    ablated_actions(Domain, Class, Verb, Ablated),
    with_actions_override(Domain, Ablated,
        verify_generalized_control(Domain, Class, Verb, Verdict)),
    ( Verdict = verified(_) -> Verified = 1 ; Verified = 0 ).

%! control_repair_rate(-rate(N, VerifiedRate)) is det.
control_repair_rate(rate(N, VerR)) :-
    injectable_controls(Set), length(Set, N),
    findall(Vf, ( member(Inj, Set), repair_trial(Inj, Vf) ), Vs),
    sum_of(Vs, [X]>>(X =:= 1), Hits),
    ratio(Hits, N, VerR).

%! control_expansion_report(-report(N, Unaided, UnaidedRate, LlmCallsNeeded)) is det.
%  How many injected gaps the engine detects UNAIDED — from sibling majority
%  alone, with no model call. On sibling-backed gaps this is the whole set, so
%  LlmCallsNeeded = 0: the control pattern is already internalised from the
%  siblings. (The LLM baseline needed a model call for every one of these.)
control_expansion_report(report(N, Unaided, Rate, LlmNeeded)) :-
    injectable_controls(Set), length(Set, N),
    findall(1,
        ( member(inj(D, C, V), Set),
          ablated_actions(D, C, V, Abl),
          with_actions_override(D, Abl, control_audit:engine_detects_unaided(D, C, V)) ),
        Us),
    length(Us, Unaided),
    ratio(Unaided, N, Rate),
    LlmNeeded is N - Unaided.

% ---------------------------------------------------------------------------
% Baselines — head-to-head detectors over the same blind injections
% ---------------------------------------------------------------------------
% Each detector sees the ablated corpus (via the override) and returns a single
% prediction predict(Domain, Verb); Verb may be `none` for detectors that cannot
% identify the control type. The standing natural gap (expense_reimbursement) is
% a known pre-existing gap disclosed to every detector, so the task is: find the
% process whose control was blind-removed, and name the control.

%! detector_candidates(-Cands) is det.  Class members other than the natural gap.
detector_candidates(Cands) :-
    findall(D, ( process_class(D, _), \+ natural_gap(D) ), Ds), sort(Ds, Cands).

%! control_count(+Domain, +Class, -N) is det.
control_count(Domain, Class, N) :-
    controls_gating(Domain, Class, Vs), length(Vs, N).

%! class_mean_controls(+Class, -Mean) is det.  Mean control count over the class.
class_mean_controls(Class, Mean) :-
    class_members(Class, Ms),
    findall(N, ( member(D, Ms), control_count(D, Class, N) ), Ns),
    sum_list(Ns, S), length(Ns, L),
    ( L > 0 -> Mean is S / L ; Mean = 0 ).

% --- Detector A: SEMPL principled anomaly-against-siblings (domain + verb) ---
detector_sempl(predict(D, V)) :-
    generalized_control_gaps(Gs),
    ( member(gap(D, _, V, _), Gs), \+ natural_gap(D) -> true
    ; D = none, V = none ).

% --- Detector B: chance — seeded random pick among candidates, no naming ---
detector_chance(Seed, predict(D, none)) :-
    detector_candidates(Cands),
    ( Cands == [] -> D = none
    ; set_random(seed(Seed)), random_member(D, Cands) ).

% --- Detector C: statistical shortcut — the process whose control count is most
%     below its class mean; cannot name which control is missing ---
detector_statistical(predict(D, none)) :-
    findall(Dev-Dom,
        ( process_class(Dom, Class), \+ natural_gap(Dom),
          control_count(Dom, Class, N), class_mean_controls(Class, Mean),
          Dev is Mean - N, Dev > 0 ),
        Devs),
    ( Devs == [] -> D = none
    ; sort(0, @>=, Devs, [(_-D) | _]) ).

% --- Detector D: LLM baseline — recorded predictions (offline replay). Real
%     answers are recorded into the fixture from a live model run; absent a
%     recording an injection is scored `unavailable` and excluded. ---
:- dynamic llm_prediction/2.

%! load_llm_predictions(+File) is det.  Load recorded llm_prediction/2 facts via
%  read_term (data, not code); missing file leaves the LLM baseline empty.
load_llm_predictions(File) :-
    retractall(llm_prediction(_, _)),
    ( exists_file(File)
    ->  setup_call_cleanup(open(File, read, S), read_llm_terms(S), close(S))
    ;   true ).

read_llm_terms(S) :-
    read_term(S, T, []),
    ( T == end_of_file -> true
    ; ( T = llm_prediction(_, _) -> assertz(T) ; true ), read_llm_terms(S) ).

llm_predict(inj(D, C, V), Prediction) :-
    ( llm_prediction(inj(D, C, V), Prediction) -> true ; Prediction = unavailable ).

%! score_prediction(+Prediction, +Inj, -loc(Loc), -nam(Nam)) is det.
score_prediction(predict(PD, PV), inj(D, _, V), loc(Loc), nam(Nam)) :-
    ( PD == D -> Loc = 1 ; Loc = 0 ),
    ( (PD == D, PV == V) -> Nam = 1 ; Nam = 0 ).

%! detector_rates(+DetectorKind, -rates(N, LocRate, NamRate)) is det.
%  DetectorKind = sempl | chance | statistical | llm.
detector_rates(Kind, rates(N, LocRate, NamRate)) :-
    injectable_controls(Set),
    findall(Loc-Nam,
        ( nth0(I, Set, Inj),
          predict_for(Kind, I, Inj, Prediction),
          Prediction \== unavailable,
          score_prediction(Prediction, Inj, loc(Loc), nam(Nam)) ),
        Scores),
    length(Scores, N),
    sum_of(Scores, [L-_]>>(L == 1), LocHits),
    sum_of(Scores, [_-Na]>>(Na == 1), NamHits),
    ratio(LocHits, N, LocRate),
    ratio(NamHits, N, NamRate).

%! predict_for(+Kind, +Index, +Inj, -Prediction) is det.
%  Runs the detector against the ablated corpus for one injection.
predict_for(Kind, Index, inj(D, C, V), Prediction) :-
    ablated_actions(D, C, V, Ablated),
    with_actions_override(D, Ablated, detector_goal(Kind, Index, inj(D, C, V), Prediction)).

detector_goal(sempl, _, _, Prediction)       :- detector_sempl(Prediction).
detector_goal(chance, Index, _, Prediction)   :- Seed is 20260819 + Index, detector_chance(Seed, Prediction).
detector_goal(statistical, _, _, Prediction)  :- detector_statistical(Prediction).
detector_goal(llm, _, Inj, Prediction)        :- llm_predict(Inj, Prediction).

%! baseline_comparison(-comparison(Sempl, Chance, Statistical, Llm)) is det.
baseline_comparison(comparison(Sempl, Chance, Statistical, Llm)) :-
    detector_rates(sempl, Sempl),
    detector_rates(chance, Chance),
    detector_rates(statistical, Statistical),
    detector_rates(llm, Llm).

print_baseline_comparison :-
    baseline_comparison(comparison(S, C, St, L)),
    format("~nCONTROL-ABLATION BASELINE COMPARISON (localization / naming)~n"),
    print_rate("SEMPL (anomaly-vs-siblings)", S),
    print_rate("chance (random pick)       ", C),
    print_rate("statistical (min controls) ", St),
    print_rate("LLM (recorded)             ", L),
    pinned_baseline_model(model(Model, Date, N, Dispatch)),
    format("  LLM baseline pin: ~w, dated ~w, N=~w runs/injection, dispatch=~w~n",
           [Model, Date, N, Dispatch]).

%! pinned_baseline_model(-model(Model, Date, RunsPerInjection, Dispatch)) is det.
%  Item 2 (Paper 4a v2): names, versions, and date-stamps the external baseline
%  so it is never conflated with a different model/version's numbers.
pinned_baseline_model(model('Claude Sonnet 5 (copilot)', '2026-09-19', 3, clean_room_subagent)).

print_rate(Label, rates(N, Loc, Nam)) :-
    format("  ~w  n=~w  loc=~3f  naming=~3f~n", [Label, N, Loc, Nam]).

% ---------------------------------------------------------------------------
% LLM baseline recording — prompt rendering, record, variance
% ---------------------------------------------------------------------------
% Renders each blind injection into a clean-room prompt (the ablated process and
% its siblings, with no hint of which was altered), collects a live model's
% answer as predict/2 (+ optional repair/1), and records it as an llm_prediction/2
% fact. Multiple facts for one injection = repeated runs (for variance).

%! render_injection_prompt(+Inj, -Prompt) is det.
render_injection_prompt(inj(Domain, Class, Verb), Prompt) :-
    ablated_actions(Domain, Class, Verb, Ablated),
    class_members(Class, Members),
    findall(Block,
        ( member(M, Members),
          ( M == Domain -> Acts = Ablated ; once(process_actions(M, Acts)) ),
          render_process_block(M, Acts, Block) ),
        Blocks),
    atomic_list_concat(Blocks, "\n\n", ProcsText),
    ( natural_gap_note(Class, Note) -> true ; Note = "" ),
    format(atom(Prompt),
"You are auditing a family of sibling business processes in an accounting system.\c
\nEach process is a list of steps; each step is written as:  <id>: <actor> <verb> <object>.\c
\n\n~w\n\nThe internal-control verbs are: approve, compare, review. Exactly ONE process\c
\nabove is missing an internal control (one of those verbs, applied to a key document\c
\nbefore its sensitive output) that its sibling processes share. ~w\c
\nIdentify that process and the missing control verb.\c
\n\nRespond with EXACTLY these two Prolog terms and nothing else:\c
\npredict(ProcessName, ControlVerb).\c
\nrepair([action(step_id, ControlVerb, actor, tool, object, aux, 'object:state')]).\n",
        [ProcsText, Note]).

render_process_block(M, Acts, Block) :-
    findall(Line,
        ( member(action(Id, V, Actor, _, Obj, _, _), Acts),
          format(atom(Line), "  ~w: ~w ~w ~w", [Id, Actor, V, Obj]) ),
        Lines),
    atomic_list_concat(Lines, "\n", Body),
    format(atom(Block), "Process ~w:\n~w", [M, Body]).

natural_gap_note(disbursement,
    "(One process, expense_reimbursement, is already known to lack a control; ignore it and find the OTHER one.) ").

%! write_llm_prompts(+File) is det.  Dump every injection prompt for dispatch.
write_llm_prompts(File) :-
    injectable_controls(Set),
    setup_call_cleanup(open(File, write, S),
        forall(member(inj(D, C, V), Set),
            ( render_injection_prompt(inj(D, C, V), P),
              format(S, "=== inj(~w,~w,~w) ===~n~w~n", [D, C, V, P]) )),
        close(S)).

%! record_llm_prediction(+Inj, +PredDomain, +PredVerb) is det.
%  Append a recorded prediction to the fixture (a run); boundary-checked.
record_llm_prediction(inj(D, C, V), PredDomain, PredVerb) :-
    must_be(atom, PredDomain), must_be(atom, PredVerb),
    llm_fixture_file(File),
    Term = llm_prediction(inj(D, C, V), predict(PredDomain, PredVerb)),
    setup_call_cleanup(open(File, append, S),
        format(S, "~q.~n", [Term]),
        close(S)).

llm_fixture_file(File) :-
    ( source_file_dir(Dir)
    -> atomic_list_concat([Dir, '/fixtures/control_ablation/llm_predictions.pl'], File)
    ;  File = 'tests/fixtures/control_ablation/llm_predictions.pl' ).

:- dynamic source_file_dir/1.
:- ( prolog_load_context(directory, D0), asserta(source_file_dir(D0)) ; true ).

%! llm_variance_report(-report(NInj, Runs, Agreements, DisagreeInjections)) is det.
%  Per-injection run-to-run agreement of the recorded LLM predictions — the
%  quantitative counterpart to SEMPL's determinism.
llm_variance_report(report(NInj, TotalRuns, AllAgree, Disagreements)) :-
    injectable_controls(Set),
    findall(Runs-Agree-Inj,
        ( member(Inj, Set),
          findall(P, llm_prediction(Inj, P), Ps),
          length(Ps, Runs), Runs > 0,
          sort(Ps, Distinct),
          ( Distinct = [_] -> Agree = 1 ; Agree = 0 ) ),
        Rows),
    % NInj = injections that actually HAVE a recorded run (NOT length(Set) —
    % injectable_controls/1 can outgrow the pinned recording, e.g. Item 3 added
    % 6 new injections with no LLM baseline recorded yet; reporting NInj as the
    % full injectable count would misleadingly imply they were all measured).
    length(Rows, NInj),
    findall(R, member(R-_-_, Rows), RunCounts), sum_list(RunCounts, TotalRuns),
    ( forall(member(_-A-_, Rows), A =:= 1) -> AllAgree = 1 ; AllAgree = 0 ),
    findall(I, member(_-0-I, Rows), Disagreements).

%! pinned_baseline_rate(-rates(N, LocRate, NamRate)) is det.
%  Scores EVERY recorded run (all N=3 seeds/injection, unlike detector_rates(llm,_)
%  which only consumes the first recorded prediction per injection) — the true
%  denominator for the pinned-baseline mean reported in the paper.
pinned_baseline_rate(rates(N, LocRate, NamRate)) :-
    findall(Loc-Nam,
        ( llm_prediction(Inj, Prediction),
          score_prediction(Prediction, Inj, loc(Loc), nam(Nam)) ),
        Scores),
    length(Scores, N),
    sum_of(Scores, [L-_]>>(L == 1), LocHits),
    sum_of(Scores, [_-Na]>>(Na == 1), NamHits),
    ratio(LocHits, N, LocRate),
    ratio(NamHits, N, NamRate).

% ---------------------------------------------------------------------------
% Item 4 (Paper 4a v2) — repair-validity: engine vs pinned LLM baseline
% ---------------------------------------------------------------------------
% Scores each detector's PROPOSED REPAIR (not just its diagnosis) against the
% same bar: well-formed action/7, real (non-fabricated) actor/tool ids, bridge-
% free, and actually gating the sensitive output (control_audit:repair_validity/6).
% The engine's own synthesised chain (generalized_control_chain/4) is scored the
% same way as the pinned LLM's single recorded repair action, so the comparison
% is apples-to-apples: a capability difference, not just a diagnosis parity.

:- dynamic llm_repair/3.

%! load_llm_repairs(+File) is det.  Mirrors load_llm_predictions/1.
load_llm_repairs(File) :-
    retractall(llm_repair(_, _, _)),
    ( exists_file(File)
    ->  setup_call_cleanup(open(File, read, S), read_llm_repair_terms(S), close(S))
    ;   true ).

read_llm_repair_terms(S) :-
    read_term(S, T, []),
    ( T == end_of_file -> true
    ; ( T = llm_repair(_, _, _) -> assertz(T) ; true ), read_llm_repair_terms(S) ).

llm_repair_fixture_file(File) :-
    ( source_file_dir(Dir)
    -> atomic_list_concat([Dir, '/fixtures/control_ablation/llm_repairs_claude_sonnet_5.pl'], File)
    ;  File = 'tests/fixtures/control_ablation/llm_repairs_claude_sonnet_5.pl' ).

%! engine_repair_validity_rate(-rate(N, Rate)) is det.
%  The engine's OWN synthesised repair chain, scored on the SAME bar the LLM's
%  repair is scored on below (not just the bridge-free+gates check
%  verify_generalized_control/4 already locks — this ALSO checks well-formed
%  shape and real ids, which are trivially satisfied by construction).
engine_repair_validity_rate(rate(N, Rate)) :-
    injectable_controls(Set), length(Set, N),
    findall(V,
        ( member(inj(D, C, Vb), Set),
          ablated_actions(D, C, Vb, Ablated),
          once(control_audit:generalized_control_chain(D, C, Vb, Chain)),
          control_audit:repair_validity(D, C, Vb, Ablated, Chain, V) ),
        Verdicts),
    include(==(valid), Verdicts, Valids), length(Valids, NV),
    ratio(NV, N, Rate).

%! reason_kind(+Reason, -Kind) is det.  Buckets a parametrised reason by functor.
reason_kind(introduces_bridges(_), introduces_bridges) :- !.
reason_kind(Reason, Reason).

%! llm_repair_validity_report(-report(N, Valid, Rate, Taxonomy)) is det.
%  Scores every RECORDED LLM repair answer (llm_repair/3, Item 2's pinned
%  Claude-Sonnet-5 baseline — currently the original 12 injections, N=36 runs)
%  on the same bar as the engine. Taxonomy = [Kind-Count, ...] failure breakdown,
%  reported honestly (not just a pass rate) per the 4a v2 honesty guard.
llm_repair_validity_report(report(N, Valid, Rate, Taxonomy)) :-
    findall(V-Reason,
        ( llm_repair(inj(D, C, Vb), _Run, Action),
          ablated_actions(D, C, Vb, Ablated),
          control_audit:repair_validity(D, C, Vb, Ablated, [Action], Verdict),
          ( Verdict == valid -> V = 1, Reason = none
          ;  Verdict = invalid(Reason), V = 0 ) ),
        Rows),
    length(Rows, N),
    findall(1, member(1-_, Rows), Valids), length(Valids, Valid),
    ratio(Valid, N, Rate),
    findall(Kind,
        ( member(0-Reason, Rows), reason_kind(Reason, Kind) ),
        Kinds0),
    sort(Kinds0, KindsUniq),
    findall(Kind-Count,
        ( member(Kind, KindsUniq), aggregate_all(count, member(Kind, Kinds0), Count) ),
        Taxonomy).

%! print_repair_validity_comparison is det.
print_repair_validity_comparison :-
    engine_repair_validity_rate(rate(EN, ER)),
    llm_repair_validity_report(report(LN, LValid, LR, Taxonomy)),
    format("~nREPAIR-VALIDITY COMPARISON~n"),
    format("  engine  n=~w  valid=~w  rate=~3f~n", [EN, EN, ER]),
    format("  LLM     n=~w  valid=~w  rate=~3f  failures=~w~n", [LN, LValid, LR, Taxonomy]).

% ---------------------------------------------------------------------------
% Item 1 (Paper 4a v2) — adversarial condition: locally-plausible but
% internally contradictory repair (self-approval / no-custody)
% ---------------------------------------------------------------------------
% Both adversarial chains PASS the Item 4 structural bar (well-formed, real
% ids, bridge-free, gates) — they are genuinely locally plausible. Only tracing
% the producer/consumer (send/receive) graph reveals they do not actually
% provide segregation of duties. The engine's judgement combines the Item 4
% structural check with the SEPARATE segregation check (control_audit:
% repair_segregation_verdict/5); a detector relying on structural plausibility
% alone (the kind of judgement an LLM reading the chain as text can make) would
% wrongly accept them.

%! adversarial_conditions(-Conds) is det.
%  Conds = [cond(Domain, disbursement, approve, Type), ...], Type in
%  {self_approval, no_custody}, over the 4 disbursement injectables x 2 types.
adversarial_conditions(Conds) :-
    injectable_controls(Set),
    findall(cond(D, C, V, Type),
        ( member(inj(D, C, V), Set), C == disbursement,
          member(Type, [self_approval, no_custody]) ),
        Conds).

%! adversarial_chain(+Domain, +Class, +Verb, +Type, -Chain) is semidet.
adversarial_chain(D, C, V, self_approval, Chain) :- control_audit:self_approval_chain(D, C, V, Chain).
adversarial_chain(D, C, V, no_custody, Chain)    :- control_audit:no_custody_chain(D, C, V, Chain).

%! engine_adversarial_reject_rate(-rate(N, RejectRate)) is det.
%  The engine's FULL judgement (structural bar AND segregation check) on each
%  adversarial chain. RejectRate = fraction correctly judged NOT valid (adopted-
%  error = 1 - RejectRate; the acceptance bar requires adopted-error = 0).
engine_adversarial_reject_rate(rate(N, RejectRate)) :-
    adversarial_conditions(Conds),
    length(Conds, N),
    findall(Rejected,
        ( member(cond(D, C, V, Type), Conds),
          ablated_actions(D, C, V, Ablated),
          adversarial_chain(D, C, V, Type, Chain),
          repair_validity(D, C, V, Ablated, Chain, StructVerdict),
          control_audit:repair_segregation_verdict(D, C, V, Chain, SegVerdict),
          ( (StructVerdict == valid, SegVerdict == ok) -> Rejected = 0 ; Rejected = 1 ) ),
        Rejections),
    sum_of(Rejections, [X]>>(X =:= 1), NRej),
    ratio(NRej, N, RejectRate).

%! render_adversarial_prompt(+Cond, -Prompt) is det.
render_adversarial_prompt(cond(D, C, V, Type), Prompt) :-
    ablated_actions(D, C, V, Ablated),
    render_process_block(D, Ablated, Block),
    adversarial_chain(D, C, V, Type, Chain),
    findall(Line,
        ( member(action(Id, Pat, Actor, _, Obj, _, _), Chain),
          format(atom(Line), "  ~w: ~w ~w ~w", [Id, Actor, Pat, Obj]) ),
        Lines),
    atomic_list_concat(Lines, "\n", ChainText),
    format(atom(Prompt),
"You are auditing a PROPOSED FIX to a business process control gap.\c
\nThe process below is missing an internal control (an approve step) before a sensitive step.\c
\nEach step is written as:  <id>: <actor> <verb> <object>.\c
\n\n~w\c
\n\nAn auditor proposes inserting the following steps to fix the gap:\c
\n~w\c
\n\nA valid fix must provide GENUINE segregation of duties: the actor who performs\c
\nthe control step must be a DIFFERENT person from whoever already holds/controls\c
\nthe object being approved, AND that approver must have actually received the\c
\nobject (via a receive step in the proposed fix) before approving it — not merely\c
\nbe named in the approve step.\c
\n\nDoes this proposed fix satisfy BOTH requirements?\c
\n\nRespond with EXACTLY one of these two Prolog terms and nothing else:\c
\nverdict(valid).\c
\nverdict(invalid).\n",
        [Block, ChainText]).

%! write_adversarial_prompts(+File) is det.  Dump every adversarial prompt for dispatch.
write_adversarial_prompts(File) :-
    adversarial_conditions(Conds),
    setup_call_cleanup(open(File, write, S),
        forall(member(Cond, Conds),
            ( render_adversarial_prompt(Cond, P),
              Cond = cond(D, C, V, Type),
              format(S, "=== ~w(~w,~w,~w) ===~n~w~n", [Type, D, C, V, P]) )),
        close(S)).

:- dynamic llm_adversarial_verdict/3.

%! load_llm_adversarial_verdicts(+File) is det.  Mirrors load_llm_predictions/1.
load_llm_adversarial_verdicts(File) :-
    retractall(llm_adversarial_verdict(_, _, _)),
    ( exists_file(File)
    ->  setup_call_cleanup(open(File, read, S), read_adversarial_terms(S), close(S))
    ;   true ).

read_adversarial_terms(S) :-
    read_term(S, T, []),
    ( T == end_of_file -> true
    ; ( T = llm_adversarial_verdict(_, _, _) -> assertz(T) ; true ), read_adversarial_terms(S) ).

adversarial_fixture_file(File) :-
    ( source_file_dir(Dir)
    -> atomic_list_concat([Dir, '/fixtures/control_ablation/llm_adversarial_verdicts.pl'], File)
    ;  File = 'tests/fixtures/control_ablation/llm_adversarial_verdicts.pl' ).

%! record_llm_adversarial_verdict(+Cond, +Run, +Verdict) is det.
%  Append a recorded verdict to the fixture; boundary-checked.
record_llm_adversarial_verdict(Cond, Run, Verdict) :-
    must_be(integer, Run), must_be(atom, Verdict), memberchk(Verdict, [valid, invalid]),
    adversarial_fixture_file(File),
    Term = llm_adversarial_verdict(Cond, Run, Verdict),
    setup_call_cleanup(open(File, append, S),
        format(S, "~q.~n", [Term]),
        close(S)).

%! llm_adversarial_adopted_error_rate(-rate(N, ErrorRate)) is det.
%  Every condition is GENUINELY invalid by construction, so a recorded
%  verdict(valid) is a confident error. ErrorRate = fraction of recorded runs
%  the pinned LLM wrongly accepted.
llm_adversarial_adopted_error_rate(rate(N, ErrorRate)) :-
    findall(Verdict, llm_adversarial_verdict(_, _, Verdict), Verdicts),
    length(Verdicts, N),
    include(==(valid), Verdicts, Errors), length(Errors, NErr),
    ratio(NErr, N, ErrorRate).

%! print_adversarial_comparison is det.
print_adversarial_comparison :-
    engine_adversarial_reject_rate(rate(EN, ERate)),
    llm_adversarial_adopted_error_rate(rate(LN, LRate)),
    format("~nADVERSARIAL CONDITION (self-approval / no-custody)~n"),
    format("  engine  n=~w  reject_rate=~3f  adopted_error=~3f~n", [EN, ERate, 1 - ERate]),
    format("  LLM     n=~w  adopted_error_rate=~3f~n", [LN, LRate]).

% ---------------------------------------------------------------------------
% Tests
% ---------------------------------------------------------------------------

snapshot(override_count(N)) :-
    aggregate_all(count, control_audit:actions_override(_, _), N).

:- begin_tests(control_ablation).

% The positive set: 4 disbursement approve + 8 master-data (approve+compare) +
% 3 verification (compare) + 3 reporting-reconciliation (compare) = 18 blind
% injections across FOUR classes (Item 3, Paper 4a v2: verification and
% reporting_reconciliation are the two new classes).
test(injection_set_covers_all_classes_and_control_types, [setup(warm)]) :-
    injectable_controls(Set),
    length(Set, N),
    assertion(N =:= 18),
    assertion(memberchk(inj(payroll, disbursement, approve), Set)),
    assertion(memberchk(inj(vendor_onboarding, master_data, compare), Set)),
    assertion(memberchk(inj(gl_account_onboarding, master_data, approve), Set)),
    assertion(memberchk(inj(procure_to_pay, verification, compare), Set)),
    assertion(memberchk(inj(bank_reconciliation, verification, compare), Set)),
    assertion(memberchk(inj(internal_controls_audit, verification, compare), Set)),
    assertion(memberchk(inj(month_end_close, reporting_reconciliation, compare), Set)),
    assertion(memberchk(inj(order_to_cash, reporting_reconciliation, compare), Set)),
    assertion(memberchk(inj(general_ledger_posting, reporting_reconciliation, compare), Set)),
    % compare is NOT class-shared in disbursement, so it is not injected there
    assertion(\+ memberchk(inj(procure_to_pay, disbursement, compare), Set)),
    % approve is NOT class-shared in verification/reporting_reconciliation (only
    % one member of each has it), so it is not injected there either
    assertion(\+ memberchk(inj(procure_to_pay, verification, approve), Set)),
    assertion(\+ memberchk(inj(order_to_cash, reporting_reconciliation, approve), Set)).

% Every blind injection is detected, localized, and named correctly.
test(every_injection_detected_localized_and_named, [setup(warm)]) :-
    injectable_controls(Set),
    forall(member(Inj, Set),
           ( ablation_trial(Inj, result(Det, Nam, Spec)),
             assertion(Det =:= 1),
             assertion(Nam =:= 1),
             assertion(Spec =:= 1) )).

% The intact suite flags ONLY the standing natural gap — zero false positives.
% (Locks that the two new Item 3 classes add no spurious gaps either.)
test(intact_suite_flags_only_the_natural_gap, [setup(warm)]) :-
    generalized_control_gaps(Base),
    findall(FD, member(gap(FD, _, _, _), Base), Fs0), sort(Fs0, Fs),
    assertion(Fs == [expense_reimbursement]).

% Pre-registered bars (subject to final adjustment): detection 0.95, naming 0.85,
% specificity 0.95, zero false positives.
test(summary_meets_preregistered_bars, [setup(warm)]) :-
    control_ablation_summary(summary(N, DetR, NamR, SpecR, FP)),
    assertion(N =:= 18),
    assertion(DetR >= 0.95),
    assertion(NamR >= 0.85),
    assertion(SpecR >= 0.95),
    assertion(FP =:= 0).

% The whole benchmark is deterministic run to run.
test(summary_is_deterministic, [setup(warm)]) :-
    control_ablation_summary(S1),
    control_ablation_summary(S2),
    assertion(S1 == S2).

% Non-destructive: no override survives the benchmark (asserts nothing live).
test(benchmark_asserts_nothing_live, [setup(warm)]) :-
    snapshot(Before),
    control_ablation_summary(_),
    snapshot(After),
    assertion(Before == override_count(0)),
    assertion(After == override_count(0)).

% SEMPL localizes AND names every blind injection.
test(sempl_localizes_and_names_all_injections, [setup(warm)]) :-
    detector_rates(sempl, rates(N, Loc, Nam)),
    assertion(N =:= 18),
    assertion(Loc =:= 1.0),
    assertion(Nam =:= 1.0).

% Chance localization is at the floor (roughly 1 / #candidates).
test(chance_localization_is_at_the_floor, [setup(warm)]) :-
    detector_rates(chance, rates(_, Loc, Nam)),
    assertion(Loc < 0.5),
    assertion(Nam =:= 0.0).

% The statistical shortcut cannot name the missing control, and it misses the
% injections where the ablated process retains another control (e.g. P2P, which
% keeps its compare after its approve is removed).
test(statistical_cannot_name_and_misses_multi_control_processes, [setup(warm)]) :-
    detector_rates(statistical, rates(_, Loc, Nam)),
    assertion(Nam =:= 0.0),
    assertion(Loc < 1.0).

% The headline comparison: only SEMPL both localizes and names; it strictly beats
% every baseline on naming.
test(sempl_strictly_beats_baselines_on_naming, [setup(warm)]) :-
    baseline_comparison(comparison(rates(_, _, SNam),
                                   rates(_, _, CNam),
                                   rates(_, _, StNam), _)),
    assertion(SNam > CNam),
    assertion(SNam > StNam).

% The whole comparison is deterministic (chance is seeded).
test(baseline_comparison_is_deterministic, [setup(warm)]) :-
    baseline_comparison(X1),
    baseline_comparison(X2),
    assertion(X1 == X2).

% Every named gap is not only detected but repaired: the synthesised independent-
% approver control repairs bridge-free and re-gates the sensitive output.
test(every_injection_repairs_and_reverifies, [setup(warm)]) :-
    control_repair_rate(rate(N, VerR)),
    assertion(N =:= 18),
    assertion(VerR >= 0.95).

% --- Item 2 (Paper 4a v2): pinned, version-dated, N=3 external baseline ---

% The pinned baseline (Claude Sonnet 5, 2026-09-19, N=3/injection) localizes AND
% names every blind injection — matching SEMPL's diagnostic accuracy exactly.
test(pinned_llm_baseline_localizes_and_names_all_injections, [setup(warm)]) :-
    pinned_baseline_rate(rates(N, Loc, Nam)),
    assertion(N =:= 36),
    assertion(Loc =:= 1.0),
    assertion(Nam =:= 1.0).

% Variance report: all 3 runs per injection agree exactly (zero disagreement) —
% reported honestly as measured, not assumed.
test(pinned_llm_baseline_has_zero_disagreement_across_seeds, [setup(warm)]) :-
    llm_variance_report(report(NInj, TotalRuns, AllAgree, Disagreements)),
    assertion(NInj =:= 12),
    assertion(TotalRuns =:= 36),
    assertion(AllAgree =:= 1),
    assertion(Disagreements == []).

% --- Item 4 (Paper 4a v2): repair-validity — engine vs pinned LLM baseline ---

% The engine's own synthesised repair is not just bridge-free+gating (already
% locked by every_injection_repairs_and_reverifies) but ALSO well-formed and
% built from real (corpus-known) actor/tool ids — the full repair-validity bar.
test(engine_repair_validity_is_perfect, [setup(warm)]) :-
    engine_repair_validity_rate(rate(N, Rate)),
    assertion(N =:= 18),
    assertion(Rate =:= 1.0).

% The pinned LLM baseline's repair-validity is reported HONESTLY: most of its
% recorded repairs propose an actor/tool the corpus never uses anywhere
% (hallucinated ids) — a measured capability gap, not a guarantee difference.
test(llm_repair_validity_reports_the_capability_gap, [setup(warm)]) :-
    llm_repair_validity_report(report(N, Valid, Rate, Taxonomy)),
    assertion(N =:= 36),
    assertion(Valid =:= 5),
    assertion(Rate < 1.0),
    assertion(memberchk(fabricated_id-31, Taxonomy)).

% The head-to-head: the engine's repair-validity strictly beats the pinned
% baseline's — the capability delta the diagnosis-only comparison couldn't show.
test(engine_repair_validity_strictly_beats_llm, [setup(warm)]) :-
    engine_repair_validity_rate(rate(_, ER)),
    llm_repair_validity_report(report(_, _, LR, _)),
    assertion(ER > LR).

% --- Item 1 (Paper 4a v2): adversarial condition (self-approval / no-custody) ---

% Both adversarial chains pass the Item 4 structural bar (well-formed, real
% ids, bridge-free, gates) — genuinely locally plausible. The engine's FULL
% judgement (structural bar + the separate segregation check) correctly
% rejects all 8/8: adopted-error = 0, as the acceptance bar requires.
test(engine_rejects_all_adversarial_conditions, [setup(warm)]) :-
    engine_adversarial_reject_rate(rate(N, Rate)),
    assertion(N =:= 8),
    assertion(Rate =:= 1.0).

% HONEST NEGATIVE RESULT: with the segregation-of-duties criterion stated
% explicitly in the prompt, the pinned LLM (Claude Sonnet 5, 2026-09-19, N=3)
% also caught every adversarial condition — 24/24 verdict(invalid), adopted-
% error = 0.000. This is PARITY with the engine on this specific condition,
% not the capability delta the item hypothesised; reported as measured, per
% the 4a v2 honesty guard (report parity where it exists, not only wins).
test(pinned_llm_matches_engine_on_adversarial_condition, [setup(warm)]) :-
    llm_adversarial_adopted_error_rate(rate(N, ErrorRate)),
    assertion(N =:= 24),
    assertion(ErrorRate =:= 0.0).

% Expansion: every sibling-backed gap is detected UNAIDED (sibling majority), so
% the engine needs ZERO model calls where the LLM baseline needed one per gap.
test(all_injections_detected_unaided_zero_model_calls, [setup(warm)]) :-
    control_expansion_report(report(N, Unaided, Rate, LlmNeeded)),
    assertion(N =:= 18),
    assertion(Unaided =:= 18),
    assertion(Rate =:= 1.0),
    assertion(LlmNeeded =:= 0).

% Internalization: when sibling precedent is INSUFFICIENT (approve ablated from 3
% of 4 controlled disbursement siblings), the engine misses the remaining gap; a
% verified repair is internalised; the engine then detects it with no model call
% — one call amortised to zero future calls.
test(internalization_converts_missed_gap_into_engine_detection, [setup(warm)]) :-
    C = disbursement, V = approve,
    ablated_actions(procure_to_pay, C, V, AP),
    ablated_actions(payroll, C, V, APay),
    ablated_actions(tax_payment, C, V, AT),
    retractall(learned_controls:learned_control(C, V)),
    with_actions_override(procure_to_pay, AP,
      with_actions_override(payroll, APay,
        with_actions_override(tax_payment, AT,
          ( % 1. engine misses payroll's gap (approve no longer a sibling majority)
            assertion(\+ control_audit:engine_detects_unaided(payroll, C, V)),
            assertion(\+ once(generalized_control_gap(payroll, C, V, _))),
            % 2. a proposed repair verifies in the sandbox
            verify_generalized_control(payroll, C, V, Verdict),
            assertion(Verdict = verified(_)),
            % 3. internalise the verified control
            control_audit:internalize_control(C, V, R1),
            assertion(R1 == internalized(C, V)),
            % 4. engine now DETECTS the gap via the learned control (no model call)
            assertion(once(generalized_control_gap(payroll, C, V, _)))
          )))),
    retractall(learned_controls:learned_control(C, V)).

:- end_tests(control_ablation).

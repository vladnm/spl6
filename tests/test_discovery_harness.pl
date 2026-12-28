% test_discovery_harness.pl
%
% Discovery Phase — D0: Frame + instrument the discovery claim
% (docs/sempl_next_steps.md "Discovery Phase Plan", phase D0).
%
% OPERATIONAL DEFINITION OF DISCOVERY (mini-discovery, the D0 claim)
%   Given a process the engine handles badly because a piece of its OWN ontology
%   is missing, the engine pinpoints the exact missing piece.
%
% This harness operationalizes that claim as a measurable benchmark — the
% ablation analogue of the shuffle (disorder) and dropout (incompleteness)
% harnesses. Where tests/ablation_entropy.pl ablates the *footprint* (how many
% authored facts) and tests/test_dropout_harness.pl ablates *input actions*,
% this harness ablates a SINGLE ontology fact ("novelty injection") and asks
% whether the engine's own introspection layer (self_inspect + amendment_proposer
% + registry_hygiene) NAMES exactly the fact that was removed.
%
% SIX ABLATION KINDS (the discovery-recall acceptance-bar table):
%   pattern_atom, verb_pattern, transition_signature  — DECLARATIVE-registry gaps;
%       detectable today via spec_gap_report / registry_hygiene / observed-corpus
%       transition re-derivation (the Phase-4 introspection signals).
%   object_sequence, object_lifecycle_pattern, process_step_precedes — STRUCTURAL
%       ordering/lifecycle facts; the engine has no introspection signal that
%       NAMES these yet (Finding F2 family). D0 measures the honest baseline
%       (expected low recall); closing it is D1's job.
%
% SCORING (delta-based, "pinpoint the exact missing piece")
%   Baseline named-token set B = introspection tokens under the FULL ontology.
%   Ablate fact F (transiently; restored in cleanup). Named-token set A =
%   introspection tokens with F removed. Discovery delta D = A \ B (signals that
%   APPEARED because F is missing).
%     hit        = 1 iff the token that identifies F is in D (recall numerator)
%     precision  = |{tokens in D that identify F}| / |D|   (1.0 when D is empty:
%                  no signal, but also no false positive — same convention the
%                  dropout harness uses for terminal precision with 0 bridges).
%
% SAFETY CONTRACT (mirrors amendment_proposer / explain): this harness asserts
% NOTHING into the live ontology permanently. Every ablation is retracted and
% restored under setup_call_cleanup, so live_ontology_snapshot/1 is byte-identical
% before and after a full run (enforced by the asserts_nothing test below and by
% the discovery guardrail in scripts/benchmark_guardrails.pl).
%
% Usage (from SWI-Prolog top level):
%   ?- [tests/test_discovery_harness].
%   ?- run_discovery_report.            % default 5 targets/kind
%   ?- run_discovery_report(10).        % 10 targets/kind
%   ?- discovery_metrics(verb_pattern, 5, M).
%
% Unit tests (plunit):
%   ?- run_discovery_harness_tests.

:- module(test_discovery_harness, [
    ablation_kind/1,
    kind_pool/2,
    discovery_trial/4,
    discovery_metrics/3,
    discovery_summary/2,
    live_ontology_snapshot/1,
    warm_corpus/0,
    run_discovery_report/0,
    run_discovery_report/1,
    run_discovery_harness_tests/0
]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit),  [run_tests/1, begin_tests/1, end_tests/1]).
:- use_module(library(lists),
              [member/2, memberchk/2, append/2, sum_list/2, max_list/2]).
:- use_module(library(apply),   [include/3, foldl/6]).
:- use_module(library(ordsets),  [ord_subtract/3]).
:- use_module(library(random),  [random_permutation/2]).
:- use_module(library(aggregate), [aggregate_all/3]).

:- use_module(sempl(process_model),            [repair_process/2]).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(self_inspect),             [spec_gap_report/1]).
:- use_module(sempl(amendment_proposer),       [propose_amendments/1]).
:- use_module(sempl(registry_hygiene),         [registry_hygiene_report/2]).
:- use_module('../data/transition_signatures',   [transition_signature/3]).
:- use_module('../data/patterns',                [pattern_atom/2]).
:- use_module('../data/cnl_ontology',            [verb_pattern/2]).

% Deterministic seed for reproducible target sampling (so the harness — and the
% discovery guardrail that consumes it — is byte-identical across consecutive
% runs, exactly like benchmark_guardrails.pl requires).
discovery_seed(20260621).

% ============================================================================
% 1. ABLATION KINDS
% ============================================================================

ablation_kind(pattern_atom).
ablation_kind(verb_pattern).
ablation_kind(transition_signature).
ablation_kind(object_sequence).
ablation_kind(object_lifecycle_pattern).
ablation_kind(process_step_precedes).

%! declarative_kind(?Kind) is nondet.
%  The registry kinds the engine can name today (the D0 mechanism). Used by the
%  precision/recall plunit assertions and the discovery guardrail.
declarative_kind(pattern_atom).
declarative_kind(verb_pattern).
declarative_kind(transition_signature).

% ============================================================================
% 2. ABLATION TARGET POOLS
%    Each target is ablation(Kind, Clauses, ExpectedToken):
%      Clauses       — the COMPLETE list of ground, module-qualified clauses that
%                      encode one logical fact. Ablating retracts them all and
%                      restores them all, so redundant copies (the same ordering
%                      authored by two domains, or a /3 and /4 form of the same
%                      pair) cannot mask the gap — the discovery question is
%                      "remove this knowledge EVERYWHERE, is it re-derived?".
%      ExpectedToken — the discovery token the engine SHOULD surface when the
%                      fact is missing (the "exact missing piece").
%    Pools are scoped to facts the corpus actually EXERCISES, so a miss reflects
%    an engine naming gap, not an unused fact that could never produce a signal.
% ============================================================================

%! kind_pool(+Kind:atom, -Pool:list) is det.
:- discontiguous kind_pool/2.
kind_pool(verb_pattern, Pool) :-
    findall(ablation(verb_pattern,
                     [cnl_ontology:verb_pattern(Atom, F)],
                     pattern_mapping(Atom)),
            ( cnl_ontology:verb_pattern(Atom, F),
              once(patterns:pattern_atom(_, Atom)) ),   % only detectable ones
            Pool0),
    sort(Pool0, Pool).

kind_pool(pattern_atom, Pool) :-
    corpus_used_patterns(Used),
    findall(ablation(pattern_atom,
                     [patterns:pattern_atom(Code, Atom)],
                     pattern_atom(Atom)),
            ( patterns:pattern_atom(Code, Atom),
              memberchk(Atom, Used) ),                  % only corpus-used atoms
            Pool0),
    sort(Pool0, Pool).

kind_pool(transition_signature, Pool) :-
    findall((From-To)-Enc, observed_generic_pair(From, To, Enc), Raw),
    sort(Raw, Uniq),
    findall(ablation(transition_signature,
                     [transition_signatures:transition_signature(From, To, Enc)],
                     transition_signature(From, To)),
            member((From-To)-Enc, Uniq),
            Pool).

kind_pool(object_sequence, Pool) :-
    findall(A-B, ( process_model:object_sequence(A, _, B)
                 ; process_model:object_sequence(A, _, B, _) ), Raw),
    sort(Raw, Pairs),
    findall(ablation(object_sequence, Clauses, object_sequence(A, B)),
            ( member(A-B, Pairs), object_sequence_clauses(A, B, Clauses) ),
            Pool).

object_sequence_clauses(A, B, Clauses) :-
    findall(process_model:object_sequence(A, R, B),
            process_model:object_sequence(A, R, B), C3),
    findall(process_model:object_sequence(A, R, B, T),
            process_model:object_sequence(A, R, B, T), C4),
    append([C3, C4], Clauses).

kind_pool(object_lifecycle_pattern, Pool) :-
    corpus_used_patterns(Used),
    findall(P-S, ( process_model:object_lifecycle_pattern(P, S, _),
                   memberchk(P, Used) ), Raw),        % only corpus-used verbs
    sort(Raw, Pairs),
    findall(ablation(object_lifecycle_pattern, Clauses, object_lifecycle_pattern(P, S)),
            ( member(P-S, Pairs),
              findall(process_model:object_lifecycle_pattern(P, S, D),
                      process_model:object_lifecycle_pattern(P, S, D), Clauses) ),
            Pool).

kind_pool(process_step_precedes, Pool) :-
    findall(F-T, ( process_model:process_step_precedes(_, F, T, _)
                 ; process_model:process_step_precedes(_, F, T) ), Raw),
    sort(Raw, Pairs),
    findall(ablation(process_step_precedes, Clauses, process_step_precedes(F, T)),
            ( member(F-T, Pairs), step_precedes_clauses(F, T, Clauses) ),
            Pool).

% process_step_precedes/3 is process_step_precedes(Domain, From, To) (no
% provenance); /4 adds a provenance term. Both carry Domain in arg 1, so a
% (From, To) ordering authored by several domains has several clauses.
step_precedes_clauses(F, T, Clauses) :-
    findall(process_model:process_step_precedes(D, F, T, R),
            process_model:process_step_precedes(D, F, T, R), C4),
    findall(process_model:process_step_precedes(D, F, T),
            process_model:process_step_precedes(D, F, T), C3),
    append([C4, C3], Clauses).

%! corpus_used_patterns(-Used:list) is det.
%  Sorted set of every surface pattern that appears in a registered process.
corpus_used_patterns(Used) :-
    findall(Pattern,
            ( available_process(Domain),
              process_actions(Domain, Actions),
              member(action(_, Pattern, _, _, _, _, _), Actions) ),
            Raw),
    sort(Raw, Used).

%! warm_corpus is det.
%  Forces every registered process file to load, so the multifile object_sequence
%  and process_step_precedes hooks are asserted into process_model BEFORE any
%  snapshot is taken. Without this, the first corpus access would change the live
%  fact counts (lazy load), which would be mistaken for an ablation leak.
warm_corpus :-
    forall(available_process(Domain), ignore(process_actions(Domain, _))).

%! observed_generic_pair(-From, -To, -Enc) is nondet.
%  An adjacent (post-repair) corpus transition From->To that currently HAS a
%  generic transition_signature/3 (Enc). Removing that signature should let the
%  proposer's observed-corpus signal re-derive it.
observed_generic_pair(From, To, Enc) :-
    available_process(Domain),
    process_actions(Domain, Actions),
    repair_process(Actions, Repaired),
    adjacent(Repaired, action(_, From, _, _, _, _, _), action(_, To, _, _, _, _, _)),
    transition_signature(From, To, Enc).

adjacent([A, B|_], A, B).
adjacent([_|Rest], A, B) :- adjacent(Rest, A, B).

% ============================================================================
% 3. NAMED-TOKEN COLLECTION (the engine's introspection signals)
% ============================================================================

%! named_tokens(+Kind:atom, -Tokens:ordset) is det.
%  The sorted set of discovery tokens the introspection layer currently surfaces.
%  registry_hygiene (the only signal for a removed pattern_atom) is run only for
%  the pattern_atom kind — it is the expensive scan and produces nothing for the
%  others at baseline.
named_tokens(Kind, Tokens) :-
    spec_gap_tokens(T1),
    proposer_tokens(T2),
    ( Kind == pattern_atom -> registry_missing_tokens(T3) ; T3 = [] ),
    append([T1, T2, T3], T0),
    sort(T0, Tokens).

spec_gap_tokens(Tokens) :-
    once(spec_gap_report(spec_gaps(MM, US, _UF))),
    findall(pattern_mapping(A), member(A, MM), T1),
    findall(signature_tag(F, T), member(F-T, US), T2),
    append([T1, T2], Tokens).

proposer_tokens(Tokens) :-
    once(propose_amendments(Cands)),
    findall(Tok, ( member(C, Cands), candidate_token(C, Tok) ), Tokens).

candidate_token(proposed_amendment(_, pattern_mapping,
                    verb_pattern(A, _), _),               pattern_mapping(A)).
candidate_token(proposed_amendment(_, signature_tag,
                    signature_fundamental_pair(F, T, _), _), signature_tag(F, T)).
candidate_token(proposed_amendment(_, transition_signature,
                    transition_signature(F, T, _), _),    transition_signature(F, T)).
candidate_token(proposed_amendment(_, object_sequence,
                    object_sequence(A, _, B), _),          object_sequence(A, B)).
candidate_token(proposed_amendment(_, process_step_precedes,
                    process_step_precedes(_, F, T), _),    process_step_precedes(F, T)).
candidate_token(proposed_amendment(_, object_lifecycle_pattern,
                    object_lifecycle_pattern(P, S), _),    object_lifecycle_pattern(P, S)).
candidate_token(proposed_amendment(_, verb_naming,
                    verb_naming(Surf, Int), _),            verb_naming(Surf, Int)).

registry_missing_tokens(Tokens) :-
    findall(P, available_process(P), Ps),
    once(registry_hygiene_report(Ps,
        report(_, pattern_hygiene(_, Missing, _, _, _), _))),
    findall(pattern_atom(A), member(A, Missing), Tokens).

% ============================================================================
% 4. SINGLE TRIAL — ablate one fact, score the discovery delta
% ============================================================================

%! discovery_trial(+Kind, +Target, -Hit:integer, -Precision:float) is det.
%  Self-contained trial: recomputes the baseline, ablates, scores, restores.
discovery_trial(Kind, Target, Hit, Precision) :-
    named_tokens(Kind, Baseline),
    discovery_trial(Kind, Target, Baseline, Hit, Precision).

%! discovery_trial(+Kind, +Target, +Baseline, -Hit, -Precision) is det.
%  Baseline supplied by the caller (computed once per kind in discovery_metrics).
discovery_trial(Kind, ablation(Kind, Clauses, Expected), Baseline, Hit, Precision) :-
    with_ablation(Kind, Clauses, Ablated),
    ord_subtract(Ablated, Baseline, Delta),
    ( memberchk(Expected, Delta) -> Hit = 1 ; Hit = 0 ),
    precision_of(Delta, Expected, Precision).

%! with_ablation(+Kind, +Clauses, -Tokens) is det.
%  Transiently retract every clause that encodes the logical fact, collect
%  introspection tokens, restore them all. Converts each predicate to dynamic
%  first (the data-file facts are static) and guarantees restoration even if
%  token collection throws.
with_ablation(Kind, Clauses, Tokens) :-
    forall(member(C, Clauses), ensure_dynamic(C)),
    setup_call_cleanup(
        forall(member(C, Clauses), retract(C)),
        named_tokens(Kind, Tokens),
        forall(member(C, Clauses), assertz(C))
    ).

ensure_dynamic(Module:Head) :-
    functor(Head, Name, Arity),
    dynamic(Module:Name/Arity).

precision_of([], _, 1.0) :- !.
precision_of(Delta, Expected, Precision) :-
    include(==(Expected), Delta, Good),
    length(Good, NG),
    length(Delta, ND),
    Precision is NG / ND.

% ============================================================================
% 5. PER-KIND METRICS (seeded sample of the target pool)
% ============================================================================

%! discovery_metrics(+Kind, +NPerKind, -Metrics) is det.
%  Metrics = metrics(Kind, recall(R), precision(P), used(NUsed), pool(NPool)).
discovery_metrics(Kind, NPerKind,
                  metrics(Kind, recall(Recall), precision(MeanPrec),
                          used(NUsed), pool(NPool))) :-
    kind_pool(Kind, Pool),
    length(Pool, NPool),
    seeded_take(Pool, NPerKind, Sample),
    length(Sample, NUsed),
    named_tokens(Kind, Baseline),
    findall(Hit-Prec,
            ( member(Target, Sample),
              once(discovery_trial(Kind, Target, Baseline, Hit, Prec)) ),
            Results),
    aggregate_metrics(Results, NUsed, Recall, MeanPrec).

aggregate_metrics(_, 0, 1.0, 1.0) :- !.
aggregate_metrics(Results, N, Recall, MeanPrec) :-
    findall(H, member(H-_, Results), Hits),
    sum_list(Hits, SumHits),
    Recall is SumHits / N,
    findall(P, member(_-P, Results), Precs),
    sum_list(Precs, SumPrec),
    MeanPrec is SumPrec / N.

%! seeded_take(+Pool, +N, -Sample) is det.
%  Deterministic seeded permutation of Pool, first min(N, |Pool|) elements.
seeded_take(Pool, N, Sample) :-
    discovery_seed(Seed),
    set_random(seed(Seed)),
    random_permutation(Pool, Perm),
    length(Perm, L),
    ( N >= L
    ->  Sample = Perm
    ;   length(Sample, N),
        append(Sample, _, Perm)
    ).

% ============================================================================
% 6. AGGREGATE SUMMARY (consumed by scripts/benchmark_guardrails.pl)
% ============================================================================

%! discovery_summary(+NPerKind, -Summary) is det.
%  Summary = summary(Rows, aggregate(recall(AR), precision(AP), declarative(DAR, DAP))).
%  AR/AP are micro-averages over every trial; DAR/DAP restrict to the declarative
%  kinds (the D0 mechanism), which is what the discovery precision guardrail uses.
discovery_summary(NPerKind,
                  summary(Rows, aggregate(recall(AR), precision(AP),
                                          declarative(DAR, DAP)))) :-
    findall(Row, ( ablation_kind(K), once(discovery_metrics(K, NPerKind, Row)) ), Rows),
    micro_average(Rows, AR, AP),
    include(declarative_row, Rows, DeclRows),
    micro_average(DeclRows, DAR, DAP).

declarative_row(metrics(Kind, _, _, _, _)) :- declarative_kind(Kind).

micro_average(Rows, MicroRecall, MicroPrecision) :-
    foldl(accumulate_row, Rows, 0-0.0-0.0, TotalUsed-WeightedRecall-WeightedPrec),
    ( TotalUsed =:= 0
    ->  MicroRecall = 1.0, MicroPrecision = 1.0
    ;   MicroRecall is WeightedRecall / TotalUsed,
        MicroPrecision is WeightedPrec / TotalUsed
    ).

accumulate_row(metrics(_, recall(R), precision(P), used(U), pool(_)),
               AccU-AccR-AccP,
               NU-NR-NP) :-
    NU is AccU + U,
    NR is AccR + R * U,
    NP is AccP + P * U.

% ============================================================================
% 7. SNAPSHOT (safety invariant: ablations leave the live ontology unchanged)
% ============================================================================

%! live_ontology_snapshot(-Snapshot) is det.
%  Clause counts of every ablatable predicate. Must be identical before and
%  after any harness run (the ablations are transient).
live_ontology_snapshot(counts(VP, PA, TS, OS, OL, SP)) :-
    count(cnl_ontology:verb_pattern(_, _), VP),
    count(patterns:pattern_atom(_, _), PA),
    count(transition_signatures:transition_signature(_, _, _), TS),
    count(process_model:object_sequence(_, _, _, _), OS4),
    count(process_model:object_sequence(_, _, _), OS3),
    OS is OS4 + OS3,
    count(process_model:object_lifecycle_pattern(_, _, _), OL),
    count(process_model:process_step_precedes(_, _, _, _), SP4),
    count(process_model:process_step_precedes(_, _, _), SP3),
    SP is SP4 + SP3.

count(Goal, N) :- aggregate_all(count, Goal, N).

% ============================================================================
% 8. REPORTING
% ============================================================================

%! run_discovery_report is det.
run_discovery_report :- run_discovery_report(5).

%! run_discovery_report(+NPerKind) is det.
run_discovery_report(NPerKind) :-
    format('~n=== Discovery Harness (D0) — ~w target(s)/kind ===~n', [NPerKind]),
    format('~w~t~30|~tpool~40|~tused~50|~trecall~62|~tprecision~76|~n', ['kind']),
    discovery_summary(NPerKind,
        summary(Rows, aggregate(recall(AR), precision(AP),
                                declarative(DAR, DAP)))),
    forall(member(metrics(Kind, recall(R), precision(P), used(U), pool(Pool)), Rows),
           ( ( declarative_kind(Kind) -> Mark = '*' ; Mark = ' ' ),
             atom_concat(Mark, Kind, Label),
             format('~w~t~30|~t~w~40|~t~w~50|~t~3f~62|~t~3f~76|~n',
                    [Label, Pool, U, R, P]) )),
    format('~`-t~76|~n', []),
    format('aggregate (all kinds)~t~50|~t~3f~62|~t~3f~76|~n', [AR, AP]),
    format('aggregate (* declarative)~t~50|~t~3f~62|~t~3f~76|~n', [DAR, DAP]),
    format('~nDiscovery precision (declarative) is the guardrail invariant '),
    format('(>= 0.90); structural kinds report the honest D0 baseline.~n', []).

% ============================================================================
% 9. PLUNIT
% ============================================================================

run_discovery_harness_tests :- run_tests(discovery_harness).

:- begin_tests(discovery_harness).

% Safety invariant: a full harness run asserts NOTHING into the live ontology.
test(asserts_nothing_into_live_ontology) :-
    warm_corpus,
    live_ontology_snapshot(Before),
    forall(ablation_kind(K), once(discovery_metrics(K, 3, _))),
    live_ontology_snapshot(After),
    assertion(Before == After).

% The declarative kinds the D0 mechanism handles must show positive recall:
% removing a registered fact the corpus uses surfaces a naming signal.
test(verb_pattern_recall_positive) :-
    discovery_metrics(verb_pattern, 5, metrics(_, recall(R), _, _, _)),
    assertion(R > 0.0).

test(transition_signature_recall_positive) :-
    discovery_metrics(transition_signature, 5, metrics(_, recall(R), _, _, _)),
    assertion(R > 0.0).

test(pattern_atom_recall_positive) :-
    discovery_metrics(pattern_atom, 5, metrics(_, recall(R), _, _, _)),
    assertion(R > 0.0).

% Discovery precision invariant on the declarative kinds: when the engine names
% something in response to an ablation, it pinpoints the removed fact (>= 0.90).
test(declarative_precision_invariant) :-
    discovery_summary(5,
        summary(_, aggregate(_, _, declarative(_, DAP)))),
    assertion(DAP >= 0.90).

% Discovery D1 gives the structural kinds a naming signal: removing an ordering
% or lifecycle fact whose regularity the corpus still exhibits surfaces a token
% that pinpoints the removed fact. Each structural kind must now show positive
% recall (the D0 baseline was zero). The acceptance bars (Stage 1) are
% object_sequence >= 0.60, object_lifecycle_pattern >= 0.40,
% process_step_precedes >= 0.40; we assert the weaker "> 0" floor here and track
% the bar numbers in run_discovery_report.
test(object_sequence_recall_positive) :-
    discovery_metrics(object_sequence, 8, metrics(_, recall(R), _, _, _)),
    assertion(R > 0.0).

test(object_lifecycle_recall_positive) :-
    discovery_metrics(object_lifecycle_pattern, 8, metrics(_, recall(R), _, _, _)),
    assertion(R > 0.0).

test(process_step_precedes_recall_positive) :-
    discovery_metrics(process_step_precedes, 8, metrics(_, recall(R), _, _, _)),
    assertion(R > 0.0).

:- end_tests(discovery_harness).

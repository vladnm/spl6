% expected_free_energy.pl — a probabilistic expected-free-energy probe value (B1)
%
% Phase VIII deliverable (docs/sempl_next_steps.md "Phase VIII — Direction B1";
% theory in ../AIFramework/5-Work5_Directions.md §2 Direction B1, §9). This is the
% honestly-flagged upgrade path promised at the close of Phase VII (W5-A): the
% epistemic drive (src/epistemic_drive.pl) ranks the corpus's frontier domains by
% an explicit COUNT-BASED proxy (incompleteness + normalized surprise rate). That
% proxy is auditable but is NOT a probabilistic expected-free-energy term — it has
% no notion of how UNCERTAIN a domain's repair outcome is, only how large the raw
% counts are. B1 supplies the missing probabilistic weight layer.
%
% This module is READ-ONLY with respect to the LIVE ONTOLOGY and asserts nothing
% into it (the discovery proposals/adoptions/amendments the live_mutation guard and
% discovery_snapshot/1 track are untouched). For PERFORMANCE it maintains a single
% private, process-lifetime MEMO of its OWN per-domain value (efe_probe_value_memo/5):
% because every per-domain score is fully DETERMINISTIC (fixed seeds 1..K, no external
% input), memoising it is byte-transparent — a cache hit returns exactly what a
% recomputation would, so all Phase VIII results stay reproducible. The memo turns the
% repeated ~N-domain seeded-repair pass (which each public predicate, and every
% downstream B1 lens in efe_calibration/efe_novelty/efe_preference, would otherwise
% re-run from scratch at ~90s each) into one pass per process. clear_efe_cache/0
% empties it (e.g. if the corpus is mutated within a session). This is a private
% computational cache, NOT a live-ontology mutation.
%
% It reuses the EXISTING, unmodified
% boundary.pl (coverage_frontier) frontier gate and the SAME repair engine
% free_energy.pl / boundary.pl measure, and recasts probe value as a genuine
% two-term expected free energy over a fixed, deterministic set of seeded shuffles
% of the domain ground truth:
%
%     G(Domain) = w_epi * EpistemicValue + w_prag * PragmaticValue
%
%   * EpistemicValue = H(q) in NATS — the Shannon entropy of q, the predictive
%     probability that an arbitrary ground-truth ordered PAIR is still correctly
%     ordered after the engine repairs a random shuffle of the domain. q is
%     estimated from K deterministic seeded shuffles over the domain's P ordered
%     pairs (q = 1 - total_inversions / (K*P)), i.e. from K*P POOLED Bernoulli
%     trials. H(q) is a PREDICTIVE-ENTROPY PROXY for ordering ambiguity on the
%     domain: MAXIMAL when the pooled pair-correctness is maximally uncertain
%     (q ~ 0.5 — half the ordered pairs survive repair, e.g. the F1
%     gap-invisible-disorder boundary) and NEAR-ZERO when ordering is reliably
%     preserved (q -> 1) or reliably inverted (q -> 0). This is the probabilistic
%     quantity the count-based proxy structurally cannot express.
%
%     IMPORTANT — what H(q) is NOT. H(q) is the entropy of a pooled predictive
%     frequency, NOT the expected information gain (mutual information) about the
%     engine's reliability. No prior is placed over reliability and no posterior
%     update is computed, so no uncertainty REDUCTION is measured. The pooling also
%     makes H(q) insensitive to WHICH pairs are wrong or to repair determinism: a
%     repair that deterministically maps ground truth [a,b,c,d] to [b,c,d,a] on
%     EVERY probe inverts 3 of the 6 pairs, giving q = 0.5 and MAXIMAL H(q) even
%     though the outcome is perfectly predictable (zero genuine information to gain).
%     A true information-gain term would require an explicit belief-update model
%     (prior over reliability, posterior after observing repairs); that is honestly
%     flagged as future work, not claimed here. H(q) is used only as an auditable
%     predictive-entropy PROXY for "how ambiguous is this domain's ordering outcome".
%   * PragmaticValue = the expected normalized surprise of a shuffle (mean over
%     the same K probes of (bridges + Kendall-tau inversions) / P — the SAME
%     surprise free_energy.pl reports, just normalized by pair count). Under a
%     preference peaked at zero surprise (a perfectly ordered, complete process)
%     this is the expected DIVERGENCE from the preferred outcome — the "risk" /
%     how far probing this domain is expected to land from the goal. For an
%     epistemic *drive* (exploration) a domain far from the goal is worth
%     probing, so this term adds POSITIVELY to probe value. (Sign note: vanilla
%     active-inference policy selection MINIMISES expected cost; here the drive
%     deliberately seeks high-divergence frontier targets, so the pragmatic term
%     is an exploration-risk bonus, not a cost to avoid — a documented adaptation
%     of EFE for an exploration driver, stated honestly.)
%
% SCOPE, STATED HONESTLY:
%   * G is a probabilistic term (a Bernoulli predictive entropy in nats over a
%     well-defined pooled event + an expectation over a predictive distribution),
%     replacing the count-based proxy's opaque incompleteness constant. The
%     epistemic term is a predictive-entropy PROXY for ordering ambiguity, NOT an
%     information-gain / mutual-information quantity (see above). It is NOT a claim
%     of optimality: the preference model (peaked at zero surprise), the per-pair
%     Bernoulli event, and the two weights are explicit, auditable choices,
%     reported in Components, not tuned against any benchmark.
%   * This module does NOT modify epistemic_drive.pl. The count-based proxy and
%     its Phase VII recorded results remain reproducible unchanged; B1 is offered
%     as a parallel, principled lens plus an EFE-ranked autonomous probe run that
%     reuses the SAME unmodified Discovery Driver pipeline.
%
% Exported predicates:
%   efe_probe_value/3        +Domain, -Value, -Components  (memoised, deterministic)
%   efe_ranked_probes/1      -Probes (sorted desc by Value)
%   efe_top_probe/3          -Domain, -Value, -Components
%   run_efe_probe/1          -Outcome            (default oracle adapter)
%   run_efe_probe/3          +Adapter, +Options, -Outcome
%   efe_vs_count_table/1     -Rows               (honest comparison lens)
%   efe_reliability_evidence/3 +Domain, -Successes, -Failures (cached repair evidence)
%   clear_efe_cache/0        empty the private per-domain value memo
%   print_efe_report/0

:- module(expected_free_energy, [
    efe_probe_value/3,
    efe_ranked_probes/1,
    efe_top_probe/3,
    run_efe_probe/1,
    run_efe_probe/3,
    efe_vs_count_table/1,
    efe_reliability_evidence/3,
    clear_efe_cache/0,
    print_efe_report/0
]).
:- use_module('../sempl_paths').

:- use_module(sempl(boundary), [coverage_frontier/2]).
:- use_module(sempl(epistemic_drive), [probe_problem/2, probe_value/3]).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(discovery_driver), [run_driver/2, run_driver/4]).
:- use_module(library(lists)).
:- use_module(library(random), [random_permutation/2]).
% set_random/1 is a builtin — do NOT import it (library(random) does not export it).

% Fixed, documented constants (the auditable probabilistic weight layer).
efe_probe_seeds(8).        % number of deterministic seeded shuffles per domain
epistemic_weight(1.0).     % w_epi on the predictive-entropy (ambiguity) term
pragmatic_weight(1.0).     % w_prag on the expected-surprise (risk) term
% Keep q strictly inside (0,1) so the entropy is always defined.
entropy_epsilon(1.0e-6).

% ---------------------------------------------------------------------------
% Bridge detection (same definition free_energy.pl uses, kept local so the
% module measures a shuffle's surprise faithfully from a single repair).
% ---------------------------------------------------------------------------

is_bridge_action(action(Id, _, _, _, _, _, _)) :-
    atom_string(Id, S),
    ( sub_string(S, 0, _, _, "bridge_")
    ; sub_string(S, 0, _, _, "create_")
    ; sub_string(S, 0, _, _, "notify_")
    ; sub_string(S, 0, _, _, "review_")
    ; sub_string(S, 0, _, _, "request_")
    ; sub_string(S, 0, _, _, "retry_")
    ), !.

action_ids(Actions, Ids) :-
    findall(Id, member(action(Id, _, _, _, _, _, _), Actions), Ids).

in_ids(Ids, Id) :- memberchk(Id, Ids).

%! pairwise_inversions(+GTids, +RIds, -N) is det.  Kendall-style ordering distance.
pairwise_inversions(GTids, RIds, N) :-
    aggregate_all(count,
        ( nth0(I, GTids, A), nth0(J, GTids, B), I < J,
          nth0(RA, RIds, A), nth0(RB, RIds, B), RA > RB ),
        N).

% ---------------------------------------------------------------------------
% Per-domain predictive samples (deterministic, read-only)
% ---------------------------------------------------------------------------

%! shuffle_samples(+Domain, -TotalInversions, -K, -Pairs, -MeanSurpriseRate) is det.
%  Over K fixed seeds (1..K): seed the RNG and permute the domain ground truth
%  ONCE, repair that single shuffle, and from the SAME repair take both outcomes —
%  (a) the Kendall-tau inversions of the repaired original steps vs ground truth
%  (feeding the per-pair ordering-correctness probability q) and (b) the full
%  surprise (bridges + inversions) feeding the expected-surprise term. Pairs is
%  the domain's ordered-pair count P = N*(N-1)/2 (>= 1).
shuffle_samples(Domain, TotalInversions, K, Pairs, MeanSurpriseRate) :-
    efe_probe_seeds(K),
    process_actions(Domain, GT),
    action_ids(GT, GTids),
    length(GT, N),
    Pairs is max(1, N * (N - 1) / 2),
    findall(V-Rate,
            ( between(1, K, Seed),
              set_random(seed(Seed)),
              random_permutation(GT, Shuffled),
              once(repair_process(Shuffled, Repaired)),
              include(is_bridge_action, Repaired, Bridges),
              length(Bridges, B),
              action_ids(Repaired, RIds0),
              include(in_ids(GTids), RIds0, RIds),
              pairwise_inversions(GTids, RIds, V),
              S is B + V,
              Rate is S / Pairs ),
            Samples),
    findall(Vi, member(Vi-_, Samples), Vs),
    sum_list(Vs, TotalInversions),
    findall(Rt, member(_-Rt, Samples), Rates),
    sum_list(Rates, SumRate),
    MeanSurpriseRate is SumRate / K.

%! pair_order_reliability(+TotalInversions, +K, +Pairs, -Q) is det.
%  q = predictive probability an arbitrary GT ordered pair is correctly ordered
%  after repair of a random shuffle, over the K*Pairs Bernoulli trials; clamped
%  strictly inside (0,1) so the entropy is always defined.
pair_order_reliability(TotalInversions, K, Pairs, Q) :-
    entropy_epsilon(Eps),
    Raw is 1 - (TotalInversions / (K * Pairs)),
    Q is min(1 - Eps, max(Eps, Raw)).

%! binary_entropy(+P, -H) is det.  Shannon entropy of Bernoulli(P), in NATS.
binary_entropy(P, H) :-
    H is -(P * log(P)) - ((1 - P) * log(1 - P)).

% ---------------------------------------------------------------------------
% Expected free energy
% ---------------------------------------------------------------------------

%! efe_probe_value(+Domain, -Value, -Components) is semidet.
%  Succeeds ONLY for domains boundary.pl flags reorder_reliable(false) — the same
%  frontier gate the count-based drive uses, so the two rankings range over an
%  identical candidate set and differ only in HOW they score. Components =
%  components(epistemic(E), pragmatic(Pr), pair_order_reliability(Q)): the
%  predictive-entropy (ambiguity) term, the expected-surprise term, and the
%  predictive per-pair ordering-correctness probability that generated the epistemic
%  term — all three reported, nothing hidden in one score.
%
%  MEMOISED: the first call for a domain computes and caches the (deterministic)
%  result and exact repair evidence in efe_probe_value_memo/5; later calls (including every downstream B1 lens
%  and repeated efe_ranked_probes/1 passes) are cache hits. Byte-transparent because
%  compute_efe_probe_value/5 is a pure function of the fixed seeds and the corpus.
:- dynamic efe_probe_value_memo/5.

%! clear_efe_cache is det.  Empty the private per-domain and ranked-list memos.
clear_efe_cache :-
    retractall(efe_probe_value_memo(_, _, _, _, _)),
    retractall(efe_ranked_probes_memo(_)).

efe_probe_value(Domain, Value, Components) :-
    ( efe_probe_value_memo(Domain, V0, C0, _, _)
    ->  Value = V0, Components = C0
    ;   compute_efe_probe_value(Domain, V1, C1, TotalInversions, Trials),
        assertz(efe_probe_value_memo(Domain, V1, C1,
                                     TotalInversions, Trials)),
        Value = V1, Components = C1
    ).

%! compute_efe_probe_value(+Domain, -Value, -Components, -TotalInversions, -Trials) is semidet.
%  The actual (uncached) computation. See efe_probe_value/3 for Components.
compute_efe_probe_value(
        Domain, Value,
        components(epistemic(E), pragmatic(Pr), pair_order_reliability(Q)),
        TotalInversions, Trials) :-
    coverage_frontier(Domain, frontier(_, _, reorder_reliable(false), _)),
    shuffle_samples(Domain, TotalInversions, K, Pairs, MeanSurpriseRate),
    Trials is K * Pairs,
    pair_order_reliability(TotalInversions, K, Pairs, Q),
    binary_entropy(Q, H),
    epistemic_weight(We),
    pragmatic_weight(Wp),
    E is We * H,
    Pr is Wp * MeanSurpriseRate,
    Value is E + Pr.

%! efe_ranked_probes(-Probes) is det.
%  Every frontier-flagged domain as probe(Domain,Value,Components), sorted
%  descending by expected free energy — the drive's agenda under the B1 lens.
%  MEMOISED as a whole (efe_ranked_probes_memo/1): the ranking is deterministic, so
%  the first call computes the ~N-domain seeded-repair pass once and every later call
%  (including all downstream B1 lenses) is a cache hit. clear_efe_cache/0 empties it.
:- dynamic efe_ranked_probes_memo/1.

efe_ranked_probes(Probes) :-
    ( efe_ranked_probes_memo(P0)
    ->  Probes = P0
    ;   findall(probe(Domain, Value, Components),
                ( available_process(Domain),
                  efe_probe_value(Domain, Value, Components) ),
                Unsorted),
        sort(2, @>=, Unsorted, Probes),
        assertz(efe_ranked_probes_memo(Probes))
    ).

%! efe_top_probe(-Domain, -Value, -Components) is semidet.
efe_top_probe(Domain, Value, Components) :-
    efe_ranked_probes([probe(Domain, Value, Components) | _]).

%! efe_reliability_evidence(+Domain, -Successes, -Failures) is semidet.
%  The pooled Bernoulli evidence behind pair_order_reliability(Q), retained exactly
%  from the memoised deterministic EFE sample. This exposes no new repair path:
%  it lets downstream Bayesian lenses place a prior on the same reliability
%  parameter that Phase VIII measured without rerunning the K seeded repairs.
efe_reliability_evidence(Domain, Successes, Failures) :-
    efe_probe_value(Domain, _, _),
    efe_probe_value_memo(Domain, _, _, Failures, Trials),
    Successes is Trials - Failures.

% ---------------------------------------------------------------------------
% Drive the loop — no externally-injected problem, unmodified Driver
% ---------------------------------------------------------------------------

%! run_efe_probe(-Outcome) is semidet.
%  Outcome = outcome(Domain, Value, Components, DriverOutcome). Picks the top EFE
%  probe, routes it through epistemic_drive's existing Subject->method mapping,
%  and calls the UNMODIFIED Discovery Driver with the default oracle adapter.
run_efe_probe(outcome(Domain, Value, Components, DriverOutcome)) :-
    efe_top_probe(Domain, Value, Components),
    probe_problem(Domain, Problem),
    discovery_driver:run_driver(Problem, DriverOutcome).

%! run_efe_probe(+Adapter, +Options, -Outcome) is semidet.
run_efe_probe(Adapter, Options,
              outcome(Domain, Value, Components, DriverOutcome)) :-
    efe_top_probe(Domain, Value, Components),
    probe_problem(Domain, Problem),
    discovery_driver:run_driver(Problem, Adapter, Options, DriverOutcome).

% ---------------------------------------------------------------------------
% Honest comparison lens: what the probabilistic term changes vs count-based
% ---------------------------------------------------------------------------

%! efe_vs_count_table(-Rows) is det.
%  Rows = [row(Domain, EFE, CountBased), ...] for every frontier domain, for
%  side-by-side inspection of where the two rankings agree and where the
%  probabilistic lens re-prioritises.
efe_vs_count_table(Rows) :-
    findall(row(Domain, EFE, Count),
            ( available_process(Domain),
              efe_probe_value(Domain, EFE, _),
              epistemic_drive:probe_value(Domain, Count, _) ),
            Rows).

% ---------------------------------------------------------------------------
% Reporting
% ---------------------------------------------------------------------------

%! print_efe_report is det.  The full EFE-ranked agenda, human-readable.
print_efe_report :-
    efe_ranked_probes(Probes),
    format("EXPECTED FREE ENERGY (B1) — ranked frontier probes~n"),
    forall(member(probe(D, V, components(epistemic(E), pragmatic(Pr), pair_order_reliability(Q))), Probes),
           format("  ~w: G=~4f (epistemic=~4f, pragmatic=~4f, pair_order_reliability=~3f)~n",
                  [D, V, E, Pr, Q])).

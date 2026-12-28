% discovery_proposal.pl — Discovery attributes + transient sandbox verification
%
% Discovery Phase — D2 (docs/sempl_next_steps.md "Discovery Phase Plan", phase
% D2). Schema defined at D4a (docs/discovery_antibiotic_case.md §5); the verb_naming
% Kind and the structural namers that fill `hypothesis` come from D1.
%
% WHAT THIS MODULE ADDS
%   1. First-class DISCOVERY ATTRIBUTES on every proposal. The Phase-4 review
%      record proposed_amendment(Id, Kind, Term, provenance/3) is LIFTED into the
%      D4a superset
%
%        discovery_proposal(Id, Kind, Term,
%            discovery_attributes(
%                hypothesis(Statement, ExpectedEffect),
%                assumptions([Fact, ...]),
%                dependencies([SiblingId, ...]),
%                verification(Method, Evidence, Verdict)),
%            provenance(Source, Evidence, Justification)).
%
%      hypothesis    — the candidate Term framed as a claim + its predicted metric
%                      movement (improves(repair, Domain) | improves(discovery_recall, Kind)).
%      assumptions   — context facts the amendment PRESUMES true but does not create.
%      dependencies  — sibling proposal Ids that must be promoted as a BLOCK (the
%                      Phase-5 F2 cassette: a verb needs pattern_atom + verb_pattern
%                      + object_lifecycle jointly; the HGT-block analogue from D4a).
%      verification  — set ONLY by the sandbox (below); never self-certified.
%
%   2. A TRANSIENT SANDBOX VERIFIER. The discovery loop is variation → verification
%      → selection: a proposal is a variation; the sandbox is the environment that
%      tests it; only verified proposals are presented (still human-commit).
%        - sandbox_benchmark(d0)  — applies a transition_signature transiently and
%          checks the observed-unresolved pair it claims to cover is now resolved.
%        - domain_repair(Domain)  — applies an ordering/lifecycle fact transiently
%          and checks it does not increase shuffle ordering-violations on its
%          domain (and introduces no cycle). This is the conservative selection:
%          it REFUTES contradictory or regressive variants and VERIFIES safe,
%          non-regressive ones.
%
% SAFETY CONTRACT (enforced by tests/test_discovery_proposals.pl, mirrors the D0
% harness): every sandbox apply is wrapped in setup_call_cleanup so the live
% ontology snapshot is byte-identical before and after verification (non-
% destructive selection, the D0 zero-live-mutation invariant generalised to D2).
% This module asserts NOTHING into the live ontology permanently; verified
% proposals are written ONLY to the human-review file data/discovery_proposals.pl.
%
% SCHEMA INVARIANTS (D4a §5.2)
%   - Variation precedes verification: discovery_proposals/1 yields Verdict =
%     inconclusive; only verify_discovery_proposal/2 may set verified / refuted.
%   - Non-destructive selection: snapshot identical before/after (above).
%   - Directedness: hypothesis names a SPECIFIC fact (the candidate Term).
%   - Coupled promotion: a proposal with non-empty dependencies is promotable only
%     as a block.

:- module(discovery_proposal, [
    discovery_proposals/1,              % -Proposals (all, unverified)
    discovery_candidate/1,              % -Proposal (nondet, unverified)
    sample_discovery_proposals/2,       % +NPerKind, -Sample
    verify_discovery_proposal/2,        % +Proposal0, -Proposal
    verify_discovery_proposals/2,       % +Proposals0, -Proposals
    verified_discovery_proposals/2,     % +NPerKind, -Verified
    discovery_snapshot/1,               % -Snapshot (non-destructive invariant)
    warm_corpus/0,                      % load lazy process-library hooks first
    write_verified_discovery_proposals/1,   % +NPerKind
    write_verified_discovery_proposals/2,   % +NPerKind, +File
    print_discovery_proposals/0,
    print_verified_discovery_proposals/1    % +NPerKind
]).
:- use_module('../sempl_paths').

:- use_module(sempl(amendment_proposer), [propose_amendments/1]).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl_data(transition_signatures), [transition_signature/3]).
:- use_module(library(lists)).
:- use_module(library(apply),     [include/3, exclude/3, maplist/2, maplist/3, foldl/4]).
:- use_module(library(pairs),     [group_pairs_by_key/2]).
:- use_module(library(random),    [random_permutation/2]).
:- use_module(library(aggregate), [aggregate_all/3]).

:- discontiguous run_sandbox/5.

% Deterministic seed for reproducible sampling (mirrors the D0 harness).
discovery_proposal_seed(20260625).

% Default review file for VERIFIED discovery proposals.
discovery_proposals_file(F) :- sempl_path('data/discovery_proposals.pl', F).

% Seeds used by the domain_repair sandbox metric (small + fixed = deterministic).
sandbox_shuffle_seeds([1, 2, 3]).

% ===========================================================================
% 1. LIFT proposed_amendment/4 → discovery_proposal/5  (variation, unverified)
% ===========================================================================

%! discovery_proposals(-Proposals:list) is det.
%  Every Phase-4/D1 candidate amendment lifted into the D4a discovery schema with
%  Verdict = inconclusive (variation precedes verification). Coupling is computed
%  once over the whole candidate set so sibling dependencies are stable.
discovery_proposals(Proposals) :-
    propose_amendments(All4),
    coupling_groups(All4, Groups),
    maplist(lift_proposal(Groups), All4, Proposals).

%! discovery_candidate(-Proposal) is nondet.
%  Convenience enumerator (one proposal at a time). Recomputes coupling per call;
%  prefer discovery_proposals/1 for batch use.
discovery_candidate(Proposal) :-
    discovery_proposals(Proposals),
    member(Proposal, Proposals).

lift_proposal(Groups,
        proposed_amendment(Id, Kind, Term, Prov),
        discovery_proposal(Id, Kind, Term,
            discovery_attributes(Hypothesis, assumptions(Assumptions), dependencies(Dependencies),
                                 verification(Method, not_run, inconclusive)),
            Prov)) :-
    hypothesis_of(Kind, Term, Prov, Hypothesis),
    assumptions_of(Kind, Term, Assumptions),
    dependencies_of(Groups, Id, Kind, Term, Dependencies),
    verification_method(Kind, Prov, Method).

% --- hypothesis -----------------------------------------------------------

hypothesis_of(Kind, Term, Prov, hypothesis(Statement, Effect)) :-
    domain_of(Prov, Domain),
    format(atom(Statement),
           'adding ~q lets the engine handle the ~w regularity observed in ~w without inference',
           [Term, Kind, Domain]),
    expected_effect(Kind, Domain, Effect).

expected_effect(object_sequence,           Domain, improves(repair, Domain)).
expected_effect(process_step_precedes,     Domain, improves(repair, Domain)).
expected_effect(object_lifecycle_pattern,  Domain, improves(repair, Domain)).
expected_effect(transition_signature,      _,      improves(discovery_recall, transition_signature)).
expected_effect(pattern_mapping,           _,      improves(discovery_recall, pattern_atom)).
expected_effect(signature_tag,             _,      improves(discovery_recall, transition_signature)).
expected_effect(verb_naming,               _,      improves(discovery_recall, verb_pattern)).

% --- assumptions ----------------------------------------------------------

assumptions_of(pattern_mapping, verb_pattern(Atom, _),
        [registered(pattern_atom(Atom))]) :- !.
assumptions_of(signature_tag, signature_fundamental_pair(From, To, _),
        [registered(transition_signature(From, To))]) :- !.
assumptions_of(transition_signature, transition_signature(From, To, _),
        [registered(pattern(From)), registered(pattern(To))]) :- !.
assumptions_of(object_sequence, object_sequence(A, _, B),
        [traceable(A), traceable(B)]) :- !.
assumptions_of(process_step_precedes, process_step_precedes(_, From, To),
        [step(From), step(To)]) :- !.
assumptions_of(object_lifecycle_pattern, object_lifecycle_pattern(P, _),
        [registered(pattern_atom(P))]) :- !.
assumptions_of(verb_naming, verb_naming(Surface, Intended),
        [registered(pattern_atom(Intended)), generic_producer(Surface)]) :- !.
assumptions_of(_, _, []).

% --- dependencies (coupled-block / HGT-cassette analogue) -----------------

%! coupling_groups(+All4:list, -Groups:list) is det.
%  Groups = list of group(Verb, Ids): every proposal that concerns the SAME verb
%  (a pattern_mapping, object_lifecycle, or verb_naming for that verb) is coupled
%  — promoting a new verb needs them together (Phase-5 F2 lesson).
coupling_groups(All4, Groups) :-
    findall(Verb-Id,
            ( member(proposed_amendment(Id, Kind, Term, _), All4),
              concerned_verb(Kind, Term, Verb) ),
            Pairs),
    keysort(Pairs, Sorted),
    group_pairs_by_key(Sorted, Assoc),
    findall(group(Verb, Ids), member(Verb-Ids, Assoc), Groups).

concerned_verb(pattern_mapping,          verb_pattern(Atom, _),                Atom).
concerned_verb(object_lifecycle_pattern, object_lifecycle_pattern(Pattern, _), Pattern).
concerned_verb(verb_naming,              verb_naming(_, Intended),             Intended).

%! dependencies_of(+Groups, +Id, +Kind, +Term, -Deps:list) is det.
%  Sibling Ids in this proposal's coupling group, minus itself. Empty unless the
%  proposal concerns a verb shared by another proposal (a real cassette).
dependencies_of(Groups, Id, Kind, Term, Deps) :-
    (   concerned_verb(Kind, Term, Verb),
        memberchk(group(Verb, Ids), Groups)
    ->  exclude(==(Id), Ids, Deps)
    ;   Deps = []
    ).

% --- verification method ---------------------------------------------------

verification_method(transition_signature,     _, sandbox_benchmark(d0)).
verification_method(object_sequence,          Prov, domain_repair(Domain)) :- domain_of(Prov, Domain).
verification_method(process_step_precedes,    Prov, domain_repair(Domain)) :- domain_of(Prov, Domain).
verification_method(object_lifecycle_pattern, Prov, domain_repair(Domain)) :- domain_of(Prov, Domain).
verification_method(pattern_mapping,          _, sandbox_benchmark(d0)).
verification_method(signature_tag,            _, sandbox_benchmark(d0)).
verification_method(verb_naming,              _, sandbox_benchmark(d0)).

%! domain_of(+Provenance, -Domain) is det.
%  The observed domain carried by the provenance Source (arg 1 of every D1/Phase-4
%  source functor: observed_precedence/1, same_object_stages/2, adjacent_recurring/2,
%  observed_dataflow/2, observed_transition/1, folded_operation/1). 'corpus' when
%  the Source carries no domain (declared-spec gaps).
domain_of(provenance(Source, _, _), Domain) :-
    (   compound(Source), arg(1, Source, D), atom(D), available_process(D)
    ->  Domain = D
    ;   Domain = corpus
    ).

% ===========================================================================
% 2. DETERMINISTIC SAMPLING (per kind, seeded — mirrors the D0 harness)
% ===========================================================================

%! sample_discovery_proposals(+NPerKind:integer, -Sample:list) is det.
%  Up to NPerKind proposals of each Kind, seeded-deterministically. Keeps
%  verification (which runs shuffles per ordering proposal) bounded and stable.
sample_discovery_proposals(NPerKind, Sample) :-
    discovery_proposals(All),
    findall(Kind, distinct_kind(All, Kind), Kinds),
    foldl(sample_kind(All, NPerKind), Kinds, [], Sample).

distinct_kind(All, Kind) :-
    setof(K, Id^Term^Attrs^Prov^member(discovery_proposal(Id, K, Term, Attrs, Prov), All), Kinds),
    member(Kind, Kinds).

sample_kind(All, NPerKind, Kind, Acc, Out) :-
    include(has_kind(Kind), All, OfKind),
    seeded_take(OfKind, NPerKind, Taken),
    append(Acc, Taken, Out).

has_kind(Kind, discovery_proposal(_, Kind, _, _, _)).

seeded_take(Pool, N, Sample) :-
    discovery_proposal_seed(Seed),
    set_random(seed(Seed)),
    random_permutation(Pool, Perm),
    length(Perm, L),
    ( N >= L -> Sample = Perm
    ; length(Sample, N), append(Sample, _, Perm)
    ).

% ===========================================================================
% 3. TRANSIENT SANDBOX VERIFICATION (variation → verification)
% ===========================================================================

%! verify_discovery_proposals(+In:list, -Out:list) is det.
verify_discovery_proposals(In, Out) :-
    maplist(verify_discovery_proposal, In, Out).

%! verify_discovery_proposal(+P0, -P) is det.
%  Runs the sandbox for P0 and returns P with verification(Method, Evidence,
%  Verdict) filled. Non-destructive: every apply is transient.
verify_discovery_proposal(
        discovery_proposal(Id, Kind, Term,
            discovery_attributes(H, A, D, verification(Method, _, _)), Prov),
        discovery_proposal(Id, Kind, Term,
            discovery_attributes(H, A, D, verification(Method, Evidence, Verdict)), Prov)) :-
    ( sandbox_applicable(Kind, Term)
    ->  once(run_sandbox(Kind, Term, Method, Evidence, Verdict))
    ;   Evidence = not_applicable, Verdict = inconclusive
    ).

%! sandbox_applicable(+Kind, +Term) is semidet.
%  Only concrete, directly-assertable facts are sandbox-checkable. Proposals that
%  still need a human field (NEEDS_FUNDAMENTAL / NEEDS_TAG) or that are naming-only
%  recommendations (verb_naming) stay inconclusive — variation the environment
%  cannot yet test on its own.
sandbox_applicable(transition_signature, transition_signature(_, _, _)).
sandbox_applicable(object_sequence,      object_sequence(_, _, _)).
sandbox_applicable(process_step_precedes, process_step_precedes(_, _, _)).
sandbox_applicable(object_lifecycle_pattern, object_lifecycle_pattern(_, _)).

% --- transition_signature: sandbox_benchmark(d0) --------------------------

run_sandbox(transition_signature, transition_signature(From, To, Enc),
            sandbox_benchmark(d0), metric_delta(Before, After), Verdict) :-
    ( pair_unresolved(From, To) -> Before = 1 ; Before = 0 ),
    apply_transiently(transition_signatures:transition_signature(From, To, Enc),
        ( pair_unresolved(From, To) -> After = 1 ; After = 0 )),
    ( Before > After -> Verdict = verified ; Verdict = refuted ).

%! pair_unresolved(+From, +To) is semidet.
%  True when From→To is an observed adjacent corpus transition with NO generic
%  registry signature — exactly the gap a transition_signature proposal claims to
%  close. After the signature is applied this fails, so the metric drops 1→0.
pair_unresolved(From, To) :-
    \+ transition_signatures:transition_signature(From, To, _),
    once(amendment_proposer:observed_unresolved_transition(_, _, _, From, To, _)).

% --- ordering / lifecycle: domain_repair(Domain) --------------------------

run_sandbox(Kind, Term, domain_repair(Domain), Evidence, Verdict) :-
    ( ordering_contradiction(Kind, Term, Reverse)
    ->  Evidence = cycle(Reverse), Verdict = refuted
    ;   domain_repair_metric_available(Domain)
    ->  domain_violations(Domain, Before),
        sandbox_term(Kind, Term, MTerm),
        apply_transiently(MTerm, domain_violations(Domain, After)),
        Evidence = metric_delta(Before, After),
        ( After =< Before -> Verdict = verified ; Verdict = refuted )
    ;   Evidence = no_metric(Domain), Verdict = inconclusive
    ).

%! ordering_contradiction(+Kind, +Term, -Reverse) is semidet.
%  The proposed ordering edge contradicts an existing effective edge (a 2-cycle):
%  the surest sign of a spurious variation, refuted without running shuffles.
ordering_contradiction(object_sequence, object_sequence(A, before, B),
                       object_sequence(B, before, A)) :-
    process_model:effective_object_sequence(B, before, A).
ordering_contradiction(process_step_precedes, process_step_precedes(Domain, From, To),
                       process_step_precedes(Domain, To, From)) :-
    process_model:effective_step_precedes(Domain, To, From).

%! sandbox_term(+Kind, +Term, -ModuleQualifiedTerm) is det.
%  The live clause a proposed Term maps to. object_lifecycle proposals are /2
%  shorthand; the live fact is /3, so a transient synthetic Description is added.
sandbox_term(object_sequence, object_sequence(A, R, B),
             process_model:object_sequence(A, R, B)).
sandbox_term(process_step_precedes, process_step_precedes(D, F, T),
             process_model:process_step_precedes(D, F, T)).
sandbox_term(object_lifecycle_pattern, object_lifecycle_pattern(P, S),
             process_model:object_lifecycle_pattern(P, S, 'sandbox verification (transient)')).

domain_repair_metric_available(Domain) :-
    Domain \== corpus,
    available_process(Domain).

%! domain_violations(+Domain, -Total) is det.
%  Sum, over the fixed sandbox seeds, of pairwise ordering-violations between the
%  authored ground truth and what repair_process/2 reconstructs from a seeded
%  shuffle. This is the self-contained domain_repair metric the sandbox compares
%  before vs after the transient apply (no dependency on the test harness).
domain_violations(Domain, Total) :-
    process_actions(Domain, GT),
    action_ids(GT, GTids),
    sandbox_shuffle_seeds(Seeds),
    findall(V,
            ( member(Seed, Seeds),
              set_random(seed(Seed)),
              random_permutation(GT, Shuffled),
              repair_process(Shuffled, Repaired),
              action_ids(Repaired, RIds0),
              include(in_ids(GTids), RIds0, RIds),
              pairwise_inversions(GTids, RIds, V) ),
            Vs),
    sum_list(Vs, Total).

action_ids(Actions, Ids) :-
    findall(Id, member(action(Id, _, _, _, _, _, _), Actions), Ids).

in_ids(Ids, Id) :- memberchk(Id, Ids).

%! pairwise_inversions(+GTids, +RIds, -N) is det.
%  Count of ordered id pairs (A before B in GT) that appear reversed in RIds —
%  the Kendall-style ordering-violation count, restricted to ids present in both.
pairwise_inversions(GTids, RIds, N) :-
    aggregate_all(count,
        ( nth0(I, GTids, A), nth0(J, GTids, B), I < J,
          nth0(RA, RIds, A), nth0(RB, RIds, B), RA > RB ),
        N).

%! apply_transiently(+ModuleQualifiedTerm, :Goal) is det.
%  Assert the fact, run Goal, retract the fact — guaranteed restoration even if
%  Goal throws (the non-destructive-selection invariant).
apply_transiently(Module:Term, Goal) :-
    functor(Term, Name, Arity),
    dynamic(Module:Name/Arity),
    setup_call_cleanup(
        assertz(Module:Term),
        once(Goal),
        retract(Module:Term)
    ).

% ===========================================================================
% 4. SELECTION (present only verified) + non-destructive snapshot
% ===========================================================================

%! verified_discovery_proposals(+NPerKind, -Verified:list) is det.
%  Sample, sandbox-verify, keep only Verdict = verified. The "selection" step of
%  variation → verification → selection.
verified_discovery_proposals(NPerKind, Verified) :-
    sample_discovery_proposals(NPerKind, Sample),
    verify_discovery_proposals(Sample, Checked),
    include(is_verified, Checked, Verified).

is_verified(discovery_proposal(_, _, _,
        discovery_attributes(_, _, _, verification(_, _, verified)), _)).

%! discovery_snapshot(-Snapshot) is det.
%  Clause counts of every predicate the sandbox can transiently assert. Identical
%  before and after verification (enforced by tests/test_discovery_proposals.pl).
%  Call warm_corpus/0 first: the process-library ordering hooks load lazily on the
%  first process_actions/2 call, so a snapshot taken before warming under-counts.
discovery_snapshot(counts(TS, OS, OL, SP)) :-
    count(transition_signatures:transition_signature(_, _, _), TS),
    count(process_model:object_sequence(_, _, _), OS3),
    count(process_model:object_sequence(_, _, _, _), OS4),
    OS is OS3 + OS4,
    count(process_model:object_lifecycle_pattern(_, _, _), OL),
    count(process_model:process_step_precedes(_, _, _), SP3),
    count(process_model:process_step_precedes(_, _, _, _), SP4),
    SP is SP3 + SP4.

count(Goal, N) :- aggregate_all(count, Goal, N).

%! warm_corpus is det.
%  Force every registered process's lazy ordering/lifecycle hooks to load, so a
%  subsequent discovery_snapshot/1 reflects the full live ontology (mirrors the
%  D0 harness warm_corpus). Idempotent.
warm_corpus :-
    forall(available_process(D), ignore(process_actions(D, _))).

% ===========================================================================
% 5. WRITER — appends VERIFIED proposals to the human-review file (idempotent)
% ===========================================================================

%! write_verified_discovery_proposals(+NPerKind) is det.
write_verified_discovery_proposals(NPerKind) :-
    discovery_proposals_file(File),
    write_verified_discovery_proposals(NPerKind, File).

%! write_verified_discovery_proposals(+NPerKind, +File) is det.
%  Appends each verified discovery_proposal/5 not already in File (by Id). Never
%  asserts into the live ontology.
write_verified_discovery_proposals(NPerKind, File) :-
    verified_discovery_proposals(NPerKind, Verified),
    file_proposal_ids(File, ExistingIds),
    include(proposal_not_in(ExistingIds), Verified, New),
    (   New == []
    ->  true
    ;   setup_call_cleanup(
            open(File, append, Stream),
            forall(member(P, New), format(Stream, '~q.~n', [P])),
            close(Stream)
        )
    ).

proposal_not_in(Ids, discovery_proposal(Id, _, _, _, _)) :- \+ memberchk(Id, Ids).

file_proposal_ids(File, Ids) :-
    (   exists_file(File)
    ->  setup_call_cleanup(open(File, read, Stream),
                           read_proposal_ids(Stream, Ids),
                           close(Stream))
    ;   Ids = []
    ).

read_proposal_ids(Stream, Ids) :-
    read_term(Stream, Term, []),
    (   Term == end_of_file
    ->  Ids = []
    ;   ( Term = discovery_proposal(Id, _, _, _, _) -> Ids = [Id|Rest] ; Ids = Rest ),
        read_proposal_ids(Stream, Rest)
    ).

% ===========================================================================
% 6. REPORTING
% ===========================================================================

%! print_discovery_proposals is det.
print_discovery_proposals :-
    discovery_proposals(All),
    length(All, Total),
    format('--- DISCOVERY PROPOSALS (~w, unverified) ---~n', [Total]),
    forall(member(discovery_proposal(Id, Kind, Term,
                   discovery_attributes(hypothesis(_, Effect), _, dependencies(Deps), _), _), All),
           format('  [~w] ~w: ~q  effect=~q deps=~q~n', [Id, Kind, Term, Effect, Deps])),
    writeln('--- END DISCOVERY PROPOSALS ---').

%! print_verified_discovery_proposals(+NPerKind) is det.
print_verified_discovery_proposals(NPerKind) :-
    sample_discovery_proposals(NPerKind, Sample),
    verify_discovery_proposals(Sample, Checked),
    length(Sample, NS),
    include(is_verified, Checked, Verified),
    length(Verified, NV),
    format('--- VERIFIED DISCOVERY PROPOSALS (~w/~w sampled verified) ---~n', [NV, NS]),
    forall(member(discovery_proposal(Id, Kind, Term,
                   discovery_attributes(_, _, _, verification(Method, Evidence, verified)), _),
                  Checked),
           format('  [~w] ~w: ~q~n      via ~q ~q~n', [Id, Kind, Term, Method, Evidence])),
    writeln('--- END VERIFIED DISCOVERY PROPOSALS ---').

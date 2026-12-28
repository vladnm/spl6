% test_discovery_proposals.pl
%
% Discovery Phase — D2: discovery attributes first-class + transient sandbox
% verification (docs/sempl_next_steps.md "Discovery Phase Plan", phase D2).
%
% Validates src/discovery_proposal.pl against the D4a schema invariants
% (docs/discovery_antibiotic_case.md §5.2):
%   - variation precedes verification (proposals start inconclusive);
%   - non-destructive selection (live snapshot identical before/after a verify);
%   - directedness + well-formed discovery_attributes/4;
%   - coupled promotion (dependencies are real same-verb siblings);
%   - the sandbox actually DISCRIMINATES (a contradictory ordering edge is
%     refuted; a genuine transition_signature is verified);
%   - the writer is idempotent and asserts nothing into the live ontology.
%
% Usage:
%   ?- [tests/test_discovery_proposals].
%   ?- run_discovery_proposals_tests.

:- module(test_discovery_proposals, [run_discovery_proposals_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit)).
:- use_module(library(lists)).

:- use_module(sempl(discovery_proposal)).
:- use_module(sempl(process_model), []).   % effective_object_sequence/3 (qualified)

run_discovery_proposals_tests :- run_tests(discovery_proposals).

:- begin_tests(discovery_proposals).

% --- Schema + variation-precedes-verification -----------------------------

% Every lifted proposal is well-formed and starts inconclusive (the proposer
% never self-certifies; only the sandbox may set a verdict).
test(variation_precedes_verification) :-
    discovery_proposals(All),
    assertion(All \== []),
    forall(member(P, All),
           ( P = discovery_proposal(_Id, _Kind, _Term,
                     discovery_attributes(hypothesis(_, _),
                                          assumptions(As),
                                          dependencies(Ds),
                                          verification(_Method, not_run, inconclusive)),
                     provenance(_, _, _)),
             is_list(As), is_list(Ds) )).

% Directedness: every hypothesis ExpectedEffect names a concrete target.
test(hypothesis_effect_is_directed) :-
    discovery_proposals(All),
    forall(member(discovery_proposal(_, _, _,
                   discovery_attributes(hypothesis(_, Effect), _, _, _), _), All),
           assertion(memberchk(Effect, [improves(repair, _),
                                        improves(discovery_recall, _)]))).

% --- Coupled promotion (dependencies are real same-verb siblings) ---------

test(dependencies_are_consistent_siblings) :-
    discovery_proposals(All),
    findall(Id, member(discovery_proposal(Id, _, _, _, _), All), AllIds),
    forall(( member(discovery_proposal(Id, _, _,
                     discovery_attributes(_, _, dependencies(Ds), _), _), All),
             member(Sib, Ds) ),
           ( assertion(Sib \== Id),
             assertion(memberchk(Sib, AllIds)) )).

% --- Non-destructive selection (the D0 zero-live-mutation invariant) ------

test(verification_is_non_destructive) :-
    warm_corpus,
    discovery_snapshot(Before),
    verified_discovery_proposals(2, _Verified),
    discovery_snapshot(After),
    assertion(Before == After).

% A single transient apply also leaves the snapshot unchanged.
test(single_verify_is_non_destructive) :-
    warm_corpus,
    discovery_snapshot(Before),
    once(( discovery_proposals(All),
           member(P0, All),
           P0 = discovery_proposal(_, object_lifecycle_pattern, _, _, _) )),
    verify_discovery_proposal(P0, _),
    discovery_snapshot(After),
    assertion(Before == After).

% --- The sandbox DISCRIMINATES --------------------------------------------

% A proposed ordering edge that reverses an existing effective edge is a 2-cycle:
% the sandbox must refute it without even running the metric.
test(contradictory_ordering_is_refuted) :-
    once(process_model:effective_object_sequence(A, before, B)),
    P0 = discovery_proposal(test_contra, object_sequence,
            object_sequence(B, before, A),
            discovery_attributes(hypothesis('contradiction probe', improves(repair, corpus)),
                                 assumptions([]), dependencies([]),
                                 verification(domain_repair(sales), not_run, inconclusive)),
            provenance(observed_precedence(sales), object_sequence_gap(B, A), 'test fixture')),
    verify_discovery_proposal(P0, P),
    P = discovery_proposal(_, _, _,
            discovery_attributes(_, _, _, verification(_, Evidence, Verdict)), _),
    assertion(Verdict == refuted),
    assertion(Evidence = cycle(_)).

% A genuine transition_signature proposal resolves the observed-unresolved pair
% it claims to cover: the d0 metric drops 1 -> 0 and the verdict is verified.
test(transition_signature_verifies, condition(has_transition_signature_candidate)) :-
    once(( discovery_proposals(All),
           member(P0, All),
           P0 = discovery_proposal(_, transition_signature, _, _, _) )),
    verify_discovery_proposal(P0, P),
    P = discovery_proposal(_, _, _,
            discovery_attributes(_, _, _, verification(sandbox_benchmark(d0), Evidence, Verdict)), _),
    assertion(Verdict == verified),
    assertion(Evidence == metric_delta(1, 0)).

% verb_naming proposals are naming-only recommendations the environment cannot
% test by itself, so they stay inconclusive (not refuted).
test(verb_naming_stays_inconclusive, condition(has_verb_naming_candidate)) :-
    once(( discovery_proposals(All),
           member(P0, All),
           P0 = discovery_proposal(_, verb_naming, _, _, _) )),
    verify_discovery_proposal(P0, P),
    P = discovery_proposal(_, _, _,
            discovery_attributes(_, _, _, verification(_, Evidence, Verdict)), _),
    assertion(Verdict == inconclusive),
    assertion(Evidence == not_applicable).

% --- Writer: idempotent + asserts nothing live ----------------------------

test(writer_is_idempotent_and_non_destructive) :-
    warm_corpus,
    discovery_snapshot(Before),
    tmp_file_stream(text, Tmp, S0), close(S0),
    write_verified_discovery_proposals(2, Tmp),
    file_proposal_count(Tmp, N1),
    write_verified_discovery_proposals(2, Tmp),   % second write: no new facts
    file_proposal_count(Tmp, N2),
    discovery_snapshot(After),
    catch(delete_file(Tmp), _, true),
    assertion(N1 == N2),
    assertion(Before == After).

:- end_tests(discovery_proposals).

% --- helpers ---------------------------------------------------------------

has_transition_signature_candidate :-
    discovery_proposals(All),
    once(( member(discovery_proposal(_, transition_signature, _, _, _), All) )).

has_verb_naming_candidate :-
    discovery_proposals(All),
    once(( member(discovery_proposal(_, verb_naming, _, _, _), All) )).

file_proposal_count(File, N) :-
    setup_call_cleanup(
        open(File, read, S),
        count_proposals(S, 0, N),
        close(S)).

count_proposals(S, Acc, N) :-
    read_term(S, T, []),
    ( T == end_of_file
    ->  N = Acc
    ;   ( T = discovery_proposal(_, _, _, _, _) -> Acc1 is Acc + 1 ; Acc1 = Acc ),
        count_proposals(S, Acc1, N)
    ).

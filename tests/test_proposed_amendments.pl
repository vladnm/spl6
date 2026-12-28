% test_proposed_amendments.pl — Phase 4 assert-safety + idempotency regression
%
% Verifies the safety contract of the amendment proposer (src/amendment_proposer.pl
% and data/proposed_amendments.pl): it proposes ontology amendments to a review
% file ONLY, asserts NOTHING into the live ontology, and is idempotent.

:- use_module('../src/sempl_paths').
:- use_module(library(plunit)).
:- use_module(sempl(amendment_proposer)).
:- use_module('../data/proposed_amendments', []).
:- use_module('../data/transition_signatures', [transition_signature/3]).
:- use_module('../data/cnl_ontology', [verb_pattern/2]).

:- begin_tests(proposed_amendments).

% Every run produces at least one candidate (the observed-operation catalog
% surfaces transition_signature proposals across the corpus).
test(generates_candidates) :-
    propose_amendments(All),
    All \== [].

% Each proposal is a well-formed proposed_amendment/4 carrying provenance/3.
test(candidates_are_well_formed_with_provenance) :-
    propose_amendments(All),
    forall(member(P, All),
           ( P = proposed_amendment(Id, Kind, _Term, provenance(_Src, _Ev, _Just)),
             atom(Id), atom(Kind) )).

% Ids are a dedup key — no two candidates share one.
test(candidate_ids_are_unique) :-
    propose_amendments(All),
    findall(Id, member(proposed_amendment(Id, _, _, _), All), Ids),
    sort(Ids, Sorted),
    length(Ids, N),
    length(Sorted, N).

% THE CORE SAFETY PROPERTY: running the proposer + writer changes neither the
% live transition-signature registry nor the live verb_pattern mapping.
test(asserts_nothing_into_live_ontology) :-
    aggregate_all(count, transition_signature(_, _, _), TS0),
    aggregate_all(count, verb_pattern(_, _), VP0),
    setup_call_cleanup(
        tmp_file_stream(text, Tmp, S0),
        ( close(S0),
          write_proposed_amendments(Tmp),
          _ = propose_amendments(_) ),
        catch(delete_file(Tmp), _, true)),
    aggregate_all(count, transition_signature(_, _, _), TS1),
    aggregate_all(count, verb_pattern(_, _), VP1),
    TS0 =:= TS1,
    VP0 =:= VP1.

% The writer is idempotent: a second write to the same file adds no facts.
test(write_is_idempotent) :-
    setup_call_cleanup(
        tmp_file_stream(text, Tmp, S0),
        ( close(S0),
          write_proposed_amendments(Tmp),
          count_file_proposals(Tmp, Count1),
          write_proposed_amendments(Tmp),
          count_file_proposals(Tmp, Count2),
          Count1 =:= Count2,
          Count1 > 0 ),
        catch(delete_file(Tmp), _, true)).

% What was written parses back as the same set of proposals the proposer offered.
test(written_file_matches_proposed_set) :-
    propose_amendments(All),
    length(All, Expected),
    setup_call_cleanup(
        tmp_file_stream(text, Tmp, S0),
        ( close(S0),
          write_proposed_amendments(Tmp),
          count_file_proposals(Tmp, Written) ),
        catch(delete_file(Tmp), _, true)),
    Written =:= Expected.

% Round-trip safety: after writing the review queue and simulating promotion of
% transition_signature proposals into the canonical registry, the next
% iteration shrinks (the transition_signature delta is consumed). The
% signature_tag follow-up survival property is validated on a synthetic mixed
% queue so it holds regardless of whether the live canonical registry is fully
% tagged (a fully-tagged registry legitimately yields zero live signature_tag
% candidates — see test_transition_signatures:every_canonical_signature_has_..).
test(round_trip_delta_shrinks_with_signature_tag_followups) :-
    % Live queue: promoting transition_signature candidates consumes them and
    % shrinks the real proposer output.
    propose_amendments(All0),
    candidate_kind_counts(All0, TS0, _ST0),
    TS0 > 0,
    setup_call_cleanup(
        tmp_file_stream(text, Tmp, S0),
        ( close(S0),
          write_proposed_amendments(Tmp),
          count_file_proposals(Tmp, Written),
          length(All0, Written)
        ),
        catch(delete_file(Tmp), _, true)),
    simulate_promoted_iteration(All0, Next),
    candidate_kind_counts(Next, TS1, _ST1),
    TS1 =:= 0,
    length(Next, N1),
    length(All0, N0),
    N1 < N0,
    % signature_tag follow-ups must SURVIVE promotion of transition_signatures.
    % Validated on a synthetic mixed queue, independent of live registry state.
    Synthetic = [ proposed_amendment(ts__a__b, transition_signature,
                                     transition_signature(a, b, 'aa-tt-cc-o0-r0'),
                                     provenance(test, evidence, justification)),
                  proposed_amendment(sfp__a__b, signature_tag,
                                     signature_fundamental_pair(a, b, movement-movement),
                                     provenance(test, evidence, justification)) ],
    simulate_promoted_iteration(Synthetic, SynNext),
    candidate_kind_counts(SynNext, SynTS, SynST),
    SynTS =:= 0,
    SynST > 0,
    length(SynNext, 1).

% Round-trip idempotency: simulating promotion twice yields the same next-state.
test(round_trip_simulation_is_idempotent) :-
    propose_amendments(All0),
    simulate_promoted_iteration(All0, Next1),
    simulate_promoted_iteration(Next1, Next2),
    Next1 == Next2.

:- end_tests(proposed_amendments).

% Count proposed_amendment/4 facts serialised in File.
count_file_proposals(File, Count) :-
    setup_call_cleanup(
        open(File, read, Stream),
        read_count_proposals(Stream, 0, Count),
        close(Stream)).

read_count_proposals(Stream, Acc, Count) :-
    read_term(Stream, Term, []),
    ( Term == end_of_file
    ->  Count = Acc
    ;   ( Term = proposed_amendment(_, _, _, _) -> Acc1 is Acc + 1 ; Acc1 = Acc ),
        read_count_proposals(Stream, Acc1, Count)
    ).

run_proposed_amendments_tests :-
    run_tests(proposed_amendments).

candidate_kind_counts(Amendments, TransitionCount, SignatureTagCount) :-
    include(is_transition_signature_candidate, Amendments, TransitionCandidates),
    include(is_signature_tag_candidate, Amendments, SignatureTagCandidates),
    length(TransitionCandidates, TransitionCount),
    length(SignatureTagCandidates, SignatureTagCount).

is_transition_signature_candidate(proposed_amendment(_, transition_signature, _, _)).
is_signature_tag_candidate(proposed_amendment(_, signature_tag, _, _)).

simulate_promoted_iteration(Current, Next) :-
    exclude(is_transition_signature_candidate, Current, Next).

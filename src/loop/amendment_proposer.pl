% amendment_proposer.pl — Engine-proposed ontology amendments (human-review only)
%
% Phase 4 of docs/self_maintenance_plan.md. This module closes the documented-but-
% unbuilt "Introspection Layer → self-sustainability" gap: it lets the engine
% PROPOSE amendments to its own ontology, written as reviewable terms to
% data/proposed_amendments.pl, and NEVER auto-applies them.
%
% SAFETY CONTRACT (see also the header of data/proposed_amendments.pl):
%   - This module asserts NOTHING into the live ontology. The ONLY side effect is
%     appending proposed_amendment/4 facts to the review file.
%   - write_proposed_amendments/0,1 is idempotent: candidates already present in
%     the review file (by stable Id) are not re-written.
%   - Every proposal carries provenance(Source, Evidence, Justification).
% This is the SEMPL governance layer over Prolog's raw assert/retract (§2): a
% consistency-checked, provenance-bearing, human-gated change process — not blind
% self-modification.
%
% TWO SIGNAL SOURCES
%   (A) Declared-spec gaps — self_inspect:spec_gap_report/1. Sees only gaps WITHIN
%       the vocabulary already declared in patterns.pl / cnl_ontology.pl /
%       transition_signatures.pl:
%         - missing_pattern_mapping(Atom)  → pattern_mapping proposal
%         - unmatched_signature(From, To)  → signature_tag proposal
%   (B) Observed-operation catalog — adjacent transitions in the actual corpus
%       (repaired actions per registered process). This is the Finding-F2 signal:
%       it is grounded in what the engine OBSERVABLY does, so it can surface
%       pattern-pairs the engine actually exercises but has no generic
%       transition_signature/3 for — a class invisible to spec_gap_report. Each
%       such pair yields a transition_signature proposal whose Encoding is
%       inferred from the observed slot continuity.
%
%   (C) Structural-parameter gaps (Discovery D1) — self_inspect's structural
%       detectors read ordering/lifecycle regularities from the AUTHORED corpus
%       (object handoffs, same-object stage chains, fresh-object creation) and
%       gate them by the absence of the matching coverage fact:
%         - object_sequence_gap(A, B)      → object_sequence proposal
%         - step_precedes_gap(D, From, To) → process_step_precedes proposal
%         - lifecycle_gap(P, creation)     → object_lifecycle_pattern proposal
%   (D) Verb-naming (Discovery D1, closes Finding F2) — folded_operation/5 names a
%       step that uses a GENERIC producer verb while its object name evidences a
%       more specific intended verb already in patterns.pl (e.g. the residual
%       generate→review_decision fold), yielding a verb_naming proposal.
%
% F2 STATUS (updated by Discovery D1): the once-flagged blind spot — naming the
% *missing/folded verbs* themselves — is now addressed by signal (D). The verb is
% recovered from the artifact name the generic producer leaves behind, an
% observed-operation→intended-verb signal the proposer previously lacked. All
% four signals remain proposal-only: nothing is asserted into the live ontology.

:- module(amendment_proposer, [
    candidate_amendment/1,          % -Amendment
    propose_amendments/1,           % -Amendments:list
    new_amendments/1,               % -Amendments:list (not yet in review file)
    write_proposed_amendments/0,
    write_proposed_amendments/1,    % +File
    print_proposed_amendments/0,
    append_proposed_amendments_to_session/1   % +LogFile
]).
:- use_module('../sempl_paths').

:- use_module(sempl(self_inspect), [missing_pattern_mapping/1, unmatched_signature/2,
        object_sequence_gap/3, step_precedes_gap/4, lifecycle_gap/3,
        folded_operation/5]).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl_data(transition_signatures), [
        transition_signature/3,
        transition_signature_for_actions/3
   ]).
:- use_module(library(lists)).

% The review queue (data/proposed_amendments.pl) is read OPTIONALLY and never
% imported: existing_proposal_ids/1 dedups against it only when it happens to be
% loaded. Declaring it dynamic here tells the analyzer the module-qualified
% predicate exists (it simply fails with no clauses when the file is not loaded),
% which keeps the "empty if not loaded" semantics without a stale-reference warning.
:- dynamic proposed_amendments:proposed_amendment/4.

:- discontiguous candidate_amendment/1.

% Default review-file location.
proposed_amendments_file(F) :- sempl_path('data/proposed_amendments.pl', F).

% ===========================================================================
% Candidate enumeration (PURE — no side effects, asserts nothing)
% ===========================================================================

%! candidate_amendment(-Amendment) is nondet.
%  Enumerates candidate amendments from both signal sources. Each Amendment is
%  proposed_amendment(Id, Kind, Term, provenance(Source, Evidence, Justification)).

% --- Signal A: declared-spec gaps (spec_gap_report components) ---

% A pattern atom registered in patterns.pl with no verb_pattern/2 fundamental.
candidate_amendment(proposed_amendment(Id, pattern_mapping,
        verb_pattern(Atom, 'NEEDS_FUNDAMENTAL'),
        provenance(spec_gap_report,
                   missing_pattern_mapping(Atom),
                   'registered pattern atom has no verb_pattern/2 fundamental mapping'))) :-
    missing_pattern_mapping(Atom),
    format(atom(Id), 'pm__~w', [Atom]).

% A transition_signature/3 with no signature_fundamental_pair/3 classification.
candidate_amendment(proposed_amendment(Id, signature_tag,
        signature_fundamental_pair(From, To, 'NEEDS_TAG'),
        provenance(spec_gap_report,
                   unmatched_signature(From, To),
                   'transition signature has no signature_fundamental_pair/3 classification'))) :-
    unmatched_signature(From, To),
    format(atom(Id), 'sfp__~w__~w', [From, To]).

% --- Signal B: observed-operation catalog (corpus adjacent transitions) ---

% An adjacent corpus transition From→To that has NO generic transition_signature/3
% but whose observed slot continuity yields a non-trivial inferred encoding.
candidate_amendment(proposed_amendment(Id, transition_signature,
        transition_signature(From, To, Encoding),
        provenance(observed_transition(Domain),
                   transition(FromId, ToId, From, To),
                   'adjacent corpus transition with no generic transition_signature/3; encoding inferred from observed slot continuity'))) :-
    observed_unresolved_transition(Domain, FromId, ToId, From, To, Encoding),
    format(atom(Id), 'ts__~w__~w', [From, To]).

%! observed_unresolved_transition(-Domain, -FromId, -ToId, -From, -To, -Encoding) is nondet.
%  An adjacent (post-repair) action pair in some registered process whose pattern
%  pair has no generic registry signature, but for which a non-trivial slot-flow
%  encoding can be inferred from the concrete actions.
observed_unresolved_transition(Domain, FromId, ToId, From, To, Encoding) :-
    available_process(Domain),
    process_actions(Domain, Actions),
    repair_process(Actions, Repaired),
    adjacent_pair(Repaired, FromAction, ToAction),
    FromAction = action(FromId, From, _, _, _, _, _),
    ToAction   = action(ToId,   To,   _, _, _, _, _),
    \+ transition_signature(From, To, _),          % no generic registry entry
    transition_signature_for_actions(FromAction, ToAction, Encoding),
    non_trivial_encoding(Encoding).

adjacent_pair([A, B|_], A, B).
adjacent_pair([_|Rest], A, B) :-
    adjacent_pair(Rest, A, B).

% --- Signal C: structural-parameter gaps (Discovery D1) ---

% An observed object handoff A->B (consecutive Object slots, or B's step holding
% A as its Aux source) consistent in direction, with no effective_object_sequence.
candidate_amendment(proposed_amendment(Id, object_sequence,
        object_sequence(A, before, B),
        provenance(Source,
                   object_sequence_gap(A, B),
                   'observed object handoff (adjacency or Aux-holder dataflow) with no effective_object_sequence/3'))) :-
    object_sequence_gap(A, B, Source),
    format(atom(Id), 'os__~w__~w', [A, B]).

% Consecutive same-object stage steps with no effective_step_precedes — the
% multi-stage ordering object_sequence structurally cannot express.
candidate_amendment(proposed_amendment(Id, process_step_precedes,
        process_step_precedes(Domain, From, To),
        provenance(Source,
                   step_precedes_gap(Domain, From, To),
                   'consecutive same-object stage steps with no effective_step_precedes/3'))) :-
    step_precedes_gap(Domain, From, To, Source),
    format(atom(Id), 'sp__~w__~w__~w', [Domain, From, To]).

% A corpus verb whose representative action produces a FRESH object but carries no
% object_lifecycle_pattern/3 tag (conservative, creation-only).
candidate_amendment(proposed_amendment(Id, object_lifecycle_pattern,
        object_lifecycle_pattern(Pattern, Stage),
        provenance(Source,
                   lifecycle_gap(Pattern, Stage),
                   'corpus verb produces a fresh object but has no object_lifecycle_pattern/3 tag'))) :-
    lifecycle_gap(Pattern, Stage, Source),
    format(atom(Id), 'ol__~w', [Pattern]).

% --- Signal D: verb-naming (closes Finding F2) ---

% A generic producer verb (generate/modify/process/handle) whose object name
% evidences a more specific intended verb already registered as a pattern atom.
candidate_amendment(proposed_amendment(Id, verb_naming,
        verb_naming(Surface, Intended),
        provenance(folded_operation(Domain),
                   folded_operation(StepId, Surface, Intended, Object),
                   'generic producer verb hides a more specific intended verb evidenced by the object name'))) :-
    folded_operation(StepId, Domain, Surface, Intended, artifact_evidence(Object)),
    format(atom(Id), 'vn__~w__~w', [Surface, Intended]).

%! non_trivial_encoding(+Encoding:atom) is semidet.
%  True when the slot-flow encoding carries at least one real continuation.
%  Encoding is dash-separated <src><tgt> pairs (e.g. 'a0-t0-cc-oa-r0'); the first
%  char of a pair is the source slot letter, the second is either a target slot
%  letter (a/t/c/o/r) or '0' (no continuation). A pair carries a real
%  continuation iff its SECOND char is a slot letter, so the all-zero signature
%  'a0-t0-c0-o0-r0' is correctly rejected.
non_trivial_encoding(Encoding) :-
    atomic_list_concat(Pairs, '-', Encoding),
    member(Pair, Pairs),
    atom_chars(Pair, [_Src, Tgt|_]),
    memberchk(Tgt, [a, t, c, o, r]).

% ===========================================================================
% Aggregation
% ===========================================================================

%! propose_amendments(-Amendments:list) is det.
%  All candidate amendments, de-duplicated by Id (first wins), sorted by Id.
propose_amendments(Amendments) :-
    findall(A, candidate_amendment(A), Raw),
    dedup_by_id(Raw, Amendments).

dedup_by_id(Raw, Unique) :-
    dedup_by_id(Raw, [], Unique).
dedup_by_id([], _, []).
dedup_by_id([A|Rest], Seen, Out) :-
    A = proposed_amendment(Id, _, _, _),
    ( memberchk(Id, Seen)
    ->  Out = More, Seen1 = Seen
    ;   Out = [A|More], Seen1 = [Id|Seen]
    ),
    dedup_by_id(Rest, Seen1, More).

%! new_amendments(-Amendments:list) is det.
%  Candidate amendments whose Id is not already present in the review file.
new_amendments(New) :-
    propose_amendments(All),
    existing_proposal_ids(Existing),
    exclude([proposed_amendment(Id, _, _, _)]>>memberchk(Id, Existing), All, New).

%! existing_proposal_ids(-Ids:list) is det.
%  Ids of proposals already recorded in data/proposed_amendments.pl. Reads the
%  loaded proposed_amendments module (loaded read-only); empty if not loaded.
existing_proposal_ids(Ids) :-
    findall(Id,
            catch(proposed_amendments:proposed_amendment(Id, _, _, _), _, fail),
            Ids).

% ===========================================================================
% Idempotent writer — appends NEW proposals to the review file ONLY.
% Asserts nothing into the live ontology.
% ===========================================================================

%! write_proposed_amendments is det.
write_proposed_amendments :-
    proposed_amendments_file(File),
    write_proposed_amendments(File).

%! write_proposed_amendments(+File:atom) is det.
%  Appends every NEW candidate (not already in File by Id) as a
%  proposed_amendment/4 fact. Idempotent: a second call with no new candidates
%  writes nothing. Never asserts into the live ontology.
write_proposed_amendments(File) :-
    file_proposal_ids(File, ExistingIds),
    propose_amendments(All),
    exclude([proposed_amendment(Id, _, _, _)]>>memberchk(Id, ExistingIds), All, New),
    (   New == []
    ->  true
    ;   setup_call_cleanup(
            open(File, append, Stream),
            forall(member(Amendment, New), write_amendment_fact(Stream, Amendment)),
            close(Stream)
        )
    ).

%! file_proposal_ids(+File:atom, -Ids:list) is det.
%  Reads the Ids already serialised in File (independent of whether the module is
%  loaded), so the writer dedups against the file on disk.
file_proposal_ids(File, Ids) :-
    (   exists_file(File)
    ->  setup_call_cleanup(
            open(File, read, Stream),
            read_proposal_ids(Stream, Ids),
            close(Stream)
        )
    ;   Ids = []
    ).

read_proposal_ids(Stream, Ids) :-
    read_term(Stream, Term, []),
    (   Term == end_of_file
    ->  Ids = []
    ;   ( Term = proposed_amendment(Id, _, _, _)
        ->  Ids = [Id|Rest]
        ;   Ids = Rest
        ),
        read_proposal_ids(Stream, Rest)
    ).

write_amendment_fact(Stream, proposed_amendment(Id, Kind, Term, Provenance)) :-
    format(Stream, '~q.~n', [proposed_amendment(Id, Kind, Term, Provenance)]).

% ===========================================================================
% Reporting
% ===========================================================================

%! print_proposed_amendments is det.
print_proposed_amendments :-
    propose_amendments(All),
    length(All, Total),
    new_amendments(New),
    length(New, NewCount),
    format('--- PROPOSED AMENDMENTS (~w total, ~w new) ---~n', [Total, NewCount]),
    forall(member(proposed_amendment(Id, Kind, Term, provenance(Src, _, Just)), All),
           format('  [~w] ~w: ~q~n      (from ~w: ~w)~n', [Id, Kind, Term, Src, Just])),
    writeln('--- END PROPOSED AMENDMENTS ---').

%! append_proposed_amendments_to_session(+LogFile:atom) is det.
%  Session-end hook mirroring self_inspect:append_spec_gaps_to_session/1: appends
%  a --- PROPOSED AMENDMENTS --- section to the session log when candidates exist.
append_proposed_amendments_to_session(LogFile) :-
    propose_amendments(All),
    (   All == []
    ->  true
    ;   setup_call_cleanup(
            open(LogFile, append, Stream),
            write_session_amendments(Stream, All),
            close(Stream)
        )
    ).

write_session_amendments(Stream, All) :-
    length(All, Total),
    format(Stream, '~n--- PROPOSED AMENDMENTS (~w) ---~n', [Total]),
    forall(member(proposed_amendment(Id, Kind, Term, provenance(Src, _, Just)), All),
           format(Stream, '  [~w] ~w: ~q  (from ~w: ~w)~n', [Id, Kind, Term, Src, Just])),
    format(Stream, '--- END PROPOSED AMENDMENTS ---~n', []).

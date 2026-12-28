% self_inspect.pl — CNL Ontology introspection layer
%
% Allows the engine to query its own specification at runtime.
% Identifies gaps between data/patterns.pl, data/cnl_ontology.pl,
% data/transition_signatures.pl, and the process library corpus.
%
% Exported predicates:
%   missing_pattern_mapping/1   — pattern atoms in patterns.pl not in ontology
%   unmatched_signature/2       — transition pairs with no fundamental-pair tag
%   uncovered_fundamental/1     — fundamental patterns absent from process library
%   spec_gap_report/1           — collect all gaps into a single structured term
%   print_spec_gap_report/0     — human-readable gap report to stdout
%   append_spec_gaps_to_session/1 — write --- SPEC GAPS --- section to a log file
%   object_sequence_gap/3       — observed object precedence missing from ontology
%   step_precedes_gap/4         — observed step ordering missing from ontology
%   lifecycle_gap/3             — corpus verb that creates a fresh object, no lifecycle tag
%   folded_operation/5          — generic producer hiding a more specific intended verb (F2)
%   structural_gap_report/1     — collect structural + verb-naming gaps into one term
%
% CNL Publication Draft reference: Section 4.12 (Introspection Layer)
% Discovery Phase reference: docs/sempl_next_steps.md (D1 — self-change blind spot F2)

:- module(self_inspect, [
    missing_pattern_mapping/1,
    unmatched_signature/2,
    uncovered_fundamental/1,
    spec_gap_report/1,
    print_spec_gap_report/0,
    append_spec_gaps_to_session/1,
    object_sequence_gap/3,
    step_precedes_gap/4,
    lifecycle_gap/3,
    folded_operation/5,
    structural_gap_report/1
]).
:- use_module('../sempl_paths').

:- use_module(sempl_data(cnl_ontology)).
:- use_module(sempl_data(patterns), [pattern_atom/2]).
:- use_module(sempl_data(transition_signatures), [transition_signature/3,
                                                signature_fundamental_pair/3]).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(library(lists)).

% ---------------------------------------------------------------------------
% 1. Missing pattern mappings
%    Pattern atoms registered in data/patterns.pl that have no
%    verb_pattern/2 entry in data/cnl_ontology.pl.
% ---------------------------------------------------------------------------

%! missing_pattern_mapping(?Atom:atom) is nondet.
%  True when Atom is a canonical pattern atom (from pattern_atom/2) that
%  has no corresponding verb_pattern/2 mapping in cnl_ontology.
missing_pattern_mapping(Atom) :-
    pattern_atom(_, Atom),
    \+ verb_pattern(Atom, _).

% ---------------------------------------------------------------------------
% 2. Unmatched transition signatures
%    Transitions in data/transition_signatures.pl that have no
%    signature_fundamental_pair/3 entry.
%    Note: signature_fundamental_pair/3 is defined as part of the
%    Fundamental Pattern Hierarchy task (data/transition_signatures.pl).
%    Until that predicate is implemented, every registered signature is
%    reported as unmatched.
% ---------------------------------------------------------------------------

%! unmatched_signature(?From:atom, ?To:atom) is nondet.
%  True when a canonical transition_signature(From, To, _) exists but has no
%  corresponding signature_fundamental_pair/3 classification.  This detects
%  signatures that were added to data/transition_signatures.pl without being
%  tagged with a fundamental-pair type in the same file.
unmatched_signature(From, To) :-
    transition_signature(From, To, _),
    \+ signature_fundamental_pair(From, To, _).

% ---------------------------------------------------------------------------
% 3. Uncovered fundamentals
%    Fundamental patterns for which no step in the process library
%    exercises them.  Corpus is queried via process_library_registry.
% ---------------------------------------------------------------------------

%! uncovered_fundamental(?F:atom) is nondet.
%  True when fundamental pattern F is not exercised by any action/7 term in
%  the registered process library corpus.  Actions are retrieved via
%  process_actions/2 (from process_library_registry) rather than looked up as
%  database facts, because action/7 is a data term passed in lists, not a
%  Prolog predicate.
uncovered_fundamental(F) :-
    fundamental_pattern(F),
    \+ (
        available_process(Domain),
        process_actions(Domain, Actions),
        member(action(_, Pattern, _, _, _, _, _), Actions),
        verb_pattern(Pattern, F)
    ).

% ---------------------------------------------------------------------------
% 4. Consolidated gap report
% ---------------------------------------------------------------------------

%! spec_gap_report(-Report:term) is det.
%  Collects all three gap categories into a structured term:
%    spec_gaps(MissingMappings, UnmatchedSigs, UncoveredFundamentals)
spec_gap_report(spec_gaps(MM, US, UF)) :-
    findall(A,      missing_pattern_mapping(A),    MM),
    findall(F-T,    unmatched_signature(F, T),     US),
    findall(Fund,   uncovered_fundamental(Fund),   UF).

% ---------------------------------------------------------------------------
% 4b. Structural gap detectors (Discovery Phase D1)
%     The declarative detectors above name a missing *fact* (a pattern→
%     fundamental mapping or a signature tag).  These name a missing
%     *structural-parameter* fact — an object-precedence, a step-ordering,
%     or a lifecycle stage — by reading a regularity from the AUTHORED
%     corpus order (which is stable under ontology ablation) and gating it
%     by the absence of the corresponding coverage fact (which is not).
%     Ablating fact F therefore uncovers exactly F's regularity, so the
%     proposed token equals the removed fact.
%
%     All process_model predicates are called module-qualified (no import)
%     to keep self_inspect free of a load cycle with process_model.
% ---------------------------------------------------------------------------

%! object_sequence_gap(?A:atom, ?B:atom, -Evidence) is nondet.
%  True when the corpus shows object A handed off to object B — either as
%  consecutive Object slots, or because B's producing step holds A as its
%  source (at(A, _)) — yet no effective_object_sequence(A, before, B) covers it.
%  A direction is NOT required to be unique: bidirectional handoffs (an object
%  that flows both ways) each authored a directed object_sequence fact, so both
%  directions are named and the reviewer keeps the one(s) that hold.
object_sequence_gap(A, B, observed_precedence(Domain)) :-
    observed_object_precedence(Domain, A, B),
    \+ process_model:effective_object_sequence(A, before, B).

observed_object_precedence(Domain, A, B) :-
    available_process(Domain),
    process_actions(Domain, Actions),
    (   consecutive_objects(Actions, A, B)
    ;   aux_holder_precedence(Actions, A, B)
    ),
    A \== B.

consecutive_objects([action(_,_,_,_,A,_,_), action(_,_,_,_,B,_,_)|_], A, B).
consecutive_objects([_|Rest], A, B) :-
    consecutive_objects(Rest, A, B).

% B's step names A as its Aux holder (source), and A is itself an object of
% the domain (excludes actor/location holders).
aux_holder_precedence(Actions, A, B) :-
    member(action(_, _, _, _, B, at(A, _), _), Actions),
    once(member(action(_, _, _, _, A, _, _), Actions)).

%! step_precedes_gap(?Domain, ?From:atom, ?To:atom, -Evidence) is nondet.
%  True when an authored step ordering From→To is observable yet not covered
%  by effective_step_precedes/3.  Two shapes are named, both being orderings
%  object_sequence cannot express:
%    (1) consecutive occurrences of the SAME object (its multi-stage chain), and
%    (2) adjacent steps on DISTINCT objects, not already cross-object ordered,
%        where at least one object RECURS across the process (so the step order
%        is a genuine stage constraint, not a one-shot dataflow handoff that
%        object_sequence_gap already covers).  The recurrence gate keeps the
%        proposal bounded: linear single-use pipelines do not flood.
step_precedes_gap(Domain, From, To, Evidence) :-
    available_process(Domain),
    process_actions(Domain, Actions),
    (   same_object_stage(Actions, From, To, Obj),
        Evidence = same_object_stages(Domain, Obj)
    ;   adjacent_distinct_recurring(Actions, From, To, Obj),
        Evidence = adjacent_recurring(Domain, Obj)
    ),
    \+ process_model:effective_step_precedes(Domain, From, To).

adjacent_distinct_recurring(Actions, From, To, RecObj) :-
    append(_, [action(From,_,_,_,OA,_,_), action(To,_,_,_,OB,_,_)|_], Actions),
    OA \== OB,
    \+ process_model:effective_object_sequence(OA, before, OB),
    (   recurring_object(Actions, OA) -> RecObj = OA
    ;   recurring_object(Actions, OB),    RecObj = OB
    ).

recurring_object(Actions, Obj) :-
    findall(Id, member(action(Id,_,_,_,Obj,_,_), Actions), Ids),
    Ids = [_, _|_].

same_object_stage(Actions, From, To, Obj) :-
    setof(O, I^P^A^Tl^Ax^R^member(action(I,P,A,Tl,O,Ax,R), Actions), Objs),
    member(Obj, Objs),
    findall(Id, member(action(Id,_,_,_,Obj,_,_), Actions), Ids),
    Ids = [_, _|_],
    consecutive_pair(Ids, From, To).

consecutive_pair([A, B|_], A, B).
consecutive_pair([_|Rest], A, B) :-
    consecutive_pair(Rest, A, B).

%! lifecycle_gap(?Pattern:atom, ?Stage:atom, -Evidence) is nondet.
%  Lifecycle namer for a corpus-used Pattern with no object_lifecycle_pattern/3
%  tag.  Stage is read from the representative action's dataflow: a verb whose
%  produced object is FRESH (its result base never appears as an earlier Object)
%  is a `creation`; a verb that operates on an already-existing object is a
%  `transformation`.  This mirrors the ontology's own two-stage scheme.
lifecycle_gap(Pattern, Stage, observed_dataflow(Domain, Id)) :-
    corpus_used_pattern(Pattern),
    \+ process_model:object_lifecycle_pattern(Pattern, _, _),
    once(infer_lifecycle_stage(Pattern, Stage, Domain, Id)).

corpus_used_pattern(Pattern) :-
    setof(P,
          D^As^I^A^Tl^O^Ax^R^( available_process(D),
                               process_actions(D, As),
                               member(action(I,P,A,Tl,O,Ax,R), As) ),
          Patterns),
    member(Pattern, Patterns).

infer_lifecycle_stage(Pattern, Stage, Domain, Id) :-
    available_process(Domain),
    process_actions(Domain, Actions),
    nth0(I, Actions, action(Id, Pattern, _, _, Obj, _, Result)),
    result_base(Result, Base),
    ( Base == '' -> Produced = Obj ; Produced = Base ),
    (   \+ ( nth0(J, Actions, action(_,_,_,_,Produced,_,_)), J < I )
    ->  Stage = creation
    ;   Stage = transformation
    ).

%! folded_operation(?Id, ?Domain, ?Surface:atom, ?Intended:atom, -Evidence) nondet.
%  Discovery's answer to the F2 self-change blind spot: a step that uses a
%  GENERIC producer verb (generate/modify/process/handle) while its object
%  name evidences a more specific intended verb already registered as a
%  pattern atom (e.g. generate→review_decision evidences `review`).  Reads
%  the corpus only, so it is stable under verb_pattern ablation.
folded_operation(Id, Domain, Surface, Intended, artifact_evidence(Obj)) :-
    available_process(Domain),
    process_actions(Domain, Actions),
    member(action(Id, Surface, _, _, Obj, _, _), Actions),
    generic_producer(Surface),
    artifact_suggests_verb(Obj, Intended),
    Intended \== Surface.

generic_producer(generate).
generic_producer(modify).
generic_producer(process).
generic_producer(handle).

artifact_suggests_verb(Obj, Verb) :-
    atomic_list_concat(Tokens, '_', Obj),
    member(Token, Tokens),
    atom_length(Token, Len),
    Len >= 4,
    once(pattern_atom(_, Token)),
    Verb = Token.

% Result is 'objbase:state'; return the base before ':' (or '' if none).
result_base(Result, Base) :-
    ( sub_atom(Result, Before, _, _, ':')
    -> sub_atom(Result, 0, Before, _, Base)
    ;  Base = '' ).

%! structural_gap_report(-Report:term) is det.
%  Collects all structural + verb-naming gaps into a single term:
%    structural_gaps(ObjectSequences, StepOrderings, Lifecycles, FoldedOps)
structural_gap_report(structural_gaps(OS, SP, LC, FO)) :-
    findall(A-B,            object_sequence_gap(A, B, _),          OS0),
    findall(From-To,        step_precedes_gap(_, From, To, _),     SP0),
    findall(P-S,            lifecycle_gap(P, S, _),                LC0),
    findall(Surf-Int,       folded_operation(_, _, Surf, Int, _),  FO0),
    sort(OS0, OS), sort(SP0, SP), sort(LC0, LC), sort(FO0, FO).

% ---------------------------------------------------------------------------
% 5. Human-readable report to stdout
% ---------------------------------------------------------------------------

%! print_spec_gap_report is det.
%  Prints a formatted --- SPEC GAPS --- section to stdout.
print_spec_gap_report :-
    spec_gap_report(spec_gaps(MM, US, UF)),
    writeln('--- SPEC GAPS ---'),
    print_gap_section('Missing pattern→fundamental mappings', MM),
    print_gap_section('Unmatched transition signatures (no fundamental-pair tag)', US),
    print_gap_section('Uncovered fundamental patterns (no process library exercise)', UF),
    writeln('--- END SPEC GAPS ---').

print_gap_section(Label, []) :-
    format("  ~w: none~n", [Label]).
print_gap_section(Label, Items) :-
    Items \= [],
    format("  ~w:~n", [Label]),
    maplist([Item]>>(format("    - ~w~n", [Item])), Items).

% ---------------------------------------------------------------------------
% 6. Append gap report to a session log file
% ---------------------------------------------------------------------------

%! append_spec_gaps_to_session(+LogFile:atom) is det.
%  Appends a --- SPEC GAPS --- section to the named log file.
%  Called as a session-end hook by session_logger when gaps exist.
append_spec_gaps_to_session(LogFile) :-
    spec_gap_report(spec_gaps(MM, US, UF)),
    (   MM = [], US = [], UF = []
    ->  true   % no gaps — nothing to append
    ;   setup_call_cleanup(
            open(LogFile, append, Stream),
            write_gap_section(Stream, MM, US, UF),
            close(Stream)
        )
    ).

write_gap_section(Stream, MM, US, UF) :-
    format(Stream, "~n--- SPEC GAPS ---~n", []),
    write_gap_list(Stream, "Missing pattern->fundamental mappings", MM),
    write_gap_list(Stream, "Unmatched transition signatures", US),
    write_gap_list(Stream, "Uncovered fundamental patterns", UF),
    format(Stream, "--- END SPEC GAPS ---~n", []).

write_gap_list(Stream, Label, []) :-
    format(Stream, "  ~w: none~n", [Label]).
write_gap_list(Stream, Label, Items) :-
    Items \= [],
    format(Stream, "  ~w:~n", [Label]),
    maplist([Item]>>(format(Stream, "    - ~w~n", [Item])), Items).

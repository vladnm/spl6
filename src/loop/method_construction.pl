% method_construction.pl — dynamic method construction (P5-A, Work 5 / W5-H)
%
% Phase V deliverable (docs/sempl_next_steps.md "Phase V — Dynamic Method
% Construction & Problem-Definition-Centric Discovery", P5-A; ../AIFramework/
% 5-Work5_Directions.md §13, §9 W5-H). Every method in `data/methods_ontology.pl`
% (D8/FE-3) is hand-authored; a discovery attempt is bounded by whether one of
% those six methods, or their finite compositions, happens to fit. This module
% builds the missing piece: a METHOD is constructed (a verb-pattern skeleton, in
% the engine's existing bounded vocabulary) for a situation with NO registered
% candidate, verified in a sandbox before it is even accepted as a one-off
% solution, and promoted to reusable ONLY after it independently solves a
% SECOND, different seeded instance WITHOUT re-asking the generator.
%
% THREE INGREDIENTS FORMULATED INTO THE REQUEST (per the spec):
%   1. process-so-far / agent-memory — the objects already available for this
%      attempt (honestly minimal here: the first attempt at a brand-new
%      situation starts from nothing).
%   2. the gap/contradiction — a REAL signal from `assumption_audit.pl` (W5-B),
%      reused unmodified (`sibling_anomaly/1`, `l2_treated_as_l3/3`), not a
%      fabricated placeholder.
%   3. the problem definition — situation, expected result tag, constraints.
%
% BOUNDARY VALIDATION (security, mirrors discovery_request.pl's DD2 discipline
% exactly, but for the DIFFERENT response shape a method construction returns —
% a bare verb list, not an action/7 chain, so it is validated by its own
% dedicated, equally strict boundary rather than forced through DD2's chain
% validator): bounded size, every verb atomic and whitelisted against the live
% `cnl_ontology:verb_pattern/2` registry. Nothing returned by a generator is
% ever asserted or evaluated raw.
%
% OFFLINE/DETERMINISM: a small, dedicated oracle store (method_oracle_response/2,
% loaded via read_term, never consult) mirrors `llm_adapter.pl`'s pattern exactly
% but is kept separate because `llm_adapter:llm_query/3` is hard-wired to
% `discovery_request:request_key/2`'s Problem/Gap/Context shape, which does not
% fit a situation-scoped (not subject-scoped) method-construction request.
%
% CREATION-VERB LESSON (checked, not assumed): `cnl_ontology:is_creation/1` is
% NOT the right check here — it says `detect` is NOT creation (its cnl
% `verb_pattern` fundamental is info_processing), yet `detect` DOES introduce a
% fresh object on the real repair path (`process_model`'s `object_lifecycle_
% pattern(detect, creation, _)`, added Phase 5/F2 — the exact fact
% `methods_ontology.pl`'s own private `creation_verb/1` already encodes for its
% generic skeleton expansion). This module mirrors THAT fact locally rather than
% relying on the (here, wrong) cnl_ontology check.
%
% Exported predicates:
%   formulate_method_request/2      +Problem, -Request
%   request_key/2                   +Request, -Key           (situation-scoped)
%   ingest_method_response/2        +Response, -Verdict
%   sandbox_verify_skeleton/5       +Situation, +Subject, +Skeleton, +Tag, -Verdict
%   construct_method/4              +Problem, +Adapter, +Options, -Outcome
%   promote_constructed_method/3    +Id, +SecondProblem, -Verdict
%   constructed_method/4            ?Id, ?Situation, ?Skeleton, ?Provenance  (dynamic)
%   promoted_method/1               ?Id                                      (dynamic)
%   method_construction_snapshot/1  -Snapshot   (non-mutation invariant)
%   load_method_oracle_fixture/1    +File
%   clear_method_oracle/0
%   print_method_construction_report/0

:- module(method_construction, [
    formulate_method_request/2,
    request_key/2,
    ingest_method_response/2,
    sandbox_verify_skeleton/5,
    construct_method/4,
    promote_constructed_method/3,
    constructed_method/4,
    promoted_method/1,
    method_construction_snapshot/1,
    load_method_oracle_fixture/1,
    clear_method_oracle/0,
    print_method_construction_report/0,
    situation_conclusion/2
]).
:- use_module('../sempl_paths').

%! situation_conclusion(?Situation, ?Tag) is nondet.
%  The conclusion kind a method for a situation with NO registered method concludes;
%  the seeded situation of tests/fixtures/method_construction. (Moved here from
%  attempt_controller.pl on 2026-11-07, so the K2 revision gate can read it too.)
situation_conclusion(diagnose_anomaly, diagnosis).

:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(library(lists)).

:- dynamic constructed_method/4.
:- dynamic promoted_method/1.
:- dynamic method_oracle_response/2.

max_skeleton_length(8).

% ---------------------------------------------------------------------------
% 1. Request formulation (the three ingredients)
% ---------------------------------------------------------------------------

%! formulate_method_request(+Problem, -Request) is det.
%  Problem = method_problem(Subject, Situation, expected(Tag), gap(Gap)).
%  Request = method_request(situation(Situation), gap(Gap), memory(Available),
%                           constraints(Constraints)).
formulate_method_request(method_problem(_Subject, Situation, expected(_Tag), gap(Gap)),
                          method_request(situation(Situation), gap(Gap),
                                         memory([]), constraints([]))).

%! request_key(+Request, -Key) is det.
%  Situation-scoped (NOT subject-scoped): a constructed skeleton is meant to be
%  reusable across subjects for the same kind of situation, so the oracle
%  dispatch key must not bake in one Subject.
request_key(method_request(situation(Situation), _, _, _), key(Situation, construct)).

% ---------------------------------------------------------------------------
% 2. Boundary validation (DD2-equivalent, for the verb-skeleton response shape)
% ---------------------------------------------------------------------------

%! ingest_method_response(+Response, -Verdict) is det.
ingest_method_response(Response, Verdict) :-
    ( Response = method_response(skeleton(Raw))
    -> ingest_skeleton(Raw, Verdict)
    ;  Verdict = rejected(malformed_response) ).

ingest_skeleton(Raw, Verdict) :-
    ( \+ is_list(Raw)          -> Verdict = rejected(malformed_response)
    ; Raw == []                -> Verdict = rejected(empty_skeleton)
    ; max_skeleton_length(Max), length(Raw, N), N > Max
                                -> Verdict = rejected(oversized_skeleton)
    ; catch(maplist(coerce_atom, Raw, Coerced), _, fail)
                                -> check_vocabulary(Coerced, Verdict)
    ; Verdict = rejected(malformed_response) ).

check_vocabulary([], ingested(skeleton([]))) :- !.
check_vocabulary(Coerced, Verdict) :-
    ( include([V]>>(\+ verb_pattern(V, _)), Coerced, [Bad | _])
    -> Verdict = rejected(out_of_vocabulary(Bad))
    ;  Verdict = ingested(skeleton(Coerced)) ).

coerce_atom(A, A) :- atom(A), !.
coerce_atom(S, A) :- string(S), !, atom_string(A, S).

% ---------------------------------------------------------------------------
% 3. Local skeleton expansion (mirrors methods_ontology.pl's generic clause;
%    kept LOCAL rather than importing its private helpers — see module header
%    for why cnl_ontology:is_creation/1 is the wrong check to reuse here).
% ---------------------------------------------------------------------------

creation_verb(generate).
creation_verb(detect).

cm_obj(Subject, Tag, O) :- atomic_list_concat([Subject, '_', Tag], O).
cm_mid(Subject, Seq, Id) :- atomic_list_concat([Subject, '_cm', Seq], Id).

%! expand_construction(+Subject, +Skeleton, +Tag, -Actions) is semidet.
%  generate premise -> thread the skeleton verbs -> generate the Tag conclusion.
expand_construction(Subject, Skeleton, Tag, Actions) :-
    cm_obj(Subject, reasoner, R),
    cm_obj(Subject, premise, Premise),
    cm_obj(Subject, Tag, Concl),
    cm_mid(Subject, 1, I1),
    First = action(I1, generate, R, R, Premise, R, 'premise:established'),
    expand_thread(Skeleton, R, Subject, Premise, 2, Final, Mid),
    cm_mid(Subject, last, ILast),
    Last = action(ILast, generate, R, R, Concl, Final, 'conclusion:derived'),
    append([First | Mid], [Last], Actions).

expand_thread([], _R, _Subject, Cur, _Seq, Cur, []).
expand_thread([V | Vs], R, Subject, Cur0, Seq0, CurOut, [A | As]) :-
    cm_mid(Subject, Seq0, Id),
    ( creation_verb(V)
    -> cm_obj(Subject, V, NewObj),
       A = action(Id, V, R, R, NewObj, Cur0, 'intermediate:produced'),
       Cur1 = NewObj
    ;  A = action(Id, V, R, R, Cur0, Cur0, 'working_object:processed'),
       Cur1 = Cur0 ),
    Seq1 is Seq0 + 1,
    expand_thread(Vs, R, Subject, Cur1, Seq1, CurOut, As).

% ---------------------------------------------------------------------------
% 4. Sandbox verification — bridge-free AND produces the expected result
% ---------------------------------------------------------------------------

%! sandbox_verify_skeleton(+Situation, +Subject, +Skeleton, +Tag, -Verdict) is det.
sandbox_verify_skeleton(_Situation, Subject, Skeleton, Tag, Verdict) :-
    ( expand_construction(Subject, Skeleton, Tag, Actions)
    -> repair_process(Actions, Repaired),
       length(Actions, N0), length(Repaired, N1),
       ( N1 =\= N0
       -> Verdict = refuted(introduces_bridges(N0, N1))
       ;  last(Repaired, action(_, _, _, _, ProducedObj, _, _)),
          cm_obj(Subject, Tag, ExpectedObj),
          ( ProducedObj == ExpectedObj
          -> Verdict = verified(actions(Repaired))
          ;  Verdict = refuted(does_not_produce(Tag)) ) )
    ;  Verdict = refuted(malformed_construction) ).

% ---------------------------------------------------------------------------
% 5. Construction + promotion
% ---------------------------------------------------------------------------

construction_id(Subject, Situation, Id) :-
    atomic_list_concat([cm, Situation, Subject], '__', Id).

%! construct_method(+Problem, +Adapter, +Options, -Outcome) is det.
%  NO externally-supplied skeleton: asks the oracle, ingests (boundary), sandbox
%  verifies, and records a PROVISIONAL constructed_method/4 on success. Options
%  currently unused (reserved, mirrors the Driver's Options convention).
construct_method(method_problem(Subject, Situation, expected(Tag), gap(Gap)),
                  Adapter, _Options, Outcome) :-
    formulate_method_request(method_problem(Subject, Situation, expected(Tag), gap(Gap)), Request),
    ( method_query(Adapter, Request, Response)
    -> ingest_method_response(Response, IngestVerdict),
       ( IngestVerdict = ingested(skeleton(Skeleton))
       -> sandbox_verify_skeleton(Situation, Subject, Skeleton, Tag, SVVerdict),
          ( SVVerdict = verified(actions(_))
          -> construction_id(Subject, Situation, Id),
             format(atom(Justification),
                 'constructed for situation ~w from evidence ~q, verified bridge-free producing ~w',
                 [Situation, Gap, Tag]),
             ( constructed_method(Id, Situation, Skeleton, _)
             -> true
             ;  assertz(constructed_method(Id, Situation, Skeleton,
                    provenance(llm_construction, evidence(Subject, Gap), Justification))) ),
             Outcome = constructed(Id, Situation, Skeleton)
          ;  Outcome = refuted(SVVerdict) )
       ; Outcome = IngestVerdict )
    ;  Outcome = escalated(no_response) ).

%! promote_constructed_method(+Id, +SecondProblem, -Verdict) is det.
%  Re-instantiates the SAME stored skeleton for a DIFFERENT subject/instance —
%  no oracle call — and promotes only if it independently verifies too.
promote_constructed_method(Id, method_problem(Subject2, Situation, expected(Tag2), gap(_Gap2)), Verdict) :-
    ( constructed_method(Id, Situation, Skeleton, _)
    -> sandbox_verify_skeleton(Situation, Subject2, Skeleton, Tag2, SVVerdict),
       ( SVVerdict = verified(actions(_))
       -> ( promoted_method(Id) -> true ; assertz(promoted_method(Id)) ),
          Verdict = promoted(Id)
       ;  Verdict = not_promoted(SVVerdict) )
    ;  Verdict = not_promoted(unknown_construction(Id)) ).

% ---------------------------------------------------------------------------
% 6. Dedicated oracle store (offline/deterministic; mirrors llm_adapter.pl's
%    pattern, kept separate — see module header for why).
% ---------------------------------------------------------------------------

method_query(adapter(oracle), Request, Response) :-
    request_key(Request, Key),
    method_oracle_response(Key, Skeleton),
    !,
    Response = method_response(skeleton(Skeleton)).

%! load_method_oracle_fixture(+File) is det.
load_method_oracle_fixture(File) :-
    setup_call_cleanup(
        open(File, read, Stream),
        read_oracle_terms(Stream),
        close(Stream)).

read_oracle_terms(Stream) :-
    read_term(Stream, Term, []),
    ( Term == end_of_file
    -> true
    ;  ( Term = method_oracle_response(Key, Skeleton)
       -> assertz(method_oracle_response(Key, Skeleton))
       ;  true ),
       read_oracle_terms(Stream) ).

clear_method_oracle :- retractall(method_oracle_response(_, _)).

% ---------------------------------------------------------------------------
% 7. Non-mutation invariant + reporting
% ---------------------------------------------------------------------------

%! method_construction_snapshot(-Snapshot) is det.
%  This module's OWN dynamic stores are deliberately excluded (constructing and
%  promoting a method is this module's whole purpose); the invariant this
%  proves is that NOTHING in the shared, pre-existing ontology/corpus moves.
method_construction_snapshot(counts(OS, SP)) :-
    aggregate_all(count, process_model:object_sequence(_, _, _, _), OS),
    aggregate_all(count, step_pp(_, _, _), SP).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T, _).

%! print_method_construction_report is det.
print_method_construction_report :-
    format("METHOD CONSTRUCTION — provisional/promoted~n"),
    forall(constructed_method(Id, Situation, Skeleton, _),
           ( ( promoted_method(Id) -> Status = promoted ; Status = provisional ),
             format("  ~w [~w]: situation=~w skeleton=~q~n", [Id, Status, Situation, Skeleton]) )).

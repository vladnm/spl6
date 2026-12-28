% problem_definition.pl — the problem definition as a first-class, revisable artifact (P5-B, W5-I)
%
% Phase V deliverable (docs/sempl_next_steps.md "Phase V", P5-B; ../AIFramework/
% 5-Work5_Directions.md §14, §9 W5-I). Promotes the DD1 tagged-context shape to a
% STANDING artifact that persists and mutates ACROSS attempts (not just within one
% request): problem_definition(Id, Version, situation(S), expected(Result),
% constraints(C), priors(P)). Revising a problem definition is the SAME C2
% assumption-revision operation applied to the request frame's own `expected`
% field rather than a domain ontology fact — no new revision machinery, only a
% new SOURCE of candidate assumptions to revise (a new VERSION is appended,
% never overwritten, so the full attempt history is always recoverable).
%
% Pure data store: asserts/retracts only its OWN dynamic facts, never touches the
% shared corpus (process_model/data/*). problem_definition_snapshot/1 proves this.
%
% Exported predicates:
%   define_problem/5              +Id, +Situation, +Expected, +Constraints, +Priors
%   current_version/2             +Id, -Version
%   problem_definition_at/3       +Id, +Version, -Record
%   problem_history/2             +Id, -VersionRecordPairs  (ascending by Version)
%   revise_expected/3              +Id, +NewExpected, -NewVersion
%   revise_record/3                +Id, +NewRecord, -NewVersion  (Work 6 S2: any field)
%   reset_problem_definitions/0
%   problem_definition_snapshot/1 -Snapshot   (non-mutation invariant)
%   print_problem_definition_report/0

:- module(problem_definition, [
    define_problem/5,
    current_version/2,
    problem_definition_at/3,
    problem_history/2,
    revise_expected/3,
    revise_record/3,
    reset_problem_definitions/0,
    problem_definition_snapshot/1,
    print_problem_definition_report/0
]).
:- use_module('../sempl_paths').

:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(process_model)).

:- dynamic problem_definition/6.

%! define_problem(+Id, +Situation, +Expected, +Constraints, +Priors) is semidet.
%  Creates version 1. Fails if Id already has a version (define once, revise after).
define_problem(Id, Situation, Expected, Constraints, Priors) :-
    \+ problem_definition(Id, _, _, _, _, _),
    assertz(problem_definition(Id, 1, situation(Situation), expected(Expected),
                                constraints(Constraints), priors(Priors))).

%! current_version(+Id, -Version) is semidet.
current_version(Id, Version) :-
    aggregate_all(max(V), problem_definition(Id, V, _, _, _, _), Version).

%! problem_definition_at(+Id, +Version, -Record) is semidet.
%  Record = record(situation(S), expected(E), constraints(C), priors(P)).
problem_definition_at(Id, Version, record(situation(S), expected(E), constraints(C), priors(P))) :-
    problem_definition(Id, Version, situation(S), expected(E), constraints(C), priors(P)).

%! problem_history(+Id, -VersionRecordPairs) is det.
problem_history(Id, Pairs) :-
    findall(V-record(situation(S), expected(E), constraints(C), priors(P)),
            problem_definition(Id, V, situation(S), expected(E), constraints(C), priors(P)),
            Unsorted),
    keysort(Unsorted, Pairs).

%! revise_expected(+Id, +NewExpected, -NewVersion) is semidet.
%  Appends a NEW version (situation/constraints/priors carried over unchanged) —
%  never overwrites a prior version, so the whole revision history survives.
revise_expected(Id, NewExpected, NewVersion) :-
    current_version(Id, V),
    problem_definition(Id, V, situation(S), expected(_Old), constraints(C), priors(P)),
    NewVersion is V + 1,
    assertz(problem_definition(Id, NewVersion, situation(S), expected(NewExpected),
                                constraints(C), priors(P))).

%! revise_record(+Id, +NewRecord, -NewVersion) is semidet.
%  Work 6 S2 (goal operators): appends a NEW version with every field from NewRecord
%  (record(situation(S), expected(E), constraints(C), priors(P))). Never overwrites.
%  Called only by goal_operators:adopt/4 after the operator's admission check.
revise_record(Id, record(situation(S), expected(E), constraints(C), priors(P)), NewVersion) :-
    current_version(Id, V),
    NewVersion is V + 1,
    assertz(problem_definition(Id, NewVersion, situation(S), expected(E),
                                constraints(C), priors(P))).

%! reset_problem_definitions is det.  Test/session reset — clears ALL problem
%  definitions (this module's own store only, never the shared corpus).
reset_problem_definitions :- retractall(problem_definition(_, _, _, _, _, _)).

%! problem_definition_snapshot(-Snapshot) is det.
%  This module's own dynamic store is deliberately excluded (defining/revising
%  problem definitions is this module's whole purpose); the invariant proven
%  here is that nothing in the SHARED, pre-existing corpus moves.
problem_definition_snapshot(counts(OS, SP)) :-
    aggregate_all(count, process_model:object_sequence(_, _, _, _), OS),
    aggregate_all(count, step_pp(_, _, _), SP).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T, _).

%! print_problem_definition_report is det.
print_problem_definition_report :-
    format("PROBLEM DEFINITIONS — version history~n"),
    forall(problem_definition(Id, V, situation(S), expected(E), _, _),
           format("  ~w v~w: situation=~w expected=~w~n", [Id, V, S, E])).

% analyse.pl — one pipeline over a workspace process (Phase XVII / R2)
%
% docs/sempl_next_steps.md "Phase XVII — Real-Work Readiness", R2. Runs every
% discovery method on a process brought in by intake.pl and returns ONE report
% term; report.pl renders it. Each finding names its METHOD and its PROVENANCE
% (§4D P4: results reported per method, cross-method confirmations first); each
% structural suggestion is a proposed_amendment with a stable id, applied only by a
% human (R4). Read-only: the library corpus and the live ontology are untouched
% (the only transient state is control_audit:with_actions_override/3, which always
% restores), and the result is deterministic under adapter(none | oracle | replay).
%
% STAGES
%   1 repair      repair_process/2 on the primary path: steps the engine had to
%                 insert (bridges) and how far it reordered the listed steps
%   2 custody     existence/access gaps; the listed order checked against the L3
%                 lifecycle + custody rules (declarative_core); open step pairs and
%                 #models; objects created and never used again (preview of P15-C)
%   3 analogy     the class-generic control audit, with the process placed in the
%                 slot of one registered class member so the siblings are the rest
%                 of the class (the blind-ablation technique; the slot is reported)
%   4 outcomes    the failure surface by L3 condition kind; with an event log, the
%                 observed deviations classified (registry first, LLM only if
%                 required) and absorbed iff the outcome free energy drops
%   5 surface     V, S, Q and outcome coverage
%
% Exported predicates:
%   analyse/3     +Workspace, +Options, -Report
%                 Options: trace(Trace) | adapter(Adapter) | seeds(Seeds)
%   analysis_proposals/2  +Report, -Amendments
%   analogy_class_slot/2  ?Class, -Slot   the class member whose slot the process
%                                         is evaluated in (also used by review.pl)

:- module(analyse, [analyse/3, analysis_proposals/2, analogy_class_slot/2]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_model), [repair_process/2, flatten_process_actions/2,
                              detect_object_existence_gaps/2, detect_object_access_gaps/2,
                              object_lifecycle_pattern/3]).
:- use_module(sempl(declarative_core), [determinacy_actions/4]).
:- use_module(sempl(control_audit), [with_actions_override/3, process_class/2, class_members/2,
                              generalized_control_gap/4]).
:- use_module(sempl(outcome_symmetry), [unhandled_outcomes/2, discover_outcome_conditions/5,
                                 outcome_amendments/3]).
:- use_module(sempl(fragility_surface), [fragility_surface/2, outcome_coverage/2]).
:- use_module(sempl_data(condition_kinds), [registry_condition_kind/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate), [aggregate_all/3]).

%! analyse(+Workspace, +Options, -Report) is det.
%  Report = analysis(Name, Source, Steps, Sections, Proposals).
analyse(W, Options, Report) :- once(analyse_(W, Options, Report)).

analyse_(workspace(Name, Structured, Source), Options, analysis(Name, Source, steps(NS), Sections, Proposals)) :-
    flatten_process_actions(Structured, Primary),
    length(Primary, NS),
    option(adapter(Adapter), Options, adapter(none)),
    option(seeds(Seeds), Options, [1, 2, 3]),
    repair_section(Primary, Repair),
    custody_section(Name, Primary, Seeds, Custody),
    analogy_section(Primary, Analogy),
    (   memberchk(trace(Trace), Options)
    ->  outcome_section(Name, Structured, Trace, Adapter, Outcomes)
    ;   outcome_section(Name, Structured, none, Adapter, Outcomes)
    ),
    surface_section(Structured, Surface),
    Sections = [Repair, Custody, Analogy, Outcomes, Surface],
    build_proposals(Name, Sections, Proposals).

option(O, Options, _) :- memberchk(O, Options), !.
option(O, _, Default) :- O =.. [_, Default].

% ---------------------------------------------------------------------------
% 1. Repair
% ---------------------------------------------------------------------------

repair_section(Primary, repair(inserted(Bridges), moved(Moved, Pairs), order(Ids, RIds))) :-
    repair_process(Primary, Repaired),
    findall(I, member(action(I, _, _, _, _, _, _), Primary), Ids),
    findall(A, ( member(A, Repaired), A = action(I, _, _, _, _, _, _), \+ memberchk(I, Ids) ), Bridges),
    findall(I, ( member(action(I, _, _, _, _, _, _), Repaired), memberchk(I, Ids) ), RIds0),
    list_to_set(RIds0, RIds),
    findall(A-B, ( nth0(X, Ids, A), nth0(Y, Ids, B), X < Y,
                   nth0(XR, RIds, A), nth0(YR, RIds, B), XR > YR ), Pairs),
    length(Pairs, Moved).

% ---------------------------------------------------------------------------
% 2. Custody
% ---------------------------------------------------------------------------

custody_section(Name, Primary, Seeds,
                custody(existence_gaps(EG), access_gaps(AG), order_violations(GTV),
                        determinacy(OpenK, P, Models, L2), unused_objects(Unused))) :-
    detect_object_existence_gaps(Primary, EG0),
    % A creation step is where its object begins to exist; the raw detector checks
    % the object before registering the creation, so gaps raised AT a creation
    % step for its own object are not gaps (repair_process/2 inserts nothing for
    % them either).
    exclude(creation_self_gap(Primary), EG0, EG),
    detect_object_access_gaps(Primary, AG),
    determinacy_actions(Name, Primary, [seeds(Seeds), max_states(50000), clp_bound(500)],
                        determinacy(_, _, _, ground_truth(violations(GTV)), _,
                                    open_pairs(OpenK, P, _), models(Models, _), log2(L2), _)),
    unused_objects(Primary, Unused).

creation_self_gap(Primary, existence_gap(Id, O, _, _)) :-
    memberchk(action(Id, P, _, _, O, _, _), Primary),
    once(object_lifecycle_pattern(P, creation, _)).

%  Objects created by a step and never used again (Object or AuxObject) by any
%  later step; the last step's object is the process outcome and is excluded.
%  A preview of P15-C (orphan custody), reported as such.
unused_objects(Primary, Unused) :-
    ( last(Primary, action(_, _, _, _, Final, _, _)) -> true ; Final = none ),
    findall(O-Id,
            ( nth0(K, Primary, action(Id, P, _, _, O, _, _)),
              once(object_lifecycle_pattern(P, creation, _)),
              O \== Final,
              \+ ( nth0(K2, Primary, action(_, _, _, _, O2, X2, _)), K2 > K, ( O2 == O ; X2 == O ) ) ),
            Unused).

% ---------------------------------------------------------------------------
% 3. Analogy (class-generic control audit, in a class slot)
% ---------------------------------------------------------------------------

analogy_section(Primary, analogy(Classes)) :-
    findall(class(C, slot(Slot), gaps(Gaps)),
            ( analogy_class_slot(C, Slot),
              with_actions_override(Slot, Primary,
                  ( process_class(Slot, C)
                  ->  findall(missing(V, Sibs), generalized_control_gap(Slot, C, V, Sibs), Gaps0),
                      sort(Gaps0, Gaps)
                  ;   fail ) ) ),
            Classes).

%! analogy_class_slot(?Class, -Slot) is nondet.
analogy_class_slot(C, Slot) :-
    member(C, [disbursement, master_data, verification, reporting_reconciliation]),
    class_members(C, Members),
    exclude([M]>>sub_atom(M, _, _, 0, '_2'), Members, Ones),
    Ones = [Slot | _].

% ---------------------------------------------------------------------------
% 4. Outcome symmetry
% ---------------------------------------------------------------------------

outcome_section(Name, Structured, Trace, Adapter,
                outcomes(surface_by_kind(ByKind), facets(NF), observed(Obs))) :-
    unhandled_outcomes(Structured, Facets),
    length(Facets, NF),
    findall(K, ( member(facet(_, _, C, _), Facets),
                 ( registry_condition_kind(C, K) -> true ; K = untyped ) ), Ks0),
    msort(Ks0, Ks), clumped(Ks, ByKind),
    (   Trace == none
    ->  Obs = none
    ;   discover_outcome_conditions(Name, Structured, Trace, Adapter, OReport),
        Obs = OReport
    ).

% ---------------------------------------------------------------------------
% 5. Surface
% ---------------------------------------------------------------------------

surface_section(Structured, surface(FS, Cov)) :-
    fragility_surface(Structured, FS),
    outcome_coverage(Structured, Cov).

% ---------------------------------------------------------------------------
% Proposals (stable ids; human-gated)
% ---------------------------------------------------------------------------

build_proposals(Name, Sections, Proposals) :-
    findall(P, section_proposal(Name, Sections, P), Ps0),
    sort(Ps0, Proposals).

section_proposal(Name, Sections, proposed_amendment(Id, custody_order,
        order(Name, Before, After),
        provenance(custody, rule(Src), Just))) :-
    memberchk(custody(_, _, order_violations(V), _, _), Sections),
    member(c(Before, After, Src), V),
    atomic_list_concat([co, Name, Before, After], '__', Id),
    format(atom(Just), 'The listed order puts ~w before ~w, but the L3 rule ~w requires ~w first.',
           [After, Before, Src, Before]).
section_proposal(Name, Sections, proposed_amendment(Id, missing_step,
        add_step(Name, Bridge),
        provenance(repair, inferred_bridge, Just))) :-
    memberchk(repair(inserted(Bs), _, _), Sections),
    member(Bridge, Bs), Bridge = action(BId, V, A, _, O, _, _),
    atomic_list_concat([ms, Name, BId], '__', Id),
    format(atom(Just), 'Repair had to insert ~w (~w ~w ~w) for the process to hold together; the process does not declare it.',
           [BId, A, V, O]).
section_proposal(Name, Sections, proposed_amendment(Id, control_gap,
        add_control(Name, Verb, Class),
        provenance(analogy, siblings(Sibs), Just))) :-
    memberchk(analogy(Classes), Sections),
    member(class(Class, slot(Slot), gaps(Gaps)), Classes),
    member(missing(Verb, Sibs), Gaps),
    atomic_list_concat([cg, Name, Class, Verb], '__', Id),
    atomic_list_concat(Sibs, ', ', SA),
    format(atom(Just), 'As a ~w process (evaluated in the slot of ~w), it lacks the ~w control that its class siblings [~w] share.',
           [Class, Slot, Verb, SA]).
section_proposal(Name, Sections, P) :-
    memberchk(outcomes(_, _, observed(O)), Sections),
    O \== none,
    outcome_amendments(Name, O, Ams),
    member(P, Ams).

%! analysis_proposals(+Report, -Amendments) is det.
analysis_proposals(analysis(_, _, _, _, Ps), Ps).

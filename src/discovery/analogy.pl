% analogy.pl — analogy beyond checkpoints, each transfer inside a validity range
%
% docs/sempl_next_steps.md "Phase XVI — Analogy Beyond Checkpoints" (W5-M) and
% Phase XVIII S-3 (validity ranges stated as L3 sub-signatures). Every finding here
% is PRECEDENT-BASED: it says "the siblings do this and this process does not",
% never that the process is wrong in itself (§4D P4, Gate G1).
%
% P16-A  validity_range/3: the range of an analogy is the scale and regime of its
%        source cases — their process class, a size band, and the L3 core (the
%        lifecycle shapes and agent-class transfers EVERY source has; S-3). A
%        transfer to a target is in_range, flagged (part of the core missing) or
%        refused (outside the size band, or most of the core missing).
%        ranged_control_gap/6 applies it to the class-generic control audit (V2a).
%
% Exported predicates:
%   validity_range/3      +Class, +Exclude, -Range
%                         Range = range(Class, sources(Ds), size(Lo, Hi), core(Shapes, Transfers))
%   range_verdict/3       +Range, +Actions, -Verdict
%                         Verdict = in_range | flagged(missing(Es))
%                                 | flagged(thin_range(sources(N), missing(Es))) | refused(Why)
%   ranged_control_gap/6  ?Domain, ?Class, ?Verb, ?Siblings, -Range, -Verdict
%   disbursement_class/1  -Domains                       the L3 disbursement class
%   role_objects/2        +Actions, -[source-S, payment-P, record-R]
%   object_stages/3       +Actions, +Object, -Stages
%   role_actors/2         +Actions, -[requester-A, approver-A, payer-A, recorder-A]
%   lifecycle_gaps/3      +Target, +Actions, -Gaps        (P16-B)
%   role_gaps/3           +Target, +Actions, -Gaps        (P16-C)
%   outcome_analogy/2     +Direction, -Report             (P16-D, on the locked v2 record)
%   outcome_analogy/3     +Direction, +Record, -Report    (v2 | v3)

:- module(analogy, [validity_range/3, range_verdict/3, ranged_control_gap/6,
                    disbursement_class/1, role_objects/2, object_stages/3, role_actors/2,
                    lifecycle_gaps/3, role_gaps/3, outcome_analogy/2, outcome_analogy/3]).
:- use_module('../sempl_paths').

:- use_module(sempl(l3_signature), [l3_signature/2]).
:- use_module(sempl(control_audit), [class_members/2, generalized_control_gap/4, with_actions_override/3]).
:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(library(readutil)).
:- use_module(sempl(outcome_symmetry), []).
:- use_module(sempl(believable), []).
:- use_module(sempl(fragility_surface), []).

% ===========================================================================
% P16-A — validity ranges
% ===========================================================================

%! validity_range(+Class, +Exclude, -Range) is semidet.
%  The range of an analogy drawn from Class's members other than Exclude
%  (leave-one-out, as the control audit's reference majority is), so a member
%  is judged against the others and never against itself.
validity_range(Class, Exclude, range(Class, sources(Ds), size(Lo, Hi), core(Shapes, Transfers))) :-
    class_members(Class, Ms),
    exclude(==(Exclude), Ms, Ds), Ds \== [],
    findall(N-(L-T), ( member(D, Ds), source_actions(D, A), length(A, N),
                       l3_signature(actions(A), l3(_, transfers(T0), lifecycles(L0), _)),
                       sort(L0, L), sort(T0, T) ), Rows),
    pairs_keys_values(Rows, Ns, LTs), pairs_keys_values(LTs, Ls, Ts),
    min_list(Ns, Min), max_list(Ns, Max),
    % Band [min/3, 3·max]. Recorded deviation (2026-11-06, before any benchmark run):
    % the first band [min/2, 2·max] refused a genuine member (procure_to_pay in the
    % three-member verification class: 26 steps against 5..22).
    Lo is Min // 3, Hi is Max * 3,
    common(Ls, Shapes), common(Ts, Transfers).

%  Override-aware (the ablation benchmark reads injected actions).
source_actions(D, A) :-
    (   control_audit:actions_override(D, A0) -> A = A0 ; once(process_actions(D, A)) ).

common([S | Ss], C) :- foldl(intersect_with, Ss, S, C).
intersect_with(X, Acc, C) :- intersection(Acc, X, C).

%! range_verdict(+Range, +Actions, -Verdict) is det.
%  With fewer than three sources the core is the intersection of one or two
%  processes — too thin a regime to refuse a transfer on; a core mismatch is then
%  flagged as thin_range(...) (the size band still refuses).
range_verdict(range(_, sources(Ds), size(Lo, Hi), core(Shapes, Transfers)), Acts, Verdict) :-
    length(Acts, N),
    l3_signature(actions(Acts), l3(_, transfers(T), lifecycles(L), _)),
    findall(shape(S), ( member(S, Shapes), \+ memberchk(S, L) ), M1),
    findall(transfer(X), ( member(X, Transfers), \+ memberchk(X, T) ), M2),
    append(M1, M2, Missing),
    length(Shapes, NS), length(Transfers, NT), NC is NS + NT, length(Missing, NM),
    (   ( N < Lo ; N > Hi ) -> Verdict = refused(size(N, band(Lo, Hi)))
    ;   NM =:= 0 -> Verdict = in_range
    ;   NC > 0, NM * 2 =< NC -> Verdict = flagged(missing(Missing))
    ;   length(Ds, NSrc), NSrc < 3 -> Verdict = flagged(thin_range(sources(NSrc), missing(Missing)))
    ;   Verdict = refused(core(missing(Missing)))
    ).

%! ranged_control_gap(?Domain, ?Class, ?Verb, ?Siblings, -Range, -Verdict) is nondet.
%  generalized_control_gap/4 with the validity range of the class (without the
%  candidate) and the candidate's verdict. A refused transfer is still reported,
%  so the caller decides; the plain gap predicate is unchanged.
ranged_control_gap(Domain, Class, Verb, Sibs, Range, Verdict) :-
    generalized_control_gap(Domain, Class, Verb, Sibs),
    validity_range(Class, Domain, Range0),
    without_transferred(Range0, Verb, Range),
    source_actions(Domain, Acts),
    range_verdict(Range, Acts, Verdict).

%  The range must describe the regime the analogy holds in, not the property it
%  transfers: lifecycle shapes containing the transferred control's own
%  fundamental are dropped from the core (otherwise every gap would be "flagged"
%  for lacking itself).
without_transferred(range(C, S, Z, core(Shapes0, Ts)), Verb, range(C, S, Z, core(Shapes, Ts))) :-
    (   verb_pattern(Verb, F) -> exclude(memberchk(F), Shapes0, Shapes) ; Shapes = Shapes0 ).

% ===========================================================================
% Role objects and role actors of the disbursement class (P16-B, P16-C)
% ===========================================================================
%
% The class is the L3 disbursement class over the whole library
% (l3_signature:l3_disbursement_object/3 — accounting-1, accounting-2 and the
% stand-alone grant and tax processes). Objects and actors are aligned across
% siblings by STRUCTURAL ROLE, never by name:
%   source   the object the payment is created from (claim, match, payroll run)
%   payment  the object a record is later made from by the paying side
%   record   that record
%   requester creates the source; approver passes a decision gate on the source;
%   payer sends the payment; recorder creates the record.
% Role identification is deliberately weaker than class membership: it needs
% only the creation chain source -> payment -> record, so removing a later stage
% of an object (the benchmark's ablations) leaves the object identifiable.

%! disbursement_class(-Domains) is det.
disbursement_class(Ds) :-
    findall(D, ( process_library_registry:available_process(D),
                 once(process_actions(D, A)), once(l3_signature:l3_disbursement_object(A, _, _)) ), Ds0),
    sort(Ds0, Ds).

%! role_objects(+Actions, -Roles) is semidet.  Roles = [source-S, payment-P, record-R].
role_objects(Acts, [source-Src, payment-O, record-R]) :-
    (   l3_signature:l3_disbursement_object(Acts, O, R) -> true
    ;   % fallback when a stage the criterion needs was removed: the record is the
        % LAST creation made from a created object, and its input is the payment
        findall(R0-O0, ( member(action(_, RP, _, _, R0, O0, _), Acts), creation(RP), R0 \== O0,
                         member(action(_, CP0, _, _, O0, _, _), Acts), creation(CP0) ), Ch),
        last(Ch, R-O)
    ),
    once(( member(action(_, CP, _, _, O, Src, _), Acts), creation(CP), atom(Src), Src \== O )),
    once(( member(action(_, SCP, _, _, Src, _, _), Acts), creation(SCP) )).

creation(P) :- once(process_model:object_lifecycle_pattern(P, creation, _)).

%! object_stages(+Actions, +Object, -Stages) is det.  Sorted fundamentals on Object.
object_stages(Acts, O, Ss) :-
    findall(F, ( member(A, Acts), A = action(_, _, _, _, O, _, _), l3_signature:step_fundamental(A, F) ), Fs),
    sort(Fs, Ss).

%! role_actors(+Actions, -Actors) is det.  [requester-A, approver-A|none, payer-A|none, recorder-A|none]
role_actors(Acts, [requester-Rq, approver-Ap, payer-Py, recorder-Rc]) :-
    (   role_objects(Acts, [source-Src, payment-O, record-R])
    ->  first_actor(Acts, Src, creation, Rq),
        first_actor(Acts, Src, decision_gate, Ap),
        (   once(( member(A, Acts), A = action(_, _, Py0, _, O, _, _), l3_signature:step_fundamental(A, movement) ))
        ->  Py = Py0 ; Py = none ),
        first_actor(Acts, R, creation, Rc)
    ;   Rq = none, Ap = none, Py = none, Rc = none
    ).

first_actor(Acts, O, F, Actor) :-
    (   once(( member(A, Acts), A = action(_, _, Actor0, _, O, _, _), l3_signature:step_fundamental(A, F) ))
    ->  Actor = Actor0 ; Actor = none ).

class_actions(D, A) :- once(process_actions(D, A)).

% ===========================================================================
% P16-B — lifecycle analogy
% ===========================================================================

%! lifecycle_gaps(+Target, +Actions, -Gaps) is det.
%  Gaps = [lifecycle_gap(Role, Object, missing_stage(F), siblings(With))]: a stage
%  a strict majority of the OTHER class members' Role objects have, and the
%  target's Role object lacks. Target names the member left out (or `none`).
lifecycle_gaps(Target, Acts, Gaps) :-
    disbursement_class(Ds0), exclude(==(Target), Ds0, Ds),
    (   role_objects(Acts, Roles)
    ->  findall(lifecycle_gap(Role, Obj, missing_stage(F), siblings(With)),
                ( member(Role-Obj, Roles), object_stages(Acts, Obj, Own),
                  majority_stage(Ds, Role, F, With), \+ memberchk(F, Own) ),
                Gaps0),
        sort(Gaps0, Gaps)
    ;   Gaps = [no_role_objects]
    ).

majority_stage(Ds, Role, F, With) :-
    findall(D-Ss, ( member(D, Ds), class_actions(D, A), role_objects(A, Rs),
                    memberchk(Role-O, Rs), object_stages(A, O, Ss) ), Rows),
    findall(F0, ( member(_-Ss, Rows), member(F0, Ss) ), Fs0), sort(Fs0, Fs),
    member(F, Fs),
    findall(D, ( member(D-Ss, Rows), memberchk(F, Ss) ), With),
    length(Rows, N), length(With, K), K * 2 > N.

% ===========================================================================
% P16-C — role analogy
% ===========================================================================

%! role_gaps(+Target, +Actions, -Gaps) is det.
%  Gaps = [missing_role(Role, siblings(With)) | merged_roles(R1, R2, Actor, siblings(Sep))]
%  missing: a role a strict majority of the other members fill;
%  merged: two roles one actor holds here that a strict majority keep apart.
role_gaps(Target, Acts, Gaps) :-
    disbursement_class(Ds0), exclude(==(Target), Ds0, Ds),
    findall(D-RA, ( member(D, Ds), class_actions(D, A), role_actors(A, RA) ), Rows),
    length(Rows, N),
    role_actors(Acts, Own),
    findall(missing_role(Role, siblings(With)),
            ( member(Role-none, Own),
              findall(D, ( member(D-RA, Rows), memberchk(Role-X, RA), X \== none ), With),
              length(With, K), K * 2 > N ), Miss),
    findall(merged_roles(R1, R2, Actor, siblings(Sep)),
            ( nth1(I, Own, R1-Actor), Actor \== none, nth1(J, Own, R2-Actor2), J > I, Actor2 == Actor,
              findall(D, ( member(D-RA, Rows), memberchk(R1-X1, RA), memberchk(R2-X2, RA),
                           X1 \== none, X2 \== none, X1 \== X2 ), Sep),
              length(Sep, K), K * 2 > N ), Merged),
    append(Miss, Merged, Gaps0), sort(Gaps0, Gaps).

% ===========================================================================
% P16-D — outcome analogy and two-route confirmation
% ===========================================================================
%
% Phase XIV extended the 20 accounting processes with outcome branches
% (records/believable/<D>.pl, extended_process/2, recorded). A branch's
% label is a SPECIFIC state from the live capture (policy_violation); the
% recorded P14-B2 refinement links map it to the GENERIC registry state it
% refines (not_received, ...), or to `unclassified`.
%
%   analogy route   a sibling handles generic state G at a step with pattern P on
%                   an object of lifecycle shape Sh; transferred to every step of
%                   the target with the same pattern on an object of the same shape
%                   that does not handle G (validity range: the same outcome
%                   physics on the same kind of object, in L3 coordinates)
%   outcome route   the target's own unhandled registry facets
%                   (outcome_symmetry:unhandled_outcomes/2), siblings unused
%   confirmed       named by both routes, independently (the registry says the
%                   outcome can happen AND a sibling actually handles it)
% Both routes speak the registry's generic vocabulary, so for registry outcomes
% the analogy route can only CONFIRM (a precedent filter); what only analogy can
% name is a refinement the registry cannot express (`unclassified`), transferred
% as its specific state, specific(S).
%
% Two directions: `base` transfers the extended siblings' branches to each
% ORIGINAL process (would analogy have found what Phase XIV added?); `extended`
% transfers them among the EXTENDED processes (what does the suite still lack?).
% Precedent-based; read-only (the refinement store is loaded and cleared again).

%! outcome_analogy(+Direction, -Report) is det.
%  Direction = base | extended.
%  Report = outcome_analogy(Direction, confirmed(C), analogy_only(A), outcome_only(O), Rows)
%  Rows = [row(Domain, Step, Generic, Route, Evidence)] with Route in
%         confirmed | analogy_only | outcome_only, and Evidence = siblings([Y-Specific])
outcome_analogy(Direction, Result) :- outcome_analogy(Direction, v2, Result).

%  Record = v2 (the locked record) | v3 (the 2026-11-07 re-capture after S-6 adopted
%  unauthorized and late: the measured effect, C1)
outcome_analogy(Direction, Record, outcome_analogy(Direction, confirmed(NC), analogy_only(NA), outcome_only(NO), Rows)) :-
    setup_call_cleanup(load_refinements(Record), outcome_analogy_(Direction, Rows),
                       outcome_symmetry:clear_outcome_oracle),
    aggregate_all(count, member(row(_, _, _, confirmed, _), Rows), NC),
    aggregate_all(count, member(row(_, _, _, analogy_only, _), Rows), NA),
    aggregate_all(count, member(row(_, _, _, outcome_only, _), Rows), NO).

refinement_record(v2, 'refinements_v2.pl').
refinement_record(v3, 'refinements_v3.pl').

load_refinements(Record) :-
    refinement_record(Record, Name),
    outcome_symmetry:clear_outcome_oracle,
    believable:live_file(Name, F),
    outcome_symmetry:load_outcome_oracle_fixture(F).

outcome_analogy_(Direction, Rows) :-
    findall(D, fragility_surface:accounting_domain(D), Ds0), sort(Ds0, Ds),
    findall(D-E, ( member(D, Ds), extended(D, E) ), Ext),
    findall(D-T, ( member(D, Ds), target(Direction, D, Ext, T) ), Targets),
    % handled generic states per pattern, from each extended sibling
    findall(h(Y, P-Sh, G, S), ( member(Y-E, Ext), handled_generic(E, P, Sh, G, S) ), Handled),
    % a refinement the registry cannot express (unclassified) transfers as the
    % SPECIFIC state: a gap only the analogy route can name
    findall(h(Y, P-Sh, specific(S), S), ( member(Y-E, Ext), handled_specific(E, P, Sh, S) ), Spec),
    append(Handled, Spec, AllHandled),
    findall(R, ( member(D-T, Targets), target_rows(D, T, AllHandled, R) ), Rows0),
    append(Rows0, Rows1), sort(Rows1, Rows).

target(base, D, _, T) :- once(process_registry_structure(D, T)).
target(extended, D, Ext, T) :- memberchk(D-T, Ext).

process_registry_structure(D, T) :- process_library_registry:process_structured_actions(D, T).

extended(D, E) :-
    believable_file(D, F), exists_file(F),
    read_file_to_terms(F, Ts, []), memberchk(extended_process(D, E), Ts).

believable_file(D, F) :-
    sempl_root(Dir),
    format(atom(F), '~w/records/believable/~w.pl', [Dir, D]).

%  A generic state G handled at a step of pattern P whose object has lifecycle
%  shape Sh (with the specific label S).
handled_generic(E, P, Sh, G, S) :-
    outcome_symmetry:all_actions(E, Acts),
    member(action(Id, P, _, _, O, _, _), Acts),
    outcome_symmetry:handled_states(E, Id, States),
    member(S, States),
    generic_of(P, O, S, G), G \== unclassified,
    object_shape(Acts, O, Sh).

handled_specific(E, P, Sh, S) :-
    outcome_symmetry:all_actions(E, Acts),
    member(action(Id, P, _, _, O, _, _), Acts),
    outcome_symmetry:handled_states(E, Id, States),
    member(S, States),
    generic_of(P, O, S, unclassified),
    object_shape(Acts, O, Sh).

%  The validity range of an outcome transfer, in L3 coordinates: the object's
%  lifecycle shape (fundamentals over its life, repeats collapsed), so a failure
%  seen on a paid-out payment transfers to a paid-out payment, not to a note.
object_shape(Acts, O, Sh) :-
    findall(F, ( member(A, Acts), A = action(_, _, _, _, O, _, _), l3_signature:step_fundamental(A, F) ), Fs),
    l3_signature:collapse(Fs, Sh).

generic_of(P, O, S, G) :-
    (   outcome_symmetry:outcome_refinement(key(P, O), S, G0) -> G = G0
    ;   outcome_symmetry:registry_outcomes(action(x, P, a, t, O, b, r), ROs),
        memberchk(outcome(S, _, _, _), ROs) -> G = S
    ;   G = unclassified
    ).

target_rows(D, T, Handled, Rows) :-
    outcome_symmetry:all_actions(T, Acts),
    findall(Id-G, ( member(action(Id, P, _, _, O, _, _), Acts), object_shape(Acts, O, Sh),
                    member(h(Y, P-Sh, G, _), Handled), Y \== D,
                    \+ handles(T, Id, P, G) ), A0),
    sort(A0, ByAnalogy),
    outcome_symmetry:unhandled_outcomes(T, Facets),
    findall(Id-G, member(facet(Id, G, _, _), Facets), O0), sort(O0, ByOutcome),
    findall(row(D, Id, G, Route, siblings(Ev)),
            ( ( member(Id-G, ByAnalogy) ; member(Id-G, ByOutcome) ),
              ( memberchk(Id-G, ByAnalogy), memberchk(Id-G, ByOutcome) -> Route = confirmed
              ; memberchk(Id-G, ByAnalogy) -> Route = analogy_only
              ; Route = outcome_only ),
              memberchk(action(Id, P, _, _, O, _, _), Acts), object_shape(Acts, O, Sh),
              findall(Y-S, ( member(h(Y, P-Sh, G, S), Handled), Y \== D ), Ev0), sort(Ev0, Ev) ),
            Rows0),
    sort(Rows0, Rows).

handles(T, Id, _, specific(S)) :- !,
    outcome_symmetry:handled_states(T, Id, States), memberchk(S, States).
handles(T, Id, P, G) :-
    outcome_symmetry:all_actions(T, As),
    memberchk(action(Id, P, _, _, O, _, _), As),
    outcome_symmetry:handled_states(T, Id, States),
    member(S, States), generic_of(P, O, S, G), !.

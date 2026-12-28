% custody_families.pl — the remaining custody families (Phase XV / P15-C–P15-F, W5-L)
%                       and tabled provenance chains (Phase XIX / D-4)
%
% docs/sempl_next_steps.md "Phase XV — Chain-of-Custody Discovery, Widened". Each
% family reads a process as custody — who holds which object, when, and what
% happens to it — and names a candidate, not a verdict (Phase XV integrity note).
%
% P15-C  orphan / dead-end custody (custody_gaps/2)
%          orphan    a created object nothing touches afterwards
%          dead_end  touched afterwards only by being looked at (reviewed,
%                    compared), never consumed into another object, handed off,
%                    archived or destroyed
%        The process's final object (the last step's) is its outcome, not a gap.
% P15-D  custody without authority, every class of the control_audit class layer
%        (authority_gaps/3)
%          self_approval  the control is performed by the actor who prepared
%                         (created) the object it controls
%          no_custody     the controller never held the object before acting on it
% P15-E  copy versus transfer (copy_transfer_gaps/2): the sender acts on an object
%        after sending it (without receiving it back)
%          physical       a violation: a physical thing cannot be in two places
%          informational  a copy: flagged for an explicit versioning decision
%          (context from process_ontology:resolved_entity_context/3; `unknown`
%          when no process declares it)
% P15-F  provenance completeness (provenance_gaps/3): an object that reaches a
%        sensitive consumer (the creation of a class sensitive output from it) is
%        flagged when no attribution step (record, confirm, authenticate) on it
%        falls after the last step at which any actor who could have modified it
%        held it. "Could have modified" runs along its custody chain: the holders
%        of the object and of every object it was derived from (derived_from/3).
% D-4    derived_from/3 is TABLED (SLG resolution): it terminates on cyclic
%        derivations (rework loops) and is checked against the procedural
%        breadth-first version derived_from_bfs/3, answer for answer.
%
% Read-only and deterministic.
%
% Exported predicates:
%   custody_gaps/2          +Actions, -Gaps        [gap(Kind, Object, CreatedAt)]
%   authority_gaps/3        +Domain, +Class, -Gaps [gap(Kind, Step, Actor, Object)]
%   principal_gaps/2        +Domain, -Gaps         [gap(no_principal, Step, Actor, Object)]
%   copy_transfer_gaps/2    +Actions, -Gaps        [gap(Kind, Object, SentAt, UsedAt)]
%   provenance_gaps/3       +Domain, +Class, -Gaps [gap(Object, Consumer, Holders)]
%   derived_from/3          +ActionsKey, ?Object, ?Ancestor   (tabled)
%   derived_from_bfs/3      +Actions, +Object, -Ancestors     (procedural reference)
%   attribution_verb/1      ?Verb

:- module(custody_families, [custody_gaps/2, authority_gaps/3, principal_gaps/2, copy_transfer_gaps/2,
                             provenance_gaps/3, derived_from/3, derived_from_bfs/3,
                             attribution_verb/1, with_derivation_table/2]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_model), [object_lifecycle_pattern/3]).
:- use_module(sempl(l3_signature), [step_fundamental/2]).
:- use_module(sempl(control_audit), [sensitive_output/3, controls_gating/3, with_actions_override/3]).
:- use_module(sempl(process_ontology), [resolved_entity_context/3]).
:- use_module(sempl(slot_types), [entity_class/3]).
:- use_module(sempl_data(delegation), [acts_for/4, natural_process/1]).
:- use_module(sempl_data(outcome_space), [receiving_pattern/1]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).

creation(P) :- once(object_lifecycle_pattern(P, creation, _)).
uses(action(_, _, _, _, O, X, _), U) :- ( O == U ; X == U ).

% ===========================================================================
% P15-C — orphan and dead-end custody
% ===========================================================================

%! custody_gaps(+Actions, -Gaps) is det.
custody_gaps(Acts, Gaps) :-
    (   last(Acts, action(_, _, _, _, Final, _, _)) -> true ; Final = none ),
    findall(gap(Kind, O, Id),
            ( nth1(K, Acts, action(Id, P, _, _, O, _, _)), creation(P), O \== Final,
              \+ ( nth1(K0, Acts, action(_, P0, _, _, O, _, _)), K0 < K, creation(P0) ),
              \+ fate(Acts, K, O),
              (   \+ ( nth1(J, Acts, A2), J > K, uses(A2, O) ) -> Kind = orphan ; Kind = dead_end ) ),
            Gaps0),
    sort(Gaps0, Gaps).

%  What can happen to an object after step K that is a real fate: it is consumed
%  (the input of a later creation), handed off (an outbound movement), or archived
%  or destroyed (the destruction fundamental).
fate(Acts, K, O) :-
    nth1(J, Acts, A), J > K, A = action(_, P, _, _, O2, X, _),
    (   X == O, creation(P), O2 \== O
    ;   O2 == O, step_fundamental(A, F), memberchk(F, [movement, destruction])
    ), !.

% ===========================================================================
% P15-D — custody without authority, every class
% ===========================================================================

%! authority_gaps(+Domain, +Class, -Gaps) is det.
%  For every control step gating the class sensitive output (controls_gating/3):
%  the object it controls, who prepared it, who controls it, and whether the
%  controller held it first. Override-aware (the seeded benchmark reads injected
%  actions through control_audit's override).
authority_gaps(D, C, Gaps) :-
    control_audit:audit_actions(D, Acts),
    controls_gating(D, C, Verbs),
    (   sensitive_output(D, C, Sens), nth1(KS, Acts, action(_, _, _, _, Sens, _, _)) -> true ; KS = 0 ),
    findall(gap(Kind, Id, Ctl, Oc),
            ( nth1(KC, Acts, action(Id, V, Ctl, _, Oc, _, _)), memberchk(V, Verbs), KC < KS,
              preparer(Acts, KC, Oc, Prep),
              (   Ctl == Prep -> Kind = self_approval
              ;   \+ held_before(Acts, KC, Ctl, Oc) -> Kind = no_custody
              ) ),
            Gaps0),
    sort(Gaps0, Gaps).

%! principal_gaps(+Domain, -Gaps) is det.
%  Work 7 B1b, adopted 2026-11-12 (data/delegation.pl): the third kind of custody
%  without authority. An AUTOMATED decision — a decision_gate step whose actor is a
%  system component — needs a principal who answers for it: an acts_for/4 declaration
%  naming a person or organisation. Natural processes are exempt. Override-aware.
principal_gaps(D, []) :- natural_process(D), !.
principal_gaps(D, Gaps) :-
    control_audit:audit_actions(D, Acts),
    findall(gap(no_principal, Id, A, O),
            ( member(action(Id, V, A, _, O, _, _), Acts), verb_pattern(V, decision_gate),
              entity_class(D, A, system_component),
              \+ ( acts_for(D, A, P, decision_gate), entity_class(D, P, C),
                    memberchk(C, [individual_person, organization]) ) ),
            G0),
    sort(G0, Gaps).

%  The actor who created the object (the last creation of it before step K).
preparer(Acts, K, O, Prep) :-
    findall(A, ( nth1(J, Acts, action(_, P, A, _, O, _, _)), J < K, creation(P) ), As),
    last(As, Prep).

held_before(Acts, K, Actor, O) :-
    nth1(J, Acts, action(_, P, Actor, _, O, _, _)), J < K,
    ( receiving_pattern(P) ; creation(P) ), !.

% ===========================================================================
% P15-E — copy versus transfer
% ===========================================================================

%! copy_transfer_gaps(+Actions, -Gaps) is det.
copy_transfer_gaps(Acts, Gaps) :-
    findall(gap(Kind, O, SId, UId),
            ( nth1(KS, Acts, action(SId, SP, Y, _, O, To, _)), outbound(SP), To \== Y,
              nth1(KU, Acts, AU), KU > KS, AU = action(UId, UP, Y, _, _, _, _), uses(AU, O),
              \+ receiving_pattern(UP), \+ outbound(UP),
              \+ ( nth1(KR, Acts, action(_, RP, Y, _, O, _, _)), KR > KS, KR < KU, receiving_pattern(RP) ),
              \+ ( nth1(KC, Acts, action(_, CP, _, _, O, _, _)), KC > KS, KC < KU, creation(CP) ),
              entity_kind(O, Kind) ),
            Gaps0),
    sort(Gaps0, Gaps).

outbound(P) :- verb_pattern(P, movement), \+ receiving_pattern(P).

entity_kind(O, Kind) :-
    (   resolved_entity_context(O, physical, _) -> Kind = physical_violation
    ;   resolved_entity_context(O, informational, _) -> Kind = informational_copy
    ;   Kind = unknown_context
    ).

% ===========================================================================
% P15-F — provenance completeness (D-4: the derivation chain is tabled)
% ===========================================================================

attribution_verb(record).
attribution_verb(confirm).
attribution_verb(authenticate).

%! provenance_gaps(+Domain, +Class, -Gaps) is det.
provenance_gaps(D, C, Gaps) :-
    control_audit:audit_actions(D, Acts),
    (   sensitive_output(D, C, Sens),
        nth1(KS, Acts, action(CId, CP, _, _, Sens, O, _)), creation(CP), atom(O), O \== Sens
    ->  with_derivation_table(Acts,
            ( holders(Acts, KS, O, Holders, LastHeld),
              (   attributed(Acts, LastHeld, KS, O) -> Gaps = []
              ;   Gaps = [gap(O, CId, Holders)] ) ))
    ;   Gaps = []
    ).

%  Everyone who held O, or any object O was derived from, before step KS; and the
%  position of the last step at which O itself changed hands or was modified.
holders(Acts, KS, O, Holders, LastHeld) :-
    findall(A, ( derived_from(current, O, Anc), member(X, [O, Anc]),
                 nth1(J, Acts, action(_, P, A, _, X, _, _)), J < KS,
                 ( creation(P) ; receiving_pattern(P) ; P == modify ) ), Hs0),
    findall(A, ( nth1(J, Acts, action(_, P, A, _, O, _, _)), J < KS,
                 ( creation(P) ; receiving_pattern(P) ; P == modify ) ), Hs1),
    append(Hs0, Hs1, Hs2), sort(Hs2, Holders),
    findall(J, ( nth1(J, Acts, action(_, P, _, _, O, _, _)), J < KS,
                 ( creation(P) ; receiving_pattern(P) ; P == modify ) ), Js),
    ( Js == [] -> LastHeld = 0 ; max_list(Js, LastHeld) ).

attributed(Acts, After, Before, O) :-
    nth1(J, Acts, action(_, V, _, _, O, _, _)), J > After, J < Before, attribution_verb(V), !.

% --- D-4: the derivation relation, tabled -----------------------------------------
%
% derived_from(Key, O, Anc): Anc is an object O was (transitively) created from.
% The edges are read from the actions installed for Key by with_derivation_table/2;
% the table is abolished on exit, so different processes never share answers.

:- table derived_from/3.
:- dynamic derivation_edge/3.

derived_from(K, O, Anc) :- derivation_edge(K, O, Anc).
derived_from(K, O, Anc) :- derivation_edge(K, O, Mid), derived_from(K, Mid, Anc).

%! with_derivation_table(+Actions, :Goal) is semidet.
:- meta_predicate with_derivation_table(+, 0).
with_derivation_table(Acts, Goal) :-
    setup_call_cleanup(
        ( abolish_all_tables, retractall(derivation_edge(current, _, _)),
          forall(edge(Acts, O, Src), assertz(derivation_edge(current, O, Src))) ),
        once(Goal),
        ( retractall(derivation_edge(current, _, _)), abolish_all_tables )).

edge(Acts, O, Src) :-
    member(action(_, P, _, _, O, Src, _), Acts), creation(P), atom(Src), Src \== O.

%! derived_from_bfs(+Actions, +Object, -Ancestors) is det.
%  The procedural reference: breadth-first over the same edges, with a visited set.
derived_from_bfs(Acts, O, Ancestors) :-
    bfs(Acts, [O], [O], Seen), subtract(Seen, [O], A0), sort(A0, Ancestors0),
    (   memberchk(O, Ancestors0) -> Ancestors = Ancestors0
    ;   cycle_back(Acts, O, Seen) -> sort([O | Ancestors0], Ancestors)
    ;   Ancestors = Ancestors0
    ).
bfs(_, [], Seen, Seen).
bfs(Acts, [X | Q], Seen, Out) :-
    findall(Y, ( edge(Acts, X, Y), \+ memberchk(Y, Seen) ), Ys0), sort(Ys0, Ys),
    append(Seen, Ys, Seen1), append(Q, Ys, Q1),
    bfs(Acts, Q1, Seen1, Out).
%  O is its own ancestor when some reachable object was created from O.
cycle_back(Acts, O, Seen) :- member(X, Seen), edge(Acts, X, O), !.

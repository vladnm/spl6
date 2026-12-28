% l3_hygiene.pl — one audit for every L3 component (Phase XVIII / S-2, W5-N)
%
% docs/sempl_next_steps.md "Phase XVIII", S-2; ../AIFramework/5-Work5_Directions.md
% §4E T2.4. registry_hygiene.pl audits the verb/pattern layers; this module audits
% the L3 components added since — the outcome space (data/outcome_space.pl) and the
% condition taxonomy (data/condition_kinds.pl) — for agreement with the verb layer
% (cnl_ontology:verb_pattern/2) and with each other.
%
% The checks run over a REGISTRY VIEW passed as data (registry_view/1 builds the
% live one), so tests can seed drift without asserting anything. Kept apart from
% registry_hygiene_report/2 on purpose: that report's term shape feeds the D0
% discovery harness and the benchmark guardrails, and must not change.
%
% FAILURES (any one fails the audit):
%   unregistered_pattern(P)        pattern-specific outcomes for an unknown verb
%   receiving_not_movement(P)      a receiving pattern that is not a movement verb
%   fundamental_without_outcomes(F) a verb fundamental with no alternative outcomes
%   bad_handling(H)                a handling class outside the whitelist
%   undescribed_condition(C)       a registry condition with no description
%   untyped_condition(C)           a registry condition with no L3 kind
%   unknown_kind(C, K)             a condition typed with an undeclared kind
%   stale_typing(C)                a typing for a condition the registry lacks
%   unchecked_kind(K)              a kind no discovery method can check
% INFORMATION (reported, never a failure):
%   kind_without_registry_condition(K) — evidence the generic outcome registry is
%   thin for that kind (Phase XIV Finding 4: authority and timing).
%
% Exported predicates:
%   registry_view/1          -View
%   l3_hygiene_report/2      +View, -report(Failures, Info)
%   l3_hygiene_report/1      -report(Failures, Info)          (live view)
%   print_l3_hygiene_report/1 +Report

:- module(l3_hygiene, [
    registry_view/1,
    l3_hygiene_report/2,
    l3_hygiene_report/1,
    print_l3_hygiene_report/1
]).
:- use_module('../sempl_paths').

:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(outcome_space), [alternative_outcome/4, pattern_alternative_outcome/4,
                                        receiving_pattern/1, handling_class/1,
                                        condition_description/2]).
:- use_module(sempl_data(condition_kinds), [condition_kind/2, kind_checked_by/2,
                                          registry_condition_kind/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).

%! registry_view(-View) is det.
%  view(Verbs, Outcomes, PatternOutcomes, Receiving, Handlings, Descriptions,
%       Kinds, Typing, CheckedBy) — every list built from the live registries.
registry_view(view(Verbs, Outs, POuts, Recv, Hs, Descs, Kinds, Typing, Checked)) :-
    findall(P-F, verb_pattern(P, F), Verbs),
    findall(o(F, S, C, H), alternative_outcome(F, S, C, H), Outs),
    findall(o(P, S, C, H), pattern_alternative_outcome(P, S, C, H), POuts),
    findall(P, receiving_pattern(P), Recv),
    findall(H, handling_class(H), Hs),
    findall(C, condition_description(C, _), Descs),
    findall(K, condition_kind(K, _), Kinds),
    findall(C-K, registry_condition_kind(C, K), Typing),
    findall(K-M, kind_checked_by(K, M), Checked).

l3_hygiene_report(Report) :-
    registry_view(V),
    l3_hygiene_report(V, Report).

%! l3_hygiene_report(+View, -Report) is det.  Report = report(Failures, Info).
l3_hygiene_report(view(Verbs, Outs, POuts, Recv, Hs, Descs, Kinds, Typing, Checked),
                  report(Failures, Info)) :-
    findall(C, ( member(o(_, _, C, _), Outs) ; member(o(_, _, C, _), POuts) ), Cs0),
    sort(Cs0, Conds),
    findall(F, member(_-F, Verbs), Fs0), sort(Fs0, Funds),
    findall(Fail,
            (   member(o(P, _, _, _), POuts), \+ memberchk(P-_, Verbs),
                Fail = unregistered_pattern(P)
            ;   member(P, Recv), \+ memberchk(P-movement, Verbs),
                Fail = receiving_not_movement(P)
            ;   member(F, Funds), \+ memberchk(o(F, _, _, _), Outs),
                Fail = fundamental_without_outcomes(F)
            ;   ( member(o(_, _, _, H), Outs) ; member(o(_, _, _, H), POuts) ),
                \+ memberchk(H, Hs),
                Fail = bad_handling(H)
            ;   member(C, Conds), \+ memberchk(C, Descs),
                Fail = undescribed_condition(C)
            ;   member(C, Conds), \+ memberchk(C-_, Typing),
                Fail = untyped_condition(C)
            ;   member(C-K, Typing), \+ memberchk(K, Kinds),
                Fail = unknown_kind(C, K)
            ;   member(C-_, Typing), \+ memberchk(C, Conds),
                Fail = stale_typing(C)
            ;   member(K, Kinds), \+ memberchk(K-_, Checked),
                Fail = unchecked_kind(K)
            ),
            F0),
    sort(F0, Failures),
    findall(kind_without_registry_condition(K),
            ( member(K, Kinds), \+ ( member(C-K, Typing), memberchk(C, Conds) ) ),
            I0),
    sort(I0, Info).

%! print_l3_hygiene_report(+Report) is det.
print_l3_hygiene_report(report(Failures, Info)) :-
    length(Failures, NF),
    format('L3 hygiene (outcome space + condition kinds): ~w failure(s).~n', [NF]),
    forall(member(F, Failures), format('  FAIL ~q~n', [F])),
    forall(member(I, Info), format('  info ~q~n', [I])).

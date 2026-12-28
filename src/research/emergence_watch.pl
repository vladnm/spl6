% emergence_watch.pl — the observatory for the §7 watch-list (Phase XXI / W5-E)
%
% docs/sempl_next_steps.md, Phase XXI; ../AIFramework/5-Work5_Directions.md §7. Not a
% capability: an instrument, defined before it is read, so the new quality the
% programme looks for can neither be assumed early nor missed. Each indicator is a
% function of an EVENT LOG; the natural log is assembled from the records:
%
%   adoption(...)        data/adoption_log.pl (governed adoptions into the live model)
%   lift(...)            data/continual_history.pl: a fall in F on an UNCHANGED case
%                        at a transition that changed OTHER cases
%   controller(...)      natural attempt-controller transcripts (none recorded yet)
%   outcome_adoption(...) outcome conditions adopted into the live model (none yet)
%   assumption_flag(...) W5-B flags with their human verdict (none recorded yet)
%
% The seven indicators (§7), operational definitions:
%   1 unprompted_frontier_reduction  an adoption whose origin is a self-generated
%                                    epistemic-drive probe (no injected problem)
%   2 cross_domain_lift              a lift event: F falls on an unchanged covered case
%                                    at a transition whose change touched other cases
%   3 compounding                    over >= 5 adoptions with recorded attempt counts,
%                                    the attempts per adoption fall (slope < 0);
%                                    `undefined` with fewer
%   4 second_order_surprise          a W5-B flag on a fact with no prior assumption /
%                                    convention / L2 annotation, confirmed by a human
%   5 question_revision              a controller transcript: refine_problem_definition,
%                                    then a verified solution, and no new method
%   6 outcome_to_condition           an adopted outcome condition with no sibling
%                                    precedent whose absorption lowered Q
%   7 stability_under_gate           every counted event above happened with the
%                                    guardrails green and live_mutation 0
% No indicator is claimed from an event without its provenance. Deterministic;
% asserts nothing.
%
% Exported predicates:
%   natural_log/1      -Events
%   indicator/3        +Name, +Events, -Value
%   watch_report/2     +Events, -Report   [ind(Name, Value)]

:- module(emergence_watch, [natural_log/1, indicator/3, watch_report/2, indicator_name/1]).
:- use_module('../sempl_paths').

:- use_module(sempl(continual), [history/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- use_module(library(aggregate), [aggregate_all/3]).

indicator_name(unprompted_frontier_reduction).
indicator_name(cross_domain_lift).
indicator_name(compounding).
indicator_name(second_order_surprise).
indicator_name(question_revision).
indicator_name(outcome_to_condition).
indicator_name(stability_under_gate).

data_file(Name, F) :-
    sempl_root(Dir),
    atomic_list_concat([Dir, '/data/', Name], F).

%! natural_log(-Events) is det.
natural_log(Events) :-
    data_file('adoption_log.pl', AF), read_file_to_terms(AF, As0, []),
    include([T]>>(T = adoption(_, _, _, _, _, _, _)), As0, As),
    findall(E, lift_event(E), Ls),
    append(As, Ls, Events).

%  A fall on an unchanged case at a transition that changed other cases.
lift_event(lift(C2, D, M, V1, V2, changed(Changed))) :-
    history(States),
    nextto(state(_, _, _, _, R1), state(_, C2, _, _, R2), States),
    findall(X, ( member(d(X, _, _, _, H1), R1), memberchk(d(X, _, _, _, H2), R2), H1 \== H2 ), Changed),
    Changed \== [],
    member(d(D, Rest1, Run1, true, H), R1), memberchk(d(D, Rest2, Run2, _, H), R2),
    member(M-V1-V2, [rest-Rest1-Rest2, run-Run1-Run2]),
    number(V1), number(V2), V1 - V2 > 1.0e-9.

%! indicator(+Name, +Events, -Value) is det.
%  Value = count(N, Provenance) | slope(S, N) | undefined(Why) | holds(Bool, N)
indicator(unprompted_frontier_reduction, Es, count(N, Ids)) :-
    findall(Id, member(adoption(Id, _, _, _, origin(epistemic_drive(_)), _, _), Es), Ids), length(Ids, N).
indicator(cross_domain_lift, Es, count(N, Ls)) :-
    findall(C-D, member(lift(C, D, _, _, _, _), Es), Ls0), sort(Ls0, Ls), length(Ls, N).
indicator(compounding, Es, V) :-
    findall(N, ( member(adoption(_, _, _, _, _, _, attempts(N)), Es), integer(N) ), Ns),
    length(Ns, K),
    (   K < 5 -> V = undefined(attempt_counts_recorded(K, needed(5)))
    ;   numlist(1, K, Xs), slope(Xs, Ns, S), V = slope(S, K)
    ).
indicator(second_order_surprise, Es, count(N, Ids)) :-
    findall(Id, member(assumption_flag(Id, _, annotated(false), human(confirmed)), Es), Ids), length(Ids, N).
indicator(question_revision, Es, count(N, Ids)) :-
    findall(Id, ( member(controller(Id, Moves, solved(true), new_method(false)), Es),
                  memberchk(refine_problem_definition, Moves) ), Ids), length(Ids, N).
indicator(outcome_to_condition, Es, count(N, Ids)) :-
    findall(Id, ( member(outcome_adoption(Id, sibling_free(true), q(Q0, Q1)), Es), Q1 < Q0 ), Ids), length(Ids, N).
indicator(stability_under_gate, Es, holds(Ok, N)) :-
    findall(E, ( member(E, Es), counted(E) ), Cs), length(Cs, N),
    (   forall(member(E, Cs), \+ member(gate_breach(E), Es)) -> Ok = true ; Ok = false ).

counted(adoption(_, _, _, _, _, _, _)).
counted(lift(_, _, _, _, _, _)).
counted(controller(_, _, solved(true), _)).
counted(outcome_adoption(_, _, _)).

%  Least-squares slope of Ys on Xs.
slope(Xs, Ys, S) :-
    length(Xs, N), sum_list(Xs, SX), sum_list(Ys, SY),
    foldl([X, Y, A0, A]>>(A is A0 + X * Y), Xs, Ys, 0, SXY),
    foldl([X, A0, A]>>(A is A0 + X * X), Xs, 0, SXX),
    D is N * SXX - SX * SX,
    ( D =:= 0 -> S = 0 ; S is (N * SXY - SX * SY) / D ).

%! watch_report(+Events, -Report) is det.
watch_report(Es, Report) :-
    findall(ind(N, V), ( indicator_name(N), indicator(N, Es, V) ), Report).

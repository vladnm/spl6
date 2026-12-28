% test_l3_hygiene.pl — Phase XVIII / S-2 regression suite (src/l3_hygiene.pl)
%
% One audit for the L3 components added since the verb-layer audit: the outcome
% space and the condition taxonomy. Clean on the live registries; every seeded
% drift is flagged; kinds with no registry condition are reported as information
% (docs/sempl_next_steps.md "Phase XVIII", S-2). Standalone:
%   swipl -q -g "consult('tests/test_l3_hygiene'),(run_l3_hygiene_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_l3_hygiene, [run_l3_hygiene_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(l3_hygiene)).
:- use_module('../data/condition_kinds').

run_l3_hygiene_tests :- run_tests(l3_hygiene).

%  Seed one drift into the live view and return the failures.
drift(Edit, Failures) :-
    registry_view(V0),
    call(Edit, V0, V1),
    l3_hygiene_report(V1, report(Failures, _)).

add_pattern_outcome(view(V, O, PO, R, H, D, K, T, C), view(V, O, [o(no_such_verb, s, receiver_exists, retry) | PO], R, H, D, K, T, C)).
add_untyped_condition(view(V, O, PO, R, H, D, K, T, C), view(V, [o(movement, s, brand_new_condition, retry) | O], PO, R, H, [brand_new_condition | D], K, T, C)).
add_bad_kind(view(V, O, PO, R, H, D, K, T, C), view(V, O, PO, R, H, D, K, [receiver_exists-mood | T], C)).
add_stale_typing(view(V, O, PO, R, H, D, K, T, C), view(V, O, PO, R, H, D, K, [ghost_condition-validity | T], C)).
add_bad_handling(view(V, O, PO, R, H, D, K, T, C), view(V, [o(movement, s2, receiver_exists, pray) | O], PO, R, H, D, K, T, C)).
drop_checker(view(V, O, PO, R, H, D, K, T, C), view(V, O, PO, R, H, D, K, T, C1)) :- exclude(==(timing-outcome_symmetry), C, C1).

:- begin_tests(l3_hygiene).

test(live_registries_are_clean) :-
    l3_hygiene_report(report(F, _)), F == [].

%  Until 2026-11-07 authority and timing had no registry condition (S-1 Finding 6:
%  the live evidence filled exactly the kinds the registry lacked). The S-6
%  revision added `actor_authorized` (authority) and `within_deadline` (timing).
test(every_kind_now_has_a_registry_condition) :-
    l3_hygiene_report(report(_, Info)),
    Info == [].

test(every_registry_condition_has_a_declared_kind) :-
    forall(registry_condition_kind(_, K), condition_kind(K, _)).

test(outcome_for_unregistered_verb_is_flagged) :-
    drift(add_pattern_outcome, F), memberchk(unregistered_pattern(no_such_verb), F).

test(untyped_condition_is_flagged) :-
    drift(add_untyped_condition, F), memberchk(untyped_condition(brand_new_condition), F).

test(undeclared_kind_is_flagged) :-
    drift(add_bad_kind, F), memberchk(unknown_kind(receiver_exists, mood), F).

test(stale_typing_is_flagged) :-
    drift(add_stale_typing, F), memberchk(stale_typing(ghost_condition), F).

test(bad_handling_is_flagged) :-
    drift(add_bad_handling, F), memberchk(bad_handling(pray), F).

test(kind_no_method_can_check_is_flagged) :-
    drift(drop_checker, F), memberchk(unchecked_kind(timing), F).

:- end_tests(l3_hygiene).

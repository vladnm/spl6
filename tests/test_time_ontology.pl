% test_time_ontology.pl
%
% Tests for the temporal-point ordering facility added to time_ontology.pl:
% ordering actions with coinciding slots by the TIME of their object result,
% in both qualitative (morning/evening) and precise (number + unit) forms,
% including before/after comparison and difference computation.

:- use_module(library(plunit)).
:- use_module('../data/time_ontology').

:- begin_tests(time_ontology_points).

% --- Qualitative ordering: "morning before evening" ------------------------

test(qualitative_morning_before_evening) :-
    assertion(time_point_before(morning, evening)),
    assertion(time_point_after(evening, morning)),
    assertion(\+ time_point_before(evening, morning)).

test(qualitative_full_cycle_is_ordered) :-
    assertion(time_point_before(dawn, morning)),
    assertion(time_point_before(morning, noon)),
    assertion(time_point_before(noon, evening)),
    assertion(time_point_before(evening, night)),
    assertion(time_point_before(night, midnight)).

test(qualitative_same_phase_is_same) :-
    assertion(time_point_same(noon, midday)),     % synonyms, equal rank
    assertion(time_point_compare(same, morning, morning)).

test(qualitative_difference_is_phase_gap) :-
    time_point_difference(morning, evening, D),
    assertion(D =:= 3),                            % evening(6) - morning(3)
    time_point_difference(evening, morning, D2),
    assertion(D2 =:= -3).                          % signed: B before A

% --- Precise ordering: number + separate unit ------------------------------

test(precise_same_unit_before_after) :-
    assertion(time_point_before(time_value(1, days), time_value(366, days))),
    assertion(time_point_after(time_value(366, days), time_value(1, days))).

test(precise_same_unit_difference_keeps_unit) :-
    time_point_difference(time_value(1, days), time_value(366, days), Diff),
    assertion(Diff == time_value(365, days)).

test(precise_difference_signed) :-
    time_point_difference(time_value(366, days), time_value(1, days), Diff),
    assertion(Diff == time_value(-365, days)).

test(precise_cross_unit_normalised_to_seconds) :-
    % 2 hours vs 90 minutes: 90 min = 5400 s, 2 h = 7200 s, so 90 min is before.
    assertion(time_point_before(time_value(90, minutes), time_value(2, hours))),
    time_point_difference(time_value(90, minutes), time_value(2, hours), Diff),
    assertion(Diff == time_value(1800, seconds)).   % 7200 - 5400

test(precise_unit_normalisation) :-
    time_value_seconds(time_value(1, days), S1), assertion(S1 =:= 86400),
    time_value_seconds(time_value(15, minutes), S2), assertion(S2 =:= 900),
    time_value_seconds(time_value(2, years), S3), assertion(S3 =:= 63072000).

% --- Kind discipline: qualitative and precise are not mixed ----------------

test(kinds_are_classified) :-
    assertion(time_point_kind(morning, qualitative)),
    assertion(time_point_kind(time_value(5, days), precise)).

test(mixed_kinds_do_not_compare, [fail]) :-
    time_point_compare(_, morning, time_value(5, days)).

test(unknown_phase_is_not_a_time_point, [fail]) :-
    time_point_kind(banana, _).

:- end_tests(time_ontology_points).

run_time_ontology_tests :-
    run_tests(time_ontology_points).

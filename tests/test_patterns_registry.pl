% Regression tests for the verb-pattern registry.

:- use_module(library(plunit), [run_tests/1]).
:- use_module('../data/patterns').

:- begin_tests(patterns_registry).

label_text(Label, Text) :-
    format(string(Text), '~w', [Label]).

test(pattern_registry_enumerates_all_surface_labels) :-
    findall(Code-Label, pattern(Code, Label), Pairs),
    length(Pairs, Count),
    Count = 70,   % 69 before Work 7 O-1 (terminate, 2026-11-15)
    pattern(cnf(), ConfirmLabel),
    pattern(apr(), ApproveLabel),
    pattern(aut(), AuthenticateLabel),
    pattern(mnt(), MonitorLabel),
    pattern(auz(), AuthorizeLabel),
    label_text(ConfirmLabel, "confirm"),
    label_text(ApproveLabel, "approve"),
    once((member(snd()-NotifyLabel, Pairs), label_text(NotifyLabel, "notify"))),
    label_text(NotifyLabel, "notify"),
    label_text(MonitorLabel, "monitor"),
    label_text(AuthorizeLabel, "authorize"),
    label_text(AuthenticateLabel, "authenticate").

test(pattern_atom_registry_enumerates_all_canonical_atoms) :-
    findall(Code-Verb, pattern_atom(Code, Verb), Pairs),
    length(Pairs, Count),
    Count = 35,   % 34 before Work 7 O-1 (terminate)
    memberchk(apr()-approve, Pairs),
    memberchk(aut()-authenticate, Pairs),
    memberchk(mnt()-monitor, Pairs),
    memberchk(auz()-authorize, Pairs),
    memberchk(snd()-notify, Pairs),
    memberchk(plc()-transfer, Pairs).

test(pattern_direction_registry_enumerates_all_directions) :-
    findall(Code-Direction, pattern_direction(Code, Direction), Pairs),
    length(Pairs, Count),
    Count = 48,   % 47 before Work 7 O-1 (terminate)
    memberchk(cnf()-neutral, Pairs),
    memberchk(lrn()-receptor, Pairs),
    memberchk(snd()-source, Pairs),
    memberchk(mnt()-neutral, Pairs),
    memberchk(auz()-neutral, Pairs),
    memberchk(aut()-neutral, Pairs).

test(workflow_gate_registry_enumerates_all_gate_patterns) :-
    findall(Code-GateType, pattern_workflow_gate(Code, GateType), Pairs),
    Pairs = [cnf()-decision_gate, apr()-decision_gate, aut()-authorization_gate, auz()-authorization_gate].

% D6: the destruction-class verbs exercised by the D5 clinical-trials process are
% registered across the pattern registry and resolve to the destruction fundamental.
test(destruction_verbs_are_registered) :-
    pattern(arc(), ArchiveLabel), label_text(ArchiveLabel, "archive"),
    pattern(dsc(), DiscardLabel), label_text(DiscardLabel, "discard"),
    pattern_atom(arc(), archive),
    pattern_atom(dsc(), discard),
    pattern_fundamental(arc(), destruction),
    pattern_fundamental(dsc(), destruction).

:- end_tests(patterns_registry).

run_patterns_registry_tests :-
    run_tests(patterns_registry).
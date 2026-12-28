% test_slot_types.pl — Work 7 B2: the semantic types of a step's slots
%
% The rules (data/slot_types.pl) and the checker (src/semantic/slot_types.pl). Locks
% the intact-library findings (records/work7/b2/triage.md) and checks one seeded
% violation per rule on procure_to_pay; the full benchmark is
% scripts/work7/b2_benchmark.pl (322/322 recall and precision).
% Standalone:
%   swipl -q -g "consult('tests/test_slot_types'),(run_slot_types_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_slot_types, [run_slot_types_tests/0]).
:- use_module('../src/sempl_paths').
:- use_module(library(plunit)).
:- use_module(library(lists)).
:- use_module(sempl(slot_types)).
:- use_module(sempl(process_library_registry), [available_processes/1, process_actions/2]).
:- use_module(sempl_data(slot_types), [slot_rule/3]).

run_slot_types_tests :- run_tests(slot_types).

:- begin_tests(slot_types).

test(nine_rules_declared) :-
    findall(R, slot_rule(R, _, _), Rs), Rs == [t1, t2, t3, t4, t5, t6, t7, t8, t9].

test(intact_library_findings_are_locked) :-
    available_processes(Ds),
    findall(R, ( member(D, Ds), slot_violations(D, Vs), member(v(R, _, _), Vs) ), R0),
    msort(R0, R1), clumped(R1, C),
    % [t2-14, t3-6, t5-12, t6-48, t7-4, t8-67, t9-21] before the human-approved changes
    % of 2026-11-11 (celestial_body class, T9 revision, fixes of T3, T6 and T9; the T8 fix
    % was reverted: it dropped declarative precision to 0.885)
    % [t5-1, t8-67] before 2026-11-12: T8 conventions declared (data/result_conventions.pl,
    % 29 pairs) and T5 at(Object, Stage) accepted, both by human decision
    C == [].

test(the_accounting_suite_has_no_result_naming_finding) :-
    forall(member(D, [procure_to_pay, order_to_cash, payroll, bank_reconciliation]),
           ( slot_violations(D, Vs), \+ memberchk(v(t8, _, _), Vs) )).

test(seeded_violations_are_found_alone) :-
    once(process_actions(procure_to_pay, A0)), slot_violations(procure_to_pay, A0, V0),
    A0 = [action(I, V, Ac, T, O, X, R)|Rest],
    slot_violations(procure_to_pay, [action(I, seeded_verb, Ac, T, O, X, R)|Rest], V1),
    subtract(V1, V0, [v(t1, I, verb(seeded_verb))]),
    slot_violations(procure_to_pay, [action(I, V, Ac, finance_manager, O, X, R)|Rest], V2),
    subtract(V2, V0, [v(t3, I, tool(finance_manager, individual_person))]),
    with_class_override(procure_to_pay, purchase_order, seeded_class,
        slot_violations(procure_to_pay, A0, V3)),
    subtract(V3, V0, [v(t7, entity(purchase_order), class(seeded_class))]).


test(an_undeclared_result_name_still_fails_t8) :-
    once(process_actions(windows, A0)), slot_violations(windows, A0, V0),
    A0 = [action(I, V, Ac, T, O, X, _)|Rest],
    slot_violations(windows, [action(I, V, Ac, T, O, X, 'undeclared_name:sent')|Rest], V1),
    subtract(V1, V0, [v(t8, I, _)]).

test(at_object_stage_is_a_counterpart_but_a_bare_artifact_is_not) :-
    slot_types:counterpart_ok(engine_maintenance, at(ontology_file, registry_stage)),
    \+ slot_types:counterpart_ok(procure_to_pay, purchase_order).

%  Work 7 O-1 (2026-11-15): every branch arm. The primary-path findings are kept; a process
%  without branches has one path; the intact arms' findings are locked (none since
%  terminate was declared, 2026-11-15).
test(all_paths_keeps_primary_findings_and_equals_them_without_branches) :-
    available_processes(Ds),
    forall(member(D, Ds), ( slot_violations(D, A), slot_violations_all_paths(D, B), subset(A, B) )),
    forall(( member(D, Ds), \+ memberchk(D, [clinical_trials, incident_management, product_recall]) ),
           ( slot_violations(D, A), slot_violations_all_paths(D, B), A == B )).

test(intact_arm_findings_are_locked) :-
    available_processes(Ds),
    findall(D-V, ( member(D, Ds), slot_violations_all_paths(D, Vs), member(V, Vs) ), F),
    % [the two T1 `terminate` findings] before 2026-11-15, when terminate was declared a
    % process_control verb (human decision)
    F == [].

test(an_arm_seed_is_seen_only_by_the_all_paths_checker) :-
    once(process_library_registry:process_structured_actions(product_recall, S)),
    process_paths(S, Ps), length(Ps, 2),
    once(append(Pre, [exclusive_branch(G, [Primary, arm(L, A)])|Post], S)),
    A = [action(Id, V, Ac, _, O, X, R)|ARest],
    append(Pre, [exclusive_branch(G, [Primary, arm(L, [action(Id, V, Ac, seeded_untyped, O, X, R)|ARest])])|Post], S2),
    slot_violations_all_paths(product_recall, S2, Vs), memberchk(v(t6, entity(seeded_untyped), untyped), Vs),
    process_model:flatten_process_actions(S2, Prim), slot_violations(product_recall, Prim, PVs),
    \+ memberchk(v(t6, entity(seeded_untyped), untyped), PVs).

%  Work 7 O-7 (2026-11-15): D1, dependency on the path. The two clinical_trials findings
%  (ct7, ct34) closed when the human approved their arms as terminal; removing a declaration
%  (sandbox) brings back exactly its finding.
test(intact_dependency_findings_are_locked) :-
    available_processes(Ds),
    findall(D-V, ( member(D, Ds), dependency_violations(D, Vs), member(V, Vs) ), F),
    F == [].

test(removing_a_terminal_declaration_brings_back_exactly_its_finding) :-
    with_terminal_override(clinical_trials, [irb_approval_gate-rejected], off, dependency_violations(clinical_trials, V1)),
    V1 == [d1(ct7, irb_approval, input)],
    with_terminal_override(clinical_trials, [interim_analysis_gate-stop_for_safety], off, dependency_violations(clinical_trials, V2)),
    V2 == [d1(ct34, continuation_notice, input)].

:- end_tests(slot_types).

% test_principal_gaps.pl — Work 7 B1b, adopted 2026-11-12: custody without authority,
% third kind (no_principal). An automated decision needs a principal who answers for it.
% The experiment and its numbers: scripts/work7/b1b.pl, records/work7/b1b/.
% Standalone:
%   swipl -q -g "consult('tests/test_principal_gaps'),(run_principal_gaps_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_principal_gaps, [run_principal_gaps_tests/0]).
:- use_module('../src/sempl_paths').
:- use_module(library(plunit)).
:- use_module(library(lists)).
:- use_module(sempl(custody_families), [principal_gaps/2]).
:- use_module(sempl(control_audit), [with_actions_override/3]).
:- use_module(sempl(process_library_registry), [available_processes/1, process_actions/2]).
:- use_module(sempl_data(delegation), [acts_for/4, natural_process/1]).

run_principal_gaps_tests :- run_tests(principal_gaps).

:- begin_tests(principal_gaps).

test(every_automated_decision_has_a_principal_after_the_declarations) :-
    available_processes(Ds),
    forall(member(D, Ds), principal_gaps(D, [])).

test(six_declarations_cover_the_seven_findings_with_parties_of_their_processes) :-
    findall(D-P, acts_for(D, _, P, decision_gate), L), length(L, 6),
    forall(member(D-P, L), ( slot_types:entity_class(D, P, C),
                             memberchk(C, [individual_person, organization]) )).

test(a_seeded_automated_decision_is_found_alone) :-
    once(process_actions(procure_to_pay, A0)),
    nth1(K, A0, action(Id, approve, _, T, O, X, R)), !,
    nth1(K, A0, _, Rest), nth1(K, A1, action(Id, approve, ap_system, T, O, X, R), Rest),
    with_actions_override(procure_to_pay, A1, principal_gaps(procure_to_pay, G)),
    G == [gap(no_principal, Id, ap_system, O)].

test(natural_processes_are_exempt) :-
    natural_process(antibiotic_resistance),
    principal_gaps(antibiotic_resistance, []),
    principal_gaps(rna_transport, []).

:- end_tests(principal_gaps).

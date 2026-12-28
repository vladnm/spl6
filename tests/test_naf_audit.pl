% test_naf_audit.pl — Phase XIX D-3 (src/naf_audit.pl)
%
% Every \+ site in src/ is classified with a one-line reason; the class counts are
% locked (re-lock deliberately when src/ gains or loses a negation); spot cases
% from the two hand-labelled samples are pinned. Accuracy against those labels
% (recorded in docs/sempl_next_steps.md): 26/30 on the first sample, 28/30 on a
% fresh sample drawn after the first correction.
% Standalone:
%   swipl -q -g "consult('tests/test_naf_audit'),(run_naf_audit_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_naf_audit, [run_naf_audit_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(sempl(naf_audit)).

run_naf_audit_tests :- run_tests(naf_audit).

:- begin_tests(naf_audit).

test(every_site_is_classified_with_a_reason) :-
    naf_sites(Ss), Ss \== [],
    forall(member(site(_, _, _, C, R), Ss), ( C \== unclassified, atom(R), R \== '' )).

test(class_counts_are_locked) :-
    naf_summary(S),
    % [5, 52, 40, 83, 25] before Phase XX and P15-G's audit modules were classified
    % (2026-11-07: capstone, revision_gate, ontology_custody_audit)
    % [6, 52, 42, 89, 27] before 2026-11-08: the semantic contract (src/api.pl) added
    % sites; the dead topological sorts removed from process_model took three away
    % [8, 53, 42, 89, 27] before Work 7 (2026-11-11): S2-1/S2-3 (ontology_custody_audit)
    % and B2 (slot_types) added sites
    % [10, 53, 47, 90, 29] before 2026-11-12: principal_gaps (acts_for) and T8 conventions
    % [12, 53, 47, 90, 29] before 2026-11-15: S2-6's open-domain rule (has_declared_domain)
    % [13, 53, 47, 90, 29] before O-7 (2026-11-15): the D1 dependency walk in slot_types
    % [13, 54, 48, 90, 30] before Work 6 S4 (2026-11-16): wf_registry (known_symbol, predicate_property)
    S == [closed_world_declared-13, closed_world_process-54, closed_world_registry-49,
          convenience-91, derived_absence-30].

test(spot_cases_from_the_labelled_samples) :-
    naf_class(memberchk, 'memberchk(State, Handled)', closed_world_process),
    naf_class(memberchk, 'memberchk(Y, Seen)', convenience),
    naf_class(memberchk, 'memberchk(K, Kinds)', closed_world_registry),
    naf_class(receiving_pattern, 'receiving_pattern(P)', closed_world_registry),
    naf_class(real_ids_control_action, 'real_ids_control_action(Domain, A)', convenience),
    naf_class(member, '( member(action(_, P, _, _, O, _, _), Acts) )', closed_world_process),
    naf_class(accounting2_variant, 'accounting2_variant(Domain)', convenience),
    naf_class(effective_step_precedes, 'process_model:effective_step_precedes(D, F, T)', closed_world_declared).

test(comments_and_quoted_text_are_not_sites) :-
    naf_sites(Ss),
    \+ ( member(site('naf_audit.pl', L, _, _, _), Ss), L < 30 ).

:- end_tests(naf_audit).

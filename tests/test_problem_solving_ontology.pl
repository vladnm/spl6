% test_problem_solving_ontology.pl
%
% Discovery Phase — D9: validates the machine-readable problem-solving ontology
% (TRIZ principles + thought-experiment moves) that feeds D8 and D10. Checks that
% the mappings are well-formed, that D9 mints NO new verbs (every referenced
% pattern verb exists in cnl_ontology), that the load-bearing TRIZ analogies and
% the four canonical thought-experiment moves are present, that each move has a
% method skeleton built only from real verbs, and that the honest reformulation
% limits and the natural-vs-engineered comparison axes are recorded.

:- module(test_problem_solving_ontology,
          [run_problem_solving_ontology_tests/0]).

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module('../data/problem_solving_ontology').
:- use_module('../data/cnl_ontology', [verb_pattern/2]).

run_problem_solving_ontology_tests :-
    run_tests(problem_solving_ontology).

:- begin_tests(problem_solving_ontology).

% Every TRIZ principle has a name; every mapping is well-formed.
test(triz_mappings_are_well_formed) :-
    findall(P-C-F,
            problem_solving_ontology:triz_mapping(P, C, F, Note),
            Maps),
    assertion(Maps \== []),
    forall(member(P-C-F, Maps),
           ( assertion(atom(P)),
             assertion(nonvar(C)),
             assertion(memberchk(F, [clean, partial, none])) )),
    forall(problem_solving_ontology:triz_mapping(_, _, _, Note),
           assertion(atom(Note))).

% The load-bearing TRIZ analogies the case study extracts are present and clean.
test(load_bearing_triz_analogies_present) :-
    forall(member(P, [intermediary, self_service, segmentation,
                      mechanics_substitution]),
           assertion(problem_solving_ontology:triz_mapping(P, _, clean, _))).

% The "intermediary = repair bridge synthesis" mapping — the cleanest TRIZ↔SEMPL
% identity — is explicitly recorded.
test(intermediary_maps_to_bridge_synthesis) :-
    assertion(problem_solving_ontology:triz_mapping(intermediary,
                                                    method(bridge_synthesis),
                                                    clean, _)).

% D9 mints NO new verbs: every pattern verb it references is a real
% cnl_ontology verb_pattern/2.
test(d9_mints_no_new_verbs) :-
    problem_solving_ontology:referenced_verbs(Verbs),
    assertion(Verbs \== []),
    forall(member(V, Verbs), assertion(verb_pattern(V, _))).

% The four separation principles (physical-contradiction resolution) are mapped.
test(separation_principles_present) :-
    findall(S, problem_solving_ontology:triz_separation(S, _, _), Seps),
    sort(Seps, Sorted),
    assertion(Sorted == [separation_in_space, separation_in_time,
                         separation_on_condition, separation_system_level]).

% The honest reach limits (physical-effects principles, contradiction matrix) are
% recorded — the engineered analogue of discovery_divergence/2.
test(reformulation_limits_recorded) :-
    findall(A, problem_solving_ontology:triz_reformulation_limit(A, _), As),
    assertion(memberchk(physical_effects_principles, As)),
    assertion(memberchk(contradiction_matrix, As)),
    % the physical principles really do map to none
    assertion(problem_solving_ontology:triz_mapping(phase_transition, none, none, _)),
    assertion(problem_solving_ontology:triz_mapping(asymmetry, none, none, _)).

% The four canonical thought-experiment moves (plus elimination) are catalogued.
test(thought_experiment_moves_present) :-
    findall(M, problem_solving_ontology:thought_experiment_move(M, _), Moves),
    forall(member(Key, [idealization, limiting_case, counterfactual,
                        symmetry_invariance, elimination]),
           assertion(memberchk(Key, Moves))).

% Every move has a method skeleton, and every verb in every skeleton is real.
test(method_skeletons_use_only_real_verbs) :-
    forall(problem_solving_ontology:thought_experiment_move(Move, _),
           assertion(problem_solving_ontology:te_method_skeleton(Move, _, _))),
    forall(( problem_solving_ontology:te_method_skeleton(_, Chain, _),
             member(V, Chain) ),
           assertion(verb_pattern(V, _))).

% The moves feed D8 (and symmetry/elimination also feed the D10 Aristarchus test).
test(moves_feed_downstream_phases) :-
    problem_solving_ontology:te_methods_for_phase(d8, M8),
    assertion(M8 \== []),
    forall(member(Mv, [idealization, counterfactual, symmetry]),
           assertion(memberchk(Mv, M8))),
    problem_solving_ontology:te_methods_for_phase(d10, M10),
    assertion(memberchk(symmetry, M10)),
    assertion(memberchk(elimination, M10)).

% The natural-vs-engineered comparison (the publication axis) is well-formed and
% covers both the natural (antibiotic) and engineered (TRIZ / thought-experiment)
% paradigms.
test(natural_vs_engineered_comparison_present) :-
    findall(Nat,
            problem_solving_ontology:problem_solving_paradigm(_, Nat, _),
            Natures),
    assertion(memberchk(natural, Natures)),
    assertion(memberchk(engineered, Natures)),
    findall(Axis, problem_solving_ontology:paradigm_contrast(Axis, _, _), Axes),
    assertion(memberchk(variation_source, Axes)),
    assertion(memberchk(verification_cost, Axes)).

:- end_tests(problem_solving_ontology).

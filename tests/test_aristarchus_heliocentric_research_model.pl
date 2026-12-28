% test_aristarchus_heliocentric_research_model.pl
%
% Discovery Phase — D10: the Aristarchus rederivation (the headline discovery demo).
% Verifies that the data-acquisition observations and the full method-driven
% derivation both repair with zero inferred bridges; that each reasoning segment
% instantiates a registered D8 method skeleton (the derivation is method-driven,
% not ad hoc); that the derivation reaches "Earth rotates about its axis" and
% "the Moon does not self-rotate" while ELIMINATING the naive "the Sun rises"
% hypothesis; that this outcome is reproducible across shuffled seeds (a
% derivation, not a single lucky authored ordering); and that the discovery loop
% stays non-destructive with the model in the corpus.

:- module(test_aristarchus_heliocentric_research_model,
          [run_aristarchus_heliocentric_research_model_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(random), [set_random/1, random_permutation/2]).
:- use_module('../process_library/aristarchus_heliocentric/aristarchus_heliocentric.pl', []).
:- use_module('../data/methods_ontology', [method/3, method_skeleton/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(process_library_registry),
              [available_process/1, process_actions/2]).
:- use_module(sempl(discovery_proposal),
              [warm_corpus/0, discovery_snapshot/1, verified_discovery_proposals/2]).

run_aristarchus_heliocentric_research_model_tests :-
    run_tests(aristarchus_heliocentric_research_model).

derivation(Der) :-
    once(process_library_aristarchus_heliocentric:derivation_actions(Der)).

:- begin_tests(aristarchus_heliocentric_research_model).

% The model is discovered by the registry glob.
test(model_is_registered) :-
    assertion(available_process(aristarchus_heliocentric)).

% The data-acquisition observations form a clean process: zero inferred bridges.
test(observations_repair_without_bridges) :-
    once(process_actions(aristarchus_heliocentric, Obs)),
    repair_process(Obs, Repaired),
    length(Obs, N),
    length(Repaired, N).

% The full method-driven derivation repairs with zero inferred bridges, and the
% two discoveries are produced.
test(derivation_repairs_without_bridges_and_reaches_conclusions) :-
    derivation(Der),
    repair_process(Der, Repaired),
    length(Der, N),
    length(Repaired, N),
    assertion(memberchk(action(_, generate, _, _, earth_rotates_about_axis, _, _), Repaired)),
    assertion(memberchk(action(_, generate, _, _, moon_does_not_self_rotate, _, _), Repaired)).

% Each reasoning segment instantiates exactly its registered D8 method skeleton.
test(segments_match_d8_method_skeletons) :-
    forall(process_library_aristarchus_heliocentric:derivation_method(M),
           assertion(process_library_aristarchus_heliocentric:segment_matches_method(M))).

% The methods driven by the derivation are the registered D8 methods.
test(derivation_methods_are_registered_d8_methods) :-
    forall(process_library_aristarchus_heliocentric:derivation_method(M),
           assertion(once(method(M, _, _)))).

% The derivation reaches Earth-rotation and ELIMINATES "the Sun rises":
% the conclusion objects are targets, the rival is a rejected hypothesis, and the
% rival is actually pruned on the chain while Earth-rotation is generated.
test(reaches_earth_rotation_not_sun_rises) :-
    assertion(process_library_aristarchus_heliocentric:target_conclusion(earth_rotates_about_axis)),
    assertion(process_library_aristarchus_heliocentric:target_conclusion(moon_does_not_self_rotate)),
    assertion(\+ process_library_aristarchus_heliocentric:target_conclusion(sun_rises_hypothesis)),
    assertion(process_library_aristarchus_heliocentric:rejected_hypothesis(sun_rises_hypothesis)),
    derivation(Der),
    assertion(memberchk(action(_, prune, _, _, sun_rises_hypothesis, _, _), Der)),
    assertion(memberchk(action(_, generate, _, _, earth_rotates_about_axis, _, _), Der)).

% Only period-appropriate priors are used, and anachronistic priors are explicitly
% excluded (the rederivation cannot smuggle in modern physics).
test(priors_are_period_appropriate_only) :-
    findall(P, process_library_aristarchus_heliocentric:period_appropriate_prior(P, _), Priors),
    assertion(memberchk(periodicity_implies_rotation, Priors)),
    assertion(memberchk(economy_of_causes, Priors)),
    findall(X, process_library_aristarchus_heliocentric:excluded_prior(X, _), Excluded),
    assertion(memberchk(gravitation, Excluded)),
    assertion(memberchk(heliocentric_dynamics, Excluded)).

% Reproducibility (scored like the D0 harness): across many shuffled seeds the
% derivation always reaches BOTH conclusions, always prunes "the Sun rises", and
% never synthesises a phantom conclusion (exactly one producer each) — proving the
% conclusion follows from the derivation's content, not a single lucky ordering.
test(derivation_reproducible_across_seeds) :-
    derivation(Der),
    forall(between(1, 40, Seed),
           ( set_random(seed(Seed)),
             random_permutation(Der, Shuffled),
             repair_process(Shuffled, R),
             assertion(memberchk(action(_, generate, _, _, earth_rotates_about_axis, _, _), R)),
             assertion(memberchk(action(_, generate, _, _, moon_does_not_self_rotate, _, _), R)),
             assertion(memberchk(action(_, prune, _, _, sun_rises_hypothesis, _, _), R)),
             findall(x, member(action(_, generate, _, _, earth_rotates_about_axis, _, _), R), Es),
             assertion(Es == [x]),
             findall(x, member(action(_, generate, _, _, moon_does_not_self_rotate, _, _), R), Ms),
             assertion(Ms == [x])
           )).

% The discovery loop stays non-destructive with the model in the corpus: the live
% ontology snapshot is byte-identical before and after a verified proposal run.
test(discovery_loop_is_non_destructive_with_model) :-
    warm_corpus,
    discovery_snapshot(Before),
    verified_discovery_proposals(1, _Verified),
    discovery_snapshot(After),
    assertion(Before == After).

% =========================================================================
% D10 representation corrections — the strengthened semantic discipline
% =========================================================================

% Existence axiom: the celestial bodies are pre-existing actors and are NEVER
% generated by any action in the derivation (no creation step produces a body).
test(bodies_are_pre_existing_actors_never_generated) :-
    M = process_library_aristarchus_heliocentric,
    forall(M:celestial_body(B), assertion(M:body_exists(B))),
    M:derivation_actions(Der),
    forall(M:celestial_body(B),
           assertion(\+ memberchk(action(_, generate, _, _, B, _, _), Der))).

% Observations are occupy self-actions (Actor == Tool == Object == the body) whose
% Result carries the body's STATE ('body:state'), not a free-text annotation. The
% self-action is exactly why they repair with zero bridges.
test(observations_are_state_typed_occupy_self_actions) :-
    M = process_library_aristarchus_heliocentric,
    M:observation_actions(Obs),
    assertion(Obs \== []),
    forall(member(action(_, Pat, Actor, Tool, Obj, _Frame, Result), Obs),
           ( assertion(Pat == occupy),
             assertion(Actor == Tool), assertion(Actor == Obj),
             atomic_list_concat([Base, _State], ':', Result),
             assertion(Base == Obj) )).

% The coincidence axiom: same body+aspect with a DIFFERING result implies motion;
% with an EQUAL result across time implies invariance. The Sun's sky position
% changes (motion); the Moon's visible face does not (invariance).
test(coincidence_axiom_derives_motion_and_invariance) :-
    M = process_library_aristarchus_heliocentric,
    assertion(M:derived_change(sun, sky_position, _)),
    assertion(M:derived_invariant(moon, visible_face, asymmetric_pattern)),
    % the Moon's face shows NO change (it is invariant, not in motion)
    assertion(\+ M:derived_change(moon, visible_face, _)).

% Periodicity is read off the axiom: daily motion for the three daily bodies, an
% annual recurrence for the Earth, and a fixed face for the Moon. The derived
% move-action layer mirrors exactly the periodic motions/recurrences.
test(periodicity_classifies_daily_annual_and_fixed_face) :-
    M = process_library_aristarchus_heliocentric,
    assertion(M:periodic_motion(sun, daily)),
    assertion(M:periodic_motion(moon, daily)),
    assertion(M:periodic_motion(stars, daily)),
    assertion(M:periodic_recurrence(earth, annual)),
    assertion(M:appearance_invariant(moon)),
    M:motion_actions(Motions),
    assertion(memberchk(action(_, move, sun,   _, _, _, _), Motions)),
    assertion(memberchk(action(_, move, earth, _, _, _, _), Motions)).

% The engine enumerates the whole orbit/rotate hypothesis space, including the
% naive geocentric "Sun orbits Earth" and the Earth's axial rotation.
test(hypothesis_space_is_fully_enumerated) :-
    M = process_library_aristarchus_heliocentric,
    findall(Id, M:generated_hypothesis(Id), Ids),
    assertion(memberchk(h_sun_orbits_earth, Ids)),
    assertion(memberchk(h_earth_orbits_sun, Ids)),
    assertion(memberchk(h_earth_rotates, Ids)),
    assertion(memberchk(h_moon_rotates, Ids)),
    assertion(M:relation_of(h_sun_orbits_earth, orbit(sun, earth))),
    assertion(M:relation_of(h_earth_rotates, rotate(earth))).

% Elimination is driven by the contradiction ontology + economy, not by an
% authored verdict: "Sun orbits Earth" is contradicted by the annual cycle, the
% Moon's self-rotation is refuted by its fixed face, and the survivors are the
% Earth's rotation and the Earth's orbit.
test(contradiction_eliminates_sun_rises_and_moon_self_rotation) :-
    M = process_library_aristarchus_heliocentric,
    assertion(M:contradicts(orbit(sun, earth), orbit(earth, sun))),
    assertion(M:eliminated_hypothesis(h_sun_orbits_earth, _)),
    assertion(M:eliminated_hypothesis(h_moon_rotates, _)),
    assertion(M:surviving_hypothesis(h_earth_rotates)),
    assertion(M:surviving_hypothesis(h_earth_orbits_sun)),
    assertion(\+ M:surviving_hypothesis(h_sun_orbits_earth)).

% The discovery driver reaches both headline conclusions and rejects the naive
% "Sun rises" view (= Sun orbits a stationary Earth).
test(discovery_driver_reaches_conclusions_and_rejects_sun_rises) :-
    M = process_library_aristarchus_heliocentric,
    M:run_aristarchus_discovery(Reached, Rejected),
    assertion(memberchk(earth_rotates_about_axis, Reached)),
    assertion(memberchk(moon_does_not_self_rotate, Reached)),
    assertion(memberchk('sun:orbits:earth', Rejected)).

:- end_tests(aristarchus_heliocentric_research_model).

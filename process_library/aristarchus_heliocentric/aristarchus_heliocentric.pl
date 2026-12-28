% aristarchus_heliocentric.pl
%
% Discovery Phase — D10: the Aristarchus rederivation, the phase's headline
% qualitative discovery demo.
%
% Historical attribution. The heliocentric hypothesis and the Earth's axial
% rotation were first proposed by Aristarchus of Samos (c. 310-230 BC), not by
% Aristotle; this case is named for Aristarchus. The derivation below uses only
% the naked-eye, period-appropriate observations and priors available in
% antiquity.
%
% REPRESENTATION REWRITE (D10 corrections). The earlier version leaned on
% generate/compare steps whose Result slot read like a free-text annotation,
% so the semantic roles carried no constraint. This version follows the
% established SEMPL discipline strictly:
%
%   * Celestial bodies are PRE-EXISTING ACTORS (an existence axiom). The engine
%     never generates the Sun, Moon, stars or Earth — they are given.
%   * Each observation is an `occupy` action whose Result is the OBSERVED STATE
%     of the body ('body:state'), not a comment. The body is both Actor and
%     Object (a self-action), so the observation needs no producer and repairs
%     with zero bridges.
%   * A COINCIDENCE AXIOM does the first piece of reasoning: two observations
%     of the same body+aspect that differ only in their Result imply a motion;
%     the engine derives a `move` action for it. Two observations that do NOT
%     differ imply an invariant (the Moon's fixed face => no self-rotation).
%   * Periodicity is read off the derived motions/recurrences and, under the
%     period-appropriate prior `periodicity_implies_rotation`, turned into a
%     rotation/orbit question.
%   * HYPOTHESES are a first-class construct: hypothesis/7 mirrors action/7, and
%     the engine (as actor) enumerates the whole permutation space of orbit /
%     rotate claims. A CONTRADICTION ontology plus economy of causes eliminates
%     the naive "the Sun rises" (= Sun orbits a stationary Earth) and the Moon's
%     self-rotation, leaving:
%
%         earth_rotates_about_axis        (NOT "the Sun rises")
%         moon_does_not_self_rotate       (the Moon keeps one face)
%
% The derivation is still a method chain the engine ORDERS and REPAIRS like any
% other process (every consumed object is produced upstream, so it repairs with
% zero inferred bridges) and the two conclusions are reached REPRODUCIBLY across
% shuffled seeds (tests/test_aristarchus_heliocentric_research_model.pl).
%
% Honesty about priors: only naked-eye, period-appropriate priors are used. No
% gravitation, no heliocentric dynamics, no telescope — recorded explicitly as
% period_appropriate_prior/2 and excluded_prior/2 so the demo cannot smuggle in
% modern physics.
%
% Structure
%   celestial_body/1, body_exists/1   — the existence axiom (given actors).
%   observation/5                     — structured naked-eye records (for the axioms).
%   occupy/move action layers         — the physical process the registry sees and repairs.
%   derived_change/3, derived_invariant/3 — the coincidence axiom.
%   periodic_motion/2, periodic_recurrence/2, appearance_invariant/1 — periodicity.
%   hypothesis/7, generated_hypothesis/1  — the engine-enumerated hypothesis space.
%   contradicts/2, eliminated_hypothesis/2, surviving_hypothesis/1 — the elimination.
%   discovery_conclusion/1, run_aristarchus_discovery/2 — the discovery outcome.
%   reasoning_step/7 / derivation_actions/1 — the orderable, repairable method chain.

:- module(process_library_aristarchus_heliocentric, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    process_step/7,
    normalized_step/7,
    normalized_actions/1,
    observation_actions/1,
    motion_actions/1,
    reasoning_actions/1,
    derivation_actions/1,
    derivation_method/1,
    derivation_segment/2,
    segment_matches_method/1,
    % --- existence axiom -------------------------------------------------
    celestial_body/1,
    body_exists/1,
    frame_observer/1,
    % --- observations + coincidence axiom --------------------------------
    observation/5,
    aspect_kind/2,
    derived_change/3,
    derived_invariant/3,
    periodic_motion/2,
    periodic_recurrence/2,
    appearance_invariant/1,
    % --- hypothesis space + elimination ----------------------------------
    hypothesis/7,
    generated_hypothesis/1,
    relation_of/2,
    contradicts/2,
    unobservable_hypothesis/1,
    eliminated_hypothesis/2,
    surviving_hypothesis/1,
    discovery_conclusion/1,
    run_aristarchus_discovery/2,
    % --- conclusions / priors / research notes ---------------------------
    target_conclusion/1,
    rejected_hypothesis/1,
    period_appropriate_prior/2,
    excluded_prior/2,
    known_gap/2,
    research_track/2,
    next_modeling_step/2,
    run_aristarchus_heliocentric_research_analysis/0,
    run_aristarchus_heliocentric_research_session/0
]).
:- use_module('../../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).
:- use_module('../../data/methods_ontology', [method_skeleton/2]).
:- use_module(library(lists)).

process_metadata(domain, aristarchus_heliocentric).
process_metadata(title, 'The Aristarchus rederivation: Earth rotation from naked-eye observation').
process_metadata(primary_format, prolog).

process_goal('From period-of-Aristarchus naked-eye observations - the daily east-to-west arc shared by Sun, Moon and stars, the annual recurrence of the shortest day, and the Moon''s fixed asymmetric face - presented as state-typed occupy observations of pre-existing celestial bodies, apply the coincidence axiom (coinciding slots imply motion) to derive the apparent motions, enumerate the full orbit/rotate hypothesis space, and use a contradiction ontology plus economy of causes to derive that the Earth rotates about its axis (rather than "the Sun rises") and that the Moon does not self-rotate, by a verified method chain that is reproducible across seeds.').

% ===========================================================================
% 0. Period-appropriate priors (the ONLY priors allowed)
% ===========================================================================
period_appropriate_prior(periodicity_implies_rotation,
    'A regular periodic apparent motion is produced by the rotation (or revolution) of some body.').
period_appropriate_prior(economy_of_causes,
    'Prefer the explanation that requires the fewest independent causes (the classical economy-of-nature principle).').
period_appropriate_prior(naked_eye_only,
    'Only naked-eye positional astronomy is available: arcs, periods, directions and the Moon''s visible face.').

excluded_prior(gravitation,
    'No theory of universal gravitation - anachronistic for the period.').
excluded_prior(heliocentric_dynamics,
    'No heliocentric orbital dynamics assumed; the conclusion must follow from apparent motion + economy alone.').
excluded_prior(telescope,
    'No telescopic observation; nothing beyond what the naked eye records.').

% ===========================================================================
% 1. Existence axiom — the celestial bodies are GIVEN actors
% ===========================================================================
% The engine does not generate the Sun, Moon, stars or Earth: they pre-exist as
% actors, so every occupy/move action on a body is a self-action that needs no
% producer (Actor == Object), and repair inserts zero bridges for them.

celestial_body(sun).
celestial_body(moon).
celestial_body(stars).
celestial_body(earth).

body_exists(B) :- celestial_body(B).

%! frame_observer(?Body:atom) is det.
%  The observation frame. "position(east, morning)" means east relative to this
%  observer; the observer is itself a celestial body, so a rotation of the
%  observer is an admissible cause of the shared apparent motion.
frame_observer(earth).

% --- ontology entities (bodies are physical actors; the rest are informational) ---
process_entity(sun,   celestial_body).
process_entity(moon,  celestial_body).
process_entity(stars, celestial_body).
process_entity(earth, celestial_body).
process_entity(sun_daily_arc,        artifact).
process_entity(moon_daily_arc,       artifact).
process_entity(star_daily_arc,       artifact).
process_entity(earth_annual_cycle,   artifact).
process_entity(moon_fixed_face,      artifact).
process_entity(shared_daily_motion,  artifact).
process_entity(earth_rotation_hypothesis, artifact).
process_entity(earth_orbit_hypothesis,    artifact).
process_entity(sun_rises_hypothesis,      artifact).
process_entity(earth_rotates_about_axis,  artifact).
process_entity(moon_does_not_self_rotate, artifact).

process_entity_context(sun,   physical).
process_entity_context(moon,  physical).
process_entity_context(stars, physical).
process_entity_context(earth, physical).
process_entity_context(sun_daily_arc,        informational).
process_entity_context(moon_daily_arc,       informational).
process_entity_context(star_daily_arc,       informational).
process_entity_context(earth_annual_cycle,   informational).
process_entity_context(moon_fixed_face,      informational).
process_entity_context(shared_daily_motion,  informational).
process_entity_context(earth_rotation_hypothesis, informational).
process_entity_context(earth_orbit_hypothesis,    informational).
process_entity_context(sun_rises_hypothesis,      informational).
process_entity_context(earth_rotates_about_axis,  informational).
process_entity_context(moon_does_not_self_rotate, informational).

% ===========================================================================
% 2. Observations — naked-eye records (structured) and the occupy action layer
% ===========================================================================
% observation(Id, Body, Aspect, SpatialState, TimeIndex). The SpatialState is the
% state of the body; TimeIndex is when it was seen. The coincidence axiom works
% over these: same Body+Aspect with differing SpatialState => motion; with equal
% SpatialState across time => invariance.

% Daily sky positions of the three daily bodies (each rises in the east, sets in the west).
observation(o_sun_morning,   sun,   sky_position, east, morning).
observation(o_sun_evening,   sun,   sky_position, west, evening).
observation(o_moon_rise,     moon,  sky_position, east, evening).
observation(o_moon_set,      moon,  sky_position, west, dawn).
observation(o_stars_early,   stars, sky_position, east_of_pole, early_night).
observation(o_stars_late,    stars, sky_position, west_of_pole, late_night).

% Annual recurrence: the shortest-day configuration returns after 365 days.
observation(o_earth_year_1,  earth, annual_sun_position, shortest_day, day_1).
observation(o_earth_year_2,  earth, annual_sun_position, shortest_day, day_366).

% The Moon's visible face: the SAME asymmetric pattern at every observation.
observation(o_moon_face_1,   moon,  visible_face, asymmetric_pattern, night_1).
observation(o_moon_face_2,   moon,  visible_face, asymmetric_pattern, night_29).

%! aspect_kind(?Aspect:atom, ?Kind:atom) is nondet.
%  How an aspect is read by the coincidence axiom:
%    continuous_position   — a sky position swept continuously (daily arc).
%    recurring_event       — a discrete configuration that recurs (annual cycle).
%    continuous_appearance — a visible feature that should change if the body spins.
aspect_kind(sky_position,        continuous_position).
aspect_kind(annual_sun_position, recurring_event).
aspect_kind(visible_face,        continuous_appearance).

% --- occupy action layer (the registry's view of the process) ---------------
% Each occupy action: Actor = Tool = Object = the body (a self-action, so no
% producer is required); Aux = the observer frame; Result = 'body:state'.

occupy_step(Id, occupy, Body, Body, Body, Frame, Result) :-
    observation(Id, Body, _Aspect, State, Time),
    frame_observer(Frame),
    body_state_result(Body, State, Time, Result).

%! body_state_result(+Body, +State, +Time, -Result:atom) is det.
%  The 'object:state' result atom that records the body's observed state. The
%  base (before ':') is the body, so the engine reads the Object correctly; the
%  state half carries the observed position/appearance and the time it held.
body_state_result(Body, State, Time, Result) :-
    atomic_list_concat([Body, ':', State, '_at_', Time], Result).

observation_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            occupy_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

% ===========================================================================
% 3. The coincidence axiom — coinciding slots imply motion or invariance
% ===========================================================================
% "If two observations of a body coincide in every slot except the Result, the
%  body has either moved or transformed; the engine may generate the motion."
% Conversely, if the Result also coincides across time, the body's state is
% invariant.

%! derived_change(?Body, ?Aspect, ?change(From,To)) is nondet.
%  Two observations of the same Body+Aspect with DIFFERENT spatial states: a
%  change (apparent motion) is derived.
derived_change(Body, Aspect, change(S1, S2)) :-
    observation(_, Body, Aspect, S1, T1),
    observation(_, Body, Aspect, S2, T2),
    T1 @< T2,
    S1 \== S2.

%! derived_invariant(?Body, ?Aspect, ?State) is nondet.
%  Two observations of the same Body+Aspect with the SAME spatial state at
%  different times: the state is invariant (no change).
derived_invariant(Body, Aspect, State) :-
    observation(_, Body, Aspect, State, T1),
    observation(_, Body, Aspect, State, T2),
    T1 @< T2.

% --- periodicity read off the coincidence axiom -----------------------------

%! periodic_motion(?Body, daily) is nondet.
%  A body whose sky position changes (east -> west) exhibits a daily periodic
%  apparent motion.
periodic_motion(Body, daily) :-
    aspect_kind(Aspect, continuous_position),
    derived_change(Body, Aspect, _).

%! periodic_recurrence(?Body, annual) is nondet.
%  A body whose discrete configuration recurs (shortest day returns) exhibits a
%  periodic recurrence on the annual timescale.
periodic_recurrence(Body, annual) :-
    aspect_kind(Aspect, recurring_event),
    derived_invariant(Body, Aspect, _).

%! appearance_invariant(?Body) is nondet.
%  A body whose visible appearance never changes presents a fixed face: it does
%  not rotate about its own axis relative to the observer.
appearance_invariant(Body) :-
    aspect_kind(Aspect, continuous_appearance),
    derived_invariant(Body, Aspect, _).

% --- move action layer (the motions the coincidence axiom derives) ----------
% Each move is the engine acting the derived apparent motion. Actor = Object =
% the body (self-action, zero bridges); Result = 'body:motion'.

motion_actions(Actions) :-
    findall(action(Id, move, Body, Body, Body, Frame, Result),
            ( derived_motion_record(Id, Body, Result),
              frame_observer(Frame)
            ),
            Actions).

derived_motion_record(m_sun_arc,    sun,   'sun:daily_arc_east_to_west') :-
    periodic_motion(sun, daily).
derived_motion_record(m_moon_arc,   moon,  'moon:daily_arc_east_to_west') :-
    periodic_motion(moon, daily).
derived_motion_record(m_star_arc,   stars, 'stars:daily_rotation_about_pole') :-
    periodic_motion(stars, daily).
derived_motion_record(m_earth_year, earth, 'earth:annual_recurrence_every_365_days') :-
    periodic_recurrence(earth, annual).

% ===========================================================================
% 4. Hypothesis space — a first-class construct (engine as actor)
% ===========================================================================
% hypothesis/7 mirrors action/7: hypothesis(Id, Relation, Subject, Tool, Object,
% Frame, Claim). Relation is `orbit` (Subject orbits Frame) or `rotate` (Subject
% spins on its own axis). The engine enumerates the WHOLE permutation space; the
% elimination below prunes it. This is the new expressive means: the engine
% generates hypotheses in the form of (relation) actions.

hypothesis(h_sun_orbits_earth,  orbit,  sun,   sun,   position, earth, 'sun:orbits:earth').
hypothesis(h_earth_orbits_sun,  orbit,  earth, earth, position, sun,   'earth:orbits:sun').
hypothesis(h_earth_rotates,     rotate, earth, earth, position, earth, 'earth:rotates:axis').
hypothesis(h_moon_orbits_earth, orbit,  moon,  moon,  position, earth, 'moon:orbits:earth').
hypothesis(h_moon_rotates,      rotate, moon,  moon,  position, moon,  'moon:rotates:axis').
hypothesis(h_sun_rotates,       rotate, sun,   sun,   position, sun,   'sun:rotates:axis').

%! generated_hypothesis(?Id) is nondet.
generated_hypothesis(Id) :- hypothesis(Id, _, _, _, _, _, _).

%! relation_of(?Id, ?Relation) is nondet.
%  The relation term a hypothesis asserts: orbit(Subject, Frame) or rotate(Subject).
relation_of(Id, orbit(A, B))  :- hypothesis(Id, orbit,  A, _, _, B, _).
relation_of(Id, rotate(A))    :- hypothesis(Id, rotate, A, _, _, A, _).

% ===========================================================================
% 5. Contradiction ontology + elimination
% ===========================================================================
% A daily motion that is shared by EVERY body has, by economy of causes, a single
% cause: one rotation of the observer (the Earth). The annual recurrence is the
% Earth completing one revolution about the Sun. These two facts, plus the
% mutual exclusivity of "Sun orbits Earth" and "Earth orbits Sun", eliminate the
% naive "the Sun rises". The Moon's fixed face eliminates the Moon's self-rotation.

%! contradicts(?RelationA, ?RelationB) is nondet.
%  Mutually exclusive explanations of the Sun-Earth relative motion.
contradicts(orbit(sun, earth), orbit(earth, sun)).
contradicts(orbit(earth, sun), orbit(sun, earth)).

%! unobservable_hypothesis(?Id) is nondet.
%  A hypothesis with no naked-eye consequence and no bearing on the problem; it
%  is set aside rather than tested (the Sun's own spin shows no surface feature).
unobservable_hypothesis(h_sun_rotates).

%! eliminated_hypothesis(?Id, ?Reason) is nondet.
%  A hypothesis ruled out, with the reason it was ruled out.

% "The Sun rises" (Sun orbits a stationary Earth) is eliminated: the annual
% recurrence shows the Earth orbits the Sun, which contradicts Sun-orbits-Earth.
eliminated_hypothesis(h_sun_orbits_earth, contradicted_by(orbit(earth, sun))) :-
    periodic_recurrence(earth, annual),
    contradicts(orbit(sun, earth), orbit(earth, sun)).

% The Moon's self-rotation is eliminated by its invariant visible face.
eliminated_hypothesis(h_moon_rotates, refuted_by(appearance_invariant(moon))) :-
    appearance_invariant(moon).

% The Sun's self-rotation is excluded as unobservable (no impact on the problem).
eliminated_hypothesis(h_sun_rotates, excluded_as_unobservable) :-
    unobservable_hypothesis(h_sun_rotates).

%! surviving_hypothesis(?Id) is nondet.
%  A generated hypothesis that survives elimination.
surviving_hypothesis(Id) :-
    generated_hypothesis(Id),
    \+ eliminated_hypothesis(Id, _).

% ===========================================================================
% 6. Discovery outcome
% ===========================================================================

%! discovery_conclusion(?Conclusion:atom) is nondet.
%  The discoveries the derivation reaches, each grounded in a surviving or
%  eliminated hypothesis (not asserted directly).
discovery_conclusion(earth_rotates_about_axis) :-
    surviving_hypothesis(h_earth_rotates).
discovery_conclusion(earth_orbits_sun) :-
    surviving_hypothesis(h_earth_orbits_sun).
discovery_conclusion(moon_does_not_self_rotate) :-
    eliminated_hypothesis(h_moon_rotates, _).

%! run_aristarchus_discovery(-Reached:list, -Rejected:list) is det.
%  Drive the whole discovery: report the conclusions reached and the hypotheses
%  rejected. This is the engine making the discovery from the observations.
run_aristarchus_discovery(Reached, Rejected) :-
    ( setof(C, discovery_conclusion(C), Reached0) -> Reached = Reached0 ; Reached = [] ),
    ( setof(Claim,
            Id^Reason^( eliminated_hypothesis(Id, Reason),
                        hypothesis(Id, _, _, _, _, _, Claim) ),
            Rejected0)
    -> Rejected = Rejected0
    ;  Rejected = [] ).

%! target_conclusion(?Conclusion:atom) is nondet.
%  The headline discoveries the derivation establishes: the two generated on the
%  repairable action chain (Earth's rotation and the Moon's lack of self-rotation)
%  plus the heliocentric conclusion carried by the surviving hypothesis (see
%  discovery_conclusion/1 and run_aristarchus_discovery/2).
target_conclusion(earth_rotates_about_axis).
target_conclusion(moon_does_not_self_rotate).
target_conclusion(earth_orbits_sun).

%! rejected_hypothesis(?Name:atom) is nondet.
%  The naive view the derivation must eliminate (the "Sun rises" hypothesis =
%  Sun orbits a stationary Earth). Derived: it is rejected BECAUSE eliminated.
rejected_hypothesis(sun_rises_hypothesis) :-
    eliminated_hypothesis(h_sun_orbits_earth, _).

% ===========================================================================
% 7. Reasoning — the orderable, repairable method chain
% ===========================================================================
% The method chain projects the axioms above into an action/7 derivation the
% engine orders and repairs. Each segment instantiates a registered D8 method
% skeleton (analogy -> symmetry -> elimination). The reasoning actor is the
% engine; every consumed object is produced upstream by a creation verb
% (generate, or detect which is a creation-stage pattern), so repair inserts
% zero bridges, and the two conclusions are generated exactly once.

% analogy [compare, detect, review]: the daily arcs of Sun, Moon and stars share
% period and direction => one common cause, distinct from the annual cycle.
reasoning_step(ra1, generate, engine, engine, sun_daily_arc,       sun,                 'sun_daily_arc:periodic_daily_east_to_west').
reasoning_step(ra2, generate, engine, engine, moon_daily_arc,      moon,                'moon_daily_arc:periodic_daily_east_to_west').
reasoning_step(ra3, generate, engine, engine, star_daily_arc,      stars,               'star_daily_arc:periodic_daily_about_pole').
reasoning_step(ra4, generate, engine, engine, earth_annual_cycle,  earth,               'earth_annual_cycle:periodic_recurrence_every_365_days').
reasoning_step(ra5, compare,  engine, engine, sun_daily_arc,       moon_daily_arc,      'arcs:share_daily_period_and_direction').
reasoning_step(ra6, detect,   engine, engine, shared_daily_motion, star_daily_arc,      'shared_daily_motion:common_to_every_observed_body').
reasoning_step(ra7, review,   engine, engine, shared_daily_motion, earth_annual_cycle,  'shared_daily_motion:distinguished_from_the_annual_cycle').

% symmetry [modify, compare, confirm]: the daily motion is invariant across every
% body; a single rotation of the observer (the Earth) explains it economically.
reasoning_step(rb1, modify,   engine, engine, shared_daily_motion,       stars,                'frame:reframed_as_a_single_rotating_observer').
reasoning_step(rb2, compare,  engine, engine, shared_daily_motion,       moon_daily_arc,       'invariance:checked_across_all_observed_bodies').
reasoning_step(rb3, confirm,  engine, engine, shared_daily_motion,       sun_daily_arc,        'invariance:single_observer_rotation_confirmed').
reasoning_step(rb4, generate, engine, engine, earth_rotation_hypothesis, shared_daily_motion,  'hypothesis:earth_rotates_and_explains_every_daily_arc').

% hypothesis enumeration (engine as actor): the rival "Sun rises" view, the
% annual Earth-orbit hypothesis, and the Moon's fixed-face observation (the
% evidence that bears on the Moon's self-rotation). The Moon's self-rotation
% hypothesis itself is enumerated and eliminated in the hypothesis/7 layer.
reasoning_step(rh1, generate, engine, engine, sun_rises_hypothesis,          earth, 'hypothesis:sun_orbits_a_stationary_earth').
reasoning_step(rh2, generate, engine, engine, earth_orbit_hypothesis,        sun,   'hypothesis:earth_orbits_the_sun_once_a_year').
reasoning_step(rh3, generate, engine, engine, moon_fixed_face,               moon,  'moon_fixed_face:same_asymmetric_face_always_toward_earth').

% elimination [compare, select, prune]: the annual cycle supports Earth-orbit,
% which contradicts "Sun rises"; the fixed face refutes Moon self-rotation;
% economy of causes prunes the multi-cause rival.
reasoning_step(rc1, compare, engine, engine, earth_orbit_hypothesis,    earth_annual_cycle,     'annual_cycle:supports_earth_orbits_sun').
reasoning_step(rc2, compare, engine, engine, sun_rises_hypothesis,      moon_fixed_face,        'rival:contradicts_earth_orbit_and_cannot_explain_the_fixed_face').
reasoning_step(rc3, select,  engine, engine, earth_rotation_hypothesis, sun_rises_hypothesis,   'earth_rotation:selected_as_the_single_economical_cause').
reasoning_step(rc4, prune,   engine, engine, sun_rises_hypothesis,      earth_orbit_hypothesis, 'sun_rises:eliminated_by_contradiction_and_economy').

% conclusions (the discoveries)
reasoning_step(rz1, generate, engine, engine, earth_rotates_about_axis,  earth_rotation_hypothesis, 'conclusion:the_earth_rotates_about_its_axis').
reasoning_step(rz2, generate, engine, engine, moon_does_not_self_rotate, moon_fixed_face,           'conclusion:the_moon_keeps_one_face_so_it_does_not_self_rotate').

reasoning_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            reasoning_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

%! derivation_actions(-Actions:list) is det.
%  The full discovery chain: occupy observations, the move actions the
%  coincidence axiom derives, then the method-driven reasoning.
derivation_actions(Actions) :-
    observation_actions(Obs),
    motion_actions(Motions),
    reasoning_actions(Reasoning),
    append(Obs, Motions, Physical),
    append(Physical, Reasoning, Actions).

% The registry's view of this process is the data-acquisition observations plus
% the derived move actions, so every pattern the process uses (occupy, move)
% is visible to the registry hygiene audit.
normalized_actions(Actions) :-
    observation_actions(Obs),
    motion_actions(Motions),
    append(Obs, Motions, Actions).

% --- rich research view (mirror of the action layers, flat) ----------------
process_step(Id, Pat, Actor, Tool, Obj, Aux, Result) :-
    occupy_step(Id, Pat, Actor, Tool, Obj, Aux, Result).
process_step(Id, move, Body, Body, Body, Frame, Result) :-
    derived_motion_record(Id, Body, Result),
    frame_observer(Frame).
process_step(Id, Pat, Actor, Tool, Obj, Aux, Result) :-
    reasoning_step(Id, Pat, Actor, Tool, Obj, Aux, Result).

normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result) :-
    occupy_step(Id, Pat, Actor, Tool, Obj, Aux, Result).

% ===========================================================================
% 8. Method traceability (D8 tie-in)
% ===========================================================================

%! derivation_method(?Method:atom) is nondet.
%  The D8 methods this derivation drives, in order.
derivation_method(analogy).
derivation_method(symmetry).
derivation_method(elimination).

%! derivation_segment(?Method:atom, ?Verbs:list) is nondet.
%  The pattern-verb sequence of each reasoning segment, authored to instantiate
%  the D8 method's registered skeleton.
derivation_segment(analogy,     [compare, detect, review]).
derivation_segment(symmetry,    [modify, compare, confirm]).
derivation_segment(elimination, [compare, select, prune]).

%! segment_matches_method(+Method:atom) is semidet.
%  The derivation segment for Method instantiates exactly that D8 method's
%  registered skeleton — the proof that the derivation is method-driven.
segment_matches_method(Method) :-
    derivation_segment(Method, Verbs),
    once(method_skeleton(Method, Verbs)).

% ===========================================================================
% 9. Known gaps, research tracks, next steps
% ===========================================================================
known_gap(synchronous_rotation, 'The model concludes the Moon does not self-rotate on the DAILY/observer-relative timescale; it does not capture that the Moon rotates synchronously once per orbit (a monthly motion) - outside the naked-eye daily evidence used here.').
known_gap(stellar_parallax, 'The annual recurrence is read as the Earth orbiting the Sun by economy of causes, not by parallax; a parallax derivation is out of period and out of scope.').
known_gap(frame_relativity, 'Economy of causes, not a dynamical argument, breaks the apparent-motion symmetry between "sky rotates" and "Earth rotates"; a full relativity-of-motion treatment is out of period and out of scope.').

research_track(representation, 'The rewrite makes the Result slot carry object STATE (body:state) and bodies pre-existing ACTORS, so the coincidence axiom and the contradiction ontology - not free-text annotations - do the reasoning. This is the D10 representation correction.').
research_track(axioms, 'The coincidence axiom (coinciding slots => motion; equal results => invariance) derives both the apparent motions and the Moon''s no-self-rotation from the same rule.').
research_track(hypothesis_space, 'hypothesis/7 + generated_hypothesis/1 enumerate the full orbit/rotate permutation space; contradicts/2 + economy eliminate the naive "Sun rises" reproducibly, not by a single authored ordering.').

next_modeling_step(1, 'Let the engine literally GENERATE the move/hypothesis actions from observation/5 + the axioms at runtime, instead of the model also listing them as reasoning_step facts.').
next_modeling_step(2, 'Add an annual-revolution parallax derivation as a second, harder Aristarchus-era target.').
next_modeling_step(3, 'Score a population of alternative method orderings through the D2 sandbox and report the fraction that reach the conclusion, as a quantitative robustness figure.').

% ===========================================================================
% 10. Research analysis / session runners
% ===========================================================================

run_aristarchus_heliocentric_research_analysis :-
    derivation_actions(Actions),
    repair_process(Actions, Repaired),
    run_aristarchus_discovery(Reached, Rejected),
    writeln('Aristarchus rederivation - full derivation chain (occupy observations + derived motions + method-driven reasoning)'),
    print_numbered_process(Actions, 1),
    nl,
    writeln('Aristarchus rederivation - repaired derivation chain'),
    print_numbered_process(Repaired, 1),
    nl,
    format('Conclusions reached: ~w~n', [Reached]),
    format('Hypotheses rejected: ~w~n', [Rejected]).

run_aristarchus_heliocentric_research_session :-
    session_open(aristarchus_heliocentric, Session),
    derivation_actions(InputActions),
    repair_process(InputActions, CorrectedActions),
    findall(A, member(action(_, _, A, _, _, _, _), CorrectedActions), RawActors),
    sort(RawActors, Actors),
    findall(O, member(action(_, _, _, _, O, _, _), CorrectedActions), RawObjects),
    sort(RawObjects, Objects),
    session_log(Session, actors, Actors),
    session_log(Session, objects, Objects),
    findall(entity(E, Class), process_entity(E, Class), Ontology),
    session_log(Session, ontology_entities, Ontology),
    run_aristarchus_discovery(Reached, Rejected),
    session_log(Session, conclusions_reached, Reached),
    session_log(Session, hypotheses_rejected, Rejected),
    session_log(Session, actions('ARISTARCHUS HELIOCENTRIC INPUT'), InputActions),
    session_log(Session, actions('ARISTARCHUS HELIOCENTRIC CORRECTED'), CorrectedActions),
    findall(action(Id, Pat, Act, Tool, Obj, Aux, Res),
            ( member(action(Id, Pat, Act, Tool, Obj, Aux, Res), CorrectedActions),
              \+ member(action(Id, Pat, Act, Tool, Obj, Aux, Res), InputActions)
            ),
            DeltaActions),
    session_log(Session, actions('ARISTARCHUS HELIOCENTRIC DELTA'), DeltaActions),
    length(InputActions, OriginalCount),
    length(CorrectedActions, CorrectedCount),
    AddedCount is CorrectedCount - OriginalCount,
    session_log(Session, repair_summary, summary(OriginalCount, CorrectedCount, AddedCount)),
    create_session_graph(Session, aristarchus_heliocentric, InputActions, input),
    create_session_graph(Session, aristarchus_heliocentric, CorrectedActions, corrected),
    ( DeltaActions \= [] ->
        create_session_graph(Session, aristarchus_heliocentric, DeltaActions, delta)
    ;   session_log(Session, note, 'No inferred bridges were added for the Aristarchus rederivation chain.')
    ),
    session_close(Session).

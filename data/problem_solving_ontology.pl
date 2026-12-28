% problem_solving_ontology.pl
%
% Discovery Phase — D9: human (engineered) problem-solving case studies, rendered
% as machine-readable ontology contributions. Companion to the D9 analysis in
% docs/discovery_triz_thought_experiment_case.md and the human counterpart to the
% natural antibiotic case (D4a/D4b).
%
% Two engineered traditions are mapped onto SEMPL primitives:
%
%   1. TRIZ (Teoriya Resheniya Izobretatelskikh Zadach) — Altshuller's theory of
%      inventive problem solving: 40 generalized inventive principles and the
%      "resolve a contradiction by separation" move. We map the principles that
%      reformulate cleanly onto SEMPL verb-patterns, transition signatures and
%      structural tiers, and record the ones that do NOT (the physical-effects
%      principles with no informational counterpart — the engineered analogue of
%      the antibiotic case's discovery_divergence/2).
%
%   2. Thought experiments — the reasoning moves shared by machine and human
%      thought experiments (idealization, limiting case, counterfactual,
%      symmetry/invariance, elimination). Each is catalogued as a METHOD SKELETON:
%      an ordered chain of canonical SEMPL pattern verbs that D8's methods
%      ontology will expand into an action/7 sub-chain the engine can order and
%      repair. These feed D8 (methods) and D10 (the Aristarchus rederivation).
%
% This file holds NO domain process model (per the D9 plan: "deliverable is
% analysis + ontology contributions, not a domain process model"). It is a pure
% knowledge module, consumed by its test and — later — by the D8 methods ontology.
% Every verb referenced below is a real cnl_ontology verb_pattern/2 (validated by
% tests/test_problem_solving_ontology.pl); new verbs are NOT minted here — a method
% that needs one is routed through the D1 verb-naming signal in D8.

:- module(problem_solving_ontology, [
    triz_principle/2,
    triz_mapping/4,
    triz_separation/3,
    triz_reformulation_limit/2,
    thought_experiment_move/2,
    te_method_skeleton/3,
    te_feeds/3,
    problem_solving_paradigm/3,
    paradigm_contrast/3,
    triz_clean_mappings/1,
    te_methods_for_phase/2,
    referenced_verbs/1
]).

:- discontiguous triz_principle/2.
:- discontiguous triz_mapping/4.

% ===========================================================================
% 1. TRIZ — generalized inventive principles
% ===========================================================================

%! triz_principle(?Number:integer, ?Name:atom) is nondet.
%  A representative subset of Altshuller's 40 inventive principles — the ones
%  that bear on information-process reformulation (cleanly or not).
triz_principle(1,  segmentation).
triz_principle(2,  taking_out).
triz_principle(3,  local_quality).
triz_principle(4,  asymmetry).
triz_principle(10, preliminary_action).
triz_principle(13, inversion).
triz_principle(15, dynamics).
triz_principle(24, intermediary).
triz_principle(25, self_service).
triz_principle(26, copying).
triz_principle(28, mechanics_substitution).
triz_principle(35, parameter_change).
triz_principle(36, phase_transition).
triz_principle(37, thermal_expansion).

%! triz_mapping(?Principle:atom, ?Construct, ?Fidelity:atom, ?Note:atom) is nondet.
%  Maps a TRIZ principle onto a concrete SEMPL construct. Construct is one of
%    verb_pattern(P)                  — a canonical cnl_ontology pattern verb
%    transition_signature(From,To)    — a slot-flow signature
%    structural(Tier)                 — a structural-tier edge family
%    method(M)                        — a D8 method (forward reference)
%  Fidelity ∈ {clean, partial, none}:
%    clean   — reformulates directly onto an existing SEMPL primitive
%    partial — maps in spirit but needs a new method/verb (route via D1/D8)
%    none    — physical/energetic principle with no informational counterpart
triz_mapping(segmentation, structural(object_sequence), clean,
    'Divide the system into independent parts = decompose a process into ordered object_sequence steps; the structural tier already does this.').
triz_mapping(taking_out, verb_pattern(prune), clean,
    'Extract the one interfering part = prune the offending edge/step (causal_grapher prune); keep the useful remainder.').
triz_mapping(local_quality, structural(object_lifecycle_pattern), partial,
    'Give each part the condition it needs = per-object lifecycle stage; partial because SEMPL has no per-step quality parameterisation yet.').
triz_mapping(asymmetry, none, none,
    'Replace symmetric form with asymmetric geometry = a spatial/physical move with no information-process counterpart.').
triz_mapping(preliminary_action, verb_pattern(sort), clean,
    'Perform the action in advance / pre-arrange = topological reordering so a step precedes its dependents (topo_sorter sort).').
triz_mapping(inversion, method(counterfactual), partial,
    'Do it the other way round / invert the assumption = the counterfactual thought-experiment move (negate a fact and propagate); a D8 method, not a single verb.').
triz_mapping(dynamics, verb_pattern(activate), partial,
    'Make a rigid thing adaptive / staged = process_control activation of an otherwise static step; partial, needs staged-method support.').
triz_mapping(intermediary, method(bridge_synthesis), clean,
    'Introduce an intermediary carrier = exactly the repair loop synthesising a create+send bridge (transfer) between a producer and a consumer that lack a path.').
triz_mapping(intermediary, verb_pattern(transfer), clean,
    'The intermediary that moves a validated block = the transfer verb (also the HGT analogue in the antibiotic case).').
triz_mapping(self_service, structural(process_step_precedes), clean,
    'The system services/repairs itself = SEMPL self-change loop (self_inspect detect -> repair); the engine improving its own ontology is self-service made literal.').
triz_mapping(self_service, verb_pattern(detect), clean,
    'Self-diagnosis half of self-service = the detect (gap detection / self_inspect) verb.').
triz_mapping(copying, verb_pattern(generate), clean,
    'Use a cheap copy instead of the original = generate a new object FROM a source (Aux=source); copying is a creation-from-source step.').
triz_mapping(mechanics_substitution, structural(object_sequence), clean,
    'Replace a mechanical system with a field/informational one = the whole SEMPL stance: model the process as information flow rather than matter; the headline reformulation that makes both case studies possible.').
triz_mapping(parameter_change, verb_pattern(modify), clean,
    'Change a parameter / degree of an object = the modify (info_processing) verb acting on an existing object.').
triz_mapping(phase_transition, none, none,
    'Exploit a phase change (freeze/boil) = an energetic/material effect with no information-process counterpart.').
triz_mapping(thermal_expansion, none, none,
    'Exploit thermal expansion = a physical effect; no informational reformulation.').

%! triz_separation(?SeparationPrinciple:atom, ?Construct, ?Note:atom) is nondet.
%  TRIZ resolves a *physical contradiction* (X must be both A and not-A) by
%  separation. Each separation principle reformulates onto a SEMPL control
%  construct — the engineered counterpart of "entropy collapse under a constraint".
triz_separation(separation_in_time, structural(process_step_precedes),
    'Be A then not-A over time = sequence the conflicting requirements into ordered phases (the clinical-trial enroll-then-dose phasing).').
triz_separation(separation_in_space, parallel_subchains,
    'Be A here and not-A there = independent concurrent sub-chains (the clinical-trial site-A / site-B parallel enrollment).').
triz_separation(separation_on_condition, exclusive_branch,
    'Be A under one condition, not-A under another = a first-class decision gate (process_branch / exclusive_branch — the IRB and interim-analysis gates).').
triz_separation(separation_system_level, structural(object_sequence),
    'Be A at the part level, not-A at the whole level = the part/whole structural tier (object_sequence over has_part).').

%! triz_reformulation_limit(?Aspect:atom, ?Note:atom) is nondet.
%  Where TRIZ does NOT reformulate cleanly onto SEMPL — the engineered analogue of
%  the antibiotic case's discovery_divergence/2. Records the honest reach limits.
triz_reformulation_limit(physical_effects_principles,
    'Principles grounded in matter/energy (asymmetry, phase transition, thermal expansion, pneumatics, colour change) describe physical transformations and have no informational counterpart; they map to none.').
triz_reformulation_limit(contradiction_matrix,
    'TRIZ''s 39x39 parameter contradiction matrix is a static lookup over engineering parameters; SEMPL has no fixed parameter taxonomy. Our contradiction is dynamic — a verification-verdict trade-off (an amendment that helps one process may regress the guardrails, the D6 invariant) — not a table lookup.').
triz_reformulation_limit(ideal_final_result,
    'TRIZ''s "ideal final result" (function delivered with zero cost/harm) is a goal-state heuristic; it aligns in spirit with process_goal but is not operationalised as an engine-checkable target.').

% ===========================================================================
% 2. Thought-experiment reasoning moves (feed the D8 methods ontology)
% ===========================================================================

%! thought_experiment_move(?Move:atom, ?Note:atom) is nondet.
%  The reasoning moves common to machine and human thought experiments.
thought_experiment_move(idealization,
    'Strip the situation to its essential entities, discarding the irrelevant, and observe what must still hold.').
thought_experiment_move(limiting_case,
    'Push a parameter to an extreme (zero / infinity) and read off the limiting behaviour.').
thought_experiment_move(counterfactual,
    'Negate or remove one fact and propagate the consequences to test what depends on it (the engine''s explain_counterfactual probe).').
thought_experiment_move(symmetry_invariance,
    'Apply a transformation and assert the outcome is unchanged; a detected change refutes the assumed invariance.').
thought_experiment_move(elimination,
    'Enumerate the alternatives, refute all but one, and adopt the survivor (the Aristotle / Sherlock move).').

%! te_method_skeleton(?Move:atom, ?VerbChain:list, ?Note:atom) is nondet.
%  Each thought-experiment move as an ordered chain of canonical SEMPL pattern
%  verbs. D8 expands a skeleton into an action/7 sub-chain (binding actors,
%  objects, tools) that the engine orders and repairs like any process. Every
%  verb here is a real cnl_ontology verb_pattern/2 (validated by the test).
te_method_skeleton(idealization, [select, prune, compare],
    'select the essential entities, prune the irrelevant, compare the stripped model against the full one to confirm nothing load-bearing was dropped.').
te_method_skeleton(limiting_case, [modify, run, monitor, detect],
    'modify a parameter toward an extreme, run the model, monitor the trajectory, detect the limiting behaviour.').
te_method_skeleton(counterfactual, [modify, run, compare, detect],
    'modify (negate) one fact, run, compare against the baseline run, detect the divergence attributable to that fact.').
te_method_skeleton(symmetry_invariance, [modify, compare, confirm],
    'modify by applying the candidate transformation, compare transformed vs original outcome, confirm invariance (or detect a break).').
te_method_skeleton(elimination, [compare, select, prune],
    'compare each alternative against the evidence, select the survivor, prune the refuted ones.').

%! te_feeds(?Move:atom, ?Phase:atom, ?MethodName:atom) is nondet.
%  Which downstream phase consumes each move, and under what D8 method name.
te_feeds(idealization,        d8,  idealization).
te_feeds(limiting_case,       d8,  limiting_case).
te_feeds(counterfactual,      d8,  counterfactual).
te_feeds(symmetry_invariance, d8,  symmetry).
te_feeds(elimination,         d8,  elimination).
% The Aristarchus rederivation (D10) drives analogy + symmetry + elimination.
te_feeds(symmetry_invariance, d10, symmetry).
te_feeds(elimination,         d10, elimination).

% ===========================================================================
% 3. Natural vs engineered comparison (the publication axis)
% ===========================================================================

%! problem_solving_paradigm(?Case:atom, ?Nature:atom, ?Note:atom) is nondet.
problem_solving_paradigm(antibiotic_resistance, natural,
    'Blind pre-selection variation filtered by irreversible, generational selection; the generator is blind to whether a variant will pass.').
problem_solving_paradigm(triz, engineered,
    'Directed contradiction-resolution from a finite catalogue of generalized principles; the solver chooses a principle deliberately.').
problem_solving_paradigm(thought_experiment, engineered,
    'Idealized counterfactual reasoning that reaches a conclusion by derivation, without running a physical or generational trial at all.').

%! paradigm_contrast(?Axis:atom, ?NaturalSide:atom, ?EngineeredSide:atom) is nondet.
%  The axes on which natural (antibiotic) and engineered (TRIZ / thought
%  experiment) discovery differ — the structure of the D7 publication comparison.
paradigm_contrast(variation_source,
    'random, undirected (Luria-Delbruck)',
    'directed — a principle is selected or a fact is deliberately negated').
paradigm_contrast(verification_cost,
    'irreversible death, paid in generations',
    'reversible sandbox / pure inference, paid in compute').
paradigm_contrast(search_breadth,
    'massively parallel, mostly wasted variants',
    'narrow, one reasoned candidate at a time').
paradigm_contrast(category_invention,
    'limited to local edits + block transfer',
    'invents new structural categories (the SEMPL structural tier; TRIZ separation across system levels)').

% ===========================================================================
% 4. Summary helpers
% ===========================================================================

%! triz_clean_mappings(-Principles:list) is det.
%  The TRIZ principles that reformulate cleanly onto an existing SEMPL primitive.
triz_clean_mappings(Principles) :-
    findall(P, triz_mapping(P, _, clean, _), Ps),
    sort(Ps, Principles).

%! te_methods_for_phase(+Phase:atom, -Methods:list) is det.
%  The D8/D10 method names a downstream phase draws from this catalogue.
te_methods_for_phase(Phase, Methods) :-
    findall(M, te_feeds(_, Phase, M), Ms),
    sort(Ms, Methods).

%! referenced_verbs(-Verbs:list) is det.
%  Every canonical pattern verb referenced by a TRIZ verb_pattern mapping or a
%  thought-experiment method skeleton — used by the test to assert that D9 mints
%  no new verbs (all must exist in cnl_ontology).
referenced_verbs(Verbs) :-
    findall(V, triz_mapping(_, verb_pattern(V), _, _), MV),
    findall(V, ( te_method_skeleton(_, Chain, _), member(V, Chain) ), TV),
    append(MV, TV, All),
    sort(All, Verbs).

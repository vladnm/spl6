% antibiotic_resistance.pl
%
% Discovery Phase — D4b: antibiotic resistance encoded as an INFORMATION process
% and run through the SEMPL engine (repair + discovery harness). Companion to the
% D4a analysis in docs/discovery_antibiotic_case.md.
%
% The model deliberately encodes resistance NOT as biochemistry but as the
% discovery loop the case study extracted:  variation -> verification -> selection
% -> fixation.  Each step uses a canonical SEMPL pattern verb so the same engine
% that repairs commercial workflows also handles a natural discovery process:
%
%   record        genome maintained by the ancestral population        (an1-an3)
%   variation     point mutation (single-fact edit) + HGT cassette      (an4-an9)
%                 (block import) -> a diversified variant population     (an10-an11)
%   constraint    the antibiotic is IMPOSED and READS the record;       (an12-an15)
%                 it filters, it does not write (Luria-Delbruck)
%   selection     survivors selected; surviving genome isolated,         (an16-an21)
%                 confirmed, authorized
%   fixation      surviving genome inherited, fixed, committed,          (an22-an26)
%                 resistance trait expressed (mutual information committed)
%
% The biology<->SEMPL mapping is made machine-readable as discovery_analogy/3
% (mutation = amendment, selection = verification, entropy reduction = constraint
% addition, fixation = human-gated promotion) and the four "do not copy nature"
% divergences as discovery_divergence/2.

:- module(process_library_antibiotic_resistance, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    has_part/3,
    process_step/7,
    normalized_step/7,
    normalized_actions/1,
    known_gap/2,
    research_track/2,
    next_modeling_step/2,
    discovery_analogy/3,
    discovery_divergence/2,
    run_antibiotic_resistance_research_analysis/0,
    run_antibiotic_resistance_research_session/0
]).
:- use_module('../../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, antibiotic_resistance).
process_metadata(title, 'Antibiotic resistance as an information-system discovery process').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the emergence of antibiotic resistance purely as an information process - genome record, blind variation (point mutation and horizontal gene transfer), an antibiotic constraint that filters rather than writes the record, selection of survivors, and fixation - so the SEMPL discovery loop (variation -> verification -> selection) can be exercised on a natural case and compared, attribute by attribute, with the engine self-change schema.').

% --- Ontology entities -----------------------------------------------------
process_entity(ancestral_population, organization).
process_entity(descendant_population, organization).
process_entity(donor_strain, unspecified_agent).
process_entity(antibiotic_environment, unspecified_agent).
process_entity(variation_operator, system_component).
process_entity(selection_process, system_component).
process_entity(genome, artifact).
process_entity(point_mutation, artifact).
process_entity(resistance_cassette, artifact).
process_entity(variant_genome, artifact).
process_entity(hgt_variant_genome, artifact).
process_entity(variant_population, artifact).
process_entity(antibiotic, artifact).
process_entity(surviving_genome, artifact).
process_entity(fixed_genome, artifact).
process_entity(resistance_trait, artifact).

% The whole case is framed as information; records/edits are informational, the
% population and the drug are mixed (physical carriers of an informational role).
process_entity_context(genome, informational).
process_entity_context(point_mutation, informational).
process_entity_context(resistance_cassette, informational).
process_entity_context(variant_genome, informational).
process_entity_context(hgt_variant_genome, informational).
process_entity_context(variant_population, mixed).
process_entity_context(antibiotic, mixed).
process_entity_context(surviving_genome, informational).
process_entity_context(fixed_genome, informational).
process_entity_context(resistance_trait, informational).

has_part(ancestral_population, genome, variation_operator).
has_part(variation_operator, point_mutation, resistance_cassette).
has_part(descendant_population, fixed_genome, resistance_trait).

% --- Rich research view ----------------------------------------------------
% record base
process_step(ar1,  generate,  ancestral_population,   ancestral_population,   genome,             ancestral_population,    'genome:established').
process_step(ar2,  send,      ancestral_population,   ancestral_population,   genome,             variation_operator,      'genome:exposed_to_variation').
process_step(ar3,  receive,   variation_operator,     variation_operator,     genome,             ancestral_population,    'genome:received').
% variation: point mutation (single-fact edit, blind to the drug)
process_step(ar4,  generate,  variation_operator,     variation_operator,     point_mutation,     genome,                  'point_mutation:introduced').
process_step(ar5,  generate,  variation_operator,     variation_operator,     variant_genome,     point_mutation,          'variant_genome:formed').
% variation: horizontal gene transfer (validated block import)
process_step(ar6,  generate,  donor_strain,           donor_strain,           resistance_cassette, donor_strain,           'cassette:available').
process_step(ar7,  transfer,  donor_strain,           donor_strain,           resistance_cassette, variation_operator,     'cassette:horizontally_transferred').
process_step(ar8,  receive,   variation_operator,     variation_operator,     resistance_cassette, donor_strain,           'cassette:acquired').
process_step(ar9,  generate,  variation_operator,     variation_operator,     hgt_variant_genome,  resistance_cassette,    'hgt_variant_genome:formed').
% diversity raised (entropy up)
process_step(ar10, generate,  variation_operator,     variation_operator,     variant_population,  variant_genome,         'variant_population:diversified').
process_step(ar11, send,      variation_operator,     variation_operator,     variant_population,  antibiotic_environment, 'variant_population:released').
% constraint imposed (the antibiotic READS and filters; it does not write)
process_step(ar12, generate,  antibiotic_environment, antibiotic_environment, antibiotic,         antibiotic_environment,  'antibiotic:imposed').
process_step(ar13, receive,   antibiotic_environment, antibiotic_environment, variant_population,  variation_operator,     'variant_population:encountered').
process_step(ar14, compare,   antibiotic_environment, antibiotic_environment, variant_population,  antibiotic,             'genotype:filtered_by_constraint').
process_step(ar15, monitor,   antibiotic_environment, antibiotic_environment, variant_population,  antibiotic,             'survival:differential_observed').
% selection (entropy down): the survivor record is selected, then isolated (generated)
process_step(ar16, send,      antibiotic_environment, antibiotic_environment, variant_population,  selection_process,      'filtered_population:forwarded').
process_step(ar17, receive,   selection_process,      selection_process,      variant_population,  antibiotic_environment, 'filtered_population:received').
process_step(ar18, select,    selection_process,      selection_process,      variant_population,  antibiotic,             'survivors:selected').
process_step(ar19, generate,  selection_process,      selection_process,      surviving_genome,    variant_population,     'surviving_genome:isolated').
process_step(ar20, review,    selection_process,      selection_process,      surviving_genome,    antibiotic,             'survivor:confirmed_resistant').
process_step(ar21, authorize, selection_process,      selection_process,      surviving_genome,    descendant_population,   'survivor:authorized_for_fixation').
% fixation (entropy -> 0; record base updated, mutual information committed)
process_step(ar22, send,      selection_process,      selection_process,      surviving_genome,    descendant_population,   'survivor:transmitted').
process_step(ar23, receive,   descendant_population,  descendant_population,   surviving_genome,    selection_process,      'survivor:inherited').
process_step(ar24, generate,  descendant_population,  descendant_population,   fixed_genome,        surviving_genome,       'fixed_genome:fixed').
process_step(ar25, store,     descendant_population,  descendant_population,   fixed_genome,        descendant_population,   'fixed_genome:committed_to_record').
process_step(ar26, generate,  descendant_population,  descendant_population,   resistance_trait,    fixed_genome,           'resistance_trait:expressed').

% --- known gaps, research tracks, next steps -------------------------------
known_gap(fitness_cost, 'The model omits the fitness cost / compensatory trade-off of resistance; real resistant alleles often carry a growth penalty when the antibiotic constraint is absent.').
known_gap(population_dynamics, 'Selection is a single discrete filter step, not a multi-generation frequency-dependent process; entropy collapse is abstracted (named) rather than simulated over generations.').
known_gap(mechanism_resolution, 'Distinct mechanisms (target-site modification, efflux, enzymatic degradation, porin loss) are folded into one point_mutation / resistance_cassette pair; mechanism-specific branches are not modeled.').

research_track(patterns, 'Variation/selection/fixation rendered as generate/compare/select/store tests whether the canonical pattern set covers a natural discovery process, not only commercial workflows.').
research_track(signatures, 'The generate -> compare -> select -> store motif (variation -> verification -> selection) is a candidate cross-domain transition signature for discovery loops; check it against the registry.').
research_track(engine_math, 'Entropy collapse under an imposed constraint - mutual information I(O_promoted ; C_P) committed to the record - should inform a formal statement of discovery value.').

next_modeling_step(1, 'Add a fitness-cost branch so selection can reverse under drug withdrawal, exercising workflow-gated reversibility.').
next_modeling_step(2, 'Split the single antibiotic filter into target-modification, efflux, and enzymatic-degradation arms to pressure-test mechanism-specific ontology.').
next_modeling_step(3, 'Run the model through the D2 sandbox proposer and compare the proposed discovery attributes against discovery_analogy/3 to validate the biology -> SEMPL mapping end to end.').

% --- biology <-> SEMPL discovery mapping (the D4b comparison, machine-readable)
%! discovery_analogy(?BiologyRole, ?SemplRole, ?Note) is nondet.
%  Each natural-discovery role mapped to its SEMPL self-change counterpart.
discovery_analogy(point_mutation, single_fact_amendment,
    'Hamming-1 allele edit = one verb_pattern/object_sequence fact: minimal information, high leverage.').
discovery_analogy(horizontal_gene_transfer, coupled_amendment_block,
    'Validated cassette import = promote a dependencies-linked proposal set together (the HGT/F2 block).').
discovery_analogy(antibiotic_selective_pressure, sandbox_verification_constraint,
    'The drug reads and filters the record but does not write it = the D2 sandbox/D0 benchmark is a verification environment, not a cause.').
discovery_analogy(variant_generation, proposal_generation,
    'Random pre-selection variation (Luria-Delbruck) = proposer emits candidates blind to pass/fail; variation precedes verification.').
discovery_analogy(differential_survival, verification_verdict,
    'Survival + reproduction under the drug = verification(Method,Evidence,Verdict): survived -> verified, died -> refuted.').
discovery_analogy(entropy_collapse, constraint_addition,
    'Genotype distribution collapses to survivors = many proposals reduce to the one verified amendment; mutual information committed to the record.').
discovery_analogy(fixation, human_gated_promotion,
    'Surviving record copied into the population = promotion into the live ontology (still human-gated in SEMPL).').

%! discovery_divergence(?Aspect, ?Note) is nondet.
%  The four points (D4a section 3) where machine discovery must NOT copy nature.
discovery_divergence(directed_variation,
    'SEMPL proposer names the specific missing fact (D0 declarative recall 1.0); nature mutates at random and wastes most variants.').
discovery_divergence(reversible_sandbox,
    'SEMPL verifies in a transient sandbox that asserts nothing into the live ontology (the D0/D2 zero-live-mutation invariant); nature verifies by irreversible death.').
discovery_divergence(deliberate_block_transfer,
    'SEMPL promotes a reviewed amendment block in one human-gated step; HGT is opportunistic and undirected.').
discovery_divergence(category_invention,
    'SEMPL structural tier (object_sequence / object_lifecycle_pattern / process_step_precedes) is category invention beyond single-allele local search.').

% --- executable normalization ----------------------------------------------
normalized_step(an1,  generate,  ancestral_population,   ancestral_population,   genome,             ancestral_population,    'genome:established').
normalized_step(an2,  send,      ancestral_population,   ancestral_population,   genome,             variation_operator,      'genome:exposed_to_variation').
normalized_step(an3,  receive,   variation_operator,     variation_operator,     genome,             ancestral_population,    'genome:received').
normalized_step(an4,  generate,  variation_operator,     variation_operator,     point_mutation,     genome,                  'point_mutation:introduced').
normalized_step(an5,  generate,  variation_operator,     variation_operator,     variant_genome,     point_mutation,          'variant_genome:formed').
normalized_step(an6,  generate,  donor_strain,           donor_strain,           resistance_cassette, donor_strain,           'cassette:available').
normalized_step(an7,  transfer,  donor_strain,           donor_strain,           resistance_cassette, variation_operator,     'cassette:horizontally_transferred').
normalized_step(an8,  receive,   variation_operator,     variation_operator,     resistance_cassette, donor_strain,           'cassette:acquired').
normalized_step(an9,  generate,  variation_operator,     variation_operator,     hgt_variant_genome,  resistance_cassette,    'hgt_variant_genome:formed').
normalized_step(an10, generate,  variation_operator,     variation_operator,     variant_population,  variant_genome,         'variant_population:diversified').
normalized_step(an11, send,      variation_operator,     variation_operator,     variant_population,  antibiotic_environment, 'variant_population:released').
normalized_step(an12, generate,  antibiotic_environment, antibiotic_environment, antibiotic,         antibiotic_environment,  'antibiotic:imposed').
normalized_step(an13, receive,   antibiotic_environment, antibiotic_environment, variant_population,  variation_operator,     'variant_population:encountered').
normalized_step(an14, compare,   antibiotic_environment, antibiotic_environment, variant_population,  antibiotic,             'genotype:filtered_by_constraint').
normalized_step(an15, monitor,   antibiotic_environment, antibiotic_environment, variant_population,  antibiotic,             'survival:differential_observed').
normalized_step(an16, send,      antibiotic_environment, antibiotic_environment, variant_population,  selection_process,      'filtered_population:forwarded').
normalized_step(an17, receive,   selection_process,      selection_process,      variant_population,  antibiotic_environment, 'filtered_population:received').
normalized_step(an18, select,    selection_process,      selection_process,      variant_population,  antibiotic,             'survivors:selected').
normalized_step(an19, generate,  selection_process,      selection_process,      surviving_genome,    variant_population,     'surviving_genome:isolated').
normalized_step(an20, review,    selection_process,      selection_process,      surviving_genome,    antibiotic,             'survivor:confirmed_resistant').
normalized_step(an21, authorize, selection_process,      selection_process,      surviving_genome,    descendant_population,   'survivor:authorized_for_fixation').
normalized_step(an22, send,      selection_process,      selection_process,      surviving_genome,    descendant_population,   'survivor:transmitted').
normalized_step(an23, receive,   descendant_population,  descendant_population,   surviving_genome,    selection_process,      'survivor:inherited').
normalized_step(an24, generate,  descendant_population,  descendant_population,   fixed_genome,        surviving_genome,       'fixed_genome:fixed').
normalized_step(an25, store,     descendant_population,  descendant_population,   fixed_genome,        descendant_population,   'fixed_genome:committed_to_record').
normalized_step(an26, generate,  descendant_population,  descendant_population,   resistance_trait,    fixed_genome,           'resistance_trait:expressed').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

run_antibiotic_resistance_research_analysis :-
    normalized_actions(Actions),
    repair_process(Actions, Repaired),
    writeln('Antibiotic resistance (information model) - normalized executable sequence'),
    print_numbered_process(Actions, 1),
    nl,
    writeln('Antibiotic resistance (information model) - repaired sequence'),
    print_numbered_process(Repaired, 1).

run_antibiotic_resistance_research_session :-
    session_open(antibiotic_resistance, Session),
    normalized_actions(InputActions),
    repair_process(InputActions, CorrectedActions),
    findall(A, member(action(_, _, A, _, _, _, _), CorrectedActions), RawActors),
    sort(RawActors, Actors),
    findall(O, member(action(_, _, _, _, O, _, _), CorrectedActions), RawObjects),
    sort(RawObjects, Objects),
    session_log(Session, actors, Actors),
    session_log(Session, objects, Objects),
    findall(entity(E, Class), process_entity(E, Class), Ontology),
    session_log(Session, ontology_entities, Ontology),
    session_log(Session, actions('ANTIBIOTIC RESISTANCE INPUT'), InputActions),
    session_log(Session, actions('ANTIBIOTIC RESISTANCE CORRECTED'), CorrectedActions),
    findall(action(Id, Pat, Act, Tool, Obj, Aux, Res),
            ( member(action(Id, Pat, Act, Tool, Obj, Aux, Res), CorrectedActions),
              \+ member(action(Id, Pat, Act, Tool, Obj, Aux, Res), InputActions)
            ),
            DeltaActions),
    session_log(Session, actions('ANTIBIOTIC RESISTANCE DELTA'), DeltaActions),
    length(InputActions, OriginalCount),
    length(CorrectedActions, CorrectedCount),
    AddedCount is CorrectedCount - OriginalCount,
    session_log(Session, repair_summary, summary(OriginalCount, CorrectedCount, AddedCount)),
    create_session_graph(Session, antibiotic_resistance, InputActions, input),
    create_session_graph(Session, antibiotic_resistance, CorrectedActions, corrected),
    ( DeltaActions \= [] ->
        create_session_graph(Session, antibiotic_resistance, DeltaActions, delta)
    ;   session_log(Session, note, 'No inferred bridges were added for the normalized antibiotic resistance information model.')
    ),
    session_base_name(Session, BaseName),
    atomic_list_concat([BaseName, '-', slotflow], SlotflowStem),
    session_artifact_path(Session, SlotflowStem, dot, SlotflowDot),
    generate_slotflow_dot(antibiotic_resistance, CorrectedActions, SlotflowDot),
    session_dot_to_png(Session, SlotflowDot, slotflow, _),
    session_close(Session).

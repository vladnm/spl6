:- module(process_library_rna_transport, [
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
    run_rna_transport_research_analysis/0,
    run_rna_transport_research_session/0
]).
:- use_module('../../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, rna_transport).
process_metadata(title, 'Intercellular RNA transport research model').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model detailed extracellular-vesicle RNA exchange between cells, including donor and recipient regulatory networks, compartment-level agents, selective packaging, uptake, and downstream gene-silencing state changes.').

process_entity(donor_cell, organization).
process_entity(recipient_cell, organization).
process_entity(external_signal_source, unspecified_agent).
process_entity(donor_regulatory_network, system_component).
process_entity(recipient_regulatory_network, system_component).
process_entity(donor_nucleus, system_component).
process_entity(donor_cytoplasm, system_component).
process_entity(donor_membrane, system_component).
process_entity(microprocessor_complex, system_component).
process_entity(exportin_complex, system_component).
process_entity(dicer_complex, system_component).
process_entity(multivesicular_body, system_component).
process_entity(extracellular_space, system_component).
process_entity(recipient_membrane, system_component).
process_entity(recipient_endosome, system_component).
process_entity(recipient_risc, system_component).
process_entity(argonaute_complex, system_component).
process_entity(target_gene_network, system_component).
process_entity(donor_genome, artifact).
process_entity(inflammatory_cue, artifact).
process_entity(packaging_threshold, artifact).
process_entity(pri_mirna, artifact).
process_entity(pre_mirna, artifact).
process_entity(mature_mirna, artifact).
process_entity(selected_mirna, artifact).
process_entity(cargo_mirna, artifact).
process_entity(exosome, artifact).
process_entity(endocytic_vesicle, artifact).
process_entity(target_mrna, artifact).
process_entity(silencing_complex, artifact).
process_entity(gene_silencing_state, artifact).
process_entity(gene_expression_shift, artifact).

process_entity_context(donor_genome, mixed).
process_entity_context(inflammatory_cue, mixed).
process_entity_context(packaging_threshold, informational).
process_entity_context(pri_mirna, mixed).
process_entity_context(pre_mirna, mixed).
process_entity_context(mature_mirna, mixed).
process_entity_context(selected_mirna, mixed).
process_entity_context(cargo_mirna, mixed).
process_entity_context(exosome, physical).
process_entity_context(endocytic_vesicle, physical).
process_entity_context(target_mrna, mixed).
process_entity_context(silencing_complex, physical).
process_entity_context(gene_silencing_state, informational).
process_entity_context(gene_expression_shift, informational).

has_part(donor_cell, donor_nucleus, donor_cytoplasm).
has_part(donor_cell, donor_membrane, donor_regulatory_network).
has_part(donor_cytoplasm, microprocessor_complex, dicer_complex).
has_part(donor_cytoplasm, exportin_complex, multivesicular_body).
has_part(recipient_cell, recipient_membrane, recipient_endosome).
has_part(recipient_cell, recipient_risc, recipient_regulatory_network).
has_part(recipient_regulatory_network, argonaute_complex, target_gene_network).

% Rich research view: includes compartment-level actors and regulatory control.
process_step(rr1,  generate,  external_signal_source, external_signal_source, inflammatory_cue, external_signal_source, 'cue:generated').
process_step(rr2,  send,      external_signal_source, extracellular_space, inflammatory_cue, donor_cell, 'cue:sent').
process_step(rr3,  receive,   donor_cell, donor_membrane, inflammatory_cue, external_signal_source, 'cue:received').
process_step(rr4,  send,      donor_cell, donor_membrane, inflammatory_cue, donor_regulatory_network, 'cue:forwarded').
process_step(rr5,  receive,   donor_regulatory_network, donor_regulatory_network, inflammatory_cue, donor_cell, 'cue:received_by_regulation').
process_step(rr6,  generate,  donor_regulatory_network, donor_regulatory_network, packaging_threshold, donor_cell, 'threshold:generated').
process_step(rr7,  compare,   donor_regulatory_network, donor_regulatory_network, inflammatory_cue, packaging_threshold, 'cue:above_threshold').
process_step(rr8,  generate,  donor_nucleus, donor_nucleus, pri_mirna, donor_genome, 'pri_mirna:generated').
process_step(rr9,  send,      donor_nucleus, donor_nucleus, pri_mirna, microprocessor_complex, 'pri_mirna:sent').
process_step(rr10, receive,   microprocessor_complex, microprocessor_complex, pri_mirna, donor_nucleus, 'pri_mirna:received').
process_step(rr11, generate,  microprocessor_complex, microprocessor_complex, pre_mirna, pri_mirna, 'pre_mirna:generated').
process_step(rr12, send,      microprocessor_complex, microprocessor_complex, pre_mirna, exportin_complex, 'pre_mirna:sent').
process_step(rr13, receive,   exportin_complex, exportin_complex, pre_mirna, microprocessor_complex, 'pre_mirna:received').
process_step(rr14, send,      exportin_complex, exportin_complex, pre_mirna, donor_cytoplasm, 'pre_mirna:sent_to_cytoplasm').
process_step(rr15, receive,   donor_cytoplasm, donor_cytoplasm, pre_mirna, exportin_complex, 'pre_mirna:received_in_cytoplasm').
process_step(rr16, generate,  dicer_complex, dicer_complex, mature_mirna, pre_mirna, 'mature_mirna:generated').
process_step(rr17, send,      dicer_complex, dicer_complex, mature_mirna, donor_regulatory_network, 'mature_mirna:sent').
process_step(rr18, receive,   donor_regulatory_network, donor_regulatory_network, mature_mirna, dicer_complex, 'mature_mirna:received').
process_step(rr19, review,    donor_regulatory_network, donor_regulatory_network, mature_mirna, donor_cell, 'mirna:reviewed').
process_step(rr20, generate,    donor_regulatory_network, donor_regulatory_network, selected_mirna, mature_mirna, 'mirna:selected').  % Work 7 B2 T9: verb was select (a neutral verb cannot introduce selected_mirna)
process_step(rr21, authorize, donor_regulatory_network, donor_regulatory_network, selected_mirna, multivesicular_body, 'mirna:authorized_for_loading').
process_step(rr22, generate,  multivesicular_body, multivesicular_body, cargo_mirna, selected_mirna, 'cargo_mirna:generated').
process_step(rr23, store,     multivesicular_body, multivesicular_body, cargo_mirna, multivesicular_body, 'cargo_mirna:stored').
process_step(rr24, generate,  multivesicular_body, multivesicular_body, exosome, cargo_mirna, 'exosome:generated').
process_step(rr25, send,      multivesicular_body, multivesicular_body, exosome, donor_membrane, 'exosome:sent').
process_step(rr26, receive,   donor_membrane, donor_membrane, exosome, multivesicular_body, 'exosome:received').
process_step(rr27, send,      donor_membrane, donor_membrane, exosome, donor_cell, 'exosome:sent_to_cell').
process_step(rr28, receive,   donor_cell, donor_membrane, exosome, donor_membrane, 'exosome:received_by_cell').
process_step(rr29, send,      donor_cell, donor_membrane, exosome, recipient_cell, 'exosome:released').
process_step(rr30, receive,   recipient_cell, recipient_membrane, exosome, donor_cell, 'exosome:received').
process_step(rr31, send,      recipient_cell, recipient_membrane, exosome, recipient_membrane, 'exosome:forwarded_to_membrane').
process_step(rr32, receive,   recipient_membrane, recipient_membrane, exosome, recipient_cell, 'exosome:received_by_membrane').
process_step(rr33, connect,   recipient_membrane, recipient_membrane, exosome, recipient_endosome, 'exosome:docked').
process_step(rr34, generate,  recipient_endosome, recipient_endosome, endocytic_vesicle, exosome, 'endocytic_vesicle:generated').
process_step(rr35, send,      recipient_endosome, recipient_endosome, endocytic_vesicle, recipient_regulatory_network, 'vesicle:sent_for_review').
process_step(rr36, receive,   recipient_regulatory_network, recipient_regulatory_network, endocytic_vesicle, recipient_endosome, 'vesicle:received_for_review').
process_step(rr37, review,    recipient_regulatory_network, recipient_regulatory_network, endocytic_vesicle, recipient_cell, 'vesicle:reviewed').
process_step(rr38, generate,  recipient_endosome, recipient_endosome, cargo_mirna, endocytic_vesicle, 'cargo_mirna:generated_in_recipient').
process_step(rr39, send,      recipient_endosome, recipient_endosome, cargo_mirna, recipient_risc, 'cargo_mirna:sent').
process_step(rr40, receive,   recipient_risc, recipient_risc, cargo_mirna, recipient_endosome, 'cargo_mirna:received').
process_step(rr41, send,      recipient_risc, recipient_risc, cargo_mirna, recipient_regulatory_network, 'cargo_mirna:forwarded').
process_step(rr42, receive,   recipient_regulatory_network, recipient_regulatory_network, cargo_mirna, recipient_risc, 'cargo_mirna:received_for_matching').
process_step(rr43, generate,  target_gene_network, target_gene_network, target_mrna, target_gene_network, 'target_mrna:generated').
process_step(rr44, send,      target_gene_network, target_gene_network, target_mrna, recipient_regulatory_network, 'target_mrna:sent_for_monitoring').
process_step(rr45, receive,   recipient_regulatory_network, recipient_regulatory_network, target_mrna, target_gene_network, 'target_mrna:received_for_monitoring').
process_step(rr46, monitor,   recipient_regulatory_network, recipient_regulatory_network, target_mrna, recipient_cell, 'target_mrna:monitored').
process_step(rr47, compare,   recipient_regulatory_network, recipient_regulatory_network, target_mrna, cargo_mirna, 'target_mrna:matched').
process_step(rr48, send,      recipient_risc, recipient_risc, cargo_mirna, argonaute_complex, 'cargo_mirna:sent_to_argonaute').
process_step(rr49, receive,   argonaute_complex, argonaute_complex, cargo_mirna, recipient_risc, 'cargo_mirna:received_by_argonaute').
process_step(rr50, generate,  argonaute_complex, argonaute_complex, silencing_complex, cargo_mirna, 'silencing_complex:generated').
process_step(rr51, send,      argonaute_complex, argonaute_complex, silencing_complex, recipient_regulatory_network, 'silencing_complex:sent').
process_step(rr52, receive,   recipient_regulatory_network, recipient_regulatory_network, silencing_complex, argonaute_complex, 'silencing_complex:received').
process_step(rr53, review,    recipient_regulatory_network, recipient_regulatory_network, silencing_complex, target_mrna, 'silencing_complex:reviewed').
process_step(rr54, generate,  target_gene_network, target_gene_network, gene_silencing_state, silencing_complex, 'gene_silencing_state:generated').
process_step(rr55, generate,  recipient_regulatory_network, recipient_regulatory_network, gene_expression_shift, gene_silencing_state, 'gene_expression_shift:generated').
process_step(rr56, send,      recipient_regulatory_network, recipient_regulatory_network, gene_expression_shift, recipient_cell, 'gene_expression_shift:sent').
process_step(rr57, receive,   recipient_cell, recipient_regulatory_network, gene_expression_shift, recipient_regulatory_network, 'gene_expression_shift:received').

known_gap(cargo_selectivity, 'Cargo selection is represented as a discrete authorization step, but real RNA loading depends on multiple sequence motifs, RNA-binding proteins, and competing cargo pools.').
known_gap(endosomal_escape, 'The recipient-side release of RNA cargo is compressed into a send/receive handoff; mechanistic endosomal escape and membrane fusion variants need richer control semantics.').
known_gap(regulatory_resolution, 'The current model stops at gene-silencing state change and does not yet separate translational repression, mRNA decay, feedback compensation, or multi-cell propagation.').

research_track(patterns, 'Stress sensing, vesicle trafficking, and gene-control processes should pressure-test whether the current canonical pattern set remains generic outside commercial workflows.').
research_track(signatures, 'Repeated send/receive, monitor/compare, and regulatory review motifs in cell biology should refine which transition signatures are genuinely cross-domain.').
research_track(engine_math, 'Intercellular RNA transport introduces nested agents and stateful regulation, which should inform the mathematical restatement of multi-scale workflows.').

next_modeling_step(1, 'Separate exosome biogenesis, docking, membrane fusion, and uptake variants so the transport phase can branch by biological context.').
next_modeling_step(2, 'Add explicit receptor-side decisions for endosomal escape versus degradation to test workflow-gated control in biological regulation.').
next_modeling_step(3, 'Model one concrete signaling family, such as inflammatory miRNA or tumor-derived suppressive miRNA, to pressure-test ontology specificity.').
next_modeling_step(4, 'Compare the recurring RNA-transport motifs against windows and sales to distinguish truly shared workflow primitives from biology-specific control loops.').

% Executable normalization aligned with the current engine.
normalized_step(rn1,  generate,  external_signal_source, external_signal_source, inflammatory_cue, external_signal_source, 'cue:generated').
normalized_step(rn2,  send,      external_signal_source, extracellular_space, inflammatory_cue, donor_cell, 'cue:sent').
normalized_step(rn3,  receive,   donor_cell, donor_membrane, inflammatory_cue, external_signal_source, 'cue:received').
normalized_step(rn4,  send,      donor_cell, donor_membrane, inflammatory_cue, donor_regulatory_network, 'cue:forwarded').
normalized_step(rn5,  receive,   donor_regulatory_network, donor_regulatory_network, inflammatory_cue, donor_cell, 'cue:received_by_regulation').
normalized_step(rn6,  generate,  donor_regulatory_network, donor_regulatory_network, packaging_threshold, donor_cell, 'threshold:generated').
normalized_step(rn7,  compare,   donor_regulatory_network, donor_regulatory_network, inflammatory_cue, packaging_threshold, 'cue:above_threshold').
normalized_step(rn8,  generate,  donor_nucleus, donor_nucleus, pri_mirna, donor_genome, 'pri_mirna:generated').
normalized_step(rn9,  send,      donor_nucleus, donor_nucleus, pri_mirna, microprocessor_complex, 'pri_mirna:sent').
normalized_step(rn10, receive,   microprocessor_complex, microprocessor_complex, pri_mirna, donor_nucleus, 'pri_mirna:received').
normalized_step(rn11, generate,  microprocessor_complex, microprocessor_complex, pre_mirna, pri_mirna, 'pre_mirna:generated').
normalized_step(rn12, send,      microprocessor_complex, microprocessor_complex, pre_mirna, exportin_complex, 'pre_mirna:sent').
normalized_step(rn13, receive,   exportin_complex, exportin_complex, pre_mirna, microprocessor_complex, 'pre_mirna:received').
normalized_step(rn14, send,      exportin_complex, exportin_complex, pre_mirna, donor_cytoplasm, 'pre_mirna:sent_to_cytoplasm').
normalized_step(rn15, receive,   donor_cytoplasm, donor_cytoplasm, pre_mirna, exportin_complex, 'pre_mirna:received_in_cytoplasm').
normalized_step(rn16, generate,  dicer_complex, dicer_complex, mature_mirna, pre_mirna, 'mature_mirna:generated').
normalized_step(rn17, send,      dicer_complex, dicer_complex, mature_mirna, donor_regulatory_network, 'mature_mirna:sent').
normalized_step(rn18, receive,   donor_regulatory_network, donor_regulatory_network, mature_mirna, dicer_complex, 'mature_mirna:received').
normalized_step(rn19, review,    donor_regulatory_network, donor_regulatory_network, mature_mirna, donor_cell, 'mirna:reviewed').
normalized_step(rn20, generate,    donor_regulatory_network, donor_regulatory_network, selected_mirna, mature_mirna, 'mirna:selected').  % Work 7 B2 T9: verb was select (a neutral verb cannot introduce selected_mirna)
normalized_step(rn21, authorize, donor_regulatory_network, donor_regulatory_network, selected_mirna, multivesicular_body, 'mirna:authorized_for_loading').
normalized_step(rn22, generate,  multivesicular_body, multivesicular_body, cargo_mirna, selected_mirna, 'cargo_mirna:generated').
normalized_step(rn23, store,     multivesicular_body, multivesicular_body, cargo_mirna, multivesicular_body, 'cargo_mirna:stored').
normalized_step(rn24, generate,  multivesicular_body, multivesicular_body, exosome, cargo_mirna, 'exosome:generated').
normalized_step(rn25, send,      multivesicular_body, multivesicular_body, exosome, donor_membrane, 'exosome:sent').
normalized_step(rn26, receive,   donor_membrane, donor_membrane, exosome, multivesicular_body, 'exosome:received').
normalized_step(rn27, send,      donor_membrane, donor_membrane, exosome, donor_cell, 'exosome:sent_to_cell').
normalized_step(rn28, receive,   donor_cell, donor_membrane, exosome, donor_membrane, 'exosome:received_by_cell').
normalized_step(rn29, send,      donor_cell, donor_membrane, exosome, recipient_cell, 'exosome:released').
normalized_step(rn30, receive,   recipient_cell, recipient_membrane, exosome, donor_cell, 'exosome:received').
normalized_step(rn31, send,      recipient_cell, recipient_membrane, exosome, recipient_membrane, 'exosome:forwarded_to_membrane').
normalized_step(rn32, receive,   recipient_membrane, recipient_membrane, exosome, recipient_cell, 'exosome:received_by_membrane').
normalized_step(rn33, connect,   recipient_membrane, recipient_membrane, exosome, recipient_endosome, 'exosome:docked').
normalized_step(rn34, generate,  recipient_endosome, recipient_endosome, endocytic_vesicle, exosome, 'endocytic_vesicle:generated').
normalized_step(rn35, send,      recipient_endosome, recipient_endosome, endocytic_vesicle, recipient_regulatory_network, 'vesicle:sent_for_review').
normalized_step(rn36, receive,   recipient_regulatory_network, recipient_regulatory_network, endocytic_vesicle, recipient_endosome, 'vesicle:received_for_review').
normalized_step(rn37, review,    recipient_regulatory_network, recipient_regulatory_network, endocytic_vesicle, recipient_cell, 'vesicle:reviewed').
normalized_step(rn38, generate,  recipient_endosome, recipient_endosome, cargo_mirna, endocytic_vesicle, 'cargo_mirna:generated_in_recipient').
normalized_step(rn39, send,      recipient_endosome, recipient_endosome, cargo_mirna, recipient_risc, 'cargo_mirna:sent').
normalized_step(rn40, receive,   recipient_risc, recipient_risc, cargo_mirna, recipient_endosome, 'cargo_mirna:received').
normalized_step(rn41, send,      recipient_risc, recipient_risc, cargo_mirna, recipient_regulatory_network, 'cargo_mirna:forwarded').
normalized_step(rn42, receive,   recipient_regulatory_network, recipient_regulatory_network, cargo_mirna, recipient_risc, 'cargo_mirna:received_for_matching').
normalized_step(rn43, generate,  target_gene_network, target_gene_network, target_mrna, target_gene_network, 'target_mrna:generated').
normalized_step(rn44, send,      target_gene_network, target_gene_network, target_mrna, recipient_regulatory_network, 'target_mrna:sent_for_monitoring').
normalized_step(rn45, receive,   recipient_regulatory_network, recipient_regulatory_network, target_mrna, target_gene_network, 'target_mrna:received_for_monitoring').
normalized_step(rn46, monitor,   recipient_regulatory_network, recipient_regulatory_network, target_mrna, recipient_cell, 'target_mrna:monitored').
normalized_step(rn47, compare,   recipient_regulatory_network, recipient_regulatory_network, target_mrna, cargo_mirna, 'target_mrna:matched').
normalized_step(rn48, send,      recipient_risc, recipient_risc, cargo_mirna, argonaute_complex, 'cargo_mirna:sent_to_argonaute').
normalized_step(rn49, receive,   argonaute_complex, argonaute_complex, cargo_mirna, recipient_risc, 'cargo_mirna:received_by_argonaute').
normalized_step(rn50, generate,  argonaute_complex, argonaute_complex, silencing_complex, cargo_mirna, 'silencing_complex:generated').
normalized_step(rn51, send,      argonaute_complex, argonaute_complex, silencing_complex, recipient_regulatory_network, 'silencing_complex:sent').
normalized_step(rn52, receive,   recipient_regulatory_network, recipient_regulatory_network, silencing_complex, argonaute_complex, 'silencing_complex:received').
normalized_step(rn53, review,    recipient_regulatory_network, recipient_regulatory_network, silencing_complex, target_mrna, 'silencing_complex:reviewed').
normalized_step(rn54, generate,  target_gene_network, target_gene_network, gene_silencing_state, silencing_complex, 'gene_silencing_state:generated').
normalized_step(rn55, generate,  recipient_regulatory_network, recipient_regulatory_network, gene_expression_shift, gene_silencing_state, 'gene_expression_shift:generated').
normalized_step(rn56, send,      recipient_regulatory_network, recipient_regulatory_network, gene_expression_shift, recipient_cell, 'gene_expression_shift:sent').
normalized_step(rn57, receive,   recipient_cell, recipient_regulatory_network, gene_expression_shift, recipient_regulatory_network, 'gene_expression_shift:received').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

run_rna_transport_research_analysis :-
    normalized_actions(Actions),
    repair_process(Actions, Repaired),
    writeln('RNA transport research model — normalized executable sequence'),
    print_numbered_process(Actions, 1),
    nl,
    writeln('RNA transport research model — repaired sequence'),
    print_numbered_process(Repaired, 1).

run_rna_transport_research_session :-
    session_open(rna_transport, Session),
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
    session_log(Session, actions('RNA TRANSPORT INPUT'), InputActions),
    session_log(Session, actions('RNA TRANSPORT CORRECTED'), CorrectedActions),
    findall(action(Id, Pat, Act, Tool, Obj, Aux, Res),
            ( member(action(Id, Pat, Act, Tool, Obj, Aux, Res), CorrectedActions),
              \+ member(action(Id, Pat, Act, Tool, Obj, Aux, Res), InputActions)
            ),
            DeltaActions),
    session_log(Session, actions('RNA TRANSPORT DELTA'), DeltaActions),
    length(InputActions, OriginalCount),
    length(CorrectedActions, CorrectedCount),
    AddedCount is CorrectedCount - OriginalCount,
    session_log(Session, repair_summary, summary(OriginalCount, CorrectedCount, AddedCount)),
    create_session_graph(Session, rna_transport, InputActions, input),
    create_session_graph(Session, rna_transport, CorrectedActions, corrected),
    ( DeltaActions \= [] ->
        create_session_graph(Session, rna_transport, DeltaActions, delta)
    ;   session_log(Session, note, 'No inferred bridges were added for the normalized RNA transport research process.')
    ),
    session_base_name(Session, BaseName),
    atomic_list_concat([BaseName, '-', slotflow], SlotflowStem),
    session_artifact_path(Session, SlotflowStem, dot, SlotflowDot),
    generate_slotflow_dot(rna_transport, CorrectedActions, SlotflowDot),
    session_dot_to_png(Session, SlotflowDot, slotflow, _),
    session_close(Session).
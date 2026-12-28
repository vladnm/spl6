% result_conventions.pl — declared result-naming conventions (Work 7 B2, T8)
%
% Human decision 2026-11-12: the result of a step may name an entity other than the
% step's object when the process declares the relation. Fixing these names instead
% (making every result name the object) dropped declarative precision from 0.963542
% to 0.885417 (records/work7/b2/fixes.md): the engine's discovery reads them.
%
%   result_names(?Domain, ?Object, ?Named, ?Kind)
%     Kind = short_form      Named's word tokens are a subset or superset of Object's
%                            (dvd for vista_dvd; unused_investigational_product)
%            related_entity  Named is a related entity whose state the step changes
%                            (stock on a vista_dvd step; site_a on an enrolment record)
% The kind is computed from the names, mechanically; the 29 pairs are the T8 findings
% of 2026-11-11 (records/work7/b2/intact_v1.tsv). T8 still reports any undeclared pair.

:- module(result_conventions, [result_names/4]).

result_names(antibiotic_resistance, resistance_cassette, cassette, short_form).
result_names(antibiotic_resistance, surviving_genome, survivor, related_entity).
result_names(antibiotic_resistance, variant_population, filtered_population, related_entity).
result_names(antibiotic_resistance, variant_population, genotype, related_entity).
result_names(antibiotic_resistance, variant_population, survival, related_entity).
result_names(antibiotic_resistance, variant_population, survivors, related_entity).
result_names(clinical_trials, enrollment_record_a, site_a, related_entity).
result_names(clinical_trials, enrollment_record_a, site_a_enrollment, related_entity).
result_names(clinical_trials, enrollment_record_b, site_b, related_entity).
result_names(clinical_trials, enrollment_record_b, site_b_enrollment, related_entity).
result_names(clinical_trials, interim_analysis_result, interim_analysis, short_form).
result_names(clinical_trials, investigational_product, unused_investigational_product, short_form).
result_names(clinical_trials, irb_approval, trial, related_entity).
result_names(clinical_trials, regulatory_decision, marketing_authorization, related_entity).
result_names(rna_transport, endocytic_vesicle, vesicle, short_form).
result_names(rna_transport, inflammatory_cue, cue, short_form).
result_names(rna_transport, mature_mirna, mirna, short_form).
result_names(rna_transport, packaging_threshold, threshold, short_form).
result_names(rna_transport, selected_mirna, mirna, short_form).
result_names(windows, home_premium_license, license, short_form).
result_names(windows, home_premium_license, payment_authorization, related_entity).
result_names(windows, payment_credentials, credentials, short_form).
result_names(windows, payment_record, payment, short_form).
result_names(windows, product_key, key, short_form).
result_names(windows, store_inventory_snapshot, inventory, short_form).
result_names(windows, store_inventory_snapshot, inventory_snapshot, short_form).
result_names(windows, supply_alert, alert, short_form).
result_names(windows, vista_dvd, dvd, short_form).
result_names(windows, vista_dvd, stock, related_entity).

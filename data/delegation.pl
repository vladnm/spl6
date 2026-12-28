% delegation.pl — who an automated decider acts for (Work 7 B1b, adopted 2026-11-12)
%
% B1 found delegation to be a concept three independent vocabularies share (schema.org,
% PROV-O, ODRL) and L3 could not state; B1b (records/work7/b1b/) tested it: an automated
% decision — a decision_gate step whose actor is a system component — needs an
% accountable principal, or no one answers for it. Human decision 2026-11-12: adopted,
% restricted to non-natural processes, with the principals below.
%
%   acts_for(?Domain, ?Delegate, ?Principal, ?Fundamental)
%       in Domain, Delegate performs steps of Fundamental under Principal's authority
%   natural_process(?Domain)
%       a natural process: no actor in it can answer for a decision, so the
%       no_principal requirement does not apply
%
% The principals were chosen by the session author and accepted by the human with the
% decision; each is a party the process already declares, except discovery_process,
% which gained `system_owner`: its self-model says, deliberately, that no human reviews
% an adoption before it happens, so the principal is the person who answers for the
% gate, not a reviewer (engine_maintenance's em4 `reviewer` IS a gate in the loop).

:- module(delegation_declarations, [acts_for/4, natural_process/1]).

acts_for(sales,              payment_gateway,   retail_store, decision_gate).   % sr26 approve item_payment
acts_for(shuffle_test,       payment_gateway,   retail_store, decision_gate).   % sr26
acts_for(windows,            payment_gateway,   retail_store, decision_gate).   % wrn23 authenticate, wrn24 approve
acts_for(fraud_detection,    payment_gateway,   issuer_bank,  decision_gate).   % fd13 authenticate credentials (for the issuer)
acts_for(discovery_process,  revision_gate,     system_owner, decision_gate).   % dp7: answerable, not in the loop (see the file's note)
acts_for(engine_maintenance, registry_hygiene,  reviewer,     decision_gate).   % em5g

natural_process(antibiotic_resistance).
natural_process(rna_transport).
natural_process(aristarchus_heliocentric).

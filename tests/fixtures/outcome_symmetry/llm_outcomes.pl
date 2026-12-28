% llm_outcomes.pl — LLM outcome analyses for Phase XIII, replayed offline.
% outcome_oracle_response(key(Pattern, Object), [outcome(State, Condition, Handling), ...]).
% PROVENANCE: these entries are HAND-AUTHORED stand-ins in the shape a live model
% returns (no live endpoint was configured when they were written, 2026-10-07).
% They are not a model's answers. A live capture goes to a separate file via
% adapter(live, [generator(outcome_symmetry:outcome_llm_generator), record(File)]).
% Data only: loaded with read_term, never consulted. Every entry is boundary-
% validated by outcome_symmetry:ingest_outcome_response/3 before use.
outcome_oracle_response(key(send, email),
    [outcome(stuck_in_outbox, channel_available,      retry),
     outcome(bounced,         recipient_exists,       correct),
     outcome(delayed,         mail_server_responsive, retry),
     outcome(flagged_as_spam, sender_reputation_good, notify)]).
outcome_oracle_response(key(send, expense_payment),
    [outcome(rejected_by_bank,    payee_account_valid, correct),
     outcome(held_for_compliance, payment_compliant,   escalate)]).
% A malformed answer (handling class outside the whitelist): must be rejected.
outcome_oracle_response(key(send, malicious_object),
    [outcome(exfiltrated, attacker_present, delete_the_ontology)]).

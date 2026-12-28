% oracle_responses.pl — expected_free_energy (Phase VIII / Direction B1) test fixture
%
% Bare oracle_response(Key, Chain) terms loaded by llm_adapter:load_oracle_fixture/1
% via read_term (never consulted as code). Key = key(Subject, Method, MissingObject)
% = discovery_request:request_key/2. Mirrors tests/fixtures/epistemic_drive/
% oracle_responses.pl exactly, keyed to whatever domain expected_free_energy:
% efe_top_probe/3 autonomously selects under the probabilistic EFE ranking
% (measured: expense_reimbursement_2 — see test_expected_free_energy.pl).
%
% This is a SEPARATE, dedicated fixture (not appended to the shared DD0-DD8 driver
% fixture, nor to the count-based epistemic_drive fixture) so the B1 suite cannot
% perturb any existing Driver or epistemic_drive test's oracle-entry count.

oracle_response(
    key(expense_reimbursement_2, analogy, expense_reimbursement_2_source_case),
    [ action(drv_expense_reimbursement_2_source_case, generate,
             expense_reimbursement_2_reasoner, expense_reimbursement_2_reasoner,
             expense_reimbursement_2_source_case, expense_reimbursement_2_reasoner,
             'source_case:recalled') ]).

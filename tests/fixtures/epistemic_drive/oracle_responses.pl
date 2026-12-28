% oracle_responses.pl — epistemic_drive (W5-A) test fixture
%
% Bare oracle_response(Key, Chain) terms loaded by llm_adapter:load_oracle_fixture/1
% via read_term (never consulted as code). Key = key(Subject, Method, MissingObject)
% = discovery_request:request_key/2. Mirrors tests/fixtures/driver/oracle_responses.pl's
% moon fixture exactly, keyed to whatever domain epistemic_drive:top_probe/3
% autonomously selects (measured 2026-09-30: engine_source — see test_epistemic_drive.pl).
%
% This is a SEPARATE, dedicated fixture (not appended to the shared DD0-DD8
% driver fixture) so epistemic_drive's test suite cannot perturb any existing
% Discovery Driver test's oracle-entry count.

oracle_response(
    key(engine_source, analogy, engine_source_source_case),
    [ action(drv_engine_source_source_case, generate,
             engine_source_reasoner, engine_source_reasoner,
             engine_source_source_case, engine_source_reasoner,
             'source_case:recalled') ]).

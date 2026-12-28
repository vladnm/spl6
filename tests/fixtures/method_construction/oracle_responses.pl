% oracle_responses.pl — method_construction (P5-A / W5-H) test fixture
%
% Bare method_oracle_response(Key, Skeleton) terms, loaded by
% method_construction:load_method_oracle_fixture/1 via read_term (never
% consulted as code). Key = key(Situation, construct) — situation-scoped
% (NOT subject-scoped), since the whole point of a constructed method is to
% be reusable across different subjects for the same situation.
%
% Seeded case: `diagnose_anomaly` has ZERO registered candidate methods
% (confirmed in tests/test_method_construction.pl via methods_ontology:
% candidate_methods/2) — a genuine gap no existing method or FE-3 composition
% fills. The oracle proposes a skeleton of three REAL, already-registered
% cnl_ontology verbs (no new verb minted): compare (neutral), detect (creation
% — spawns the diagnostic intermediate), confirm (neutral).

method_oracle_response(
    key(diagnose_anomaly, construct),
    [compare, detect, confirm]).

% A deliberately UNSAFE answer (out-of-vocabulary verb) for the boundary test.
method_oracle_response(
    key(unsafe_situation, construct),
    [compare, hack_the_ontology, confirm]).

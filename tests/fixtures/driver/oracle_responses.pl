% oracle_responses.pl — Discovery Driver DD0 oracle fixture (data, not code)
%
% Bare oracle_response(Key, Chain) terms loaded by llm_adapter:load_oracle_fixture/1
% via read_term (never consulted as code). Key = key(Subject, Method, MissingObject)
% = discovery_request:request_key/2.
%
% Seeded case: the analogy method on Subject `moon` is built with its source_case
% producer removed (methods_ontology:incomplete_method_expansion/3). The engine's
% repair synthesises a bridge for moon_source_case; the Driver asks the oracle for
% the real producing step, which exactly reconstructs the missing generate.

oracle_response(
    key(moon, analogy, moon_source_case),
    [ action(drv_moon_source_case, generate, moon_reasoner, moon_reasoner,
             moon_source_case, moon_reasoner, 'source_case:recalled') ]).

% A deliberately UNSAFE answer (out-of-vocabulary verb) for the boundary test:
% the Driver must reject this and escalate rather than adopt it.
oracle_response(
    key(unsafe_subject, analogy, unsafe_subject_source_case),
    [ action(bad1, hack_the_planet, a, a, unsafe_subject_source_case, a, 'x:y') ]).

% A deliberately INEFFECTIVE answer (well-formed but does NOT produce the gap
% object) for the verify-before-adopt test: passes boundary validation, fails the
% sandbox, Driver escalates(unverified_response).
oracle_response(
    key(ineffective_subject, analogy, ineffective_subject_source_case),
    [ action(noop1, generate, r, r, some_other_object, r, 'other:made') ]).

% A VERIFIABLE answer that ALSO proposes a typed ontology delta (DD4 uncertainty):
% the chain genuinely produces the gap object (so the sandbox verifies it), but it
% presumes an ungated verb_pattern change. The driver adopts the verified chain yet
% carries the delta as an UNRESOLVED assumption — escalating on low confidence under
% the default zero budget, or solving at reduced (medium) confidence when tolerated.
% Uses the three-argument oracle_response/3 form (chain + deltas).
oracle_response(
    key(uncertain_subject, analogy, uncertain_subject_source_case),
    [ action(drv_uncertain_source_case, generate,
             uncertain_subject_reasoner, uncertain_subject_reasoner,
             uncertain_subject_source_case, uncertain_subject_reasoner,
             'source_case:recalled') ],
    [ delta(verb_pattern, [conjecture, creation]) ]).

% DD6 ENGINE-DEFICIENCY case (self-correctable): the producer step (generate)
% closes the gap, but a SECOND step uses the verb `conjecture` which is absent
% from SEMPL's vocabulary. Boundary validation rejects the whole answer with
% out_of_vocabulary(conjecture) — yet the answer is otherwise effective. With
% self_correct enabled the Driver verifies (transiently registering the verb) that
% adding `conjecture` unblocks the answer, and queues a human-gated amendment.
oracle_response(
    key(novel_subject, analogy, novel_subject_source_case),
    [ action(drv_novel_source_case, generate,
             novel_subject_reasoner, novel_subject_reasoner,
             novel_subject_source_case, novel_subject_reasoner,
             'source_case:recalled'),
      action(drv_novel_note, conjecture,
             novel_subject_reasoner, novel_subject_reasoner,
             novel_subject_source_case, novel_subject_reasoner,
             'source_case:noted') ]).

% DD6 NEGATIVE case: an out-of-vocabulary verb whose chain does NOT close the gap
% (it produces some_other_object). Even after transiently adding the verb the
% sandbox refutes it, so self-correction FAILS and the run falls back to the
% ordinary unverified_response escalation (no amendment queued).
oracle_response(
    key(stubborn_subject, analogy, stubborn_subject_source_case),
    [ action(drv_stubborn_note, conjecture,
             stubborn_subject_reasoner, stubborn_subject_reasoner,
             some_other_object, stubborn_subject_reasoner,
             'other:noted') ]).

% test_clinical_trials_research_model.pl
%
% Discovery Phase — D5: gated, concurrent clinical-trial workflow that exercises
% the destruction lifecycle fundamental. Verifies the structural gates, that the
% primary (success) path repairs with zero inferred bridges, that destruction is
% actually exercised on the linear path, that producers exist for received
% objects, and that the discovery loop stays non-destructive with the model in
% the corpus.

:- module(test_clinical_trials_research_model,
          [run_clinical_trials_research_model_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module('../process_library/clinical_trials/clinical_trials.pl', []).
:- use_module(sempl(process_model), [repair_process/2, flatten_process_actions/2, lifecycle_stage/2]).
:- use_module(sempl(process_library_registry),
              [available_process/1, process_actions/2, process_structured_actions/2]).
:- use_module(sempl(discovery_proposal),
              [warm_corpus/0, discovery_snapshot/1, verified_discovery_proposals/2]).

run_clinical_trials_research_model_tests :-
    run_tests(clinical_trials_research_model).

primary_path(Flat) :-
    once(process_actions(clinical_trials, Flat)).

:- begin_tests(clinical_trials_research_model).

% The model is discovered by the registry glob.
test(model_is_registered) :-
    assertion(available_process(clinical_trials)).

% Two exclusive-choice gates are expressed structurally.
test(normalized_process_has_two_exclusive_branches) :-
    once(process_structured_actions(clinical_trials, Actions)),
    findall(GateId, member(exclusive_branch(GateId, _), Actions), Gates),
    sort(Gates, Sorted),
    assertion(Sorted == [interim_analysis_gate, irb_approval_gate]),
    once(member(exclusive_branch(irb_approval_gate, IrbArms), Actions)),
    findall(L, member(arm(L, _), IrbArms), IrbLabels),
    assertion(IrbLabels == [approved, rejected]).

% Authored well-ordered: the primary path repairs with no inferred bridges.
test(primary_path_repairs_without_new_bridges) :-
    primary_path(Flat),
    repair_process(Flat, Repaired),
    length(Flat, N),
    length(Repaired, N).

% The destruction lifecycle fundamental is actually exercised on the linear path
% (close-out discard + archive), not only declared in an off-primary arm.
test(destruction_fundamental_exercised_on_primary_path) :-
    primary_path(Flat),
    findall(Verb,
            ( member(action(_, Verb, _, _, _, _, _), Flat),
              lifecycle_stage(Verb, destruction) ),
            DestructionVerbs),
    assertion(DestructionVerbs \== []),
    assertion(memberchk(discard, DestructionVerbs)),
    assertion(memberchk(archive, DestructionVerbs)).

% Concurrency: two independent enrolment-site sub-chains both produce a record.
test(concurrent_enrolment_sites_present) :-
    primary_path(Flat),
    assertion(memberchk(action(_, generate, site_a_coordinator, _, enrollment_record_a, _, _), Flat)),
    assertion(memberchk(action(_, generate, site_b_coordinator, _, enrollment_record_b, _, _), Flat)).

% Every received object on the primary path has an upstream producer
% (generate/transfer) — the property that keeps repair bridge-free.
test(every_received_object_is_produced) :-
    primary_path(Flat),
    forall(( member(action(_, receive, _, _, Obj, _, _), Flat) ),
           assertion(( member(action(_, P, _, _, Obj, _, _), Flat),
                       memberchk(P, [generate, transfer]) ))).

% The discovery loop stays non-destructive with the model in the corpus: the live
% ontology snapshot is byte-identical before and after a verified proposal run.
test(discovery_loop_is_non_destructive_with_model) :-
    warm_corpus,
    discovery_snapshot(Before),
    verified_discovery_proposals(1, _Verified),
    discovery_snapshot(After),
    assertion(Before == After).

:- end_tests(clinical_trials_research_model).

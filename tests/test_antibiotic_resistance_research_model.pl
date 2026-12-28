% test_antibiotic_resistance_research_model.pl
%
% Discovery Phase — D4b: antibiotic resistance as an executable information model.
% Verifies the model repairs cleanly (no inferred bridges — it is authored as a
% well-ordered variation -> verification -> selection -> fixation pipeline), that
% the biology<->SEMPL discovery mapping is well-formed, and that the model
% participates in the live discovery loop (the D2 proposer/sandbox runs over a
% corpus that includes it without error and without mutating the live ontology).

:- module(test_antibiotic_resistance_research_model,
          [run_antibiotic_resistance_research_model_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module('../process_library/antibiotic_resistance/antibiotic_resistance.pl', []).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(process_library_registry), [available_process/1]).
:- use_module(sempl(discovery_proposal),
              [warm_corpus/0, discovery_snapshot/1, verified_discovery_proposals/2]).

run_antibiotic_resistance_research_model_tests :-
    run_tests(antibiotic_resistance_research_model).

:- begin_tests(antibiotic_resistance_research_model).

% The model is discovered by the registry glob.
test(model_is_registered) :-
    assertion(available_process(antibiotic_resistance)).

% Authored as a well-ordered pipeline: repair inserts no bridges.
test(model_repairs_without_new_bridges) :-
    process_library_antibiotic_resistance:normalized_actions(Actions),
    repair_process(Actions, Repaired),
    length(Actions, Count),
    length(Repaired, Count).

% Every modeled object that is generated has a recognised producer; the only
% objects that are sent/received are produced first (the property that keeps
% repair bridge-free) — checked structurally here.
test(every_received_object_is_produced) :-
    process_library_antibiotic_resistance:normalized_actions(Actions),
    forall(( member(action(_, receive, _, _, Obj, _, _), Actions) ),
           assertion(( member(action(_, P, _, _, Obj, _, _), Actions),
                       memberchk(P, [generate, transfer]) ))).

% --- D4b discovery mapping (the comparison artifact) ----------------------

% The biology<->SEMPL mapping is present and well-formed.
test(discovery_analogy_is_well_formed) :-
    findall(B-S,
            process_library_antibiotic_resistance:discovery_analogy(B, S, _Note),
            Pairs),
    assertion(Pairs \== []),
    forall(member(B-S, Pairs), ( assertion(atom(B)), assertion(atom(S)) )),
    % the four load-bearing analogies the case study extracts
    forall(member(Key, [point_mutation, horizontal_gene_transfer,
                        antibiotic_selective_pressure, fixation]),
           assertion(memberchk(Key-_, Pairs))).

% The four "do not copy nature" divergences are recorded.
test(divergences_match_case_study) :-
    findall(A, process_library_antibiotic_resistance:discovery_divergence(A, _), As),
    sort(As, Sorted),
    assertion(Sorted == [category_invention, deliberate_block_transfer,
                         directed_variation, reversible_sandbox]).

% --- participates in the discovery loop, non-destructively -----------------

% With antibiotic_resistance in the corpus, the D2 proposer + sandbox run and
% assert nothing into the live ontology (the zero-live-mutation invariant holds
% for the extended corpus).
test(discovery_loop_is_non_destructive_with_model) :-
    warm_corpus,
    discovery_snapshot(Before),
    verified_discovery_proposals(1, _Verified),
    discovery_snapshot(After),
    assertion(Before == After).

:- end_tests(antibiotic_resistance_research_model).

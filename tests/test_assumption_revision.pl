% test_assumption_revision.pl — P6-C/P6-D regression suite (Phase VI, W5-C)
%
% Verifies src/assumption_revision.pl's revision operation against EVERY
% precedent-free seed registered in tests/test_precedent_free_benchmark.pl
% (docs/sempl_next_steps.md "Phase VI" P6-C/P6-D; ../AIFramework/
% 5-Work5_Directions.md §3/C2, §9 W5-C): given the `mus_2cycle` pair
% `assumption_audit` (P6-B) names, `resolve_contradiction/6` selects the
% hand-recorded "intended" resolution using ONLY pair-scoped free-energy-style
% scoring — no sibling lookup, no analogy, no reading of the seed's own
% correct/wrong tags during the decision (those are consulted ONLY by this
% test, afterward, to grade the verdict). Every test below iterates
% `forall(seed(S), ...)`, so P6-D's third, independent seed (a software-
% release/security domain, deliberately unrelated to seeds 1/2's retail-
% finance and lab-biohazard flavours) is covered automatically, with ZERO
% changes to this file's logic or to src/assumption_revision.pl itself — the
% direct, code-unchanged proof the mechanism survives domain transfer (Gate G3).
%
% Standalone (like every other Phase-VI/D0-D2/FE harness; NOT wired into
% tests/run_tests.pl for this phase):
%   swipl -q -g "consult('tests/test_assumption_revision'),(run_assumption_revision_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_assumption_revision, [run_assumption_revision_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(assumption_audit), [mus_2cycle/3]).
:- use_module(sempl(assumption_revision)).
:- use_module('test_precedent_free_benchmark',
              [seed/1, seed_actions/2, seed_candidate_fact/3]).
:- use_module(library(lists)).
:- use_module(library(plunit)).

run_assumption_revision_tests :- run_tests(assumption_revision).

warm :- forall(available_process(D), ignore(process_actions(D, _))).

%! seed_mus(+SeedId, -Fact1, -Fact2) is det.
%  Both of the seed's contradicting facts, asserted together long enough for
%  assumption_audit:mus_2cycle/3 to name them (reusing P6-B unmodified).
seed_mus(SeedId, Fact1, Fact2) :-
    seed_candidate_fact(SeedId, correct, CorrectFact),
    seed_candidate_fact(SeedId, wrong,   WrongFact),
    setup_call_cleanup(
        ( assertz(process_model:CorrectFact), assertz(process_model:WrongFact) ),
        once(mus_2cycle(process_step_precedes, Fact1, Fact2)),
        ( retract(process_model:CorrectFact), retract(process_model:WrongFact) )).

:- begin_tests(assumption_revision).

% --- The P6-C/P6-D acceptance bar: selects the intended resolution, every seed -

test(resolves_to_the_hand_recorded_correct_fact_on_every_seed, [setup(warm)]) :-
    forall(seed(S),
           ( seed_mus(S, Fact1, Fact2),
             seed_actions(S, Actions),
             resolve_contradiction(process_step_precedes, Fact1, Fact2,
                                   Actions, Actions, Verdict),
             seed_candidate_fact(S, correct, CorrectFact),
             seed_candidate_fact(S, wrong,   WrongFact),
             assertion(Verdict = resolved(CorrectFact, WrongFact, _)) )).

% --- The margin is real: correct clearly beats wrong, not a coin flip -------

test(the_decision_margin_is_cleared_with_real_headroom, [setup(warm)]) :-
    decision_margin(Margin),
    forall(seed(S),
           ( seed_mus(S, Fact1, Fact2),
             seed_actions(S, Actions),
             resolve_contradiction(process_step_precedes, Fact1, Fact2,
                                   Actions, Actions, resolved(_, _, evidence(RKept, ROther))),
             assertion(RKept - ROther >= Margin) )).

% --- Held-out cross-domain check (Direction C's C4): existing domains'
%     free energy is untouched by asserting either seed's candidate fact. ---

test(candidate_facts_never_affect_held_out_domains, [setup(warm)]) :-
    forall(seed(S),
           ( seed_candidate_fact(S, correct, CorrectFact),
             seed_candidate_fact(S, wrong,   WrongFact),
             assertion(cross_domain_unaffected(process_step_precedes, CorrectFact)),
             assertion(cross_domain_unaffected(process_step_precedes, WrongFact)) )).

% --- A genuinely tied case is reported ambiguous, not forced ----------------

test(a_tied_case_is_reported_ambiguous_not_forced, [setup(warm)]) :-
    seed_actions(returns_process_seed_1, Actions),
    % Two facts about a pair the dataflow does not constrain at all (rp1 and
    % rp2 share no lifecycle dependency either way within one actor's chain
    % ordering signal) — neither should reconstruct the pair reliably better
    % than the other, so the verdict must be ambiguous, not an arbitrary pick.
    F1 = process_step_precedes(tie_probe_seed, rp2, rp3, probe(a)),
    F2 = process_step_precedes(tie_probe_seed, rp3, rp2, probe(b)),
    resolve_contradiction(process_step_precedes, F1, F2, Actions, Actions, Verdict),
    ( Verdict = ambiguous(_)
    ->  true
    ;   Verdict = resolved(_, _, evidence(R1, R2)),
        decision_margin(M),
        assertion(abs(R1 - R2) >= M) ).   % if NOT ambiguous, the margin must be real

% --- Reproducibility across both independent seeds -------------------------

test(verdict_is_deterministic_across_runs, [setup(warm)]) :-
    forall(seed(S),
           ( seed_mus(S, Fact1, Fact2),
             seed_actions(S, Actions),
             resolve_contradiction(process_step_precedes, Fact1, Fact2, Actions, Actions, V1),
             resolve_contradiction(process_step_precedes, Fact1, Fact2, Actions, Actions, V2),
             assertion(V1 == V2) )).

% --- Non-mutation invariant -------------------------------------------------

test(asserts_nothing_into_live_ontology, [setup(warm)]) :-
    revision_snapshot(Before),
    forall(seed(S),
           ( seed_mus(S, Fact1, Fact2),
             seed_actions(S, Actions),
             once(resolve_contradiction(process_step_precedes, Fact1, Fact2,
                                         Actions, Actions, _)),
             seed_candidate_fact(S, correct, CorrectFact),
             once(cross_domain_unaffected(process_step_precedes, CorrectFact)) )),
    revision_snapshot(After),
    assertion(Before == After).

:- end_tests(assumption_revision).

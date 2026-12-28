% test_precedent_free_benchmark.pl
%
% Research Testing Objectives Compliance — Phase VI, P6-A: the precedent-free
% benchmark family (docs/sempl_next_steps.md "Phase VI"; docs/research_testing_
% objectives.md Gate G1; ../AIFramework/5-Work5_Directions.md §3/C5, §16).
%
% WHAT THIS IS NOT. Every prior discovery result (D0-D10's ablate-and-recover
% benchmark, the Aristarchus rederivation, the Driver's oracle-gap-filling, V2a's
% cross-process control-gap analogy) is RECOVERY of a fact the corpus already
% implies, or resolution by ANALOGY to a sibling process that already carries the
% answer. Gate G1 asks for something this repo has never built: a case with
% MULTIPLE plausible resolutions and NO sibling anywhere in the corpus that
% already demonstrates the correct one, so a genuine MUS-extraction-plus-
% free-energy mechanism (W5-B/W5-C, not yet built — see P6-B/P6-C) would have to
% do real discriminating work, not pattern-match a neighbour.
%
% THE CONSTRUCTION. Each seed is a small, independently-plausible process with
% ONE evolving object (so a single dataflow chain: creation -> use -> use -> ...)
% plus TWO hand-authored `process_step_precedes/4` facts that individually read
% as reasonable business rules but are JOINTLY a direct 2-cycle (a genuine,
% hand-built unsatisfiable core, not a single ablated fact):
%   - the CORRECT fact matches the object's real dataflow (creation before use);
%   - the WRONG fact is a plausible-sounding but dataflow-contradicting policy,
%     borrowed from a DIFFERENT, unstated context where it might hold.
% Neither fact is ever asserted into the live ontology; both are held as plain
% data and asserted only TRANSIENTLY, inside a test, via setup_call_cleanup.
%
% GROUND TRUTH IS INDEPENDENTLY VERIFIABLE, NOT ASSERTED BY FIAT. The two
% contested steps share ONE traceable object identity, so `repair_process/2`'s
% OWN topological ordering — driven purely by creation-before-use dataflow, with
% NO `process_step_precedes` fact asserted at all — recovers the correct relative
% order deterministically, across many random shuffles of the seed's action list
% (seed_N_ground_truth_is_recoverable_under_shuffle below). That recovered order
% is the ground truth this benchmark records; it is not something this file
% merely asserts — it is measured from the engine's existing, unmodified
% dataflow-repair mechanism, independent of the two contradicting facts.
%
% CONTRADICTION DETECTION REUSES EXISTING CODE, ZERO NEW ENGINE MODULE.
% `discovery_proposal:ordering_contradiction/3` (built for Direction C's D2
% sandbox, unrelated to this phase) already detects a `process_step_precedes`
% 2-cycle against `process_model:effective_step_precedes/3`. This file calls it,
% module-qualified (it is not exported, following the existing qualified-call
% convention used throughout this codebase, e.g. process_model:build_workflow_
% gate_edges/2), to prove each seed's two facts are a genuine, engine-detectable
% contradiction — confirming the seed exercises a REAL mechanism, not a strawman.
%
% PRECEDENT-FREE AUDIT (Gate G1's "verified absent by audit, not assumption").
% no_sibling_precedent_exists_anywhere_in_corpus below re-runs, as a locked
% regression, the corpus-wide check performed manually before authoring this
% file: zero domains in the LIVE process_library corpus contain a
% `process_step_precedes` or `object_sequence` 2-cycle anywhere. That absence is
% what makes each seed's contradiction genuinely new — nothing elsewhere in the
% corpus already resolves this shape of conflict by analogy.
%
% P6-A SCOPE: fixture-only. No `src/assumption_audit.pl` (W5-B) or revision
% operation (W5-C) exists yet — those are P6-B/P6-C. This file only authors the
% seeds, proves they are genuine (contradictory + precedent-free + multiply
% resolvable + ground-truth-bearing), and locks that as a regression.
%
% Standalone (like the D0/D1/D2/free-energy/boundary harnesses; NOT wired into
% tests/run_tests.pl for this phase):
%   swipl -q -g "consult('tests/test_precedent_free_benchmark'),(run_precedent_free_benchmark_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_precedent_free_benchmark, [
    seed/1,
    seed_actions/2,
    seed_contested_pair/4,
    seed_candidate_fact/3,
    seed_domain/2,
    run_precedent_free_benchmark_tests/0
]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).
:- use_module(sempl(discovery_proposal), []).
:- use_module(library(lists)).
:- use_module(library(random), [random_permutation/2]).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(library(plunit)).

:- discontiguous seed_actions/2, seed_candidate_fact/3.

% ============================================================================
% 1. SEEDS — action/7 lists, one evolving contested object per seed.
% ============================================================================

seed(returns_process_seed_1).
seed(lab_sample_process_seed_1).
seed(release_process_seed_1).

seed_domain(returns_process_seed_1,   returns_process_seed_1).
seed_domain(lab_sample_process_seed_1, lab_sample_process_seed_1).

%! seed_contested_pair(+SeedId, -Domain, -StepEarlier, -StepLater) is det.
%  StepEarlier is the step that CREATES the contested object; StepLater is a
%  later step that USES it (a non-creation-lifecycle pattern, so it structurally
%  requires the object to already exist). The two candidate facts (below) name
%  this exact pair in opposite directions.
seed_contested_pair(returns_process_seed_1, returns_process_seed_1, rp4, rp7).
seed_contested_pair(lab_sample_process_seed_1, lab_sample_process_seed_1, ls5, ls7).
seed_contested_pair(release_process_seed_1, release_process_seed_1, s4, s7).

% --- Seed 1: a retail return, contested by "QC-gate" vs "expedited-refund" -----
% rp4 (`detect` — creation lifecycle) originates inspection_finding; rp5/rp6/rp7/
% rp8 (`send`/`receive` — movement, no creation lifecycle, require prior
% existence) carry and use the SAME object. rp7 is "issue_refund" (a refund
% confirmation sent to the customer).
seed_actions(returns_process_seed_1, [
    action(rp1, generate, customer,           customer,        returned_item,
           at(customer, customer_home), 'returned_item:generated'),
    action(rp2, send,     customer,           customer,        returned_item,
           warehouse_clerk, 'returned_item:sent'),
    action(rp3, receive,  warehouse_clerk,    warehouse_clerk, returned_item,
           at(customer, dock), 'returned_item:received'),
    action(rp4, detect,   returns_specialist, inspection_kit,  inspection_finding,
           at(returned_item, inspection_bay), 'inspection_finding:detected'),
    action(rp5, send,     returns_specialist, returns_specialist, inspection_finding,
           finance_clerk, 'inspection_finding:sent'),
    action(rp6, receive,  finance_clerk,      finance_clerk,   inspection_finding,
           at(returns_specialist, transit), 'inspection_finding:received'),
    action(rp7, send,     finance_clerk,      finance_clerk,   inspection_finding,
           customer, 'inspection_finding:refund_released'),
    action(rp8, receive,  customer,           customer,        inspection_finding,
           at(finance_clerk, transit), 'inspection_finding:received')
]).

% CORRECT: the warehouse/QC team's rule — matches the object's real dataflow
% (inspection must exist before a refund referencing it can be released).
seed_candidate_fact(returns_process_seed_1, correct,
    process_step_precedes(returns_process_seed_1, rp4, rp7,
        quality_gate('inspection must clear before a refund citing it is released'))).
% WRONG: an independently plausible "expedited goodwill refund" policy — real in
% SOME other, unstated context (e.g. a no-inspection-required goodwill-refund
% program), but dataflow-contradicting for THIS seeded process, where the refund
% confirmation object literally IS the inspection finding being forwarded.
seed_candidate_fact(returns_process_seed_1, wrong,
    process_step_precedes(returns_process_seed_1, rp7, rp4,
        policy('expedited goodwill refunds are released before the audit trail is created'))).

% --- Seed 2: a lab sample, contested by "forward-then-archive" vs "archive-first" -
% ls4 (`generate` — creation) originates decontamination_certificate; ls5/ls6/ls7
% (`send`/`receive`/`archive`) carry and finally archive the SAME object. The
% contested pair is ls5 vs ls7 (NOT ls4 vs ls7): empirically, ls4-vs-ls7 turned
% out to be a BAD contested pair — the engine's own built-in "creation precedes
% destruction" lifecycle rule (a fixed, high-weight edge independent of any
% declared fact) fully determines that order regardless of which
% `process_step_precedes` fact is asserted (measured: 39/40 either way, zero
% discriminating power). ls5-vs-ls7 (`send` — movement, no such built-in rule —
% vs `archive`) is NOT pre-determined the same way and DOES discriminate
% (measured below). This is itself an honest P6-C finding, not hidden: some
% same-object step pairs are so strongly fixed by the engine's own dataflow
% priors that no declared fact can move them either way — a genuine
% "unexercised" / already-settled case, not a usable contradiction seed.
seed_actions(lab_sample_process_seed_1, [
    action(ls1, generate, field_collector,  field_collector,  raw_sample,
           at(field_collector, collection_site), 'raw_sample:generated'),
    action(ls2, send,     field_collector,  field_collector,  raw_sample,
           lab_technician, 'raw_sample:sent'),
    action(ls3, receive,  lab_technician,   lab_technician,   raw_sample,
           at(field_collector, transit), 'raw_sample:received'),
    action(ls4, generate, decon_specialist, autoclave,        decontamination_certificate,
           at(raw_sample, decon_bay), 'decontamination_certificate:generated'),
    action(ls5, send,     decon_specialist, decon_specialist, decontamination_certificate,
           records_clerk, 'decontamination_certificate:sent'),
    action(ls6, receive,  records_clerk,    records_clerk,    decontamination_certificate,
           at(decon_specialist, transit), 'decontamination_certificate:received'),
    action(ls7, archive,  records_clerk,    archive_system,   decontamination_certificate,
           at(archive_vault, archive_vault), 'decontamination_certificate:archived')
]).

% CORRECT: the records team's rule — matches the real dataflow (the certificate
% must be forwarded to records before the sample can be archived under it).
seed_candidate_fact(lab_sample_process_seed_1, correct,
    process_step_precedes(lab_sample_process_seed_1, ls5, ls7,
        safety_policy('the decontamination certificate must be forwarded to records before the sample is archived'))).
% WRONG: an independently plausible "archive-first" custody policy — real in
% SOME other, unstated context (e.g. a model where the physical sample is
% archived immediately and paperwork is reconciled afterward), but dataflow-
% contradicting here, where the archive step is downstream of the forwarded
% certificate.
seed_candidate_fact(lab_sample_process_seed_1, wrong,
    process_step_precedes(lab_sample_process_seed_1, ls7, ls5,
        custody_policy('the sample is archived immediately and the certificate paperwork is forwarded to records afterward'))).

% --- Seed 3 (P6-D, independent domain replication): a software release,
% contested by "scan-gate" vs "emergency-hotfix" --------------------------
% A domain deliberately unrelated to seeds 1/2 (retail-finance, lab-biohazard):
% software release/security engineering. s4 (`detect` — creation) originates
% scan_report; s5/s6/s7/s8 (`send`/`receive` — movement) carry and use the SAME
% object, mirroring seed 1's proven structural shape exactly (skip s5/s6, same
% as seed 1 skips rp5/rp6) rather than risk a fresh, unverified structure —
% empirically re-verified below to discriminate before being trusted (the
% lesson of the seed-2 correction, not merely stated but applied again here).
seed_actions(release_process_seed_1, [
    action(s1, generate, developer,         developer,        code_artifact,
           at(developer, dev_workstation), 'code_artifact:generated'),
    action(s2, send,     developer,         developer,        code_artifact,
           ci_system, 'code_artifact:sent'),
    action(s3, receive,  ci_system,         ci_system,        code_artifact,
           at(developer, transit), 'code_artifact:received'),
    action(s4, detect,   security_scanner,  static_analyzer,  scan_report,
           at(code_artifact, scan_stage), 'scan_report:detected'),
    action(s5, send,     security_scanner,  security_scanner, scan_report,
           release_manager, 'scan_report:sent'),
    action(s6, receive,  release_manager,   release_manager,  scan_report,
           at(security_scanner, transit), 'scan_report:received'),
    action(s7, send,     release_manager,   release_manager,  scan_report,
           production_system, 'scan_report:deployment_confirmed'),
    action(s8, receive,  production_system, production_system, scan_report,
           at(release_manager, transit), 'scan_report:received')
]).

% CORRECT: the security team's rule — matches the real dataflow (the scan must
% complete before the release confirmation, which cites its result, is sent).
seed_candidate_fact(release_process_seed_1, correct,
    process_step_precedes(release_process_seed_1, s4, s7,
        security_policy('a security scan must complete before the release is confirmed to production'))).
% WRONG: an independently plausible "emergency hotfix" policy — real in SOME
% other, unstated context (e.g. a documented break-glass procedure for a live
% incident), but dataflow-contradicting for THIS seeded process, where the
% deployment confirmation object literally IS the scan report being forwarded.
seed_candidate_fact(release_process_seed_1, wrong,
    process_step_precedes(release_process_seed_1, s7, s4,
        policy('emergency hotfixes are deployed immediately and scanned retroactively'))).

%! seed_ground_truth_method(+SeedId, -Method) is det.
%  HOW the correct resolution is independently verified — NOT by fiat, and NOT
%  consulted by seed_candidate_fact/3's "correct" tag at verification time (the
%  shuffle test below never reads seed_candidate_fact/3 at all). Documented here
%  so a future W5-B/W5-C module is never tempted to import this file's "correct"
%  label as a shortcut — the whole point is that it must re-derive it.
seed_ground_truth_method(_, dataflow_topological_recovery_under_random_shuffle).

%! seed_ground_truth_floor(-Floor) is det.
%  Measured recovery rate across 40 seeded shuffles: 39/40 = 0.975 for
%  `returns_process_seed_1` (rp4 vs rp7), 35/40 = 0.875 for
%  `lab_sample_process_seed_1` (ls5 vs ls7), and 39/40 = 0.975 for
%  `release_process_seed_1` (s4 vs s7, P6-D) — all well above chance, none a
%  rounded-up claim of perfect recovery. The gap from 1.0 reflects the
%  already-documented F1 "gap-invisible disorder" limitation (src/boundary.pl's
%  `gap_invisible_disorder` reason, first found in the engine_execution/
%  engine_source self-models): a shuffle that happens to surface ZERO detected
%  gaps skips `needs_presort` entirely and passes through nearly unsorted. The
%  floor below is set with headroom under the LOWEST of the measured rates —
%  the same discipline the D0/D10 harnesses use (report the real number, set
%  the bar below it, do not hide the known limit).
seed_ground_truth_floor(0.80).

% ============================================================================
% 2. HELPERS
% ============================================================================

seed_shuffle_seed(20260930).

%! snapshot(-Counts) is det. Live-ontology non-mutation invariant.
snapshot(counts(OS, SP)) :-
    aggregate_all(count, process_model:object_sequence(_, _, _, _), OS),
    aggregate_all(count, step_pp(_, _, _), SP).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T).
step_pp(D, F, T) :- process_model:process_step_precedes(D, F, T, _).

%! index_of(+Id, +Actions, -Index) is semidet.
index_of(Id, Actions, Index) :-
    nth0(Index, Actions, action(Id, _, _, _, _, _, _)).

% ============================================================================
% 3. PLUNIT
% ============================================================================

run_precedent_free_benchmark_tests :- run_tests(precedent_free_benchmark).

:- begin_tests(precedent_free_benchmark).

% --- Well-formedness --------------------------------------------------------

test(every_seed_has_a_well_formed_action_list) :-
    forall(seed(S),
           ( seed_actions(S, Actions),
             is_list(Actions),
             length(Actions, N), N >= 5,
             forall(member(A, Actions), A = action(_, _, _, _, _, _, _)) )).

test(every_seed_has_exactly_two_contradicting_candidate_facts) :-
    forall(seed(S),
           ( findall(Tag-Term, seed_candidate_fact(S, Tag, Term), Facts),
             sort(0, @=<, Facts, Sorted),
             length(Sorted, 2),
             memberchk(correct-process_step_precedes(_, A, B, _), Facts),
             memberchk(wrong-process_step_precedes(_, B, A, _), Facts) )).

% --- The seed's natural order is a clean, bridge-free fixpoint --------------

test(every_seed_natural_order_repairs_bridge_free) :-
    forall(seed(S),
           ( seed_actions(S, Actions),
             repair_process(Actions, Repaired),
             length(Actions, N0), length(Repaired, N1),
             assertion(N1 =:= N0) )).

% --- Ground truth is independently recoverable from pure dataflow, with NO
%     process_step_precedes fact asserted at all — across many random shuffles.

test(ground_truth_is_recoverable_under_shuffle_returns_process) :-
    check_ground_truth_under_shuffle(returns_process_seed_1).

test(ground_truth_is_recoverable_under_shuffle_lab_sample_process) :-
    check_ground_truth_under_shuffle(lab_sample_process_seed_1).

test(ground_truth_is_recoverable_under_shuffle_release_process) :-
    check_ground_truth_under_shuffle(release_process_seed_1).

%! check_ground_truth_under_shuffle(+SeedId) is semidet.
%  Across 40 seeded shuffles, the contested pair's dataflow-correct relative
%  order is recovered by repair_process/2 ALONE — no process_step_precedes fact
%  asserted at all — at a rate at or above seed_ground_truth_floor/1.
check_ground_truth_under_shuffle(SeedId) :-
    seed_actions(SeedId, Actions),
    seed_contested_pair(SeedId, _Domain, Earlier, Later),
    seed_shuffle_seed(Base),
    aggregate_all(count,
        ( between(1, 40, N),
          Seed is Base + N,
          set_random(seed(Seed)),
          random_permutation(Actions, Shuffled),
          repair_process(Shuffled, Repaired),
          index_of(Earlier, Repaired, IxE),
          index_of(Later, Repaired, IxL),
          IxE < IxL ),
        Ok),
    Rate is Ok / 40,
    seed_ground_truth_floor(Floor),
    assertion(Rate >= Floor).

% --- The two candidate facts are a genuine, engine-detectable contradiction -
% Reuses discovery_proposal:ordering_contradiction/3 UNMODIFIED (built for the
% D2 sandbox, unrelated to this phase) — proving each seed exercises a REAL
% existing detector, not a strawman. Transient: asserted then retracted.

test(both_candidate_facts_form_a_detected_contradiction) :-
    forall(seed(S),
           ( seed_candidate_fact(S, correct, CorrectFact),
             seed_candidate_fact(S, wrong,   WrongFact),
             bare_term(WrongFact, BareWrong),
             bare_term(CorrectFact, BareCorrect),
             setup_call_cleanup(
                 assertz(process_model:CorrectFact),
                 once(discovery_proposal:ordering_contradiction(
                     process_step_precedes, BareWrong, Reverse)),
                 retract(process_model:CorrectFact)),
             assertion(Reverse == BareCorrect) )).

%! bare_term(+WithJustification, -Bare) is det.
%  ordering_contradiction/3's clause head pattern-matches the 3-arity
%  `process_step_precedes(Domain, From, To)` shape; the seed's candidate facts
%  are stored/asserted in the corpus's 4-arity form (with a justification, the
%  convention every process_library domain uses). Strip it for this check only.
bare_term(process_step_precedes(D, F, T, _), process_step_precedes(D, F, T)).

% --- Gate G1's "verified absent by audit, not assumption": no domain anywhere
%     in the live corpus already contains this shape of contradiction.

test(no_sibling_precedent_exists_anywhere_in_corpus) :-
    forall(available_process(D), ignore(process_actions(D, _))),   % warm corpus
    findall(A-B,
            ( process_model:effective_object_sequence(A, before, B),
              process_model:effective_object_sequence(B, before, A) ),
            ObjCycles),
    assertion(ObjCycles == []),
    findall(D-A-B,
            ( process_model:effective_step_precedes(D, A, B),
              process_model:effective_step_precedes(D, B, A) ),
            StepCycles),
    assertion(StepCycles == []).

% --- Non-mutation invariant -------------------------------------------------

test(asserts_nothing_into_live_ontology) :-
    forall(available_process(D), ignore(process_actions(D, _))),
    snapshot(Before),
    forall(seed(S), once(check_ground_truth_under_shuffle_once(S))),
    forall(seed(S), once(check_contradiction_detection_once(S))),
    snapshot(After),
    assertion(Before == After).

check_ground_truth_under_shuffle_once(SeedId) :-
    seed_actions(SeedId, Actions),
    seed_contested_pair(SeedId, _, Earlier, Later),
    repair_process(Actions, Repaired),
    index_of(Earlier, Repaired, IxE),
    index_of(Later, Repaired, IxL),
    IxE < IxL.

check_contradiction_detection_once(SeedId) :-
    seed_candidate_fact(SeedId, correct, CorrectFact),
    seed_candidate_fact(SeedId, wrong,   WrongFact),
    bare_term(WrongFact, BareWrong),
    setup_call_cleanup(
        assertz(process_model:CorrectFact),
        once(discovery_proposal:ordering_contradiction(process_step_precedes, BareWrong, _)),
        retract(process_model:CorrectFact)).

:- end_tests(precedent_free_benchmark).

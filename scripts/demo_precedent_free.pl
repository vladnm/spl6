% demo_precedent_free.pl
%
% Publication demo (Phase VI, Verification item 5): the Gate-G1 evidence figure
% — "genuine discovery with no direct precedent" — as a deterministic,
% copy-pasteable transcript. Every claim carries an explicit machine-checked
% verdict; exit code 0 iff all claims hold (so it doubles as a regression
% check). Asserts nothing into the live ontology: every seeded fact is held only
% transiently inside setup_call_cleanup/3.
%
%   CLAIM 1  Precedent-free  — the live corpus contains ZERO declared ordering
%                              2-cycles, so no sibling/precedent can resolve a seed.
%   CLAIM 2  MUS named       — with a seed's two contradicting facts asserted,
%                              assumption_audit:mus_2cycle/3 (P6-B) names exactly
%                              that pair and nothing else, on every seed.
%   CLAIM 3  Resolution      — assumption_revision:resolve_contradiction/6 (P6-C)
%                              keeps the hand-recorded correct fact on every seed
%                              (three unrelated domains, Gate G3), using only
%                              pair-scoped free-energy-style scoring. The
%                              correct/wrong labels are read ONLY afterward, to
%                              grade the verdict.
%   CLAIM 4  Held-out        — asserting either candidate leaves the held-out
%                              domains' free energy unchanged (Direction C, C4).
%   CLAIM 5  Non-mutation    — live ontology counts identical before/after; the
%                              corpus is 2-cycle-free again afterward.
%
% Run:  swipl scripts/demo_precedent_free.pl

:- use_module('../src/sempl_paths').
:- initialization(main, main).

% Each SEMPL load is wrapped in with_output_to/2 to swallow load-time banners,
% keeping the transcript byte-stable.
:- with_output_to(string(_),
       use_module(sempl(process_library_registry),
                  [available_process/1, process_actions/2])).
:- with_output_to(string(_),
       use_module(sempl(assumption_audit), [mus_2cycle/3, mus_candidates/1])).
:- with_output_to(string(_),
       use_module(sempl(assumption_revision))).
:- with_output_to(string(_),
       use_module('../tests/test_precedent_free_benchmark',
                  [seed/1, seed_actions/2, seed_candidate_fact/3,
                   seed_contested_pair/4])).

main :-
    with_output_to(string(_), warm),
    banner,
    revision_snapshot(Before),
    claim1_precedent_free(V1),
    findall(S, seed(S), Seeds),
    maplist(run_seed, Seeds, SeedVerdicts),
    collect(SeedVerdicts, V2, V3, V4),
    claim5_non_mutation(Before, V5),
    summary([V1, V2, V3, V4, V5]).

warm :- forall(available_process(D), ignore(process_actions(D, _))).

% ---------------------------------------------------------------------------
% CLAIM 1 — the corpus has no precedent
% ---------------------------------------------------------------------------
claim1_precedent_free(Verdict) :-
    section('CLAIM 1', 'Precedent-free: zero ordering 2-cycles in the live corpus'),
    mus_candidates(Cs),
    length(Cs, N),
    format('  declared 2-cycles in corpus : ~w~n', [N]),
    ( N =:= 0 -> Verdict = pass ; Verdict = fail ),
    verdict(Verdict).

% ---------------------------------------------------------------------------
% CLAIMS 2-4 — one block per seed
% ---------------------------------------------------------------------------
run_seed(Seed, v(VMus, VRes, VHeld)) :-
    format(atom(Tag), 'SEED ~w', [Seed]),
    section(Tag, 'MUS -> free-energy resolution -> held-out check'),
    seed_contested_pair(Seed, Domain, A, B),
    format('  domain / contested pair     : ~w / ~w vs ~w~n', [Domain, A, B]),
    seed_candidate_fact(Seed, correct, CorrectFact),
    seed_candidate_fact(Seed, wrong,   WrongFact),
    % CLAIM 2: name the MUS with both facts asserted (label-blind)
    setup_call_cleanup(
        ( assertz(process_model:CorrectFact), assertz(process_model:WrongFact) ),
        findall(F1-F2, mus_2cycle(process_step_precedes, F1, F2), Muses),
        ( retract(process_model:CorrectFact), retract(process_model:WrongFact) )),
    (   Muses = [Fact1-Fact2]
    ->  format('  MUS (size 2) named          :~n    ~q~n    ~q~n', [Fact1, Fact2]),
        msort([Fact1, Fact2], Got), msort([CorrectFact, WrongFact], Want),
        ( Got == Want -> VMus = pass ; VMus = fail )
    ;   length(Muses, NM),
        format('  MUS candidates found        : ~w (expected exactly 1)~n', [NM]),
        VMus = fail, Fact1 = CorrectFact, Fact2 = WrongFact
    ),
    % CLAIM 3: decide from scoring alone, then grade against the labels
    seed_actions(Seed, Actions),
    resolve_contradiction(process_step_precedes, Fact1, Fact2,
                          Actions, Actions, Verdict),
    report_verdict(Verdict),
    (   Verdict = resolved(Kept, _, _), Kept == CorrectFact
    ->  VRes = pass,
        writeln('  graded vs hand-recorded     : KEPT the correct fact')
    ;   VRes = fail,
        writeln('  graded vs hand-recorded     : did NOT keep the correct fact')
    ),
    % CLAIM 4: held-out cross-domain non-regression for both candidates
    held_out_domains(Held),
    (   cross_domain_unaffected(process_step_precedes, CorrectFact),
        cross_domain_unaffected(process_step_precedes, WrongFact)
    ->  VHeld = pass, Word = unchanged
    ;   VHeld = fail, Word = 'CHANGED'
    ),
    format('  held-out F ~w : ~w~n', [Held, Word]),
    seed_verdict(VMus, VRes, VHeld).

report_verdict(resolved(Kept, Retracted, evidence(RK, RO))) :- !,
    decision_margin(M),
    Margin is RK - RO,
    format('  pair-accuracy kept/other    : ~3f / ~3f (margin ~3f, required ~2f)~n',
           [RK, RO, Margin, M]),
    format('  kept      : ~q~n', [Kept]),
    format('  retracted : ~q~n', [Retracted]).
report_verdict(ambiguous(evidence(R1, R2))) :-
    format('  AMBIGUOUS : rates ~3f / ~3f within decision margin~n', [R1, R2]).

seed_verdict(VMus, VRes, VHeld) :-
    ( memberchk(fail, [VMus, VRes, VHeld]) -> V = fail ; V = pass ),
    format('  MUS ~w | resolution ~w | held-out ~w~n', [VMus, VRes, VHeld]),
    verdict(V).

collect(SeedVerdicts, V2, V3, V4) :-
    findall(X, member(v(X, _, _), SeedVerdicts), Ms), all_pass(Ms, V2),
    findall(X, member(v(_, X, _), SeedVerdicts), Rs), all_pass(Rs, V3),
    findall(X, member(v(_, _, X), SeedVerdicts), Hs), all_pass(Hs, V4),
    length(SeedVerdicts, N),
    section('CLAIMS 2-4', 'Aggregated over every precedent-free seed'),
    format('  seeds (independent domains) : ~w~n', [N]),
    format('  CLAIM 2  MUS named exactly  : ~w~n', [V2]),
    format('  CLAIM 3  correct kept       : ~w~n', [V3]),
    format('  CLAIM 4  held-out unchanged : ~w~n', [V4]),
    nl.

all_pass(Vs, pass) :- Vs \== [], \+ memberchk(fail, Vs), !.
all_pass(_, fail).

% ---------------------------------------------------------------------------
% CLAIM 5 — nothing was written into the live ontology
% ---------------------------------------------------------------------------
claim5_non_mutation(Before, Verdict) :-
    section('CLAIM 5', 'Non-mutation: live ontology identical before/after'),
    revision_snapshot(After),
    mus_candidates(Cs),
    length(Cs, N),
    format('  snapshot before : ~w~n', [Before]),
    format('  snapshot after  : ~w~n', [After]),
    format('  2-cycles after  : ~w~n', [N]),
    ( Before == After, N =:= 0 -> Verdict = pass ; Verdict = fail ),
    verdict(Verdict).

% ---------------------------------------------------------------------------
% Presentation helpers
% ---------------------------------------------------------------------------
banner :-
    nl, rule('=', 74),
    writeln('SEMPL PRECEDENT-FREE DISCOVERY DEMO  --  Gate G1 evidence (Phase VI)'),
    writeln('Offline, seeded, deterministic; asserts nothing into the live ontology.'),
    rule('=', 74).

section(Tag, Title) :-
    nl, format('~w  --  ~w~n', [Tag, Title]),
    rule('-', 74).

verdict(pass) :- writeln('  VERDICT: PASS'), nl.
verdict(fail) :- writeln('  VERDICT: FAIL'), nl.

summary(Verdicts) :-
    rule('=', 74),
    (   memberchk(fail, Verdicts)
    ->  writeln('DEMO RESULT: FAIL (a claim did not hold)'),
        rule('=', 74),
        halt(1)
    ;   writeln('DEMO RESULT: PASS -- all Gate-G1 claims hold'),
        rule('=', 74),
        halt(0)
    ).

rule(Char, N) :-
    length(Chars, N),
    maplist(=(Char), Chars),
    atomic_list_concat(Chars, Line),
    writeln(Line).

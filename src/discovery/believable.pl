% believable.pl — the believable accounting suite (Phase XIV / P14-C, P14-D)
%
% docs/sempl_next_steps.md "Phase XIV", the pre-registered protocol of 2026-10-13.
% The accounting processes model the happy path only. This module proposes, for
% each of them, the failure branches a real process must have:
%
%   CONFIRM  (Finding 11)  a run-A outcome counts only if run B or C names it too
%            (same name or a lexical match) — single-run labels are unstable;
%   RANK     (P14-D)       score = sensitivity (2/1) x severity (3/2/1) x confirmation
%            level (1..3); material = confirmed and (sensitive object or severity 3);
%   ABSORB   (P14-C)       material outcomes in rank order, shared handlers, every
%            extension verified bridge-free on both paths, until material coverage
%            >= 0.80 or Q >= 1.5 x Q0 — whichever comes first, reported.
%
% Provenance `anticipated`: these are ranked PROPOSALS for human review, never
% adopted (the free-energy rule needs observations, and there are none). The
% extended processes are written to records/believable/, never to
% process_library/; nothing is asserted into the live ontology.
%
% Exported predicates:
%   load_believable_evidence/0           load run A + v2 links/kinds into the stores
%   sensitive_objects/1                  -Objects
%   confirmed_outcomes/2                 +Key, -Confirmed    c(Outcome, Level, Handling)
%   domain_candidates/3                  +Domain, +Structured, -Candidates (ranked)
%   extend_domain/3                      +Domain, +Options, -Result
%   believable_suite/2                   +Options, -Results
%   write_believable/2                   +Results, +Dir

:- module(believable, [
    load_believable_evidence/0,
    sensitive_objects/1,
    confirmed_outcomes/2,
    domain_candidates/3,
    extend_domain/3,
    extend_structure/3,
    believable_suite/2,
    write_believable/2
]).
:- use_module('../sempl_paths').

:- use_module(sempl(outcome_symmetry), [clear_outcome_oracle/0, load_outcome_oracle_fixture/1,
                                 ingest_outcome_response/3, condition_kind_of/3,
                                 extend_process/5, verify_extension/4]).
:- use_module(sempl(outcome_matching), [lexical_match/4]).
:- use_module(sempl(fragility_surface), [fragility_surface/2, accounting_domain/1]).
:- use_module(sempl(control_audit), []).
:- use_module(sempl(process_library_registry), [available_process/1, process_structured_actions/2]).
:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs)).
:- use_module(library(filesex), [make_directory_path/1, directory_file_path/3]).

:- dynamic run_outcomes/3.        % run_outcomes(Run, Key, ValidatedOutcomes)
:- dynamic rep_action/2.          % rep_action(Key, Action)

live_dir(D) :-
    sempl_root(Src),
    atomic_list_concat([Src, '/tests/fixtures/outcome_symmetry/live_accounting'], D).
live_file(Name, F) :- live_dir(D), atomic_list_concat([D, '/', Name], F).

severity(abort, 3). severity(escalate, 3). severity(correct, 2).
severity(retry, 1).  severity(notify, 1).

coverage_target(0.80).
q_budget_factor(1.5).

% ---------------------------------------------------------------------------
% Evidence
% ---------------------------------------------------------------------------

%! load_believable_evidence is det.
%  Run-A outcomes + the v2 refinement links and kinds go into outcome_symmetry's
%  stores (they define the refined surface and the condition kinds); runs A, B, C
%  are kept here, validated per key against the key's representative action.
load_believable_evidence :-
    clear_outcome_oracle,
    forall(member(N, ['outcomes.pl', 'refinements_v2.pl', 'kinds_v2.pl']),
           ( live_file(N, F), load_outcome_oracle_fixture(F) )),
    retractall(rep_action(_, _)), retractall(run_outcomes(_, _, _)),
    live_file('manifest.pl', MF), read_file_to_terms(MF, Caps, []),
    forall(member(capture(K, _, A, _, _, _, _, _, _), Caps), assertz(rep_action(K, A))),
    forall(member(Run-File, [a-'outcomes.pl', b-'outcomes_b.pl', c-'outcomes_c.pl']),
           ( live_file(File, F),
             (   exists_file(F)
             ->  read_file_to_terms(F, Ts, []),
                 forall(( member(outcome_oracle_response(K, Raw), Ts), rep_action(K, A),
                          ingest_outcome_response(A, outcome_response(outcomes(Raw)), ingested(Os)) ),
                        assertz(run_outcomes(Run, K, Os)))
             ;   true ) )).

%! sensitive_objects(-Objects) is det.
%  Objects that are a sensitive output of ANY library process (the class layer of
%  control_audit), plus master-data records — the union, applied wherever the
%  object occurs (pre-registered; sensitive_output/3 alone gives one object per
%  process and none for most accounting-2 processes).
%
%  FROZEN at pre-registration (2026-10-13). For the disbursement class this uses
%  the definition the P14 protocol was registered with: the first generated object
%  whose name contains `payment`, in any library process. control_audit has since
%  replaced that lexical cue with an L3 criterion (S-3, 2026-11-06), which drops
%  procure_to_pay_2's internal payment_run; the pre-registered P14 results must
%  replay unchanged, so the old rule is kept here, and only here.
sensitive_objects(Objs) :-
    findall(O, ( available_process(D),
                 (   p14_payment_object(D, O)
                 ;   control_audit:sensitive_output(D, C, O), C \== disbursement ) ), Os0),
    findall(O, ( available_process(D), process_structured_actions(D, S),
                 flatten_process_actions(S, P), member(action(_, _, _, _, O, _, _), P),
                 control_audit:master_object(O) ), Os1),
    append(Os0, Os1, Os2), sort(Os2, Objs).

p14_payment_object(D, O) :-
    process_structured_actions(D, S), flatten_process_actions(S, P),
    once(( member(action(_, generate, _, _, O, _, _), P), atom(O), sub_atom(O, _, _, _, payment) )).

%! confirmed_outcomes(+Key, -Confirmed) is det.
%  For each run-A outcome of Key: c(outcome(S, C, H, llm), Level, MajorityHandling),
%  Level = 1 + number of other runs (B, C) with the same name or a lexical match.
confirmed_outcomes(Key, Confirmed) :-
    (   run_outcomes(a, Key, As), rep_action(Key, Act)
    ->  findall(c(outcome(S, C, H0, llm), Level, H),
                ( member(outcome(S, C, H0, _), As),
                  findall(HO, ( member(R, [b, c]), run_outcomes(R, Key, Os),
                                once(other_match(Act, S, Os, HO)) ), HOs),
                  length(HOs, NM), Level is 1 + NM,
                  majority_handling([H0 | HOs], H) ),
                Confirmed)
    ;   Confirmed = []
    ).

other_match(_, S, Os, H) :- member(outcome(S, _, H, _), Os).
other_match(Act, S, Os, H) :- lexical_match(Act, S, Os, outcome(_, _, H, _)).

majority_handling(Hs, H) :-
    msort(Hs, S), clumped(S, Cl),
    findall(N-Sev-X, ( member(X-N, Cl), severity(X, Sev) ), Ts),
    msort(Ts, Asc), last(Asc, _-_-H).            % most votes, then most severe

% ---------------------------------------------------------------------------
% Ranking (P14-D)
% ---------------------------------------------------------------------------

%! domain_candidates(+Domain, +Structured, -Candidates) is det.
%  Candidates = [cand(Score, Pos, StepId, State, Cond, Handling, Kind, Level, Sensitive)]
%  over primary-path steps, ranked; only material ones are kept.
domain_candidates(_Domain, Structured, Cands) :-
    flatten_process_actions(Structured, Primary),
    sensitive_objects(SObjs),
    findall(cand(Score, Pos, Id, S, C, H, Kind, Level, Sens),
            ( nth1(Pos, Primary, action(Id, P, _, _, O, _, _)),
              confirmed_outcomes(key(P, O), Cs),
              member(c(outcome(S, C, _, _), Level, H), Cs),
              ( memberchk(O, SObjs) -> Sens = sensitive, SW = 2 ; Sens = ordinary, SW = 1 ),
              severity(H, Sev),
              Level >= 2,                                  % confirmed
              once(( Sens == sensitive ; Sev =:= 3 )),     % material (once: both can hold)
              Score is SW * Sev * Level,
              ( condition_kind_of(key(P, O), C, Kind) -> true ; Kind = untyped ) ),
            Raw),
    predsort(rank_order, Raw, Cands).

rank_order(Ord, cand(S1, P1, _, St1, _, _, _, _, _), cand(S2, P2, _, St2, _, _, _, _, _)) :-
    compare(O1, S2, S1),                      % score descending
    (   O1 \== (=) -> Ord = O1
    ;   compare(O2, P1, P2), O2 \== (=) -> Ord = O2
    ;   compare(O3, St1, St2), ( O3 == (=) -> Ord = (<) ; Ord = O3 )
    ).

% ---------------------------------------------------------------------------
% Absorption (P14-C)
% ---------------------------------------------------------------------------

%! extend_domain(+Domain, +Options, -Result) is det.
%  Result = believable(Domain, Structured0, Final, Absorbed, Skipped, Stop, Stats).
extend_domain(Domain, _Options, Result) :-
    once(process_structured_actions(Domain, S0)),
    extend_structure(Domain, S0, Result).

%! extend_structure(+Domain, +Structured, -Result) is det.
%  The same P14-C/D procedure on any structure of Domain (e.g. a filled variant).
extend_structure(Domain, S0,
              believable(Domain, S0, Final, Absorbed, Skipped, Stop,
                         stats(material(NM), absorbed(NA), coverage(Cov),
                               q0(Q0), q_end(QE), q_budget(QB)))) :-
    domain_candidates(Domain, S0, Cands),
    length(Cands, NM),
    fragility_surface(S0, fs(_, _, Q0)),
    q_budget_factor(F), QB is F * Q0,
    coverage_target(T),
    absorb(Cands, S0, NM, T, QB, 0, [], [], Final, AbsR, SkR, Stop),
    reverse(AbsR, Absorbed), reverse(SkR, Skipped),
    length(Absorbed, NA),
    ( NM > 0 -> Cov is NA / NM ; Cov = 1.0 ),
    fragility_surface(Final, fs(_, _, QE)).

absorb([], S, _, _, _, _, A, K, S, A, K, exhausted).
absorb([C | Cs], S, NM, T, QB, N, A, K, Final, AOut, KOut, Stop) :-
    C = cand(_, _, Id, St, Cond, H, _, _, _),
    (   extend_process(S, Id, outcome(St, Cond, H, anticipated), [handlers(shared)], S1),
        verify_extension(S, S1, Id-St, verified(_))
    ->  N1 is N + 1, A1 = [C | A],
        fragility_surface(S1, fs(_, _, Q1)),
        (   N1 / NM >= T -> Final = S1, AOut = A1, KOut = K, Stop = coverage_target
        ;   Q1 >= QB      -> Final = S1, AOut = A1, KOut = K, Stop = q_budget
        ;   absorb(Cs, S1, NM, T, QB, N1, A1, K, Final, AOut, KOut, Stop)
        )
    ;   absorb(Cs, S, NM, T, QB, N, A, [C | K], Final, AOut, KOut, Stop)
    ).

%! believable_suite(+Options, -Results) is det.  All 20 accounting processes.
believable_suite(Options, Results) :-
    load_believable_evidence,
    findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds),
    findall(R, ( member(D, Ds), extend_domain(D, Options, R) ), Results).

%! write_believable(+Results, +Dir) is det.
%  One <domain>.pl per process: the extended structured process and the ranked
%  anticipated proposals (data only, read_term-able), plus summary.md.
write_believable(Results, Dir) :-
    make_directory_path(Dir),
    forall(member(R, Results), write_domain(R, Dir)),
    directory_file_path(Dir, 'summary.md', SF),
    with_output_to(string(MD), summary_md(Results)),
    once(setup_call_cleanup(open(SF, write, S), write(S, MD), close(S))).

write_domain(believable(D, _, Final, Abs, Sk, Stop, Stats), Dir) :-
    atomic_list_concat([D, '.pl'], N), directory_file_path(Dir, N, F),
    once(setup_call_cleanup(open(F, write, S), (
        format(S, '% ~w — believable extension (Phase XIV P14-C/D). Provenance: anticipated.~n', [D]),
        format(S, '% PROPOSALS for human review; not adopted. Not part of process_library/.~n', []),
        format(S, '~q.~n', [believable_stats(D, Stop, Stats)]),
        format(S, '~q.~n', [extended_process(D, Final)]),
        forall(member(cand(Sc, _, Id, St, C, H, K, L, Se), Abs),
               ( atomic_list_concat([an, D, Id, St], '__', PId),
                 format(S, '~q.~n', [proposed_amendment(PId, outcome_condition,
                         add_outcome_condition(D, Id, C, St, H),
                         provenance(anticipated, evidence(score(Sc), confirmation(L), kind(K), Se), absorbed))]) )),
        forall(member(cand(_, _, Id, St, _, _, _, _, _), Sk),
               format(S, '~q.~n', [skipped(D, Id, St, failed_verification)]))
      ), close(S))).

summary_md(Results) :-
    format('# Believable accounting suite — P14-C/D~n~n'),
    format('| Process | Material | Absorbed | Coverage | Q0 | Q end | Budget | Stop | Skipped |~n'),
    format('|---|---|---|---|---|---|---|---|---|~n'),
    forall(member(believable(D, _, _, _, Sk, Stop,
                             stats(material(NM), absorbed(NA), coverage(Cov), q0(Q0), q_end(QE), q_budget(QB))), Results),
           ( length(Sk, NS),
             format('| ~w | ~w | ~w | ~2f | ~2f | ~2f | ~2f | ~w | ~w |~n', [D, NM, NA, Cov, Q0, QE, QB, Stop, NS]) )).

% outcome_live_report.pl — Phase XIV / P14-B: what the live outcome capture says
%
% Offline: reads ONLY the recorded capture (tests/fixtures/outcome_symmetry/
% live_accounting/), never the network. Reports
%   1. capture health — calls, parse rate, stop reasons, token usage;
%   2. boundary validation at replay — ingested vs rejected answers, with reasons;
%   3. outcomes per key, and how many are domain-specific (not in the registry);
%   4. agreement with the hand-authored Phase XIII stand-in for key(send,
%      expense_payment) — same states? same conditions?;
%   5. the Phase XIII expense_disbursement benchmark case re-run on the LIVE answer.
%
%   swipl -q -g "consult('scripts/outcome_live_report'),outcome_live_report,halt"

:- module(outcome_live_report, [outcome_live_report/0, live_capture_stats/1,
                                refinement_stats/1, refined_suite_surface/2,
                                kind_stats/1, refinement_stats/2, kind_stats/2,
                                refined_suite_surface/3]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(outcome_symmetry)).
:- use_module(sempl(process_library_registry), [process_structured_actions/2]).
:- use_module(sempl(fragility_surface), [accounting_domain/1, suite_coverage/3]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate), [aggregate_all/3]).

:- dynamic root/1.
:- ( prolog_load_context(directory, D)
   -> retractall(root(_)),
      atomic_list_concat([D, '/../tests/fixtures/outcome_symmetry'], R),
      assertz(root(R))
   ;  true ).

fixture(Rel, F) :- root(R), atomic_list_concat([R, '/', Rel], F).

read_all(F, Ts) :-
    setup_call_cleanup(open(F, read, S), read_terms(S, Ts), close(S)).
read_terms(S, Ts) :-
    read_term(S, T, []),
    ( T == end_of_file -> Ts = [] ; Ts = [T | R], read_terms(S, R) ).

%! live_capture_stats(-Stats) is det.
%  stats(Calls, Parsed, Ingested, Rejected(Reasons), Outcomes, DomainSpecific)
live_capture_stats(stats(NCalls, NParsed, NIng, rejected(NRej, Reasons), NOut, NDom)) :-
    fixture('live_accounting/manifest.pl', MF), read_all(MF, Caps),
    length(Caps, NCalls),
    aggregate_all(count, member(capture(_, _, _, _, _, _, parse(ok), _, _), Caps), NParsed),
    clear_outcome_oracle,
    fixture('live_accounting/outcomes.pl', OF), load_outcome_oracle_fixture(OF),
    findall(V, ( member(capture(_, _, A, _, _, _, parse(ok), _, _), Caps),
                 analyse_action_outcomes(A, adapter(oracle), V) ), Vs),
    include([V]>>(V = ingested(_)), Vs, Ing), length(Ing, NIng),
    exclude([V]>>(V = ingested(_)), Vs, Rej), length(Rej, NRej),
    msort(Rej, Reasons),
    findall(O, ( member(ingested(L), Ing), member(O, L) ), Os), length(Os, NOut),
    findall(O, ( member(capture(_, _, A, _, _, _, parse(ok), _, _), Caps),
                 analyse_action_outcomes(A, adapter(oracle), ingested(L)),
                 registry_outcomes(A, ROs),
                 member(O, L), O = outcome(S, _, _, _),
                 \+ memberchk(outcome(S, _, _, _), ROs) ), DOs),
    length(DOs, NDom).

outcome_live_report :-
    fixture('live_accounting/manifest.pl', MF), read_all(MF, Caps),
    % 1. health
    length(Caps, N),
    findall(M, member(capture(_, _, _, model(M), _, _, _, _, _), Caps), Ms0), sort(Ms0, Ms),
    findall(St, member(capture(_, _, _, _, stop_reason(St), _, _, _, _), Caps), Sts0), msort(Sts0, Sts),
    clumped_counts(Sts, StC),
    aggregate_all(sum(I), member(capture(_, _, _, _, _, usage(I, _), _, _, _), Caps), TI),
    aggregate_all(sum(O), member(capture(_, _, _, _, _, usage(_, O), _, _, _), Caps), TO),
    format("LIVE OUTCOME CAPTURE — accounting suite~n"),
    format("  calls: ~w   models: ~w   stop reasons: ~w~n", [N, Ms, StC]),
    format("  tokens: ~w in, ~w out~n", [TI, TO]),
    % 2.-3. validation + content
    live_capture_stats(stats(_, NP, NI, rejected(NR, Reasons), NO, ND)),
    format("  parsed: ~w/~w   ingested at replay: ~w   rejected: ~w~n", [NP, N, NI, NR]),
    ( NR > 0 -> clumped_reasons(Reasons) ; true ),
    ( NI > 0 -> Avg is NO / NI ; Avg = 0 ),
    format("  outcomes: ~w (~4f per key), domain-specific (not in registry): ~w~n", [NO, Avg, ND]),
    % 4. agreement with the hand-authored stand-in
    agreement_report,
    % 5. the expense benchmark case on the live answer
    expense_rerun,
    % 6. refinement links (P14-B2) and the refined suite surface
    refinement_report,
    % 7. L3 condition kinds (Phase XVIII / S-1)
    kind_report.

%! kind_stats(-Stats) is det.
%  kinds(KeysTyped, Rejected, Conditions, Unclassified, ByKind), every key replayed
%  through classify_conditions/3 (the strict ingest), so only validated typings count.
kind_stats(S) :- kind_stats(v1, S).
kind_stats(Version, kinds(NK, NRej, NC, NU, ByK)) :-
    load_all_live(Version),
    fixture('live_accounting/manifest.pl', MF), read_all(MF, Caps),
    findall(V, ( member(capture(_, _, A, _, _, _, parse(ok), _, _), Caps),
                 classify_conditions(A, adapter(oracle), V) ), Vs),
    include([V]>>(V = ingested(_)), Vs, Ing), length(Ing, NK),
    include([V]>>(V = rejected(_)), Vs, Rej), length(Rej, NRej),
    findall(K, ( member(ingested(Ps), Ing), member(_-K, Ps) ), Ks), length(Ks, NC),
    include(==(unclassified), Ks, Us), length(Us, NU),
    msort(Ks, SKs), clumped_counts(SKs, ByK).

kind_report :-
    kind_stats(kinds(NK, NRej, NC, NU, ByK)),
    ( NC > 0 -> Cov is (NC - NU) / NC ; Cov = 0 ),
    format("  condition kinds: ~w keys typed (~w rejected), ~w conditions, ~w unclassified, classified ~4f~n",
           [NK, NRej, NC, NU, Cov]),
    format("    by kind: ~w~n", [ByK]).

load_all_live :- load_all_live(v1).

%  v1 = recorded against the 7-kind / pre-`duplicated` registry; v2 = after the
%  Phase XVIII S-6 revision (2026-10-11). Only one version's links/kinds are loaded.
version_files(v1, ['live_accounting/refinements.pl', 'live_accounting/kinds.pl']).
version_files(v2, ['live_accounting/refinements_v2.pl', 'live_accounting/kinds_v2.pl']).

load_all_live(Version) :-
    clear_outcome_oracle,
    version_files(Version, VFs),
    forall(member(N, ['live_accounting/outcomes.pl', 'live_accounting/matches.pl' | VFs]),
           ( fixture(N, F), ( exists_file(F) -> load_outcome_oracle_fixture(F) ; true ) )).

%! refinement_stats(-Stats) is det.
%  refinements(Keys, Links, Unclassified, ByGeneric) over the recorded links.
refinement_stats(S) :- refinement_stats(v1, S).
refinement_stats(Version, refinements(NK, NL, NU, ByG)) :-
    load_all_live(Version),
    findall(K, valid_refinement(K, _), Ks), length(Ks, NK),
    findall(G, ( valid_refinement(_, Ps), member(_-G, Ps) ), Gs),
    length(Gs, NL),
    include(==(unclassified), Gs, Us), length(Us, NU),
    msort(Gs, SGs), clumped_counts(SGs, ByG).

%  A recorded refinement whose every target is a registered generic state or
%  `unclassified` (the boundary rule; the one invented target is excluded here
%  exactly as ingest_refinements/4 rejects it at use).
valid_refinement(K, Ps) :-
    refinement_oracle_response(K, Ps),
    forall(member(_-G, Ps),
           ( G == unclassified
           ; outcome_space:alternative_outcome(_, G, _, _)
           ; outcome_space:pattern_alternative_outcome(_, G, _, _) )).

%! refined_suite_surface(-Registry, -Refined) is det.
%  Suite coverage + surface over the registry outcome space and over the refined
%  space (live outcomes replacing the generic outcomes they refine).
refined_suite_surface(R, F) :- refined_suite_surface(v1, R, F).
refined_suite_surface(Version, registry(C0, FS0), refined(C1, FS1)) :-
    findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds),
    clear_outcome_oracle,
    suite_coverage(Ds, C0, FS0),
    load_all_live(Version),
    suite_coverage(Ds, C1, FS1).

refinement_report :-
    refinement_stats(refinements(NK, NL, NU, ByG)),
    format("  refinement links: ~w keys, ~w links, ~w unclassified~n", [NK, NL, NU]),
    format("    by generic outcome: ~w~n", [ByG]),
    refined_suite_surface(registry(C0, FS0), refined(C1, FS1)),
    format("  suite surface, registry space: ~q ~q~n", [C0, FS0]),
    format("  suite surface, refined space:  ~q ~q~n", [C1, FS1]).

clumped_counts(Sorted, Counts) :- clumped_pairs_(Sorted, Counts).
clumped_pairs_([], []).
clumped_pairs_([X | Xs], [X-N | R]) :- take(Xs, X, 1, N, Rest), clumped_pairs_(Rest, R).
take([X | Xs], X, N0, N, R) :- !, N1 is N0 + 1, take(Xs, X, N1, N, R).
take(R, _, N, N, R).

clumped_reasons(Reasons) :-
    clumped_counts(Reasons, C),
    forall(member(R-K, C), format("    rejected ~w x ~q~n", [K, R])).

agreement_report :-
    Key = key(send, expense_payment),
    fixture('llm_outcomes.pl', SF), read_all(SF, Stand),
    fixture('live_accounting/outcomes.pl', LF), read_all(LF, Live),
    (   memberchk(outcome_oracle_response(Key, SL), Stand),
        memberchk(outcome_oracle_response(Key, LL), Live)
    ->  findall(S, member(outcome(S, _, _), SL), SS),
        findall(S, member(outcome(S, _, _), LL), LS),
        findall(C, member(outcome(_, C, _), SL), SC),
        findall(C, member(outcome(_, C, _), LL), LC),
        intersection(SS, LS, CommonS), intersection(SC, LC, CommonC),
        format("  stand-in vs live for ~q:~n    stand-in states ~w~n    live states     ~w~n",
               [Key, SS, LS]),
        format("    common states ~w; common conditions ~w~n", [CommonS, CommonC])
    ;   format("  stand-in vs live for ~q: not both available~n", [Key])
    ).

%  Re-run the Phase XIII expense case with the live answer in place of the stand-in.
%  The trace's observed state (rejected_by_bank) was authored with the stand-in, so a
%  live answer that names the same failure differently is reported, not forced.
expense_rerun :-
    clear_outcome_oracle,
    fixture('live_accounting/outcomes.pl', LF), load_outcome_oracle_fixture(LF),
    once(process_structured_actions(expense_reimbursement, A)),
    Trace = [observed(r1, ex5, 'expense_payment:sent'),
             observed(r2, ex5, 'expense_payment:rejected_by_bank'),
             observed(r3, ex5, 'expense_payment:sent'),
             observed(r4, ex5, 'expense_payment:rejected_by_bank')],
    discover_outcome_conditions(expense_reimbursement, A, Trace, adapter(oracle),
                                outcome_report(_, _, Findings, FE0, FE1)),
    format("  Phase XIII expense case on the live answer:~n"),
    forall(member(finding(S, _, St, K, Class, Dec, Prec), Findings),
           format("    ~w ~w x~w: ~q -> ~q (~q)~n", [S, St, K, Class, Dec, Prec])),
    format("    F ~q -> ~q~n", [FE0, FE1]).

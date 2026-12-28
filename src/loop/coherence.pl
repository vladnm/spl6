% coherence.pl — L1 answers checked for L3 semantics, not only syntax (Phase XVIII / S-5)
%
% docs/sempl_next_steps.md, S-4/S-5 claim-spec (2026-11-06; rules fixed before they
% were run on any recorded answer). Ingestion (outcome_symmetry) already checks an
% LLM's outcome answer for SHAPE: a known handling class, a bounded size. This
% checks its MEANING: whether the handling class can remedy a failed condition of
% that L3 kind (data/condition_kinds.pl). A handling that cannot is incoherent.
%
% The check FLAGS; it never changes ingestion, so every locked Phase XIV result is
% untouched. A rule that flags an answer a reviewer judges coherent is revised (with
% its date and reason), never the answer.
%
% Exported predicates:
%   coherence_rule/4      ?Id, ?Handling, ?Kind, ?Why
%   answer_verdict/3      +Handling, +Kind, -Verdict   coherent | incoherent(Id) | untyped
%   answer_verdict/5      +Verb, +State, +Condition, +Handling, +Kind, -Verdict
%                         (as /3, with the reviewed R2 exemption for transient failures)
%   recorded_answers/2    +Run, -Answers   Run in [a, b, c];
%                         Answers = [a(Run, Key, State, Condition, Handling, Kind)]
%   coherence_report/1    -Report

:- module(coherence, [coherence_rule/4, answer_verdict/3, answer_verdict/6,
                      transient_failure/3, recorded_answers/2, coherence_report/1]).
:- use_module('../sempl_paths').

:- use_module(sempl_data(condition_kinds), [condition_kind/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- use_module(library(aggregate), [aggregate_all/3]).

%! coherence_rule(?Id, ?Handling, ?Kind, ?Why) is nondet.
coherence_rule(r1, retry, existence, 'repeating the action does not bring the missing thing into being').
coherence_rule(r2, retry, validity, 'the same incorrect input fails the same way again').
coherence_rule(r3, correct, capacity, 'correcting the object adds no resource, channel or person').
coherence_rule(r4, retry, uniqueness, 'repeating an action already performed makes the duplicate worse').
coherence_rule(r5, retry, authority, 'repeating without the permission is refused the same way').

%! answer_verdict(+Handling, +Kind, -Verdict) is det.
answer_verdict(_, Kind, untyped) :- \+ condition_kind(Kind, _), !.
answer_verdict(H, K, incoherent(Id)) :- coherence_rule(Id, H, K, _), !.
answer_verdict(_, _, coherent).

%! answer_verdict(+Verb, +State, +Condition, +Handling, +Kind, -Verdict) is det.
%  R2 REVISED 2026-11-06 by the reviewer (the user), after the pre-registered run:
%  of R2's flags, a failure that is TRANSIENT is remedied by a retry — damage in
%  transit (resend) and stale or concurrently edited data (retry after refresh) —
%  so R2 no longer applies to it. The 32 flags where the input itself is wrong or
%  missing stay incoherent. The other rules are unchanged.
answer_verdict(V, S, C, retry, validity, Verdict) :-
    transient_failure(V, S, C), !, Verdict = coherent.
answer_verdict(_, _, _, H, K, Verdict) :- answer_verdict(H, K, Verdict).

%! transient_failure(+Verb, +State, +Condition) is semidet.
%  The reviewed exemption, stated as the markers the review grouped by (L1 text of
%  the LLM's own state and condition names): damage in transit, or stale / concurrent
%  data. Lexical on L1 answers by necessity — the L3 kind `validity` does not
%  separate a transient fault from a wrong input (a candidate S-6 revision).
transient_failure(V, S, C) :-
    atomic_list_concat([S, '_', C], T),
    (   member(M, [corrupt, integrity, partially_sent, partially_received, transmission]),
        sub_atom(T, _, _, _, M)
    ->  true
    ;   V == send, sub_atom(T, _, _, _, unreadable)
    ->  true
    ;   member(M, [stale, concurrent, outdated, current, version, locked, synced, unchanged]),
        sub_atom(T, _, _, _, M)
    ->  true
    ).

% ---------------------------------------------------------------------------
% Recorded live answers (claude-sonnet-5, Phase XIV P14-B; replayed offline)
% ---------------------------------------------------------------------------

live_file(Name, F) :-
    sempl_root(Dir),
    format(atom(F), '~w/tests/fixtures/outcome_symmetry/live_accounting/~w', [Dir, Name]).

run_file(a, 'outcomes.pl').
run_file(b, 'outcomes_b.pl').
run_file(c, 'outcomes_c.pl').

%! recorded_answers(+Run, -Answers) is det.
%  Each condition is typed by the recorded kinds_v2 classification of its key;
%  a condition it does not type gets Kind = untyped.
recorded_answers(Run, Answers) :-
    run_file(Run, Name), live_file(Name, F), read_file_to_terms(F, Ts, []),
    live_file('kinds_v2.pl', KF), read_file_to_terms(KF, Ks, []),
    findall(a(Run, key(P, O), S, C, H, K),
            ( member(outcome_oracle_response(key(P, O), Os), Ts),
              member(outcome(S, C, H), Os),
              (   member(kind_oracle_response(kinds(P, O), Pairs), Ks), memberchk(C-K0, Pairs)
              ->  K = K0 ; K = untyped ) ),
            Answers).

%! coherence_report(-Report) is det.
%  Report = coherence(Runs, Flagged)
%  Runs = [run(Run, answers(N), typed(T), incoherent(I), by_rule([Id-K]))]
%  Flagged = [flag(Rule, a(...))] — every incoherent recorded answer, for review
coherence_report(coherence(Runs, Flagged)) :-
    findall(run(R, answers(N), typed(T), incoherent(I), by_rule(ByRule)),
            ( member(R, [a, b, c]), recorded_answers(R, As), length(As, N),
              aggregate_all(count, ( member(a(_, _, _, _, _, K), As), K \== untyped ), T),
              findall(Id, ( member(a(_, key(V, _), S, C, H, K), As), answer_verdict(V, S, C, H, K, incoherent(Id)) ), Ids),
              length(Ids, I), msort(Ids, SIds), clumped(SIds, ByRule) ),
            Runs),
    findall(flag(Id, A), ( member(R, [a, b, c]), recorded_answers(R, As), member(A, As),
                           A = a(_, key(V, _), S, C, H, K), answer_verdict(V, S, C, H, K, incoherent(Id)) ), Flagged).

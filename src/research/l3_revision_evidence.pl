% l3_revision_evidence.pl — evidence for L3 revision candidates (Phase XVIII / S-6)
%
% docs/sempl_next_steps.md, S-6 (the strictest gate). An L3 revision is proposed
% only with (1) cross-domain evidence — the cluster recurs in >= 2 independent
% process families — (2) its measured effect, and (3) a full re-run of the
% guardrails and locked baselines with every changed number listed. Adoption is a
% human decision. This module produces (1) offline, from the recorded live capture:
%
%   refinements_v2.pl  each specific outcome linked to the generic outcome it
%                      refines, or `unclassified` (306 links: what the registry
%                      cannot express)
%   outcomes.pl        the specific outcomes with their conditions and handling
%   manifest.pl        which process each (verb, object) key was captured from
%
% A cluster is defined by MARKERS on the specific state's name (L1 text from the
% model — the same lexical evidence the `duplicated` revision rested on, 2026-10-11).
% The markers are fixed in this file before any count is read. Read-only.
%
% Exported predicates:
%   candidate/3            ?Candidate, ?Markers, ?Description
%   candidate_evidence/2   +Candidate, -Evidence
%       Evidence = evidence(Candidate, links(N, of(Total)), states(DistinctN),
%                           processes(Ps), families(Fs), fundamentals([F-K]),
%                           handling([H-K]), examples(Es))

:- module(l3_revision_evidence, [candidate/3, candidate_evidence/2]).
:- use_module('../sempl_paths').

:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(outcome_space), [receiving_pattern/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- use_module(library(aggregate), [aggregate_all/3]).

%! candidate(?Candidate, ?Markers, ?Description) is nondet.
candidate(unauthorized,
          [unauthori, unauthoris, without_approval, not_approved, access_denied, permission,
           approval_missing, not_authori, without_authori],
          'an outcome class for an action performed without the authority to perform it').
candidate(late,
          [late, delay, overdue, expired, deadline, cutoff, past_due, missed, timed_out, timeout],
          'an outcome class for an action completed outside its period, deadline or window').
candidate(transient,
          [corrupt, integrity, partially_sent, partially_received, stale, concurrent, outdated,
           version, locked, synced],
          'a transient sub-kind of validity: a fault that a retry (or a refresh) removes (S-5)').

live_file(Name, F) :-
    sempl_root(Dir),
    format(atom(F), '~w/tests/fixtures/outcome_symmetry/live_accounting/~w', [Dir, Name]).

terms(Name, Ts) :- live_file(Name, F), read_file_to_terms(F, Ts, []).

%  Every unclassified link: link(Key, SpecificState).
unclassified_links(Ls) :-
    terms('refinements_v2.pl', Ts),
    findall(link(key(P, O), S), ( member(refinement_oracle_response(refine(P, O), Ps), Ts),
                                  member(S-unclassified, Ps) ), Ls).

matches(Markers, S) :- member(M, Markers), sub_atom(S, _, _, _, M), !.

%  A named helper, not a yall lambda: a lambda in a compiled clause copies the
%  outer Markers, so the filter would match every link (the project skill's trap).
link_matches(Markers, link(_, S)) :- matches(Markers, S).

%! candidate_evidence(+Candidate, -Evidence) is det.
candidate_evidence(C, evidence(C, links(N, of(Total)), states(ND), processes(Ps), families(Fs),
                               fundamentals(FC), handling(HC), examples(Ex))) :-
    candidate(C, Markers, _),
    unclassified_links(All), length(All, Total),
    include(link_matches(Markers), All, In), length(In, N),
    findall(S, member(link(_, S), In), Ss0), sort(Ss0, Ss), length(Ss, ND),
    terms('manifest.pl', Man),
    findall(D, ( member(link(K, _), In), member(capture(K, D, _, _, _, _, _, _, _), Man) ), Ds0), sort(Ds0, Ps),
    findall(Fam, ( member(D, Ps), ( sub_atom(D, _, 2, 0, '_2') -> Fam = 'accounting-2' ; Fam = 'accounting-1' ) ), Fs0),
    sort(Fs0, Fs),
    findall(F, ( member(link(key(P, _), _), In), fundamental(P, F) ), F0), msort(F0, F1), clumped(F1, FC),
    terms('outcomes.pl', Os),
    findall(H, ( member(link(K, S), In), member(outcome_oracle_response(K, L), Os),
                 memberchk(outcome(S, _, H), L) ), H0), msort(H0, H1), clumped(H1, HC),
    length(Ss, NSs), NE is min(6, NSs), length(Ex, NE), append(Ex, _, Ss).

fundamental(P, F) :-
    (   receiving_pattern(P) -> F = movement_in
    ;   verb_pattern(P, F0) -> F = F0
    ;   F = unregistered
    ).

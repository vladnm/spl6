% ontology_outcome_audit.pl — can a vocabulary state the outcomes a step can have?
%
% Work 7 S2-4 (docs/sempl_next_steps.md, "Work 7 step 2", pre-registered 2026-11-11):
% the second detector family of Track A. The custody audit asks whether a vocabulary
% can name the ROLES a step needs; this one asks whether it can state the OUTCOMES a
% step can lawfully have. The requirements come from L3: every step of a fundamental
% type can end in the alternative outcomes declared for that type
% (outcome_space:alternative_outcome/4; receiving movements use movement_in).
%
% A vocabulary CAN STATE an outcome
%   strict   when one of its terms (a class, property or named individual in its own
%            namespace) has a local name containing one of the outcome's stems
%            (outcome_stem/2, fixed in the claim-spec before the run);
%   lenient  also when it has a generic failure (generic_failure/2): schema.org's
%            FailedActionStatus or error; PROV-O's wasInvalidatedBy.
%
% Second route: rdf_route_states/3 queries the graph directly, term by term, rather
% than reading the cached term list. Seeded removal: with_term_removed/3 removes every
% triple whose subject is the term, runs a goal, and restores them.
%
% Read-only: nothing is asserted into the live ontology.

:- module(ontology_outcome_audit, [outcome_stem/2, step_outcomes/3, vocabulary_terms/2,
                                   outcome_gaps/4, states_outcome/4, rdf_route_states/3,
                                   with_term_removed/3, matching_terms/3]).
:- use_module('../sempl_paths').

:- use_module(library(semweb/rdf11)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(sempl(ontology_custody_audit), [profile/2]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(outcome_space), [alternative_outcome/4, receiving_pattern/1]).

%  The stem table (claim-spec S2-4). An outcome with no stem cannot be stated strictly.
outcome_stem(rejected,       [reject]).
outcome_stem(returned,       [return]).
outcome_stem(refused,        [refus, reject]).
outcome_stem(declined,       [declin, reject]).
outcome_stem(late,           [late, overdue, deadline]).
outcome_stem(unauthorized,   [unauthori]).
outcome_stem(duplicated,     [duplicat]).
outcome_stem(failed,         [fail]).
outcome_stem(lost,           [lost, lose]).
outcome_stem(pending,        [pending, potential]).
outcome_stem(inconclusive,   [inconclusive]).
outcome_stem(erroneous,      [error, erroneous]).
outcome_stem(defective,      [defect]).
outcome_stem(damaged,        [damag]).
outcome_stem(aborted,        [abort, cancel]).
outcome_stem(not_started,    [potential]).
outcome_stem(not_completed,  [fail]).
outcome_stem(not_received,   []).
outcome_stem(not_dispatched, []).
outcome_stem(not_learned,    []).

generic_failure(schemaorg, ['FailedActionStatus', error]).
generic_failure(provo,     [wasInvalidatedBy]).
generic_failure(pplan,     [wasInvalidatedBy]).

%  The namespaces whose terms count for a profile (P-Plan inherits PROV-O's).
profile_namespaces(schemaorg, ['https://schema.org/']).
profile_namespaces(provo,     ['http://www.w3.org/ns/prov#']).
profile_namespaces(org,       ['http://www.w3.org/ns/org#']).
profile_namespaces(odrl,      ['http://www.w3.org/ns/odrl/2/']).
profile_namespaces(pplan,     ['http://purl.org/net/p-plan#', 'http://www.w3.org/ns/prov#']).

ensure(P) :- ontology_custody_audit:ensure_profile(P).

%! vocabulary_terms(+Profile, -Terms) is det.  [Local-IRI], sorted
vocabulary_terms(P, Terms) :-
    ensure(P), profile_namespaces(P, NSs),
    findall(L-S, ( rdf(S, rdf:type, _), atom(S), member(NS, NSs), atom_concat(NS, L, S), L \== '' ), T0),
    sort(T0, Terms).

lc_contains(L, Stem) :- downcase_atom(L, LL), sub_atom(LL, _, _, _, Stem), !.

%! matching_terms(+Profile, +Outcome, -Locals) is det.
matching_terms(P, Outcome, Ls) :-
    vocabulary_terms(P, Ts), outcome_stem(Outcome, Stems),
    findall(L, ( member(L-_, Ts), member(St, Stems), lc_contains(L, St) ), L0), sort(L0, Ls).

%! states_outcome(+Profile, +Mode, +Outcome, -How) is semidet.
states_outcome(P, _, O, term(Ls)) :- matching_terms(P, O, Ls), Ls \== [], !.
states_outcome(P, lenient, _, generic(G)) :-
    generic_failure(P, Gs), vocabulary_terms(P, Ts), member(G, Gs), memberchk(G-_, Ts), !.

%! step_outcomes(+Actions, +Step, -Outcomes) is det.
step_outcomes(_, action(_, V, _, _, _, _, _), Os) :-
    (   receiving_pattern(V) -> F = movement_in
    ;   verb_pattern(V, F0) -> F = F0
    ;   F = none
    ),
    findall(O, alternative_outcome(F, O, _, _), O0), sort(O0, Os).

%! outcome_gaps(+Profile, +Mode, +Domain, -Gaps) is det.  [gap(Step, Outcome)]
outcome_gaps(P, Mode, D, Gaps) :-
    once(process_actions(D, Acts)),
    findall(O, ( member(A, Acts), step_outcomes(Acts, A, Os), member(O, Os) ), All0), sort(All0, All),
    exclude(can_state(P, Mode), All, Missing),   % a named helper: a yall lambda would copy P, Mode
    findall(gap(Id, O), ( member(A, Acts), A = action(Id, _, _, _, _, _, _),
                          step_outcomes(Acts, A, Os), member(O, Os), memberchk(O, Missing) ), G0),
    sort(G0, Gaps).

can_state(P, Mode, O) :- states_outcome(P, Mode, O, _).

%! rdf_route_states(+Profile, +Outcome, -Bool) is det.
%  The second route: for each stem, a direct pass over the graph's typed subjects.
rdf_route_states(P, O, Bool) :-
    ensure(P), profile_namespaces(P, NSs), outcome_stem(O, Stems),
    (   member(St, Stems), member(NS, NSs),
        rdf(S, rdf:type, _), atom(S), atom_concat(NS, L, S), L \== '',
        downcase_atom(L, LL), sub_atom(LL, _, _, _, St)
    ->  Bool = true ; Bool = false ).

%! with_term_removed(+Profile, +Local, :Goal) is semidet.
%  Seeded removal: every triple whose subject is the term (in any of the profile's
%  namespaces) is removed, Goal runs, the triples are restored.
:- meta_predicate with_term_removed(+, +, 0).
with_term_removed(P, Local, Goal) :-
    ensure(P), profile_namespaces(P, NSs),
    findall(rdf(S, Pr, O, G), ( member(NS, NSs), atom_concat(NS, Local, S), rdf(S, Pr, O, G) ), Ts),
    setup_call_cleanup(forall(member(rdf(S, Pr, O, G), Ts), rdf_retractall(S, Pr, O, G)),
                       once(Goal),
                       forall(member(rdf(S, Pr, O, G), Ts), rdf_assert(S, Pr, O, G))).

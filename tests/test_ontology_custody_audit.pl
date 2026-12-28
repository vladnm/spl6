% test_ontology_custody_audit.pl — Phase XV P15-G, first ontology: schema.org
%
% Seeded benchmark, ground truth by construction: for every schema.org property
% that fills a role some accounting step needs (strict mode), remove it from the
% graph (on the class and every ancestor that declares it); the steps whose role it
% alone filled must now be gaps (recall), and no other step may become one
% (precision). The second route — a direct RDF query (subClassOf* / domainIncludes),
% not the cached class view — must agree with the cache on the intact schema and
% under every removal. Natural findings and the two modes are locked.
% Standalone:
%   swipl -q -g "consult('tests/test_ontology_custody_audit'),(run_ontology_custody_audit_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_ontology_custody_audit, [run_ontology_custody_audit_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(library(semweb/rdf11)).
:- rdf_register_prefix(schema, 'https://schema.org/').
:- use_module(sempl(ontology_custody_audit)).
:- use_module(sempl(ontology_outcome_audit)).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(process_library_registry), [process_actions/2]).

domains(Ds) :- findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds).

%  (Class, Prop) pairs that fill at least one role of some step, strict mode.
filling_pairs(Pairs) :-
    domains(Ds),
    findall(C-P, ( member(D, Ds), once(process_actions(D, A)), member(Act, A),
                   Act = action(_, V, _, _, _, _, _), action_class(V, C, _),
                   class_properties(C, Props), step_roles(A, Act, Rs), member(role(R, _), Rs),
                   ontology_custody_audit:role_properties(R, RPs), member(P, RPs), memberchk(P, Props) ), Ps0),
    sort(Ps0, Pairs).

%  Ground truth for removing P from C, by construction from the RDF triples
%  removed: every domainIncludes triple giving C the property, on C or an ancestor.
%  A property declared on an ancestor (agent, object, instrument are declared on
%  schema:Action itself) is thereby removed from EVERY mapped class that inherits it
%  only through those triples. The expected new gaps are the strict-mode needs on
%  all such classes that P alone satisfied.
expected_new(C, P, Exp) :-
    declaring(C, P, Removed),
    findall(C2, ( action_class(_, C2, _), declaring(C2, P, D2), D2 \== [], subtract(D2, Removed, []) ), Lose0),
    sort(Lose0, Lose),
    domains(Ds),
    findall(D-Id-R, ( member(D, Ds), once(process_actions(D, A)), member(Act, A),
                      Act = action(Id, V, _, _, _, _, _), action_class(V, C2, _), memberchk(C2, Lose),
                      class_properties(C2, Props0), subtract(Props0, [P], Props),
                      step_roles(A, Act, Rs), member(role(R, _), Rs),
                      ontology_custody_audit:satisfied(strict, R, Props0),
                      \+ ontology_custody_audit:satisfied(strict, R, Props) ), E0),
    sort(E0, Exp).

%  The classes (C or ancestors) on which schema.org declares P for C.
declaring(C, P, As) :-
    rdf_global_id(schema:C, CI), rdf_global_id(schema:P, PI),
    findall(A, ( ( A = CI ; rdf_reachable(CI, rdfs:subClassOf, A) ), rdf(PI, schema:domainIncludes, A) ), As0),
    sort(As0, As).

all_gaps(Gs) :-
    domains(Ds), findall(D-Id-R, ( member(D, Ds), schema_gaps(strict, D, G), member(gap(Id, _, _, R), G) ), G0),
    sort(G0, Gs).

run_ontology_custody_audit_tests :- run_tests(ontology_custody_audit).

:- begin_tests(ontology_custody_audit).

test(every_accounting_verb_has_a_schema_org_class) :-
    domains(Ds),
    forall(( member(D, Ds), once(process_actions(D, A)), member(action(_, V, _, _, _, _, _), A) ),
           action_class(V, _, _)).

test(natural_gaps_are_locked) :-
    domains(Ds),
    findall(C-R, ( member(D, Ds), schema_gaps(strict, D, G), member(gap(_, _, C, R), G) ), L0),
    msort(L0, L), clumped(L, Cl),
    Cl == ['AssessAction'-recipient-15, 'CheckAction'-recipient-2, 'CreateAction'-authorization-16],
    % lenient: `participant` fills every party role, never the authorisation
    % (corrected 2026-11-07; the first version reported 0 lenient gaps)
    findall(C-R, ( member(D, Ds), schema_gaps(lenient, D, G), member(gap(_, _, C, R), G) ), LL0),
    msort(LL0, LL), clumped(LL, LCl), LCl == ['CreateAction'-authorization-16].

test(no_action_property_names_an_authorisation) :-
    forall(member(C, ['CreateAction', 'PayAction', 'SendAction', 'AuthorizeAction', 'TransferAction']),
           ( class_properties(C, Ps),
             \+ ( member(P, Ps), member(M, [authori, approv, endors]), sub_atom(P, _, _, _, M) ) )).

test(the_second_route_agrees_with_the_cache) :-
    forall(( member(C, ['CreateAction', 'SendAction', 'ReceiveAction', 'AuthorizeAction',
                        'CheckAction', 'AssessAction', 'ActivateAction', 'PayAction']),
             member(P, [agent, object, result, instrument, recipient, sender, participant]) ),
           ( class_properties(C, Ps), ( memberchk(P, Ps) -> B = true ; B = false ),
             rdf_route_has(C, P, B) )).

test(seeded_removals_meet_the_floors) :-
    filling_pairs(Pairs), length(Pairs, N), N >= 10,
    all_gaps(G0),
    findall(r(Exp, New, Agree),
            ( member(C-P, Pairs), expected_new(C, P, Exp),
              with_property_removed(C, P,
                  ( all_gaps(G1), subtract(G1, G0, New),
                    ( rdf_route_has(C, P, false) -> Agree = true ; Agree = false ) )) ),
            Rs),
    aggregate_all(sum(K), ( member(r(E, Nw, _), Rs), intersection(E, Nw, I), length(I, K) ), TP),
    aggregate_all(sum(K), ( member(r(E, _, _), Rs), length(E, K) ), TE),
    aggregate_all(sum(K), ( member(r(_, Nw, _), Rs), length(Nw, K) ), TN),
    forall(member(r(_, _, A), Rs), A == true),
    TE > 0,
    Recall is TP / TE, Precision is TP / max(1, TN),
    format(user_error, "~n  P15-G schema.org: ~w seeded removals, ~w expected gaps: recall ~3f, precision ~3f~n",
           [N, TE, Recall, Precision]),
    Recall >= 0.95, Precision >= 0.95.

test(removals_are_restored) :-
    class_properties('SendAction', P0),
    with_property_removed('SendAction', recipient, true),
    class_properties('SendAction', P1), P0 == P1.

% --- profiles: PROV-O and W3C ORG (ontologies two and three) -------------------

profile_counts(P, M, C) :-
    domains(Ds),
    findall(R, ( member(D, Ds), p_gaps(P, M, D, G), member(gap(_, R), G) ), R0),
    msort(R0, R1), clumped(R1, C).

test(three_profiles_natural_gaps_are_locked) :-
    profile_counts(schemaorg, strict, [authorization-16, recipient-17]),
    profile_counts(schemaorg, lenient, [authorization-16]),
    profile_counts(provo, strict, [authorization-16, recipient-149, sender-96]),
    % Paper 5 §4.5 published provo lenient [authorization-16]. Work 7 S2-1
    % (pre-registered 2026-11-11) reads prov:Delegation + prov:hadActivity in lenient
    % mode: the lenient authorisation gap closes (16 -> 0); strict is unchanged.
    profile_counts(provo, lenient, []),
    profile_counts(org, strict, [decision_authority-26]),
    profile_counts(org, lenient, [decision_authority-26]).

test(the_authorisation_gap_survives_the_lenient_reading_in_schemaorg_and_org) :-
    domains(Ds),
    findall(D, ( member(D, Ds), p_gaps(schemaorg, lenient, D, G), memberchk(gap(_, authorization), G) ), F0),
    sort(F0, F), length(F, 8),
    findall(D, ( member(D, Ds), p_gaps(org, lenient, D, G), memberchk(gap(_, decision_authority), G) ), O0),
    sort(O0, O), length(O, NO), NO >= 8.

test(provo_strict_authorisation_gap_is_unchanged_and_delegation_is_what_closes_lenient) :-
    profile_counts(provo, strict, C), memberchk(authorization-16, C),
    p_with_property_removed(provo, hadActivity, profile_counts(provo, lenient, [authorization-16])).

% --- Work 7 S2-2: P-Plan and ODRL (the negative control) ------------------------

test(pplan_inherits_provo_gaps_exactly) :-
    forall(member(M, [strict, lenient]),
           ( profile_counts(provo, M, C), profile_counts(pplan, M, C) )).

test(odrl_negative_control_has_no_authorisation_gap) :-
    forall(member(M, [strict, lenient]),
           ( profile_counts(odrl, M, C), \+ memberchk(authorization-_, C) )),
    profile_counts(odrl, strict, [instrument-354, recipient-149, sender-96]),
    % the assigner is what satisfies it: remove it and the gap appears
    p_with_property_removed(odrl, assigner,
        ( profile_counts(odrl, strict, C2), memberchk(authorization-16, C2) )).

test(profile_seeded_removals_meet_the_floors) :-
    forall(member(P, [provo, org]), profile_floor(P)).

profile_floor(P) :-
    domains(Ds),
    findall(X, ( member(D, Ds), p_requirements(P, D, Rs), member(req(_, Cs, R), Rs),
                 findall(Y, ( member(C, Cs), p_class_properties(P, C, Ps), member(Y, Ps) ), Ys0), sort(Ys0, Ys),
                 p_satisfied(P, strict, R, Ys), member(X, Ys),
                 subtract(Ys, [X], Ys2), \+ p_satisfied(P, strict, R, Ys2) ), X0),
    sort(X0, Props), Props \== [],
    all_p_gaps(P, G0),
    findall(t(TP, NE, NN, Agree),
            ( member(X, Props), expected_p(P, X, Exp),
              p_with_property_removed(P, X, ( all_p_gaps(P, G1), subtract(G1, G0, New),
                                               route_confirms(P, X, Agree) )),
              intersection(Exp, New, I), length(I, TP), length(Exp, NE), length(New, NN) ), Ts),
    aggregate_all(sum(A), member(t(A, _, _, _), Ts), STP),
    aggregate_all(sum(A), member(t(_, A, _, _), Ts), SE),
    aggregate_all(sum(A), member(t(_, _, A, _), Ts), SN),
    forall(member(t(_, _, _, Ag), Ts), Ag == true),
    SE > 0, STP / SE >= 0.95, STP / max(1, SN) >= 0.95.

all_p_gaps(P, Gs) :-
    domains(Ds), findall(D-Ref-R, ( member(D, Ds), p_gaps(P, strict, D, G), member(gap(Ref, R), G) ), G0), sort(G0, Gs).

%  Ground truth by construction: requirements satisfied now and not without X.
expected_p(P, X, Exp) :-
    domains(Ds),
    findall(D-Ref-R, ( member(D, Ds), p_requirements(P, D, Rs), member(req(Ref, Cs, R), Rs),
                       findall(Y, ( member(C, Cs), p_class_properties(P, C, Ps), member(Y, Ps) ), Ys0), sort(Ys0, Ys),
                       p_satisfied(P, strict, R, Ys), subtract(Ys, [X], Ys2), \+ p_satisfied(P, strict, R, Ys2) ), E0),
    sort(E0, Exp).

%  The direct RDF route agrees that X is gone from every requirement class.
route_confirms(P, X, true) :-
    domains(Ds),
    \+ ( member(D, Ds), p_requirements(P, D, Rs), member(req(_, Cs, _), Rs), member(C, Cs),
         p_rdf_route_has(P, C, X, true) ), !.
route_confirms(_, _, false).


% --- Work 7 S2-3: a verified cure (full run: scripts/work7/s2_3_cure.pl) -------

cure_closes_exactly(P, M, C, R) :-
    domains(Ds),
    findall(D-Ref, ( member(D, Ds), p_gaps(P, M, D, G), member(gap(Ref, R), G) ), T0), sort(T0, T),
    findall(D-Ref-X, ( member(D, Ds), p_gaps(P, M, D, G), member(gap(Ref, X), G) ), G0), sort(G0, A0),
    profile_graph_digest(P, H0),
    p_with_cure(P, C, R, findall(D-Ref-X, ( member(D, Ds), p_gaps(P, M, D, G), member(gap(Ref, X), G) ), G1), _),
    profile_graph_digest(P, H1), H0 == H1,
    sort(G1, A1), subtract(A0, A1, Closed), subtract(A1, A0, []),
    findall(D-Ref, member(D-Ref-R, Closed), CT0), sort(CT0, CT), CT == T, T \== [].

test(the_authorisation_cure_closes_exactly_its_gaps_and_leaves_the_vocabulary_unchanged) :-
    cure_closes_exactly(schemaorg, strict, 'https://schema.org/CreateAction', authorization),
    cure_closes_exactly(org, strict, 'http://xmlns.com/foaf/0.1/Agent', decision_authority),
    cure_closes_exactly(provo, strict, 'http://www.w3.org/ns/prov#Activity', sender).


% --- Work 7 S2-4: outcome-space expressibility (full run: scripts/work7/s2_4_outcomes.pl)

test(outcome_audit_second_route_agrees_and_unauthorised_is_unstateable) :-
    forall(member(P, [schemaorg, provo, org, odrl, pplan]),
           forall(outcome_stem(O, _),
                  ( ( states_outcome(P, strict, O, term(_)) -> A = true ; A = false ),
                    rdf_route_states(P, O, B), A == B ))),
    forall(member(P, [schemaorg, provo, org, odrl, pplan]), \+ states_outcome(P, strict, unauthorized, _)),
    with_term_removed(schemaorg, 'RejectAction',
        ( matching_terms(schemaorg, rejected, L), \+ memberchk('RejectAction', L) )),
    matching_terms(schemaorg, rejected, L2), memberchk('RejectAction', L2).

%  Work 7 S2-6 (2026-11-15): the DPV profile. Counts locked after the first run
%  (records/work7/stage2/s2_6_dpv.md); the predictions held.
test(dpv_open_domain_profile_counts_are_locked) :-
    profile_counts(dpv, strict, [authorization-16]),
    profile_counts(dpv, lenient, []),
    profile_counts(dpv_declared, strict, C),
    memberchk(recipient-149, C), memberchk(sender-96, C), memberchk(agent-386, C).

test(dpv_legal_basis_is_what_fills_lenient_authorisation_and_exporter_the_sender) :-
    p_with_property_removed(dpv, hasLegalBasis,
        ( profile_counts(dpv, lenient, C1), C1 == [authorization-16] )),
    p_with_property_removed(dpv, hasDataExporter,
        ( profile_counts(dpv, strict, C2), C2 == [authorization-16, sender-96] )),
    profile_counts(dpv, lenient, []).

:- end_tests(ontology_custody_audit).

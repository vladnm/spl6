% s2_3_cure.pl — Work 7 S2-3: a verified cure for every gap (Track A Stage 2).
%   swipl scripts/work7/s2_3_cure.pl   -> records/work7/stage2/s2_3_cure.tsv (+ summary)
:- use_module('../../src/sempl_paths').
:- use_module(sempl(ontology_custody_audit)).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(library(semweb/rdf11)).

domains(Ds) :- findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds).

all_gaps(P, M, Gs) :-
    domains(Ds),
    findall(g(D, Ref, Cs, R), ( member(D, Ds), p_gaps(P, M, D, G), member(gap(Ref, R), G),
                                 p_requirements(P, D, Rq), memberchk(req(Ref, Cs, R), Rq) ), G0),
    sort(G0, Gs).

%  The cure unit: (class set, role). The property attaches to the first class.
units(Gs, Us) :- findall(Cs-R, member(g(_, _, Cs, R), Gs), U0), sort(U0, Us).

check(P, M, Cs-R, row(P, M, C, R, NT, NClosed, NOther, RouteOn, RouteOff, Same)) :-
    Cs = [C|_],
    all_gaps(P, M, G0),
    include([g(_, _, Cs1, R1)]>>(Cs1 == Cs, R1 == R), G0, Target), length(Target, NT),
    profile_graph_digest(P, D0),
    p_with_cure(P, C, R, ( all_gaps(P, M, G1),
                           cure_property(R, L, _),
                           p_rdf_route_has_any(P, C, L, RouteOn) ), L),
    p_rdf_route_has_any(P, C, L, RouteOff),
    profile_graph_digest(P, D1),
    ( D0 == D1 -> Same = true ; Same = false ),
    subtract(G0, G1, Closed), subtract(G1, G0, Appeared),
    length(Closed, NClosed0),
    ( msort(Closed, X), msort(Target, X) -> NClosed = NClosed0 ; NClosed = mismatch(NClosed0) ),
    subtract(Closed, Target, Extra), append(Extra, Appeared, Other), length(Other, NOther).

%  Second route for a cure property (it lives outside the profile's namespace).
p_rdf_route_has_any(P, C, Local, Bool) :-
    cure_property(_, Local, PI), !,
    (   ( C = A ; rdf_reachable(C, rdfs:subClassOf, A) ),
        ( rdf(PI, 'https://schema.org/domainIncludes', A) ; rdf(PI, rdfs:domain, A) )
    ->  Bool = true ; Bool = false ),
    P = P.

main :-
    findall(Row, ( member(P, [schemaorg, provo, org, pplan, odrl]), member(M, [strict, lenient]),
                   all_gaps(P, M, Gs), units(Gs, Us), member(U, Us), check(P, M, U, Row) ), Rows),
    sempl_path('records/work7/stage2/s2_3_cure.tsv', F),
    setup_call_cleanup(open(F, write, S),
        ( format(S, "profile\tmode\tclass\trole\ttarget_gaps\tclosed\tother_changes\troute_with_cure\troute_after\tgraph_unchanged~n", []),
          forall(member(row(A, B, C, D, E, G, H, I, J, K), Rows),
                 format(S, "~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w~n", [A, B, C, D, E, G, H, I, J, K])) ),
        close(S)),
    length(Rows, N),
    include([row(_, _, _, _, T, T, 0, true, false, true)]>>true, Rows, Ok), length(Ok, NOk),
    format("~w cure units, ~w pass all four acceptance checks~n", [N, NOk]).
:- initialization(main, main).

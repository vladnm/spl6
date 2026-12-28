% s2_6_dpv.pl — Work 7 S2-6: the DPV profile (claim-spec 2026-11-15, "Work 7 step 4").
%   swipl scripts/work7/s2_6_dpv.pl -> records/work7/stage2/s2_6_dpv.md (+ s2_6_dpv_seeded.tsv)
%
% Over the 20 accounting processes:
%   1. gaps by role, strict and lenient, in the open-domain reading (dpv) and the
%      declared-only sensitivity reading (dpv_declared);
%   2. the second route: for every DPV step class and every DPV property, the cache
%      (p_class_properties/3) against the direct RDF query (p_rdf_route_has/4);
%   3. seeded removals: every property that alone fills a requirement is removed in turn
%      (every triple it is the subject of); the gaps it alone filled must appear, and
%      nothing else may change;
%   4. the verified cure (as S2-3) on every gap unit, with the graph digest before and after.
:- use_module('../../src/sempl_paths').
:- use_module(sempl(ontology_custody_audit)).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(library(semweb/rdf11)).
:- use_module(library(readutil)).

domains(Ds) :- findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds).
modes([strict, lenient]).

role_counts(P, M, C) :-
    domains(Ds), findall(R, ( member(D, Ds), p_gaps(P, M, D, G), member(gap(_, R), G) ), Rs0),
    msort(Rs0, Rs), clumped(Rs, C).

gaps(P, M, Gs) :- domains(Ds), findall(D-Ref-R, ( member(D, Ds), p_gaps(P, M, D, G), member(gap(Ref, R), G) ), G0), sort(G0, Gs).

props_of(P, Cs, Ys) :- findall(Y, ( member(C, Cs), p_class_properties(P, C, Ps), member(Y, Ps) ), Ys0), sort(Ys0, Ys).

%  The properties that alone fill some requirement, per mode.
filling(P, M, Props) :-
    domains(Ds),
    findall(X, ( member(D, Ds), p_requirements(P, D, Rs), member(req(_, Cs, R), Rs), props_of(P, Cs, Ys),
                 p_satisfied(P, M, R, Ys), member(X, Ys), subtract(Ys, [X], Ys2), \+ p_satisfied(P, M, R, Ys2) ), X0),
    sort(X0, Props).

expected(P, M, X, Exp) :-
    domains(Ds),
    findall(D-Ref-R, ( member(D, Ds), p_requirements(P, D, Rs), member(req(Ref, Cs, R), Rs), props_of(P, Cs, Ys),
                       p_satisfied(P, M, R, Ys), subtract(Ys, [X], Ys2), \+ p_satisfied(P, M, R, Ys2) ), E0),
    sort(E0, Exp).

seeded(P, Rows) :-
    findall(row(M, X, NE, NN, TP, NGone),
            ( modes(Ms), member(M, Ms), filling(P, M, Xs), gaps(P, M, G0), member(X, Xs), expected(P, M, X, Exp),
              p_with_property_removed(P, X, gaps(P, M, G1)),
              subtract(G1, G0, New), subtract(G0, G1, Gone), length(Gone, NGone),
              intersection(Exp, New, I), length(I, TP), length(Exp, NE), length(New, NN) ), Rows).

%  Second route: every DPV step class x every DPV object or datatype property.
route_check(P, N, Dis) :-
    findall(C, ( member(V, [generate, send, receive, compare, review, activate, approve]),
                 ontology_custody_audit:step_classes(P, V, [C]) ), Cs0), sort(Cs0, Cs),
    findall(L, ( member(T, ['http://www.w3.org/2002/07/owl#ObjectProperty', 'http://www.w3.org/2002/07/owl#DatatypeProperty']),
                 rdf(PI, rdf:type, T), atom(PI), atom_concat('https://w3id.org/dpv/owl#', L, PI) ), Ls0), sort(Ls0, Ls),
    findall(C-L, ( member(C, Cs), member(L, Ls) ), Pairs), length(Pairs, N),
    findall(C-L-Cache-Route, ( member(C-L, Pairs), p_class_properties(P, C, Ps),
                               ( memberchk(L, Ps) -> Cache = true ; Cache = false ),
                               p_rdf_route_has(P, C, L, Route), Cache \== Route ), Dis).

%  Cure units (as S2-3): (class set, role); the property attaches to the first class.
all_gaps(P, M, Gs) :-
    domains(Ds),
    findall(g(D, Ref, Cs, R), ( member(D, Ds), p_gaps(P, M, D, G), member(gap(Ref, R), G),
                                 p_requirements(P, D, Rq), memberchk(req(Ref, Cs, R), Rq) ), G0), sort(G0, Gs).

same_unit(Cs, R, g(_, _, Cs1, R1)) :- Cs1 == Cs, R1 == R.

cure(P, M, Rows) :-
    all_gaps(P, M, G0), findall(Cs-R, member(g(_, _, Cs, R), G0), U0), sort(U0, Us),
    findall(cure(M, C, R, NT, Closed, Other, RouteOn, RouteOff, Same),
            ( member(Cs-R, Us), Cs = [C|_], include(same_unit(Cs, R), G0, Target), length(Target, NT),
              profile_graph_digest(P, D0),
              p_with_cure(P, C, R, ( all_gaps(P, M, G1), cure_property(R, L, PI), route(PI, C, RouteOn) ), L),
              cure_property(R, L, PI), route(PI, C, RouteOff),
              profile_graph_digest(P, D1), ( D0 == D1 -> Same = true ; Same = false ),
              subtract(G0, G1, Cl), subtract(G1, G0, App), length(Cl, Closed),
              subtract(Cl, Target, Extra), append(Extra, App, Oth), length(Oth, Other) ), Rows).

route(PI, C, Bool) :-
    (   ( C = A ; rdf_reachable(C, rdfs:subClassOf, A) ), rdf(PI, 'https://schema.org/domainIncludes', A) -> Bool = true ; Bool = false ).

cure_ok(cure(_, _, _, NT, NT, 0, true, false, true)).

counts_txt(C, T) :- ( C == [] -> T = 'none' ; findall(A, ( member(R-N, C), format(atom(A), "~w ~w", [R, N]) ), As), atomic_list_concat(As, ', ', T) ).

main :-
    forall(member(P, [dpv, dpv_declared]), ontology_custody_audit:ensure_profile(P)),
    findall(P-M-C, ( member(P, [dpv, dpv_declared]), modes(Ms), member(M, Ms), role_counts(P, M, C) ), Counts),
    route_check(dpv, NPairs, Dis), length(Dis, NDis),
    seeded(dpv, SRows),
    findall(R, ( modes(Ms), member(M, Ms), cure(dpv, M, Rs), member(R, Rs) ), CRows),
    sempl_path('records/work7/stage2/s2_6_dpv_seeded.tsv', TF),
    setup_call_cleanup(open(TF, write, S),
        ( format(S, "mode\tproperty\texpected_gaps\tnew_gaps\ttrue_positive\tgaps_gone~n", []),
          forall(member(row(M, X, NE, NN, TP, NG), SRows), format(S, "~w\t~w\t~w\t~w\t~w\t~w~n", [M, X, NE, NN, TP, NG])) ),
        close(S)),
    sempl_path('records/work7/stage2/s2_6_dpv.md', F),
    setup_call_cleanup(open(F, write, O),
      ( format(O, "# S2-6 results: the DPV profile (generated by scripts/work7/s2_6_dpv.pl)~n~n", []),
        format(O, "DPV 2.3 (`data/external/dpv/dpv-owl.ttl`), over the 20 accounting processes.~n~n## 1. Gaps by role~n~n| reading | mode | gaps |~n|---|---|---|~n", []),
        forall(member(P-M-C, Counts), ( counts_txt(C, T), ( P == dpv -> Rd = 'open domains (the profile)' ; Rd = 'declared-only (sensitivity)' ),
                                        format(O, "| ~w | ~w | ~w |~n", [Rd, M, T]) )),
        format(O, "~n## 2. Second route~n~n", []),
        ( NDis =:= 0 -> format(O, "The direct RDF query agrees with the cache on all ~w (step class, property) pairs.~n", [NPairs])
        ; format(O, "**The routes disagree on ~w of ~w pairs:** ~w~n", [NDis, NPairs, Dis]) ),
        length(SRows, NS),
        aggregate_all(sum(E), member(row(_, _, E, _, _, _), SRows), SE),
        aggregate_all(sum(T), member(row(_, _, _, _, T, _), SRows), ST),
        aggregate_all(sum(N), member(row(_, _, _, N, _, _), SRows), SN),
        aggregate_all(sum(G), member(row(_, _, _, _, _, G), SRows), SG),
        format(O, "~n## 3. Seeded removals~n~n~w removals (every property that alone fills a requirement, per mode; every triple it is the subject of). Recall ~w/~w, precision ~w/~w; gaps that disappeared: ~w.~n~n| mode | property | expected | new | true positive |~n|---|---|---|---|---|~n",
               [NS, ST, SE, ST, SN, SG]),
        forall(member(row(M, X, NE, NN, TP, _), SRows), format(O, "| ~w | `~w` | ~w | ~w | ~w |~n", [M, X, NE, NN, TP])),
        length(CRows, NC), include(cure_ok, CRows, Ok), length(Ok, NOk),
        format(O, "~n## 4. Verified cure~n~n**~w of ~w cure units pass all four checks** (every target gap closes; nothing else moves; the second route sees the cure while present and not after; the graph digest is unchanged).~n~n| mode | class | role | target gaps | closed | other moved | route on | route off | digest same |~n|---|---|---|---|---|---|---|---|---|~n", [NOk, NC]),
        forall(member(cure(M, C, R, NT, Cl, Ot, On, Off, Sm), CRows),
               ( ontology_custody_audit:local(C, CL), format(O, "| ~w | ~w | ~w | ~w | ~w | ~w | ~w | ~w | ~w |~n", [M, CL, R, NT, Cl, Ot, On, Off, Sm]) )) ),
      close(O)),
    read_file_to_string(F, Txt, []), write(Txt).
:- initialization(main, main).

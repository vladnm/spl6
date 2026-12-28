% s2_5_sempl_side.pl — Work 7 S2-5, SEMPL's side of the head-to-head benchmark.
%   swipl scripts/work7/s2_5_sempl_side.pl -> records/work7/stage2/benchmark/seeded.tsv
% Every property that fills a role some accounting step needs (strict mode) is removed
% in turn (every attachment triple: p_with_property_removed/3). Ground truth by
% construction: the requirements satisfied now and not without the property. The
% same removals are then applied to the vocabulary files by scripts/work7/s2_5_tools.py.
:- use_module('../../src/sempl_paths').
:- use_module(sempl(ontology_custody_audit)).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(library(semweb/rdf11)).

domains(Ds) :- findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds).

filling(P, Props) :-
    domains(Ds),
    findall(X, ( member(D, Ds), p_requirements(P, D, Rs), member(req(_, Cs, R), Rs),
                 findall(Y, ( member(C, Cs), p_class_properties(P, C, Ps), member(Y, Ps) ), Ys0), sort(Ys0, Ys),
                 p_satisfied(P, strict, R, Ys), member(X, Ys),
                 subtract(Ys, [X], Ys2), \+ p_satisfied(P, strict, R, Ys2) ), X0),
    sort(X0, Props).

gaps(P, Gs) :- domains(Ds), findall(D-Ref-R, ( member(D, Ds), p_gaps(P, strict, D, G), member(gap(Ref, R), G) ), G0), sort(G0, Gs).

expected(P, X, Exp) :-
    domains(Ds),
    findall(D-Ref-R, ( member(D, Ds), p_requirements(P, D, Rs), member(req(Ref, Cs, R), Rs),
                       findall(Y, ( member(C, Cs), p_class_properties(P, C, Ps), member(Y, Ps) ), Ys0), sort(Ys0, Ys),
                       p_satisfied(P, strict, R, Ys), subtract(Ys, [X], Ys2), \+ p_satisfied(P, strict, R, Ys2) ), E0),
    sort(E0, Exp).

main :-
    sempl_path('records/work7/stage2/benchmark/seeded.tsv', F),
    findall(row(P, X, PI, NE, NN, TP),
            ( member(P, [schemaorg, provo, org, odrl]), filling(P, Xs), gaps(P, G0), member(X, Xs),
              ontology_custody_audit:prop_iri(P, X, PI),
              expected(P, X, Exp),
              p_with_property_removed(P, X, gaps(P, G1)), subtract(G1, G0, New),
              intersection(Exp, New, I), length(I, TP), length(Exp, NE), length(New, NN) ), Rows),
    setup_call_cleanup(open(F, write, S),
        ( format(S, "profile\tproperty\tiri\texpected_gaps\tnew_gaps\ttrue_positive~n", []),
          forall(member(row(P, X, PI, NE, NN, TP), Rows), format(S, "~w\t~w\t~w\t~w\t~w\t~w~n", [P, X, PI, NE, NN, TP])) ),
        close(S)),
    length(Rows, N), format("~w seeded removals~n", [N]),
    forall(member(P, [schemaorg, provo, org, odrl]),
           ( aggregate_all(count, member(row(P, _, _, _, _, _), Rows), C),
             aggregate_all(sum(E), member(row(P, _, _, E, _, _), Rows), SE),
             aggregate_all(sum(T), member(row(P, _, _, _, _, T), Rows), ST),
             aggregate_all(sum(Nw), member(row(P, _, _, _, Nw, _), Rows), SN),
             format("~w: ~w removals, recall ~w/~w, precision ~w/~w~n", [P, C, ST, SE, ST, SN]) )).
:- initialization(main, main).

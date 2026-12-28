% s2_4_exploratory.pl — Work 7 S2-4, EXPLORATORY (not pre-registered, written after the
% pre-registered run showed substring false positives: late~related, lost~closes).
% Two changes, reported separately from the pre-registered result:
%   (1) token match: a stem must begin a camelCase / underscore token of the local name;
%   (2) scope: for schema.org, only terms of the Action subtree (Action classes, their
%       properties, ActionStatusType members) — the terms a step can be described with.
%   swipl scripts/work7/s2_4_exploratory.pl -> records/work7/stage2/s2_4_exploratory.md
:- use_module('../../src/sempl_paths').
:- use_module(sempl(ontology_outcome_audit)).
:- use_module(library(semweb/rdf11)).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(process_library_registry), [process_actions/2]).

tokens(L, Ts) :- atom_codes(L, Cs), tok(Cs, [], Ts0), exclude(==(''), Ts0, Ts).
tok([], Acc, [T]) :- reverse(Acc, R), atom_codes(T0, R), downcase_atom(T0, T).
tok([C|Cs], Acc, Ts) :-
    (   C =:= 0'_ -> reverse(Acc, R), atom_codes(T0, R), downcase_atom(T0, T), Ts = [T|Rest], tok(Cs, [], Rest)
    ;   code_type(C, upper), Acc \== [] -> reverse(Acc, R), atom_codes(T0, R), downcase_atom(T0, T), Ts = [T|Rest], tok(Cs, [C], Rest)
    ;   tok(Cs, [C|Acc], Ts) ).

action_scope(schemaorg, S) :- !,
    A = 'https://schema.org/Action',
    (   ( S = A ; rdf_reachable(S, rdfs:subClassOf, A), S \== A )
    ;   rdf(S, 'https://schema.org/domainIncludes', C), ( C = A ; rdf_reachable(C, rdfs:subClassOf, A) )
    ;   rdf(S, rdf:type, 'https://schema.org/ActionStatusType') ).
action_scope(_, _).

match(P, O, Ls) :-
    vocabulary_terms(P, Ts), outcome_stem(O, Stems),
    findall(L, ( member(L-S, Ts), action_scope(P, S), tokens(L, Tk), member(St, Stems),
                 member(T, Tk), sub_atom(T, 0, _, _, St) ), L0), sort(L0, Ls).

main :-
    findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds),
    findall(O, ( member(D, Ds), once(process_actions(D, As)), member(A, As), step_outcomes(As, A, X), member(O, X) ), O0), sort(O0, Os),
    sempl_path('records/work7/stage2/s2_4_exploratory.md', F),
    setup_call_cleanup(open(F, write, S),
      ( format(S, "# S2-4 exploratory: token match, Action scope (NOT pre-registered)~n~n| profile | can state (matching terms) | cannot |~n|---|---|---|~n", []),
        forall(member(P, [schemaorg, provo, org, odrl, pplan]),
               ( findall(O-Ls, ( member(O, Os), match(P, O, Ls), Ls \== [] ), Can),
                 findall(O, ( member(O, Os), \+ memberchk(O-_, Can) ), Cannot),
                 format(S, "| ~w | ~w | ~w |~n", [P, Can, Cannot]) )) ),
      close(S)),
    read_file_to_string(F, T, []), write(T).
:- initialization(main, main).

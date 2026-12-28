% wf_registry.pl — a three-valued reading of an L3 registry lookup (Work 6 S4)
%
% docs/sempl_next_steps.md, "Work 6 declarative tasks S2–S5", S4 (claim-spec 2026-11-15).
% Prolog's \+ G reads "G is not provable" as "G is false". For a registry lookup that is
% right when the registry knows the subject and wrong when it does not: an unregistered
% verb is not "not a receiving verb", it is unknown (well-founded semantics would answer
% `undefined`). This module gives the three-valued answer; it changes no caller. The S4
% audit (scripts/work6/s4_wf_audit.pl) measures where the engine's two-valued answer was
% really `undefined`.
%
% The SUBJECT of a lookup is its first argument (the convention every registry predicate
% the D-3 audit names follows: a verb, an entity, a class, an outcome). A subject is KNOWN
% when it occurs in some fact of an L3 data module (a module loaded from data/).
%
% Exported:
%   wf_registry/2     :Goal, -Value      true | false | undefined
%   known_symbol/1    ?Atom              occurs in an L3 data fact
%   lookup_subject/2  +Goal, -Subject    the first argument, when atomic

:- module(wf_registry, [wf_registry/2, known_symbol/1, lookup_subject/2]).
:- use_module('../sempl_paths').
:- use_module(library(lists)).

:- meta_predicate wf_registry(0, -).

%! wf_registry(:Goal, -Value) is det.
wf_registry(Goal, Value) :-
    (   catch(Goal, _, fail) -> Value = true
    ;   lookup_subject(Goal, S), \+ known_symbol(S) -> Value = undefined
    ;   Value = false
    ).

%! lookup_subject(+Goal, -Subject) is semidet.
lookup_subject(_:G, S) :- !, lookup_subject(G, S).
lookup_subject(G, S) :- compound(G), arg(1, G, S), atomic(S).

:- dynamic symbol_table/1.

%! known_symbol(?Atom) is nondet.
%  The atoms of every fact of every module whose source file is under data/ (computed
%  once, on first use).
known_symbol(A) :- ensure_table, symbol_table(T), ( atom(A) -> memberchk_set(A, T) ; member(A, T) ).

memberchk_set(A, T) :- ord_memberchk(A, T).

ensure_table :- symbol_table(_), !.
ensure_table :-
    sempl_root(Root), atom_concat(Root, '/data/', DataDir),
    findall(A, ( module_property(M, file(F)), atom_concat(DataDir, _, F),
                 current_predicate(M:N/Ar), functor(H, N, Ar),
                 \+ predicate_property(M:H, imported_from(_)),
                 catch(clause(M:H, true), _, fail),
                 term_atoms(H, As), member(A, As) ), A0),
    sort(A0, T), assertz(symbol_table(T)).

term_atoms(T, As) :- findall(A, ( sub_term(X, T), atom(X), A = X ), As).

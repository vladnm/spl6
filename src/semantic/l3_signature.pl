% l3_signature.pl — processes described in L3 coordinates (Phase XVIII / S-3)
%
% docs/sempl_next_steps.md "Phase XVIII — Semantic Top Synergy", S-3. A process is
% described by what the Semantic Top (L3) says about it, not by its names:
%
%   fundamentals   the sequence of fundamental types of its steps
%                  (cnl_ontology:verb_pattern/2: creation, movement, ...)
%   transfers      who hands what to whom, as agent classes
%                  (agent_classes:agent_class/2: individual_person -> system_component)
%   lifecycles     per object, the shape of its life: the fundamentals applied to it,
%                  in order, with the receiving end of a movement marked movement_in
%   conditions     the condition kinds of the outcomes its steps can fail with
%                  (data/outcome_space.pl + data/condition_kinds.pl)
%
% l3_similarity/3 compares two processes in these coordinates; lexical_similarity/3
% compares their names (verbs and objects). A pair close in L3 and far lexically
% is the kind of correspondence analogy can transfer across domains (Phase XVI).
%
% THE L3 DISBURSEMENT CRITERION (replaces V2a's lexical cue, the "payment" name).
% An object O is a sensitive disbursement when:
%   1. a creation step makes O from another object (its source);
%   2. its creator's side sends O outbound to a party P;
%   3. after the send, P does nothing with O but (at most) receive it: custody
%      ends outside;
%   4. the last use of O is the creation of a record R from O, made by the
%      sending side (not by P), and R's last hand-over, if any, is to an agent
%      of class system_component: the life of O ends in a ledger record.
% Money paid OUT fits; a receipt (money IN) does not, because the receiver is the
% one who records it, and an internal payment run does not, because custody does
% not end outside. Read-only; deterministic.
%
% Exported predicates:
%   l3_disbursement_object/3  +Actions, -Object, -Record
%   l3_signature/2            +Process, -Signature   Process = domain(D) | actions(As)
%   l3_similarity/3           +SigA, +SigB, -Score   (0..1)
%   lexical_similarity/3      +ActsA, +ActsB, -Score (0..1)
%   step_fundamental/2        +Action, -Fundamental
%   collapse/2                +Fundamentals, -Shape   (consecutive repeats collapsed)

:- module(l3_signature, [l3_disbursement_object/3, l3_signature/2, l3_similarity/3,
                         lexical_similarity/3, step_fundamental/2, collapse/2]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(sempl(process_model), [object_lifecycle_pattern/3, flatten_process_actions/2]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(outcome_space), [receiving_pattern/1, alternative_outcome/4]).
:- use_module(sempl_data(condition_kinds), [registry_condition_kind/2]).
:- use_module(sempl_data(agent_classes), [agent_class/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs)).

% ===========================================================================
% 1. The disbursement criterion
% ===========================================================================

creation_step(P) :- once(object_lifecycle_pattern(P, creation, _)).
outbound(P) :- verb_pattern(P, movement), \+ receiving_pattern(P).

uses(action(_, _, _, _, O, X, _), U) :- ( O == U ; X == U ).

%! l3_disbursement_object(+Actions, -Object, -Record) is nondet.
l3_disbursement_object(Acts, O, R) :-
    member(action(_, CP, _, _, O, Src, _), Acts), creation_step(CP), Src \== O,
    once(( nth0(KS, Acts, action(_, SP, Y, _, O, P, _)), outbound(SP) )), P \== Y,
    % custody ends with P: after the send, P only receives O (if it records that)
    \+ ( nth0(K2, Acts, A2), K2 > KS, A2 = action(_, P2, P, _, _, _, _),
         uses(A2, O), \+ receiving_pattern(P2) ),
    findall(A, ( member(A, Acts), uses(A, O) ), Us),
    last(Us, action(_, RP, Rec, _, R, O, _)),
    R \== O, creation_step(RP), Rec \== P,
    % the record ends with the organisation's systems: its last hand-over, if
    % any, goes to a system component (a review by a person on the way is fine)
    findall(To, ( member(action(_, MP, _, _, R, To, _), Acts), outbound(MP) ), Tos),
    ( last(Tos, Last) -> agent_class(Last, system_component) ; true ).

% ===========================================================================
% 2. Signatures
% ===========================================================================

%! step_fundamental(+Action, -Fundamental) is det.
%  movement_in for the receiving end; `unregistered` for a verb the ontology lacks.
step_fundamental(action(_, P, _, _, _, _, _), F) :-
    (   receiving_pattern(P) -> F = movement_in
    ;   verb_pattern(P, F0) -> F = F0
    ;   F = unregistered
    ).

%! l3_signature(+Process, -Signature) is det.
%  Signature = l3(fundamentals(Fs), transfers(Ts), lifecycles(Ls), conditions(Cs)).
%  Ts, Ls and Cs are sorted bags (msort): order-free, multiplicity kept.
l3_signature(domain(D), Sig) :- !,
    once(process_actions(D, Acts)), l3_signature(actions(Acts), Sig).
l3_signature(actions(Acts0), l3(fundamentals(Fs), transfers(Ts), lifecycles(Ls), conditions(Cs))) :-
    flatten_process_actions(Acts0, Acts),
    maplist(step_fundamental, Acts, Fs),
    findall(t(CY, CX), ( member(A, Acts), A = action(_, P, Y, _, _, X, _), outbound(P),
                         actor_class(Y, CY), actor_class(X, CX) ), Ts0),
    msort(Ts0, Ts),
    findall(O, member(action(_, _, _, _, O, _, _), Acts), Os0), sort(Os0, Os),
    findall(Shape, ( member(O, Os), lifecycle_shape(Acts, O, Shape) ), Ls0),
    msort(Ls0, Ls),
    findall(K, ( member(A, Acts), step_fundamental(A, F), outcome_key(F, Key),
                 alternative_outcome(Key, _, C, _),
                 ( registry_condition_kind(C, K) -> true ; K = untyped ) ), Cs0),
    msort(Cs0, Cs).

actor_class(A, C) :- ( atom(A), agent_class(A, C0) -> C = C0 ; C = unclassified ).

%  The registry is keyed by fundamental, with the receiving end as movement_in.
outcome_key(F, F).

lifecycle_shape(Acts, O, Shape) :-
    findall(F, ( member(A, Acts), A = action(_, _, _, _, O, _, _), step_fundamental(A, F) ), Fs),
    collapse(Fs, Shape).

%  Consecutive repeats collapse (send, send -> movement), so two lifecycles that
%  differ only in how many hops a hand-over takes have the same shape.
collapse([], []).
collapse([X], [X]) :- !.
collapse([X, X | R], S) :- !, collapse([X | R], S).
collapse([X | R], [X | S]) :- collapse(R, S).

% ===========================================================================
% 3. Similarity
% ===========================================================================

%! l3_similarity(+SigA, +SigB, -Score) is det.
%  Mean of four bag-Jaccard scores: fundamental bigrams, transfers, lifecycle
%  shapes, condition kinds.
l3_similarity(l3(fundamentals(FA), transfers(TA), lifecycles(LA), conditions(CA)),
              l3(fundamentals(FB), transfers(TB), lifecycles(LB), conditions(CB)), S) :-
    bigrams(FA, BA), bigrams(FB, BB),
    maplist(bag_jaccard, [BA-BB, TA-TB, LA-LB, CA-CB], Js),
    sum_list(Js, Sum), S is Sum / 4.

%! lexical_similarity(+ActsA, +ActsB, -Score) is det.
%  Jaccard over the sets of name tokens (verbs, object-name parts).
lexical_similarity(A0, B0, S) :-
    flatten_process_actions(A0, A), flatten_process_actions(B0, B),
    tokens(A, TA), tokens(B, TB),
    intersection(TA, TB, I), union(TA, TB, U), length(I, NI), length(U, NU),
    ( NU =:= 0 -> S = 0 ; S is NI / NU ).

tokens(Acts, Ts) :-
    findall(T, ( member(action(_, V, _, _, O, _, _), Acts),
                 ( T = V ; atom(O), atomic_list_concat(Ps, '_', O), member(T, Ps), T \== '' ) ), Ts0),
    sort(Ts0, Ts).

bigrams([], []) :- !.
bigrams([_], []) :- !.
bigrams([A, B | R], [A-B | G]) :- bigrams([B | R], G).

%  |A ∩ B| / |A ∪ B| on bags (multiset counts).
bag_jaccard(A0-B0, J) :-
    msort(A0, A), msort(B0, B),
    clumped_pairs(A, CA), clumped_pairs(B, CB),
    findall(K, ( member(K-_, CA) ; member(K-_, CB) ), Ks0), sort(Ks0, Ks),
    foldl(bag_acc(CA, CB), Ks, 0-0, I-U),
    ( U =:= 0 -> J = 0 ; J is I / U ).

bag_acc(CA, CB, K, I0-U0, I-U) :-
    ( memberchk(K-NA, CA) -> true ; NA = 0 ),
    ( memberchk(K-NB, CB) -> true ; NB = 0 ),
    I is I0 + min(NA, NB), U is U0 + max(NA, NB).

clumped_pairs(Sorted, Pairs) :- clumped(Sorted, Pairs).

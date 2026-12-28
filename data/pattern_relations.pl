% pattern_relations.pl — declared relations between verb patterns (Work 6 S3)
%
% docs/sempl_next_steps.md, "Work 6 declarative tasks S2–S5", S3 (claim-spec 2026-11-15).
% Relations between verbs, each with its source. This file holds ONLY relations SOURCED
% from facts L3 already declares, so it adds no new knowledge. Authored relations
% (part–whole, spatial, or a causal order nothing in L3 states) are an L3 change and go to
% the human gate before they are added here.
%
%   typically_before(V1, V2, Source)   in declared transitions, V1 is followed by V2 and the
%                                      reverse is never declared
%   enables(V1, V2, Source)            a source-direction movement V1 hands over what a
%                                      receptor movement V2 takes in
%   part_of(V, Composite, Source)      (none sourced; authored only)
%   requires_location(V, L, Source)    (none sourced; authored only)

:- module(pattern_relations, [typically_before/3, enables/3, part_of/3, requires_location/3]).
:- use_module('../src/sempl_paths').
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2, movement_direction/2]).
:- use_module(sempl_data(transition_signatures), [transition_signature/3]).

%  From the transition signatures (data/transition_signatures.pl): a declared transition
%  V1 -> V2 whose reverse is not declared, between two different verbs L3 knows.
typically_before(V1, V2, transition_signature) :-
    transition_signature(V1, V2, _), V1 \== V2,
    verb_pattern(V1, _), verb_pattern(V2, _),
    \+ transition_signature(V2, V1, _).

%  From the movement directions (cnl_ontology): a source movement enables a receptor one.
enables(V1, V2, movement_direction) :-
    verb_pattern(V1, movement), movement_direction(V1, source),
    verb_pattern(V2, movement), movement_direction(V2, receptor).

part_of(_, _, _) :- fail.
requires_location(_, _, _) :- fail.

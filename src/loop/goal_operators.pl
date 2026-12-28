% goal_operators.pl — goal manipulation as named operators (Work 6 S2)
%
% docs/sempl_next_steps.md, "Work 6 declarative tasks S2–S5", S2 (claim-spec 2026-11-15);
% ../AIFramework/9-Work6_SleepOnIt_Directions.md §0B ("the lever is the goal"). Resolution
% never changes; a different outcome comes from a different question. This module names
% the ways a question (a problem definition, problem_definition.pl) can be changed. Each
% operator PROPOSES a revised record; nothing is asserted until adopt/3, and adopt/3 appends
% a version only after the operator's own admission check, which re-derives the claim the
% proposal rests on (the same discipline as revision_gate, Phase XX K2).
%
% Operators (Op), and what admits them:
%   replace_expected(R)   the expected result becomes R. Admitted by revision_gate:
%                         some method must actually produce R (the controller's existing move).
%   open_slot             the expected result becomes `open`: any verified conclusion fills it.
%                         Admitted when the situation has at least one candidate method.
%   relax(C)              constraint C is dropped. Admitted when C excludes a candidate
%                         method that runs bridge-free: the constraint is what blocks it.
%   generalise            the situation becomes a broader one (situation_broader/2). Admitted
%                         when the current situation has no candidate method and the broader
%                         one has at least one.
%   specialise(S2)        the situation becomes a narrower one, S2. Admitted when a candidate
%                         of S2 produces the expected result.
%   revise_declaration(K, F1, F2, GT, Acts)  a contested fact pair is resolved by
%                         assumption_revision:resolve_contradiction/6. Proposal only: the
%                         adoption of an L2/L3 fact stays with the human.
%
% The live methods ontology declares no situation hierarchy (situations are flat). The
% hierarchy generalise/specialise walk is situation_broader/2, a dynamic relation a caller
% declares (the S2 seeds do, as fixtures); proposing a live hierarchy is an L3 decision.
%
% Exported:
%   operator_kind/1         ?Kind
%   propose/4               +Op, +Id, +Version, -Proposal   proposal(Op, Id, Version, NewRecord)
%   admit/3                 +Proposal, +Method, -Verdict    admitted(Why) | refused(Why)
%   adopt/3                 +Proposal, +Method, -Outcome    revised(NewVersion, Why) | refused(Why)
%   situation_broader/2     ?Narrow, ?Broad                 (dynamic)
%   method_excluded/2       +Constraints, +Method           semidet

:- module(goal_operators, [operator_kind/1, propose/4, admit/3, adopt/3, situation_broader/2,
                           method_excluded/2]).
:- use_module('../sempl_paths').
:- use_module(library(lists)).
:- use_module(sempl(problem_definition), [problem_definition_at/3, revise_expected/3, revise_record/3]).
:- use_module(sempl_data(methods_ontology), [method_actions/3, candidate_methods/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(revision_gate), [admit_revision/5]).
:- use_module(sempl(assumption_revision), [resolve_contradiction/6]).

:- dynamic situation_broader/2.

operator_kind(replace_expected). operator_kind(open_slot). operator_kind(relax).
operator_kind(generalise). operator_kind(specialise). operator_kind(revise_declaration).

%! propose(+Op, +Id, +Version, -Proposal) is semidet.
propose(Op, Id, V, proposal(Op, Id, V, New)) :-
    problem_definition_at(Id, V, Old), revised(Op, Old, New).

revised(replace_expected(R), record(S, _, C, P), record(S, expected(R), C, P)).
revised(open_slot, record(S, _, C, P), record(S, expected(open), C, P)).
revised(relax(K), record(S, E, constraints(C), P), record(S, E, constraints(C1), P)) :-
    selectchk(K, C, C1).
revised(generalise, record(situation(S), E, C, P), record(situation(B), E, C, P)) :-
    situation_broader(S, B).
revised(specialise(N), record(situation(S), E, C, P), record(situation(N), E, C, P)) :-
    situation_broader(N, S).
revised(revise_declaration(_, _, _, _, _), R, R).     % the record is unchanged: a fact is revised

%! method_excluded(+Constraints, +Method) is semidet.
method_excluded(C, M) :- memberchk(excluded_method(M), C).

%  A method that runs and repairs bridge-free for subject Id, and what it concludes.
runs_clean(M, Id, Obj) :-
    catch(method_actions(M, Id, Acts), _, fail), repair_process(Acts, R),
    length(Acts, N), length(R, N), last(R, action(_, _, _, _, Obj, _, _)).

%! admit(+Proposal, +Method, -Verdict) is det.
admit(proposal(replace_expected(R), Id, V, _), Method, Verdict) :- !,
    admit_revision(Id, V, Method, R, Verdict).
admit(proposal(open_slot, _, _, record(situation(S), _, _, _)), _, Verdict) :- !,
    candidate_methods(S, Cs),
    ( Cs \== [] -> Verdict = admitted(candidates(S, Cs)) ; Verdict = refused(no_candidates(S)) ).
admit(proposal(relax(K), Id, V, _), _, Verdict) :- !,
    problem_definition_at(Id, V, record(situation(S), _, _, _)),
    (   K = excluded_method(M), candidate_methods(S, Cs), memberchk(M, Cs), runs_clean(M, Id, _)
    ->  Verdict = admitted(blocks_a_clean_method(M))
    ;   Verdict = refused(blocks_nothing(K))
    ).
admit(proposal(generalise, Id, V, record(situation(B), _, _, _)), _, Verdict) :- !,
    problem_definition_at(Id, V, record(situation(S), _, _, _)),
    candidate_methods(S, C0), candidate_methods(B, C1),
    (   C0 == [], C1 \== [] -> Verdict = admitted(broader_has_candidates(B, C1))
    ;   C0 \== [] -> Verdict = refused(situation_has_candidates(S))
    ;   Verdict = refused(broader_has_no_candidates(B))
    ).
admit(proposal(specialise(N), Id, _, record(_, expected(E), _, _)), _, Verdict) :- !,
    candidate_methods(N, Cs),
    (   member(M, Cs), runs_clean(M, Id, E) -> Verdict = admitted(produced_by(M, E))
    ;   Verdict = refused(no_narrower_candidate_produces(E))
    ).
admit(proposal(revise_declaration(K, F1, F2, GT, Acts), _, _, _), _, Verdict) :- !,
    resolve_contradiction(K, F1, F2, GT, Acts, R),
    ( R = resolved(_, _, _) -> Verdict = proposal_only(R) ; Verdict = refused(R) ).

%! adopt(+Proposal, +Method, -Outcome) is det.
%  revise_declaration is never adopted here: the fact revision is the human's.
adopt(P, _, refused(human_decision)) :- P = proposal(revise_declaration(_, _, _, _, _), _, _, _), !.
adopt(P, Method, Outcome) :-
    admit(P, Method, Verdict),
    (   Verdict = admitted(Why)
    ->  P = proposal(Op, Id, _, New),
        (   Op = replace_expected(R) -> revise_expected(Id, R, NV)    % the controller's own move, unchanged
        ;   revise_record(Id, New, NV)
        ),
        Outcome = revised(NV, Why)
    ;   Verdict = refused(Why) -> Outcome = refused(Why)
    ;   Outcome = refused(Verdict)
    ).

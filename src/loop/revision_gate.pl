% revision_gate.pl — the independent gate on a revised problem definition (K2, 2026-11-07)
%
% Phase XX discovery K2 (docs/sempl_next_steps.md, Phase XX status): the attempt
% controller used to revise the question it was answering, with no step by any other
% component — the accounting class layer's self_approval pattern, in the engine's own
% discovery loop. The reviewer judged it real and asked for the fix.
%
% The controller now PROPOSES a revision; this gate decides. It does not take the
% controller's word for what the method produced: from the problem's situation and the
% method's OWN declaration (methods_ontology for a registered method, the
% method_construction store for a constructed one) it re-derives, through the repair
% engine, what the method concludes for this subject, and admits the revised
% expectation only if it is exactly that object and the derivation is bridge-free.
% Every decision is recorded with its evidence; a refusal is recorded too.
%
% Scope, stated: the gate is independent of the CONTROLLER's reasoning (classification,
% routing, its claimed result), not of the engine — it uses the same declarations and
% the same repair. Problem definitions are working state; no corpus fact moves.
%
% Exported predicates:
%   admit_revision/5           +Id, +Version, +Method, +Proposed, -Verdict
%                              Verdict = admitted(produced_by(Method, Obj)) | refused(Reason)
%   revision_decision/4        ?Id, ?FromVersion, ?Proposed, ?Verdict   (the record)
%   reset_revision_decisions/0

:- module(revision_gate, [admit_revision/5, revision_decision/4, reset_revision_decisions/0]).
:- use_module('../sempl_paths').

:- use_module(sempl(problem_definition), [problem_definition_at/3]).
:- use_module(sempl_data(methods_ontology), [method_actions/3]).
:- use_module(sempl(method_construction), [constructed_method/4, sandbox_verify_skeleton/5,
                                    situation_conclusion/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(library(lists)).

:- dynamic revision_decision/4.

reset_revision_decisions :- retractall(revision_decision(_, _, _, _)).

%! admit_revision(+Id, +Version, +Method, +Proposed, -Verdict) is det.
admit_revision(Id, Version, Method, Proposed, Verdict) :-
    (   \+ problem_definition_at(Id, Version, _)
    ->  Verdict = refused(unknown_problem(Id, Version))
    ;   problem_definition_at(Id, Version, record(situation(S), _, _, _)),
        (   derive_conclusion(Id, S, Method, Obj)
        ->  (   Obj == Proposed
            ->  Verdict = admitted(produced_by(Method, Obj))
            ;   Verdict = refused(not_what_the_method_produces(Method, Obj))
            )
        ;   Verdict = refused(no_derivation(Method))
        )
    ),
    assertz(revision_decision(Id, Version, Proposed, Verdict)).

%  What Method concludes for subject Id, derived from its declaration.
derive_conclusion(Id, S, Method, Obj) :-
    constructed_method(Method, S, Skeleton, _), !,
    situation_conclusion(S, Tag),
    sandbox_verify_skeleton(S, Id, Skeleton, Tag, verified(actions(R))),
    last(R, action(_, _, _, _, Obj, _, _)).
derive_conclusion(Id, _S, Method, Obj) :-
    catch(method_actions(Method, Id, Acts), _, fail),
    repair_process(Acts, R),
    length(Acts, N), length(R, N),
    last(R, action(_, _, _, _, Obj, _, _)).

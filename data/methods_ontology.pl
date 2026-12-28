% methods_ontology.pl
%
% Discovery Phase — D8: methods ontology (method-as-instrument). A method is a
% *process constructor*: it carries a chain of canonical SEMPL pattern verbs and
% expands into an action/7 sub-chain that the engine can order and repair like any
% other process. This extends the D3 instrument idea — where D3 made the Tool slot
% a first-class wielded instrument, D8 makes a *method* a first-class reasoning
% instrument that produces process structure.
%
% Source of method skeletons:
%   * analogy is encoded END-TO-END here (the D8 headline; the D10 Aristarchus
%     rederivation drives it), and
%   * the five thought-experiment moves catalogued in D9
%     (data/problem_solving_ontology.pl: idealization, limiting_case,
%     counterfactual, symmetry, elimination) are imported via te_feeds/3 +
%     te_method_skeleton/3 and given a generic expansion.
%
% Complexity control (D6): only methods exercised by a case study or benchmark are
% included — analogy / symmetry / elimination are needed by D10; the other three
% were surfaced by D9. No new verbs are minted: every verb in every expansion is a
% real cnl_ontology verb_pattern/2 (a method that ever needs a new verb routes
% through the D1 verb-naming signal, not hand-authoring here).
%
% Process variability (ties to D2): several candidate methods may apply to the
% same situation (candidate_methods/2). Each candidate is a *hypothesis* — a
% method attempt the D2 sandbox verifies before adoption.
%
% Discovery Driver hook: a method chosen but missing a step is exactly where a
% dynamic LLM question would be formulated. incomplete_method_expansion/3 models a
% method whose input producer is absent; the engine's repair surfaces the missing
% step, and driver_question/3 turns it into the precise question to ask. D2's
% verify-before-adopt loop then gates the returned chain — so later Driver work is
% incremental rather than a rewrite.
%
% This is a pure knowledge module (no engine dependency); it builds action/7 terms
% structurally. Repair/ordering validation lives in tests/test_methods_ontology.pl.

:- module(methods_ontology, [
    method/3,
    method_skeleton/2,
    method_actions/3,
    method_verbs/2,
    method_for_situation/2,
    candidate_methods/2,
    method_maturity/2,
    method_composition/2,
    composite_methods/1,
    max_composition_depth/1,
    incomplete_method_expansion/3,
    driver_question/3,
    all_methods/1
]).

:- use_module(library(lists)).
:- use_module('problem_solving_ontology', [te_feeds/3, te_method_skeleton/3]).

% ===========================================================================
% 1. Method registry
% ===========================================================================

%! method(?Id:atom, ?Situation:atom, ?Description:atom) is nondet.
%  Each method names the situation it addresses and what it does.
method(analogy, structural_transfer,
    'Map the structure of a known source case onto a new target case and transfer the inference.').
method(symmetry, invariance_check,
    'Apply a transformation and assert the outcome is unchanged; a detected change refutes the assumed symmetry.').
method(elimination, rule_out_alternatives,
    'Enumerate the alternatives, refute all but one, and adopt the survivor.').
method(idealization, simplify_problem,
    'Strip the situation to its essential entities and observe what must still hold.').
method(limiting_case, push_to_extreme,
    'Drive a parameter to an extreme and read off the limiting behaviour.').
method(counterfactual, test_dependency,
    'Negate one fact and propagate the consequences to test what depends on it.').

%! all_methods(-Ids:list) is det.
all_methods(Ids) :-
    findall(Id, method(Id, _, _), Raw),
    sort(Raw, Ids).

%! method_maturity(?Id:atom, ?Maturity:atom) is nondet.
%  end_to_end = hand-encoded rich expansion; skeleton = generic expansion of a
%  D9 verb skeleton (complexity-controlled: promoted to end_to_end only when a
%  case study demands the richer structure).
method_maturity(analogy, end_to_end).
method_maturity(symmetry, skeleton).
method_maturity(elimination, skeleton).
method_maturity(idealization, skeleton).
method_maturity(limiting_case, skeleton).
method_maturity(counterfactual, skeleton).

% ===========================================================================
% 1b. Method composition (FE-3) — a method that references other methods
% ===========================================================================
% A COMPOSITE method is a process constructor over sub-methods: it runs its
% sub-methods in sequence, threading each sub-method's terminal object into the
% next as that sub-method's starting input, so the whole composition expands into
% ONE connected action/7 sub-chain the engine orders and repairs like any other
% process. This is the "action" face of active inference: the engine builds larger
% process structure to bring about a result. No new verbs are minted (a composite
% only reuses its sub-methods' verbs) and expansion is bounded so a cyclic or
% deeply-nested composition terminates rather than looping.
%
% method_composition/2 is dynamic so a Driver (or a test) may register a composite
% at runtime; the base registry seeds two: a flat pair and a one-level nesting.

:- dynamic method_composition/2.

%! method_composition(?Composite:atom, ?SubMethods:list) is nondet.
method_composition(analogy_then_elimination, [analogy, elimination]).
method_composition(deep_reasoning,           [analogy_then_elimination, symmetry]).

%! composite_methods(-Ids:list) is det.
composite_methods(Ids) :-
    findall(C, method_composition(C, _), Raw),
    sort(Raw, Ids).

%! max_composition_depth(-Depth:int) is det.
%  The nesting bound. Expansion beyond this depth fails (terminates) rather than
%  looping, so a cyclic composition can never hang the expander.
max_composition_depth(3).

% ===========================================================================
% 2. Method skeletons (verb chains)
% ===========================================================================

%! method_skeleton(?Id:atom, ?VerbChain:list) is nondet.
%  The ordered pattern-verb chain a method links. analogy is native to D8; the
%  rest are pulled from D9's te_method_skeleton via te_feeds(Move, d8, Id).
method_skeleton(analogy, [compare, detect, review]).
method_skeleton(Id, Chain) :-
    te_feeds(Move, d8, Id),
    te_method_skeleton(Move, Chain, _).

%! method_verbs(+Id:atom, -Verbs:list) is det.
%  The distinct verbs a method uses across its full expansion (skeleton + the
%  generate/detect producers the expansion introduces).
method_verbs(Id, Verbs) :-
    method_actions(Id, probe, Actions),
    findall(V, member(action(_, V, _, _, _, _, _), Actions), Vs),
    sort(Vs, Verbs).

% ===========================================================================
% 3. Method as process constructor — expansion to action/7
% ===========================================================================

%! method_actions(+Id:atom, +Subject:atom, -Actions:list) is det.
%  Expand a method instance (named by Subject) into a well-ordered action/7
%  sub-chain. Objects are Subject-prefixed so distinct instances do not collide.
%  Every chain is authored so repair inserts zero bridges (each consumed object is
%  produced upstream by a creation verb: generate, or detect which is a
%  creation-stage pattern).

% analogy — end-to-end: recall a source case, frame the target, align them,
% detect the correspondence, check it against the target, transfer the inference.
method_actions(Composite, Subject, Actions) :-
    method_composition(Composite, _),
    !,
    expand_composite(Composite, Subject, 1, Actions).
method_actions(analogy, Subject, Actions) :-
    !,
    obj(Subject, reasoner,      R),
    obj(Subject, source_case,   SC),
    obj(Subject, target_case,   TC),
    obj(Subject, correspondence, CO),
    obj(Subject, inference,     INF),
    mid(Subject, 1, I1), mid(Subject, 2, I2), mid(Subject, 3, I3),
    mid(Subject, 4, I4), mid(Subject, 5, I5), mid(Subject, 6, I6),
    Actions = [
        action(I1, generate, R, R, SC,  R,  'source_case:recalled'),
        action(I2, generate, R, R, TC,  R,  'target_case:framed'),
        action(I3, compare,  R, R, SC,  TC, 'cases:aligned'),
        action(I4, detect,   R, R, CO,  SC, 'correspondence:found'),
        action(I5, review,   R, R, CO,  TC, 'mapping:checked_against_target'),
        action(I6, generate, R, R, INF, CO, 'inference:transferred')
    ].

% generic — for the D9 thought-experiment skeletons: generate a premise, thread
% the skeleton verbs over it (a creation verb spawns a fresh intermediate object),
% then generate the conclusion from the final working object.
method_actions(Id, Subject, Actions) :-
    Id \== analogy,
    method_skeleton(Id, Skeleton),
    obj(Subject, reasoner, R),
    obj(Subject, premise,  Premise),
    obj(Subject, conclusion, Concl),
    mid(Subject, 1, I1),
    First = action(I1, generate, R, R, Premise, R, 'premise:established'),
    expand_skeleton(Skeleton, R, Subject, Premise, 2, Final, Mid),
    mid(Subject, last, ILast),
    Last = action(ILast, generate, R, R, Concl, Final, 'conclusion:derived'),
    append([First | Mid], [Last], Actions).

%! expand_skeleton(+Verbs, +R, +Subject, +Cur0, +Seq0, -CurOut, -Actions) is det.
expand_skeleton([], _R, _Subject, Cur, _Seq, Cur, []).
expand_skeleton([V | Vs], R, Subject, Cur0, Seq0, CurOut, [A | As]) :-
    mid(Subject, Seq0, Id),
    (   creation_verb(V)
    ->  obj(Subject, V, NewObj),
        A = action(Id, V, R, R, NewObj, Cur0, 'intermediate:produced'),
        Cur1 = NewObj
    ;   A = action(Id, V, R, R, Cur0, Cur0, 'working_object:processed'),
        Cur1 = Cur0
    ),
    Seq1 is Seq0 + 1,
    expand_skeleton(Vs, R, Subject, Cur1, Seq1, CurOut, As).

%! creation_verb(+V:atom) is semidet.
%  The two creation-stage verbs that can appear in a method skeleton and so
%  introduce a fresh object rather than consume the working one.
creation_verb(detect).
creation_verb(generate).

obj(Subject, Tag, O) :- atomic_list_concat([Subject, '_', Tag], O).
mid(Subject, Seq, Id) :- atomic_list_concat([Subject, '_m', Seq], Id).

% ===========================================================================
% 3b. Composite expansion (FE-3) — bounded, terminating, bridge-free
% ===========================================================================

%! expand_composite(+Composite, +Subject, +Depth, -Actions) is semidet.
%  Expand a composite by expanding each sub-method (with a distinct subject) and
%  threading the previous sub-method's terminal object into the next sub-method's
%  first (generate) step, so the whole chain is connected and repairs bridge-free.
%  Fails (rather than looping) once Depth exceeds max_composition_depth/1.
expand_composite(Composite, Subject, Depth, Actions) :-
    max_composition_depth(Max),
    Depth =< Max,
    method_composition(Composite, Subs),
    Subs \== [],
    compose_subs(Subs, 1, Subject, Depth, none, Actions).

%! compose_subs(+Subs, +I, +Subject, +Depth, +PrevTerminal, -Actions) is semidet.
compose_subs([], _, _, _, _, []).
compose_subs([Sub | Rest], I, Subject, Depth, Prev, Actions) :-
    atomic_list_concat([Subject, '_s', I], SubSubject),
    expand_sub(Sub, SubSubject, Depth, SubActions0),
    ( Prev == none -> SubActions = SubActions0
    ; thread_input(SubActions0, Prev, SubActions) ),
    terminal_object(SubActions, Terminal),
    I1 is I + 1,
    compose_subs(Rest, I1, Subject, Depth, Terminal, RestActions),
    append(SubActions, RestActions, Actions).

%! expand_sub(+Sub, +SubSubject, +Depth, -Actions) is semidet.
%  A sub that is itself composite recurses at Depth+1 (bounded); a base method
%  expands through method_actions/3 (whose composite clause fails for base ids).
expand_sub(Sub, SubSubject, Depth, Actions) :-
    ( method_composition(Sub, _)
    ->  Depth1 is Depth + 1,
        expand_composite(Sub, SubSubject, Depth1, Actions)
    ;   method_actions(Sub, SubSubject, Actions) ).

%! thread_input(+Actions, +Prev, -Actions2) is semidet.
%  Rewrite the first (generate) step's Aux holder to the previous sub-method's
%  terminal object, creating the dataflow hand-off between sub-methods.
thread_input([action(Id, generate, Ac, To, Ob, _Aux, Res) | Rest], Prev,
             [action(Id, generate, Ac, To, Ob, Prev, Res) | Rest]).

%! terminal_object(+Actions, -Object) is det.  The last action's produced object.
terminal_object(Actions, Object) :-
    last(Actions, action(_, _, _, _, Object, _, _)).

% ===========================================================================
% 4. Process variability (ties to D2: each candidate is a hypothesis)
% ===========================================================================

%! method_for_situation(?Situation:atom, ?Method:atom) is nondet.
%  Several methods may address the same situation — the competing hypotheses the
%  D2 sandbox arbitrates between.
method_for_situation(explain_observation, analogy).
method_for_situation(explain_observation, elimination).
method_for_situation(test_dependency, counterfactual).
method_for_situation(test_dependency, limiting_case).
method_for_situation(check_robustness, symmetry).
method_for_situation(simplify_problem, idealization).
% FE-3: a composite method offered for its own situation, so the Driver's DD7
% orchestration can SELECT a composite (candidate_methods/2) without changing the
% base-method situations the earlier tests pin down.
method_for_situation(explain_and_confirm, analogy_then_elimination).

%! candidate_methods(+Situation:atom, -Methods:list) is det.
%  The set of candidate methods (hypotheses) for a situation, each to be verified
%  before adoption.
candidate_methods(Situation, Methods) :-
    findall(M, method_for_situation(Situation, M), Ms),
    sort(Ms, Methods).

% ===========================================================================
% 5. Discovery Driver hook — "method chosen but missing a step"
% ===========================================================================

%! incomplete_method_expansion(+Id:atom, +Subject:atom, -Partial:list) is det.
%  A method instance whose input PRODUCER is absent: the analogy chain with the
%  step that generates the source_case removed. The source_case is still consumed
%  (compared) downstream, so the engine's repair must synthesise the missing
%  producer — that synthesised bridge is the "missing step" a Driver would resolve
%  by querying an LLM (then verifying via the D2 sandbox before adoption).
incomplete_method_expansion(analogy, Subject, Partial) :-
    method_actions(analogy, Subject, Full),
    obj(Subject, source_case, SC),
    exclude([action(_, generate, _, _, O, _, _)]>>(O == SC), Full, Partial).

%! driver_question(+Method:atom, +MissingStep, -Question:atom) is det.
%  Formulate the precise question a Discovery Driver would put to an LLM for a
%  method that is missing a step. MissingStep = step(Verb, Object): the consumer
%  Verb that needs Object, with no upstream producer.
driver_question(Method, step(Verb, Object), Question) :-
    format(atom(Question),
        'Method ~w cannot proceed: step ~w needs ~w but no upstream action produces it. Which action should generate ~w?',
        [Method, Verb, Object, Object]).

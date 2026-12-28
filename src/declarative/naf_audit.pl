% naf_audit.pl — what does each negation-as-failure in the engine assume? (Phase XIX / D-3)
%
% docs/sempl_next_steps.md "Phase XIX — Declarative Discovery Core", D-3. Prolog's
% \+ G reads "G is not provable" as "G is false". In code that is often harmless
% (a value is not yet in a visited set); in a domain it is an assumption: "the
% process declares no such step, so it does not happen". This audit finds every
% \+ site in src/ by reading the source text (the negated goal taken by balanced
% brackets, across lines), classifies it, and gives each class a one-line reason:
%
%   convenience           about the computation, not the domain: membership in a
%                         collection the code built, a term or type test, control
%   closed_world_process  the negated goal names a step (action/7): "a step the
%                         process does not declare is taken not to happen"
%   closed_world_registry the negated goal is an L3 registry lookup: "a verb or
%                         pattern the registry does not list lacks the property"
%                         — a THREE-VALUED CANDIDATE: an unregistered verb is
%                         unknown, not false (well-founded semantics would answer
%                         `undefined`; the engine reports `unregistered` instead
%                         where it matters, e.g. l3_signature:step_fundamental/2)
%   closed_world_declared the negated goal is an authored L2 declaration (step
%                         order, object order, location)
%   derived_absence       the negated goal is a conclusion the engine derives from
%                         the declared process (no recovery before use, no custody)
%
% Every domain class is JUSTIFIED, not declared: SEMPL reads a declared process
% under the closed-world assumption by design — every gap it reports is an absence
% relative to the declarations (the D-1 integrity note). The audit changes no code.
%
% Exported predicates:
%   naf_sites/1        -Sites   [site(File, Line, Functor, Class, Reason)]
%   naf_summary/1      -Summary [Class-Count]

:- module(naf_audit, [naf_sites/1, naf_summary/1, naf_class/3]).
:- use_module('../sempl_paths').

:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- use_module(library(filesex), [directory_file_path/3]).

%! naf_sites(-Sites) is det.
naf_sites(Sites) :-
    src_files(Ps),
    findall(S, ( member(P, Ps), file_base_name(P, F), file_sites(F, P, S) ), Sites).

%  Every engine source file, ordered by base name: src/*.pl, src/<layer>/*.pl, and the
%  included sections of a split module (src/<layer>/<module>/*.pl).
src_files(Ps) :-
    findall(P, ( member(G, ['src/*.pl', 'src/*/*.pl', 'src/*/*/*.pl']),
                 sempl_path(G, AG), expand_file_name(AG, Gs), member(P, Gs) ), Ps0),
    map_list_to_pairs(file_base_name, Ps0, Keyed), keysort(Keyed, Sorted),
    pairs_values(Sorted, Ps).

file_sites(Name, Path, site(Name, Line, Functor, Class, Reason)) :-
    read_file_to_codes(Path, Cs, []),
    site_offsets(Cs, 0, 1, Offs),
    member(off(Pos, Line), Offs),
    length(Pre, Pos), append(Pre, [0'\\, 0'+ | Rest], Cs),
    \+ in_comment(Pre), \+ in_quoted(Pre),
    negated_goal(Rest, Goal),
    goal_functor(Goal, Functor),
    naf_class(Functor, Goal, Class),
    class_reason(Class, Reason).

%  Positions of "\+" with their line numbers.
site_offsets([], _, _, []).
site_offsets([0'\n | T], P, L, R) :- !, P1 is P + 1, L1 is L + 1, site_offsets(T, P1, L1, R).
site_offsets([0'\\, 0'+ | T], P, L, [off(P, L) | R]) :- !, P2 is P + 2, site_offsets(T, P2, L, R).
site_offsets([_ | T], P, L, R) :- P1 is P + 1, site_offsets(T, P1, L, R).

%  A % on the same line before the site (outside quotes) makes it a comment.
in_comment(Pre) :-
    line_tail(Pre, Line), strip_quoted(Line, Code), memberchk(0'%, Code).
in_quoted(Pre) :-
    line_tail(Pre, Line), include(==(39), Line, Qs), length(Qs, N), N mod 2 =:= 1.

line_tail(Pre, Line) :-
    reverse(Pre, R), ( append(RL, [0'\n | _], R) -> true ; RL = R ), reverse(RL, Line).

strip_quoted([], []).
strip_quoted([39 | T], R) :- !, ( append(_, [39 | T2], T) -> strip_quoted(T2, R) ; R = [] ).
strip_quoted([C | T], [C | R]) :- strip_quoted(T, R).

%  The negated goal: a bracketed group, or an identifier with its argument brackets.
negated_goal(Cs0, Goal) :-
    skip_ws(Cs0, Cs),
    (   Cs = [0'( | _] -> balanced(Cs, 0, G)
    ;   ident(Cs, Id, After), ( After = [0'( | _] -> balanced(After, 0, Args) ; Args = [] ), append(Id, Args, G)
    ),
    atom_codes(Goal, G).

skip_ws([C | T], R) :- code_type(C, space), !, skip_ws(T, R).
skip_ws(Cs, Cs).

ident([C | T], [C | Id], After) :- ( code_type(C, csym) ; C == 0': ), !, ident(T, Id, After).
ident(Cs, [], Cs).

balanced([], _, []).
balanced([0'( | T], D, [0'( | G]) :- !, D1 is D + 1, balanced(T, D1, G).
balanced([0') | T], D, [0') | G]) :- !, D1 is D - 1, ( D1 =:= 0 -> G = [] ; balanced(T, D1, G) ).
balanced([C | T], D, [C | G]) :- balanced(T, D, G).

%  The first identifier in the goal, module qualifier dropped.
goal_functor(Goal, F) :-
    atom_codes(Goal, Cs), exclude([C]>>memberchk(C, `( \n\t`), Cs, _),
    first_ident(Cs, Id), atom_codes(F0, Id),
    ( atomic_list_concat([_, F], ':', F0) -> true ; F = F0 ).

first_ident(Cs, Id) :- append(_, [C | T], Cs), code_type(C, alpha), !, ident([C | T], Id0, _),
    exclude(==(0':), Id0, _), Id = Id0.

% ===========================================================================
% The classification table (every negated predicate in src/ appears here)
% ===========================================================================

%! naf_class(+Functor, +GoalText, -Class) is det.
naf_class(_, Goal, closed_world_process) :- names_a_step(Goal), !.
naf_class(F, Goal, C) :- memberchk(F, [member, memberchk]), !, membership_class(Goal, C).
naf_class(F, _, C) :- naf_table(F, C), !.
naf_class(_, _, unclassified).

registry(receiving_pattern). registry(verb_pattern). registry(object_lifecycle_pattern).
registry(workflow_gate_pattern). registry(pre_gate_pattern). registry(intake_pattern).
registry(transition_signature). registry(transition_signature_for_actions).
registry(signature_fundamental_pair). registry(agent_class). registry(known_verb).
registry(decision_gate_mode). registry(condition_kind). registry(handling_class).
registry(entity_type). registry(flow_node_type). registry(outbound).
registry(object_context_kind). registry(has_informational_context_evidence).
% P15-G (2026-11-07): an external vocabulary is read as a registry — a property it
% does not list is taken to be absent
registry(satisfied). registry(p_satisfied).
% Work 7 B2 (2026-11-11): the slot-type declarations are L3 registries
registry(party_class). registry(instrument_class). registry(agent_class_type). registry(first_use_verb).
registry(first_use).   % T9 revision (2026-11-11): reads first_use_verb and the lifecycle layer
registry(known_symbol).   % Work 6 S4: "occurs in no L3 data fact" defines the three-valued boundary itself

declared(effective_object_sequence). declared(effective_step_precedes). declared(location).
declared(problem_definition). declared(problem_definition_at). declared(available_process).   % K2 gate: an unrecorded version
declared(typed).   % Work 7 B2: an entity with no declared class (T6 reports it)
declared(result_names). declared(acts_for).   % Work 7 2026-11-12: declared conventions and principals
declared(has_declared_domain).   % Work 7 S2-6: a property the vocabulary (DPV) declares no domain for applies to any class

derived(recovered_workflow_gate_before_use). derived(infer_gate_recovery_owner).
derived(held_before). derived(possession_present). derived(within_coverage).
derived(latest_workflow_gate_state). derived(workflow_gate_violation).
derived(unsatisfiable_workflow_gate_conflict). derived(ordering_constraint_violation).
derived(missing_slotflow_transition). derived(object_has_creation_action).
derived(has_approval_control). derived(disbursement_object). derived(ledger_record).
derived(causal_link). derived(fate). derived(same_traceable_object).
derived(shared_in_all_processes). derived(handles).
derived(party).   % P15-G: X is not an actor of any declared step
derived(counterpart_ok).   % Work 7 B2: no accepted counterpart form for a movement

convenience(memberchk). convenience(member). convenience(nth0). convenience(nth1).
convenience(sub_atom). convenience(sub_string). convenience(atom). convenience(is_list).
convenience(integer). convenience(append). convenience(catch). convenience(blank).
convenience(top_index). convenience(passes). convenience(made_progress). convenience(valid_pair).
convenience(well_formed_action_shape). convenience(well_specified_action).
convenience(real_ids_control_action). convenience(primary_is_original_plus_checks).
convenience(goal_step_known). convenience(find_action). convenience(suffix).
convenience(is_person_name). convenience(important_preposition). convenience(ignorable).
convenience(in_comment). convenience(in_quoted). convenience(var). convenience(ground).
convenience(exists_file). convenience(true). convenience(fail).
convenience(accounting2_variant).   % a naming filter over domain names, not a domain claim
convenience(char_type). convenience(code_type).
convenience(self_model).      % Phase XX: a filter over domain names
convenience(rdf_is_bnode).    % P15-G: an RDF term test
convenience(is_dict). convenience(get_dict). convenience(operation).
convenience(predicate_property).   % Work 6 S4: a term test over the loaded program   % api.pl: request checks

naf_table(F, closed_world_registry) :- registry(F).
naf_table(F, closed_world_declared) :- declared(F).
naf_table(F, derived_absence) :- derived(F).
naf_table(F, convenience) :- convenience(F).
naf_table(accounting, derived_absence).      % accounting2_variant/accounting_domain
naf_table(D, convenience) :- atom_length(D, 1).   % a variable call, e.g. \+ G

%  The goal mentions an action/7 term (not merely a name ending in "action").
names_a_step(Goal) :-
    sub_atom(Goal, B, _, _, 'action('),
    (   B =:= 0 -> true
    ;   B1 is B - 1, sub_atom(Goal, B1, 1, _, Ch), \+ char_type(Ch, csym)
    ), !.

%  A membership test is about the domain or the computation depending on the
%  COLLECTION it searches, which the predicate name cannot tell: classified by the
%  collection variable's name (the codebase names process-derived collections
%  consistently). A heuristic — its accuracy is measured on a labelled sample.
membership_class(Goal, C) :-
    atom_codes(Goal, Cs), collection_var(Cs, V),
    (   process_collection(V) -> C = closed_world_process
    ;   registry_collection(V) -> C = closed_world_registry
    ;   C = convenience
    ), !.
membership_class(_, convenience).

%  The last top-level argument of the (first) member/memberchk call in the goal.
collection_var(Cs, V) :-
    append(_, [0'm, 0'e, 0'm, 0'b, 0'e, 0'r | T0], Cs),
    ( append(`chk`, T1, T0) -> true ; T1 = T0 ), T1 = [0'( | _],
    balanced(T1, 0, Args), append(Inner, [0')], Args), Inner = [0'( | In],
    last_arg(In, 0, [], Last), exclude([C]>>code_type(C, space), Last, L1),
    L1 = [F | _], code_type(F, upper), atom_codes(V, L1), !.

last_arg([], _, Acc, Arg) :- reverse(Acc, Arg).
last_arg([0', | T], 0, _, Arg) :- !, last_arg(T, 0, [], Arg).
last_arg([C | T], D, Acc, Arg) :-
    ( memberchk(C, `([`) -> D1 is D + 1 ; memberchk(C, `)]`) -> D1 is D - 1 ; D1 = D ),
    last_arg(T, D1, [C | Acc], Arg).

process_collection(V) :- memberchk(V, ['Ids', 'Handled', 'Own', 'Hs', 'Verbs', 'Produced', 'Actors',
    'Transfers', 'Shapes', 'Run', 'Repaired', 'Recv', 'Os', 'OriginalIds', 'NotRun', 'Initiators',
    'Executed', 'ArmIds', 'As', 'Acts', 'Edges', 'Nodes', 'Funds', 'Memory',
    'Primary', 'States', 'Steps', 'Objects', 'Exec', 'Before', 'Arms']).
registry_collection(V) :- memberchk(V, ['Typing', 'Kinds', 'Conds', 'Registry', 'Patterns', 'Descs', 'RegistryEntries']).

class_reason(convenience, 'about the computation (a collection the code built, a term test, control), not the domain').
class_reason(closed_world_process, 'a step the process does not declare is taken not to happen (closed world over the declared process)').
class_reason(closed_world_registry, 'a verb or pattern the L3 registry does not list lacks the property (three-valued candidate: unknown, not false)').
class_reason(closed_world_declared, 'an order or location the L2 declarations do not state is taken not to hold').
class_reason(derived_absence, 'a conclusion derived from the declared process is absent (closed world, composed)').
class_reason(unclassified, 'NOT CLASSIFIED: add the predicate to the table').

%! naf_summary(-Summary) is det.
naf_summary(Summary) :-
    naf_sites(Ss),
    findall(C, member(site(_, _, _, C, _), Ss), Cs0), msort(Cs0, Cs), clumped(Cs, Summary).

% revision.pl — LLM revision of source processes, blind to the judge (follow-up 3)
%
% docs/sempl_next_steps.md "Revised source processes (follow-up 3)", pre-registered
% 2026-10-17. The generator revises each accounting process from a GENERIC brief
% (never the judge's comments); SEMPL validates every revision strictly and the
% medoid of the valid runs is kept. Revisions are workspace copies
% (examples/accounting_revised/), never written to process_library/.
%
% Exported predicates:
%   revision_prompt/3     +Domain, +Actions, -Prompt
%   parse_revision/4      +Reply, -Actions, -Entities, -Diagnostics
%   validate_revision/3   +Actions, +Entities, -Verdict      valid | invalid(Why)
%   medoid/2              +ValidRuns, -Selected                (Run-Actions pairs)

:- module(revision, [revision_prompt/3, parse_revision/4, validate_revision/3, medoid/2]).
:- use_module('../sempl_paths').

:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl(intake), [snake/2]).
:- use_module(sempl(skeleton), [verify_structure/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).

max_steps(80).
entity_type_ok(individual_person). entity_type_ok(system_component).
entity_type_ok(organization).      entity_type_ok(artifact).

%! revision_prompt(+Domain, +Actions, -Prompt) is det.
revision_prompt(Domain, Actions, Prompt) :-
    findall(V, verb_pattern(V, _), Vs0), sort(Vs0, Vs),
    with_output_to(string(Steps), forall(member(A, Actions), format('  ~q.~n', [A]))),
    atomic_list_concat(Parts, '_', Domain), atomic_list_concat(Parts, ' ', DW),
    format(atom(Prompt),
'Below is a model of an organisation\'s "~w" process, as a list of steps\n\c
action(Id, Verb, Actor, Tool, Object, Counterpart, Result): Actor performs Verb on Object\n\c
using Tool; Counterpart is who it is sent to or received from, or the input it is made\n\c
from; Result is \'object:state\'.\n\n~w\n\c
Revise it so it matches how a real organisation runs this process: correct the roles,\n\c
inputs and order where they are wrong, and add the steps a real organisation needs.\n\c
Keep the process\'s purpose and its main objects.\n\c
Rules: Verb must be ONE of: ~w. Use a separate send and receive step for every\n\c
hand-over between actors. An actor can only use an object it has created or received.\n\c
At most 80 steps. All values are lowercase snake_case atoms; Result is \'object:state\'.\n\c
Reply with EXACTLY two Prolog terms and nothing else:\n\c
chain([action(...), ...]).\n\c
entities([Name-Type, ...]).   % every actor, tool and object; Type is one of\n\c
                              % individual_person, system_component, organization, artifact',
           [DW, Steps, Vs]).

%! parse_revision(+Reply, -Actions, -Entities, -Diags) is det.
%  Steps are validated as in intake's text path (registered verbs, synonyms
%  mapped, unique ids, unquoted results accepted).
parse_revision(Reply, Actions, Entities, Diags) :-
    (   intake:text_chain(Reply, Actions, D0) -> true ; Actions = [], D0 = [error(text, unparseable_reply)] ),
    (   sub_string(Reply, B, _, _, "entities("), sub_string(Reply, B, _, 0, T0),
        findall(I, sub_string(T0, I, 1, _, ")"), Is), member(L, Is), Len is L + 1,
        sub_string(T0, 0, Len, _, T), catch(term_string(entities(Es0), T), _, fail), is_list(Es0)
    ->  findall(N-Ty, ( member(N0-Ty0, Es0), snake(N0, N), snake(Ty0, Ty), entity_type_ok(Ty) ), Entities),
        D1 = []
    ;   Entities = [], D1 = [warning(entities, unparseable)]
    ),
    append(D0, D1, Diags).

%! validate_revision(+Actions, +Diags, -Verdict) is det.
validate_revision(Actions, Diags, Verdict) :-
    max_steps(Max), length(Actions, N),
    (   member(D, Diags), ( D = error(_, _) ; D = error(_, _, _) )
    ->  Verdict = invalid(D)
    ;   N =:= 0 -> Verdict = invalid(empty)
    ;   N > Max -> Verdict = invalid(oversized(N))
    ;   verify_structure(Actions, verified) -> Verdict = valid
    ;   verify_structure(Actions, V), Verdict = invalid(V)
    ).

%! medoid(+ValidRuns, -Selected) is det.
%  ValidRuns = [Run-Actions, ...] (>= 2). Selected = the run whose (verb, object)
%  step set has the highest mean Jaccard similarity to the others; ties go to the
%  lowest run number.
medoid(Runs, R-A) :-
    findall(Score-R0-A0,
            ( member(R0-A0, Runs), sig(A0, S0),
              findall(J, ( member(R1-A1, Runs), R1 \== R0, sig(A1, S1), jaccard(S0, S1, J) ), Js),
              sum_list(Js, Sum), length(Js, K), Score is Sum / K ),
            Scored),
    sort(0, @>=, Scored, [_ | _]),
    findall(Sc, member(Sc-_-_, Scored), Scs), max_list(Scs, Best),
    findall(Rr-Aa, member(Best-Rr-Aa, Scored), Ties), sort(Ties, [R-A | _]).

sig(Acts, S) :- findall(V-O, member(action(_, V, _, _, O, _, _), Acts), S0), sort(S0, S).
jaccard(A, B, J) :-
    intersection(A, B, I), union(A, B, U), length(I, NI), length(U, NU),
    ( NU =:= 0 -> J = 1.0 ; J is NI / NU ).

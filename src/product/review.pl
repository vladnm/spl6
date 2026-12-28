% review.pl — the review workflow: decide, then apply only what a person accepted
%
% Phase XVII / R4 (docs/sempl_next_steps.md "Phase XVII", R4/R5 claim-spec of
% 2026-11-06). An analysis directory OUT holds what `sempl analyse` wrote:
% OUT/workspace.pl (the analysed process) and OUT/proposals.pl (proposed_amendment/4
% terms with stable ids). Review decisions are appended to OUT/review_log.pl as
%
%   reviewed(proposed_amendment(Id, Kind, Term, Provenance),
%            decision(accepted | rejected, note(Text), at(Time)))
%
% (the existing proposed_amendment format, wrapped); the log is append-only and the
% last decision for an id wins. apply_accepted/4 applies ONLY accepted proposals to
% the workspace, one concrete edit per kind, each verified:
%
%   custody_order      order(Name, First, Then): move First to just before Then
%   missing_step       add_step(Name, Bridge): insert the bridge where repair placed it
%   control_gap        add_control(Name, Verb, Class): the class-generic control
%                      hand-off (control_audit:generalized_control_chain/4, routed to
%                      an independent approver) before the class sensitive output
%   outcome_condition  add_outcome_condition(Name, Step, Cond, State, Handling):
%                      outcome_symmetry:extend_process/5 (check + handling branch)
%
% Each proposal ends applied(Id, What) or skipped(Id, Reason). Apply order is fixed
% (the kinds in the order above, then by id), so the result is deterministic. A
% change is kept only if the process still repairs with no more inserted bridges
% than before it. The library corpus is never touched; the only transient state is
% control_audit:with_actions_override/3, which always restores.
%
% Exported predicates:
%   load_out/3          +OutDir, -Workspace, -Proposals
%   review_decisions/2  +OutDir, -Decisions          [Id-decision(D, note(N), at(T))]
%   review_status/2     +OutDir, -Rows               [row(Id, Kind, Status, Note, Why)]
%   record_decision/5   +OutDir, +Id, +Decision, +Note, +Time   (error if Id unknown)
%   apply_accepted/4    +OutDir, -Workspace, -Results, -ChangesMarkdown
%   apply_proposals/4   +Workspace, +Proposals, -Workspace2, -Results  (pure core)
%   write_applied/3     +OutDir, +Workspace, +ChangesMarkdown

:- module(review, [load_out/3, review_decisions/2, review_status/2, record_decision/5,
                   apply_accepted/4, apply_proposals/4, write_applied/3]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_model), [repair_process/2, flatten_process_actions/2]).
:- use_module(sempl(control_audit), [with_actions_override/3, generalized_control_chain/4,
                              sensitive_output/3]).
:- use_module(sempl(outcome_symmetry), [extend_process/5]).
:- use_module(sempl(analyse), [analogy_class_slot/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- use_module(library(pairs), [map_list_to_pairs/3, pairs_values/2]).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(library(filesex), [directory_file_path/3, make_directory_path/1]).

% ===========================================================================
% 1. Files
% ===========================================================================

out_file(Dir, Name, F) :- directory_file_path(Dir, Name, F).

read_terms(F, Ts) :- ( exists_file(F) -> read_file_to_terms(F, Ts, []) ; Ts = [] ).

%! load_out(+OutDir, -Workspace, -Proposals) is det.
load_out(Dir, W, Ps) :-
    out_file(Dir, 'workspace.pl', WF),
    (   read_terms(WF, [W]) -> true
    ;   throw(error(no_workspace(WF), _))
    ),
    out_file(Dir, 'proposals.pl', PF), read_terms(PF, Ps).

%! review_decisions(+OutDir, -Decisions) is det.  The last decision per id.
review_decisions(Dir, Ds) :-
    out_file(Dir, 'review_log.pl', LF), read_terms(LF, Ts),
    foldl(last_decision, Ts, [], Ds0), reverse(Ds0, Ds).

last_decision(reviewed(proposed_amendment(Id, _, _, _), D), Acc, [Id-D | Rest]) :- !,
    exclude(decision_for(Id), Acc, Rest).
last_decision(_, Acc, Acc).

decision_for(Id, I-_) :- I == Id.

%! review_status(+OutDir, -Rows) is det.
review_status(Dir, Rows) :-
    load_out(Dir, _, Ps), review_decisions(Dir, Ds),
    findall(row(Id, Kind, Status, Note, Why),
            ( member(proposed_amendment(Id, Kind, _, provenance(_, _, Why)), Ps),
              (   memberchk(Id-decision(Status, note(Note), _), Ds) -> true
              ;   Status = pending, Note = ''
              ) ),
            Rows).

%! record_decision(+OutDir, +Id, +Decision, +Note, +Time) is det.
%  Decision = accepted | rejected. Throws error(unknown_proposal(Id), _) for an id
%  not in OUT/proposals.pl; nothing is written then.
record_decision(Dir, Id, Decision, Note, Time) :-
    must_be(oneof([accepted, rejected]), Decision),
    load_out(Dir, _, Ps),
    (   memberchk(proposed_amendment(Id, K, T, P), Ps)
    ->  out_file(Dir, 'review_log.pl', LF),
        once(setup_call_cleanup(open(LF, append, S),
             format(S, '~q.~n', [reviewed(proposed_amendment(Id, K, T, P),
                                          decision(Decision, note(Note), at(Time)))]),
             close(S)))
    ;   throw(error(unknown_proposal(Id), _))
    ).

% ===========================================================================
% 2. Apply
% ===========================================================================

%! apply_accepted(+OutDir, -Workspace, -Results, -Changes) is det.
apply_accepted(Dir, W2, Results, Changes) :-
    load_out(Dir, W, Ps), review_decisions(Dir, Ds),
    include(accepted(Ds), Ps, Acc),
    apply_proposals(W, Acc, W1, Results),
    W1 = workspace(N, S, Src),
    findall(Id, member(applied(Id, _), Results), Ids),
    W2 = workspace(N, S, applied(Src, Dir, Ids)),
    changes_markdown(W, Acc, Results, Changes).

accepted(Ds, proposed_amendment(Id, _, _, _)) :- memberchk(Id-decision(accepted, _, _), Ds).

%! apply_proposals(+Workspace, +Proposals, -Workspace2, -Results) is det.
apply_proposals(workspace(N, S0, Src), Ps, workspace(N, S, Src), Results) :-
    map_list_to_pairs(apply_key, Ps, Keyed), keysort(Keyed, Sorted), pairs_values(Sorted, Ordered),
    foldl(apply_one(N), Ordered, S0-[], S-Rev), reverse(Rev, Results).

apply_key(proposed_amendment(Id, Kind, _, _), K-Id) :-
    ( nth0(K, [custody_order, missing_step, control_gap, outcome_condition], Kind) -> true ; K = 9 ).

apply_one(N, P, S0-Acc, S-[R | Acc]) :-
    P = proposed_amendment(Id, Kind, Term, _),
    bridges(S0, B0),
    (   catch(edit(Kind, N, Term, S0, S1, What), E, (S1 = S0, What = error(E)))
    ->  (   What = error(Err) -> S = S0, R = skipped(Id, Err)
        ;   What = noop(Why) -> S = S0, R = skipped(Id, Why)
        ;   bridges(S1, B1), B1 > B0
        ->  S = S0, R = skipped(Id, introduces_bridges(B0, B1))
        ;   S = S1, R = applied(Id, What)
        )
    ;   S = S0, R = skipped(Id, no_edit_for(Kind))
    ).

%  Bridges repair inserts on the primary path.
bridges(S, N) :-
    flatten_process_actions(S, P),
    findall(I, member(action(I, _, _, _, _, _, _), P), Ids),
    once(repair_process(P, R)),
    aggregate_all(count, ( member(action(I, _, _, _, _, _, _), R), \+ memberchk(I, Ids) ), N).

% --- custody_order: move First to just before Then (top-level steps) ------------
edit(custody_order, _, order(_, First, Then), S0, S, What) :-
    (   \+ top_index(S0, First, _) -> What = noop(step_not_found(First)), S = S0
    ;   \+ top_index(S0, Then, _) -> What = noop(step_not_found(Then)), S = S0
    ;   top_index(S0, First, IF), top_index(S0, Then, IT),
        (   IF < IT
        ->  What = noop(already_satisfied), S = S0
        ;   nth0(IF, S0, A, Rest), top_index(Rest, Then, IT2),
            nth0(IT2, S, A, Rest), What = moved(First, before(Then))
        )
    ).

% --- missing_step: insert the bridge before the original step that follows it ---
edit(missing_step, _, add_step(_, Bridge), S0, S, What) :-
    Bridge = action(BId, _, _, _, _, _, _),
    (   top_index(S0, BId, _) -> What = noop(already_present), S = S0
    ;   flatten_process_actions(S0, P), once(repair_process(P, R)),
        findall(I, member(action(I, _, _, _, _, _, _), P), Ids),
        append(_, [action(BId, _, _, _, _, _, _) | After], R),
        (   member(action(Next, _, _, _, _, _, _), After), memberchk(Next, Ids), top_index(S0, Next, K)
        ->  nth0(K, S, Bridge, S0), What = inserted(BId, before(Next))
        ;   append(S0, [Bridge], S), What = inserted(BId, at_end)
        )
    ).

% --- control_gap: the class-generic control hand-off before the sensitive output -
edit(control_gap, N, add_control(_, Verb, Class), S0, S, What) :-
    flatten_process_actions(S0, P),
    (   analogy_class_slot(Class, Slot),
        with_actions_override(Slot, P,
            ( generalized_control_chain(Slot, Class, Verb, Chain0),
              sensitive_output(Slot, Class, Sens) ))
    ->  maplist(rename_id(Slot, N), Chain0, Chain),
        Chain = [_, _, action(CId, _, Approver, _, Obj, _, _)],
        (   top_index(S0, CId, _) -> What = noop(already_present), S = S0
        ;   nth0(K, S0, action(SId, generate, _, _, Sens, _, _))
        ->  length(Pre, K), append(Pre, Post, S0), append([Pre, Chain, Post], S),
            What = control(Verb, Obj, by(Approver), before(SId))
        ;   What = noop(sensitive_output_not_top_level(Sens)), S = S0
        )
    ;   What = noop(no_candidate(Class, Verb)), S = S0
    ).

% --- outcome_condition: absorb the check and the handling branch ---------------
edit(outcome_condition, _, add_outcome_condition(_, Step, Cond, State, Handling), S0, S, What) :-
    (   extend_process(S0, Step, outcome(State, Cond, Handling, review), [], S1)
    ->  S = S1, What = outcome_branch(Step, State, Cond, Handling)
    ;   S = S0, What = noop(cannot_extend(Step))
    ).

top_index(S, Id, K) :- nth0(K, S, action(Id, _, _, _, _, _, _)), !.

rename_id(Slot, N, action(I0, V, A, T, O, X, R), action(I, V, A, T, O, X, R)) :-
    atomic_list_concat(Parts, Slot, I0), atomic_list_concat(Parts, N, I).

% ===========================================================================
% 3. The change list (for the owner of the real process)
% ===========================================================================

changes_markdown(workspace(N, _, _), Acc, Results, MD) :-
    findall(L, ( member(applied(Id, What), Results),
                 memberchk(proposed_amendment(Id, _, _, provenance(_, _, Why)), Acc),
                 what_text(What, WT),
                 format(atom(L), '- **~w** — ~w~n  Why: ~w', [Id, WT, Why]) ), Ls1),
    findall(L, ( member(skipped(Id, Reason), Results),
                 format(atom(L), '- **~w** — not applied: ~q', [Id, Reason]) ), Ls2),
    length(Ls1, NA), length(Ls2, NS),
    format(atom(Head), '# Changes to ~w~n~n~w accepted proposal(s) applied, ~w not applied. Every change below was accepted by a reviewer; nothing else was changed.~n', [N, NA, NS]),
    ( Ls1 == [] -> B1 = '' ; atomic_list_concat(Ls1, '\n', B1a), atom_concat('\n## Applied\n\n', B1a, B1) ),
    ( Ls2 == [] -> B2 = '' ; atomic_list_concat(Ls2, '\n', B2a), atom_concat('\n\n## Not applied\n\n', B2a, B2) ),
    atomic_list_concat([Head, B1, B2, '\n'], MD).

what_text(moved(F, before(T)), X) :- format(atom(X), 'step ~w now comes before step ~w.', [F, T]).
what_text(inserted(B, before(T)), X) :- format(atom(X), 'new step ~w inserted before step ~w.', [B, T]).
what_text(inserted(B, at_end), X) :- format(atom(X), 'new step ~w added at the end.', [B]).
what_text(control(V, O, by(A), before(S)), X) :-
    format(atom(X), 'the ~w is sent to the ~w, who must ~w it before step ~w.', [O, A, V, S]).
what_text(outcome_branch(St, State, C, H), X) :-
    format(atom(X), 'before step ~w, check ~w; if the result is ~w, ~w.', [St, C, State, H]).

%! write_applied(+OutDir, +Workspace, +Changes) is det.
%  OUT/applied/workspace.pl and OUT/applied/changes.md.
write_applied(Dir, W, MD) :-
    out_file(Dir, applied, AD), make_directory_path(AD),
    out_file(AD, 'workspace.pl', WF),
    once(setup_call_cleanup(open(WF, write, S), format(S, '~q.~n', [W]), close(S))),
    out_file(AD, 'changes.md', CF),
    once(setup_call_cleanup(open(CF, write, S2, [encoding(utf8)]), write(S2, MD), close(S2))).

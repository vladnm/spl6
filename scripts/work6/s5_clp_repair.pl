% s5_clp_repair.pl — Work 6 S5: repair as a goal (measurement only).
%
%   swipl scripts/work6/s5_clp_repair.pl  -> records/work6/s5/results.md (+ rows.tsv)
%
% Claim-spec: docs/sempl_next_steps.md, "Work 6 declarative tasks S2–S5", S5. The ordering
% of a shuffled process is posed as a CLP(FD) goal: one position variable per step,
% all_distinct, and P_from #< P_to for every declared (L2) and derived (L3) constraint of
% declarative_core:ordering_constraints_from/4. Labelled position by position, each taking
% the available step that comes first in the SHUFFLED input (the dual labelling, see
% clp_order/4), so the answer is the model's first solution in input order:
% deterministic, unique. Beside it, repair_process/2 on the same shuffles (the seeds of
% Finding 10: 1, 2, 3; the same set_random/random_permutation calls as
% declarative_core:repair_agreement/6). Nothing in the engine changes.
:- use_module('../../src/sempl_paths').
:- use_module(sempl(declarative_core)).
:- use_module(sempl(process_library_registry), [available_processes/1, process_actions/2]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(library(clpfd)).
:- use_module(library(time)).
:- use_module(library(readutil)).
:- dynamic combined/4.

seeds([1, 2, 3]).
time_limit(30).

ids_of(Acts, Ids, Keep) :-
    findall(Id, ( member(action(Id, _, _, _, _, _, _), Acts), memberchk(Id, Keep) ), I0),
    declarative_core:dedupe_ids(I0, Ids).

%! clp_order(+Ids, +Cs, +Shuffled, -Order) is semidet.  fails on a cycle
%  The dual labelling of the CLP model: position 1, 2, ... is filled in turn with the
%  AVAILABLE step (every predecessor placed) that comes first in the shuffled input. This is
%  the model's first solution under input-order labelling, and it satisfies every
%  constraint by construction.
%  Run 1 (results_run1_primal_labeling.md) labelled the step variables leftmost/up instead:
%  each step, in input order, took its EARLIEST feasible slot. That reconstructs the
%  ground-truth layout on this corpus (0 inversions), which is not an input-order tie-break.
clp_order(Ids, Cs, ShIds, Order) :-
    findall(F-T, member(c(F, T, _), Cs), E0), sort(E0, Edges),
    place(Ids, Edges, ShIds, [], Order).

place([], _, _, Acc, Order) :- !, reverse(Acc, Order).
place(Rest, Edges, ShIds, Acc, Order) :-
    member(S, ShIds), memberchk(S, Rest),
    \+ ( member(F-S, Edges), memberchk(F, Rest) ), !,
    selectchk(S, Rest, Rest1),
    place(Rest1, Edges, ShIds, [S|Acc], Order).

violations(Order, Cs, BySrc) :-
    findall(S, ( member(c(F, T, S), Cs), declarative_core:before_in(T, F, Order) ), S0),
    msort(S0, S1), clumped(S1, BySrc).

inversions(Ref, Ord, N) :-
    aggregate_all(count, ( nth0(I, Ref, A), nth0(J, Ref, B), I < J, declarative_core:before_in(B, A, Ord) ), N).

disagree(O1, O2, Open, NAll, NOpen) :-
    aggregate_all(count, ( nth0(I, O1, A), nth0(J, O1, B), I < J, declarative_core:before_in(B, A, O2) ), NAll),
    aggregate_all(count, ( member(A-B, Open),
                           ( declarative_core:before_in(A, B, O1) -> \+ declarative_core:before_in(A, B, O2) ; declarative_core:before_in(A, B, O2) ) ), NOpen).

open_agree(Open, Ord, NA) :- aggregate_all(count, ( member(A-B, Open), declarative_core:before_in(A, B, Ord) ), NA).

domain_rows(D, Rows) :-
    once(process_actions(D, GT)),
    ordering_constraints_from(D, GT, Ids, Cs),
    declarative_core:index_constraints(Ids, Cs, N, Edges),
    (   declarative_core:topo_order(N, Edges, TOrd)
    ->  declarative_core:reach_masks(N, Edges, TOrd, Reach),
        findall(A-B, ( nth0(I, Ids, A), nth0(J, Ids, B), I < J,
                       nth0(I, Reach, RI), RI /\ (1 << J) =:= 0, nth0(J, Reach, RJ), RJ /\ (1 << I) =:= 0 ), Open),
        declarative_core:pred_masks(N, Edges, PM), count_extensions(N, PM, 200000, Models),
        seeds(Ss),
        findall(row(D, Seed, N, Models, RV, CV, RInv, CInv, Dis, DisOpen, RA, CA, K, Status),
                ( member(Seed, Ss), set_random(seed(Seed)), random_permutation(GT, Sh),
                  repair_process(Sh, Rep), ids_of(Rep, ROrd, Ids), violations(ROrd, Cs, RV), inversions(Ids, ROrd, RInv),
                  ids_of(Sh, ShIds, Ids), length(Open, K), open_agree(Open, ROrd, RA),
                  (   clp_order(Ids, Cs, ShIds, COrd)
                  ->  Status = solved, violations(COrd, Cs, CV), inversions(Ids, COrd, CInv),
                      disagree(ROrd, COrd, Open, Dis, DisOpen), open_agree(Open, COrd, CA)
                  ;   Status = timeout, CV = [], CInv = -1, Dis = -1, DisOpen = -1, CA = -1
                  ),
                  % human decision 2026-11-16 (run 3): the COMBINED orderer, measured only -
                  % the same hard constraints, the repair's own output order as the tie-break
                  ( subtract(ShIds, ROrd, Missing), append(ROrd, Missing, RTie),
                    clp_order(Ids, Cs, RTie, XOrd) -> inversions(Ids, XOrd, XInv), open_agree(Open, XOrd, XA)
                  ; XInv = -1, XA = -1 ),
                  nb_setval(s5_last_x, x(XInv, XA)),
                  assertz(combined(D, Seed, XInv, XA)) ), Rows)
    ;   Rows = [row(D, -, N, exact(0), [], [], -1, -1, -1, -1, -1, -1, 0, cycle)]
    ).

sum_src(Rows, Which, Src, N) :-
    aggregate_all(sum(C), ( member(R, Rows), arg(Which, R, BySrc), BySrc \== [], member(Src-C, BySrc) ), N).

main :-
    available_processes(Ds0), sort(Ds0, Ds),
    findall(R, ( member(D, Ds), domain_rows(D, Rs), member(R, Rs) ), Rows),
    sempl_path('records/work6/s5', Dir), make_directory_path(Dir),
    sempl_path('records/work6/s5/rows.tsv', TF),
    setup_call_cleanup(open(TF, write, T),
        ( format(T, "domain\tseed\tsteps\tmodels\trepair_violations\tclp_violations\trepair_inversions\tclp_inversions\tdisagreement\tdisagreement_open\trepair_open_agree\tclp_open_agree\topen_pairs\tstatus~n", []),
          forall(member(row(A, B, C, Dm, E, F, G, H, I, J, K, L, M, St), Rows),
                 format(T, "~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w~n", [A, B, C, Dm, E, F, G, H, I, J, K, L, M, St])) ),
        close(T)),
    include([R]>>arg(14, R, solved), Rows, Sol), length(Sol, NSol), length(Rows, NRows),
    aggregate_all(count, member(row(_, _, _, _, _, _, _, _, _, _, _, _, _, timeout), Rows), NTO),
    aggregate_all(count, member(row(_, _, _, _, _, _, _, _, _, _, _, _, _, cycle), Rows), NCy),
    Srcs = [step_precedes, object_sequence, creation_before_use, custody_handover, custody_before_use],
    aggregate_all(sum(I), member(row(_, _, _, _, _, _, I, _, _, _, _, _, _, solved), Rows), RI),
    aggregate_all(sum(I), member(row(_, _, _, _, _, _, _, I, _, _, _, _, _, solved), Rows), CI),
    aggregate_all(sum(X), member(row(_, _, _, _, _, _, _, _, _, _, X, _, _, solved), Rows), RA),
    aggregate_all(sum(X), member(row(_, _, _, _, _, _, _, _, _, _, _, X, _, solved), Rows), CA),
    aggregate_all(sum(X), member(row(_, _, _, _, _, _, _, _, _, _, _, _, X, solved), Rows), OT),
    aggregate_all(sum(X), member(row(_, _, _, _, _, _, _, _, X, _, _, _, _, solved), Rows), Dis),
    aggregate_all(sum(X), member(row(_, _, _, _, _, _, _, _, _, X, _, _, _, solved), Rows), DisO),
    findall(D-M, ( member(D, Ds), once(member(row(D, _, _, M, _, _, _, _, _, _, _, _, _, _), Rows)) ), DM),
    include([_-exact(1)]>>true, DM, Det), length(Det, NDet), length(DM, NDom),
    sempl_path('records/work6/s5/results.md', F),
    setup_call_cleanup(open(F, write, O),
      ( format(O, "# S5 results: repair as a goal (generated by scripts/work6/s5_clp_repair.pl)~n~n", []),
        format(O, "~w processes, seeds 1-3: ~w (process, seed) rows; the CLP goal solved ~w, timed out ~w (limit 30 s), cycle ~w.~n~n", [NDom, NRows, NSol, NTO, NCy]),
        format(O, "## Constraint violations by source (over the solved rows)~n~n| source | repair_process/2 | CLP goal |~n|---|---|---|~n", []),
        forall(member(S, Srcs), ( sum_src(Sol, 5, S, A), sum_src(Sol, 6, S, B), format(O, "| ~w | ~w | ~w |~n", [S, A, B]) )),
        format(O, "~n## Distance to the ground truth (pairwise inversions, summed)~n~nrepair_process/2: ~w; CLP goal: ~w.~n", [RI, CI]),
        format(O, "~n## Open pairs (no constraint orders them)~n~n~w open pairs over the solved rows: the ground truth's order kept by repair_process/2 in ~w, by the CLP goal (input order) in ~w.~n", [OT, RA, CA]),
        format(O, "~n## The two orderers' disagreement~n~n~w step pairs ordered differently in total; ~w of them open pairs.~n", [Dis, DisO]),
        aggregate_all(sum(X), combined(_, _, X, _), XI), aggregate_all(sum(X), combined(_, _, _, X), XA),
        findall(D-RD-CD-XD, ( member(D, Ds), aggregate_all(sum(I), member(row(D, _, _, _, _, _, I, _, _, _, _, _, _, solved), Rows), RD),
                              aggregate_all(sum(I), member(row(D, _, _, _, _, _, _, I, _, _, _, _, _, solved), Rows), CD),
                              aggregate_all(sum(I), combined(D, _, I, _), XD) ), PerD),
        aggregate_all(count, ( member(_-RD-_-XD, PerD), XD < RD ), XB), aggregate_all(count, ( member(_-RD-_-XD, PerD), XD > RD ), XW),
        aggregate_all(count, ( member(_-_-CD-XD, PerD), XD < CD ), XBC), aggregate_all(count, ( member(_-_-CD-XD, PerD), XD > CD ), XWC),
        format(O, "~n## The combined orderer (run 3, human decision 2026-11-16: measured, not adopted)~n~nThe same hard constraints, the repair's output order as the tie-break (0 constraint violations by construction). Inversions to the ground truth: **~w** (repair ~w, CLP input-order ~w). Open pairs kept as in the ground truth: ~w of ~w. Against the repair: better on ~w processes, worse on ~w. Against the CLP input-order goal: better on ~w, worse on ~w.~n~n| process | repair | CLP (input order) | combined |~n|---|---|---|---|~n",
               [XI, RI, CI, XA, OT, XB, XW, XBC, XWC]),
        forall(member(D-RD-CD-XD, PerD), format(O, "| ~w | ~w | ~w | ~w |~n", [D, RD, CD, XD])),
        format(O, "~n## What the declarations leave open~n~n~w of ~w processes are determined (exactly one model); per process:~n~n| process | models | repair inversions (3 seeds) | CLP inversions (3 seeds) |~n|---|---|---|---|~n", [NDet, NDom]),
        forall(member(D-M, DM), ( aggregate_all(sum(I), member(row(D, _, _, _, _, _, I, _, _, _, _, _, _, solved), Rows), RID),
                                   aggregate_all(sum(I), member(row(D, _, _, _, _, _, _, I, _, _, _, _, _, solved), Rows), CID),
                                   format(O, "| ~w | ~w | ~w | ~w |~n", [D, M, RID, CID]) )) ),
      close(O)),
    read_file_to_string(F, Txt, []), write(Txt).
:- initialization(main, main).

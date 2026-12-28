% continual.pl — learning as monotone free-energy improvement (Phase XXI / W5-D)
%
% docs/sempl_next_steps.md, Phase XXI (claim-spec 2026-11-06). The claim: SEMPL
% learns by changing a persistent model, and across the sequence of adopted changes
% F never rises on a case that was already covered — unless a human accepted the
% rise. Two parts:
%
%   HISTORY  data/continual_history.pl holds the model's real states: one snapshot
%            (scripts/continual_snapshot.pl) at every commit that changed the model
%            since free_energy existed, then the working tree. Each consecutive pair
%            is a transition; on every domain present in both states and COVERED in
%            the earlier one (boundary:within_coverage/2 on its ground truth), and
%            whose ground truth is UNCHANGED between the two (the same case), the
%            change in F (at rest, and the mean over seeded shuffle repairs) is
%            computed. A domain whose ground truth changed is a different case. A rise is `accepted` when data/accepted_regressions.pl names
%            it with a human decision reference, and `unaccepted` otherwise.
%   GATE     continual_gate/3 is the non-regression gate a revision must pass:
%            accept iff F does not rise on any covered case and falls on its target.
%            Seeded checks use a REAL forgetting mechanism: an object_sequence fact
%            is global, so "A before B" helps a domain where A precedes B and hurts
%            one where B precedes A (asserted transiently, always retracted).
%
% Exported predicates:
%   history/1                 -States   [state(Order, Commit, Date, Subject, Rows)]
%   transitions/1             -Ts       [t(From, To, Domain, Measure, Before, After)]
%   changed_cases/1           -Cs       [changed(To, Domain)] ground truth changed
%   rises/2                   -Accepted, -Unaccepted
%   continual_gate/3          +Before, +After, -Verdict   (vectors [Domain-F])
%   run_vector/2              +Domains, -Vector           live F_run means
%   with_object_sequence/3    +A, +B, :Goal               transient global fact

:- module(continual, [history/1, transitions/1, changed_cases/1, rises/2, continual_gate/3, continual_gate/4,
                      run_vector/2, with_object_sequence/3, actions_surprise/2]).
:- use_module('../sempl_paths').

:- use_module(sempl(free_energy), [free_energy_run/4]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- use_module(sempl(process_model), []).

data_file(Name, F) :-
    sempl_root(Dir),
    atomic_list_concat([Dir, '/data/', Name], F).

%! history(-States) is det.
history(States) :-
    data_file('continual_history.pl', F), read_file_to_terms(F, Ts, []),
    include([T]>>(T = state(_, _, _, _, _)), Ts, S0), msort(S0, States).

tolerance(1.0e-9).

%! transitions(-Ts) is det.
transitions(Ts) :-
    history(States),
    findall(t(C1, C2, D, M, V1, V2),
            ( nextto(state(_, C1, _, _, R1), state(_, C2, _, _, R2), States),
              member(d(D, Rest1, Run1, true, H), R1),
              memberchk(d(D, Rest2, Run2, _, H), R2),       % the SAME case: unchanged ground truth
              member(M-V1-V2, [rest-Rest1-Rest2, run-Run1-Run2]),
              number(V1), number(V2) ),
            Ts).

%! changed_cases(-Cs) is det.  Domains whose ground truth changed at a transition.
changed_cases(Cs) :-
    history(States),
    findall(changed(C2, D),
            ( nextto(state(_, _, _, _, R1), state(_, C2, _, _, R2), States),
              member(d(D, _, _, _, H1), R1), memberchk(d(D, _, _, _, H2), R2), H1 \== H2 ), Cs).

%! rises(-Accepted, -Unaccepted) is det.
rises(Acc, Unacc) :-
    transitions(Ts), tolerance(E),
    data_file('accepted_regressions.pl', AF),
    ( exists_file(AF) -> read_file_to_terms(AF, As, []) ; As = [] ),
    findall(rise(C2, D, M, V1, V2), ( member(t(_, C2, D, M, V1, V2), Ts), V2 - V1 > E ), Rs),
    partition(accepted_in(As), Rs, Acc, Unacc).

accepted_in(As, rise(C, D, _, _, _)) :-
    member(accepted_regression(C, Ds, _Ref), As),
    ( Ds == all -> true ; memberchk(D, Ds) ), !.

%! continual_gate(+Before, +After, -Verdict) is det.
%  Before/After = [Domain-F]; every listed domain is a covered case. accept iff no
%  rise anywhere and a fall somewhere; otherwise reject(rises(Ds)) or
%  reject(no_improvement).
continual_gate(Before, After, Verdict) :-
    tolerance(E),
    findall(D, ( member(D-B, Before), memberchk(D-A, After), A - B > E ), Up),
    findall(D, ( member(D-B, Before), memberchk(D-A, After), B - A > E ), Down),
    (   Up \== [] -> Verdict = reject(rises(Up))
    ;   Down == [] -> Verdict = reject(no_improvement)
    ;   Verdict = accept(improves(Down))
    ).

%! continual_gate(+Before, +After, +Target, -Verdict) is det.
%  As /3, but the improvement must be on Target.
continual_gate(Before, After, Target, Verdict) :-
    continual_gate(Before, After, V0),
    (   V0 = accept(improves(Ds)), \+ memberchk(Target, Ds) -> Verdict = reject(target_not_improved)
    ;   Verdict = V0
    ).

%! run_vector(+Domains, -Vector) is det.  Mean F over seeded repairs 1-3.
run_vector(Ds, V) :-
    findall(D-M, ( member(D, Ds),
                   findall(F, ( member(S, [1, 2, 3]), free_energy_run(D, S, F, _) ), Fs),
                   sum_list(Fs, T), length(Fs, N), M is T / N ), V).

%! with_object_sequence(+A, +B, :Goal) is semidet.
:- meta_predicate with_object_sequence(+, +, 0).
with_object_sequence(A, B, Goal) :-
    setup_call_cleanup(assertz(process_model:object_sequence(A, before, B)),
                       once(Goal),
                       retract(process_model:object_sequence(A, before, B))).

%! actions_surprise(+GroundTruth, -Mean) is det.
%  Mean surprise over seeded shuffle repairs (seeds 1-3) of an ACTION LIST,
%  measured against that list: bridges inserted + order inversions. The same
%  quantity free_energy:surprise/3 measures for a registered domain, for a seeded
%  variant that is not in the library.
actions_surprise(GT, Mean) :-
    free_energy:action_ids(GT, GTids),
    findall(S, ( member(Seed, [1, 2, 3]), set_random(seed(Seed)), random_permutation(GT, Sh),
                 once(process_model:repair_process(Sh, Rep)),
                 include(free_energy:is_bridge_action, Rep, Bs), length(Bs, B),
                 free_energy:action_ids(Rep, R0), include(free_energy:in_ids(GTids), R0, R),
                 free_energy:pairwise_inversions(GTids, R, V), S is B + V ), Ss),
    sum_list(Ss, T), length(Ss, N), Mean is T / N.

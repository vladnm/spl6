% believability.pl — the blind believability evaluation (Phase XIV / P14-E)
%
% docs/sempl_next_steps.md "Phase XIV", the pre-registered protocol of 2026-10-13.
% Three versions of every accounting process are rendered by ONE neutral
% plain-language renderer and judged one at a time, blind, by a language model:
%
%   O  the original (happy path)
%   E  extended with the P14-C/D anticipated branches
%   C  control: the same number of branches at the same steps, but each branch's
%      outcome, condition and handling taken from a DIFFERENT key (seeded
%      permutation, seed 1) — tests whether a higher score comes from the right
%      content or only from added length
%
% Judge: claude-opus-5-5 (pre-registered deviation: same model FAMILY as the
% generator claude-sonnet-5; no other provider available). 3 independent calls per
% (process, version). Every reply is recorded (records/believable/judgments.pl
% + raw text) and the statistics replay from the record offline.
%
% Pre-registered margins: H1 mean(E) - mean(O) >= 1.0; H2 mean(E) - mean(C) >= 0.5.
%
% Exported predicates:
%   render_process/4     +Domain, +Primary, +Branches, -Text
%   versions/2           +Results, -Versions        [v(Domain, Version, Text), ...]
%   judge_all/3          +Versions, +Dir, +Options   (live; resumable; records)
%   judgment_stats/2     +Dir, -Stats
%   judge_prompt/2       +Text, -Prompt

:- module(believability, [
    render_process/4, versions/2, judge_all/3, judgment_stats/2, judge_prompt/2,
    render_structured/5, version_means/4
]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(sempl(llm_adapter), [anthropic_messages/3]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(random), [random_permutation/2]).
:- use_module(library(filesex), [make_directory_path/1, directory_file_path/3]).
:- use_module(library(readutil)).

judge_model('claude-opus-5-5').
judge_repetitions(3).

% ---------------------------------------------------------------------------
% Rendering (identical for every version)
% ---------------------------------------------------------------------------

words(A, W) :- atomic_list_concat(Ps, '_', A), atomic_list_concat(Ps, ' ', W).

%  Multi-word verbs conjugate their first word: pick_up -> "picks up".
third_person(V, T) :-
    atomic_list_concat([First, Rest | More], '_', V), !,
    third_person(First, FT),
    atomic_list_concat([Rest | More], ' ', RW),
    atomic_list_concat([FT, RW], ' ', T).
third_person(V, T) :-
    (   member(Suf, [s, sh, ch, x, z]), atom_concat(_, Suf, V) -> atom_concat(V, es, T)
    ;   atom_concat(B, y, V), atom_length(B, L), L > 0, sub_atom(B, _, 1, 0, C),
        \+ memberchk(C, [a, e, i, o, u]) -> atom_concat(B, ies, T)
    ;   atom_concat(V, s, T)
    ).

step_sentence(N, action(_, V, A, T, O, X, _), S) :-
    words(A, AW), words(O, OW), third_person(V, VT),
    (   memberchk(V, [send, deliver, ship, transfer, notify, pay]), X \== A
    ->  words(X, XW), format(atom(Tail), ' to the ~w', [XW])
    ;   memberchk(V, [receive, pick_up, import]), X \== A
    ->  words(X, XW), format(atom(Tail), ' from the ~w', [XW])
    ;   X \== A, X \== O, X \== T
    ->  words(X, XW), format(atom(Tail), ' (based on the ~w)', [XW])
    ;   Tail = ''
    ),
    (   T \== A -> words(T, TW), format(atom(Tool), ', using the ~w', [TW]) ; Tool = '' ),
    format(atom(S), '~w. The ~w ~w the ~w~w~w.', [N, AW, VT, OW, Tail, Tool]).

handling_sentence(retry, _, 'the step is repeated.').
handling_sentence(correct, OW, S) :- format(atom(S), 'the ~w is corrected and the step is repeated.', [OW]).
handling_sentence(notify, _, 'the problem is recorded and the people concerned are notified; the case stops here.').
handling_sentence(escalate, _, 'the case is escalated to a decision-maker and waits until it is resolved.').
handling_sentence(abort, _, 'the case is closed.').

branch_lines(action(Id, _, A, _, O, _, _), Branches, Lines) :-
    words(A, AW), words(O, OW),
    findall(L, ( member(b(Id, St, C, H), Branches),
                 words(C, CW), words(St, SW), handling_sentence(H, OW, HS),
                 format(atom(L), '   - Control on this step (by the ~w): ~w. If the ~w is ~w instead, ~w', [AW, CW, OW, SW, HS]) ),
            Lines).

%! render_process(+Domain, +Primary, +Branches, -Text) is det.
%  Branches = [b(StepId, State, Condition, Handling), ...].
render_process(Domain, Primary, Branches, Text) :-
    words(Domain, DW0),
    ( atom_concat(DW, ' 2', DW0) -> true ; DW = DW0 ),
    findall(Ls, ( nth1(N, Primary, A), step_sentence(N, A, S), branch_lines(A, Branches, BLs),
                  Ls = [S | BLs] ), Groups),
    append(Groups, Lines),
    atomic_list_concat(Lines, '\n', Body),
    format(atom(Text), 'Process: ~w\n\n~w', [DW, Body]).

% ---------------------------------------------------------------------------
% Structured rendering (skeleton slice): exclusive branches as sentences, and no
% "based on X" when X is an actor or system (pre-registered fix, applied to every
% version alike)
% ---------------------------------------------------------------------------

%! render_structured(+Domain, +Structured, +Branches, +Actors, -Text) is det.
%  Actors: atoms that are actors or systems (not rendered as an input).
render_structured(Domain, S, Branches, Actors, Text) :-
    words(Domain, DW0),
    ( atom_concat(DW, ' 2', DW0) -> true ; DW = DW0 ),
    flatten_process_actions(S, P),
    findall(Id-N, nth1(N, P, action(Id, _, _, _, _, _, _)), Nums),
    phrase(struct_lines(S, Branches, Actors-Nums, 1, _), Lines),
    atomic_list_concat(Lines, '\n', Body),
    format(atom(Text), 'Process: ~w\n\n~w', [DW, Body]).

struct_lines([], _, _, N, N) --> [].
struct_lines([X | Xs], Bs, Acts-Nums, N0, N) -->
    (   { X = action(_, _, _, _, _, _, _) }
    ->  { step_sentence2(N0, X, Acts, S), branch_lines(X, Bs, BLs), N1 is N0 + 1 },
        [S], list(BLs)
    ;   { X = exclusive_branch(_, [_ | Arms]) }
    ->  { findall(L, ( member(arm(Lab, As), Arms), arm_line(Lab, As, Acts, Nums, L) ), Ls), N1 = N0 },
        list(Ls)
    ;   { N1 = N0 }
    ),
    struct_lines(Xs, Bs, Acts-Nums, N1, N).

list([]) --> [].
list([L | Ls]) --> [L], list(Ls).

arm_line(Lab, As, Acts, Nums, L) :-
    words(Lab, LW),
    findall(T, ( member(A, As), A = action(_, _, _, _, _, _, _), clause_text(A, Acts, T) ), Ts),
    atomic_list_concat(Ts, '; then ', TT),
    (   last(As, loop_back(G)), memberchk(G-GN, Nums)
    ->  format(atom(L), '   - If ~w instead: ~w; then it comes back to step ~w for a new decision.', [LW, TT, GN])
    ;   format(atom(L), '   - If ~w instead: ~w; the case ends here.', [LW, TT])
    ).

clause_text(action(_, V, A, T, O, X, _), Acts, S) :-
    step_sentence2(0, action(x, V, A, T, O, X, x), Acts, S0),
    atom_concat('0. The ', R0, S0), atom_concat(R, '.', R0),
    atom_concat('the ', R, S).

step_sentence2(N, action(_, V, A, T, O, X, _), Acts, S) :-
    words(A, AW), words(O, OW), third_person(V, VT),
    (   memberchk(V, [send, deliver, ship, transfer, notify, pay]), X \== A
    ->  words(X, XW), format(atom(Tail), ' to the ~w', [XW])
    ;   memberchk(V, [receive, pick_up, import]), X \== A
    ->  words(X, XW), format(atom(Tail), ' from the ~w', [XW])
    ;   X \== A, X \== O, X \== T, \+ memberchk(X, Acts)
    ->  words(X, XW), format(atom(Tail), ' (based on the ~w)', [XW])
    ;   Tail = ''
    ),
    (   T \== A -> words(T, TW), format(atom(Tool), ', using the ~w', [TW]) ; Tool = '' ),
    format(atom(S), '~w. The ~w ~w the ~w~w~w.', [N, AW, VT, OW, Tail, Tool]).

%! version_means(+Dir, +Versions, -Means, -CompleteDomains) is det.
%  Complete-case means per version from Dir/judgments.pl (every listed version
%  judged judge_repetitions times).
version_means(Dir, Versions, Means, Ds) :-
    directory_file_path(Dir, 'judgments.pl', JF),
    read_file_to_terms(JF, Ts, []),
    findall(D, member(judgment(D, _, _, _, _, _), Ts), Ds0), sort(Ds0, Ds1),
    judge_repetitions(NR),
    include(complete_for(Ts, Versions, NR), Ds1, Ds),
    include(in_domains(Ds), Ts, TsC),
    findall(V-M, ( member(V, Versions), version_mean(TsC, V, M) ), Means).

complete_for(Ts, Versions, NR, D) :-
    forall(member(V, Versions),
           aggregate_all(count, ( member(judgment(D, V, _, _, score(S), _), Ts), integer(S) ), NR)).

% ---------------------------------------------------------------------------
% The three versions
% ---------------------------------------------------------------------------

%! versions(+Results, -Versions) is det.
%  Results from believable:believable_suite/2.
versions(Results, Versions) :-
    findall(D-P-Bs, ( member(believable(D, S0, _, Abs, _, _, _), Results),
                      flatten_process_actions(S0, P),
                      findall(b(Id, St, C, H), member(cand(_, _, Id, St, C, H, _, _, _), Abs), Bs) ),
            Items),
    control_branches(Items, Controls),
    findall(V, ( member(D-P-Bs, Items), memberchk(D-CBs, Controls),
                 member(Ver-B, [o-[], e-Bs, c-CBs]),
                 render_process(D, P, B, T), V = v(D, Ver, T) ),
            Versions).

%! control_branches_for_test(+Results, -Pairs) is det.
%  Domain-(ExtendedBranches-ControlBranches), for the regression suite.
control_branches_for_test(Results, Pairs) :-
    findall(D-P-Bs, ( member(believable(D, S0, _, Abs, _, _, _), Results),
                      flatten_process_actions(S0, P),
                      findall(b(Id, St, C, H), member(cand(_, _, Id, St, C, H, _, _, _), Abs), Bs) ),
            Items),
    control_branches(Items, Controls),
    findall(D-(Bs-CBs), ( member(D-_-Bs, Items), memberchk(D-CBs, Controls) ), Pairs).

%  Control: every branch keeps its step, but takes the (state, condition, handling)
%  of a branch from a different object, by a seeded permutation of the whole pool.
control_branches(Items, Controls) :-
    findall(t(O, St, C, H), ( member(_-P-Bs, Items), member(b(Id, St, C, H), Bs),
                               memberchk(action(Id, _, _, _, O, _, _), P) ), Pool0),
    set_random(seed(1)), random_permutation(Pool0, Pool),
    foldl(control_item, Items, Pool-[], _-Controls0),
    reverse(Controls0, Controls).

control_item(D-P-Bs, Pool0-Acc, Pool-[D-CBs | Acc]) :-
    foldl(control_branch(P), Bs, Pool0-[], Pool-CBs0), reverse(CBs0, CBs).

control_branch(P, b(Id, _, _, _), Pool0-Acc, Pool-[b(Id, St, C, H) | Acc]) :-
    memberchk(action(Id, _, _, _, O, _, _), P),
    (   append(Before, [t(O2, St, C, H) | After], Pool0), O2 \== O
    ->  append(Before, After, Pool1), append(Pool1, [t(O2, St, C, H)], Pool)   % rotate: reuse later
    ;   Pool0 = [t(_, St, C, H) | _], Pool = Pool0
    ), !.

% ---------------------------------------------------------------------------
% The judge (live, recorded; resumable)
% ---------------------------------------------------------------------------

judge_prompt(Text, Prompt) :-
    format(atom(Prompt),
'Here is a description of how an organisation carries out one of its processes.\n\n~w\n\n\c
Could this be a real organisation\'s process, as it is actually run day to day?\n\c
Score it from 1 to 5: 1 = clearly not a real process (implausibly simplistic, incoherent or\n\c
contradictory); 3 = possibly real but noticeably incomplete; 5 = could certainly be a real\n\c
organisation\'s process. Then list what is missing or wrong, if anything.\n\c
Reply EXACTLY in this form and nothing else:\n\c
score(N).\nmissing(["...", "..."]).', [Text]).

%! judge_all(+Versions, +Dir, +Options) is det.
%  Options: repetitions(N). Skips (Domain, Version, Rep) already recorded.
judge_all(Versions, Dir, Options) :-
    make_directory_path(Dir),
    directory_file_path(Dir, 'judgments_raw', RawDir), make_directory_path(RawDir),
    ( memberchk(repetitions(NR), Options) -> true ; judge_repetitions(NR) ),
    recorded_judgments(Dir, Done),
    judge_model(Model),
    forall(( member(v(D, V, Text), Versions), between(1, NR, R),
             \+ memberchk(D-V-R, Done) ),
           judge_one(Dir, RawDir, Model, D, V, R, Text)).

judge_one(Dir, RawDir, Model, D, V, R, Text) :-
    judge_prompt(Text, Prompt),
    anthropic_messages(Prompt, [model(Model), max_tokens(1500)], Result),
    (   Result = ok(Reply, Returned, _, _, _)
    ->  atomic_list_concat([D, '_', V, '_', R, '.txt'], RN), directory_file_path(RawDir, RN, RF),
        once(setup_call_cleanup(open(RF, write, S), write(S, Reply), close(S))),
        parse_judgment(Reply, Score, Missing),
        directory_file_path(Dir, 'judgments.pl', JF),
        once(setup_call_cleanup(open(JF, append, S2),
             format(S2, '~q.~n', [judgment(D, V, R, model(Returned), score(Score), missing(Missing))]),
             close(S2))),
        format("  judged ~w ~w #~w: ~w~n", [D, V, R, Score])
    ;   format("  ~w ~w #~w ERROR ~q (not recorded; rerun to retry)~n", [D, V, R, Result])
    ).

parse_judgment(Reply, Score, Missing) :-
    (   sub_string(Reply, B, _, _, "score("), B1 is B + 6, sub_string(Reply, B1, 1, _, D),
        number_string(Score, D), between(1, 5, Score)
    ->  true
    ;   Score = unparsed
    ),
    (   sub_string(Reply, M, _, _, "missing("), sub_string(Reply, M, _, 0, Tail0),
        findall(I, sub_string(Tail0, I, 1, _, ")"), Is), last(Is, L), Len is L + 1,
        sub_string(Tail0, 0, Len, _, Tail), catch(term_string(missing(Ms), Tail), _, fail), is_list(Ms)
    ->  Missing = Ms
    ;   Missing = unparsed
    ).

recorded_judgments(Dir, Done) :-
    directory_file_path(Dir, 'judgments.pl', JF),
    (   exists_file(JF)
    ->  read_file_to_terms(JF, Ts, []),
        findall(D-V-R, member(judgment(D, V, R, _, _, _), Ts), Done)
    ;   Done = []
    ).

% ---------------------------------------------------------------------------
% Statistics (offline, from the record)
% ---------------------------------------------------------------------------

%! judgment_stats(+Dir, -Stats) is det.
%  stats(means(O, E, C), h1(DeltaEO, Pass), h2(DeltaEC, Pass2), per_domain(Rows),
%        wins(EoverO, Ties, OoverE), n(N), unparsed(U))
judgment_stats(Dir, stats(means(MO, ME, MC), h1(D1, P1), h2(D2, P2), per_domain(Rows),
                          wins(W, T, L), n(N), unparsed(U))) :-
    directory_file_path(Dir, 'judgments.pl', JF),
    read_file_to_terms(JF, Ts, []),
    length(Ts, N),
    aggregate_all(count, ( member(judgment(_, _, _, _, score(S), _), Ts), \+ integer(S) ), U),
    % complete-case analysis: only processes with every version judged
    % judge_repetitions times (an interrupted run must not bias the means)
    findall(D, member(judgment(D, _, _, _, _, _), Ts), Ds0), sort(Ds0, Ds1),
    judge_repetitions(NR),
    include(complete_domain(Ts, NR), Ds1, Ds),
    include(in_domains(Ds), Ts, TsC),
    version_mean(TsC, o, MO), version_mean(TsC, e, ME), version_mean(TsC, c, MC),
    D1 is ME - MO, D2 is ME - MC,
    ( D1 >= 1.0 -> P1 = pass ; P1 = fail ),
    ( D2 >= 0.5 -> P2 = pass ; P2 = fail ),
    findall(row(D, O, E, C), ( member(D, Ds), dmean(TsC, D, o, O), dmean(TsC, D, e, E), dmean(TsC, D, c, C) ), Rows),
    aggregate_all(count, ( member(row(_, O, E, _), Rows), E > O ), W),
    aggregate_all(count, ( member(row(_, O, E, _), Rows), E =:= O ), T),
    aggregate_all(count, ( member(row(_, O, E, _), Rows), E < O ), L).

complete_domain(Ts, NR, D) :-
    forall(member(V, [o, e, c]),
           aggregate_all(count, ( member(judgment(D, V, _, _, score(S), _), Ts), integer(S) ), NR)).
in_domains(Ds, judgment(D, _, _, _, _, _)) :- memberchk(D, Ds).

version_mean(Ts, V, M) :-
    findall(S, ( member(judgment(_, V, _, _, score(S), _), Ts), integer(S) ), Ss),
    ( Ss == [] -> M = 0 ; sum_list(Ss, Sum), length(Ss, K), M is Sum / K ).
dmean(Ts, D, V, M) :-
    findall(S, ( member(judgment(D, V, _, _, score(S), _), Ts), integer(S) ), Ss),
    ( Ss == [] -> M = 0 ; sum_list(Ss, Sum), length(Ss, K), M is Sum / K ).

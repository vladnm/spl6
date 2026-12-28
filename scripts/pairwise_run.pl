% pairwise_run.pl — pairwise preference driver (pre-registered 2026-10-18)
%
%   swipl -q -g "consult('scripts/pairwise_run'),run_rf2_versions,halt"
%   swipl -q -g "consult('scripts/pairwise_run'),run_pairs(pa),halt"     R vs O   (12 revised; LIVE)
%   swipl -q -g "consult('scripts/pairwise_run'),run_pairs(pb),halt"     RF2 vs R (all 20; LIVE)
%   swipl -q -g "consult('scripts/pairwise_run'),run_pair_stats,halt"

:- module(pairwise_run, [run_rf2_versions/0, run_pairs/1, run_pair_stats/0, run_control_versions/0, run_pair_stats2/0,
                         run_rf3_versions/0, run_pair_stats3/0,
                         run_local_calibration/0, run_local_calibration_stats/0, run_local_pg/0, run_local_pg_stats/0]).
:- use_module('../src/sempl_paths').

:- use_module(sempl(pairwise)).
:- discontiguous pairs/2.
:- use_module(sempl(believability), [render_structured/5]).
:- use_module('revise_run', [rf2_structure/2, rf3_structure/2]).
:- use_module(library(filesex), [directory_file_path/3]).
:- use_module(library(lists)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(library(readutil)).

root(R) :- module_property(pairwise_run, file(F)), file_directory_name(F, S), atomic_list_concat([S, '/..'], R).
path(Rel, P) :- root(R), atomic_list_concat([R, '/', Rel], P).
vfile(Dir, D, V, F) :- atomic_list_concat([Dir, '/', D, '_', V, '.txt'], Rel), path(Rel, F).
text(Dir, D, V, T) :- vfile(Dir, D, V, F), read_file_to_string(F, T, []).
out(F) :- path('records/revised/eval/pairwise.pl', F).

run_rf2_versions :-
    revise_run:domains(Ds),
    forall(member(D, Ds), ( rf2_structure(D, S), revise_run:actors(S, A),
                            render_structured(D, S, [], A, T),
                            vfile('records/revised/eval/versions', D, rf2, F),
                            once(setup_call_cleanup(open(F, write, St), write(St, T), close(St))) )),
    format("Wrote RF2 versions~n").

pairs(pa, Ps) :-
    revise_run:domains(Ds),
    findall(pair(D, r-RT, o-OT), ( member(D, Ds), revise_run:revised(D, _, _, revised(_)),
                                   text('records/revised/eval/versions', D, r, RT),
                                   text('records/filled/eval/versions', D, o, OT) ), Ps).
pairs(pb, Ps) :-
    revise_run:domains(Ds),
    findall(pair(D, rf2-XT, r-RT), ( member(D, Ds),
                                     text('records/revised/eval/versions', D, rf2, XT),
                                     text('records/revised/eval/versions', D, r, RT) ), Ps).

run_pairs(Tag) :- pairs(Tag, Ps), out(F), judge_pairs(Ps, Tag, F, []).

run_pair_stats :-
    out(F),
    forall(member(Tag-X-H-Margin, [pa-r-'H16'-0.60, pb-rf2-'H17'-0.60]),
           ( pair_stats(F, Tag, X, stats(n(N), preferred(X, K), rate(R), position_a_rate(PA), unparsed(U))),
             ( R >= Margin -> V = pass ; V = fail ),
             format("~w  ~w preferred in ~w of ~w (~3f; >= ~w) ~w   position-A rate ~3f   unparsed ~w~n",
                    [H, X, K, N, R, Margin, V, PA, U]) )).

% ===========================================================================
% Length control + v1/v2 (pre-registered 2026-10-18, follows Finding 19)
% ===========================================================================

r_ids(D, Ids) :- revise_run:revised(D, Acts, _, _), findall(I, member(action(I, _, _, _, _, _, _), Acts), Ids).

all_actions_of(S, As) :- findall(A, revise_run:sub_action(S, A), As).

%! control_structures(-Pairs) is det.  [D-RF2C, ...]
control_structures(Out) :-
    revise_run:domains(Ds),
    findall(D-S, ( member(D, Ds), rf2_structure(D, S) ), DS),
    findall(D-f(A, T, O, X), ( member(D-S, DS), r_ids(D, Ids), all_actions_of(S, As),
                               member(action(I, _, A, T, O, X, _), As), \+ memberchk(I, Ids) ), Pool0),
    set_random(seed(1)), random_permutation(Pool0, Pool),
    foldl(control_one, DS, Pool-[], _-Rev), reverse(Rev, Out).

control_one(D-S, Pool0-Acc, Pool-[D-SC | Acc]) :-
    r_ids(D, Ids),
    nb_setval(pc_pool, Pool0),
    skeleton:map_actions(pairwise_run:swap_added(D, Ids), S, SC),
    nb_getval(pc_pool, Pool).

swap_added(D, Ids, action(I, V, A, T, O, X, _), action(I, V, A2, T2, O2, X2, R2)) :-
    (   memberchk(I, Ids)
    ->  A2 = A, T2 = T, O2 = O, X2 = X
    ;   nb_getval(pc_pool, P0),
        (   append(Before, [D2-f(A2, T2, O2, X2) | After], P0), D2 \== D
        ->  append(Before, After, P1), append(P1, [D2-f(A2, T2, O2, X2)], P2)   % rotate: reuse later
        ;   P0 = [_-f(A2, T2, O2, X2) | _], P2 = P0
        ), !,
        nb_setval(pc_pool, P2)
    ),
    atomic_list_concat([O2, ':', V], R2).

run_control_versions :-
    control_structures(Cs),
    forall(member(D-S, Cs), ( revise_run:actors(S, A), render_structured(D, S, [], A, T),
                              vfile('records/revised/eval/versions', D, rf2c, F),
                              once(setup_call_cleanup(open(F, write, St), write(St, T), close(St))) )),
    forall(member(D-_, Cs), ( text('records/revised/eval/versions', D, rf2, T1),
                              text('records/revised/eval/versions', D, rf2c, T2),
                              split_string(T1, " \n", " \n", W1), split_string(T2, " \n", " \n", W2),
                              length(W1, N1), length(W2, N2),
                              format("  ~w~t~28| RF2 ~w words   RF2C ~w words~n", [D, N1, N2]) )).

pairs(pc, Ps) :-
    revise_run:domains(Ds),
    findall(pair(D, rf2-XT, rf2c-CT), ( member(D, Ds),
                                       text('records/revised/eval/versions', D, rf2, XT),
                                       text('records/revised/eval/versions', D, rf2c, CT) ), Ps).
pairs(pd, Ps) :-
    revise_run:domains(Ds),
    findall(pair(D, rf2-XT, rf-FT), ( member(D, Ds),
                                     text('records/revised/eval/versions', D, rf2, XT),
                                     text('records/revised/eval/versions', D, rf, FT) ), Ps).

run_pair_stats2 :-
    out(F),
    forall(member(Tag-X-H, [pc-rf2-'H18', pd-rf2-'H19']),
           ( pair_stats(F, Tag, X, stats(n(N), preferred(X, K), rate(R), position_a_rate(PA), unparsed(U))),
             ( R >= 0.60 -> V = pass ; V = fail ),
             format("~w  ~w preferred in ~w of ~w (~3f; >= 0.6) ~w   position-A rate ~3f   unparsed ~w~n",
                    [H, X, K, N, R, V, PA, U]) )).

% ===========================================================================
% Synthesis v3 (pre-registered 2026-10-18, follows Finding 20)
% ===========================================================================

run_rf3_versions :-
    revise_run:domains(Ds),
    forall(member(D, Ds), ( rf3_structure(D, S), revise_run:actors(S, A),
                            render_structured(D, S, [], A, T),
                            vfile('records/revised/eval/versions', D, rf3, F),
                            once(setup_call_cleanup(open(F, write, St), write(St, T), close(St))) )),
    forall(member(D, Ds), ( text('records/revised/eval/versions', D, rf3, T3),
                            text('records/revised/eval/versions', D, rf2, T2),
                            ( T3 == T2 -> Same = same ; Same = differs ),
                            format("  ~w~t~28| ~w~n", [D, Same]) )).

pairs(pe, Ps) :-
    revise_run:domains(Ds),
    findall(pair(D, rf3-XT, rf2-YT), ( member(D, Ds),
                                      text('records/revised/eval/versions', D, rf3, XT),
                                      text('records/revised/eval/versions', D, rf2, YT),
                                      XT \== YT ), Ps).
pairs(pf, Ps) :-
    revise_run:domains(Ds),
    findall(pair(D, rf3-XT, rf-YT), ( member(D, Ds),
                                     text('records/revised/eval/versions', D, rf3, XT),
                                     text('records/revised/eval/versions', D, rf, YT) ), Ps).

finding20(bank_reconciliation). finding20(general_ledger_posting). finding20(internal_controls_audit_2).

run_pair_stats3 :-
    out(F), read_file_to_terms(F, Ts, []),
    forall(member(Tag-H, [pe-'H20', pf-'H21']),
           ( pair_stats(F, Tag, rf3, stats(n(N), preferred(rf3, K), rate(R), position_a_rate(PA), unparsed(U))),
             ( R >= 0.60 -> V = pass ; V = fail ),
             format("~w  rf3 preferred in ~w of ~w (~3f; >= 0.6) ~w   position-A rate ~3f   unparsed ~w~n",
                    [H, K, N, R, V, PA, U]),
             subset_rate(Ts, Tag, in, KI, NI), subset_rate(Ts, Tag, out, KO, NO),
             format("     Finding-20 processes: ~w of ~w    others: ~w of ~w~n", [KI, NI, KO, NO]),
             findall(D, member(pair_judgment(Tag, D, _, _, _, _, _), Ts), Ds0), sort(Ds0, Ds),
             forall(member(D, Ds),
                    ( findall(P, member(pair_judgment(Tag, D, _, _, _, preferred(P), _), Ts), Ps),
                      format("       ~w~t~32|~w~n", [D, Ps]) )) )).

subset_rate(Ts, Tag, Which, K, N) :-
    findall(P, ( member(pair_judgment(Tag, D, _, _, choice(C), preferred(P), _), Ts), C \== unparsed,
                 ( finding20(D) -> Which == in ; Which == out ) ), Ps),
    length(Ps, N), aggregate_all(count, member(rf3, Ps), K).

% Infrastructure correction (2026-10-18): the 25 empty P-e/P-f replies stopped at
% max_tokens (300) before any text. Re-run once each, same A/B order, at 1000 tokens;
% recorded as pair_retry/7 beside (never replacing) the original pair_judgment.
run_retry_unparsed :-
    out(F), read_file_to_terms(F, Ts, []),
    findall(Tag-D-R, ( member(pair_judgment(Tag, D, R, _, choice(unparsed), _, _), Ts),
                       memberchk(Tag, [pe, pf]),
                       \+ memberchk(pair_retry(Tag, D, R, _, _, _, _), Ts) ), Todo),
    forall(member(Tag-D-R, Todo), retry_one(F, Tag, D, R)).

retry_one(F, Tag, D, R) :-
    pairs(Tag, Ps), memberchk(pair(D, XN-XT, YN-YT), Ps),
    ( R mod 2 =:= 1 -> A = XN-XT, B = YN-YT ; A = YN-YT, B = XN-XT ),
    A = AN-AT, B = BN-BT,
    pairwise:pair_prompt(AT, BT, P), pairwise:judge_model(M),
    llm_adapter:anthropic_messages(P, [model(M), max_tokens(1000)], Res),
    (   Res = ok(Reply, Model, Stop, _, _)
    ->  atomic_list_concat([Tag, '_retry'], RT), pairwise:save_raw(F, RT, D, R, Reply),
        pairwise:parse_choice(Reply, C),
        ( C == 'A' -> Pref = AN ; C == 'B' -> Pref = BN ; Pref = unparsed ),
        once(setup_call_cleanup(open(F, append, S),
             format(S, '~q.~n', [pair_retry(Tag, D, R, a(AN), choice(C), preferred(Pref), stop(Model, Stop))]),
             close(S))),
        format("  retry ~w ~w #~w: ~w (~w, ~w)~n", [Tag, D, R, C, Pref, Stop])
    ;   format("  retry ~w ~w #~w ERROR ~q~n", [Tag, D, R, Res])
    ).

% ===========================================================================
% v3 held-out replication, Amendment 1 (pre-registered 2026-11-06): calibrate
% the local judge on the recorded Opus pairs, then judge P-g with it alone
% ===========================================================================
%
%   swipl -q -g "consult('scripts/pairwise_run'),run_local_calibration,halt"   (LOCAL)
%   swipl -q -g "consult('scripts/pairwise_run'),run_local_calibration_stats,halt"
%   swipl -q -g "consult('scripts/pairwise_run'),run_local_pg,halt"            (LOCAL; gated)
%   swipl -q -g "consult('scripts/pairwise_run'),run_local_pg_stats,halt"
%
% P-e is NOT in the calibration set: its answer would be the H22 result itself.

local_out(F) :- path('records/revised/eval/pairwise_local.pl', F).
calibration_tag(T) :- member(T, [pa, pb, pc, pd, pf]).
tested(pa, r). tested(pb, rf2). tested(pc, rf2). tested(pd, rf2). tested(pe, rf3). tested(pf, rf3). tested(pg, rf3).

local_options(Reps, [judge(local), reps(Reps), max_tokens(1000)]).

run_local_calibration :-
    local_out(F),
    % Determinism check: the first 10 P-a pairs also get repetition 3.
    pairs(pa, PA), length(First, 10), append(First, RestA, PA),
    local_options([1, 2, 3], O3), judge_pairs(First, pa, F, O3),
    (   deterministic(F, First) -> Reps = [1, 2], format("Determinism check: rep 3 = rep 1 on all 10~n")
    ;   Reps = [1, 2, 3, 4], format("Determinism check FAILED: running all four repetitions~n")
    ),
    local_options(Reps, O), judge_pairs(First, pa, F, O), judge_pairs(RestA, pa, F, O),
    forall(( calibration_tag(T), T \== pa ), ( pairs(T, Ps), judge_pairs(Ps, T, F, O) )).

deterministic(F, Pairs) :-
    read_file_to_terms(F, Ts, []),
    forall(member(pair(D, _, _), Pairs),
           ( memberchk(pair_judgment(pa, D, 1, _, choice(C1), _, _), Ts),
             memberchk(pair_judgment(pa, D, 3, _, choice(C3), _, _), Ts),
             C1 == C3 )).

%  Majority winner per (Tag, Domain) among parsed judgments: Version | tie.
majority(Ts, Tag, D, W) :-
    tested(Tag, X),
    findall(P, ( member(pair_judgment(Tag, D, _, _, choice(C), preferred(P), _), Ts), C \== unparsed ), Ps),
    aggregate_all(count, member(X, Ps), KX), length(Ps, N), KY is N - KX,
    (   KX > KY -> W = X ; KY > KX -> W = other ; W = tie ).

rate(Ts, Tag, R, N) :-
    tested(Tag, X),
    findall(P, ( member(pair_judgment(Tag, _, _, _, choice(C), preferred(P), _), Ts), C \== unparsed ), Ps),
    length(Ps, N), aggregate_all(count, member(X, Ps), K),
    ( N > 0 -> R is K / N ; R = 0 ).

calibration_verdict(Verdict) :-
    out(FO), local_out(FL),
    read_file_to_terms(FO, TO0, []), read_file_to_terms(FL, TL, []),
    include([T]>>(T = pair_judgment(_, _, _, _, _, _, _)), TO0, TO),
    % C1 agreement on pairs where Opus had a majority
    findall(T-D, ( calibration_tag(T), member(pair_judgment(T, D, _, _, _, _, _), TO) ), K0), sort(K0, Keys),
    findall(a(T, D, WO, WL), ( member(T-D, Keys), majority(TO, T, D, WO), WO \== tie,
                               ( majority(TL, T, D, WL0) -> WL = WL0 ; WL = missing ) ), As),
    length(As, NA), aggregate_all(count, ( member(a(_, _, W, W2), As), W == W2 ), Agree),
    aggregate_all(count, ( member(T-D, Keys), majority(TO, T, D, tie) ), OpusTies),
    C1 is Agree / max(1, NA),
    % C2 sensitivity on the tags Opus decided at >= 85%
    findall(c2(T, RO, RL), ( calibration_tag(T), rate(TO, T, RO, _), RO >= 0.85, rate(TL, T, RL, _) ), C2s),
    ( forall(member(c2(_, _, RL), C2s), RL >= 0.70) -> C2 = pass ; C2 = fail ),
    % C3 order bias, C4 parsing (local, calibration tags)
    findall(C, ( member(pair_judgment(T, _, _, _, choice(C), _, _), TL), calibration_tag(T) ), Cs),
    length(Cs, NL), aggregate_all(count, member('A', Cs), KA), aggregate_all(count, member(unparsed, Cs), KU),
    NP is NL - KU, PA is KA / max(1, NP), U is KU / max(1, NL),
    ( C1 >= 0.70 -> V1 = pass ; V1 = fail ),
    ( PA >= 0.35, PA =< 0.65 -> V3 = pass ; V3 = fail ),
    ( U =< 0.05 -> V4 = pass ; V4 = fail ),
    ( [V1, C2, V3, V4] == [pass, pass, pass, pass] -> Overall = pass ; Overall = fail ),
    Verdict = calibration(Overall,
                          c1(V1, Agree, NA, C1, opus_ties(OpusTies)),
                          c2(C2, C2s),
                          c3(V3, position_a(PA)),
                          c4(V4, unparsed(KU, NL)),
                          disagreements(NA, As)).

run_local_calibration_stats :-
    calibration_verdict(calibration(O, C1, C2, C3, C4, disagreements(_, As))),
    format("Calibration (Amendment 1): ~w~n  ~q~n  ~q~n  ~q~n  ~q~n", [O, C1, C2, C3, C4]),
    format("  Pairs where the judges' majority winners differ:~n"),
    forall(( member(a(T, D, WO, WL), As), WO \== WL ), format("    ~w ~w  opus=~w local=~w~n", [T, D, WO, WL])).

%  P-g: RF3 vs RF2, unfitted processes whose texts differ, repetitions 1-2. Gated.
pairs(pg, Ps) :- pairs(pe, Ps0), exclude([pair(D, _, _)]>>finding20(D), Ps0, Ps).

run_local_pg :-
    (   calibration_verdict(calibration(pass, _, _, _, _, _))
    ->  local_out(F), pairs(pg, Ps), length(Ps, N),
        format("Calibration passed. P-g: ~w unfitted pairs~n", [N]),
        local_options([1, 2], O), judge_pairs(Ps, pg, F, O)
    ;   format("Calibration did not pass: the local judge is not used for H22 (Amendment 1).~n")
    ).

run_local_pg_stats :-
    local_out(F), read_file_to_terms(F, Ts, []),
    rate(Ts, pg, R, N),
    (   R >= 0.60 -> V = pass ; R >= 0.50 -> V = not_established_run_opus_tiebreak ; V = fail ),
    format("H22 (local judge): rf3 preferred in ~3f of ~w parsed P-g judgments -> ~w~n", [R, N, V]),
    findall(D, member(pair_judgment(pg, D, _, _, _, _, _), Ts), Ds0), sort(Ds0, Ds),
    forall(member(D, Ds), ( findall(P, member(pair_judgment(pg, D, _, _, _, preferred(P), _), Ts), Ps),
                            format("    ~w~t~32|~w~n", [D, Ps]) )).

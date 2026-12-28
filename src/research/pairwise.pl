% pairwise.pl — blind pairwise preference (pre-registered 2026-10-18, Finding 17)
%
% An absolute 1-5 believability rating saturates at 3 for written process
% descriptions (Finding 17). This asks the judge only WHICH of two versions is more
% like how a real organisation runs the process. Four calls per pair, the order
% balanced (the first version is "A" in reps 1 and 3, "B" in 2 and 4); every reply is
% recorded and the statistics replay offline.
%
% Exported predicates:
%   pair_prompt/3      +TextA, +TextB, -Prompt
%   judge_pairs/4      +Pairs, +Tag, +File, +Options      (LIVE; resumable)
%                      Options (defaults = the 2026-10-18 Opus harness):
%                        judge(anthropic | local)  local = llm_adapter:local_messages/3,
%                                                  the pinned local model (Amendment 1,
%                                                  2026-11-06)
%                        reps(Reps)                default [1, 2, 3, 4]
%                        max_tokens(N)             default 300 (anthropic), 1000 (local)
%                      With judge(local) the stop reason is recorded as
%                      pair_stop(Tag, Domain, Rep, Stop); a `length` stop is unparsed.
%   pair_stats/4       +File, +Tag, +TestedVersion, -Stats

:- module(pairwise, [pair_prompt/3, judge_pairs/4, pair_stats/4]).
:- use_module('../sempl_paths').

:- use_module(sempl(llm_adapter), [anthropic_messages/3, local_messages/3]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).

judge_model('claude-opus-5-5').

pair_prompt(TA, TB, Prompt) :-
    format(atom(Prompt),
'Here are two descriptions of how an organisation carries out the same process.\n\n\c
Description A:\n~w\n\nDescription B:\n~w\n\n\c
Which of these two descriptions is more like how a real organisation actually runs this\n\c
process? Reply EXACTLY "A" or "B" on the first line, then one sentence why.', [TA, TB]).

%! judge_pairs(+Pairs, +Tag, +File, +Options) is det.
%  Pairs = [pair(Domain, XName-XText, YName-YText), ...]: X is the version under test.
judge_pairs(Pairs, Tag, File, Options) :-
    ( exists_file(File) -> read_file_to_terms(File, Ts, []) ; Ts = [] ),
    ( memberchk(judge(J), Options) -> true ; J = anthropic ),
    ( memberchk(reps(Reps), Options) -> true ; Reps = [1, 2, 3, 4] ),
    ( memberchk(max_tokens(MT), Options) -> true ; default_max_tokens(J, MT) ),
    forall(( member(pair(D, XN-XT, YN-YT), Pairs), member(R, Reps),
             \+ memberchk(pair_judgment(Tag, D, R, _, _, _, _), Ts) ),
           ( ( R mod 2 =:= 1 -> A = XN-XT, B = YN-YT ; A = YN-YT, B = XN-XT ),
             A = AN-AT, B = BN-BT,
             pair_prompt(AT, BT, P),
             judge_call(J, P, MT, Res),
             (   Res = ok(Reply, Model, Stop, _, _)
             ->  save_raw(File, Tag, D, R, Reply),
                 (   length_stop(Stop) -> C = unparsed ; parse_choice(Reply, C) ),
                 ( C == 'A' -> Pref = AN ; C == 'B' -> Pref = BN ; Pref = unparsed ),
                 split_string(Reply, "\n", "", [_ | Why0]), atomic_list_concat(Why0, ' ', Why),
                 once(setup_call_cleanup(open(File, append, S),
                      ( format(S, '~q.~n', [pair_judgment(Tag, D, R, a(AN), choice(C), preferred(Pref), why(Model, Why))]),
                        ( J == local -> format(S, '~q.~n', [pair_stop(Tag, D, R, Stop)]) ; true ) ),
                      close(S))),
                 format("  ~w ~w #~w: A=~w -> ~w (~w)~n", [Tag, D, R, AN, C, Pref])
             ;   format("  ~w ~w #~w ERROR ~q~n", [Tag, D, R, Res])
             ) )).

default_max_tokens(anthropic, 300).
default_max_tokens(local, 1000).

judge_call(anthropic, P, MT, Res) :- judge_model(M), anthropic_messages(P, [model(M), max_tokens(MT)], Res).
judge_call(local, P, MT, Res) :- local_messages(P, [max_tokens(MT)], Res).

length_stop(Stop) :- memberchk(Stop, [length, "length", max_tokens, "max_tokens"]).

%  Every raw reply is kept beside its record, in <record>_raw/<tag>_<domain>_<rep>.txt:
%  pairwise.pl -> pairwise_raw/, pairwise_local.pl -> pairwise_local_raw/. One
%  directory per record file, so two judges never overwrite each other's replies
%  (they did until 2026-11-06; see the v3 held-out replication status).
save_raw(File, Tag, D, R, Reply) :-
    file_name_extension(Base, _, File), atomic_list_concat([Base, '_raw'], RD),
    make_directory_path(RD),
    format(atom(F), '~w/~w_~w_~w.txt', [RD, Tag, D, R]),
    setup_call_cleanup(open(F, write, S), write(S, Reply), close(S)).

parse_choice(Reply, C) :-
    split_string(Reply, "\n", " \t\r\"'*.`", [First | _]),
    ( First == "A" -> C = 'A' ; First == "B" -> C = 'B' ; C = unparsed ).

%! pair_stats(+File, +Tag, +X, -Stats) is det.
%  X = the version under test. stats(n(N), preferred(X, K), rate(Rate),
%  position_a_rate(PA), unparsed(U)). No yall closures (they can drop captures).
pair_stats(File, Tag, X, stats(n(N), preferred(X, K), rate(Rate), position_a_rate(PA), unparsed(U))) :-
    read_file_to_terms(File, Ts0, []),
    findall(T, ( member(T, Ts0), T = pair_judgment(Tag, _, _, _, _, _, _) ), Ts),
    findall(T, ( member(T, Ts), T = pair_judgment(_, _, _, _, choice(C), _, _), C \== unparsed ), Parsed),
    length(Ts, NAll), length(Parsed, N), U is NAll - N,
    aggregate_all(count, member(pair_judgment(_, _, _, _, _, preferred(X), _), Parsed), K),
    aggregate_all(count, member(pair_judgment(_, _, _, _, choice('A'), _, _), Parsed), KA),
    ( N > 0 -> Rate is K / N, PA is KA / N ; Rate = 0, PA = 0 ).

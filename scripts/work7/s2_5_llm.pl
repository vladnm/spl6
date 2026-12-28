% s2_5_llm.pl — Work 7 S2-5: the language-model reviewer baseline (recorded).
%   swipl scripts/work7/s2_5_llm.pl steps   -> benchmark/llm/steps.txt
%   swipl scripts/work7/s2_5_llm.pl run     -> benchmark/llm/reply_<vocab>.txt (replay if present)
% The prompts are built by scripts/work7/s2_5_llm_prompts.py from steps.txt and the
% B1 inventory; the model is the pinned claude-sonnet-5, as in B1.
:- use_module('../../src/sempl_paths').
:- use_module(sempl(llm_adapter), [anthropic_messages/3, anthropic_model/1]).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(library(readutil)).
:- use_module(library(sha)).

steps :-
    findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds),
    sempl_path('records/work7/stage2/benchmark/llm/steps.txt', F),
    setup_call_cleanup(open(F, write, S),
        forall(member(D, Ds),
               ( format(S, "PROCESS ~w~n", [D]),
                 once(process_actions(D, As)),
                 forall(member(action(I, V, A, T, O, X, R), As),
                        format(S, "  ~w: ~w ~w ~w (tool ~w; counterpart or input ~w) -> ~w~n", [I, A, V, O, T, X, R])) )),
        close(S)).

run :-
    anthropic_model(M),
    forall(member(V, [schemaorg, provo, org, odrl, pplan]),
           ( format(atom(PR), 'records/work7/stage2/benchmark/llm/prompt_~w.txt', [V]), sempl_path(PR, PF),
             format(atom(RR), 'records/work7/stage2/benchmark/llm/reply_~w.txt', [V]), sempl_path(RR, RF),
             (   exists_file(RF) -> format("~w: replay~n", [V])
             ;   read_file_to_string(PF, P, []),
                 anthropic_messages(P, [model(M), max_tokens(16000), wall_limit(600)], Res),
                 (   Res = ok(Text, Model, Stop, In, Out)
                 ->  sha_hash(P, H, []), hash_atom(H, HA),
                     setup_call_cleanup(open(RF, write, S),
                        format(S, "% model: ~w  stop: ~w  tokens_in: ~w  tokens_out: ~w  prompt_sha1: ~w~n~w",
                               [Model, Stop, In, Out, HA, Text]), close(S)),
                     format("~w: ~w ~w tokens out~n", [V, Model, Out])
                 ;   format("~w: FAILED ~w~n", [V, Res])
                 )
             ) )).

main :- current_prolog_flag(argv, A), ( memberchk(steps, A) -> steps ; memberchk(run, A) -> run ; true ).
:- initialization(main, main).

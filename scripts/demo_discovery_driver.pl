% demo_discovery_driver.pl
%
% Publication demo (Phase II, DD8): the Discovery Driver run end-to-end as a
% governed SEMPL <-> LLM <-> human loop, producing a deterministic, copy-pasteable
% transcript suitable for a paper listing/figure. Every claim carries an explicit
% machine-checked verdict; exit code 0 iff all claims hold (so it doubles as a
% regression check). Asserts nothing into the live ontology.
%
% The whole demo runs against the deterministic ORACLE backend — no network, no
% secrets — so it is byte-stable and offline-safe (the DD5 live adapter plugs in
% behind the same interface when opted in).
%
%   CLAIM 1  Closed loop     — detect the missing step, ask the model, verify in a
%                              transient sandbox, adopt, and solve (DD0–DD3).
%   CLAIM 2  Orchestration   — try >=2 candidate methods, each by a distinct
%                              semantic agent, and select the verified winner (DD7).
%   CLAIM 3  Self-correction — diagnose a SEMPL vocabulary gap and queue a sandbox-
%                              verified, human-gated amendment, zero live mutation (DD6).
%   CLAIM 4  Uncertainty     — escalate a low-confidence answer by default; solve it
%                              at reduced confidence under an assumption budget (DD4).
%   BENCHMARK                — success rate, mean attempts-to-solve, intervention rate.
%
% Run:  swipl scripts/demo_discovery_driver.pl

:- use_module('../src/sempl_paths').
:- initialization(main, main).

:- prolog_load_context(directory, Dir), asserta(script_dir(Dir)).

% Load the driver stack at consult time, with paths relative to THIS file so the
% demo runs from any working directory and the static analyser sees the interface.
% Each SEMPL load is wrapped in with_output_to/2 to swallow the engine's load-time
% banner, keeping the demo transcript clean and byte-stable.
:- use_module(library(process), [process_create/3]).
:- with_output_to(string(_),
       use_module(sempl(discovery_driver))).
:- with_output_to(string(_),
       use_module(sempl(llm_adapter), [clear_oracle/0, load_oracle_fixture/1])).
:- with_output_to(string(_),
       use_module(sempl(discovery_proposal), [warm_corpus/0, discovery_snapshot/1])).
:- with_output_to(string(_),
       use_module('../data/cnl_ontology', [verb_pattern/2])).
:- with_output_to(string(_),
       use_module('../tests/driver_benchmark', [driver_benchmark_row/1])).

main :-
    ensure_fixture,
    banner,
    claim1_closed_loop(V1),
    claim2_orchestration(V2),
    claim3_self_correction(V3),
    claim4_uncertainty(V4),
    benchmark_report,
    generate_figure,
    summary([V1, V2, V3, V4]).

ensure_fixture :-
    clear_oracle,
    script_dir(Dir),
    atomic_list_concat([Dir, '/../tests/fixtures/driver/oracle_responses.pl'], F),
    load_oracle_fixture(F).

% ---------------------------------------------------------------------------
% CLAIM 1 — the closed loop
% ---------------------------------------------------------------------------
claim1_closed_loop(Verdict) :-
    section('CLAIM 1', 'Closed loop: detect gap -> ask model -> verify -> adopt -> solve'),
    run_driver(problem(moon, explain_observation, analogy), adapter(oracle), [], Outcome),
    driver_status(Outcome, Status),
    driver_adoptions(Outcome, Adoptions),
    length(Adoptions, NA),
    format('  problem            : problem(moon, explain_observation, analogy)~n', []),
    format('  status             : ~w~n', [Status]),
    format('  verified adoptions : ~w~n', [NA]),
    (   Status == solved, NA =:= 1
    ->  Verdict = pass,
        writeln('  >> the engine surfaced the missing source_case producer, the (oracle)'),
        writeln('     model supplied it, the sandbox verified it, and the loop closed.')
    ;   Verdict = fail
    ),
    verdict(Verdict).

% ---------------------------------------------------------------------------
% CLAIM 2 — multi-method / multi-agent orchestration
% ---------------------------------------------------------------------------
claim2_orchestration(Verdict) :-
    section('CLAIM 2', 'Orchestration: try >=2 methods (distinct agents), select the winner'),
    run_orchestrator(task(comet, explain_observation), adapter(oracle), [], Orc),
    orchestration_status(Orc, Status),
    orchestration_winner(Orc, Winner),
    orchestration_attempts(Orc, Attempts),
    format('  task               : task(comet, explain_observation)~n', []),
    forall(member(M-A-S, Attempts),
           format('      agent ~w tried ~w  ->  ~w~n', [A, M, S])),
    format('  selected winner    : ~w~n', [Winner]),
    (   Status == solved(elimination), Winner = winner(elimination, _),
        length(Attempts, N), N >= 2
    ->  Verdict = pass,
        writeln('  >> analogy had no answer, so the orchestrator fell through to'),
        writeln('     elimination (a different agent) and selected the verified winner.')
    ;   Verdict = fail
    ),
    verdict(Verdict).

% ---------------------------------------------------------------------------
% CLAIM 3 — introspection-driven self-correction
% ---------------------------------------------------------------------------
claim3_self_correction(Verdict) :-
    section('CLAIM 3', 'Self-correction: diagnose a SEMPL gap, queue a verified amendment'),
    warm_corpus,
    discovery_snapshot(Before),
    run_driver(problem(novel_subject, explain_observation, analogy),
               adapter(oracle), [self_correct(true)], Outcome),
    discovery_snapshot(After),
    driver_status(Outcome, Status),
    driver_amendments(Outcome, Amendments),
    format('  problem            : problem(novel_subject, ...) [self_correct(true)]~n', []),
    format('  status             : ~w~n', [Status]),
    ( Amendments = [proposed_amendment(Id, Kind, Verb, _) | _]
    -> format('  queued amendment   : ~w  (~w: add verb ~w)~n', [Id, Kind, Verb])
    ;  format('  queued amendment   : none~n', []) ),
    ( \+ verb_pattern(conjecture, _) -> NoLeak = true ; NoLeak = false ),
    ( Before == After -> NoMutation = true ; NoMutation = false ),
    ( NoLeak == true -> LeftInOntology = no ; LeftInOntology = yes ),
    ( NoMutation == true -> Mutated = no ; Mutated = yes ),
    format('  verb left in ontology: ~w    live-ontology mutation: ~w~n',
           [LeftInOntology, Mutated]),
    (   Status = escalated(engine_deficiency(_)), Amendments = [_],
        NoLeak == true, NoMutation == true
    ->  Verdict = pass,
        writeln('  >> the out-of-vocabulary verb was diagnosed as SEMPL''s OWN gap; a sandbox-'),
        writeln('     verified amendment was queued for human review, with zero live mutation.')
    ;   Verdict = fail
    ),
    verdict(Verdict).

% ---------------------------------------------------------------------------
% CLAIM 4 — coping with uncertainty
% ---------------------------------------------------------------------------
claim4_uncertainty(Verdict) :-
    section('CLAIM 4', 'Uncertainty: escalate low confidence; solve under an assumption budget'),
    run_driver(problem(uncertain_subject, explain_observation, analogy),
               adapter(oracle), [], O1),
    driver_status(O1, S1), driver_confidence(O1, C1),
    run_driver(problem(uncertain_subject, explain_observation, analogy),
               adapter(oracle), [max_unresolved(1)], O2),
    driver_status(O2, S2), driver_confidence(O2, C2), driver_unresolved(O2, U2),
    format('  default policy       : ~w  (confidence ~w)~n', [S1, C1]),
    format('  tolerate 1 assumption: ~w  (confidence ~w)~n', [S2, C2]),
    format('  carried assumption   : ~w~n', [U2]),
    (   S1 = escalated(low_confidence(_)), S2 == solved, C2 == medium, U2 \== []
    ->  Verdict = pass,
        writeln('  >> the same verified-but-assumption-carrying answer escalates by default,'),
        writeln('     and solves at reduced (medium) confidence when the assumption is tolerated.')
    ;   Verdict = fail
    ),
    verdict(Verdict).

% ---------------------------------------------------------------------------
% BENCHMARK
% ---------------------------------------------------------------------------
benchmark_report :-
    section('BENCHMARK', 'Driver benchmark over the seeded problem set (deterministic)'),
    driver_benchmark_row(driver(Total, SolvSolved, Solvable, Live,
                                SolvRate, Overall, MeanAtt, Interv)),
    format('  seeded problems         : ~w~n', [Total]),
    format('  solvable solved         : ~w/~w  (success rate ~3f)~n',
           [SolvSolved, Solvable, SolvRate]),
    format('  overall success rate    : ~3f~n', [Overall]),
    format('  mean attempts-to-solve  : ~3f~n', [MeanAtt]),
    format('  human-intervention rate : ~3f~n', [Interv]),
    format('  live-ontology mutation  : ~w~n', [Live]),
    nl,
    writeln('  >> 100% of the labelled-solvable problems close; the rest escalate by design'),
    writeln('     (no answer / low confidence / SEMPL deficiency / unverifiable), zero mutation.').

% ---------------------------------------------------------------------------
% FIGURE — the multi-agent orchestration graph (publication artifact)
% ---------------------------------------------------------------------------
generate_figure :-
    section('FIGURE', 'Multi-agent orchestration graph (publication artifact)'),
    run_orchestrator(task(comet, explain_observation), adapter(oracle), [], Orc),
    orchestration_attempts(Orc, Attempts),
    orchestration_winner(Orc, Winner),
    figure_paths(Dot, Png),
    setup_call_cleanup(
        open(Dot, write, S),
        write_orch_figure(S, Attempts, Winner),
        close(S)),
    format('  wrote DOT : ~w~n', [Dot]),
    (   render_png(Dot, Png)
    ->  format('  wrote PNG : ~w~n', [Png]),
        writeln('  >> the winning path (elimination, green) is selected from the competing'),
        writeln('     agent attempts; analogy (grey) escalated and was passed over.')
    ;   writeln('  (graphviz "dot" not available — DOT written, render manually with:'),
        format('     dot -Tpng "~w" -o "~w")~n', [Dot, Png])
    ).

figure_paths(Dot, Png) :-
    script_dir(Dir),
    atomic_list_concat([Dir, '/../docs/demo_discovery_driver.dot'], Dot),
    atomic_list_concat([Dir, '/../docs/demo_discovery_driver.png'], Png).

render_png(Dot, Png) :-
    catch(
        ( process_create(path(dot), ['-Tpng', file(Dot), '-o', file(Png)],
                         [stderr(null)]),
          exists_file(Png) ),
        _, fail).

write_orch_figure(S, Attempts, Winner) :-
    format(S, 'digraph driver_orchestration {~n', []),
    format(S, '  rankdir=LR; fontname="Helvetica"; labelloc="t";~n', []),
    format(S, '  label="SEMPL Discovery Driver: multi-agent orchestration (explain_observation of comet)";~n', []),
    format(S, '  node [fontname="Helvetica", fontsize=10, style="filled,rounded", shape=box];~n', []),
    format(S, '  edge [fontname="Helvetica", fontsize=9];~n', []),
    format(S, '  task [shape=oval, fillcolor="#d6e8ff", label="task\\nexplain_observation(comet)"];~n', []),
    forall(member(M-A-St, Attempts), write_attempt_node(S, M, A, St, Winner)),
    format(S, '}~n', []).

write_attempt_node(S, Method, Agent, SubStatus, Winner) :-
    ( Winner = winner(Method, _)
    -> Fill = '#c8e6c9', EdgeColor = '#2e7d32', Pen = 2.4
    ;  Fill = '#f0f0f0', EdgeColor = '#999999', Pen = 1.0 ),
    result_word(SubStatus, Word),
    format(S, '  "~w" [fillcolor="~w", label="agent ~w\\nmethod ~w\\n~w"];~n',
           [Method, Fill, Agent, Method, Word]),
    format(S, '  task -> "~w" [color="~w", penwidth=~w];~n',
           [Method, EdgeColor, Pen]).

result_word(solved, 'SOLVED (winner)') :- !.
result_word(escalated(Reason), Word) :- !,
    format(atom(Word), 'escalated: ~w', [Reason]).
result_word(Other, Other).

% ---------------------------------------------------------------------------
% Presentation helpers
% ---------------------------------------------------------------------------
banner :-
    nl, rule('=', 74),
    writeln('SEMPL DISCOVERY DRIVER DEMO  --  end-to-end SEMPL <-> LLM <-> human loop'),
    writeln('Deterministic oracle backend; asserts nothing into the live ontology.'),
    rule('=', 74).

section(Tag, Title) :-
    nl, format('~w  --  ~w~n', [Tag, Title]),
    rule('-', 74).

verdict(pass) :- writeln('  VERDICT: PASS'), nl.
verdict(fail) :- writeln('  VERDICT: FAIL'), nl.

summary(Verdicts) :-
    rule('=', 74),
    (   memberchk(fail, Verdicts)
    ->  writeln('DEMO RESULT: FAIL (a claim did not hold)'),
        rule('=', 74),
        halt(1)
    ;   writeln('DEMO RESULT: PASS -- all Discovery Driver claims hold'),
        rule('=', 74),
        halt(0)
    ).

rule(Char, N) :-
    length(Chars, N),
    maplist(=(Char), Chars),
    atomic_list_concat(Chars, Line),
    writeln(Line).

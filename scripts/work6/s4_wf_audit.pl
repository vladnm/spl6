% s4_wf_audit.pl — Work 6 S4: where does the engine read "not listed" as "false"?
%
%   swipl scripts/work6/s4_wf_audit.pl  -> records/work6/s4/sites.tsv, results.md
%
% Claim-spec: docs/sempl_next_steps.md, "Work 6 declarative tasks S2–S5", S4. Every
% registry predicate the D-3 NAF audit names at a closed_world_registry site is wrapped
% (library(prolog_wrap): observation only, the wrapped predicate's answers are unchanged).
% Each FAILING call is classified by wf_registry: subject known (false is right) or
% unknown (the honest answer is undefined), and attributed to the src/ clause that made
% it, hence to the site. Two workloads:
%   A. the guardrail benchmark (scripts/benchmark_guardrails.pl, one summary run);
%   B. seeded: sales with one step's verb replaced by an unregistered verb, through the
%      slot-type checker, the declarative core, custody gaps and the repair.
% Limits, stated: a positive call of the same predicate in the same clause as a negated
% site is counted with the site; sites over member/memberchk and the two vocabulary
% satisfaction checks are classified by inspection, not wrapped.
:- consult('../benchmark_guardrails').
:- use_module('../../src/sempl_paths').
:- use_module(sempl(naf_audit), [naf_sites/1]).
:- use_module(sempl(wf_registry)).
:- use_module(sempl(slot_types), []).
:- use_module(sempl(custody_families), []).
:- use_module(sempl(control_audit), []).
:- use_module(sempl(declarative_core), []).
:- use_module(library(prolog_wrap)).
:- use_module(library(prolog_stack)).
:- use_module(library(readutil)).

:- dynamic phase/1, obs/5.        % obs(Phase, File, ClauseLine, Functor, known|unknown): one fact per distinct key
:- dynamic unknown_subject/4.     % unknown_subject(Phase, File, Functor, Subject): for the triage
:- dynamic obs_count/2.           % obs_count(Key, N)  (run 1 asserted one fact per call and climbed the
                                  % stack on every call, successes included: 14 h, stopped)

registry_sites(Sites) :-
    naf_sites(S0), findall(site(F, L, Fn), member(site(F, L, Fn, closed_world_registry, _), S0), Sites).

inspected(member). inspected(memberchk). inspected(satisfied). inspected(p_satisfied).
%  The three-valued reading itself (wf_registry:known_symbol, a site since its NAF
%  classification): wrapping it would make the wrapper call itself (run 5 looped).
inspected(known_symbol).

%  Wrap every definition of each site functor (not an import, not a built-in).
install :-
    registry_sites(Sites), findall(Fn, ( member(site(_, _, Fn), Sites), \+ inspected(Fn) ), F0), sort(F0, Fns),
    forall(( member(Fn, Fns), current_predicate(M:Fn/A), functor(H, Fn, A),
             \+ predicate_property(M:H, imported_from(_)), \+ predicate_property(M:H, built_in) ),
           wrap_predicate(M:H, s4_wf, W, observed(Fn, H, W))).

%  Only a FAILING call matters (it is what a negated site reads as false); successes pass
%  straight through.
observed(Fn, H, W) :-
    (   call(W) *-> true
    ;   ( wf_registry:lookup_subject(H, S), \+ known_symbol(S) -> K = unknown ; K = known ),
        note(Fn, K),
        ( K == unknown, phase(Ph), caller_clause(File, _), \+ unknown_subject(Ph, File, Fn, S) -> assertz(unknown_subject(Ph, File, Fn, S)) ; true ),
        fail
    ).

note(Fn, K) :-
    (   phase(Ph), caller_clause(File, Line)
    ->  Key = obs(Ph, File, Line, Fn, K),
        (   retract(obs_count(Key, N)) -> N1 is N + 1 ; assertz(Key), N1 = 1 ),
        assertz(obs_count(Key, N1))
    ;   true
    ).

%  The nearest frame below the wrapper whose clause comes from a file under src/.
caller_clause(File, Line) :-
    prolog_current_frame(F0), sempl_root(Root), atom_concat(Root, '/src/', Src),
    climb(F0, Src, 0, File, Line).
climb(F, Src, N, File, Line) :-
    N < 40, prolog_frame_attribute(F, parent, P),
    (   prolog_frame_attribute(P, clause, Ref), clause_property(Ref, file(Fi)), atom_concat(Src, _, Fi),
        clause_property(Ref, line_count(Li))
    ->  File = Fi, Line = Li
    ;   N1 is N + 1, climb(P, Src, N1, File, Line)
    ).

%  A site belongs to the clause that starts nearest above it in the same file.
site_obs(Ph, site(F, L, Fn), Ks) :-
    findall(K-N, ( obs(Ph, File, CL, Fn, K), file_base_name(File, F), CL =< L,
                   \+ ( clause_start(File, CL2), CL2 > CL, CL2 =< L ),
                   obs_count(obs(Ph, File, CL, Fn, K), N) ), KNs),
    aggregate_all(sum(N), member(known-N, KNs), Nk), aggregate_all(sum(N), member(unknown-N, KNs), Nu),
    Ks = counts(Nk, Nu).
clause_start(File, CL) :- obs(_, File, CL, _, _).

seeded_actions(Acts2) :-
    once(process_library_registry:process_actions(sales, Acts)),
    Acts = [action(I, _, A, T, O, X, R)|Rest], Acts2 = [action(I, seeded_unregistered_verb, A, T, O, X, R)|Rest].

workload(benchmark) :- benchmark_summary(_).
workload(seeded) :-
    seeded_actions(Acts),
    ignore(catch(slot_types:slot_violations(sales, Acts, _), _, true)),
    ignore(catch(control_audit:with_actions_override(sales, Acts,
                   ( ignore(catch(custody_families:authority_gaps(sales, disbursement, _), _, true)),
                     true )), _, true)),
    ignore(catch(declarative_core:ordering_constraints_from(sales, Acts, _, _), _, true)),
    ignore(catch(process_model:repair_process(Acts, _), _, true)).

%  once/1: a workload left a choicepoint in run 2, so the cleanup was deferred and the seeded
%  calls were recorded under the benchmark phase (results_run2_phase_bug.md).
run(Ph) :- setup_call_cleanup(assertz(phase(Ph)), once(workload(Ph)), retractall(phase(_))).

disposition(Fn, _, closed_world_intended) :- inspected(Fn), !.   % hygiene/vocabulary audits: absence is the finding
disposition(_, counts(0, 0), no_failing_call) :- !.   % no call failed here (reached and always true, or not reached)
disposition(_, counts(_, Nu), undefined_reached) :- Nu > 0, !.
disposition(_, _, never_undefined).

count(known, counts(Nk, _), Nk).
count(unknown, counts(_, Nu), Nu).

main :-
    install, run(benchmark), run(seeded),
    registry_sites(Sites),
    sempl_path('records/work6/s4', Dir), make_directory_path(Dir),
    findall(r(F, L, Fn, DB, NBk, NBu, DS, NSu),
            ( member(site(F, L, Fn), Sites),
              site_obs(benchmark, site(F, L, Fn), KB), disposition(Fn, KB, DB), count(known, KB, NBk), count(unknown, KB, NBu),
              site_obs(seeded, site(F, L, Fn), KS), disposition(Fn, KS, DS), count(unknown, KS, NSu) ), Rows),
    sempl_path('records/work6/s4/sites.tsv', TF),
    setup_call_cleanup(open(TF, write, T),
        ( format(T, "file\tline\tfunctor\tbenchmark\tbenchmark_false_known\tbenchmark_false_unknown\tseeded\tseeded_false_unknown~n", []),
          forall(member(r(F, L, Fn, DB, NBk, NBu, DS, NSu), Rows), format(T, "~w\t~w\t~w\t~w\t~w\t~w\t~w\t~w~n", [F, L, Fn, DB, NBk, NBu, DS, NSu])) ),
        close(T)),
    sempl_path('records/work6/s4/results.md', MF),
    setup_call_cleanup(open(MF, write, O),
      ( format(O, "# S4 results (generated by scripts/work6/s4_wf_audit.pl)~n~n~w closed_world_registry sites.~n~n## Dispositions~n~n| disposition | benchmark workload | seeded workload |~n|---|---|---|~n", [48]),
        forall(member(D, [never_undefined, undefined_reached, no_failing_call, closed_world_intended]),
               ( aggregate_all(count, member(r(_, _, _, D, _, _, _, _), Rows), NB),
                 aggregate_all(count, member(r(_, _, _, _, _, _, D, _), Rows), NS),
                 format(O, "| ~w | ~w | ~w |~n", [D, NB, NS]) )),
        format(O, "~n## Sites where \"not listed\" was read as false for an unknown subject~n~n", []),
        forall(( member(r(F, L, Fn, DB, _, NBu, DS, NSu), Rows), ( DB == undefined_reached ; DS == undefined_reached ) ),
               format(O, "- `~w:~w` `~w`: benchmark ~w (~w calls), seeded ~w (~w calls)~n", [F, L, Fn, DB, NBu, DS, NSu])),
        format(O, "~n## All sites~n~n| site | functor | benchmark | false (known) | false (unknown) | seeded |~n|---|---|---|---|---|---|~n", []),
        forall(member(r(F, L, Fn, DB, NBk, NBu, DS, _), Rows), format(O, "| ~w:~w | ~w | ~w | ~w | ~w | ~w |~n", [F, L, Fn, DB, NBk, NBu, DS])) ),
      close(O)),
    sempl_path('records/work6/s4/unknown_subjects.tsv', UF),
    setup_call_cleanup(open(UF, write, U),
        ( format(U, "phase\tfile\tfunctor\tsubject~n", []),
          forall(unknown_subject(Ph, File, Fn, Sb), ( file_base_name(File, B), format(U, "~w\t~w\t~w\t~q~n", [Ph, B, Fn, Sb]) )) ),
        close(U)),
    read_file_to_string(MF, Txt, []), write(Txt), halt(0).
:- initialization(main, main).

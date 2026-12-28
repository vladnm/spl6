% l3_provenance.pl — which L3 facts each finding stood on (Phase XVIII / S-4)
%
% docs/sempl_next_steps.md, S-4/S-5 claim-spec (2026-11-06). Every natural finding
% of Phases XIII–XVI is listed with l3_basis(Facts): the Semantic Top facts its
% derivation rule consulted, each tagged with its component
%
%   verb_fundamental  cnl_ontology:verb_pattern/2 (approve -> decision_gate)
%   lifecycle         process_model:object_lifecycle_pattern/3 (generate -> creation)
%   custody_rule      the L3 custody rules (receiving end, hand-over, hold-before-use)
%   outcome_space     data/outcome_space.pl (an action's possible outcomes)
%   condition_kind    data/condition_kinds.pl (the kind of a failed condition)
%   agent_class       data/agent_classes.pl (person, organisation, system component)
%
% The basis is defined PER DERIVATION RULE, by construction: it names the facts the
% rule reads, not facts shown load-bearing by ablation. A finding derived from names
% or from authored L2 facts only has an empty basis — that is what the utilisation
% measure is for. Mode `pre_s3` is the baseline: the findings that existed before S-3,
% with V2a's disbursement class still decided by its name cue. Read-only.
%
% Exported predicates:
%   phase_findings/2              +Mode, -Findings
%                                 Findings = [finding(Method, Source, Id, l3_basis(Facts))]
%   semantic_top_utilisation/2    +Mode, -Table
%                                 Table = [util(Method, n(N), with_basis(K), share(S),
%                                               components([Component-Count]))]

:- module(l3_provenance, [phase_findings/2, semantic_top_utilisation/2]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_library_registry), [process_structured_actions/2]).
:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(skeleton), [decline_gaps/3, closure_gaps/3, duty_conflicts/3, missing_controls/3]).
:- use_module(sempl(control_audit), [generalized_control_gap/4]).
:- use_module(sempl(analogy), [disbursement_class/1, lifecycle_gaps/3, role_gaps/3, outcome_analogy/2]).
:- use_module(sempl(outcome_symmetry), [discover_outcome_conditions/5, clear_outcome_oracle/0,
                                 load_outcome_oracle_fixture/1, action_outcome_key/2]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(outcome_space), [alternative_outcome/4]).
:- use_module(sempl_data(condition_kinds), [registry_condition_kind/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(readutil)).
:- use_module(library(aggregate), [aggregate_all/3]).

:- discontiguous finding/2.

%! phase_findings(+Mode, -Findings) is det.
phase_findings(Mode, Findings) :-
    memberchk(Mode, [current, pre_s3]),
    findall(F, finding(Mode, F), Fs0),
    sort(Fs0, Findings).

% ===========================================================================
% Outcome symmetry — Phase XIII benchmark, Phase XIV absorbed branches
% ===========================================================================

finding(_, finding(outcome_symmetry, p13_benchmark, Id, l3_basis(B))) :-
    p13_findings(Fs),
    member(f(Case, Step, State, P, Class), Fs),
    format(atom(Id), '~w/~w/~w', [Case, Step, State]),
    p13_basis(P, Class, B).
finding(_, finding(outcome_symmetry, p14_absorbed, Id, l3_basis(B))) :-
    accounting_domain(D), believable_terms(D, Ts),
    member(proposed_amendment(Id, outcome_condition, add_outcome_condition(_, _, C, _, _),
                              provenance(_, evidence(_, _, kind(K), _), _)), Ts),
    (   memberchk(K, [unclassified, untyped]) -> B = []
    ;   B = [l3(condition_kind, kind(C, K))]
    ).

%  Classification reads the action's outcome space (its fundamental's registry
%  outcomes) first; a registry-named condition also has a hand-typed kind; an
%  LLM-named one stood on no L3 fact; an anomaly is "nothing in the outcome
%  space explains it", so it stood on the outcome space.
p13_basis(P, new_symmetry(outcome(State, C, H, registry)), B) :- !,
    fundamental_fact(P, FF),
    ( action_outcome_key(action(x, P, a, t, o, b, r), Key) -> true ; Key = none ),
    B0 = [FF, l3(outcome_space, alternative_outcome(Key, State, C, H))],
    ( registry_condition_kind(C, K) -> append(B0, [l3(condition_kind, kind(C, K))], B) ; B = B0 ).
p13_basis(_, new_symmetry(outcome(_, _, _, _)), []) :- !.
p13_basis(P, anomaly(_), [FF, l3(outcome_space, outcome_space_of(Key))]) :- !,
    fundamental_fact(P, FF),
    ( action_outcome_key(action(x, P, a, t, o, b, r), Key) -> true ; Key = none ).
p13_basis(_, _, []).

fundamental_fact(P, l3(verb_fundamental, verb_pattern(P, F))) :-
    ( verb_pattern(P, F) -> true ; F = unregistered ).

p13_findings(Fs) :-
    fixture_file('benchmark.pl', BF), read_file_to_terms(BF, Cases, []),
    fixture_file('llm_outcomes.pl', LF),
    setup_call_cleanup(( clear_outcome_oracle, load_outcome_oracle_fixture(LF) ),
        findall(f(Name, Step, State, P, Class),
                ( member(os_case(Name, process(Proc), trace(Trace), _), Cases),
                  case_structure(Proc, Name, D, S),
                  discover_outcome_conditions(D, S, Trace, adapter(oracle), outcome_report(_, _, Fds, _, _)),
                  member(finding(Step, _, State, _, Class, _, _), Fds),
                  flatten_process_actions(S, Pr), memberchk(action(Step, P, _, _, _, _, _), Pr) ),
                Fs),
        clear_outcome_oracle).

case_structure(actions(A), Name, Name, A).
case_structure(domain(D), _, D, S) :- once(process_structured_actions(D, S)).

fixture_file(Name, F) :-
    sempl_root(Dir),
    format(atom(F), '~w/tests/fixtures/outcome_symmetry/~w', [Dir, Name]).

believable_terms(D, Ts) :-
    sempl_root(Dir),
    format(atom(F), '~w/records/believable/~w.pl', [Dir, D]),
    exists_file(F), read_file_to_terms(F, Ts, []).

% ===========================================================================
% Custody and analogy — the skeleton slice (Phase XV/XVI), over the 20 processes
% ===========================================================================

skeleton_finding(D, decline, G, B) :-
    base(D, S), decline_gaps(D, S, Gs), member(gap(G, _, _, _, _), Gs),
    gate_fact(S, G, GF),
    B = [GF, l3(lifecycle, object_lifecycle_pattern(generate, creation))].
skeleton_finding(D, closure, Id, B) :-
    base(D, S), closure_gaps(D, S, Gs), member(gap(_, _, Id), Gs),
    B = [l3(verb_fundamental, verb_pattern(send, movement)),
         l3(custody_rule, receiving_end),
         l3(lifecycle, object_lifecycle_pattern(generate, creation))].
skeleton_finding(D, duty, G, B) :-
    base(D, S), duty_conflicts(D, S, Cs), member(conflict(G, _, _, _, _), Cs),
    gate_fact(S, G, GF),
    B = [GF, l3(lifecycle, object_lifecycle_pattern(generate, creation))].
skeleton_finding(D, fidelity_control, G2, B) :-
    base(D, S), missing_controls(D, S, Cs), member(control(D2, G2, _, _, _, _, _), Cs),
    % the sibling is paired BY NAME (X / X_2); only the gate test is L3
    once(process_structured_actions(D2, S2)), gate_fact(S2, G2, GF), B = [GF].

base(D, S) :- accounting_domain(D), once(process_structured_actions(D, S)).

gate_fact(S, G, l3(verb_fundamental, verb_pattern(V, decision_gate))) :-
    flatten_process_actions(S, P), memberchk(action(G, V, _, _, _, _, _), P).

finding(_, finding(custody, skeleton(Kind), Id, l3_basis(B))) :-
    member(Kind, [closure, duty]),
    skeleton_finding(D, Kind, X, B), format(atom(Id), '~w/~w', [D, X]).
finding(_, finding(analogy, skeleton(Kind), Id, l3_basis(B))) :-
    member(Kind, [decline, fidelity_control]),
    skeleton_finding(D, Kind, X, B), format(atom(Id), '~w/~w', [D, X]).

% ===========================================================================
% Analogy — V2a and P16
% ===========================================================================

%  V2a: the disbursement class is decided by the L3 criterion since S-3 (by the
%  name cue before); master data by a name suffix; verification and reporting by
%  authored per-domain lists. The control verbs are an authored list.
finding(Mode, finding(analogy, v2a_control_gap, Id, l3_basis(B))) :-
    generalized_control_gap(D, C, V, _),
    format(atom(Id), '~w/~w/~w', [D, C, V]),
    (   C == disbursement, Mode == current
    ->  B = [l3(lifecycle, object_lifecycle_pattern(generate, creation)),
             l3(verb_fundamental, verb_pattern(send, movement)),
             l3(custody_rule, receiving_end),
             l3(agent_class, agent_class(ledger_system, system_component))]
    ;   B = []
    ).

finding(current, finding(analogy, p16b_lifecycle, Id, l3_basis(B))) :-
    disbursement_class(Ds), member(D, Ds), once(process_structured_actions(D, S)),
    flatten_process_actions(S, A),
    lifecycle_gaps(D, A, Gs), member(lifecycle_gap(Role, _, missing_stage(F), _), Gs),
    format(atom(Id), '~w/~w/~w', [D, Role, F]),
    B = [l3(lifecycle, object_lifecycle_pattern(generate, creation)),
         l3(verb_fundamental, stage(F))].
finding(current, finding(analogy, p16c_role, Id, l3_basis(B))) :-
    disbursement_class(Ds), member(D, Ds), once(process_structured_actions(D, S)),
    flatten_process_actions(S, A),
    role_gaps(D, A, Gs), member(G, Gs),
    format(atom(Id), '~w/~q', [D, G]),
    B = [l3(lifecycle, object_lifecycle_pattern(generate, creation)),
         l3(verb_fundamental, verb_pattern(approve, decision_gate)),
         l3(verb_fundamental, verb_pattern(send, movement))].
finding(current, finding(analogy, p16d_outcome(Route), Id, l3_basis(B))) :-
    % outcome_only rows are outcome symmetry's static registry surface, not an
    % analogy finding; only what analogy named (alone or confirmed) is listed
    outcome_analogy(base, outcome_analogy(_, _, _, _, Rows)),
    member(row(D, Step, G, Route, _), Rows), Route \== outcome_only,
    format(atom(Id), '~w/~w/~q', [D, Step, G]),
    (   Route == analogy_only
    ->  B = [l3(verb_fundamental, lifecycle_shape)]
    ;   B = [l3(verb_fundamental, lifecycle_shape), l3(outcome_space, generic(G))]
    ).

% ===========================================================================
% Utilisation
% ===========================================================================

%! semantic_top_utilisation(+Mode, -Table) is det.
semantic_top_utilisation(Mode, Table) :-
    phase_findings(Mode, Fs),
    findall(M, member(finding(M, _, _, _), Fs), Ms0), sort(Ms0, Ms),
    findall(util(M, n(N), with_basis(K), share(Sh), components(Cs)),
            ( member(M, Ms),
              findall(B, member(finding(M, _, _, l3_basis(B)), Fs), Bs),
              length(Bs, N),
              aggregate_all(count, ( member(B, Bs), B \== [] ), K),
              Sh is K / N,
              findall(C, ( member(B, Bs), findall(C0, member(l3(C0, _), B), C1), sort(C1, C2),
                           member(C, C2) ), Cs0),
              msort(Cs0, Cs1), clumped(Cs1, Cs) ),
            Table).

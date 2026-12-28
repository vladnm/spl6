% free_energy.pl — a variational free-energy objective for repair (FE-1)
%
% Phase III deliverable (docs/sempl_next_steps.md "Phase III — Free-Energy
% Grounding", FE-1; theory in ../AIFramework/TheoreticalFoundations_FreeEnergy.md).
%
% Recasts the outcome of repair_process/2 as ONE reported scalar
%
%     F = complexity - accuracy          (the variational free-energy form)
%
% where, operationally:
%
%   * SURPRISE  S >= 0  = inserted bridges + residual Kendall-tau ordering
%     violations of the repaired process against the domain ground truth.
%     This is the "prediction error": how far the input was from a correctly
%     ordered, complete process.  Lower is better.
%   * ACCURACY  A = -S  (higher accuracy = less surprise), so the free-energy
%     form F = complexity - accuracy is exactly F = complexity + surprise.
%   * COMPLEXITY C >= 0 = the number of DISTINCT authored ordering-constraint
%     facts the domain declares and the repair consumes — its domain-scoped
%     object_sequence facts plus its process_step_precedes facts.  These are the
%     exact facts the SAME builders repair_process/2 uses draw on
%     (build_object_sequence_edges / build_process_step_precedes_edges), so the
%     count is faithful by construction.  This is the KL-to-prior penalty: how
%     much declared domain structure the ordering leans on.  (Level-3 universals
%     — lifecycle patterns, archetypal verb patterns — are near-zero-entropy and
%     domain-independent, so they are NOT part of a domain's complexity burden.)
%
% Minimising F therefore means: reduce surprise (order/complete the process)
% AND lean on the least declared structure that still achieves it.  The module
% is a FAITHFUL re-description of what the engine already does — it asserts
% nothing and is deterministic — and it REPRODUCES the existing measured results
% rather than replacing them:
%
%   - on a clean shuffled process, repair drives S -> 0 (accuracy -> 0);
%   - the "load-bearing residue is 18 facts, not 42" result (The Semantic Top,
%     §8) is exactly a COMPLEXITY-term statement: the sales domain declares
%     C = 18 object_sequence + 24 process_step_precedes = 42; the 24
%     process_step_precedes are redundant, so removing them leaves S unchanged
%     and strictly lowers C to 18.
%
% Exported predicates:
%   free_energy/3            +Domain, -F, -components(accuracy(A), complexity(C))
%   free_energy_run/4        +Domain, +Seed, -F, -components(...)   (shuffled input)
%   surprise/3               +Domain, +Input, -S
%   complexity/2             +Domain, -C
%   complexity_by_family/2   +Domain, -[Family-Count, ...]
%   print_free_energy/1      +Domain           (human-readable breakdown)
%   print_free_energy/0                         (every corpus domain)

:- module(free_energy, [
    free_energy/3,
    free_energy_run/4,
    surprise/3,
    complexity/2,
    complexity_by_family/2,
    print_free_energy/1,
    print_free_energy/0
]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_library_registry), [process_actions/2, available_process/1]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(library(lists)).
:- use_module(library(random), [random_permutation/2]).
% set_random/1 is a builtin — do NOT import it (library(random) does not export it).

% ---------------------------------------------------------------------------
% Bridge detection (shared definition with the dropout / shuffle harnesses).
% ---------------------------------------------------------------------------

%! is_bridge_action(+Action) is semidet.
%  True for actions whose ID was synthesised by the repair engine.
is_bridge_action(action(Id, _, _, _, _, _, _)) :-
    atom_string(Id, S),
    (   sub_string(S, 0, _, _, "bridge_")
    ;   sub_string(S, 0, _, _, "create_")
    ;   sub_string(S, 0, _, _, "notify_")
    ;   sub_string(S, 0, _, _, "review_")
    ;   sub_string(S, 0, _, _, "request_")
    ;   sub_string(S, 0, _, _, "retry_")
    ), !.

% ---------------------------------------------------------------------------
% Surprise (the accuracy / prediction-error term)
% ---------------------------------------------------------------------------

%! surprise(+Domain, +Input, -S) is det.
%  Repair Input, then S = (inserted bridges) + (Kendall-tau ordering violations
%  of the repaired original steps against the domain ground truth).  For a
%  complete, correctly-ordered Input this is 0.
surprise(Domain, Input, S) :-
    process_actions(Domain, GT),
    action_ids(GT, GTids),
    once(repair_process(Input, Repaired)),
    include(is_bridge_action, Repaired, Bridges),
    length(Bridges, B),
    action_ids(Repaired, RIds0),
    include(in_ids(GTids), RIds0, RIds),
    pairwise_inversions(GTids, RIds, V),
    S is B + V.

action_ids(Actions, Ids) :-
    findall(Id, member(action(Id, _, _, _, _, _, _), Actions), Ids).

in_ids(Ids, Id) :- memberchk(Id, Ids).

%! pairwise_inversions(+GTids, +RIds, -N) is det.
%  Count of ordered id pairs (A before B in GT) that appear reversed in RIds —
%  the Kendall-style ordering-violation count, restricted to ids present in both.
%  (Same definition as discovery_proposal:pairwise_inversions/3, kept local so
%  the module has no test-harness dependency.)
pairwise_inversions(GTids, RIds, N) :-
    aggregate_all(count,
        ( nth0(I, GTids, A), nth0(J, GTids, B), I < J,
          nth0(RA, RIds, A), nth0(RB, RIds, B), RA > RB ),
        N).

% ---------------------------------------------------------------------------
% Complexity (the KL-to-prior / declared-structure term)
%
% Domain-scoped counts of the authored ordering-constraint facts, deduplicated.
% object_sequence facts are domain-agnostic /4 clauses shared across domains, so
% they are scoped to a domain by requiring BOTH endpoints to be objects that
% appear in the domain's actions.  process_step_precedes facts already carry the
% domain as their first argument.
% ---------------------------------------------------------------------------

%! domain_objects(+Domain, -Objs:list) is det.
domain_objects(Domain, Objs) :-
    process_actions(Domain, GT),
    findall(O, member(action(_, _, _, _, O, _, _), GT), Os0),
    sort(Os0, Objs).

%! domain_object_sequence(+Domain, -Pairs:list) is det.
%  Distinct (A-B) object_sequence facts both of whose endpoints are domain objects.
domain_object_sequence(Domain, Pairs) :-
    domain_objects(Domain, Objs),
    findall(A-B,
            ( process_model:object_sequence(A, before, B, _),
              memberchk(A, Objs), memberchk(B, Objs) ),
            P0),
    sort(P0, Pairs).

%! domain_step_precedes(+Domain, -Pairs:list) is det.
%  Distinct (From-To) process_step_precedes facts for the domain, over both the
%  /3 (Domain,From,To) and /4 (Domain,From,To,Provenance) forms.
domain_step_precedes(Domain, Pairs) :-
    findall(F-T, step_precedes_pair(Domain, F, T), P0),
    sort(P0, Pairs).

step_precedes_pair(Domain, F, T) :- process_model:process_step_precedes(Domain, F, T).
step_precedes_pair(Domain, F, T) :- process_model:process_step_precedes(Domain, F, T, _).

%! complexity_by_family(+Domain, -Counts) is det.
%  Counts = [object_sequence-N1, step_precedes-N2].
complexity_by_family(Domain, [object_sequence-N1, step_precedes-N2]) :-
    domain_object_sequence(Domain, OS),  length(OS, N1),
    domain_step_precedes(Domain, SP),    length(SP, N2).

%! complexity(+Domain, -C) is det.
%  Total distinct authored ordering-constraint facts the domain's ordering rests on.
complexity(Domain, C) :-
    complexity_by_family(Domain, Counts),
    findall(N, member(_-N, Counts), Ns),
    sum_list(Ns, C).

% ---------------------------------------------------------------------------
% Free energy
% ---------------------------------------------------------------------------

%! free_energy(+Domain, -F, -Components) is det.
%  Free energy of the domain at rest: repair its own (complete, ordered) ground
%  truth, take the surprise there (0 for a well-formed domain) and the complexity
%  of the repaired process.  Components = components(accuracy(A), complexity(C)),
%  A = -S, F = C - A (= C + S).
free_energy(Domain, F, components(accuracy(A), complexity(C))) :-
    process_actions(Domain, GT),
    surprise(Domain, GT, S),
    A is -S,
    complexity(Domain, C),
    F is C - A.

%! free_energy_run(+Domain, +Seed, -F, -Components) is det.
%  Free energy of a repair RUN over a seeded shuffle of the domain ground truth.
%  On a clean domain the surprise term is 0 for every seed (the engine collapses
%  the ordering entropy to zero) — the accuracy-term reproduction of the shuffle
%  benchmark.  NB: sets the global RNG seed (as the sandbox / harnesses do).
free_energy_run(Domain, Seed, F, components(accuracy(A), complexity(C))) :-
    process_actions(Domain, GT),
    set_random(seed(Seed)),
    random_permutation(GT, Shuffled),
    surprise(Domain, Shuffled, S),
    A is -S,
    complexity(Domain, C),
    F is C - A.

% ---------------------------------------------------------------------------
% Reporting
% ---------------------------------------------------------------------------

%! print_free_energy(+Domain) is det.
print_free_energy(Domain) :-
    free_energy(Domain, F, components(accuracy(A), complexity(C))),
    S is -A,
    complexity_by_family(Domain, Fam),
    format("~w~n", [Domain]),
    format("  F = ~w   (complexity ~w - accuracy ~w  =  complexity ~w + surprise ~w)~n",
           [F, C, A, C, S]),
    format("  surprise    S = ~w  (bridges + Kendall-tau violations vs ground truth)~n", [S]),
    format("  complexity  C = ~w  by family:~n", [C]),
    forall(member(Family-N, Fam),
           format("      ~w~t~20|~w~n", [Family, N])).

%! print_free_energy is det.
%  Free-energy breakdown for every corpus domain.
print_free_energy :-
    forall(available_process(Domain),
           ( catch(print_free_energy(Domain), E,
                   format("~w~n  (error: ~w)~n", [Domain, E])) )).

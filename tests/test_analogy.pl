% test_analogy.pl — Phase XVIII S-3 (L3 signatures) and Phase XVI P16-A–C regression suite
%
% S-3   the L3 disbursement criterion selects the lexical cue's payment objects on
%       every library domain (one stated exception), V2a no longer has the cue, and a
%       cross-domain pair is close in L3 coordinates and far lexically;
% P16-A validity ranges: every genuine class member is in range or flagged when
%       judged against the others, every natural gap's transfer is allowed, and
%       seeded out-of-range targets are refused;
% P16-B seeded lifecycle-stage ablations over the disbursement class
%       (accounting-1, accounting-2, grant, tax) at the V2a floors
%       (detection >= 0.95, naming >= 0.85);
% P16-C seeded role ablations (missing approver/payer) and role merges, same floors;
% and the natural findings: the V2a missing approval re-found by two more routes.
% Standalone:
%   swipl -q -g "consult('tests/test_analogy'),(run_analogy_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_analogy, [run_analogy_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate), [aggregate_all/3]).
:- use_module(sempl(analogy)).
:- use_module(sempl(l3_signature)).
:- use_module(sempl(control_audit), [class_members/2, with_actions_override/3, generalized_control_gap/4]).
:- use_module(sempl(process_library_registry), [available_process/1, process_actions/2]).

acts(D, A) :- once(process_actions(D, A)).

lexical_payment(Acts, O) :-
    member(action(_, generate, _, _, O, _, _), Acts), atom(O), sub_atom(O, _, _, _, payment),
    member(action(_, send, _, _, O, _, _), Acts),
    member(action(_, generate, _, _, journal_entry, _, _), Acts).

% --- P16-B seeds: remove every step giving a role object one non-creation stage --
life_seed(D, Role, Obj, F, Ablated) :-
    disbursement_class(Ds), member(D, Ds), acts(D, A),
    role_objects(A, Roles), member(Role-Obj, Roles),
    object_stages(A, Obj, Ss), member(F, Ss), F \== creation,
    exclude(stage_step(Obj, F), A, Ablated).

verb_step(V, action(_, V, _, _, _, _, _)).

stage_step(Obj, F, Act) :- Act = action(_, _, _, _, Obj, _, _), step_fundamental(Act, F).

% --- P16-C seeds -----------------------------------------------------------------
%  missing: remove the approver's decision gates on the source, or the payer's sends
role_missing_seed(D, approver, Ablated) :-
    disbursement_class(Ds), member(D, Ds), acts(D, A), role_actors(A, RA),
    \+ memberchk(approver-none, RA), role_objects(A, [source-Src | _]),
    exclude(stage_step(Src, decision_gate), A, Ablated).
role_missing_seed(D, payer, Ablated) :-
    disbursement_class(Ds), member(D, Ds), acts(D, A), role_actors(A, RA),
    \+ memberchk(payer-none, RA), role_objects(A, [_, payment-P | _]),
    exclude(stage_step(P, movement), A, Ablated).
%  merge: the actor of role R2 is replaced by the actor of role R1 in every step
role_merge_seed(D, R1, R2, Ablated) :-
    disbursement_class(Ds), member(D, Ds), acts(D, A), role_actors(A, RA),
    nth1(I, RA, R1-A1), nth1(J, RA, R2-A2), I < J, A1 \== none, A2 \== none, A1 \== A2,
    maplist(rename_actor(A2, A1), A, Ablated).

rename_actor(From, To, action(I, V, X, T, O, Y, R), action(I, V, X2, T, O, Y, R)) :-
    ( X == From -> X2 = To ; X2 = X ).

new_findings(Before, After, New) :- subtract(After, Before, New).

rate(K, N, R) :- ( N =:= 0 -> R = 1.0 ; R is K / N ).

run_analogy_tests :- run_tests(analogy).

:- begin_tests(analogy).

% S-3 -----------------------------------------------------------------------------

test(l3_criterion_selects_the_lexical_payments_on_every_domain) :-
    findall(D, available_process(D), Ds0), sort(Ds0, Ds), length(Ds, N), N >= 30,
    forall(member(D, Ds),
           ( acts(D, A),
             findall(O, lexical_payment(A, O), L0), sort(L0, L),
             findall(O, l3_disbursement_object(A, O, _), M0), sort(M0, M),
             (   D == procure_to_pay_2
             ->  L == [payment, payment_run], M == [payment]   % the internal run: name only
             ;   L == M ) )).

test(control_audit_has_no_lexical_payment_cue) :-
    \+ current_predicate(control_audit:payment_object/1),
    class_members(disbursement, Ms),
    Ms == [expense_reimbursement, grant_disbursement, payroll, procure_to_pay, tax_payment].

test(a_receipt_and_an_internal_run_are_not_disbursements) :-
    acts(order_to_cash, A), \+ l3_disbursement_object(A, _, _),
    acts(procure_to_pay_2, B), \+ l3_disbursement_object(B, payment_run, _).

test(product_recall_and_rna_transport_are_close_in_l3_and_far_lexically) :-
    l3_signature(domain(product_recall), SA), l3_signature(domain(rna_transport), SB),
    l3_similarity(SA, SB, L3), acts(product_recall, AA), acts(rna_transport, BA),
    lexical_similarity(AA, BA, Lex),
    L3 >= 0.6, Lex =< 0.1,
    findall(S, ( class_members(disbursement, Ms), member(X, Ms), member(Y, Ms), X @< Y,
                 l3_signature(domain(X), SX), l3_signature(domain(Y), SY), l3_similarity(SX, SY, S) ), Ss),
    sum_list(Ss, Sum), length(Ss, K), Mean is Sum / K,
    L3 > Mean.

test(signatures_are_deterministic) :-
    l3_signature(domain(payroll), S1), l3_signature(domain(payroll), S2), S1 == S2.

% P16-A ---------------------------------------------------------------------------

test(every_class_member_is_in_range_or_flagged_against_the_others) :-
    forall(( member(C, [disbursement, master_data, verification, reporting_reconciliation]),
             class_members(C, Ms), member(M, Ms) ),
           ( validity_range(C, M, R), acts(M, A), range_verdict(R, A, V), V \= refused(_) )).

test(every_natural_and_ablated_control_gap_transfer_is_allowed) :-
    forall(ranged_control_gap(_, _, _, _, _, V), V \= refused(_)),
    forall(( member(C, [disbursement, master_data, verification, reporting_reconciliation]),
             class_members(C, Ms), member(M, Ms), acts(M, A),
             control_audit:controls_gating(M, C, Vs), member(Vb, Vs),
             exclude(verb_step(Vb), A, Abl) ),
           with_actions_override(M, Abl,
               forall(ranged_control_gap(M, C, Vb, _, _, V2), V2 \= refused(_)))).

test(a_padded_member_is_refused_by_the_size_band) :-
    acts(expense_reimbursement, A),
    findall(action(I, review, clerk, erp, O, clerk, R),
            ( between(1, 120, K), format(atom(I), 'pad~w', [K]), format(atom(O), 'note_~w', [K]),
              format(atom(R), '~w:reviewed', [O]) ), Pad),
    append(A, Pad, Big),
    with_actions_override(expense_reimbursement, Big,
        ( ranged_control_gap(expense_reimbursement, disbursement, approve, _, _, V),
          V = refused(size(_, band(_, _))) )).

test(a_process_from_another_regime_is_refused) :-
    validity_range(disbursement, none, R),
    acts(rna_transport, A), range_verdict(R, A, V), V = refused(_).

% P16-B ---------------------------------------------------------------------------

test(lifecycle_seeds_meet_the_floors) :-
    findall(s(D, Role, Obj, F, Abl), life_seed(D, Role, Obj, F, Abl), Seeds0),
    % a stage no majority of the other members has cannot be transferred by
    % analogy (by design); those seeds are counted out, not hidden
    include(majority_backed, Seeds0, Seeds), length(Seeds, N), N >= 20,
    length(Seeds0, N0), Out is N0 - N,
    aggregate_all(count, ( member(s(D, _, _, _, Abl), Seeds), detected_life(D, Abl) ), KD),
    aggregate_all(count, ( member(s(D, Role, Obj, F, Abl), Seeds), named_life(D, Role, Obj, F, Abl) ), KN),
    rate(KD, N, RD), rate(KN, N, RN),
    format(user_error, "~n  P16-B: ~w seeds (~w not majority-backed, excluded): detection ~3f, naming ~3f~n", [N, Out, RD, RN]),
    RD >= 0.95, RN >= 0.85.

majority_backed(s(D, Role, _, F, _)) :-
    disbursement_class(Ds), exclude(==(D), Ds, Others),
    findall(X, ( member(X, Others), acts(X, A), role_objects(A, Rs), memberchk(Role-O, Rs),
                 object_stages(A, O, Ss), memberchk(F, Ss) ), With),
    findall(X, ( member(X, Others), acts(X, A), role_objects(A, Rs), memberchk(Role-_, Rs) ), All),
    length(With, K), length(All, M), K * 2 > M.

detected_life(D, Abl) :-
    acts(D, A), lifecycle_gaps(D, A, G0), lifecycle_gaps(D, Abl, G1),
    new_findings(G0, G1, New), New \== [].

named_life(D, Role, Obj, F, Abl) :-
    lifecycle_gaps(D, Abl, G), memberchk(lifecycle_gap(Role, Obj, missing_stage(F), _), G).

% P16-C ---------------------------------------------------------------------------

test(role_seeds_meet_the_floors) :-
    findall(m(D, Role, Abl), role_missing_seed(D, Role, Abl), Ms),
    findall(g(D, R1, R2, Abl), ( role_merge_seed(D, R1, R2, Abl), separated_by_majority(D, R1, R2) ), Gs),
    length(Ms, NM), length(Gs, NG), N is NM + NG, N >= 15,
    aggregate_all(count, ( member(m(D, _, Abl), Ms), detected_role(D, Abl) ), KD1),
    aggregate_all(count, ( member(g(D, _, _, Abl), Gs), detected_role(D, Abl) ), KD2),
    aggregate_all(count, ( member(m(D, Role, Abl), Ms), role_gaps(D, Abl, G), memberchk(missing_role(Role, _), G) ), KN1),
    aggregate_all(count, ( member(g(D, R1, R2, Abl), Gs), role_gaps(D, Abl, G), memberchk(merged_roles(R1, R2, _, _), G) ), KN2),
    KD is KD1 + KD2, KN is KN1 + KN2, rate(KD, N, RD), rate(KN, N, RN),
    format(user_error, "  P16-C: ~w seeds (~w missing, ~w merges): detection ~3f, naming ~3f~n", [N, NM, NG, RD, RN]),
    RD >= 0.95, RN >= 0.85.

separated_by_majority(D, R1, R2) :-
    disbursement_class(Ds), exclude(==(D), Ds, Others), length(Others, N),
    aggregate_all(count, ( member(X, Others), acts(X, A), role_actors(A, RA),
                           memberchk(R1-X1, RA), memberchk(R2-X2, RA),
                           X1 \== none, X2 \== none, X1 \== X2 ), K),
    K * 2 > N.

detected_role(D, Abl) :-
    acts(D, A), role_gaps(D, A, G0), role_gaps(D, Abl, G1),
    new_findings(G0, G1, New), New \== [].

% Natural findings ----------------------------------------------------------------

test(the_v2a_missing_approval_is_refound_by_lifecycle_and_role_analogy) :-
    acts(expense_reimbursement, A),
    lifecycle_gaps(expense_reimbursement, A, L),
    memberchk(lifecycle_gap(source, expense_claim, missing_stage(decision_gate), _), L),
    role_gaps(expense_reimbursement, A, R),
    memberchk(missing_role(approver, _), R),
    once(generalized_control_gap(expense_reimbursement, disbursement, approve, _)).

test(natural_role_merges_are_the_two_segregation_findings) :-
    findall(D-Rs, ( disbursement_class(Ds), member(D, Ds), acts(D, A), role_gaps(D, A, G),
                    findall(R1-R2, member(merged_roles(R1, R2, _, _), G), Rs), Rs \== [] ), Found),
    Found == [payroll_2-[requester-recorder], procure_to_pay_2-[requester-payer]].

% P16-D ---------------------------------------------------------------------------

test(outcome_analogy_counts_are_locked_in_both_directions) :-
    % outcome_only was 1207 / 3714 before the 2026-11-07 S-6 revision; confirmed and
    % analogy_only do not move until the refinement capture is re-run against it.
    outcome_analogy(base, outcome_analogy(base, confirmed(53), analogy_only(49), outcome_only(1911), _)),
    outcome_analogy(extended, outcome_analogy(extended, confirmed(1704), analogy_only(1705), outcome_only(7115), _)).

%  C1, the S-6 measured effect: the refinement capture re-run (2026-11-07, same pinned
%  model) against the registry with unauthorized and late. Unclassified links 306 -> 184.
test(the_v3_recapture_moves_analogy_only_into_confirmed) :-
    outcome_analogy(base, v3, outcome_analogy(base, confirmed(73), analogy_only(8), outcome_only(1891), _)),
    outcome_analogy(extended, v3, outcome_analogy(extended, confirmed(2221), analogy_only(802), outcome_only(6598), _)).

test(only_unclassified_refinements_are_named_by_analogy_alone) :-
    forall(member(Dir, [base, extended]),
           ( outcome_analogy(Dir, outcome_analogy(_, _, _, _, Rows)),
             forall(member(row(_, _, G, analogy_only, _), Rows), G = specific(_)),
             forall(member(row(_, _, G, confirmed, siblings(Ev)), Rows), ( Ev \== [], G \= specific(_) )) )).

test(outcome_analogy_leaves_the_outcome_store_empty) :-
    outcome_analogy(base, _),
    \+ outcome_symmetry:refinement_oracle_response(_, _).

:- end_tests(analogy).

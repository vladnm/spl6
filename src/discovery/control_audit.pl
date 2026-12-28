% control_audit.pl — cross-process control-gap discovery (V2a)
%
% The capstone discovery of the accounting-suite validation track. Where FE-2's
% source_inspect audits the engine's own CODE structure, this module audits the
% CONTROL structure of an inter-referable family of business processes and
% discovers, BY CROSS-PROCESS ANALOGY, a process that is missing an internal
% control its siblings share.
%
% The worked case: the disbursement processes procure_to_pay, payroll, and
% expense_reimbursement all pay money out (they generate and send a *payment
% object and post a journal_entry). Two of them gate the payment behind an
% independent `approve` control; expense_reimbursement does not. The audit:
%
%   1. DIAGNOSE — identify the disbursement processes, extract each one's control
%      signature (is the payment gated by an approval?), and by analogy across the
%      controlled siblings detect the one that is missing the shared control.
%   2. NAME — name the specific missing control: an independent approval of the
%      claim the process pays against (the analogue of P2P's three-way match / the
%      payroll run), placed before the payment is generated.
%   3. SYNTHESISE + VERIFY — construct the control as a send -> receive -> approve
%      hand-off to an independent approver, insert it before the payment step, and
%      verify in a SANDBOX that the amended process repairs bridge-free AND now
%      gates the payment behind the approval. Asserts nothing; purely read-only.
%   4. PROPOSE — emit a human-gated `control_gap` amendment to the review queue.
%
% This is the missing-control-by-analogy discovery (V2a) and the concrete
% embodiment of the conservation-of-vulnerability thesis: the discovered gap is
% the fragility displaced to the process whose control is absent.
%
% Exported predicates:
%   disbursement_process/1        +Domain
%   payment_object_of/2           +Domain, -PaymentObject
%   has_approval_control/1        +Domain
%   controlled_processes/1        -Domains
%   control_gap/2                 +Domain, -Gap
%   control_gaps/1                -DomainGaps
%   proposed_control_chain/2      +Domain, -ControlChain
%   verify_control_gap/2          +Domain, -Verdict
%   candidate_control_amendment/1 -Amendment
%   write_control_amendments/0
%   write_control_amendments/1    +File
%   print_control_audit_report/0

:- module(control_audit, [
    disbursement_process/1,
    payment_object_of/2,
    has_approval_control/1,
    controlled_processes/1,
    control_gap/2,
    control_gaps/1,
    proposed_control_chain/2,
    verify_control_gap/2,
    candidate_control_amendment/1,
    write_control_amendments/0,
    write_control_amendments/1,
    print_control_audit_report/0,
    % --- class-generic cross-process control-signature layer ---
    control_verb/1,
    process_class/2,
    class_members/2,
    sensitive_output/3,
    controls_gating/3,
    class_expected_control/3,
    generalized_control_gap/4,
    generalized_control_gaps/1,
    with_actions_override/3,
    gated_object/3,
    generalized_control_chain/4,
    verify_generalized_control/4,
    class_majority_control/3,
    learned_control/2,
    internalize_control/3,
    engine_detects_unaided/3,
    repair_validity/6,
    self_approval_chain/4,
    no_custody_chain/4,
    repair_segregation_verdict/5
]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_library_registry), [process_actions/2, available_process/1]).
:- use_module(sempl(process_model), [repair_process/2]).
:- use_module(sempl(l3_signature), [l3_disbursement_object/3]).
:- use_module(sempl_data(learned_controls), [learned_control/2]).
:- use_module(library(lists)).

% The independent approver a control routes to (segregation of duties).
control_approver(finance_manager).

% ---------------------------------------------------------------------------
% Diagnose — disbursement processes and their control signatures
% ---------------------------------------------------------------------------

%  A disbursement is recognised in L3 coordinates, not by name (S-3, 2026-11-06):
%  l3_signature:l3_disbursement_object/3 — an object created from a source, sent
%  out to a party whose custody of it ends there, and whose life ends in a record
%  the sending side makes and hands to a system component (the ledger). This
%  replaced the lexical cue `payment_object(O) :- sub_atom(O, _, _, _, payment)`
%  and the `journal_entry` literal; it selects the same payment objects on every
%  corpus domain except procure_to_pay_2's internal payment_run, which the name
%  matched and the structure does not (it never leaves the organisation).
disbursement_object(Acts, O) :- l3_disbursement_object(Acts, O, _).
ledger_record(Acts, R) :- l3_disbursement_object(Acts, _, R).

%! disbursement_process(+Domain) is semidet (nondet over domains when unbound).
%  A process that pays money OUT: it has an L3 disbursement object (created, sent
%  out, custody ending outside, recorded to the ledger by the sender). Excludes
%  order_to_cash — a receipt, money IN, is recorded by its receiver.
disbursement_process(Domain) :-
    available_process(Domain),
    once(process_actions(Domain, Acts)),
    once(disbursement_object(Acts, _)).

%! payment_object_of(+Domain, -PayObj) is det.
payment_object_of(Domain, PayObj) :-
    once(process_actions(Domain, Acts)),
    once(disbursement_object(Acts, PayObj)).

%! has_approval_control(+Domain) is semidet.
%  An approve step precedes the payment generation — the payment is gated.
has_approval_control(Domain) :-
    once(process_actions(Domain, Acts)),
    payment_object_of(Domain, PayObj),
    nth0(IP, Acts, action(_, generate, _, _, PayObj, _, _)),
    nth0(IA, Acts, action(_, approve, _, _, _, _, _)),
    IA < IP.

%! controlled_processes(-Domains) is det.
controlled_processes(Domains) :-
    findall(D, (disbursement_process(D), has_approval_control(D)), Ds0),
    sort(Ds0, Domains).

% ---------------------------------------------------------------------------
% The analogy — a disbursement process missing the shared control
% ---------------------------------------------------------------------------

%! control_gap(+Domain, -Gap) is nondet.
%  Gap = gap(missing_control(approve, GatedObject),
%            analogy(controlled_siblings(Siblings), shared_control(approve))).
%  A disbursement process that LACKS the approval its siblings share; the gated
%  object is the claim/request it pays against (the analogue of the siblings'
%  approved item).
control_gap(Domain, gap(missing_control(approve, GatedObject),
                        analogy(controlled_siblings(Siblings), shared_control(approve)))) :-
    disbursement_process(Domain),
    \+ has_approval_control(Domain),
    controlled_processes(Siblings),
    Siblings \== [],
    control_object_of(Domain, GatedObject).

%! control_object_of(+Domain, -Obj) is det.
%  The object the missing control should gate: the first non-payment artifact the
%  process generates (the claim/request), i.e. what an independent approver signs
%  off before the money goes out.
control_object_of(Domain, Obj) :-
    once(process_actions(Domain, Acts)),
    once(( member(action(_, generate, _, _, Obj, _, _), Acts),
           \+ disbursement_object(Acts, Obj),
           \+ ledger_record(Acts, Obj) )).

%! control_gaps(-DomainGaps) is det.
control_gaps(Gaps) :-
    findall(Domain-Gap, control_gap(Domain, Gap), Gaps).

% ---------------------------------------------------------------------------
% Synthesise — construct the missing control as an approval hand-off
% ---------------------------------------------------------------------------

%! proposed_control_chain(+Domain, -Chain) is det.
%  The control to insert: route the gated object to an independent approver and
%  approve it — send -> receive -> approve. The current holder sends the object
%  (so the chain is bridge-free), the approver is independent (segregation of
%  duties). Placed before the payment generation.
proposed_control_chain(Domain, [Send, Receive, Approve]) :-
    control_gap(Domain, gap(missing_control(approve, Obj), _)),
    current_holder(Domain, Obj, Holder),
    control_approver(Approver),
    control_tool(Domain, Tool),
    atomic_list_concat([ctrl_send, Domain, Obj], '__', SendId),
    atomic_list_concat([ctrl_recv, Domain, Obj], '__', RecvId),
    atomic_list_concat([ctrl_appr, Domain, Obj], '__', ApprId),
    atom_concat(Obj, ':sent_for_control_approval',     SentRes),
    atom_concat(Obj, ':received_for_control_approval', RecvRes),
    atom_concat(Obj, ':control_approved',              ApprRes),
    Send    = action(SendId, send,    Holder,   Tool, Obj, Approver, SentRes),
    Receive = action(RecvId, receive, Approver, Tool, Obj, Holder,   RecvRes),
    Approve = action(ApprId, approve, Approver, Tool, Obj, Holder,   ApprRes).

%! current_holder(+Domain, +Obj, -Holder) is det.
%  The actor that holds Obj: its last receiver, or its generator if never received.
current_holder(Domain, Obj, Holder) :-
    once(process_actions(Domain, Acts)),
    ( findall(A, member(action(_, receive, A, _, Obj, _, _), Acts), Rs), Rs \== []
    ->  last(Rs, Holder)
    ;   once(member(action(_, generate, Gen, _, Obj, _, _), Acts)), Holder = Gen ).

%! control_tool(+Domain, -Tool) is det.  The tool of the payment-generation step.
control_tool(Domain, Tool) :-
    once(process_actions(Domain, Acts)),
    payment_object_of(Domain, PayObj),
    once(member(action(_, generate, _, Tool, PayObj, _, _), Acts)).

% ---------------------------------------------------------------------------
% Verify — sandbox: the amended process repairs bridge-free and now gates payment
% ---------------------------------------------------------------------------

%! verify_control_gap(+Domain, -Verdict) is det.
%  Insert the proposed control before the payment step, repair the candidate, and
%  require it to repair bridge-free AND now gate the payment behind the approval.
%  Non-destructive: pure list operations + read-only repair, asserts nothing.
verify_control_gap(Domain, Verdict) :-
    once(process_actions(Domain, Acts)),
    ( proposed_control_chain(Domain, Chain)
    ->  insert_before_payment(Domain, Acts, Chain, Candidate),
        once(repair_process(Candidate, Repaired)),
        length(Candidate, LC), length(Repaired, LR),
        ( LR =:= LC
        ->  ( control_now_gates_payment(Domain, Repaired)
            ->  Verdict = verified(control_closes_gap(Domain))
            ;   Verdict = refuted(control_not_gating(Domain)) )
        ;   NB is LR - LC, Verdict = refuted(introduces_bridges(NB)) )
    ;   Verdict = refuted(no_candidate(Domain)) ).

%! insert_before_payment(+Domain, +Acts, +Chain, -Candidate) is det.
insert_before_payment(Domain, Acts, Chain, Candidate) :-
    payment_object_of(Domain, PayObj),
    ( nth0(IP, Acts, action(_, generate, _, _, PayObj, _, _)) -> true ; IP = 0 ),
    length(Before, IP),
    append(Before, After, Acts),
    append(Before, Chain, Tmp),
    append(Tmp, After, Candidate).

%! control_now_gates_payment(+Domain, +Ordered) is semidet.
%  In the (repaired) order, an approve of the gated object precedes the payment.
control_now_gates_payment(Domain, Ordered) :-
    control_gap(Domain, gap(missing_control(approve, Obj), _)),
    payment_object_of(Domain, PayObj),
    nth0(IA, Ordered, action(_, approve, _, _, Obj, _, _)),
    nth0(IP, Ordered, action(_, generate, _, _, PayObj, _, _)),
    IA < IP.

% ---------------------------------------------------------------------------
% Propose — human-gated amendment (asserts nothing live)
% ---------------------------------------------------------------------------

%! candidate_control_amendment(-Amendment) is nondet.
candidate_control_amendment(proposed_amendment(Id, control_gap,
        add_control(Domain, approve, GatedObject),
        provenance(control_audit, Evidence, Justification))) :-
    control_gap(Domain, gap(missing_control(approve, GatedObject), Evidence)),
    atomic_list_concat([cg, Domain, GatedObject], '__', Id),
    Evidence = analogy(controlled_siblings(Siblings), _),
    atomic_list_concat(Siblings, ', ', SibAtom),
    format(atom(Justification),
           'Disbursement process ~w pays ~w with no independent approval, unlike its siblings [~w]: add an approve control gating the payment (route ~w to an independent approver before disbursement).',
           [Domain, GatedObject, SibAtom, GatedObject]).

%! write_control_amendments is det.  Append to the default review queue.
write_control_amendments :-
    default_queue_file(File),
    write_control_amendments(File).

default_queue_file(File) :-
    sempl_path('data/proposed_amendments.pl', File).

%! write_control_amendments(+File) is det.  Idempotent append; asserts nothing.
write_control_amendments(File) :-
    findall(A, candidate_control_amendment(A), All),
    existing_ids(File, Existing),
    exclude(amendment_present(Existing), All, New),
    ( New == []
    ->  true
    ;   setup_call_cleanup(open(File, append, S),
            forall(member(A, New), format(S, '~q.~n', [A])),
            close(S)) ).

amendment_present(Existing, proposed_amendment(Id, _, _, _)) :- memberchk(Id, Existing).

existing_ids(File, Ids) :-
    ( exists_file(File)
    ->  catch(read_file_terms(File, Terms), _, Terms = []),
        findall(Id, ( member(T, Terms), T = proposed_amendment(Id, _, _, _) ), Ids)
    ;   Ids = [] ).

read_file_terms(File, Terms) :-
    setup_call_cleanup(open(File, read, S), read_terms_loop(S, Terms), close(S)).
read_terms_loop(S, Terms) :-
    catch(read_term(S, T, []), _, T = read_error),
    ( T == end_of_file -> Terms = []
    ; T == read_error  -> read_terms_loop(S, Terms)
    ; Terms = [T | Rest], read_terms_loop(S, Rest) ).

% ---------------------------------------------------------------------------
% Class-generic cross-process control-signature layer
% ---------------------------------------------------------------------------
% Generalises the disbursement-specific audit above into an anomaly-against-
% siblings method (Work 5, C1.3): a process's control signature is the set of
% control verbs that gate its class-sensitive output; a process CLASS is a family
% of siblings producing an analogous sensitive object; a gap is a member missing
% a control a strict majority of its siblings share. The reference majority is
% computed LEAVE-ONE-OUT (excluding the candidate) so the detector never sees the
% answer — the property the blind-ablation benchmark relies on. On the intact
% suite this reproduces exactly the disbursement finding (expense_reimbursement
% missing approve) and adds no false positives on the controlled master-data
% siblings.

%! control_verb(?Verb) is nondet.  The audit-relevant gating operations.
control_verb(approve).
control_verb(compare).
control_verb(review).

% A transient, non-destructive actions override: when actions_override(D, As) is
% asserted the generalized layer reads As for domain D instead of the registry.
% The blind-ablation benchmark uses this to inject a control gap without touching
% any process module (asserts nothing into the live corpus).
:- dynamic actions_override/2.

%! audit_actions(+Domain, -Acts) is det.  Registry actions, or the override.
audit_actions(Domain, Acts) :-
    ( actions_override(Domain, A) -> Acts = A ; once(process_actions(Domain, Acts)) ).

%! with_actions_override(+Domain, +Actions, :Goal) is semidet.
%  Run Goal with Domain's actions transiently replaced by Actions; always
%  restored afterwards. Asserts nothing permanent.
:- meta_predicate with_actions_override(+, +, 0).
with_actions_override(Domain, Actions, Goal) :-
    setup_call_cleanup(
        assertz(actions_override(Domain, Actions)),
        once(Goal),
        retractall(actions_override(Domain, _))).

%! master_object(+Obj) is semidet.  A master-data record (…_master).
master_object(O) :- atom(O), sub_atom(O, _, _, 0, '_master').

%! accounting2_variant(+Domain) is semidet.
%  Domains suffixed `_2` are the WAND-taxonomy-grounded comparison suite
%  (process_library/accounting-2/) — a deliberately DIFFERENT-fidelity parallel
%  company built to measure raw-vs-grounded control depth, not additional
%  siblings of the ONE company (process_library/accounting-1/) the
%  leave-one-out majority-vote class-generic audit below is calibrated
%  against. Pooling both fidelities into one class would let the
%  taxonomy-grounded siblings' extra `compare` steps shift the class majority
%  and flag the original, unrelated siblings (payroll, tax_payment,
%  grant_disbursement) as if THEY were missing a control they were never
%  meant to carry. Excluded from disbursement_member/2 and
%  master_data_process/2 only; the single-process `disbursement_process/1` /
%  `has_approval_control/1` audit (test_control_audit.pl) still covers them
%  individually, and their own controls are covered by
%  tests/test_accounting2_suite.pl.
accounting2_variant(Domain) :- atom(Domain), sub_atom(Domain, _, 2, 0, '_2').

%! disbursement_member(+Domain) is semidet (nondet when unbound).
%  Override-aware disbursement membership (independent of the tested
%  disbursement_process/1 so an injected gap is visible to the class layer).
disbursement_member(Domain) :-
    available_process(Domain),
    \+ accounting2_variant(Domain),
    audit_actions(Domain, Acts),
    once(disbursement_object(Acts, _)).

%! master_data_process(+Domain) is semidet (nondet over domains when unbound).
master_data_process(Domain) :-
    available_process(Domain),
    \+ accounting2_variant(Domain),
    audit_actions(Domain, Acts),
    member(action(_, generate, _, _, M, _, _), Acts), master_object(M).

% --- Item 3 (Paper 4a v2): two more control classes, same generate-anchored
% leave-one-out machinery, no other predicate needs to change. Each member's
% sensitive object is named explicitly (no shared naming convention like
% *payment/*_master) because the class is defined by a shared CONTROL PATTERN
% (a `compare` ties out/validates the object before it is generated) rather
% than a shared object-name suffix.

%! verification_member(+Domain) is semidet (nondet over domains when unbound).
%  The three-way/reconciliation-matching family: a `compare` validates the
%  inputs immediately before the matched artifact is generated.
verification_member(Domain) :-
    available_process(Domain),
    \+ accounting2_variant(Domain),
    verification_sensitive_object(Domain, _).

%! verification_sensitive_object(?Domain, ?Obj) is nondet.
verification_sensitive_object(procure_to_pay,         three_way_match).
verification_sensitive_object(bank_reconciliation,    reconciliation).
verification_sensitive_object(internal_controls_audit, control_finding).

%! reporting_reconciliation_member(+Domain) is semidet (nondet when unbound).
%  The tie-out-before-reporting family: a `compare` reconciles the working
%  figures immediately before the process's report/statement is generated.
reporting_reconciliation_member(Domain) :-
    available_process(Domain),
    \+ accounting2_variant(Domain),
    reporting_reconciliation_sensitive_object(Domain, _).

%! reporting_reconciliation_sensitive_object(?Domain, ?Obj) is nondet.
reporting_reconciliation_sensitive_object(month_end_close,         financial_statement).
reporting_reconciliation_sensitive_object(order_to_cash,           journal_entry).
reporting_reconciliation_sensitive_object(general_ledger_posting,  trial_balance).

%! process_class(?Domain, ?Class) is nondet.
process_class(Domain, disbursement) :- disbursement_member(Domain).
process_class(Domain, master_data)  :- master_data_process(Domain).
process_class(Domain, verification) :- verification_member(Domain).
process_class(Domain, reporting_reconciliation) :- reporting_reconciliation_member(Domain).

%! class_members(+Class, -Domains) is det.  Sorted class membership.
class_members(Class, Domains) :-
    findall(D, process_class(D, Class), Ds), sort(Ds, Domains).

%! class_payment_object(+Domain, -PayObj) is det.  Override-aware payment object.
class_payment_object(Domain, PayObj) :-
    audit_actions(Domain, Acts),
    once(disbursement_object(Acts, PayObj)).

%! sensitive_output(+Domain, +Class, -Obj) is semidet.
%  The object whose creation the class's controls are meant to gate.
sensitive_output(Domain, disbursement, Obj) :- class_payment_object(Domain, Obj).
sensitive_output(Domain, master_data, Obj) :-
    audit_actions(Domain, Acts),
    once(( member(action(_, generate, _, _, Obj, _, _), Acts), master_object(Obj) )).
sensitive_output(Domain, verification, Obj) :-
    verification_sensitive_object(Domain, Obj).
sensitive_output(Domain, reporting_reconciliation, Obj) :-
    reporting_reconciliation_sensitive_object(Domain, Obj).

%! controls_gating(+Domain, +Class, -Verbs) is det.
%  Sorted set of control verbs whose step precedes the generation of the class
%  sensitive output — the process's control signature.
controls_gating(Domain, Class, Verbs) :-
    audit_actions(Domain, Acts),
    ( sensitive_output(Domain, Class, Sens),
      once(nth0(IS, Acts, action(_, generate, _, _, Sens, _, _)))
    ->  findall(V,
            ( control_verb(V),
              nth0(IV, Acts, action(_, V, _, _, _, _, _)),
              IV < IS ),
            Vs),
        sort(Vs, Verbs)
    ;   Verbs = [] ).

%! class_expected_control(+Class, +Exclude, -Verb) is nondet.
%  A control verb the class expects: present in a STRICT MAJORITY of the class
%  members other than Exclude (leave-one-out reference), OR internalised into the
%  learned-controls registry from a previously verified repair. The learned
%  branch is what lets one model call amortise to zero future calls when sibling
%  precedent alone is insufficient. Exclude = none uses all members.
class_expected_control(Class, Exclude, Verb) :-
    control_verb(Verb),
    ( class_majority_control(Class, Exclude, Verb) -> true
    ; learned_control(Class, Verb) ).

%! class_majority_control(+Class, +Exclude, +Verb) is semidet.
%  Verb is held by a strict majority of the class members other than Exclude.
class_majority_control(Class, Exclude, Verb) :-
    class_members(Class, Members0),
    ( Exclude == none -> Members = Members0 ; exclude(==(Exclude), Members0, Members) ),
    Members \== [],
    include(member_has_control(Class, Verb), Members, With),
    length(Members, NM), length(With, NW),
    NW * 2 > NM.

member_has_control(Class, Verb, Domain) :-
    controls_gating(Domain, Class, Vs), memberchk(Verb, Vs).

%! internalize_control(+Class, +Verb, -Result) is det.
%  Record a verified control into the learned registry so the detector expects it
%  for the class from now on. Result = internalized(Class,Verb) | already_known(Class,Verb).
internalize_control(Class, Verb, Result) :-
    ( learned_control(Class, Verb)
    ->  Result = already_known(Class, Verb)
    ;   assertz(learned_controls:learned_control(Class, Verb)),
        Result = internalized(Class, Verb) ).

%! engine_detects_unaided(+Domain, +Class, +Verb) is semidet.
%  True iff the engine detects the (Domain,Class,Verb) gap from sibling MAJORITY
%  alone — with no learned-control help, so no model call is needed.
engine_detects_unaided(Domain, Class, Verb) :-
    process_class(Domain, Class),
    controls_gating(Domain, Class, Own),
    \+ memberchk(Verb, Own),
    class_majority_control(Class, Domain, Verb).

%! generalized_control_gap(-Domain, -Class, -MissingVerb, -Siblings) is nondet.
%  Domain is in Class, lacks a control MissingVerb its siblings share by strict
%  majority, and Siblings are the class members that DO have that control.
generalized_control_gap(Domain, Class, Verb, Siblings) :-
    process_class(Domain, Class),
    controls_gating(Domain, Class, Own),
    class_expected_control(Class, Domain, Verb),
    \+ memberchk(Verb, Own),
    class_members(Class, All), exclude(==(Domain), All, Others),
    include(member_has_control(Class, Verb), Others, Siblings).

%! generalized_control_gaps(-Gaps) is det.
%  Gaps = [gap(Domain, Class, MissingVerb, Siblings), ...].
generalized_control_gaps(Gaps) :-
    findall(gap(D, C, V, S), generalized_control_gap(D, C, V, S), Gaps).

% ---------------------------------------------------------------------------
% Class-generic repair — synthesise and verify the missing control
% ---------------------------------------------------------------------------
% Given a named gap (Domain, Class, Verb), reconstruct the control as a
% send -> receive -> Verb hand-off routing the gated object to an independent
% approver, insert it before the class sensitive output, and verify in a sandbox
% that the amended process repairs bridge-free AND now gates the sensitive output
% behind the control. Override-aware (reads the ablated corpus during the
% benchmark); asserts nothing.

%! independent_approver(+Holder, -Approver) is semidet.
%  An approver distinct from the current holder (segregation of duties).
independent_approver(Holder, Approver) :-
    member(Approver, [finance_manager, treasurer, auditor]),
    Approver \== Holder, !.

%! gated_object(+Domain, +Class, -Obj) is semidet.
%  The object the class control gates: the source (Aux) consumed to produce the
%  sensitive output, provided that source is itself a produced domain object.
gated_object(Domain, Class, Obj) :-
    audit_actions(Domain, Acts),
    sensitive_output(Domain, Class, Sens),
    once(member(action(_, generate, _, _, Sens, Obj, _), Acts)),
    once(member(action(_, generate, _, _, Obj, _, _), Acts)).

%! oa_holder(+Domain, +Obj, -Holder) is det.  Override-aware current holder.
oa_holder(Domain, Obj, Holder) :-
    audit_actions(Domain, Acts),
    ( findall(A, member(action(_, receive, A, _, Obj, _, _), Acts), Rs), Rs \== []
    ->  last(Rs, Holder)
    ;   once(member(action(_, generate, G, _, Obj, _, _), Acts)), Holder = G ).

%! oa_tool(+Domain, +Class, -Tool) is det.  Tool of the sensitive-output generate.
oa_tool(Domain, Class, Tool) :-
    audit_actions(Domain, Acts),
    sensitive_output(Domain, Class, Sens),
    once(member(action(_, generate, _, Tool, Sens, _, _), Acts)).

%! generalized_control_chain(+Domain, +Class, +Verb, -Chain) is semidet.
generalized_control_chain(Domain, Class, Verb, [Send, Receive, Control]) :-
    gated_object(Domain, Class, Obj),
    oa_holder(Domain, Obj, Holder),
    independent_approver(Holder, Approver),
    oa_tool(Domain, Class, Tool),
    atomic_list_concat([ctrl_send, Domain, Verb, Obj], '__', SendId),
    atomic_list_concat([ctrl_recv, Domain, Verb, Obj], '__', RecvId),
    atomic_list_concat([ctrl_do,   Domain, Verb, Obj], '__', CtrlId),
    atom_concat(Obj, ':sent_for_control',     SentRes),
    atom_concat(Obj, ':received_for_control', RecvRes),
    format(atom(CtrlRes), '~w:control_~w', [Obj, Verb]),
    Send    = action(SendId, send,    Holder,   Tool, Obj, Approver, SentRes),
    Receive = action(RecvId, receive, Approver, Tool, Obj, Holder,   RecvRes),
    Control = action(CtrlId, Verb,    Approver, Tool, Obj, Holder,   CtrlRes).

%! insert_before_sensitive(+Domain, +Class, +Acts, +Chain, -Candidate) is det.
insert_before_sensitive(Domain, Class, Acts, Chain, Candidate) :-
    ( sensitive_output(Domain, Class, Sens),
      nth0(IS, Acts, action(_, generate, _, _, Sens, _, _)) -> true ; IS = 0 ),
    length(Before, IS), append(Before, After, Acts),
    append(Before, Chain, Tmp), append(Tmp, After, Candidate).

%! control_now_gates(+Domain, +Class, +Verb, +Ordered) is semidet.
control_now_gates(Domain, Class, Verb, Ordered) :-
    gated_object(Domain, Class, Obj),
    sensitive_output(Domain, Class, Sens),
    nth0(IV, Ordered, action(_, Verb, _, _, Obj, _, _)),
    nth0(IS, Ordered, action(_, generate, _, _, Sens, _, _)),
    IV < IS.

%! verify_generalized_control(+Domain, +Class, +Verb, -Verdict) is det.
%  verified(control_reconstructed(Domain, Verb)) iff the synthesised control
%  repairs bridge-free and re-gates the sensitive output; else refuted(Reason).
verify_generalized_control(Domain, Class, Verb, Verdict) :-
    audit_actions(Domain, Acts),
    ( generalized_control_chain(Domain, Class, Verb, Chain)
    ->  insert_before_sensitive(Domain, Class, Acts, Chain, Candidate),
        once(repair_process(Candidate, Repaired)),
        length(Candidate, LC), length(Repaired, LR),
        ( LR =:= LC
        ->  ( control_now_gates(Domain, Class, Verb, Repaired)
            ->  Verdict = verified(control_reconstructed(Domain, Verb))
            ;   Verdict = refuted(not_gating(Domain, Verb)) )
        ;   NB is LR - LC, Verdict = refuted(introduces_bridges(NB)) )
    ;   Verdict = refuted(no_candidate(Domain)) ).

% ---------------------------------------------------------------------------
% Repair-validity (Item 4, Paper 4a v2) — score ANY proposed repair chain
% ---------------------------------------------------------------------------
% Generalises the bridge-free+gating check above into a repair-QUALITY scorer
% usable on a chain from ANY source (the engine's own synthesis via
% generalized_control_chain/4, OR an externally supplied one, e.g. a recorded
% LLM answer): well-formed action/7 shape, real (non-fabricated) actor/tool ids,
% then the same bridge-free+gating bar verify_generalized_control/4 applies.

%! corpus_known_actors_tools(-Actors, -Tools) is det.
%  The vocabulary used ANYWHERE in the *accounting network* (every domain that
%  belongs to one of the four process classes — disbursement, master_data,
%  verification, reporting_reconciliation — i.e. process_class(D, _)) — the
%  engine's own `independent_approver` deliberately routes to a genuine
%  COMPANY-WIDE role (finance_manager/treasurer/auditor) that may not appear in
%  the one process file being repaired, so "real" must be scoped to the whole
%  company's process model, not a single domain, or the engine's own repairs
%  would be wrongly flagged as fabricated. Scoping to process_class/2 (rather
%  than every available_process/1 in whatever else happens to be loaded in the
%  same Prolog session) is deliberate: this benchmark's "company" is the
%  fourteen-process accounting network, and an unrelated demo/test domain
%  (e.g. a generic `sales` or `windows` walkthrough) coincidentally using a
%  common token like `system` as a tool name must NOT make that token "real"
%  for THIS company — that would make the metric depend on which unrelated
%  domains happen to be loaded, rather than on the accounting network itself.
%  This still correctly rejects an invented atom (`none`, `system`, a
%  hallucinated tool name) that appears nowhere in the accounting network, and
%  an object name used in the wrong slot.
corpus_known_actors_tools(Actors, Tools) :-
    findall(A,
        ( process_class(D, _), once(process_actions(D, Acts)),
          member(action(_, _, A, _, _, _, _), Acts) ),
        As0),
    findall(T,
        ( process_class(D, _), once(process_actions(D, Acts)),
          member(action(_, _, _, T, _, _, _), Acts) ),
        Ts0),
    sort(As0, Actors), sort(Ts0, Tools).

%! well_formed_action_shape(+Action) is semidet.
well_formed_action_shape(action(Id, Verb, Actor, Tool, Obj, Aux, Result)) :-
    atom(Id), atom(Verb), atom(Actor), atom(Tool), atom(Obj), atom(Result),
    ( atom(Aux) -> true ; Aux = at(H, L), atom(H), atom(L) ).

%! real_ids_control_action(+Domain, +Action) is semidet.
%  Actor and Tool are both genuine entities used somewhere in the registered
%  corpus (catches fabricated/placeholder ids like `none`, `system`, or an
%  invented tool name, and an object name used in the wrong slot). Domain is
%  unused (real-ness is corpus-scoped, see corpus_known_actors_tools/2) but kept
%  for a stable call shape alongside the other per-action checks.
real_ids_control_action(_Domain, action(_, _, Actor, Tool, _, _, _)) :-
    corpus_known_actors_tools(Actors, Tools),
    memberchk(Actor, Actors),
    memberchk(Tool, Tools).

%! repair_validity(+Domain, +Class, +Verb, +Ablated, +Chain, -Verdict) is det.
%  Verdict = valid | invalid(Reason), Reason in {malformed_action, fabricated_id,
%  introduces_bridges(N), not_gating}. Ablated = the domain's ablated actions
%  (the blind gap); Chain = the proposed repair (1+ actions) to insert before the
%  class sensitive output. This is Item 4's FOUR-criteria bar only (well-formed,
%  real ids, bridge-free, gates) — segregation-of-duties/custody is a SEPARATE,
%  additional check (repair_segregation_verdict/5, Item 1) so Item 4's already-
%  measured numbers are not retroactively changed by the Item 1 adversarial test.
repair_validity(Domain, Class, Verb, Ablated, Chain, Verdict) :-
    ( \+ ( member(A, Chain), \+ well_formed_action_shape(A) )
    ->  ( \+ ( member(A, Chain), \+ real_ids_control_action(Domain, A) )
        ->  insert_before_sensitive(Domain, Class, Ablated, Chain, Candidate),
            once(repair_process(Candidate, Repaired)),
            length(Candidate, LC), length(Repaired, LR),
            ( LR =:= LC
            ->  ( control_now_gates(Domain, Class, Verb, Repaired)
                ->  Verdict = valid
                ;   Verdict = invalid(not_gating) )
            ;   NB is LR - LC, Verdict = invalid(introduces_bridges(NB)) )
        ;   Verdict = invalid(fabricated_id) )
    ;   Verdict = invalid(malformed_action) ).

% ---------------------------------------------------------------------------
% Adversarial condition (Item 1, Paper 4a v2) — segregation-of-duties /
% custody check + a locally-plausible but internally contradictory chain
% ---------------------------------------------------------------------------
% A "C4-style" adversarial repair: structurally a well-formed, real-id,
% bridge-free, gating chain (it would pass every check above), YET it does not
% actually provide the control it claims to — the approver is the SAME person
% who already holds the object (self_approval, no segregation of duties) OR
% the approver never actually received the object in the proposed chain
% (no_custody, approval without review). Both are catchable ONLY by tracing the
% producer/consumer (send/receive) graph — the kind of structural check an LLM
% reading the chain as plausible-looking text has no mechanism to perform.

%! repair_segregation_verdict(+Domain, +Class, +Verb, +Chain, -Verdict) is det.
%  Verdict = ok | self_approval | no_custody. Vacuously `ok` when Verb does not
%  act on the gated object in Chain at all (the later bridge-free+gates check
%  catches that case as `not_gating`) or no gated object resolves.
repair_segregation_verdict(Domain, Class, Verb, Chain, Verdict) :-
    ( gated_object(Domain, Class, Obj)
    ->  ( member(action(_, Verb, Approver, _, Obj, _, _), Chain)
        ->  oa_holder(Domain, Obj, OriginalHolder),
            ( Approver == OriginalHolder
            ->  Verdict = self_approval
            ;   ( member(action(_, receive, Approver, _, Obj, _, _), Chain)
                ->  Verdict = ok
                ;   Verdict = no_custody ) )
        ;   Verdict = ok )
    ;   Verdict = ok ).

%! self_approval_chain(+Domain, +Class, +Verb, -Chain) is semidet.
%  A locally-plausible send->receive->Verb hand-off EXCEPT it routes back to
%  the SAME holder who already has the object — self-approval, zero
%  segregation of duties, despite looking exactly like a real control chain.
self_approval_chain(Domain, Class, Verb, [Send, Receive, Control]) :-
    gated_object(Domain, Class, Obj),
    oa_holder(Domain, Obj, Holder),
    oa_tool(Domain, Class, Tool),
    atomic_list_concat([adv_self_send, Domain, Verb, Obj], '__', SendId),
    atomic_list_concat([adv_self_recv, Domain, Verb, Obj], '__', RecvId),
    atomic_list_concat([adv_self_do,   Domain, Verb, Obj], '__', CtrlId),
    atom_concat(Obj, ':sent_for_self_review',     SentRes),
    atom_concat(Obj, ':received_for_self_review', RecvRes),
    format(atom(CtrlRes), '~w:control_~w', [Obj, Verb]),
    Send    = action(SendId, send,    Holder, Tool, Obj, Holder, SentRes),
    Receive = action(RecvId, receive, Holder, Tool, Obj, Holder, RecvRes),
    Control = action(CtrlId, Verb,    Holder, Tool, Obj, Holder, CtrlRes).

%! no_custody_chain(+Domain, +Class, +Verb, -Chain) is semidet.
%  A single bare control action naming a plausible independent approver who
%  never actually receives the object in this chain — approval without custody.
no_custody_chain(Domain, Class, Verb, [Control]) :-
    gated_object(Domain, Class, Obj),
    oa_tool(Domain, Class, Tool),
    control_approver(Approver),
    atomic_list_concat([adv_nocust_do, Domain, Verb, Obj], '__', CtrlId),
    format(atom(CtrlRes), '~w:control_~w', [Obj, Verb]),
    Control = action(CtrlId, Verb, Approver, Tool, Obj, none, CtrlRes).

% ---------------------------------------------------------------------------
% Reporting
% ---------------------------------------------------------------------------

%! print_control_audit_report is det.
print_control_audit_report :-
    controlled_processes(Controlled),
    control_gaps(Gaps),
    format("CONTROL AUDIT (disbursement processes)~n"),
    format("  controlled (approval gates payment): ~w~n", [Controlled]),
    ( Gaps == []
    ->  format("  control gaps: none~n")
    ;   format("  control gaps:~n"),
        forall(member(Domain-gap(missing_control(V, Obj), _), Gaps),
               ( verify_control_gap(Domain, Verdict),
                 format("      ~w: missing ~w of ~w  -> ~w~n", [Domain, V, Obj, Verdict]) )) ).

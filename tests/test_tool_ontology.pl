% test_tool_ontology.pl
%
% Discovery Phase — D3: instrument (Tool-slot) ontology + rules of omission.
%
% The load-bearing claim of D3 is that the previously inert Tool slot now
% changes an inference *outcome*: the SAME action over the SAME empty knowledge
% state raises an existence gap when the actor wields a non-instrument, but
% raises NO gap when the actor wields an instrument whose class supplies the
% object.  These tests pin that outcome change, show it is invariant under
% brand substitution (the omission of vendor_brand), and that the ontology
% hierarchy / capability / substitutability relations are well-formed.
%
% Zero-regression guard: the hook only fires for instruments registered in
% tool_ontology; any other Tool atom leaves engine behaviour unchanged (proved
% by the full suite, and by the `unknown_tool` case below).

:- module(test_tool_ontology, [run_tool_ontology_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module('../data/tool_ontology').
:- use_module(sempl(process_model), []).

run_tool_ontology_tests :-
    run_tests(tool_ontology).

% Probe the live engine hook in its own module (apply_action_to_knowledge/4 is
% included into process_model and reached by a module-qualified call).
knowledge_gaps(Tool, Object, Gaps) :-
    process_model:apply_action_to_knowledge(
        action(s1, send, alice, Tool, Object, bob, ''),
        [], _StatesOut, Gaps).

:- begin_tests(tool_ontology).

% ===========================================================================
% THE INFERENCE-OUTCOME CHANGE (the reason D3 earns its complexity)
% ===========================================================================

% Baseline: with a non-instrument tool, alice does not know email_message and
% nobody created it -> existence gap, exactly as before D3.
test(unknown_tool_still_raises_gap) :-
    knowledge_gaps(pen, email_message, Gaps),
    assertion(Gaps \== []),
    assertion(memberchk(existence_gap(s1, email_message, _, _), Gaps)).

% Wired Tool slot: a capable instrument (email_service) supplies the object,
% so the gap is suppressed.  Same actor, same object, same empty state — only
% the Tool changed.  This is the outcome flip.
test(capable_tool_suppresses_gap) :-
    knowledge_gaps(gmail, email_message, Gaps),
    assertion(Gaps == []).

% The suppression is invariant under brand substitution within the class:
% gmail and exchange are substitutable, so the omission of vendor_brand holds.
test(substitutable_brand_same_outcome) :-
    knowledge_gaps(gmail, email_message, GmailGaps),
    knowledge_gaps(exchange, email_message, ExchangeGaps),
    assertion(GmailGaps == ExchangeGaps),
    assertion(ExchangeGaps == []),
    assertion(tools_substitutable(gmail, exchange)),
    assertion(omission_rule(send, vendor_brand, _)).

% Generalises beyond email: an email_agent (client) and a payment_gateway also
% supply their objects.
test(generalises_beyond_email_service) :-
    assertion(tool_grants_access(outlook, send, email_message)),       % agent form
    assertion(tool_grants_access(stripe, transfer, payment_record)),   % payment family
    assertion(tool_grants_access(google_docs, send, report_document)). % document family

% A capable instrument does not grant access to an unrelated object class.
test(capability_is_object_scoped) :-
    assertion(\+ tool_grants_access(gmail, send, payment_record)),
    assertion(\+ tool_grants_access(stripe, send, email_message)).

% ===========================================================================
% ONTOLOGY WELL-FORMEDNESS
% ===========================================================================

% Hierarchy: members reach a top-level class through the subclass closure.
test(hierarchy_reaches_service_root) :-
    assertion(tool_isa(gmail, email_service)),
    assertion(tool_isa(gmail, communication_service)),
    assertion(tool_isa(gmail, service)),
    assertion(tool_isa(email_message, message)),
    assertion(tool_isa(email_message, content)).

% Every registered instrument has at least one resolvable capability OR is an
% object-class member (object-side instruments carry no capability of their own).
test(every_instrument_classified) :-
    forall(tool_class(Member, _),
           assertion(( tool_provides(Member, _)
                     ; object_in_class(Member, _) ))).

% Capabilities resolve to a concrete object class.
test(capabilities_resolve_to_object_class) :-
    forall(( tool_capability(_, Cap) ),
           assertion(( capability_object(Cap, O), atom(O) ))).

% Substitutability is symmetric and never reflexive.
test(substitutability_symmetric_irreflexive) :-
    forall(tools_substitutable(A, B),
           ( assertion(A \== B),
             assertion(tools_substitutable(B, A)) )).

% Rules of omission are present and well-formed (pattern atom-or-var, detail
% atom, reason a string).
test(omission_rules_well_formed) :-
    findall(P-D, detail_omitted(P, D), Pairs),
    assertion(Pairs \== []),
    forall(omission_rule(_, Detail, Reason),
           ( assertion(atom(Detail)), assertion(atom(Reason)) )),
    assertion(memberchk(send-vendor_brand, Pairs)).

:- end_tests(tool_ontology).

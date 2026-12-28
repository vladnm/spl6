% tool_ontology.pl — Instrument (Tool-slot) ontology + rules of omission
%
% Discovery Phase D3.  Until now the Tool slot of action/7
%   action(Id, Pattern, Actor, Tool, Object, Aux, Result)
% was inert: src/knowledge_gap_core.pl discarded it as `_Tool`.  This module
% gives the Tool slot a first-class semantics so the engine can reason about the
% *instrument* an actor wields, and a complementary set of *rules of omission*
% that say which instrument detail is irrelevant for a given pattern.
%
% Two design commitments (complexity control):
%   1. Reasoning is at CLASS level, never brand level.  gmail and exchange are
%      both email_service; an inference that holds for one holds for the other.
%   2. A relation or omission rule earns its place ONLY when it can change an
%      inference *outcome* on a benchmark.  The load-bearing hook is
%      tool_grants_access/3, consumed at the `_Tool` site to suppress a spurious
%      access/existence gap when the wielded instrument supplies the object.
%
% Hierarchy (generalised beyond email):
%   service ── communication_service ── email_service     {gmail, exchange, outlook_server}
%          ├─ content_service       ── document_service   {google_docs, sharepoint}
%          └─ transaction_service   ── payment_gateway    {stripe, paypal}
%   communication_client ── email_agent      {outlook, thunderbird, apple_mail}
%   content_client       ── document_agent   {word}
%   content ── message        {email_message}
%           ├─ document       {report_document}
%           └─ metadata ── email_metadata {subject, to, from, cc, bcc}
%   financial_record         {payment_record}
%
% SAFETY: this module is pure ontology.  The engine hook (tool_grants_access/3)
% only fires for instruments REGISTERED here; any Tool atom that is not a
% registered instrument leaves engine behaviour exactly as before.

:- module(tool_ontology, [
    tool_class/2,             % ?Tool, ?Class            — direct membership
    tool_subclass/2,          % ?Class, ?SuperClass      — hierarchy edge
    class_ancestor/2,         % ?Class, ?Ancestor        — reflexive-transitive
    tool_isa/2,               % ?ToolOrClass, ?Class     — transitive membership
    tool_capability/2,        % ?Class, ?Capability
    tool_provides/2,          % ?Tool, ?Capability       — capability via class
    capability_object/2,      % ?Capability, ?ObjectClass
    object_in_class/2,        % ?Object, ?ObjectClass
    tool_grants_access/3,     % ?Tool, ?Pattern, ?Object — ENGINE HOOK
    tool_substitutability/2,  % ?ToolA, ?ToolB           — declared base pair
    tools_substitutable/2,    % ?ToolA, ?ToolB           — derived equivalence
    omission_rule/3,          % ?Pattern, ?Detail, ?Reason
    detail_omitted/2          % ?Pattern, ?Detail
]).

:- discontiguous tool_class/2.
:- discontiguous tool_capability/2.

% ============================================================================
% CLASS MEMBERSHIP  tool_class(Member, Class)
% ============================================================================
% --- Communication instruments (email) -------------------------------------
tool_class(gmail,          email_service).
tool_class(exchange,       email_service).
tool_class(outlook_server, email_service).
tool_class(outlook,        email_agent).
tool_class(thunderbird,    email_agent).
tool_class(apple_mail,     email_agent).
% object-side members carried by the email family
tool_class(email_message,  message).
tool_class(subject,        email_metadata).
tool_class(to,             email_metadata).
tool_class(from,           email_metadata).
tool_class(cc,             email_metadata).
tool_class(bcc,            email_metadata).

% --- Document instruments (generalisation beyond email) --------------------
tool_class(google_docs,      document_service).
tool_class(sharepoint,       document_service).
tool_class(word,             document_agent).
tool_class(report_document,  document).

% --- Payment instruments (generalisation beyond email) ---------------------
tool_class(stripe,         payment_gateway).
tool_class(paypal,         payment_gateway).
tool_class(payment_record, financial_record).

% ============================================================================
% CLASS HIERARCHY  tool_subclass(Class, SuperClass)
% ============================================================================
tool_subclass(email_service,         communication_service).
tool_subclass(document_service,      content_service).
tool_subclass(payment_gateway,       transaction_service).
tool_subclass(email_agent,           communication_client).
tool_subclass(document_agent,        content_client).
tool_subclass(communication_service, service).
tool_subclass(content_service,       service).
tool_subclass(transaction_service,   service).
tool_subclass(email_metadata,        metadata).
tool_subclass(message,               content).
tool_subclass(document,              content).
tool_subclass(metadata,              content).

%! class_ancestor(?Class, ?Ancestor) is nondet.
%  Reflexive-transitive closure over tool_subclass/2 (every class is its own
%  ancestor).
class_ancestor(C, C).
class_ancestor(C, A) :-
    tool_subclass(C, P),
    class_ancestor(P, A).

%! tool_isa(?ToolOrClass, ?Class) is nondet.
%  A member (tool/object) or a class is-a every ancestor of its class.
tool_isa(Tool, Class) :-
    tool_class(Tool, Direct),
    class_ancestor(Direct, Class).
tool_isa(SubClass, Ancestor) :-
    tool_subclass(SubClass, _),
    class_ancestor(SubClass, Ancestor).

% ============================================================================
% CAPABILITIES  tool_capability(Class, Capability)
% ============================================================================
% A capability is a functor over the OBJECT CLASS it acts on, e.g.
%   provides(message)  — can supply a message to its user
%   transmits(message) — can move a message to a recipient
tool_capability(email_service,    provides(message)).
tool_capability(email_service,    transmits(message)).
tool_capability(email_service,    stores(message)).
tool_capability(email_agent,      composes(message)).
tool_capability(email_agent,      reads(message)).
tool_capability(document_service, provides(content)).
tool_capability(document_service, stores(content)).
tool_capability(document_agent,   composes(content)).
tool_capability(payment_gateway,  transfers(financial_record)).
tool_capability(payment_gateway,  provides(financial_record)).

%! tool_provides(?Tool, ?Capability) is nondet.
%  A tool has every capability declared on any of its ancestor classes.
tool_provides(Tool, Capability) :-
    tool_isa(Tool, Class),
    tool_capability(Class, Capability).

%! capability_object(?Capability, ?ObjectClass) is det.
%  The object class a capability acts on.
capability_object(provides(O),   O).
capability_object(transmits(O),  O).
capability_object(composes(O),   O).
capability_object(reads(O),      O).
capability_object(stores(O),     O).
capability_object(transfers(O),  O).

%! object_in_class(?Object, ?ObjectClass) is nondet.
%  True when Object is (a member of / is-a / literally) ObjectClass.
object_in_class(Object, ObjectClass) :-
    nonvar(Object),
    ( tool_isa(Object, ObjectClass)
    ; Object == ObjectClass
    ).

% ============================================================================
% ENGINE HOOK  tool_grants_access(Tool, Pattern, Object)
% ============================================================================
%! tool_grants_access(+Tool, +Pattern, +Object) is semidet.
%  True when the wielded instrument supplies the Object the actor needs, so no
%  access/existence gap should be raised.  Reasoning is at class level, so the
%  result is invariant under brand substitution (see omission_rule/3); Pattern
%  is accepted for future pattern-specific refinement but the current rule is
%  pattern-agnostic (it is only consulted in the gap branch, after creation /
%  intake patterns have already been excluded by the caller).
tool_grants_access(Tool, _Pattern, Object) :-
    nonvar(Tool),
    Tool \== '',
    Tool \== unspecified,
    tool_provides(Tool, Capability),
    capability_object(Capability, ObjectClass),
    object_in_class(Object, ObjectClass),
    !.

% ============================================================================
% SUBSTITUTABILITY
% ============================================================================
% Declared base pairs (one direction; symmetry handled by tools_substitutable/2).
tool_substitutability(gmail,       exchange).
tool_substitutability(outlook,     thunderbird).
tool_substitutability(stripe,      paypal).
tool_substitutability(google_docs, sharepoint).

%! tools_substitutable(?A, ?B) is nondet.
%  Two instruments are interchangeable when either a base pair declares it, or
%  they share a direct class (same capability set).  Symmetric; never reflexive.
tools_substitutable(A, B) :-
    ( tool_substitutability(A, B) ; tool_substitutability(B, A) ),
    A \== B.
tools_substitutable(A, B) :-
    tool_class(A, C),
    tool_class(B, C),
    A \== B.

% ============================================================================
% RULES OF OMISSION  omission_rule(Pattern, Detail, Reason)
% ============================================================================
% Each rule states an instrument detail that is irrelevant for inference under
% a pattern.  The engine already realises these by reasoning at class level;
% the rules document the invariant and let tests assert it explicitly.  Pattern
% may be left unbound to mean "for any pattern".
omission_rule(send, vendor_brand,
    'Within a substitutable instrument class the specific vendor (gmail vs exchange) never changes delivery inference; reason at class level.').
omission_rule(receive, vendor_brand,
    'Intake inference depends on the instrument class capability, not on the brand of the receiving instrument.').
omission_rule(compare, email_metadata_field,
    'A comparison outcome does not depend on which email_metadata field (to / cc / bcc) carried the compared value.').
omission_rule(_, agent_vs_service_form,
    'For object-access inference an email_agent and an email_service are interchangeable when both expose the required capability.').

%! detail_omitted(?Pattern, ?Detail) is nondet.
%  Projection of omission_rule/3 dropping the human-readable reason.
detail_omitted(Pattern, Detail) :-
    omission_rule(Pattern, Detail, _).

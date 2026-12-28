% ontology_custody_audit.pl — schema-completeness gaps from process custody (Phase XV / P15-G)
%
% docs/sempl_next_steps.md "Phase XV", P15-G; ../AIFramework/5-Work5_Directions.md
% §4B (Direction F). An OWL/RDF schema is checked against the WORKFLOWS that must be
% expressed in it: SEMPL reads each step's custody — who acts, on what, with which
% tool, handing what to whom, made from what, decided about whom — and asks whether
% the schema has a property for every role that custody needs. A role with no
% property is a SCHEMA-COMPLETENESS gap: there is nothing for a shape (SHACL) or an
% axiom (OWL) to constrain, so conformance validation cannot see it. Complementary
% to SHACL/OWL validation — run both.
%
% FIRST TARGET: schema.org (data/external/schemaorg/schemaorg-current-https.ttl,
% downloaded 2026-11-07, sha256 7f15ca89398c4f23...). Workflows: the 20 library
% accounting processes, mapped verb -> schema.org Action class (action_class/3, a
% stated modelling choice). schema.org is a web-markup vocabulary, not a process
% language: its gaps are gaps RELATIVE TO PROCESS CONTROL, not defects.
%
% ROLES a step needs (from L3 custody; action(Id, Verb, Actor, Tool, Object, X, _)):
%   agent       always                                    agent
%   object      always (a created object is the `result`) object | result
%   instrument  the tool, when it is not the actor           instrument
%   recipient   outbound hand-over to party X; a decision about X's work; a review
%               of work X handed in                         recipient
%   sender      inbound hand-over from party X               sender
%   input       creation from object X                       object | instrument
%   reference   comparison against object X                  instrument | object
%   authorization  creation from an input X that ANOTHER actor approved earlier
%               (a decision gate on X): the made thing must be able to name the
%               decision or its maker — any property of the class whose name is
%               about authorising, approving or endorsing (computed from the
%               schema, not listed by hand)
% MODES: strict (only the role's own properties) and lenient (`participant`, the
% generic co-agent, also fills a party role — the role is then lost). A party is an
% entity that acts somewhere in the process or has an agent class.
%
% Read-only: the schema is loaded once; seeded removals are always restored.
%
% Exported predicates:
%   load_schema/1           +File          (idempotent)
%   class_properties/2      +Class, -Props (local names; with inheritance)
%   action_class/3          ?Verb, ?Class, ?Note
%   step_roles/3            +Actions, +Step, -Roles   [role(Role, Filler)]
%   schema_gaps/3           +Mode, +Domain, -Gaps     [gap(Step, Verb, Class, Role)]
%   with_property_removed/3 +Class, +Prop, :Goal      seeded removal, restored
%   rdf_route_has/3         +Class, +Prop, -Bool      the second route: a direct
%                           RDF query (subClassOf* / domainIncludes), not the cache

:- module(ontology_custody_audit, [load_schema/1, class_properties/2, action_class/3,
                                   step_roles/3, schema_gaps/3, with_property_removed/3,
                                   rdf_route_has/3, schema_file/1,
                                   profile/2, p_class_properties/3, p_gaps/4, p_requirements/3,
                                   p_satisfied/4, p_with_property_removed/3, p_rdf_route_has/4,
                                   cure_property/3, p_with_cure/5, profile_graph_digest/2,
                                   with_mapping_override/3, attached/3, prop_iri/3, iri/3]).
:- use_module('../sempl_paths').

:- use_module(library(semweb/rdf11)).
:- use_module(library(semweb/turtle)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(sempl(process_library_registry), [process_actions/2]).
:- use_module(sempl(process_model), [object_lifecycle_pattern/3]).
:- use_module(sempl_data(cnl_ontology), [verb_pattern/2]).
:- use_module(sempl_data(outcome_space), [receiving_pattern/1]).
:- use_module(sempl_data(agent_classes), [agent_class/2]).

:- rdf_register_prefix(schema, 'https://schema.org/').

:- dynamic schema_loaded/1.
%  Work 7 S2-8: a sandbox mapping (model-proposed, validated) consulted before the
%  hand-written one; asserted only inside with_mapping_override/3.
:- dynamic mapping_override/3.      % mapping_override(Profile, step_class(Verb) | role(Role), Value)

schema_file(F) :-
    sempl_root(Dir),
    atomic_list_concat([Dir, '/data/external/schemaorg/schemaorg-current-https.ttl'], F).

%! load_schema(+File) is det.
load_schema(F) :- schema_loaded(F), !.
%  One named graph per file: loading a second file into an already-populated graph
%  replaces it (found 2026-11-07 when PROV-O and ORG were added: schema.org wiped
%  PROV-O's triples).
load_schema(F) :-
    ( file_name_extension(_, owl, F) -> Fmt = xml ; Fmt = turtle ),
    rdf_load(F, [format(Fmt), graph(F)]), assertz(schema_loaded(F)).

ensure_schema :- schema_file(F), load_schema(F).

% ---------------------------------------------------------------------------
% The mapping: SEMPL verb -> schema.org Action class (a stated modelling choice)
% ---------------------------------------------------------------------------

%! action_class(?Verb, ?Class, ?Note) is nondet.
action_class(generate, 'CreateAction',    'the created object is the result').
action_class(send,     'SendAction',      '').
action_class(receive,  'ReceiveAction',   '').
action_class(approve,  'AuthorizeAction', 'schema.org has no ApproveAction; AcceptAction is the alternative').
action_class(authorize,'AuthorizeAction', '').
action_class(compare,  'CheckAction',     'inspecting an object against another').
action_class(review,   'AssessAction',    'forming a judgement of handed-in work').
action_class(activate, 'ActivateAction',  '').

role_properties(agent,      [agent]).
role_properties(object,     [object]).
role_properties(result,     [result]).
role_properties(instrument, [instrument]).
role_properties(recipient,  [recipient]).
role_properties(sender,     [sender]).
role_properties(input,      [object, instrument]).
role_properties(reference,  [instrument, object]).

%  Authorisation is a link to a DECISION, not a party: a generic co-agent cannot
%  stand in for it, in either mode (corrected 2026-11-07, when the PROV-O and ORG
%  profiles were added; the first version let `participant` fill it).
party_role(recipient). party_role(sender).

% ---------------------------------------------------------------------------
% Schema access
% ---------------------------------------------------------------------------

%! class_properties(+Class, -Props) is det.  Local names, inherited included.
class_properties(Class, Props) :-
    ensure_schema,
    rdf_global_id(schema:Class, C),
    findall(P, ( superclass_or_self(C, A), rdf(PI, schema:domainIncludes, A),
                 atom_concat('https://schema.org/', P, PI) ), Ps0),
    sort(Ps0, Props).

superclass_or_self(C, C).
superclass_or_self(C, A) :- rdf_reachable(C, rdfs:subClassOf, A), A \== C.

%! rdf_route_has(+Class, +Prop, -Bool) is det.
%  The second, independent route: one direct graph query per (class, property).
rdf_route_has(Class, Prop, Bool) :-
    ensure_schema,
    rdf_global_id(schema:Class, C), rdf_global_id(schema:Prop, P),
    (   rdf_reachable(C, rdfs:subClassOf, A), rdf(P, schema:domainIncludes, A) -> Bool = true
    ;   Bool = false
    ).

%! with_property_removed(+Class, +Prop, :Goal) is semidet.
%  Seeded gap: remove every domainIncludes triple that gives Class the property
%  (on the class or an ancestor), run Goal, restore the triples.
:- meta_predicate with_property_removed(+, +, 0).
with_property_removed(Class, Prop, Goal) :-
    ensure_schema,
    rdf_global_id(schema:Class, C), rdf_global_id(schema:Prop, P),
    findall(rdf(P, schema:domainIncludes, A, G),
            ( superclass_or_self(C, A), rdf(P, schema:domainIncludes, A, G) ), Ts),
    setup_call_cleanup(forall(member(rdf(S, Pr, O, G), Ts), rdf_retractall(S, Pr, O, G)),
                       once(Goal),
                       forall(member(rdf(S, Pr, O, G), Ts), rdf_assert(S, Pr, O, G))).

% ---------------------------------------------------------------------------
% Roles a step needs (from custody)
% ---------------------------------------------------------------------------

%! step_roles(+Actions, +Step, -Roles) is det.
step_roles(Acts, action(_, V, A, T, O, X, _), Roles) :-
    findall(R, step_role(Acts, V, A, T, O, X, R), Rs0), sort(Rs0, Roles).

step_role(_, _, A, _, _, _, role(agent, A)).
step_role(_, V, _, _, O, _, role(Role, O)) :- ( creation(V) -> Role = result ; Role = object ).
step_role(_, _, A, T, _, _, role(instrument, T)) :- atom(T), T \== A.
step_role(Acts, V, A, _, _, X, role(Role, X)) :-
    atom(X), X \== A, party(Acts, X),
    (   receiving_pattern(V) -> Role = sender
    ;   verb_pattern(V, movement) -> Role = recipient
    ;   verb_pattern(V, decision_gate) -> Role = recipient
    ;   verb_pattern(V, info_processing) -> Role = recipient
    ).
step_role(Acts, V, A, _, _, X, role(authorization, X)) :-
    creation(V), atom(X), \+ party(Acts, X),
    member(action(_, GV, G, _, X, _, _), Acts), verb_pattern(GV, decision_gate), G \== A, !.
step_role(Acts, V, _, _, O, X, role(Role, X)) :-
    atom(X), X \== O, \+ party(Acts, X),
    (   creation(V) -> Role = input
    ;   verb_pattern(V, info_processing) -> Role = reference
    ).

creation(V) :- once(object_lifecycle_pattern(V, creation, _)).

party(Acts, X) :- ( memberchk(action(_, _, X, _, _, _, _), Acts) -> true ; agent_class(X, _) ), !.

% ---------------------------------------------------------------------------
% Gaps
% ---------------------------------------------------------------------------

%! schema_gaps(+Mode, +Domain, -Gaps) is det.  Mode = strict | lenient.
%  A step whose verb has no mapped class is gap(Step, Verb, none, class).
schema_gaps(Mode, D, Gaps) :-
    once(process_actions(D, Acts)),
    findall(gap(Id, V, Class, Role),
            ( member(Act, Acts), Act = action(Id, V, _, _, _, _, _),
              (   action_class(V, Class, _)
              ->  class_properties(Class, Props),
                  step_roles(Acts, Act, Roles), member(role(Role, _), Roles),
                  \+ satisfied(Mode, Role, Props)
              ;   Class = none, Role = class
              ) ),
            Gaps0),
    sort(Gaps0, Gaps).

satisfied(_, authorization, Props) :-
    member(P, Props), member(M, [authori, approv, endors]), sub_atom(P, _, _, _, M), !.
satisfied(_, Role, Props) :- role_properties(Role, Ps), member(P, Ps), memberchk(P, Props), !.
satisfied(lenient, Role, Props) :- party_role(Role), memberchk(participant, Props).

% ===========================================================================
% Profiles: one audit, several vocabularies (P15-G ontologies two and three)
% ===========================================================================
%
% A profile states how a vocabulary is read: its file, its namespace, how a
% property attaches to a class (schema.org: schema:domainIncludes; OWL:
% rdfs:domain, possibly a union), which class a workflow step is an instance of,
% which properties fill each role, and whether the vocabulary models ACTIVITIES
% (requirements per step) or AGENTS (requirements per actor and per decision).
%
%   schemaorg  web-markup actions (the first profile, above)
%   provo      W3C PROV-O: every step is a prov:Activity (PROV has no activity
%              sub-types: the verb itself is not expressible as a type)
%   org        W3C ORG: organisations, posts, memberships, roles — no actions, so
%              the custody needs are read at the agent level: every acting party
%              must be placeable in the organisation, and every decision needs a
%              reporting line between decider and preparer and an AUTHORITY to
%              decide on that kind of thing
%
% Exported (profile versions):
%   profile/2               ?Profile, ?Description
%   p_class_properties/3    +Profile, +ClassIRI, -LocalNames
%   p_gaps/4                +Profile, +Mode, +Domain, -Gaps
%   p_requirements/3        +Profile, +Domain, -Reqs   [req(Ref, ClassIRIs, Role)]
%   p_satisfied/4           +Profile, +Mode, +Role, +LocalNames
%   p_with_property_removed/3  +Profile, +PropLocal, :Goal   (every attachment)
%   p_rdf_route_has/4       +Profile, +ClassIRI, +PropLocal, -Bool

:- multifile profile_file/2.

profile(schemaorg, 'schema.org (web markup actions)').
profile(provo,     'W3C PROV-O (provenance: activities, entities, agents)').
profile(org,       'W3C ORG (organisations, posts, memberships, roles)').
profile(pplan,     'P-Plan (plans of processes; extends PROV-O)').
profile(odrl,      'W3C ODRL 2.2 (policies: permissions, duties, parties)').
profile(dpv,       'W3C DPVCG DPV 2.3 (data processing acts, entities, legal bases)').
profile(dpv_declared, 'DPV 2.3, declared-only reading (sensitivity: no open domains)').

profile_ns(schemaorg, 'https://schema.org/').
profile_ns(provo,     'http://www.w3.org/ns/prov#').
profile_ns(org,       'http://www.w3.org/ns/org#').
profile_ns(pplan,     'http://purl.org/net/p-plan#').
profile_ns(odrl,      'http://www.w3.org/ns/odrl/2/').
profile_ns(dpv,       'https://w3id.org/dpv/owl#').
profile_ns(dpv_declared, 'https://w3id.org/dpv/owl#').

%  Namespaces a profile inherits properties from (P-Plan extends PROV-O).
profile_extra_ns(pplan, 'http://www.w3.org/ns/prov#').

profile_rel(schemaorg, 'data/external/schemaorg/schemaorg-current-https.ttl').
profile_rel(provo,     'data/external/prov-o/prov-o.ttl').
profile_rel(org,       'data/external/w3c-org/org.ttl').
profile_rel(pplan,     'data/external/p-plan/p-plan.owl').
profile_rel(odrl,      'data/external/odrl/ODRL22.ttl').
profile_rel(dpv,       'data/external/dpv/dpv-owl.ttl').
profile_rel(dpv_declared, 'data/external/dpv/dpv-owl.ttl').

profile_attach(schemaorg, domainIncludes).
profile_attach(provo, domain).
profile_attach(org, domain).
profile_attach(pplan, domain).
profile_attach(odrl, domain).
%  Work 7 S2-6 (claim-spec 2026-11-15): DPV attaches by schema:domainIncludes, and a
%  declared property with no domainIncludes applies to any concept (DPV's convention).
profile_attach(dpv, open_domain_includes).
profile_attach(dpv_declared, domainIncludes).   % the sensitivity row: declared domains only

profile_level(schemaorg, step).
profile_level(provo, step).
profile_level(org, agent).
profile_level(pplan, step).
profile_level(odrl, step).      % rule level: the step is the act a Permission permits
profile_level(dpv, step).
profile_level(dpv_declared, step).

profile_file(P, F) :-
    profile_rel(P, Rel),
    sempl_root(Dir),
    atomic_list_concat([Dir, '/', Rel], F).

ensure_profile(P) :- profile_file(P, F), load_schema(F),
    forall(profile_parent(P, Q), ensure_profile(Q)).

profile_parent(pplan, provo).

iri(P, Local, I) :- profile_ns(P, NS), atom_concat(NS, Local, I).
local(I, L) :-
    (   sub_atom(I, B, 1, _, '#') -> B1 is B + 1, sub_atom(I, B1, _, 0, L)
    ;   atomic_list_concat(Parts, '/', I), last(Parts, L)
    ), !.

%  The class(es) a step is an instance of, under a step-level profile.
step_classes(P, V, Cs) :- mapping_override(P, step_class(V), Cs0), !, Cs0 \== [], Cs = Cs0.
step_classes(schemaorg, V, [I]) :- action_class(V, C, _), iri(schemaorg, C, I).
step_classes(provo, _, [I]) :- iri(provo, 'Activity', I).
step_classes(pplan, _, [I]) :- iri(pplan, 'Activity', I).
step_classes(odrl, _, [I]) :- iri(odrl, 'Permission', I).
step_classes(P, V, [I]) :- dpv_like(P), dpv_act(V, C), iri(P, C, I).

%  S2-6: verb -> DPV Processing class (a stated modelling choice). DPV has no approval
%  act: approve and authorize map to the generic Processing.
dpv_like(dpv). dpv_like(dpv_declared).
dpv_act(generate, 'Generate'). dpv_act(send, 'Transmit'). dpv_act(receive, 'Acquire').
dpv_act(compare, 'Match'). dpv_act(review, 'Assess'). dpv_act(activate, 'Use').
dpv_act(approve, 'Processing'). dpv_act(authorize, 'Processing').

%  The classes an agent's standing is expressed through, under ORG.
agent_classes_of(org, ['http://xmlns.com/foaf/0.1/Agent', I1, I2, I3]) :-
    iri(org, 'Post', I1), iri(org, 'Membership', I2), iri(org, 'Role', I3).

%! p_class_properties(+Profile, +ClassIRI, -Props) is det.
p_class_properties(P, C, Props) :-
    ensure_profile(P),
    findall(L, ( attached(P, PI, C), local(PI, L) ), Ls), sort(Ls, Props).

%  Property PI is available on class C: attached to C or a superclass, directly or
%  as a member of an owl:unionOf domain.
attached(P, PI, C) :-
    profile_attach(P, How),
    superclass_or_self(C, A),
    attach_triple(How, PI, A, _).

attach_triple(domainIncludes, PI, A, rdf(PI, 'https://schema.org/domainIncludes', A)) :-
    rdf(PI, 'https://schema.org/domainIncludes', A).
attach_triple(open_domain_includes, PI, A, T) :- attach_triple(domainIncludes, PI, A, T).
attach_triple(open_domain_includes, PI, A, open(PI)) :-
    rdf(A, rdf:type, owl:'Class'), atom(A), atom_concat('https://w3id.org/dpv/owl#', _, A),
    open_domain_property(PI).
attach_triple(domain, PI, A, rdf(PI, rdfs:domain, A)) :-
    rdf(PI, rdfs:domain, A), \+ rdf_is_bnode(A).
attach_triple(domain, PI, A, rdf(PI, rdfs:domain, U)) :-
    rdf(PI, rdfs:domain, U), rdf_is_bnode(U),
    rdf(U, owl:unionOf, L), rdf_list(L, Ms), memberchk(A, Ms).

%  S2-6: a DPV property declared (object or datatype) with no schema:domainIncludes.
open_domain_property(PI) :-
    member(T, [owl:'ObjectProperty', owl:'DatatypeProperty']), rdf_global_id(T, TI),
    rdf(PI, rdf:type, TI), atom(PI), atom_concat('https://w3id.org/dpv/owl#', _, PI),
    \+ has_declared_domain(PI).
%  The vocabulary's own declaration (closed world over what DPV declares).
has_declared_domain(PI) :- rdf(PI, 'https://schema.org/domainIncludes', _), !.

%  Which properties fill a role, per profile.
p_role_props(P, R, Ps) :- mapping_override(P, role(R), Ps0), !, Ps = Ps0.
%  S2-6: a role's properties and their rdfs:subPropertyOf descendants (DPV only).
p_role_props(P, R, Ps) :- dpv_like(P), dpv_role_base(R, Bs), !,
    findall(L, ( member(B, Bs), iri(P, B, BI),
                 ( L = B ; rdf_reachable(SI, rdfs:subPropertyOf, BI), SI \== BI, local(SI, L) ) ), Ls),
    sort(Ls, Ps).
p_role_props(schemaorg, R, Ps) :- role_properties(R, Ps).
p_role_props(provo, agent, [wasAssociatedWith]).
p_role_props(provo, object, [used]).
p_role_props(provo, result, [generated]).
p_role_props(provo, instrument, [used]).
p_role_props(provo, input, [used]).
p_role_props(provo, reference, [used]).
p_role_props(provo, recipient, []).
p_role_props(provo, sender, []).
p_role_props(pplan, R, Ps) :- p_role_props(provo, R, Ps).
%  ODRL (Work 7 S2-2, pre-registered): the step is the act a Permission permits.
p_role_props(odrl, agent, [assignee]).
p_role_props(odrl, object, [target]).
p_role_props(odrl, result, [output]).
p_role_props(odrl, instrument, []).
p_role_props(odrl, input, [target]).
p_role_props(odrl, reference, [target]).
p_role_props(odrl, recipient, []).
p_role_props(odrl, sender, []).
p_role_props(odrl, authorization, [assigner]).   % the issuer of the permission
p_role_props(org, membership, [memberOf, hasMembership]).
p_role_props(org, post, [holds]).
p_role_props(org, reporting_line, [reportsTo]).

%  S2-6: the base properties of each role under DPV (descendants added above).
dpv_role_base(agent, [hasActiveEntity, hasResponsibleEntity]).
dpv_role_base(object, [hasData]). dpv_role_base(result, [hasData]).
dpv_role_base(input, [hasData]). dpv_role_base(reference, [hasData]).
dpv_role_base(instrument, [isImplementedUsingTechnology]).
dpv_role_base(recipient, [hasRecipient]).
dpv_role_base(sender, [hasDataExporter]).
dpv_role_base(authorization, []).        % strict: the locked authority marker only

%  The generic stand-in that fills a party role in lenient mode (the role is lost).
lenient_props(schemaorg, [participant]).
lenient_props(provo, [qualifiedAssociation]).   % an Association with hadRole
lenient_props(org, [role]).                     % a free-text Role on a Membership
lenient_props(pplan, Ls) :- lenient_props(provo, Ls).
lenient_props(odrl, []).                        % no generic stand-in declared
lenient_props(P, [hasEntity]) :- dpv_like(P).   % S2-6: the generic entity (the role is lost)

%  S2-6: in lenient mode DPV's legal basis fills authorisation. It names the justification,
%  not the decision, as PROV-O's Delegation names the delegator.
lenient_authority_props(P, [hasLegalBasis]) :- dpv_like(P).

authority_marker(M) :- member(M, [authori, approv, endors, behalf, delegat, permi, mandat]).

p_party_role(R) :- memberchk(R, [recipient, sender]).

%! p_satisfied(+Profile, +Mode, +Role, +Props) is semidet.
p_satisfied(Pr, Mode, Role, Props) :-
    memberchk(Role, [authorization, decision_authority]), !,
    (   member(P, Props), authority_marker(M), sub_atom(P, _, _, _, M) -> true
    ;   p_role_props(Pr, Role, Ps), member(X, Ps), memberchk(X, Props) -> true
    ;   Mode == lenient, Role == authorization, qualified_authority(Pr)
    ;   Mode == lenient, Role == authorization, lenient_authority_props(Pr, Ls),
        member(X, Ls), memberchk(X, Props)
    ).

p_satisfied(P, _, Role, Props) :- p_role_props(P, Role, Ps), member(X, Ps), memberchk(X, Props), !.
%  A property named after the role itself fills it (Work 7 S2-3: this is how a proposed
%  cure is recognised; no published vocabulary has such a property on a step class
%  that was not already counted — the locked counts did not move).
p_satisfied(_, _, Role, Props) :- \+ memberchk(Role, [authorization, decision_authority]), memberchk(Role, Props), !.
p_satisfied(P, lenient, Role, Props) :-
    p_party_role(Role), lenient_props(P, Ls), member(X, Ls), memberchk(X, Props), !.

%! qualified_authority(+Profile) is semidet.
%  Work 7 S2-1 (pre-registered 2026-11-11): PROV-O can state that an agent acted under
%  another's authority FOR A GIVEN ACTIVITY, through a qualification class whose name
%  is about authority (prov:Delegation) and which links to the activity by
%  prov:hadActivity. Paper 5 §4.5's step-level profile did not read it. It names the
%  delegating agent, not the decision, so it counts only in lenient mode.
qualified_authority(P) :-
    memberchk(P, [provo, pplan]),
    HA = 'http://www.w3.org/ns/prov#hadActivity',
    attach_triple(domain, HA, Q, _),
    local(Q, L), downcase_atom(L, LL), authority_marker(M), sub_atom(LL, _, _, _, M), !.

%! p_requirements(+Profile, +Domain, -Reqs) is det.
p_requirements(P, D, Reqs) :-
    once(process_actions(D, Acts)),
    (   profile_level(P, step)
    ->  findall(req(Id, Cs, Role),
                ( member(Act, Acts), Act = action(Id, V, _, _, _, _, _), step_classes(P, V, Cs),
                  step_roles(Acts, Act, Rs), member(role(Role, _), Rs) ), R0)
    ;   agent_classes_of(P, Cs),
        findall(req(A, Cs, Role),
                ( setof(A0, I^V^T^O^X^R^member(action(I, V, A0, T, O, X, R), Acts), As),
                  member(A, As), member(Role, [membership, post]) ), R1),
        findall(req(Id, Cs, Role),
                ( member(action(Id, V, G, _, _, X, _), Acts), verb_pattern(V, decision_gate),
                  atom(X), X \== G, party(Acts, X),
                  member(Role, [reporting_line, decision_authority]) ), R2),
        append(R1, R2, R0)
    ),
    sort(R0, Reqs).

%! p_gaps(+Profile, +Mode, +Domain, -Gaps) is det.  [gap(Ref, Role)]
p_gaps(P, Mode, D, Gaps) :-
    p_requirements(P, D, Reqs),
    findall(gap(Ref, Role),
            ( member(req(Ref, Cs, Role), Reqs),
              findall(X, ( member(C, Cs), p_class_properties(P, C, Ps), member(X, Ps) ), Xs0), sort(Xs0, Xs),
              \+ p_satisfied(P, Mode, Role, Xs) ),
            G0),
    sort(G0, Gaps).

%! p_with_property_removed(+Profile, +PropLocal, :Goal) is semidet.
%  Seeded gap: remove EVERY attachment triple of the property, run Goal, restore.
:- meta_predicate p_with_property_removed(+, +, 0).
p_with_property_removed(P, Local, Goal) :-
    ensure_profile(P), prop_iri(P, Local, PI), profile_attach(P, How),
    (   How == open_domain_includes
    ->  % S2-6: an open-domain property attaches by being declared, so the removal takes
        % every triple the property is the subject of
        findall(rdf(PI, Pr0, O, G), rdf(PI, Pr0, O, G), Ts)
    ;   (   How == domainIncludes -> Pred = 'https://schema.org/domainIncludes' ; rdf_global_id(rdfs:domain, Pred) ),
        findall(rdf(PI, Pred, O, G), rdf(PI, Pred, O, G), Ts)
    ),
    setup_call_cleanup(forall(member(rdf(S, Pr, O, G), Ts), rdf_retractall(S, Pr, O, G)),
                       once(Goal),
                       forall(member(rdf(S, Pr, O, G), Ts), rdf_assert(S, Pr, O, G))).

%  A property's IRI: in the profile's namespace, else in a namespace it inherits.
prop_iri(P, Local, PI) :-
    (   iri(P, Local, PI0), rdf(PI0, _, _) -> PI = PI0
    ;   profile_extra_ns(P, NS), atom_concat(NS, Local, PI0), rdf(PI0, _, _) -> PI = PI0
    ;   iri(P, Local, PI)
    ).

%! p_rdf_route_has(+Profile, +ClassIRI, +PropLocal, -Bool) is det.
%  The second route: a direct query, not p_class_properties/3.
p_rdf_route_has(P, C, Local, Bool) :-
    ensure_profile(P), prop_iri(P, Local, PI), profile_attach(P, How),
    (   ( C = A ; rdf_reachable(C, rdfs:subClassOf, A) ),
        (   How == open_domain_includes
        ->  (   rdf(PI, 'https://schema.org/domainIncludes', A)
            ;   % S2-6, its own query: declared, and no domainIncludes at all
                rdf(PI, rdf:type, T), memberchk(T, ['http://www.w3.org/2002/07/owl#ObjectProperty',
                                                    'http://www.w3.org/2002/07/owl#DatatypeProperty']),
                aggregate_all(count, rdf(PI, 'https://schema.org/domainIncludes', _), 0)
            )
        ;   How == domainIncludes -> rdf(PI, 'https://schema.org/domainIncludes', A)
        ;   rdf(PI, rdfs:domain, A)
        ;   rdf(PI, rdfs:domain, U), rdf_is_bnode(U), rdf(U, owl:unionOf, L), rdf_list(L, Ms), memberchk(A, Ms)
        )
    ->  Bool = true
    ;   Bool = false
    ).


% ===========================================================================
% Work 7 S2-3 — a verified cure (pre-registered 2026-11-11)
% ===========================================================================
%
% The cure for a gap (Profile, Class, Role) is ONE new property, named after the role,
% attached to the class the way the profile attaches properties (schema:domainIncludes
% or rdfs:domain). It is asserted into a separate graph and removed afterwards, so the
% vocabulary is untouched by construction; profile_graph_digest/2 checks that.

cure_ns('urn:sempl:work7:cure#').
cure_graph(sempl_work7_cure).

%! cure_property(+Role, -Local, -IRI) is det.
cure_property(Role, Local, IRI) :-
    (   Role == authorization -> Local = authorizedBy
    ;   Role == decision_authority -> Local = decision_authority   % run 1 used decisionAuthority: the case-sensitive marker 'authori' missed it (16 of 18)
    ;   Local = Role
    ),
    cure_ns(NS), atom_concat(NS, Local, IRI).

%! p_with_cure(+Profile, +ClassIRI, +Role, :Goal, -Local) is semidet.
:- meta_predicate p_with_cure(+, +, +, 0, -).
p_with_cure(P, C, Role, Goal, Local) :-
    ensure_profile(P), cure_property(Role, Local, PI), cure_graph(G), profile_attach(P, How),
    (   memberchk(How, [domainIncludes, open_domain_includes]) -> Pred = 'https://schema.org/domainIncludes' ; rdf_global_id(rdfs:domain, Pred) ),
    setup_call_cleanup(rdf_assert(PI, Pred, C, G),
                       once(Goal),
                       rdf_retractall(_, _, _, G)).

%! profile_graph_digest(+Profile, -Digest) is det.  count-hash over the profile's graphs
profile_graph_digest(P, N-H) :-
    ensure_profile(P),
    findall(F, ( Q = P ; profile_parent(P, Q) ), Qs0), sort(Qs0, Qs),
    findall(F, ( member(Q, Qs), profile_file(Q, F) ), Fs),
    findall(t(S, Pr, O), ( member(F, Fs), rdf(S, Pr, O, F) ), Ts0), msort(Ts0, Ts),
    length(Ts, N), term_hash(Ts, H).


% ===========================================================================
% Work 7 S2-8 — a sandbox mapping override (pre-registered 2026-11-15)
% ===========================================================================

%! with_mapping_override(+Profile, +Facts, :Goal) is semidet.
%  Facts = [step_class(Verb)-ClassIRIs | role(Role)-PropLocals]. Each replaces the
%  hand-written mapping cell for Profile while Goal runs; all are retracted afterwards.
:- meta_predicate with_mapping_override(+, +, 0).
with_mapping_override(P, Facts, Goal) :-
    setup_call_cleanup(forall(member(K-V, Facts), assertz(mapping_override(P, K, V))),
                       once(Goal),
                       retractall(mapping_override(P, _, _))).

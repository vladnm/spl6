% process_model/gaps.pl — a section of the process_model module (included, not a module)
%
% Gap detection: missing roles and actions, action insertion, object existence
% and actor access.
% Loaded by `:- include` from src/kernel/process_model.pl; it shares that module's
% imports and declarations and cannot be loaded on its own.

% ============================================================================
% MISSING ROLE DETECTION
% ============================================================================

%! detect_missing_roles(+Actions:list, -MissingRoles:list) is det.
%  Detects actions with missing or empty required semantic roles.
%
%  Example query:
%    ?- detect_missing_roles([action(a1,send,alice,'',msg,bob,'')], Missing).
%    Missing = [missing_role(a1, tool)].
detect_missing_roles(Actions, MissingRoles) :-
    findall(missing_role(Id, Role),
        (member(action(Id, Pattern, Actor, Tool, Object, AuxObject, Result), Actions),
         requires_role(Pattern, Role),
         role_value(Role, Actor, Tool, Object, AuxObject, Result, Value),
         (Value = '' ; var(Value))),
        MissingRoles).

%! role_value(+Role:atom, +Actor:atom, +Tool:atom, +Object:atom, +AuxObject:atom, +Result:atom, -Value:atom) is det.
%  Extracts the value for a specific semantic role.
role_value(actor, Actor, _, _, _, _, Actor).
role_value(tool, _, Tool, _, _, _, Tool).
role_value(object, _, _, Object, _, _, Object).
role_value(aux_object, _, _, _, AuxObject, _, AuxObject).
role_value(result, _, _, _, _, Result, Result).

% ============================================================================
% MISSING ACTION DETECTION
% ============================================================================

%! detect_missing_actions(+Actions:list, -MissingActions:list) is det.
%  Identifies gaps in process where actions should exist based on causal chains.
%
%  Example query:
%    ?- detect_missing_actions([action(a1,create,...), action(a3,approve,...)], Missing).
detect_missing_actions(Actions, MissingActions) :-
    order_process(Actions, Ordered),
    find_gaps(Ordered, MissingActions).

%! find_gaps(+OrderedActions:list, -Gaps:list) is det.
%  Finds gaps in the action sequence where bridge actions are needed.
find_gaps([], []).
find_gaps([_], []).
find_gaps([A1, A2|Rest], [Gap|Gaps]) :-
    A1 = action(Id1, P1, _, _, _, _, R1),
    A2 = action(Id2, P2, _, _, O2, _, _),
    extract_object_from_result(R1, Obj1),
    \+ (causal_link(P1, P2, flow(result, object), _), Obj1 = O2),
    find_bridge_pattern(P1, P2, Bridge),
    Gap = missing_action(Id1, Id2, Bridge), !,
    find_gaps([A2|Rest], Gaps).
find_gaps([_|Rest], Gaps) :-
    find_gaps(Rest, Gaps).

%! find_bridge_pattern(+Pattern1:atom, +Pattern2:atom, -BridgePattern:atom) is det.
%  Finds a pattern that can bridge two disconnected patterns.
%
%  Example query:
%    ?- find_bridge_pattern(create, approve, Bridge).
%    Bridge = review.
find_bridge_pattern(P1, P2, Bridge) :-
    causal_link(P1, Bridge, _, _),
    causal_link(Bridge, P2, _, _), !.
find_bridge_pattern(_, _, review).

% ============================================================================
% ACTION INSERTION
% ============================================================================

%! insert_action(+NewAction:compound, +Process:list, -UpdatedProcess:list) is det.
%  Inserts new action into optimal position in process based on causal links.
%
%  Example query:
%    ?- insert_action(action(a2,review,...), [action(a1,create,...)], Updated).
insert_action(NewAction, Process, UpdatedProcess) :-
    NewAction = action(_, _Pattern, _, _, _, _, _),
    find_best_position(NewAction, Process, Position),
    insert_at_position(NewAction, Process, Position, UpdatedProcess).

%! find_best_position(+NewAction:compound, +Process:list, -Position:integer) is det.
%  Finds the best position to insert new action based on causal links.
find_best_position(action(_, Pattern, _, _, Object, _, _), Process, Position) :-
    findall(Score-Pos,
        (nth0(Pos, Process, action(_, PrevPattern, _, _, _, _, PrevResult)),
         extract_object_from_result(PrevResult, PrevObj),
         (causal_link(PrevPattern, Pattern, flow(result, object), Prob) ->
             (PrevObj = Object -> Score is Prob ; Score is Prob * 0.5)
         ;
             Score = 0.1
         )),
        Scores),
    (Scores = [] -> Position = 0 ; max_member(_Score-Position, Scores)).

%! insert_at_position(+Action:compound, +List:list, +Position:integer, -ResultList:list) is det.
%  Inserts action at the specified position in the list.
insert_at_position(Action, List, 0, [Action|List]) :- !.
insert_at_position(Action, [H|T], Pos, [H|Result]) :-
    Pos > 0,
    Pos1 is Pos - 1,
    insert_at_position(Action, T, Pos1, Result).

% ============================================================================
% OBJECT EXISTENCE AND ACTOR ACCESS ANALYSIS
% ============================================================================
% Two complementary gap analyses that operate on the ordered action sequence:
%
%  1. detect_object_existence_gaps/2
%     For every Object used in an action, can we trace it back to a prior
%     Result or creation in the same process?  If not, the object must have
%     arrived from outside (suggested bridge: transfer) or was never created
%     (suggested bridge: generate/create).  We record the lack of knowledge
%     so that a human-in-the-loop can supply the missing information.
%
%  2. detect_object_access_gaps/2
%     Even when an Object exists (was produced by some prior step), we must
%     check that the Actor who will use it actually holds it at that point.
%     If Actor A produced an object but Actor B needs to use it, there must
%     be an intervening send/transfer/learn step.  This is the "key_payment"
%     problem: Microsoft generates the price, but the user must learn it
%     before they can pay.
%
% ============================================================================

%! delivery_pattern(+Pattern:atom) is semidet.
%  True for verb patterns that transfer the Object from Actor to AuxObject.
%  Classification is data-driven via cnl_ontology: any Movement pattern with
%  source direction qualifies.  Surface synonyms resolve through synonym/2.
%  'install' is kept as an explicit clause because the ontology classifies it
%  as receptor-direction (software arriving at device) while process-model
%  semantics treat it as placing the object onto AuxObject (delivery semantics).
%  See edge-case note in docs/cnl_ontology.ttl.
delivery_pattern(P) :-
    verb_pattern(P, movement),
    movement_direction(P, source).
delivery_pattern(P) :-
    synonym(Canonical, P),
    verb_pattern(Canonical, movement),
    movement_direction(Canonical, source).
delivery_pattern(install).  % direction mismatch with ontology — kept explicit

%! intake_pattern(+Pattern:atom) is semidet.
%  True for verb patterns where the Actor acquires the Object they act on.
%  Classification is data-driven via cnl_ontology: any Movement pattern with
%  receptor direction qualifies (excluding pay).  Surface synonyms resolve
%  through synonym/2.
%  'learn' is Perception (not Movement) so kept as an explicit clause.
%  'buy' is not yet in the ontology registry.
%  'pay' is explicitly excluded: paying spends the Object (price); the Actor
%  gains what is encoded in the Result (key), not the Object itself.
intake_pattern(P) :-
    P \= pay,
    verb_pattern(P, movement),
    movement_direction(P, receptor).
intake_pattern(P) :-
    synonym(Canonical, P),
    Canonical \= pay,
    verb_pattern(Canonical, movement),
    movement_direction(Canonical, receptor).
intake_pattern(learn).      % Perception fundamental: knowledge enters actor
intake_pattern(buy).        % not yet in ontology; equivalent to acquire
% Note: pay is NOT here — paying spends the Object (price); the Actor gains
%       what is encoded in the Result (key), not the Object (key_payment).
% Note: install is a delivery_pattern — Object goes TO AuxObject (device).

%! delivery_intake_handoff_ok(+FromAction, +ToAction) is semidet.
%  Hand-off gate for same-object pattern edges between a delivery step and an
%  intake step.  When FromAction uses a delivery pattern and ToAction uses an
%  intake pattern on the SAME traceable object, the edge is valid only if the
%  delivery's recipient (the AuxObject actor) equals the intake step's Actor —
%  i.e. they form a genuine hand-off (sender → that recipient who receives).
%
%  This prevents the all-sends-to-all-receives bipartite blow-up that creates
%  backward edges for objects appearing in many steps (e.g. credit_info has two
%  send/receive pairs; without this gate every send links to every receive,
%  producing one backward edge per cross-pairing).  For every other pattern
%  pair the gate is transparent and always succeeds.
delivery_intake_handoff_ok(action(_, FromPat, _, _, FromObj, FromAux, _),
                           action(_, ToPat, ToActor, _, ToObj, _, _)) :-
    (   delivery_pattern(FromPat),
        intake_pattern(ToPat),
        same_traceable_object(FromObj, ToObj)
    ->  aux_object_actor(FromAux, Recipient),
        Recipient == ToActor
    ;   true
    ).

%! inv_put(+Actor:atom, +Object:atom, +Inv:list, -NewInv:list) is det.
%  Adds Object to Actor's inventory, creating the Actor entry if absent.
inv_put(_, '', Inv, Inv) :- !.
inv_put(_, 'unspecified', Inv, Inv) :- !.
inv_put(Actor, Object, [], [inv(Actor, [Object])]) :- !.
inv_put(Actor, Object, [inv(Actor, Objs)|Rest], [inv(Actor, NewObjs)|Rest]) :- !,
    ( member(Object, Objs) -> NewObjs = Objs ; NewObjs = [Object|Objs] ).
inv_put(Actor, Object, [H|T], [H|NewT]) :-
    inv_put(Actor, Object, T, NewT).

%! inv_check(+Actor:atom, +Object:atom, +Inv:list) is semidet.
%  True if Actor holds Object in inventory Inv.
inv_check(Actor, Object, Inv) :-
    member(inv(Actor, Objs), Inv),
    member(Object, Objs).

%! inv_who_has(+Object:atom, +Inv:list, -Actor:atom) is nondet.
%  Enumerates Actor(s) that hold Object in Inv.
inv_who_has(Object, Inv, Actor) :-
    member(inv(Actor, Objs), Inv),
    member(Object, Objs).

%! apply_action_to_inventory(+Action:compound, +Inv:list, -NewInv:list) is det.
%  Updates actor inventories based on the semantics of Action:
%    - Actor always gains the Result object they produced.
%    - delivery_pattern: AuxObject (recipient) gains the Object.
%    - intake_pattern:   Actor gains the Object they acted on.
apply_action_to_inventory(action(_, Pattern, Actor, _Tool, Object, AuxObject, Result),
                          In, Out) :-
    extract_object_from_result(Result, ResObj),
    ( ResObj \= '' -> inv_put(Actor, ResObj, In, Inv1) ; Inv1 = In ),
    % Creation: Actor holds the Object they produced (e.g. generate→key_payment)
    ( lifecycle_stage(Pattern, creation),
      Object \= '', Object \= 'unspecified' ->
        inv_put(Actor, Object, Inv1, Inv2)
    ;   Inv2 = Inv1
    ),
    % Delivery: AuxObject (recipient) gains Object from Actor
    ( delivery_pattern(Pattern),
      AuxObject \= '', AuxObject \= 'unspecified',
      Object    \= '', Object    \= 'unspecified' ->
        inv_put(AuxObject, Object, Inv2, Inv3)
    ;   Inv3 = Inv2
    ),
    % Intake / acquisition: Actor gains the Object they acted on
    ( intake_pattern(Pattern),
      Object \= '', Object \= 'unspecified' ->
        inv_put(Actor, Object, Inv3, Out)
    ;   Out = Inv3
    ).

%! build_actor_inventory(+Actions:list, -FinalInventory:list) is det.
%  Simulates all actions in the ordered sequence and returns the final
%  actor inventories as a list of inv(Actor, [Objects]).
%
%  Example query:
%    ?- build_actor_inventory([action(w9,generate,microsoft,microsoft,
%                                     key_payment,microsoft,'payment:defined'),
%                              action(w7,learn,user,user,key_payment,
%                                     microsoft,'payment:learned')],
%                             Inv).
%    Inv = [inv(microsoft,[payment_defined,key_payment]),
%           inv(user,[payment_learned,key_payment])].
build_actor_inventory(Actions, FinalInventory) :-
    foldl(apply_action_to_inventory, Actions, [], FinalInventory).

%! is_trivial_object(+Object:atom, +Actor:atom) is semidet.
%  Suppresses gap checks for blank, self-referential, or placeholder values.
is_trivial_object(Object, _)    :- ( Object = '' ; Object = 'unspecified' ), !.
is_trivial_object(Object, Actor):- Object == Actor, !.

%! is_traceable(+Object:atom, +Actor:atom, +Known:list) is semidet.
%  Object is traceable if it appeared in Known (produced by a prior action),
%  equals the Actor (self-reference), or is empty.
%  Also accepts token-subset matches (min 4 chars) so that e.g. "version"
%  is traceable from a known "all_versions", and "one_version" from "version".
is_traceable(Object, Actor, _) :- is_trivial_object(Object, Actor), !.
is_traceable(Object, _, Known) :-
    member(known(KO, _), Known),
    ( KO == Object
    ;   extract_base_object_name(KO,     BaseK),
        extract_base_object_name(Object, BaseO),
        ( BaseK == BaseO
        ; atom_length(BaseO, LO), LO >= 4, sub_atom(BaseK, _, _, _, BaseO)
        ; atom_length(BaseK, LK), LK >= 4, sub_atom(BaseO, _, _, _, BaseK)
        )
    ), !.

%! detect_object_existence_gaps(+Actions:list, -Gaps:list) is det.
%  For every action in the given sequence, checks whether the Object
%  can be traced to a prior action's Result.  Objects that appear from
%  nowhere are recorded as existence_gap/4 so a human reviewer can
%  supply or infer the missing provenance step.
%  Actions are scanned in the provided order; no causal inference is run.
%
%  Entries:  existence_gap(ActionId, Object, SuggestedBridge, Note)
%    Note = no_prior_creation_action       — no creative action is known
%    Note = object_origin_outside_process  — likely transferred from outside
detect_object_existence_gaps(Actions, Gaps) :-
    check_existence_seq(Actions, [], Gaps).

check_existence_seq([], _, []).
check_existence_seq([action(Id, Pat, Actor, _T, Object, _Aux, Result)|Rest],
                    Known, AllGaps) :-
    ( Actor = external_agent ->
        ObjGaps = []  % external_agent is outside the process boundary — no provenance needed
    ; is_traceable(Object, Actor, Known) ->
        ObjGaps = []
    ;
        infer_creation_pattern(Object, Pat, Suggested),
        ( lifecycle_stage(Suggested, creation) ->
            Note = no_prior_creation_action
        ;
            Note = object_origin_outside_process
        ),
        ObjGaps = [existence_gap(Id, Object, Suggested, Note)]
    ),
    extract_object_from_result(Result, ResObj),
    ( ResObj \= '' ->
        Known1 = [known(ResObj, Actor), known(Object, Actor)|Known]
    ;
        Known1 = [known(Object, Actor)|Known]
    ),
    check_existence_seq(Rest, Known1, RestGaps),
    append(ObjGaps, RestGaps, AllGaps).

%! detect_object_access_gaps(+Actions:list, -Gaps:list) is det.
%  Simulates actor inventories step by step through the provided sequence.
%  For each action, if the Actor does not hold the Object they need but
%  some other Actor does, an access_gap/5 is flagged.
%  Pass actions in the intended execution order (e.g., windows_ordered_ids).
%
%  Entries:  access_gap(ActionId, Actor, Object, held_by(Holder), Bridge)
detect_object_access_gaps(Actions, Gaps) :-
    check_access_seq(Actions, [], Gaps).

check_access_seq([], _, []).
check_access_seq([Action|Rest], Inventory, AllGaps) :-
    Action = action(Id, Pat, Actor, Tool, Object, Aux, Result),
    ( is_trivial_object(Object, Actor) ->
        AccessGaps = []
    ;
        % Intake-pattern actions (receive, learn, get, buy …) acquire the object
        % — the Actor is GETTING it, so pre-existence is not required.
        intake_pattern(Pat) ->
        AccessGaps = []
    ;
        ( inv_check(Actor, Object, Inventory) ->
            AccessGaps = []   % Actor already holds Object — no gap
        ;
            ( inv_who_has(Object, Inventory, Holder), Holder \= Actor ->
                % Object exists but the wrong Actor holds it
                infer_delivery_bridge(Object, Holder, Actor, Bridge),
                AccessGaps = [access_gap(Id, Actor, Object, held_by(Holder), Bridge)]
            ;
                AccessGaps = []  % nobody holds it yet; existence_gap covers this
            )
        )
    ),
    apply_action_to_inventory(action(Id, Pat, Actor, Tool, Object, Aux, Result),
                              Inventory, NewInventory),
    check_access_seq(Rest, NewInventory, RestGaps),
    append(AccessGaps, RestGaps, AllGaps).

%! infer_delivery_bridge(+Object:atom, +From:atom, +To:atom, -Bridge:atom) is det.
%  Selects the most fitting bridge pattern to transfer Object from one
%  Actor to another.  Information/price/knowledge objects use 'learn';
%  material and digital objects use 'send'.
infer_delivery_bridge(Object, _From, _To, learn) :-
    atom_string(Object, ObjStr),
    ( sub_string(ObjStr, _, _, _, "payment")
    ; sub_string(ObjStr, _, _, _, "price")
    ; sub_string(ObjStr, _, _, _, "info")
    ; sub_string(ObjStr, _, _, _, "knowledge")
    ; sub_string(ObjStr, _, _, _, "learn")
    ), !.
infer_delivery_bridge(_, _, _, send).

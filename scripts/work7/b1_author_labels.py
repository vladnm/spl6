"""Work 7 B1 — classifier 1: the session author's labels, by the pre-registered rule.

    python3 scripts/work7/b1_author_labels.py

Writes records/work7/b1/labels_author.tsv. FROZEN before classifier 2 runs (the
commit that adds this file precedes any language-model call).

Label grammar (one per term):
    covered:<family>/<concept>    an L3 concept says the same thing
    partial:<family>/<concept>    L3 has it only coarsely
    candidate:<missing_concept>   about controlled processes; L3 cannot say it
    out                           not about controlled processes

Missing-concept names (fixed before labelling; the convergence key):
    delegation               an agent acts for, or is given a task or right by, another
    execution_status         a step OCCURRENCE's status (potential, active) or its link to
                             the declared step it executes, as distinct from the step
    invalidation             an object or decision stops being valid without being
                             destroyed (revoked, withdrawn)
    obligation               a duty on an actor, attached to a permission or policy, with a
                             consequence or remedy if unmet
    prohibition              a declared inability to perform an action
    amount                   a quantity, price or currency carried by an action or object
    organisational_structure units, posts, sub-organisations, reporting, headship,
                             membership (with its period)
    temporary_custody        custody held under an agreement to return
    rule_conflict            a strategy for resolving conflicting rules
    verb_relation            a declared relation between kinds of action (implies,
                             included in)
    sub_process              a step decomposed as a plan of its own

Conventions applied throughout:
    - PROV's qualification pattern (qualified*, *Influence, hadActivity, ...) is a modelling
      device: out;
    - documentation annotations: out;
    - timestamps: partial (time_ontology), since L3 has durations and object times but not
      occurrence timestamps;
    - a schema.org Action subclass is covered by a verb with the same meaning, partial
      when only its fundamental exists, candidate only when no verb of any fundamental
      could carry the distinction.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
B1 = ROOT / "records/work7/b1"

C, P, K, O = "covered", "partial", "candidate", None


def lab(kind, what=""):
    return "out" if kind is None else f"{kind}:{what}"


S = {  # schema.org
    # classes
    "AcceptAction": (C, "disposition_state/approved"), "AchieveAction": (O,),
    "Action": (C, "process_model/step"), "ActivateAction": (C, "verb/activate"),
    "AddAction": (P, "verb/modify"), "AgreeAction": (O,), "AllocateAction": (P, "verb/select"),
    "AppendAction": (P, "verb/modify"), "ApplyAction": (P, "verb/request"),
    "ArriveAction": (P, "verb/move"), "AskAction": (P, "verb/request"),
    "AssessAction": (C, "verb/review"), "AssignAction": (K, "delegation"),
    "AuthenticateAction": (C, "verb/authenticate"), "AuthorizeAction": (C, "verb/authorize"),
    "BefriendAction": (O,), "BookmarkAction": (O,), "BorrowAction": (K, "temporary_custody"),
    "BuyAction": (P, "verb/pay"), "CancelAction": (P, "decision_gate_mode/cancel"),
    "CheckAction": (C, "verb/inspect"), "CheckInAction": (O,), "CheckOutAction": (O,),
    "ChooseAction": (C, "verb/select"), "CommentAction": (O,), "CommunicateAction": (P, "verb/send"),
    "ConfirmAction": (C, "verb/confirm"), "ConsumeAction": (O,),
    "ControlAction": (C, "fundamental/process_control"), "CookAction": (O,),
    "CreateAction": (C, "verb/generate"), "DeactivateAction": (P, "fundamental/process_control"),
    "DeleteAction": (C, "verb/discard"), "DepartAction": (P, "verb/move"), "DisagreeAction": (O,),
    "DiscoverAction": (C, "verb/detect"), "DislikeAction": (O,), "DonateAction": (P, "verb/transfer"),
    "DownloadAction": (P, "verb/import"), "DrawAction": (O,), "DrinkAction": (O,), "EatAction": (O,),
    "EndorseAction": (C, "verb/approve"), "ExerciseAction": (O,), "FilmAction": (O,),
    "FindAction": (P, "verb/detect"), "FollowAction": (O,), "GiveAction": (C, "verb/transfer"),
    "IgnoreAction": (O,), "InformAction": (C, "verb/notify"), "InsertAction": (P, "verb/modify"),
    "InstallAction": (C, "verb/install"), "InteractAction": (O,), "InviteAction": (O,),
    "JoinAction": (O,), "LeaveAction": (O,), "LendAction": (K, "temporary_custody"),
    "LikeAction": (O,), "ListenAction": (O,), "LoginAction": (C, "verb/authenticate"),
    "LoseAction": (O,), "MarryAction": (O,), "MoneyTransfer": (C, "verb/pay"),
    "MoveAction": (C, "verb/move"), "OrderAction": (C, "verb/order"),
    "OrganizeAction": (P, "fundamental/process_control"), "PaintAction": (O,), "PayAction": (C, "verb/pay"),
    "PerformAction": (O,), "PhotographAction": (O,), "PlanAction": (P, "verb/generate"),
    "PlayAction": (O,), "PlayGameAction": (O,), "PreOrderAction": (P, "verb/order"), "PrependAction": (P, "verb/modify"),
    "QuoteAction": (P, "verb/propose"), "ReactAction": (O,), "ReadAction": (O,),
    "ReceiveAction": (C, "verb/receive"), "RegisterAction": (O,),
    "RejectAction": (C, "disposition_state/rejected"), "RentAction": (K, "temporary_custody"),
    "ReplaceAction": (P, "verb/modify"), "ReplyAction": (P, "verb/send"),
    "ReserveAction": (P, "verb/order"), "ResetPasswordAction": (O,),
    "ResumeAction": (P, "verb/activate"), "ReturnAction": (P, "outcome_state/returned"),
    "ReviewAction": (C, "verb/review"), "RsvpAction": (O,),
    "ScheduleAction": (P, "temporal_constraint_type/precedes"), "SearchAction": (P, "verb/detect"),
    "SeekToAction": (O,), "SellAction": (P, "verb/transfer"), "SendAction": (C, "verb/send"),
    "ShareAction": (P, "verb/send"), "SolveMathAction": (O,), "SubscribeAction": (O,),
    "SuspendAction": (P, "decision_gate_mode/postpone"), "TakeAction": (P, "verb/receive"),
    "TieAction": (O,), "TipAction": (P, "verb/pay"), "TrackAction": (C, "verb/monitor"),
    "TradeAction": (P, "verb/pay"), "TransferAction": (C, "verb/transfer"), "TravelAction": (O,),
    "UnRegisterAction": (O,), "UpdateAction": (C, "verb/modify"), "UseAction": (P, "verb/run"),
    "ViewAction": (O,), "VoteAction": (O,), "WantAction": (O,), "WatchAction": (O,),
    "WearAction": (O,), "WinAction": (O,), "WriteAction": (O,),
    # statuses
    "ActiveActionStatus": (K, "execution_status"), "PotentialActionStatus": (K, "execution_status"),
    "CompletedActionStatus": (P, "role/result"), "FailedActionStatus": (P, "outcome_state/failed"),
    # properties
    "about": (O,), "actionAccessibilityRequirement": (P, "condition_kind/validity"),
    "actionOption": (P, "role/object"), "actionProcess": (O,), "actionStatus": (K, "execution_status"),
    "additionalNumberOfGuests": (O,), "agent": (C, "role/agent"), "amount": (K, "amount"),
    "audience": (O,), "beneficiaryBank": (O,), "borrower": (K, "temporary_custody"),
    "buyer": (P, "role/recipient"), "candidate": (O,), "collection": (P, "role/object"),
    "comment": (O,), "course": (O,), "deliveryMethod": (P, "role/instrument"), "diet": (O,),
    "distance": (O,), "eduQuestionType": (O,), "endTime": (P, "time/occurrence"),
    "endorsee": (C, "role/recipient"), "entertainmentBusiness": (O,), "error": (C, "condition/failed_condition"),
    "event": (O,), "exerciseCourse": (O,), "exercisePlan": (O,), "exerciseRelatedDiet": (O,),
    "exerciseType": (O,), "expectsAcceptanceOf": (P, "condition_kind/agreement"), "followee": (O,),
    "foodEstablishment": (O,), "foodEvent": (O,), "fromLocation": (C, "location_type/location"),
    "gameAvailabilityType": (O,), "inLanguage": (O,), "instrument": (C, "role/instrument"),
    "landlord": (O,), "language": (O,), "lender": (K, "temporary_custody"),
    "location": (C, "location_type/location"), "loser": (O,), "object": (C, "role/object"),
    "opponent": (O,), "option": (P, "role/object"), "participant": (P, "role/agent"),
    "price": (K, "amount"), "priceCurrency": (K, "amount"), "priceSpecification": (K, "amount"),
    "provider": (P, "role/agent"), "query": (O,), "question": (O,), "realEstateAgent": (O,),
    "recipe": (O,), "recipient": (C, "role/recipient"), "replacee": (P, "verb/modify"),
    "replacer": (P, "verb/modify"), "result": (C, "role/result"), "resultComment": (O,),
    "resultReview": (P, "role/result"), "rsvpResponse": (O,), "scheduledTime": (P, "time/occurrence"),
    "seller": (P, "role/sender"), "sender": (C, "role/sender"), "sportsActivityLocation": (O,),
    "sportsEvent": (O,), "sportsTeam": (O,), "startOffset": (O,), "startTime": (P, "time/occurrence"),
    "target": (O,), "targetCollection": (P, "role/object"), "toLocation": (C, "location_type/location"),
    "vendor": (P, "role/sender"), "warrantyPromise": (O,), "winner": (O,),
}

PROV_ANNOT = ["category", "component", "constraints", "definition", "dm", "editorialNote",
              "editorsDefinition", "inverse", "n", "order", "qualifiedForm", "unqualifiedForm",
              "sharesDefinitionWith", "todo", "aq"]
PROV = {
    "Activity": (C, "process_model/step"), "ActivityInfluence": (O,), "Agent": (C, "role/agent"),
    "AgentInfluence": (O,), "Association": (O,), "Attribution": (O,), "Bundle": (O,),
    "Collection": (C, "part_whole/hasPart"), "Communication": (O,), "Delegation": (O,),
    "Derivation": (O,), "EmptyCollection": (O,), "End": (O,), "Entity": (C, "role/object"),
    "EntityInfluence": (O,), "Generation": (O,), "Influence": (O,),
    "InstantaneousEvent": (P, "time/occurrence"), "Invalidation": (O,),
    "Location": (C, "location_type/location"), "Organization": (C, "agent_class/organization"),
    "Person": (C, "agent_class/individual_person"), "Plan": (C, "process_model/declared_process"),
    "PrimarySource": (O,), "Quotation": (O,), "Revision": (O,), "Role": (P, "role/agent"),
    "SoftwareAgent": (C, "agent_class/system_component"), "Start": (O,), "Usage": (O,),
    "actedOnBehalfOf": (K, "delegation"), "activity": (O,), "agent": (O,), "alternateOf": (O,),
    "atLocation": (C, "location_type/location"), "atTime": (P, "time/occurrence"),
    "endedAtTime": (P, "time/occurrence"), "entity": (O,), "generated": (C, "role/result"),
    "generatedAtTime": (P, "time/occurrence"), "hadActivity": (O,), "hadGeneration": (O,),
    "hadMember": (C, "part_whole/hasPart"), "hadPlan": (K, "execution_status"),
    "hadPrimarySource": (P, "custody_family/provenance"), "hadRole": (P, "role/agent"),
    "hadUsage": (O,), "influenced": (O,), "influencer": (O,), "invalidated": (K, "invalidation"),
    "invalidatedAtTime": (K, "invalidation"), "specializationOf": (O,),
    "startedAtTime": (P, "time/occurrence"), "used": (C, "role/object"), "value": (O,),
    "wasAssociatedWith": (C, "role/agent"), "wasAttributedTo": (C, "role/agent"),
    "wasDerivedFrom": (C, "role/input"), "wasEndedBy": (P, "temporal_constraint_type/precedes"),
    "wasGeneratedBy": (C, "role/result"), "wasInfluencedBy": (O,),
    "wasInformedBy": (P, "temporal_constraint_type/precedes"), "wasInvalidatedBy": (K, "invalidation"),
    "wasQuotedFrom": (P, "custody_family/copy_versus_transfer"),
    "wasRevisionOf": (P, "lifecycle_stage/transformation"),
    "wasStartedBy": (P, "temporal_constraint_type/precedes"),
}
PROV.update({a: (O,) for a in PROV_ANNOT})
PROV.update({q: (O,) for q in ["qualifiedAssociation", "qualifiedAttribution", "qualifiedCommunication",
    "qualifiedDelegation", "qualifiedDerivation", "qualifiedEnd", "qualifiedGeneration",
    "qualifiedInfluence", "qualifiedInvalidation", "qualifiedPrimarySource", "qualifiedQuotation",
    "qualifiedRevision", "qualifiedStart", "qualifiedUsage"]})

OS = "organisational_structure"
ORG = {
    "ChangeEvent": (O,), "FormalOrganization": (C, "agent_class/organization"), "Membership": (K, OS),
    "Organization": (C, "agent_class/organization"), "OrganizationalCollaboration": (O,),
    "OrganizationalUnit": (K, OS), "Post": (K, OS), "Role": (P, "role/agent"),
    "Site": (C, "location_type/location"), "basedAt": (C, "location_type/location"), "changedBy": (O,),
    "classification": (O,), "hasMember": (K, OS), "hasMembership": (K, OS), "hasPost": (K, OS),
    "hasPrimarySite": (P, "location_type/location"), "hasRegisteredSite": (P, "location_type/location"),
    "hasSite": (P, "location_type/location"), "hasSubOrganization": (K, OS), "hasUnit": (K, OS),
    "headOf": (K, OS), "heldBy": (K, OS), "holds": (K, OS), "identifier": (O,), "linkedTo": (O,),
    "location": (P, "location_type/location"), "member": (K, OS), "memberDuring": (K, OS),
    "memberOf": (K, OS), "organization": (K, OS), "originalOrganization": (O,), "postIn": (K, OS),
    "purpose": (O,), "remuneration": (O,), "reportsTo": (K, OS), "resultedFrom": (O,),
    "resultingOrganization": (O,), "role": (P, "role/agent"), "roleProperty": (O,),
    "siteAddress": (P, "location_type/location"), "siteOf": (P, "location_type/location"),
    "subOrganizationOf": (K, OS), "transitiveSubOrganizationOf": (K, OS), "unitOf": (K, OS),
}

ODRL = {
    "Action": (C, "process_model/step"), "Agreement": (P, "condition_kind/agreement"), "Assertion": (O,),
    "Asset": (C, "role/object"), "AssetCollection": (C, "part_whole/hasPart"), "AssetScope": (O,),
    "ConflictTerm": (K, "rule_conflict"), "Constraint": (P, "condition/condition"), "Duty": (K, "obligation"),
    "LeftOperand": (O,), "LogicalConstraint": (P, "condition/condition"), "Offer": (C, "verb/offer"),
    "Operator": (O,), "Party": (C, "role/agent"), "PartyCollection": (P, "agent_class/organization"),
    "PartyScope": (O,), "Permission": (P, "condition/actor_authorized"), "Policy": (P, "condition/actor_authorized"),
    "Privacy": (O,), "Prohibition": (K, "prohibition"), "Request": (C, "verb/request"),
    "RightOperand": (O,), "Rule": (P, "condition/condition"), "Set": (O,), "Ticket": (O,),
    "UndefinedTerm": (O,),
    "action": (C, "verb/verb"), "and": (O,), "andSequence": (O,), "assignee": (K, "delegation"),
    "assigneeOf": (K, "delegation"), "assigner": (K, "delegation"), "assignerOf": (K, "delegation"),
    "attributedParty": (P, "role/agent"), "attributingParty": (P, "role/agent"),
    "compensatedParty": (P, "role/recipient"), "compensatingParty": (P, "role/sender"),
    "conflict": (K, "rule_conflict"), "consentedParty": (P, "condition_kind/agreement"),
    "consentingParty": (P, "condition_kind/agreement"), "consequence": (K, "obligation"),
    "constraint": (P, "condition/condition"), "contractedParty": (P, "condition_kind/agreement"),
    "contractingParty": (P, "condition_kind/agreement"), "dataType": (O,), "duty": (K, "obligation"),
    "failure": (K, "obligation"), "function": (P, "role/agent"), "hasPolicy": (O,),
    "implies": (K, "verb_relation"), "includedIn": (K, "verb_relation"),
    "informedParty": (P, "role/recipient"), "informingParty": (P, "role/sender"),
    "inheritAllowed": (O,), "inheritFrom": (O,), "inheritRelation": (O,), "leftOperand": (O,),
    "obligation": (K, "obligation"), "operand": (O,), "operator": (O,), "or": (O,),
    "output": (C, "role/result"), "partOf": (P, "part_whole/hasPart"), "payeeParty": (P, "role/recipient"),
    "permission": (P, "condition/actor_authorized"), "profile": (O,), "prohibition": (K, "prohibition"),
    "proximity": (O,), "refinement": (P, "condition/condition"), "relation": (O,),
    "remedy": (K, "obligation"), "rightOperand": (O,), "rightOperandReference": (O,), "scope": (O,),
    "source": (O,), "status": (O,), "target": (C, "role/object"), "timedCount": (O,),
    "trackedParty": (P, "verb/monitor"), "trackingParty": (P, "verb/monitor"), "uid": (O,),
    "undefined": (O,), "unit": (O,), "xone": (O,),
}

PPLAN = {
    "Activity": (K, "execution_status"), "Bundle": (O,), "Entity": (P, "role/object"),
    "MultiStep": (K, "sub_process"), "Plan": (C, "process_model/declared_process"),
    "Step": (C, "process_model/step"), "Variable": (C, "role/object"),
    "correspondsToStep": (K, "execution_status"), "correspondsToVariable": (K, "execution_status"),
    "hasInputVar": (C, "role/input"), "hasOutputVar": (C, "role/result"),
    "isDecomposedAsPlan": (K, "sub_process"), "isInputVarOf": (C, "role/input"),
    "isOutputVarOf": (C, "role/result"), "isPrecededBy": (C, "temporal_constraint_type/precedes"),
    "isStepOfPlan": (C, "process_model/declared_process"), "isSubPlanOfPlan": (K, "sub_process"),
    "isVariableOfPlan": (C, "process_model/declared_process"),
}

TABLES = {"schemaorg": S, "provo": PROV, "org": ORG, "odrl": ODRL, "pplan": PPLAN}


def main():
    inv = [l.rstrip("\n").split("\t") for l in open(B1 / "inventory.tsv")][1:]
    missing, rows = [], []
    for r in inv:
        v, t = r[0], r[1]
        entry = TABLES[v].get(t)
        if entry is None:
            missing.append((v, t))
            continue
        rows.append((v, t, lab(*entry)))
    extra = [(v, t) for v, tab in TABLES.items() for t in tab
             if (v, t) not in {(r[0], r[1]) for r in inv}]
    if missing or extra:
        raise SystemExit(f"label table out of step with inventory: missing {missing}, extra {extra}")
    with open(B1 / "labels_author.tsv", "w") as f:
        f.write("vocab\tterm\tlabel\n")
        for r in sorted(rows):
            f.write("\t".join(r) + "\n")
    from collections import Counter
    print(Counter(l.split(":")[0] for _, _, l in rows))
    print(Counter(l for _, _, l in rows if l.startswith("candidate")))


if __name__ == "__main__":
    main()

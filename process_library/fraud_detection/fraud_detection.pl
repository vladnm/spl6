:- module(process_library_fraud_detection, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    process_step/7,
    normalized_step/7,
    normalized_actions/1,
    known_gap/2,
    research_track/2,
    next_modeling_step/2,
    run_fraud_detection_research_analysis/0,
    run_fraud_detection_research_session/0
]).
:- use_module('../../src/sempl_paths').

:- use_module(sempl(process_model)).
:- use_module(sempl(process_visualizer)).
:- use_module(sempl(session_logger)).

process_metadata(domain, fraud_detection).
process_metadata(title, 'Transaction fraud detection research model').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model a pure financial transaction fraud-detection workflow with payment credentials, risk scoring, manual review, issuer authorization, ledger recording, and notification handoffs.').

process_entity(customer, individual_person).
process_entity(merchant, organization).
process_entity(payment_gateway, system_component).
process_entity(fraud_engine, system_component).
process_entity(case_analyst, individual_person).
process_entity(issuer_bank, organization).
process_entity(ledger_system, system_component).
process_entity(customer_device, system_component).
process_entity(transaction_request, artifact).
process_entity(payment_credentials, artifact).
process_entity(device_fingerprint, artifact).
process_entity(authorization_request, artifact).
process_entity(risk_threshold, artifact).
process_entity(risk_score, artifact).
process_entity(fraud_alert, artifact).
process_entity(payment_authorization, artifact).
process_entity(settlement_record, artifact).
process_entity(transaction_notice, artifact).

process_entity_context(transaction_request, informational).
process_entity_context(payment_credentials, informational).
process_entity_context(device_fingerprint, informational).
process_entity_context(authorization_request, informational).
process_entity_context(risk_threshold, informational).
process_entity_context(risk_score, informational).
process_entity_context(fraud_alert, informational).
process_entity_context(payment_authorization, informational).
process_entity_context(settlement_record, informational).
process_entity_context(transaction_notice, informational).

% Rich research view: the workflow stays financial end-to-end and focuses on
% risk screening, case review, authorization, and settlement traceability.
process_step(fr1,  generate,     customer,        customer_device, transaction_request,   merchant,         'transaction_request:generated').
process_step(fr2,  send,         customer,        customer_device, transaction_request,   merchant,         'transaction_request:sent').
process_step(fr3,  receive,      merchant,        merchant,        transaction_request,   customer,         'transaction_request:received').
process_step(fr4,  generate,     customer,        customer_device, payment_credentials,   customer,         'payment_credentials:generated').
process_step(fr5,  send,         customer,        customer_device, payment_credentials,   payment_gateway,  'payment_credentials:sent').
process_step(fr6,  receive,      payment_gateway, payment_gateway, payment_credentials,   customer,         'payment_credentials:received').
process_step(fr7,  generate,     customer,        customer_device, device_fingerprint,    customer_device,  'device_fingerprint:generated').
process_step(fr8,  send,         customer,        customer_device, device_fingerprint,    fraud_engine,     'device_fingerprint:sent').
process_step(fr9,  receive,      fraud_engine,    fraud_engine,    device_fingerprint,    customer,         'device_fingerprint:received').
process_step(fr10, generate,     merchant,        merchant,        authorization_request, transaction_request,'authorization_request:generated').
process_step(fr11, send,         merchant,        merchant,        authorization_request, payment_gateway,  'authorization_request:sent').
process_step(fr12, receive,      payment_gateway, payment_gateway, authorization_request, merchant,         'authorization_request:received').
process_step(fr13, authenticate, payment_gateway, payment_gateway, payment_credentials,   customer,         'payment_credentials:authenticated').
process_step(fr14, send,         payment_gateway, payment_gateway, authorization_request, fraud_engine,     'authorization_request:sent_for_risk_review').
process_step(fr15, receive,      fraud_engine,    fraud_engine,    authorization_request, payment_gateway,  'authorization_request:received_for_risk_review').
process_step(fr16, generate,     fraud_engine,    fraud_engine,    risk_threshold,        fraud_engine,     'risk_threshold:generated').
process_step(fr17, monitor,      fraud_engine,    fraud_engine,    authorization_request, payment_gateway,  'authorization_request:monitored').
process_step(fr18, compare,      fraud_engine,    fraud_engine,    authorization_request, risk_threshold,   'authorization_request:compared').
process_step(fr19, generate,     fraud_engine,    fraud_engine,    risk_score,            authorization_request,'risk_score:generated').
process_step(fr20, send,         fraud_engine,    fraud_engine,    authorization_request, case_analyst,     'authorization_request:sent_for_review').
process_step(fr21, receive,      case_analyst,    case_analyst,    authorization_request, fraud_engine,     'authorization_request:received_for_review').
process_step(fr22, generate,     fraud_engine,    fraud_engine,    fraud_alert,           risk_score,       'fraud_alert:generated').
process_step(fr23, send,         fraud_engine,    fraud_engine,    fraud_alert,           case_analyst,     'fraud_alert:sent').
process_step(fr24, receive,      case_analyst,    case_analyst,    fraud_alert,           fraud_engine,     'fraud_alert:received').
process_step(fr25, review,       case_analyst,    case_analyst,    fraud_alert,           authorization_request,'fraud_alert:reviewed').
process_step(fr26, approve,      case_analyst,    case_analyst,    authorization_request, payment_gateway,  'authorization_request:approved').
process_step(fr27, send,         case_analyst,    case_analyst,    authorization_request, issuer_bank,      'authorization_request:sent_to_issuer').
process_step(fr28, receive,      issuer_bank,     issuer_bank,     authorization_request, case_analyst,     'authorization_request:received_by_issuer').
process_step(fr29, generate,     issuer_bank,     issuer_bank,     payment_authorization, authorization_request, 'payment_authorization:generated').
process_step(fr30, authorize,    issuer_bank,     issuer_bank,     payment_authorization, payment_gateway,  'payment_authorization:authorized').
process_step(fr31, send,         issuer_bank,     issuer_bank,     payment_authorization, payment_gateway,  'payment_authorization:sent').
process_step(fr32, receive,      payment_gateway, payment_gateway, payment_authorization, issuer_bank,      'payment_authorization:received').
process_step(fr33, generate,     payment_gateway, payment_gateway, settlement_record,     payment_authorization, 'settlement_record:generated').
process_step(fr34, send,         payment_gateway, payment_gateway, settlement_record,     ledger_system,    'settlement_record:sent_for_recording').
process_step(fr35, receive,      ledger_system,   ledger_system,   settlement_record,     payment_gateway,  'settlement_record:received_for_recording').
process_step(fr36, record,       ledger_system,   ledger_system,   settlement_record,     payment_authorization,'settlement_record:recorded').
process_step(fr37, send,         ledger_system,   ledger_system,   settlement_record,     merchant,         'settlement_record:sent').
process_step(fr38, receive,      merchant,        merchant,        settlement_record,     ledger_system,    'settlement_record:received').
process_step(fr39, generate,     merchant,        merchant,        transaction_notice,    settlement_record,'transaction_notice:generated').
process_step(fr40, send,         merchant,        merchant,        transaction_notice,    customer,         'transaction_notice:sent').
process_step(fr41, receive,      customer,        customer_device, transaction_notice,    merchant,         'transaction_notice:received').

known_gap(risk_model_specificity, 'The current workflow compresses the risk model into monitor/compare/generate steps and does not yet distinguish rules, graph features, behavioral profiles, or model ensembles.').
known_gap(negative_decision_path, 'This benchmark models the approved transaction path; explicit decline, challenge, and recovery branches should be added later as workflow-gated fraud outcomes.').
known_gap(post_authorization_feedback, 'Chargebacks, merchant disputes, and feedback loops into the fraud model are not yet represented in the current normalized sequence.').

research_track(patterns, 'A pure financial fraud workflow pressures the pattern inventory around authenticate, monitor, compare, review, approve, authorize, record, and notify without relying on physical logistics.').
research_track(signatures, 'Repeated approval and authorization handoffs in fraud screening should clarify which financial-control transitions deserve stable cross-domain slot-flow signatures.').
research_track(engine_math, 'Fraud detection adds layered control states, manual overrides, and issuer decisions that should inform the mathematical account of gated workflows.').

next_modeling_step(1, 'Add an explicit negative fraud branch with decline, notify, review, and resubmission behavior to stress workflow-gate recovery in a financial setting.').
next_modeling_step(2, 'Separate issuer authorization from merchant risk acceptance so partial approvals and step-up authentication become representable.').
next_modeling_step(3, 'Add chargeback and dispute handling as a downstream feedback loop into fraud-policy review and threshold adjustment.').
next_modeling_step(4, 'Compare recurring fraud-detection motifs against the other research domains to see which review/gate patterns are genuinely domain-independent.').

normalized_step(fd1,  generate,     customer,        customer_device, transaction_request,   merchant,          'transaction_request:generated').
normalized_step(fd2,  send,         customer,        customer_device, transaction_request,   merchant,          'transaction_request:sent').
normalized_step(fd3,  receive,      merchant,        merchant,        transaction_request,   customer,          'transaction_request:received').
normalized_step(fd4,  generate,     customer,        customer_device, payment_credentials,   customer,          'payment_credentials:generated').
normalized_step(fd5,  send,         customer,        customer_device, payment_credentials,   payment_gateway,   'payment_credentials:sent').
normalized_step(fd6,  receive,      payment_gateway, payment_gateway, payment_credentials,   customer,          'payment_credentials:received').
normalized_step(fd7,  generate,     customer,        customer_device, device_fingerprint,    customer_device,   'device_fingerprint:generated').
normalized_step(fd8,  send,         customer,        customer_device, device_fingerprint,    fraud_engine,      'device_fingerprint:sent').
normalized_step(fd9,  receive,      fraud_engine,    fraud_engine,    device_fingerprint,    customer,          'device_fingerprint:received').
normalized_step(fd10, generate,     merchant,        merchant,        authorization_request, transaction_request, 'authorization_request:generated').
normalized_step(fd11, send,         merchant,        merchant,        authorization_request, payment_gateway,   'authorization_request:sent').
normalized_step(fd12, receive,      payment_gateway, payment_gateway, authorization_request, merchant,          'authorization_request:received').
normalized_step(fd13, authenticate, payment_gateway, payment_gateway, payment_credentials,   customer,          'payment_credentials:authenticated').
normalized_step(fd14, send,         payment_gateway, payment_gateway, authorization_request, fraud_engine,      'authorization_request:sent_for_risk_review').
normalized_step(fd15, receive,      fraud_engine,    fraud_engine,    authorization_request, payment_gateway,   'authorization_request:received_for_risk_review').
normalized_step(fd16, generate,     fraud_engine,    fraud_engine,    risk_threshold,        fraud_engine,      'risk_threshold:generated').
normalized_step(fd17, monitor,      fraud_engine,    fraud_engine,    authorization_request, payment_gateway,   'authorization_request:monitored').
normalized_step(fd18, compare,      fraud_engine,    fraud_engine,    authorization_request, risk_threshold,    'authorization_request:compared').
normalized_step(fd19, generate,     fraud_engine,    fraud_engine,    risk_score,            authorization_request, 'risk_score:generated').
normalized_step(fd20, send,         fraud_engine,    fraud_engine,    authorization_request, case_analyst,      'authorization_request:sent_for_review').
normalized_step(fd21, receive,      case_analyst,    case_analyst,    authorization_request, fraud_engine,      'authorization_request:received_for_review').
normalized_step(fd22, generate,     fraud_engine,    fraud_engine,    fraud_alert,           risk_score,        'fraud_alert:generated').
normalized_step(fd23, send,         fraud_engine,    fraud_engine,    fraud_alert,           case_analyst,      'fraud_alert:sent').
normalized_step(fd24, receive,      case_analyst,    case_analyst,    fraud_alert,           fraud_engine,      'fraud_alert:received').
normalized_step(fd25, review,       case_analyst,    case_analyst,    fraud_alert,           authorization_request, 'fraud_alert:reviewed').
normalized_step(fd26, approve,      case_analyst,    case_analyst,    authorization_request, payment_gateway,   'authorization_request:approved').
normalized_step(fd27, send,         case_analyst,    case_analyst,    authorization_request, issuer_bank,       'authorization_request:sent_to_issuer').
normalized_step(fd28, receive,      issuer_bank,     issuer_bank,     authorization_request, case_analyst,      'authorization_request:received_by_issuer').
normalized_step(fd29, generate,     issuer_bank,     issuer_bank,     payment_authorization, authorization_request, 'payment_authorization:generated').
normalized_step(fd30, authorize,    issuer_bank,     issuer_bank,     payment_authorization, payment_gateway,   'payment_authorization:authorized').
normalized_step(fd31, send,         issuer_bank,     issuer_bank,     payment_authorization, payment_gateway,   'payment_authorization:sent').
normalized_step(fd32, receive,      payment_gateway, payment_gateway, payment_authorization, issuer_bank,       'payment_authorization:received').
normalized_step(fd33, generate,     payment_gateway, payment_gateway, settlement_record,     payment_authorization, 'settlement_record:generated').
normalized_step(fd34, send,         payment_gateway, payment_gateway, settlement_record,     ledger_system,      'settlement_record:sent_for_recording').
normalized_step(fd35, receive,      ledger_system,   ledger_system,   settlement_record,     payment_gateway,   'settlement_record:received_for_recording').
normalized_step(fd36, record,       ledger_system,   ledger_system,   settlement_record,     payment_authorization, 'settlement_record:recorded').
normalized_step(fd37, send,         ledger_system,   ledger_system,   settlement_record,     merchant,          'settlement_record:sent').
normalized_step(fd38, receive,      merchant,        merchant,        settlement_record,     ledger_system,     'settlement_record:received').
normalized_step(fd39, generate,     merchant,        merchant,        transaction_notice,    settlement_record, 'transaction_notice:generated').
normalized_step(fd40, send,         merchant,        merchant,        transaction_notice,    customer,          'transaction_notice:sent').
normalized_step(fd41, receive,      customer,        customer_device, transaction_notice,    merchant,          'transaction_notice:received').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).

run_fraud_detection_research_analysis :-
    normalized_actions(Actions),
    repair_process(Actions, Repaired),
    writeln('Fraud detection research model — normalized executable sequence'),
    print_numbered_process(Actions, 1),
    nl,
    writeln('Fraud detection research model — repaired sequence'),
    print_numbered_process(Repaired, 1).

run_fraud_detection_research_session :-
    session_open(fraud_detection, Session),
    normalized_actions(InputActions),
    repair_process(InputActions, CorrectedActions),
    findall(A, member(action(_, _, A, _, _, _, _), CorrectedActions), RawActors),
    sort(RawActors, Actors),
    findall(O, member(action(_, _, _, _, O, _, _), CorrectedActions), RawObjects),
    sort(RawObjects, Objects),
    session_log(Session, actors, Actors),
    session_log(Session, objects, Objects),
    findall(entity(E, Class), process_entity(E, Class), Ontology),
    session_log(Session, ontology_entities, Ontology),
    session_log(Session, actions('FRAUD DETECTION INPUT'), InputActions),
    session_log(Session, actions('FRAUD DETECTION CORRECTED'), CorrectedActions),
    findall(action(Id, Pat, Act, Tool, Obj, Aux, Res),
            ( member(action(Id, Pat, Act, Tool, Obj, Aux, Res), CorrectedActions),
              \+ member(action(Id, Pat, Act, Tool, Obj, Aux, Res), InputActions)
            ),
            DeltaActions),
    session_log(Session, actions('FRAUD DETECTION DELTA'), DeltaActions),
    length(InputActions, OriginalCount),
    length(CorrectedActions, CorrectedCount),
    AddedCount is CorrectedCount - OriginalCount,
    session_log(Session, repair_summary, summary(OriginalCount, CorrectedCount, AddedCount)),
    create_session_graph(Session, fraud_detection, InputActions, input),
    create_session_graph(Session, fraud_detection, CorrectedActions, corrected),
    ( DeltaActions \= [] ->
        create_session_graph(Session, fraud_detection, DeltaActions, delta)
    ;   session_log(Session, note, 'No inferred bridges were added for the normalized fraud detection research process.')
    ),
    session_base_name(Session, BaseName),
    atomic_list_concat([BaseName, '-', slotflow], SlotflowStem),
    session_artifact_path(Session, SlotflowStem, dot, SlotflowDot),
    generate_slotflow_dot(fraud_detection, CorrectedActions, SlotflowDot),
    session_dot_to_png(Session, SlotflowDot, slotflow, _),
    session_close(Session).
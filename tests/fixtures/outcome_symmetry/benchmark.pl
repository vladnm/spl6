% benchmark.pl — Phase XIII / P13-A outcome-symmetry benchmark (data; read with read_term)
%
% Each case declares ONLY the intended path. A seeded trace of runs contains
% non-intended results whose condition the process never mentions. Ground truth:
%   expect(StepId, State, Condition, adopted)       — condition named and absorbed
%   expect(StepId, State, Condition, not_adopted)   — named, but too little evidence
%   expect(StepId, State, anomaly, routed)          — no condition explains it
% and precedent(StepId, State, sibling_free | has_precedent) for the analogy route.
%
% Cases are kept OUT of process_library/ on purpose: the registry globs every file
% there into the corpus, and the Phase VIII–XII probe rankings are locked over the
% current 35-domain corpus.

% --- 1. e-mail delivery: domain-specific outcomes, LLM analysis required --------
os_case(email_delivery,
    process(actions([
        action(e1, generate, sender,    mail_client, email, sender,    'email:composed'),
        action(e2, send,     sender,    mail_client, email, recipient, 'email:sent'),
        action(e3, receive,  recipient, mail_client, email, sender,    'email:received')
    ])),
    trace([
        observed(r1, e2, 'email:sent'),
        observed(r2, e2, 'email:stuck_in_outbox'),
        observed(r3, e2, 'email:bounced'),
        observed(r4, e2, 'email:converted_to_invoice'),
        observed(r5, e2, 'email:stuck_in_outbox'),
        observed(r6, e2, 'email:delayed'),
        observed(r7, e2, 'email:stuck_in_outbox'),
        observed(r8, e2, 'email:bounced'),
        observed(r9, e2, 'email:converted_to_invoice')
    ]),
    truth([
        expect(e2, stuck_in_outbox,      channel_available,      adopted),
        expect(e2, bounced,              recipient_exists,       adopted),
        expect(e2, delayed,              mail_server_responsive, not_adopted),
        expect(e2, converted_to_invoice, anomaly,                routed),
        precedent(e2, stuck_in_outbox, sibling_free),
        precedent(e2, bounced,         sibling_free)
    ])).

% --- 2. expense disbursement: the real accounting domain, sibling-free ----------
os_case(expense_disbursement,
    process(domain(expense_reimbursement)),
    trace([
        observed(r1, ex5, 'expense_payment:sent'),
        observed(r2, ex5, 'expense_payment:rejected_by_bank'),
        observed(r3, ex5, 'expense_payment:sent'),
        observed(r4, ex5, 'expense_payment:rejected_by_bank')
    ]),
    truth([
        expect(ex5, rejected_by_bank, payee_account_valid, adopted),
        precedent(ex5, rejected_by_bank, sibling_free)
    ])).

% --- 3. parcel shipping: generic outcomes, registry suffices (no LLM call) -------
os_case(parcel_shipping,
    process(actions([
        action(w1, generate, warehouse, wms,     parcel, warehouse, 'parcel:packed'),
        action(w2, ship,     warehouse, courier, parcel, customer,  'parcel:shipped'),
        action(w3, receive,  customer,  courier, parcel, warehouse, 'parcel:received')
    ])),
    trace([
        observed(r1, w2, 'parcel:returned'),
        observed(r2, w2, 'parcel:shipped'),
        observed(r3, w2, 'parcel:returned'),
        observed(r4, w3, 'parcel:damaged'),
        observed(r5, w2, 'parcel:returned'),
        observed(r6, w3, 'parcel:damaged')
    ]),
    truth([
        expect(w2, returned, receiver_exists,  adopted),
        expect(w3, damaged,  transport_intact, adopted)
    ])).

% --- 4. application approval: the outcome has a sibling precedent ---------------
os_case(application_approval,
    process(actions([
        action(a1, generate, applicant, portal, application, applicant, 'application:drafted'),
        action(a2, send,     applicant, portal, application, reviewer,  'application:submitted'),
        action(a3, receive,  reviewer,  portal, application, applicant, 'application:received'),
        action(a4, approve,  reviewer,  portal, application, applicant, 'application:approved')
    ])),
    trace([
        observed(r1, a4, 'application:rejected'),
        observed(r2, a4, 'application:approved'),
        observed(r3, a4, 'application:rejected')
    ]),
    truth([
        expect(a4, rejected, criteria_met, adopted),
        precedent(a4, rejected, has_precedent)
    ])).

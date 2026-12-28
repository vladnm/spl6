% matching_benchmark.pl — Phase XIV / P14-B2 seeded renamed observations (data)
%
% match_case(Id, Domain, StepId, ObservedState, Expect)
%   Expect = one_of(States)  — the observation is the same situation as one of these
%                              live/registry outcomes of the step's action
%          | none            — unrelated; must stay unmatched (and go to W5-B)
% Steps: expense_reimbursement ex5 (send expense_payment), ex7 (generate journal_entry).
% Ground truth was written BEFORE any match was run. Kinds: word-order and
% inflection variants (lexical), true synonyms (need the constrained LLM choice),
% unrelated names, and a polarity-only overlap trap (case 15).

match_case(m01, expense_reimbursement, ex5, rejected_by_bank,        one_of([payment_rejected])).
match_case(m02, expense_reimbursement, ex5, amount_incorrect,        one_of([wrong_amount_sent])).
match_case(m03, expense_reimbursement, ex5, paid_twice,              one_of([duplicate_payment])).
match_case(m04, expense_reimbursement, ex5, held_up_at_gateway,      one_of([delayed_payment, not_dispatched])).
match_case(m05, expense_reimbursement, ex5, went_to_another_account, one_of([sent_to_wrong_account])).
match_case(m06, expense_reimbursement, ex5, painted_blue,            none).
match_case(m07, expense_reimbursement, ex5, customer_happy,          none).
match_case(m08, expense_reimbursement, ex5, only_half_paid,          one_of([partial_payment])).
match_case(m09, expense_reimbursement, ex7, entry_unbalanced,        one_of([unbalanced_entry])).
match_case(m10, expense_reimbursement, ex7, posted_to_closed_period, one_of([wrong_period_posted])).
match_case(m11, expense_reimbursement, ex7, debits_not_equal_credits, one_of([unbalanced_entry])).
match_case(m12, expense_reimbursement, ex7, weather_changed,         none).
match_case(m13, expense_reimbursement, ex7, recorded_twice,          one_of([duplicate_entry])).
match_case(m14, expense_reimbursement, ex7, coffee_spilled,          none).
match_case(m15, expense_reimbursement, ex7, exchange_rate_missing,   one_of([currency_conversion_error])).

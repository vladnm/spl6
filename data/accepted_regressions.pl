% accepted_regressions.pl — F rises on an unchanged, covered case that a HUMAN accepted
% (W5-D continual benchmark, Phase XXI). continual:rises/2 counts any other rise as
% unaccepted; the guardrail `continual_unaccepted_regressions` must stay 0.
%
%   accepted_regression(Commit, Domains | all, DecisionRef)

% 7cb1529 (2026-10-11): the custody edges in the repair graph (Phase XIX D-1 decision
% "option (a)"): corpus repair surprise fell 8.8% and 19 processes improved, while the
% mean shuffle-repair F rose on four unchanged cases — clinical_trials 628.3 -> 632.0,
% customer_onboarding 15.0 -> 25.7, expense_reimbursement_2 179.3 -> 184.7,
% month_end_close_2 43.0 -> 44.7. Those four rises were measured by the continual
% benchmark on 2026-11-07 and accepted by the human that day ("accept it for now").
accepted_regression('7cb1529', [clinical_trials, customer_onboarding, expense_reimbursement_2, month_end_close_2],
                    decision('2026-11-07', 'accepted for now; the net gain of the 2026-10-11 custody-edges decision (option (a))')).

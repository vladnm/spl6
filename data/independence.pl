% independence.pl — declared independence lines (L2 domain knowledge; synthesis v3)
%
% docs/sempl_next_steps.md "Synthesis v3", pre-registered 2026-10-18. Some reporting
% lines must stay independent of management. The Institute of Internal Auditors'
% standard on organisational independence: the internal audit activity reports
% functionally to the board or its audit committee, so that management cannot
% influence its findings. A rework loop between such a pair goes straight back
% along the independent line instead of retracing a hand-off chain that may run
% through management.
%
% Declared generally (by role), not per process.
%
% Exported predicates:
%   internal_audit_role/1      ?Role
%   independent_body/1         ?Role
%   independence_line/2        ?A, ?B      (symmetric)

:- module(independence, [internal_audit_role/1, independent_body/1, independence_line/2]).

internal_audit_role(auditor).
internal_audit_role(audit_manager).
internal_audit_role(internal_auditor).

independent_body(audit_committee).

independence_line(A, B) :- internal_audit_role(A), independent_body(B).
independence_line(A, B) :- independent_body(A), internal_audit_role(B).

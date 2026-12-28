:- module(alpha, [a1/0]).
% Seeded source-structure deficiency fixture (FE-2 test). These files are only
% ever READ by source_inspect (never consulted), so the bodies need not resolve.
% alpha imports b2/0 from beta, but beta exports only b1/0  -> missing_export.
% alpha uses beta and beta uses alpha                       -> module_cycle.
:- use_module(beta, [b2/0]).

a1.

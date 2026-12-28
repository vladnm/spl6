:- module(beta, [b1/0]).
% Companion fixture module — see alpha.pl. beta imports a1/0 from alpha (which
% alpha DOES export, so no gap there) and closes the alpha<->beta import cycle.
:- use_module(alpha, [a1/0]).

b1.

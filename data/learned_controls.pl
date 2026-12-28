:- module(learned_controls, [learned_control/2]).

% learned_controls.pl — human-gated registry of controls INTERNALISED from a
% verified repair (LLM- or engine-proposed), so that future sibling gaps of the
% same class are detected WITHOUT a model call.
%
% A learned_control(Class, Verb) fact is appended only after a proposed control
% repair verifies in the sandbox (bridge-free + re-gates). Once present, the
% cross-process detector treats that control as class-expected even when sibling
% precedent alone would not carry a strict majority — this is the mechanism by
% which one frontier-model call is amortised to zero future calls.
%
%   learned_control(Class, Verb).

:- dynamic learned_control/2.

% (none internalised yet)

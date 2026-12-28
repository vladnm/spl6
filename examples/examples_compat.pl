% Shared compatibility helpers for legacy example files.
% Loaded by process_examples.pl and tool_process_examples.pl.

:- use_module('../src/sempl_paths').
:- consult(sempl(process_model)).

% Legacy renderer shim used by example scripts.
print_process(Actions) :-
    process_model:print_numbered_process(Actions, 1).

% Legacy tool classifier shim used by tool example scripts.
tool_type(Tool, Type) :-
    process_model:tool_type(Tool, Type).

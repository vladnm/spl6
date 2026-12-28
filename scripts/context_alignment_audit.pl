:- use_module('../src/sempl_paths').
:- use_module(sempl(context_alignment_audit)).

main :-
    current_prolog_flag(argv, Argv),
    parse_args(Argv, Selections, Options),
    context_alignment_audit:context_alignment_audit_report(Selections, Options, Report),
    context_alignment_audit:print_context_alignment_audit_report(Report),
    ( context_alignment_audit:has_context_alignment_mismatches(Report) -> halt(1) ; halt(0) ).

parse_args(Argv, Selections, Options) :-
    include(is_option_arg, Argv, OptionArgs),
    exclude(is_option_arg, Argv, Selections),
    maplist(option_from_arg, OptionArgs, Options).

is_option_arg(Arg) :-
    sub_atom(Arg, 0, 2, _, '--').

option_from_arg('--refresh', refresh=true).
option_from_arg('--generate', refresh=true).

:- initialization(main, main).
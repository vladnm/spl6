% b1_llm_labels.pl — Work 7 B1, classifier 2: a recorded language-model run.
%
%   swipl scripts/work7/b1_llm_labels.pl
%
% Same rule and L3 concept list as classifier 1 (scripts/work7/b1_author_labels.py),
% given BEFORE any author label is shown (none is). The terms go in batches of 30,
% in inventory order. Every raw reply is written to records/work7/b1/llm_raw/ with
% the model id; a batch whose raw file exists is NOT called again (replay), so a
% re-run is offline and byte-identical. Parsed labels: records/work7/b1/labels_llm.tsv.
%
% B1-R (pre-registered 2026-11-11): `swipl scripts/work7/b1_llm_labels.pl r2` uses the
% corrected concept list l3_concepts_r2.tsv and writes llm_raw_r2/, labels_llm_r2.tsv.
:- use_module('../../src/sempl_paths').
:- use_module(sempl(llm_adapter), [anthropic_messages/3, anthropic_model/1]).
:- use_module(library(readutil)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(sha)).

batch_size(30).

rule_text(
"You are classifying terms of a published vocabulary against the semantic layer (L3) of
a process engine. L3 describes controlled business processes: each step is one action
with an actor, a verb, a tool, an object and a counterpart, and L3 declares what those
mean. The full list of L3 concepts is given below, as family: concepts.

For EACH term, give exactly one label:
  covered:<family>/<concept>   an L3 concept says the same thing
  partial:<family>/<concept>   L3 has it only coarsely (e.g. a role without its qualifier,
                               a fundamental without the specific verb)
  candidate:<missing>          the term is about controlled processes, and L3 cannot say it
  out                          the term is not about controlled processes (web markup,
                               publishing or documentation metadata, leisure, sport, social
                               media, food, logical operators, modelling devices)

For candidate, use one of these missing-concept names when it fits, otherwise
candidate:new:<short_snake_case_name>:
  delegation               an agent acts for, or is given a task or right by, another
  execution_status         a step OCCURRENCE's status (potential, active) or its link to the
                           declared step it executes, as distinct from the step
  invalidation             an object or decision stops being valid without being destroyed
  obligation               a duty on an actor, attached to a permission or policy, with a
                           consequence or remedy if unmet
  prohibition              a declared inability to perform an action
  amount                   a quantity, price or currency carried by an action or object
  organisational_structure units, posts, sub-organisations, reporting, headship, membership
  temporary_custody        custody held under an agreement to return
  rule_conflict            a strategy for resolving conflicting rules
  verb_relation            a declared relation between kinds of action
  sub_process              a step decomposed as a plan of its own

Conventions: PROV-O's qualification pattern (qualified* properties, the classes that
qualify a binary relation, hadActivity and similar helpers) is a modelling device: out.
Documentation annotations: out. Timestamps of an occurrence: partial:time/occurrence.

Answer with one line per term, in the order given, and nothing else:
<vocab><TAB><term><TAB><label>
").

:- dynamic round_suffix/1.
round_suffix('').

rpath(Base, Ext, F) :- round_suffix(R), atomic_list_concat(['records/work7/b1/', Base, R, Ext], Rel), sempl_path(Rel, F).

l3_text(Text) :-
    rpath(l3_concepts, '.tsv', F),
    read_file_to_string(F, S, []),
    split_string(S, "\n", "", [_|Ls]),
    findall(Fam-C, ( member(L, Ls), L \== "", split_string(L, "\t", "", [Fam, C|_]) ), Ps),
    findall(Fam, member(Fam-_, Ps), Fs0), list_to_set(Fs0, Fs),
    findall(Line, ( member(Fam, Fs), findall(C, member(Fam-C, Ps), Cs0), list_to_set(Cs0, Cs),
                    atomic_list_concat(Cs, ', ', J), format(string(Line), "~w: ~w", [Fam, J]) ), Lines),
    atomic_list_concat(Lines, '\n', Text).

terms(Terms) :-
    sempl_path('records/work7/b1/inventory.tsv', F),
    read_file_to_string(F, S, []),
    split_string(S, "\n", "", [_|Ls]),
    findall(t(V, T, K, Lab, Def), ( member(L, Ls), L \== "",
                                    split_string(L, "\t", "", [V, T, K, Lab, _, _, Def]) ), Terms).

chunks([], _, []) :- !.
chunks(L, N, [C|Cs]) :- length(C0, N), ( append(C0, R, L) -> C = C0 ; C = L, R = [] ), chunks(R, N, Cs).

term_line(t(V, T, K, Lab, Def), Line) :-
    sub_string(Def, 0, _, _, _),
    ( string_length(Def, DL), DL > 240 -> sub_string(Def, 0, 240, _, D) ; D = Def ),
    format(string(Line), "~w\t~w\t(~w; label: ~w) ~w", [V, T, K, Lab, D]).

prompt(Batch, Prompt) :-
    rule_text(R), l3_text(L3),
    maplist(term_line, Batch, Ls), atomic_list_concat(Ls, '\n', TL),
    format(string(Prompt), "~w~nL3 CONCEPTS~n~w~n~nTERMS (vocab, term, (kind; label) definition)~n~w~n", [R, L3, TL]).

raw_file(I, F) :- round_suffix(R), format(atom(Rel), 'records/work7/b1/llm_raw~w/batch_~|~`0t~d~2+.txt', [R, I]), sempl_path(Rel, F).

run_batch(I-Batch) :-
    raw_file(I, F),
    (   exists_file(F) -> format("batch ~w: replay~n", [I])
    ;   prompt(Batch, P), anthropic_model(M),
        anthropic_messages(P, [model(M), max_tokens(16000), wall_limit(600)], Res),
        (   Res = ok(Text, Model, Stop, In, Out)
        ->  sha_hash(P, H, []), hash_atom(H, HA),
            setup_call_cleanup(open(F, write, S),
                format(S, "% model: ~w  stop: ~w  tokens_in: ~w  tokens_out: ~w  prompt_sha1: ~w~n~w",
                       [Model, Stop, In, Out, HA, Text]), close(S)),
            format("batch ~w: ~w (~w tokens out)~n", [I, Model, Out])
        ;   format("batch ~w: FAILED ~w~n", [I, Res]), fail
        )
    ).

parse_all(Batches, Rows) :-
    findall(Row, ( member(I-B, Batches), raw_file(I, F), read_file_to_string(F, S, []),
                   split_string(S, "\n", "", Ls), member(t(V, T, _, _, _), B),
                   (   member(L, Ls), split_string(L, "\t", " ", [V, T, Lab|_]) -> true
                   ;   Lab = "MISSING" ),
                   Row = row(V, T, Lab) ), Rows).

main :- current_prolog_flag(argv, Argv),
    ( memberchk(r2, Argv) -> retractall(round_suffix(_)), assertz(round_suffix('_r2')) ; true ),
    run.

run :-
    terms(Ts), batch_size(N), chunks(Ts, N, Cs),
    findall(I-C, nth1(I, Cs, C), Batches),
    round_suffix(R), atom_concat('records/work7/b1/llm_raw', R, DRel), sempl_path(DRel, D), make_directory_path(D),
    maplist(run_batch, Batches),
    parse_all(Batches, Rows),
    rpath(labels_llm, '.tsv', Out),
    msort(Rows, Sorted),
    setup_call_cleanup(open(Out, write, S),
        ( format(S, "vocab\tterm\tlabel~n", []),
          forall(member(row(V, T, L), Sorted), format(S, "~w\t~w\t~w~n", [V, T, L])) ),
        close(S)),
    include([row(_, _, "MISSING")]>>true, Rows, Miss), length(Miss, NM), length(Rows, NR),
    format("~w terms labelled, ~w missing from the replies~n", [NR, NM]).

:- initialization(main, main).

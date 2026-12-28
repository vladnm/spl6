% s2_7_grades.pl — Work 7 S2-7: the hand-over grade hypothesis (claim-spec 2026-11-15).
%
%   swipl scripts/work7/s2_7_grades.pl matches   -> s2_7_grades/matches.tsv, handover.tsv
%      (the author labels every match in labels_author.tsv, committed BEFORE the next stage)
%   swipl scripts/work7/s2_7_grades.pl llm       -> s2_7_grades/llm_prompt.txt, llm_reply.txt, labels_llm.tsv
%   python3 scripts/work7/s2_7_route2.py         -> s2_7_grades/route2.tsv (the second route)
%   swipl scripts/work7/s2_7_grades.pl verdict   -> s2_7_grades/results.md (+ seeded.tsv)
%
% Custody has three grades: held (by the giver), between (offered or in transit), released.
% A vocabulary CAN STATE a grade (mechanical reading) when a term in its namespaces has a
% local-name token starting with one of the grade's stems; the sense-checked reading (the
% primary one for the verdict) keeps only matches the author labelled yes.
:- use_module('../../src/sempl_paths').
:- use_module(sempl(ontology_custody_audit)).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(llm_adapter), [anthropic_messages/3, anthropic_model/1]).
:- use_module(library(semweb/rdf11)).
:- use_module(library(readutil)).
:- use_module(library(sha)).

profiles([schemaorg, provo, pplan, odrl, dpv]).
grades([held, between, released]).

stem(held, S) :- member(S, [hold, own, possess, custod, keep, kept]).
stem(between, S) :- member(S, [transit, intransit, offer, dispatch, deliver, shipment, shipping, shipped,
                               consign, enroute, handover, handoff, pending]).
stem(released, S) :- member(S, [releas, relinquish, surrender, return, dispos, abandon]).

dir(F, Path) :- atom_concat('records/work7/stage2/s2_7_grades/', F, Rel), sempl_path(Rel, Path).

ns(P, NS) :- ontology_custody_audit:profile_ns(P, NS).
ns(P, NS) :- ontology_custody_audit:profile_extra_ns(P, NS).

% --- tokens ------------------------------------------------------------------------

%! tokens(+Local, -Tokens) is det.  Split on case changes, digits, '_' and '-'; lower-case.
tokens(L, Ts) :-
    atom_codes(L, Cs), split_codes(Cs, none, [], [], Ws),
    findall(T, ( member(W, Ws), W \== [], atom_codes(A, W), downcase_atom(A, T) ), Ts).

split_codes([], _, Cur, Acc, Ws) :- reverse(Cur, W), reverse([W|Acc], Ws).
split_codes([C|Cs], Prev, Cur, Acc, Ws) :-
    kind(C, K),
    (   K == sep -> reverse(Cur, W), split_codes(Cs, none, [], [W|Acc], Ws)
    ;   boundary(Prev, K, C, Cs) -> reverse(Cur, W), split_codes(Cs, K, [C], [W|Acc], Ws)
    ;   split_codes(Cs, K, [C|Cur], Acc, Ws)
    ).

kind(C, upper) :- code_type(C, upper(_)), !.
kind(C, lower) :- code_type(C, lower(_)), !.
kind(C, digit) :- code_type(C, digit), !.
kind(_, sep).

boundary(lower, upper, _, _).
boundary(digit, upper, _, _). boundary(digit, lower, _, _).
boundary(upper, digit, _, _). boundary(lower, digit, _, _).
boundary(upper, upper, _, [N|_]) :- kind(N, lower).     % "XMLHttp": a boundary before "Http"

matches_grade(L, G, S) :- tokens(L, Ts), grades(Gs), member(G, Gs), stem(G, S), member(T, Ts), atom_concat(S, _, T).

% --- terms -------------------------------------------------------------------------

term(P, I, L) :-
    ns(P, NS), rdf(I, rdf:type, _), atom(I), atom_concat(NS, L, I), L \== ''.

kind_of(I, K) :-
    (   ( rdf(I, rdf:type, rdfs:'Class') ; rdf(I, rdf:type, owl:'Class') ) -> K = class
    ;   ( rdf(I, rdf:type, rdf:'Property') ; rdf(I, rdf:type, owl:'ObjectProperty') ; rdf(I, rdf:type, owl:'DatatypeProperty') ) -> K = property
    ;   K = individual
    ).

definition(I, D) :-
    (   ( rdf(I, rdfs:comment, Lit) ; rdf(I, 'http://www.w3.org/2004/02/skos/core#definition', Lit) ), literal_text(Lit, T)
    ->  split_string(T, "\n\t", " ", Parts), atomic_list_concat(Parts, ' ', T1), sub_atom_max(T1, 220, D)
    ;   D = ''
    ).
literal_text(S^^_, S) :- !.
literal_text(S@_, S) :- !.
literal_text(S, S).
sub_atom_max(A, N, B) :- atom_length(A, L), ( L =< N -> B = A ; sub_atom(A, 0, N, _, B) ).

matches(P, Ms) :-
    % one match per (profile, grade, term): the first stem that matches
    findall(P-G-L, ( term(P, _, L), matches_grade(L, G, _) ), K0), sort(K0, Ks),
    findall(m(P, G, L, K, S, D), ( member(P-G-L, Ks), ns_iri(P, L, I), once(matches_grade_g(L, G, S)), kind_of(I, K), definition(I, D) ), M0),
    sort(M0, Ms).

ns_iri(P, L, I) :- once(( ns(P, NS), atom_concat(NS, L, I), rdf(I, rdf:type, _) )).
matches_grade_g(L, G, S) :- tokens(L, Ts), stem(G, S), member(T, Ts), atom_concat(S, _, T).

% --- the hand-over gap at vocabulary level ------------------------------------------

handover(P, Role, NReq, NGap) :-
    findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds),
    aggregate_all(count, ( member(D, Ds), p_requirements(P, D, Rs), member(req(_, _, Role), Rs) ), NReq),
    aggregate_all(count, ( member(D, Ds), p_gaps(P, strict, D, Gs), member(gap(_, Role), Gs) ), NGap).

has_handover_gap(P) :- member(R, [sender, recipient]), handover(P, R, N, N), N > 0, !.

% --- stage matches -----------------------------------------------------------------

stage_matches :-
    profiles(Ps), forall(member(P, Ps), ontology_custody_audit:ensure_profile(P)),
    findall(M, ( member(P, Ps), matches(P, Ms), member(M, Ms) ), All),
    dir('matches.tsv', F),
    setup_call_cleanup(open(F, write, S),
        ( format(S, "profile\tgrade\tterm\tkind\tstem\tdefinition~n", []),
          forall(member(m(P, G, L, K, St, D), All), format(S, "~w\t~w\t~w\t~w\t~w\t~w~n", [P, G, L, K, St, D])) ),
        close(S)),
    dir('handover.tsv', HF),
    setup_call_cleanup(open(HF, write, S2),
        ( format(S2, "profile\trole\trequirements\tstrict_gaps\tvocabulary_level_gap~n", []),
          forall(( member(P, Ps), member(R, [sender, recipient]) ),
                 ( handover(P, R, NR, NG), ( NR > 0, NG =:= NR -> V = yes ; V = no ),
                   format(S2, "~w\t~w\t~w\t~w\t~w~n", [P, R, NR, NG, V]) )) ),
        close(S2)),
    length(All, N), format("~w matches~n", [N]),
    forall(( member(P, Ps), member(G, [held, between, released]) ),
           ( aggregate_all(count, member(m(P, G, _, _, _, _), All), C), format("~w ~w ~w~n", [P, G, C]) )),
    forall(member(P, Ps), ( has_handover_gap(P) -> format("~w: hand-over gap~n", [P]) ; format("~w: no hand-over gap~n", [P]) )).

% --- stage llm ---------------------------------------------------------------------

llm_task("You are an experienced ontology engineer. Custody of an object passing between two parties has three grades:
held: a party holds, owns or keeps the object;
between: the object has been released by the giver and not yet accepted by the receiver (offered to them, or in transit, being delivered or dispatched);
released: a party no longer holds the object (released, returned, surrendered, disposed of).

Below are terms from published vocabularies, each with the grade its name was matched to and its definition. For each term, answer yes if the term, as defined, can state that grade of an object's custody, and no otherwise.

Answer with exactly one line per term, in the same order, and nothing else:
<profile><TAB><grade><TAB><term><TAB>yes|no
Then a line containing only END.

TERMS (profile, grade, term, kind, definition)
").

stage_llm :-
    dir('matches.tsv', F), read_file_to_string(F, S, []), split_string(S, "\n", "", [_|Ls0]), exclude(==(""), Ls0, Ls),
    findall(Line, ( member(L, Ls), split_string(L, "\t", "", [P, G, T, K, _, D]),
                    atomic_list_concat([P, G, T, K, D], '\t', Line) ), Lines),
    atomic_list_concat(Lines, '\n', Body), llm_task(Task), string_concat(Task, Body, Prompt),
    dir('llm_prompt.txt', PF), setup_call_cleanup(open(PF, write, O), write(O, Prompt), close(O)),
    dir('llm_reply.txt', RF),
    (   exists_file(RF) -> format("replay~n")
    ;   anthropic_model(M),
        anthropic_messages(Prompt, [model(M), max_tokens(32000), wall_limit(1500)], Res),
        (   Res = ok(Text, Model, Stop, In, Out)
        ->  sha_hash(Prompt, H, []), hash_atom(H, HA),
            setup_call_cleanup(open(RF, write, O2),
                format(O2, "% model: ~w  stop: ~w  tokens_in: ~w  tokens_out: ~w  prompt_sha1: ~w~n~w", [Model, Stop, In, Out, HA, Text]), close(O2)),
            format("~w ~w tokens out (~w)~n", [Model, Out, Stop])
        ;   format("FAILED ~w~n", [Res]), halt(1)
        )
    ),
    read_file_to_string(RF, R, []), split_string(R, "\n", "\r", RLs),
    findall(P-G-T-V, ( member(RL, RLs), split_string(RL, "\t", " ", [P, G, T, V0|_]), string_lower(V0, V), memberchk(V, ["yes", "no"]) ), Labs),
    dir('labels_llm.tsv', LF),
    setup_call_cleanup(open(LF, write, O3),
        ( format(O3, "profile\tgrade\tterm\tlabel~n", []), forall(member(P-G-T-V, Labs), format(O3, "~w\t~w\t~w\t~w~n", [P, G, T, V])) ),
        close(O3)),
    length(Labs, NL), length(Lines, NM), format("~w of ~w terms labelled~n", [NL, NM]).

% --- stage verdict ---------------------------------------------------------------------

read_tsv(F, Rows) :- dir(F, P), read_file_to_string(P, S, []), split_string(S, "\n", "\r", [_|Ls0]), exclude(==(""), Ls0, Ls),
    findall(Fs, ( member(L, Ls), split_string(L, "\t", "", Fs) ), Rows).

labels(F, Labs) :- read_tsv(F, Rows), findall(k(P, G, T)-V, ( member([P0, G0, T0, V0|_], Rows), maplist(atom_string, [P, G, T, V], [P0, G0, T0, V0]) ), Labs).

stateable(Reading, P, G, Matches, ALabs) :-
    member(m(P, G, L, _, _, _), Matches),
    ( Reading == mechanical -> true ; memberchk(k(P, G, L)-yes, ALabs) ), !.

grade_row(Reading, P, Matches, ALabs, row(P, Gap, H, B, R)) :-
    ( has_handover_gap(P) -> Gap = yes ; Gap = no ),
    grade_value(Reading, P, held, Matches, ALabs, H),
    grade_value(Reading, P, between, Matches, ALabs, B),
    grade_value(Reading, P, released, Matches, ALabs, R).

grade_value(Reading, P, G, Matches, ALabs, V) :- ( stateable(Reading, P, G, Matches, ALabs) -> V = yes ; V = no ).

verdict(Rows, V) :-
    include([row(_, yes, _, _, _)]>>true, Rows, WithGap), exclude([row(_, yes, _, _, _)]>>true, Rows, NoGap),
    (   forall(member(row(_, _, H, B, _), WithGap), (B == no, H == yes)), forall(member(row(_, _, _, B2, _), NoGap), B2 == yes) -> V = 'A (middle grade)'
    ;   forall(member(row(_, _, H, B, R), WithGap), (H == no, B == no, R == no)), forall(member(row(_, _, _, B2, _), NoGap), B2 == yes) -> V = 'B (whole scale)'
    ;   V = 'C (rejected)'
    ).

kappa(A, B, K, NAgree, N) :-
    findall(X-Y, ( member(Key-X, A), memberchk(Key-Y, B) ), Ps), length(Ps, N),
    aggregate_all(count, member(X-X, Ps), NAgree),
    aggregate_all(count, member(yes-_, Ps), AY), aggregate_all(count, member(_-yes, Ps), BY),
    ( N > 0 -> Po is NAgree / N, Pe is (AY*BY + (N-AY)*(N-BY)) / (N*N), ( Pe < 1 -> K is (Po - Pe) / (1 - Pe) ; K = 1.0 ) ; K = 'n/a' ).

%  Seeded: remove each author-yes term (every triple it is the subject of); a grade it alone
%  carried must become unstateable, and no other (profile, grade) cell may change.
seeded(Profiles, Matches, ALabs, Rows) :-
    findall(s(P, G, L, Alone, Moved),
            ( member(P, Profiles), member(m(P, G, L, _, _, _), Matches), memberchk(k(P, G, L)-yes, ALabs),
              findall(G2-V0, ( member(G2, [held, between, released]), ( stateable(primary, P, G2, Matches, ALabs) -> V0 = yes ; V0 = no ) ), Before),
              ns(P, NS), atom_concat(NS, L, I), \+ \+ rdf(I, _, _),
              findall(rdf(I, Pr, O, Gr), rdf(I, Pr, O, Gr), Ts),
              setup_call_cleanup(forall(member(rdf(S, Pr, O, Gr), Ts), rdf_retractall(S, Pr, O, Gr)),
                  ( matches(P, M1), findall(G2-V1, ( member(G2, [held, between, released]), ( stateable(primary, P, G2, M1, ALabs) -> V1 = yes ; V1 = no ) ), After) ),
                  forall(member(rdf(S, Pr, O, Gr), Ts), rdf_assert(S, Pr, O, Gr))),
              ( aggregate_all(count, ( member(m(P, G, L2, _, _, _), Matches), L2 \== L, memberchk(k(P, G, L2)-yes, ALabs) ), 0) -> Alone = true ; Alone = false ),
              findall(G3, ( member(G3-X, Before), memberchk(G3-Y, After), X \== Y ), Moved) ), Rows).

seed_ok(s(_, G, _, true, [G])).
seed_ok(s(_, _, _, false, [])).

stage_verdict :-
    profiles(Ps), forall(member(P, Ps), ontology_custody_audit:ensure_profile(P)),
    findall(M, ( member(P, Ps), matches(P, Ms), member(M, Ms) ), Matches),
    labels('labels_author.tsv', ALabs), labels('labels_llm.tsv', LLabs),
    length(Matches, NM), length(ALabs, NA),
    ( NA =:= NM -> true ; format("author labels ~w of ~w matches~n", [NA, NM]), halt(1) ),
    findall(R, ( member(P, Ps), grade_row(primary, P, Matches, ALabs, R) ), Prim),
    findall(R, ( member(P, Ps), grade_row(mechanical, P, Matches, ALabs, R) ), Mech),
    verdict(Prim, VP), verdict(Mech, VM),
    kappa(ALabs, LLabs, K, NAg, NK),
    % second route: route2.tsv lists (profile, grade, term) found by the Python scan
    read_tsv('route2.tsv', R2), findall(P-G-L, ( member([P0, G0, L0|_], R2), maplist(atom_string, [P, G, L], [P0, G0, L0]) ), R2s0), sort(R2s0, R2s),
    findall(P-G-L, member(m(P, G, L, _, _, _), Matches), R1s0), sort(R1s0, R1s),
    subtract(R1s, R2s, Only1), subtract(R2s, R1s, Only2),
    seeded(Ps, Matches, ALabs, SRows), length(SRows, NS), include(seed_ok, SRows, SOk), length(SOk, NSOk),
    dir('seeded.tsv', SF),
    setup_call_cleanup(open(SF, write, SS),
        ( format(SS, "profile\tgrade\tterm\tsole_yes_match\tcells_moved~n", []),
          forall(member(s(P, G, L, A, Mv), SRows), format(SS, "~w\t~w\t~w\t~w\t~w~n", [P, G, L, A, Mv])) ), close(SS)),
    dir('results.md', F),
    setup_call_cleanup(open(F, write, O),
      ( format(O, "# S2-7 results: the hand-over grade hypothesis (generated by scripts/work7/s2_7_grades.pl verdict)~n~n", []),
        format(O, "## Can each vocabulary state each grade?~n~nPrimary reading (sense-checked: at least one matched term the author labelled yes); the mechanical reading in brackets.~n~n| profile | hand-over gap (vocabulary level) | held | between | released |~n|---|---|---|---|---|~n", []),
        forall(( nth1(I, Prim, row(P, Gap, H, B, R)), nth1(I, Mech, row(_, _, H2, B2, R2x)) ),
               format(O, "| ~w | ~w | ~w (~w) | ~w (~w) | ~w (~w) |~n", [P, Gap, H, H2, B, B2, R, R2x])),
        format(O, "~n**Verdict (primary): ~w.** Mechanical reading: ~w.~n", [VP, VM]),
        aggregate_all(count, member(_-yes, ALabs), NY),
        format(O, "~n## Matches~n~n~w terms match a stem; the author labelled ~w of them yes.~n~n| profile | grade | matched | author yes | yes terms |~n|---|---|---|---|---|~n",
               [NM, NY]) ),
      close(O)),
    setup_call_cleanup(open(F, append, O2),
      ( forall(( member(P, Ps), member(G, [held, between, released]) ),
               ( aggregate_all(count, member(m(P, G, _, _, _, _), Matches), C),
                 findall(L, ( member(m(P, G, L, _, _, _), Matches), memberchk(k(P, G, L)-yes, ALabs) ), Ys), length(Ys, CY),
                 atomic_list_concat(Ys, ', ', YT), format(O2, "| ~w | ~w | ~w | ~w | ~w |~n", [P, G, C, CY, YT]) )),
        format(O2, "~n## Sense check: author against the pinned model~n~n~w of ~w labels agree; Cohen's kappa ~4f.~n", [NAg, NK, K]),
        format(O2, "~n## Second route (an independent Python scan with its own tokeniser)~n~n", []),
        ( Only1 == [], Only2 == [] -> length(R1s, N1), format(O2, "Agrees on all ~w (profile, grade, term) matches.~n", [N1])
        ; format(O2, "**Disagrees.** Only in the Prolog route: ~w. Only in the Python route: ~w.~n", [Only1, Only2]) ),
        format(O2, "~n## Seeded removals~n~n~w author-yes terms removed in turn (every triple each is the subject of): **~w of ~w** behave as required (a grade the term alone carried becomes unstateable and nothing else moves; otherwise nothing moves).~n", [NS, NSOk, NS]) ),
      close(O2)),
    read_file_to_string(F, T, []), write(T).

main :-
    current_prolog_flag(argv, A),
    (   memberchk(matches, A) -> stage_matches
    ;   memberchk(llm, A) -> stage_llm
    ;   memberchk(verdict, A) -> stage_verdict
    ;   format("usage: matches | llm | verdict~n")
    ).
:- initialization(main, main).

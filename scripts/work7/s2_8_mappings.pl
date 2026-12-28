% s2_8_mappings.pl — Work 7 S2-8: model-proposed mappings, validated by semantic checks.
%
%   python3 scripts/work7/s2_8_prompts.py          -> mappings/prompt_<profile>.txt
%   swipl scripts/work7/s2_8_mappings.pl run        -> mappings/reply_<profile>_r<k>.txt (replayed if present)
%   swipl scripts/work7/s2_8_mappings.pl validate   -> proposals.tsv, validation.tsv, agreement.md, differing.tsv
%      (the author triage of differing.tsv is written to triage.tsv BEFORE the next stage)
%   swipl scripts/work7/s2_8_mappings.pl consequence -> consequence.tsv, results.md
%
% Pre-registered in docs/sempl_next_steps.md, "Work 7 step 4", S2-8. Nothing is asserted
% into L3 or the vocabularies: the validated mapping is a sandbox override
% (ontology_custody_audit:with_mapping_override/3), retracted after each count.
:- use_module('../../src/sempl_paths').
:- use_module(sempl(llm_adapter), [anthropic_messages/3, anthropic_model/1]).
:- use_module(sempl(fragility_surface), [accounting_domain/1]).
:- use_module(sempl(ontology_custody_audit)).
:- use_module(library(semweb/rdf11)).
:- use_module(library(readutil)).
:- use_module(library(sha)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pcre)).

profiles([schemaorg, provo, pplan, odrl, org, dpv]).   % dpv: the S2-8 addendum (2026-11-15)
runs([1, 2, 3]).
verbs([generate, send, receive, compare, review, approve, authorize, activate]).
step_roles([agent, object, result, instrument, recipient, sender, input, reference, authorization]).
org_roles([membership, post, reporting_line, decision_authority]).
party_role(agent). party_role(recipient). party_role(sender).
nonparty_role(object). nonparty_role(result). nonparty_role(input). nonparty_role(reference). nonparty_role(instrument).

%  S2_8_DIR (tests only) points the stages at another directory, e.g. a pipeline check
%  with hand-mapping replies.
dir(F, Path) :- getenv('S2_8_DIR', D), !, atomic_list_concat([D, '/', F], Path).
dir(F, Path) :- atom_concat('records/work7/stage2/mappings/', F, Rel), sempl_path(Rel, Path).

% --- stage run ---------------------------------------------------------------------

run :-
    anthropic_model(M), profiles(Ps), runs(Rs),
    forall(( member(P, Ps), member(K, Rs) ),
           ( format(atom(PF0), 'prompt_~w.txt', [P]), dir(PF0, PF),
             format(atom(RF0), 'reply_~w_r~w.txt', [P, K]), dir(RF0, RF),
             (   exists_file(RF) -> format("~w r~w: replay~n", [P, K])
             ;   read_file_to_string(PF, Prompt, []),
                 anthropic_messages(Prompt, [model(M), max_tokens(32000), wall_limit(1500)], Res),
                 (   Res = ok(Text, Model, Stop, In, Out)
                 ->  sha_hash(Prompt, H, []), hash_atom(H, HA),
                     setup_call_cleanup(open(RF, write, S),
                        format(S, "% model: ~w  stop: ~w  tokens_in: ~w  tokens_out: ~w  prompt_sha1: ~w~n~w",
                               [Model, Stop, In, Out, HA, Text]), close(S)),
                     format("~w r~w: ~w ~w tokens out~n", [P, K, Model, Out])
                 ;   format("~w r~w: FAILED ~w~n", [P, K, Res])
                 )
             ) )).

% --- parsing ----------------------------------------------------------------------

%! reply_cells(+Profile, +Run, -Cells) is det.  [cell(class(Verb)|role(Role), [Local])]
reply_cells(P, K, Cells) :-
    format(atom(RF0), 'reply_~w_r~w.txt', [P, K]), dir(RF0, RF),
    read_file_to_string(RF, S, []), split_string(S, "\n", "\r", Ls),
    findall(cell(Key, Names), ( member(L, Ls), line_cell(L, Key, Names) ), C0),
    keep_first(C0, Cells).

line_cell(L, Key, Names) :-
    split_string(L, "\t", " ", [Tag0, What0, Val0|_]),
    string_upper(Tag0, Tag), string_lower(What0, W), atom_string(Wa, W),
    (   Tag == "CLASS" -> Key = class(Wa) ; Tag == "ROLE" -> Key = role(Wa) ),
    split_string(Val0, ",", " ", Vs),
    findall(N, ( member(V, Vs), V \== "", string_upper(V, VU), VU \== "NONE", clean_name(V, N) ), Names0),
    sort(Names0, Names).

%  A name may come prefixed (schema:Foo, prov:bar) or in backticks: keep the local part.
clean_name(V, N) :-
    split_string(V, "", "`'\"* ", [V1]),
    (   sub_string(V1, B, 1, _, ":") -> B1 is B + 1, sub_string(V1, B1, _, 0, V2) ; V2 = V1 ),
    atom_string(N, V2).

keep_first([], []).
keep_first([cell(K, V)|T], [cell(K, V)|R]) :- exclude(same_key(K), T, T1), keep_first(T1, R).
same_key(K, cell(K, _)).

% --- the hand-written mapping, as cells ----------------------------------------------

hand_cell(P, class(V), Ns) :-
    (   P == schemaorg -> ( action_class(V, C, _) -> Ns = [C] ; Ns = [] )
    ;   P == dpv -> ( ontology_custody_audit:dpv_act(V, C) -> Ns = [C] ; Ns = [] )
    ;   P == odrl -> Ns = ['Permission']
    ;   Ns = ['Activity']
    ).
hand_cell(P, role(R), Ns) :-
    (   catch(ontology_custody_audit:p_role_props(P, R, Ps0), _, fail) -> true ; Ps0 = [] ),
    (   memberchk(R, [authorization, decision_authority])
    ->  % the locked marker rule, as the audit applies it: a marker property attached to
        % one of the hand-mapped step classes (ORG: its agent-level classes)
        hand_step_classes(P, HCs),
        findall(L, ( profile_ns_any(P, NS), rdf(PI, rdf:type, _), atom(PI), atom_concat(NS, L, PI),
                     ontology_custody_audit:authority_marker(M), sub_atom(L, _, _, _, M),
                     is_property(PI), member(C, HCs), attached(P, PI, C) ), Ms),
        append(Ps0, Ms, Ps1)
    ;   Ps1 = Ps0
    ),
    sort(Ps1, Ns).

hand_step_classes(org, Cs) :- !, org_classes(Cs).
hand_step_classes(schemaorg, Cs) :- !, findall(I, ( action_class(_, C, _), iri(schemaorg, C, I) ), Cs0), sort(Cs0, Cs).
hand_step_classes(dpv, Cs) :- !, findall(I, ( ontology_custody_audit:dpv_act(_, C), iri(dpv, C, I) ), Cs0), sort(Cs0, Cs).
hand_step_classes(P, [C]) :- fixed_step_class(P, C).

profile_ns_any(P, NS) :- ontology_custody_audit:profile_ns(P, NS).
profile_ns_any(P, NS) :- ontology_custody_audit:profile_extra_ns(P, NS).

cells_of(P, Keys) :-
    (   P == org -> org_roles(Rs), findall(role(R), member(R, Rs), Keys)
    ;   verbs(Vs), step_roles(Rs),
        findall(class(V), member(V, Vs), K1), findall(role(R), member(R, Rs), K2), append(K1, K2, Keys)
    ).

% --- resolution and the semantic checks -------------------------------------------------

resolve(P, Local, I) :-
    (   profile_ns_any(P, NS), atom_concat(NS, Local, I), rdf(I, rdf:type, _) -> true
    ;   P == org, atom_concat('http://xmlns.com/foaf/0.1/', Local, I), rdf(I, rdf:type, _) -> true
    ;   ontology_custody_audit:iri(P, Local, I)
    ).

is_class(I) :- ( rdf(I, rdf:type, rdfs:'Class') ; rdf(I, rdf:type, owl:'Class') ), !.
is_property(I) :- member(T, [rdf:'Property', owl:'ObjectProperty', owl:'DatatypeProperty', owl:'AnnotationProperty']),
    rdf_global_id(T, TI), rdf(I, rdf:type, TI), !.

fixed_step_class(provo, 'http://www.w3.org/ns/prov#Activity').
fixed_step_class(pplan, 'http://purl.org/net/p-plan#Activity').
fixed_step_class(odrl, 'http://www.w3.org/ns/odrl/2/Permission').

%! check_class(+P, +Local, -Verdict)  ok(IRI) | rejected(Reason)
check_class(P, L, V) :-
    resolve(P, L, I),
    (   \+ rdf(I, rdf:type, _) -> V = rejected(v1_exists)
    ;   \+ is_class(I) -> V = rejected(v2_kind)
    ;   act_class(P, I) -> V = ok(I)
    ;   act_via_link(P, I, F) -> V = ok(F)          % revision 2026-11-15: read on the fixed class
    ;   V = rejected(v3_act)
    ).

act_class(schemaorg, I) :- !, ( I == 'https://schema.org/Action' -> true ; rdf_reachable(I, rdfs:subClassOf, 'https://schema.org/Action') ).
act_class(dpv, I) :- !, P = 'https://w3id.org/dpv/owl#Processing', ( I == P -> true ; rdf_reachable(I, rdfs:subClassOf, P) ).
act_class(P, I) :- fixed_step_class(P, I).

%  S2-8 revision (2026-11-15): the vocabulary's own link from its act class to the
%  proposed class. I is (a subclass of) the link's range, and the link's domain includes
%  the fixed class or an ancestor of it.
act_link(odrl, 'http://www.w3.org/ns/odrl/2/action').
act_link(pplan, 'http://purl.org/net/p-plan#correspondsToStep').

act_via_link(P, I, F) :-
    fixed_step_class(P, F), act_link(P, L),
    rdf(L, rdfs:range, R), ( I == R -> true ; rdf_reachable(I, rdfs:subClassOf, R) ),
    class_or_union_member(L, rdfs:domain, D), ( F == D -> true ; rdf_reachable(F, rdfs:subClassOf, D) ), !.

class_or_union_member(L, Pred, C) :-
    rdf_global_id(Pred, PI), rdf(L, PI, C0),
    ( rdf_is_bnode(C0) -> rdf(C0, owl:unionOf, Lst), rdf_list(Lst, Ms), member(C, Ms) ; C = C0 ).

agent_root('https://schema.org/Person'). agent_root('https://schema.org/Organization').
agent_root('http://www.w3.org/ns/prov#Agent'). agent_root('http://xmlns.com/foaf/0.1/Agent').
agent_root('http://www.w3.org/ns/odrl/2/Party').
agent_root('https://w3id.org/dpv/owl#Entity').   % DPV addendum: DPV's top class for persons and legal entities
agent_class(C) :- agent_root(R), ( C == R -> true ; rdf_reachable(C, rdfs:subClassOf, R) ), !.

ranges(PI, Rs) :-
    findall(R, ( ( rdf(PI, rdfs:range, R0) ; rdf(PI, 'https://schema.org/rangeIncludes', R0) ),
                 ( rdf_is_bnode(R0) -> rdf(R0, owl:unionOf, Lst), rdf_list(Lst, Ms), member(R, Ms) ; R = R0 ) ), Rs0),
    sort(Rs0, Rs).

%! check_prop(+P, +Role, +StepClasses, +Local, -Verdict)  (V1–V5; V6 is per run)
check_prop(P, Role, SCs, L, V) :-
    resolve(P, L, I),
    (   \+ rdf(I, rdf:type, _) -> V = rejected(v1_exists)
    ;   \+ is_property(I) -> V = rejected(v2_kind)
    ;   \+ ( member(C, SCs), attached(P, I, C) ) -> V = rejected(v4_attached)
    ;   \+ authority_role(Role), \+ range_ok(Role, I) -> V = rejected(v5_range)
    ;   authority_role(Role), \+ authority_range(I) -> V = rejected(v7_authority)
    ;   V = ok(I)
    ).

authority_role(authorization). authority_role(decision_authority).

%  V7 (revision 2026-11-15): a declared range, every class of which is the decision's
%  maker (an agent class) or the decision itself (an authority-named class).
authority_range(I) :-
    ranges(I, Rs), Rs \== [],
    forall(member(R, Rs), ( agent_class(R) -> true ; authority_named(R) )).
authority_named(C) :-
    ontology_custody_audit:local(C, L), downcase_atom(L, LL),
    ontology_custody_audit:authority_marker(M), sub_atom(LL, _, _, _, M), !.

range_ok(Role, I) :- party_role(Role), !, ranges(I, Rs), ( Rs == [] -> true ; member(R, Rs), agent_class(R) -> true ).
range_ok(Role, I) :- nonparty_role(Role), !, ranges(I, Rs), \+ ( Rs \== [], forall(member(R, Rs), agent_class(R)) ).
range_ok(_, _).

org_classes(['http://xmlns.com/foaf/0.1/Agent', 'http://www.w3.org/ns/org#Post',
             'http://www.w3.org/ns/org#Membership', 'http://www.w3.org/ns/org#Role']).

%! validate_run(+P, +K, -Rows, -Facts)
%  Rows: prop(P, K, Cell, Local, Verdict, InHand). Facts: the validated override.
validate_run(P, K, Rows, Facts) :-
    reply_cells(P, K, Cells), cells_of(P, Keys),
    findall(Key-Ns, ( member(Key, Keys), ( memberchk(cell(Key, Ns), Cells) -> true ; Ns = [] ) ), KN),
    % step classes first: the role checks attach to the valid ones
    findall(r(class(V), L, Vd), ( member(class(V)-Ns, KN), member(L, Ns), check_class(P, L, Vd) ), CRows),
    (   P == org -> org_classes(SCs)
    ;   findall(I, member(r(_, _, ok(I)), CRows), SCs0), sort(SCs0, SCs)
    ),
    findall(r(role(R), L, Vd), ( member(role(R)-Ns, KN), member(L, Ns), check_prop(P, R, SCs, L, Vd) ), PRows0),
    v6(PRows0, PRows),
    append(CRows, PRows, Rs0),
    findall(prop(P, K, Key, L, Vd, InHand),
            ( member(r(Key, L, Vd), Rs0), hand_cell(P, Key, H), ( memberchk(L, H) -> InHand = hand ; InHand = differs ) ), Rows),
    findall(step_class(V)-Is, ( member(class(V)-_, KN), findall(I, member(r(class(V), _, ok(I)), CRows), Is) ), F1),
    findall(role(R)-Ls, ( member(role(R)-_, KN), findall(L, member(r(role(R), L, ok(_)), PRows), Ls) ), F2),
    append(F1, F2, Facts).

%  V6: one property may not fill two party roles; agent keeps it.
v6(Rows, Out) :- maplist(v6_row(Rows), Rows, Out).
v6_row(Rows, r(role(R), L, ok(I)), r(role(R), L, Vd)) :- party_role(R), R \== agent, !,
    (   member(r(role(R2), L, ok(_)), Rows), party_role(R2), R2 \== R -> Vd = rejected(v6_distinct) ; Vd = ok(I) ).
v6_row(_, Row, Row).

% --- stage validate ---------------------------------------------------------------

validate :-
    profiles(Ps), runs(Rs),
    findall(Row, ( member(P, Ps), member(K, Rs), validate_run(P, K, Rows, _), member(Row, Rows) ), All),
    dir('validation.tsv', VF),
    setup_call_cleanup(open(VF, write, S),
        ( format(S, "profile\trun\tcell\tproposal\tverdict\tvs_hand~n", []),
          forall(member(prop(P, K, C, L, V, H), All), format(S, "~w\t~w\t~w\t~w\t~w\t~w~n", [P, K, C, L, V, H])) ),
        close(S)),
    % cells: proposal sets vs hand
    findall(c(P, K, Key, Ns, H),
            ( member(P, Ps), member(K, Rs), reply_cells(P, K, Cells), cells_of(P, Keys), member(Key, Keys),
              ( memberchk(cell(Key, Ns), Cells) -> true ; Ns = [] ), hand_cell(P, Key, H) ), Cs),
    dir('proposals.tsv', PF),
    setup_call_cleanup(open(PF, write, S2),
        ( format(S2, "profile\trun\tcell\tproposed\thand\texact\tjaccard~n", []),
          forall(member(c(P, K, Key, Ns, H), Cs), ( jacc(Ns, H, J), ( Ns == H -> E = 1 ; E = 0 ),
                 atomic_list_concat(Ns, ',', NA), atomic_list_concat(H, ',', HA),
                 format(S2, "~w\t~w\t~w\t~w\t~w\t~w\t~4f~n", [P, K, Key, NA, HA, E, J]) )) ),
        close(S2)),
    % differing accepted proposals, for the author triage (frozen before consequence)
    findall(P-C-L, member(prop(P, _, C, L, ok(_), differs), All), D0), sort(D0, D),
    dir('differing.tsv', DF),
    setup_call_cleanup(open(DF, write, S3),
        ( format(S3, "profile\tcell\tproposal\thand~n", []),
          forall(member(P-C-L, D), ( hand_cell(P, C, H), atomic_list_concat(H, ',', HA),
                 format(S3, "~w\t~w\t~w\t~w~n", [P, C, L, HA]) )) ),
        close(S3)),
    agreement_md(Ps, Rs, Cs, All).

jacc([], [], 1.0) :- !.
jacc(A, B, J) :- intersection(A, B, I), union(A, B, U), length(I, NI), length(U, NU), J is NI / NU.

agreement_md(Ps, Rs, Cs, All) :-
    dir('agreement.md', F),
    setup_call_cleanup(open(F, write, O),
      ( format(O, "# S2-8 agreement and validity (generated by scripts/work7/s2_8_mappings.pl validate)~n~n", []),
        format(O, "## 1. Agreement with the hand-written mapping (exact cells; mean Jaccard)~n~n| profile | run 1 | run 2 | run 3 |~n|---|---|---|---|~n", []),
        forall(member(P, Ps),
               ( findall(Cell, ( member(K, Rs), agree_cell(Cs, P, K, Cell) ), Cells),
                 atomic_list_concat(Cells, ' | ', Row), format(O, "| ~w | ~w |~n", [P, Row]) )),
        findall(E, ( member(c(_, _, _, Ns, H), Cs), ( Ns == H -> E = 1 ; E = 0 ) ), Es), length(Es, NC), sum_list(Es, NE),
        format(O, "~nOverall: ~w of ~w cells exact.~n", [NE, NC]),
        format(O, "~n### Step classes and role cells that differ (run: proposed / hand)~n~n", []),
        forall(( member(c(P, K, Key, Ns, H), Cs), Ns \== H ),
               ( atomic_list_concat(Ns, ',', NA), atomic_list_concat(H, ',', HA),
                 format(O, "- ~w r~w ~w: `~w` / `~w`~n", [P, K, Key, NA, HA]) )),
        format(O, "~n## 2. Validity (V1–V7)~n~n", []),
        length(All, NAll), aggregate_all(count, member(prop(_, _, _, _, ok(_), _), All), NOk),
        format(O, "~w proposals; ~w pass all checks.~n~n| reason | count | of which differ from hand |~n|---|---|---|~n", [NAll, NOk]),
        forall(member(Rn, [v1_exists, v2_kind, v3_act, v4_attached, v5_range, v6_distinct, v7_authority]),
               ( aggregate_all(count, member(prop(_, _, _, _, rejected(Rn), _), All), N),
                 aggregate_all(count, member(prop(_, _, _, _, rejected(Rn), differs), All), ND),
                 format(O, "| ~w | ~w | ~w |~n", [Rn, N, ND]) )),
        aggregate_all(count, member(prop(_, _, _, _, rejected(_), _), All), NRej),
        aggregate_all(count, member(prop(_, _, _, _, rejected(_), differs), All), NRejD),
        aggregate_all(count, member(prop(_, _, _, _, ok(_), differs), All), NOkD),
        format(O, "~nWorth of the checks: of ~w rejected proposals, ~w differ from the hand mapping. Of ~w accepted, ~w differ (triaged in triage.tsv).~n",
               [NRej, NRejD, NOk, NOkD]),
        format(O, "~n### Rejected proposals~n~n", []),
        forall(member(prop(P, K, C, L, rejected(Rn), H), All), format(O, "- ~w r~w ~w `~w`: ~w (~w)~n", [P, K, C, L, Rn, H])),
        format(O, "~n## 4. Stability (the three runs give the same proposal set)~n~n", []),
        forall(member(P, Ps),
               ( cells_of(P, Keys), length(Keys, NK),
                 aggregate_all(count, ( member(Key, Keys), findall(Ns, member(c(P, _, Key, Ns, _), Cs), [A, A, A]) ), NS),
                 format(O, "- ~w: ~w of ~w cells identical in all three runs~n", [P, NS, NK]) )) ),
      close(O)).

agree_cell(Cs, P, K, Cell) :-
    findall(E-J, ( member(c(P, K, _, Ns, H), Cs), ( Ns == H -> E = 1 ; E = 0 ), jacc(Ns, H, J) ), EJ),
    length(EJ, N), aggregate_all(sum(E), member(E-_, EJ), SE), aggregate_all(sum(J), member(_-J, EJ), SJ),
    MJ is SJ / N, format(atom(Cell), "~w/~w (~2f)", [SE, N, MJ]).

% --- stage consequence ------------------------------------------------------------

role_counts(P, Mode, Counts) :-
    findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds),
    findall(R, ( member(D, Ds), p_gaps(P, Mode, D, G), member(gap(_, R), G) ), Rs0), msort(Rs0, Rs),
    clumped(Rs, Counts).

count_of(R, Counts, N) :- ( memberchk(R-N, Counts) -> true ; N = 0 ).

headline(schemaorg, S, L, [authorization-strict-pos(NS), authorization-lenient-pos(NL)]) :- count_of(authorization, S, NS), count_of(authorization, L, NL).
headline(org, S, L, [decision_authority-strict-pos(NS), decision_authority-lenient-pos(NL)]) :- count_of(decision_authority, S, NS), count_of(decision_authority, L, NL).
headline(provo, S, _, [sender-strict-pos(A), recipient-strict-pos(B)]) :- count_of(sender, S, A), count_of(recipient, S, B).
headline(pplan, S, _, [sender-strict-pos(A), recipient-strict-pos(B)]) :- count_of(sender, S, A), count_of(recipient, S, B).
headline(dpv, S, L, [authorization-strict-pos(NS), authorization-lenient-zero(NL)]) :- count_of(authorization, S, NS), count_of(authorization, L, NL).
headline(odrl, S, L, [authorization-strict-zero(NS), authorization-lenient-zero(NL)]) :- count_of(authorization, S, NS), count_of(authorization, L, NL).

holds(pos(N)) :- N > 0.
holds(zero(N)) :- N =:= 0.

consequence :-
    dir('triage.tsv', TF),
    (   exists_file(TF) -> true ; format("triage.tsv missing: write the author triage first~n"), halt(1) ),
    profiles(Ps), runs(Rs),
    findall(P-Mode-C, ( member(P, Ps), member(Mode, [strict, lenient]), role_counts(P, Mode, C) ), Hand),
    findall(P-K-Mode-C,
            ( member(P, Ps), member(K, Rs), validate_run(P, K, _, Facts),
              member(Mode, [strict, lenient]),
              with_mapping_override(P, Facts, role_counts(P, Mode, C)) ), Model),
    findall(P-H, ( member(P, Ps), nreq(P, H) ), HCov),
    findall(P-K-N, ( member(P, Ps), member(K, Rs), validate_run(P, K, _, Facts),
                     with_mapping_override(P, Facts, nreq(P, N)) ), MCov),
    dir('consequence.tsv', CF),
    setup_call_cleanup(open(CF, write, S),
        ( format(S, "profile\tmapping\tmode\trole\tgaps~n", []),
          forall(( member(P-Mode-C, Hand), member(R-N, C) ), format(S, "~w\thand\t~w\t~w\t~w~n", [P, Mode, R, N])),
          forall(( member(P-K-Mode-C, Model), member(R-N, C) ), format(S, "~w\tmodel_r~w\t~w\t~w\t~w~n", [P, K, Mode, R, N])) ),
        close(S)),
    dir('results.md', RF),
    setup_call_cleanup(open(RF, write, O),
      ( format(O, "# S2-8 consequence (generated by scripts/work7/s2_8_mappings.pl consequence)~n~n", []),
        format(O, "Gaps over the 20 accounting processes, by role: the hand-written mapping against each run's validated model mapping.~n~n", []),
        format(O, "| profile | mode | hand | run 1 | run 2 | run 3 |~n|---|---|---|---|---|---|~n", []),
        forall(( member(P, Ps), member(Mode, [strict, lenient]) ),
               ( memberchk(P-Mode-HC, Hand),
                 findall(Txt, ( member(K, Rs), memberchk(P-K-Mode-MC, Model), counts_txt(MC, Txt) ), Ts),
                 counts_txt(HC, HT), atomic_list_concat(Ts, ' | ', TT),
                 format(O, "| ~w | ~w | ~w | ~w |~n", [P, Mode, HT, TT]) )),
        format(O, "~n## Acceptance 2: the headline gap classes under each run's validated mapping~n~n| profile | check | hand | run 1 | run 2 | run 3 |~n|---|---|---|---|---|---|~n", []),
        forall(member(P, Ps),
               ( memberchk(P-strict-HS, Hand), memberchk(P-lenient-HL, Hand), headline(P, HS, HL, HH),
                 forall(nth1(I, HH, Ro-Mo-HV),
                        ( findall(Cell, ( member(K, Rs), memberchk(P-K-strict-MS, Model), memberchk(P-K-lenient-ML, Model),
                                          headline(P, MS, ML, MH), nth1(I, MH, _-_-MV), verdict_cell(MV, Cell) ), Cells),
                          verdict_cell(HV, HCell), atomic_list_concat(Cells, ' | ', CT0),
                          ( forall(member(K, Rs), covered(P, K, HCov, MCov)) -> CT = CT0
                          ; atomic_list_concat([CT0, ' (coverage short: see below)'], CT) ),
                          format(O, "| ~w | ~w ~w ~w | ~w | ~w |~n", [P, Ro, Mo, HV, HCell, CT]) )) )),
        format(O, "~n## Coverage: requirements evaluated (revision 2026-11-15: a run counts only at the hand mapping's number)~n~n| profile | hand | run 1 | run 2 | run 3 |~n|---|---|---|---|---|~n", []),
        forall(member(P, Ps), ( memberchk(P-H, HCov), findall(N, ( member(K, Rs), memberchk(P-K-N, MCov) ), Ns),
                                atomic_list_concat(Ns, ' | ', NT), format(O, "| ~w | ~w | ~w |~n", [P, H, NT]) )),
        findall(x, ( member(P, Ps), member(K, Rs), memberchk(P-K-strict-MS, Model), memberchk(P-K-lenient-ML, Model),
                     headline(P, MS, ML, MH), member(_-_-MV, MH),
                     once(( \+ holds(MV) ; \+ covered(P, K, HCov, MCov) )) ), Fails),   % one count per cell
        length(Fails, NF),
        ( NF =:= 0 -> format(O, "~n**Acceptance 2 holds: every headline gap class survives in all three runs.**~n", [])
        ; format(O, "~n**Acceptance 2 fails in ~w (profile, run, check) cells: mapping-sensitivity findings, to the human.**~n", [NF]) ) ),
      close(O)),
    read_file_to_string(RF, T, []), write(T).

nreq(P, N) :- findall(D, accounting_domain(D), Ds0), sort(Ds0, Ds),
    aggregate_all(count, ( member(D, Ds), p_requirements(P, D, R), member(_, R) ), N).
covered(P, K, HCov, MCov) :- memberchk(P-H, HCov), memberchk(P-K-N, MCov), N =:= H.

counts_txt(C, T) :- ( C == [] -> T = '0' ; findall(A, ( member(R-N, C), format(atom(A), "~w ~w", [R, N]) ), As), atomic_list_concat(As, ', ', T) ).
verdict_cell(V, C) :- V =.. [_, N], ( holds(V) -> M = ok ; M = 'FAIL' ), format(atom(C), "~w (~w)", [N, M]).

main :-
    current_prolog_flag(argv, A), profiles(Ps),
    forall(member(P, Ps), ( ontology_custody_audit:ensure_profile(P) )),
    (   memberchk(run, A) -> run
    ;   memberchk(validate, A) -> validate, dir('agreement.md', F), read_file_to_string(F, T, []), write(T)
    ;   memberchk(consequence, A) -> consequence
    ;   format("usage: run | validate | consequence~n")
    ).
:- initialization(main, main).

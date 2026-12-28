% report.pl — the analysis report (Phase XVII / R3)
%
% docs/sempl_next_steps.md "Phase XVII", R3. Renders an analyse:analyse/3 report
% as Markdown and as one self-contained HTML file (inline CSS, light/dark, inline
% SVG diagrams from Graphviz). Both are rendered from ONE list of blocks, so they
% cannot disagree. Every finding names its method and evidence in plain language;
% findings confirmed by two methods come first; every proposal carries its stable id.
% Deterministic: the same report term gives byte-identical output.
%
% Exported predicates:
%   report_blocks/3      +Report, +Meta, -Blocks
%   write_reports/4      +Report, +Workspace, +Meta, +OutDir
%   blocks_markdown/2    +Blocks, -String
%   blocks_html/3        +Title, +Blocks, -String

:- module(report, [report_blocks/3, write_reports/4, blocks_markdown/2, blocks_html/3]).
:- use_module('../sempl_paths').

:- use_module(sempl(process_model), [flatten_process_actions/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(process)).
:- use_module(library(readutil)).
:- use_module(library(filesex), [make_directory_path/1, directory_file_path/3]).

% ===========================================================================
% 1. Report -> blocks
% ===========================================================================
%  Meta = meta(AdapterLabel, DiagnosticsList, EventsLabel)
%       | meta(AdapterLabel, DiagnosticsList, EventsLabel,
%              compare(PrevReport, AppliedIds, Rejected))   Rejected = [Id-Note]
%  The second form (a re-analysis after `sempl apply`, R4) adds "Changes since the
%  previous analysis" right after the summary.

report_blocks(Report, meta(A, D, E, compare(Prev, Applied, Rejected)), Blocks) :- !,
    report_blocks(Report, meta(A, D, E), [H1, Summary | Rest]),
    change_blocks(Prev, Report, Applied, Rejected, Change),
    append([[H1, Summary], Change, Rest], Blocks).
report_blocks(analysis(Name, Source, steps(NS), Secs, Props), meta(AdapterL, Diags, EventsL), Blocks) :-
    memberchk(repair(inserted(Bridges), moved(Moved, _), _), Secs),
    memberchk(custody(existence_gaps(EG), access_gaps(AG), order_violations(OV),
                      determinacy(Open, Pairs, Models, L2), unused_objects(UO)), Secs),
    memberchk(analogy(Classes), Secs),
    memberchk(outcomes(surface_by_kind(ByKind), facets(_), observed(Obs)), Secs),
    memberchk(surface(fs(V, S, Q), coverage(H, P, _)), Secs),
    source_label(Source, SrcL),
    length(Props, NP),
    custody_items(EG, AG, OV, UO, CustItems),
    analogy_items(Classes, AnaItems),
    outcome_items(Obs, ObsItems, Confirmed),
    repair_items(Bridges, Moved, RepItems0),
    findall(I, ( member(warning(activity(Act), unmapped(N)), Diags),
                 format(atom(I), 'The event log shows "~w" (~w event(s)), which matches no step of the process: a candidate missing step. [event log]', [Act, N]) ),
            LogItems),
    append(RepItems0, LogItems, RepItems),
    length(CustItems, NC), length(AnaItems, NA), length(ObsItems, NO), length(RepItems, NR),
    format(atom(Summary),
           '~w steps read from ~w. Findings: custody ~w, analogy ~w, outcome symmetry ~w, repair ~w. ~w proposal(s) to review. Language model: ~w. Event log: ~w.',
           [NS, SrcL, NC, NA, NO, NR, NP, AdapterL, EventsL]),
    ( Confirmed == [] -> ConfBlock = [p('No finding is confirmed by two methods in this run.')]
    ; ConfBlock = [ul(Confirmed)] ),
    surface_rows(ByKind, KindRows),
    fmt_models(Models, L2, MS),
    format(atom(SurfP),
           'The process handles ~w of ~w possible failure outcomes the engine knows for its steps (core V = ~w, surface S = ~w, Q = ~2f). Its declared order leaves ~w of ~w step pairs open (~w).',
           [H, P, V, S, Q, Open, Pairs, MS]),
    proposal_rows(Props, PropRows),
    diag_items(Diags, DiagItems),
    Blocks0 = [
        h1(Title),
        p(Summary),
        h2('Confirmed by two methods'), ConfBlock,
        h2('Custody — who holds what, and when'), items_or_none(CustItems),
        h2('Analogy — what similar processes have'), items_or_none(AnaItems),
        h2('Outcome symmetry — what else can happen'), items_or_none(ObsItems),
        p(SurfP),
        table(['Condition kind', 'Unhandled outcomes'], KindRows),
        h2('Missing steps'), items_or_none(RepItems),
        h2('Diagrams'),
        p('Left to right in the listed order; branches as listed. Steps named in an order finding are outlined.'),
        diagram(listed),
        h2('Proposals'),
        p('Nothing is changed until a person accepts a proposal. Ids are stable across runs.'),
        table(['Id', 'Kind', 'What and why'], PropRows),
        h2('Intake notes'), items_or_none(DiagItems),
        h2('How this was produced'),
        p('SEMPL, read-only and deterministic for a given input and language-model setting. The process library and its ontology are not modified. Methods: custody (L3 lifecycle and custody rules), analogy (the class-generic control audit), outcome symmetry (the outcome registry first, a language model only when the registry cannot explain an observation).')
    ],
    format(atom(Title), 'SEMPL analysis — ~w', [Name]),
    expand_blocks(Blocks0, Blocks).

%  items_or_none/1 and nested lists are authoring shorthands; expand them so the
%  renderers only ever see h1/h2/p/ul/table/diagram.
expand_blocks(Bs0, Bs) :-
    phrase(expand_all(Bs0), Bs).
expand_all([]) --> [].
expand_all([B | Bs]) --> expand_one(B), expand_all(Bs).
expand_one(L) --> { is_list(L) }, !, expand_all(L).
expand_one(items_or_none([])) --> !, [p('Nothing found.')].
expand_one(items_or_none(Is)) --> !, [ul(Is)].
expand_one(B) --> [B].

%  Before/after: proposals resolved and new, steps added, and the headline numbers.
change_blocks(Prev, Now, Applied, Rejected, [h2('Changes since the previous analysis'), p(Intro), ul(Items),
                                    table(['Measure', 'Before', 'After'], Rows)]) :-
    Prev = analysis(_, _, steps(N0), S0, P0), Now = analysis(_, _, steps(N1), S1, P1),
    findall(I, member(proposed_amendment(I, _, _, _), P0), I0),
    findall(I, member(proposed_amendment(I, _, _, _), P1), I1),
    subtract(I0, I1, Resolved), subtract(I1, I0, New),
    memberchk(repair(_, _, order(O0, _)), S0), memberchk(repair(_, _, order(O1, _)), S1),
    subtract(O1, O0, Added),
    length(Applied, NA),
    format(atom(Intro), '~w accepted proposal(s) were applied to the previous version; this report analyses the result.', [NA]),
    findall(T, ( member(I, Resolved),
                 ( memberchk(I, Applied) -> W = 'applied and no longer proposed'
                 ; W = 'no longer proposed (resolved as a side effect)' ),
                 format(atom(T), 'Resolved: ~w — ~w.', [I, W]) ), T1),
    findall(T, ( member(I, Applied), memberchk(I, I1),
                 format(atom(T), 'Still proposed after applying: ~w — the change did not remove the finding.', [I]) ), T2),
    findall(T, ( member(I, New), format(atom(T), 'New: ~w.', [I]) ), T3a),
    findall(T, ( member(I-Note, Rejected), memberchk(I, I1),
                 ( Note == '' -> format(atom(T), 'Still proposed, rejected in the previous review: ~w.', [I])
                 ; format(atom(T), 'Still proposed, rejected in the previous review: ~w (note: ~w).', [I, Note]) ) ), T3b),
    append(T3a, T3b, T3),
    ( Added == [] -> T4 = [] ; atomic_list_concat(Added, ', ', AS), format(atom(T4a), 'Steps added: ~w.', [AS]), T4 = [T4a] ),
    append([T1, T2, T3, T4], Items0),
    ( Items0 == [] -> Items = ['No finding changed.'] ; Items = Items0 ),
    measure(S0, P0, N0, M0), measure(S1, P1, N1, M1),
    findall([L, B, A], ( nth1(K, M0, L-B), nth1(K, M1, L-A) ), Rows).

measure(Secs, Props, NS, ['Steps'-NS, 'Proposals'-NP, 'Order findings'-NO, 'Existence gaps'-NE,
                          'Access gaps'-NAc, 'Failure outcomes handled'-HP, 'Surface Q'-QA]) :-
    length(Props, NP),
    memberchk(custody(existence_gaps(EG), access_gaps(AG), order_violations(OV), _, _), Secs),
    length(OV, NO), length(EG, NE), length(AG, NAc),
    memberchk(surface(fs(_, _, Q), coverage(H, P, _)), Secs),
    format(atom(HP), '~w of ~w', [H, P]), format(atom(QA), '~2f', [Q]).

source_label(table(F), L) :- !, format(atom(L), 'a step table (~w)', [F]).
source_label(bpmn(F), L) :- !, format(atom(L), 'a BPMN model (~w)', [F]).
source_label(text(F), L) :- !, format(atom(L), 'a written procedure (~w, translated by a language model)', [F]).
source_label(workspace(F), L) :- !, format(atom(L), 'a saved SEMPL workspace (~w)', [F]).
source_label(applied(Src, Dir, Ids), L) :- !,
    source_label(Src, SL), length(Ids, N),
    format(atom(L), '~w, with ~w accepted proposal(s) from ~w applied', [SL, N, Dir]).
source_label(X, L) :- format(atom(L), '~w', [X]).

custody_items(EG, AG, OV, UO, Items) :-
    findall(I, ( member(c(B, A, Src), OV), rule_text(Src, RT),
                 format(atom(I), 'Order: step ~w is listed before ~w, but ~w — ~w must come first. [custody, ~w]',
                        [A, B, RT, B, Src]) ), I1),
    findall(I, ( member(existence_gap(Id, O, _, Note), EG),
                 format(atom(I), 'Step ~w uses ~w, which nothing in the process creates or brings in (~w). [custody, existence]',
                        [Id, O, Note]) ), I2),
    findall(I, ( member(access_gap(Id, Actor, O, held_by(Hd), _), AG),
                 format(atom(I), 'Step ~w: ~w acts on ~w, but ~w holds it and never hands it over. [custody, access]',
                        [Id, Actor, O, Hd]) ), I3),
    findall(I, ( member(O-Id, UO),
                 format(atom(I), 'Step ~w creates ~w, and no later step uses it (preview check). [custody, unused object]',
                        [Id, O]) ), I4),
    append([I1, I2, I3, I4], Items).

rule_text(custody_before_use, 'an actor must hold an object before using it').
rule_text(custody_handover, 'a hand-over is sent before it is received').
rule_text(creation_before_use, 'an object must be created before it is used').
rule_text(step_precedes, 'a declared step order says so').
rule_text(object_sequence, 'a declared object order says so').

analogy_items(Classes, Items) :-
    findall(I, ( member(class(C, slot(Slot), gaps(Gaps)), Classes), member(missing(V, Sibs), Gaps),
                 atomic_list_concat(Sibs, ', ', SA), length(Sibs, SN),
                 format(atom(I), 'As a ~w process, it has no `~w` step, which ~w similar processes in the library have (~w). Compared in the place of ~w. [analogy]',
                        [C, V, SN, SA, Slot]) ), Items0),
    findall(I, ( member(class(C, _, gaps([])), Classes),
                 format(atom(I), 'It also fits the ~w class, and has every control that class shares. [analogy]', [C]) ), Items1),
    append(Items0, Items1, Items).

outcome_items(none, [], []) :- !.
outcome_items(outcome_report(_, _, Findings, fe(F0, _, _), fe(F1, _, _)), Items, Confirmed) :-
    findall(I, ( member(finding(Step, Obj, St, N, Class, Dec, Prec), Findings),
                 outcome_text(Step, Obj, St, N, Class, Dec, Prec, I) ), Items0),
    format(atom(FI), 'Outcome free energy over the event log: ~w before, ~w after absorbing the adopted conditions.', [F0, F1]),
    append(Items0, [FI], Items),
    findall(I, ( member(finding(Step, _, St, _, new_symmetry(_), adopted(C), precedent(Ds)), Findings),
                 atomic_list_concat(Ds, ', ', DA),
                 format(atom(I), 'Step ~w, outcome ~w: condition ~w named by outcome symmetry and already handled by similar processes (~w) — outcome symmetry and analogy agree.',
                        [Step, St, C, DA]) ), Confirmed).

outcome_text(Step, Obj, St, N, new_symmetry(outcome(_, C, H, Prov)), adopted(_), Prec, I) :- !,
    prov_text(Prov, PT), prec_text(Prec, RT),
    format(atom(I), 'Step ~w left ~w as ~w in ~w case(s). This is the same step under a condition the process does not state: ~w. Proposal: check ~w before the step and handle ~w by ~w. [outcome symmetry, ~w; ~w]',
           [Step, Obj, St, N, C, C, St, H, PT, RT]).
outcome_text(Step, Obj, St, N, new_symmetry(outcome(_, C, _, Prov)), not_adopted(Why), _, I) :- !,
    prov_text(Prov, PT),
    format(atom(I), 'Step ~w left ~w as ~w in ~w case(s); the condition would be ~w, but this is not enough evidence to add a branch (~q). [outcome symmetry, ~w]',
           [Step, Obj, St, N, C, Why, PT]).
outcome_text(Step, Obj, St, N, anomaly(Why), _, _, I) :- !,
    format(atom(I), 'Step ~w left ~w as ~w in ~w case(s), and nothing the engine knows about this kind of step explains it (~w). Passed to assumption review rather than turned into a branch. [outcome symmetry, anomaly]',
           [Step, Obj, St, N, Why]).

prov_text(registry, 'from the generic outcome registry') :- !.
prov_text(llm, 'outcome named by a language model') :- !.
prov_text(matched(M, Canon, Src), T) :- !,
    prov_text(Src, ST),
    format(atom(T), 'observed name matched to ~w (~w match), ~w', [Canon, M, ST]).
prov_text(X, T) :- format(atom(T), '~w', [X]).

prec_text(sibling_free, 'no similar process in the library handles it') :- !.
prec_text(precedent(Ds), T) :- !, atomic_list_concat(Ds, ', ', DA), format(atom(T), 'handled in ~w', [DA]).
prec_text(_, '').

repair_items(Bridges, Moved, Items) :-
    findall(I, ( member(action(Id, V, A, _, O, X, _), Bridges),
                 format(atom(I), 'The engine had to add ~w: ~w ~w ~w (counterpart ~w) for the process to hold together. [repair]',
                        [Id, A, V, O, X]) ), I1),
    (   Moved > 0
    ->  format(atom(M), 'The engine would order ~w pair(s) of steps differently from the listed order. [repair]', [Moved]),
        append(I1, [M], Items)
    ;   Items = I1
    ).

surface_rows(ByKind, Rows) :-
    findall([K, N], member(K-N, ByKind), Rows).

fmt_models(exact(1), _, 'it is fully determined') :- !.
fmt_models(exact(C), L, S) :- !, format(atom(S), '~w possible orders, ~2f bits', [C, L]).
fmt_models(_, _, 'too many possible orders to count exactly').

proposal_rows(Props, Rows) :-
    findall([Id, K, Why], ( member(proposed_amendment(Id, K, _, provenance(_, _, Why)), Props) ), Rows0),
    findall([Id, K, Why], ( member(proposed_amendment(Id, K, _, provenance(_, _, Why, _)), Props) ), Rows1),
    append(Rows0, Rows1, Rows).

diag_items(Diags, Items) :-
    findall(I, ( member(D, Diags), \+ D = warning(activity(_), _), once(diag_text(D, I)) ), Items).

diag_text(warning(row(N), column(C), mapped_synonym(S, V)), I) :- !,
    format(atom(I), 'Row ~w, column ~w: "~w" read as the registered verb "~w".', [N, C, S, V]).
diag_text(warning(element(E), mapped_synonym(S, V)), I) :- !,
    format(atom(I), 'Task ~w: "~w" read as the registered verb "~w".', [E, S, V]).
diag_text(warning(element(G), branch(Name, labels(Ls))), I) :- !,
    atomic_list_concat(Ls, ', ', LA),
    format(atom(I), 'Gateway ~w "~w" read as a choice between: ~w (the first is the main path).', [G, Name, LA]).
diag_text(warning(element(E), unmapped(Kind)), I) :- !,
    format(atom(I), 'Element ~w (~w) has no mapping and was not used.', [E, Kind]).
diag_text(warning(step(N), mapped_synonym(S, V)), I) :- !,
    format(atom(I), 'Step ~w: "~w" read as the registered verb "~w".', [N, S, V]).
diag_text(D, I) :- format(atom(I), '~q', [D]).

% ===========================================================================
% 2. Blocks -> Markdown
% ===========================================================================

blocks_markdown(Blocks, MD) :-
    with_output_to(string(MD), forall(member(B, Blocks), md_block(B))).

md_block(h1(T)) :- format('# ~w~n~n', [T]).
md_block(h2(T)) :- format('## ~w~n~n', [T]).
md_block(p(T)) :- format('~w~n~n', [T]).
md_block(ul(Is)) :- forall(member(I, Is), format('- ~w~n', [I])), nl.
md_block(table(H, Rows)) :-
    atomic_list_concat(H, ' | ', HS), format('| ~w |~n', [HS]),
    findall('---', member(_, H), Ds), atomic_list_concat(Ds, ' | ', DS), format('| ~w |~n', [DS]),
    forall(member(R, Rows), ( maplist(md_cell, R, R1), atomic_list_concat(R1, ' | ', RS), format('| ~w |~n', [RS]) )),
    nl.
md_block(diagram(listed)) :- format('![Process as listed](process_listed.svg)~n~n').
md_cell(C, A) :- format(atom(A0), '~w', [C]), atomic_list_concat(Ps, '|', A0), atomic_list_concat(Ps, '\\|', A).

% ===========================================================================
% 3. Blocks -> HTML (self-contained)
% ===========================================================================

blocks_html(Title, Blocks, HTML) :- blocks_html(Title, Blocks, '', HTML).

blocks_html(Title, Blocks, Svg, HTML) :-
    with_output_to(string(Body), forall(member(B, Blocks), html_block(B, Svg))),
    css(CSS),
    html_escape(Title, T),
    format(string(HTML),
'<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1">\n<title>~w</title>\n<style>~w</style>\n</head>\n<body>\n<main>\n~w</main>\n</body>\n</html>\n',
           [T, CSS, Body]).

html_block(h1(T), _) :- html_escape(T, E), format('<h1>~w</h1>~n', [E]).
html_block(h2(T), _) :- html_escape(T, E), format('<h2>~w</h2>~n', [E]).
html_block(p(T), _) :- html_escape(T, E), format('<p>~w</p>~n', [E]).
html_block(ul(Is), _) :-
    format('<ul>~n'),
    forall(member(I, Is), ( html_item(I, E), format('<li>~w</li>~n', [E]) )),
    format('</ul>~n').
html_block(table(H, Rows), _) :-
    format('<div class="tw"><table>~n<thead><tr>'),
    forall(member(C, H), ( html_escape(C, E), format('<th>~w</th>', [E]) )),
    format('</tr></thead>~n<tbody>~n'),
    forall(member(R, Rows), ( format('<tr>'),
                              forall(member(C, R), ( format(atom(CA), '~w', [C]), html_escape(CA, E), format('<td>~w</td>', [E]) )),
                              format('</tr>~n') )),
    format('</tbody></table></div>~n').
html_block(diagram(listed), Svg) :-
    (   Svg == '' -> format('<p class="muted">Diagram not available (Graphviz <code>dot</code> not found).</p>~n')
    ;   format('<figure class="dia">~w</figure>~n', [Svg])
    ).

%  A list item: the trailing "[method, ...]" becomes a tag.
html_item(I, E) :-
    (   sub_atom(I, B, _, 0, Tag0), sub_atom(Tag0, 0, 1, _, '['), sub_atom(I, _, 1, 0, ']'),
        \+ ( sub_atom(Tag0, 1, _, 0, Rest), sub_atom(Rest, _, _, _, '[') )
    ->  sub_atom(I, 0, B, _, Text0), sub_atom(Tag0, 1, _, 1, Tag),
        html_escape(Text0, T), html_escape(Tag, G),
        format(atom(E), '~w<span class="tag">~w</span>', [T, G])
    ;   html_escape(I, E)
    ).

html_escape(In, Out) :-
    format(atom(A), '~w', [In]),
    atom_codes(A, Cs), phrase(esc(Cs), Os), atom_codes(Out, Os).
esc([]) --> [].
esc([C | Cs]) --> esc1(C), esc(Cs).
esc1(0'<) --> !, "&lt;".
esc1(0'>) --> !, "&gt;".
esc1(0'&) --> !, "&amp;".
esc1(0'") --> !, "&quot;".
esc1(C) --> [C].

css(
':root{--bg:#fbfaf7;--fg:#1f2328;--muted:#5b6370;--rule:#e3e0d8;--accent:#2f5d8a;--tag-bg:#eef2f6;--tag-fg:#2f5d8a;--card:#ffffff}\c
@media (prefers-color-scheme: dark){:root:not([data-theme="light"]){--bg:#15171a;--fg:#e7e9ec;--muted:#a3abb6;--rule:#2b3036;--accent:#8ab4e0;--tag-bg:#22303d;--tag-fg:#a9cbee;--card:#1b1e22}}\c
:root[data-theme="dark"]{--bg:#15171a;--fg:#e7e9ec;--muted:#a3abb6;--rule:#2b3036;--accent:#8ab4e0;--tag-bg:#22303d;--tag-fg:#a9cbee;--card:#1b1e22}\c
*{box-sizing:border-box}html{-webkit-text-size-adjust:100%}\c
body{margin:0;background:var(--bg);color:var(--fg);font:16px/1.55 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Helvetica,Arial,sans-serif}\c
main{max-width:52rem;margin:0 auto;padding:2rem 16px 4rem}\c
h1{font-size:1.6rem;line-height:1.25;margin:0 0 1rem}\c
h2{font-size:1.15rem;margin:2.2rem 0 .6rem;padding-top:.6rem;border-top:1px solid var(--rule)}\c
p{margin:.5rem 0 1rem}.muted{color:var(--muted)}\c
ul{padding-left:1.2rem;margin:.4rem 0 1rem}li{margin:.45rem 0}\c
.tag{display:inline-block;margin-left:.5rem;padding:0 .45rem;border-radius:4px;background:var(--tag-bg);color:var(--tag-fg);font-size:.78rem;white-space:nowrap}\c
.tw{overflow-x:auto;margin:.5rem 0 1rem}table{border-collapse:collapse;width:100%;font-size:.92rem}\c
th,td{text-align:left;vertical-align:top;padding:.45rem .6rem;border-bottom:1px solid var(--rule)}th{color:var(--muted);font-weight:600}\c
td:first-child{font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:.82rem;word-break:break-all}\c
figure.dia{margin:1rem 0;overflow-x:auto;background:var(--card);border:1px solid var(--rule);border-radius:6px;padding:.5rem}\c
figure.dia svg{max-width:none;height:auto}code{font-family:ui-monospace,SFMono-Regular,Menlo,monospace}').

% ===========================================================================
% 4. Diagram (Graphviz) and files
% ===========================================================================

process_dot(Structured, Highlight, DOT) :-
    with_output_to(string(DOT), (
        format('digraph process {~n  rankdir=LR; bgcolor="transparent";~n'),
        format('  node [shape=box, style="rounded", fontname="Helvetica", fontsize=10, color="#5b6370", fontcolor="#5b6370"];~n'),
        format('  edge [color="#8a919c", fontname="Helvetica", fontsize=9, fontcolor="#8a919c"];~n'),
        dot_seq(Structured, start, Highlight, _),
        format('}~n') )).

dot_node(action(Id, V, A, _, O, _, _), Highlight) :-
    ( memberchk(Id, Highlight) -> Extra = ', color="#c0392b", penwidth=2' ; Extra = '' ),
    format('  "~w" [label="~w\\n~w ~w\\n(~w)"~w];~n', [Id, Id, V, O, A, Extra]).

dot_seq([], Prev, _, Prev).
dot_seq([X | Xs], Prev, H, Last) :-
    (   X = action(Id, _, _, _, _, _, _)
    ->  dot_node(X, H),
        ( Prev == start -> true ; format('  "~w" -> "~w";~n', [Prev, Id]) ),
        dot_seq(Xs, Id, H, Last)
    ;   X = exclusive_branch(G, Arms)
    ->  format('  "~w" [shape=diamond, label="", width=.3, height=.3];~n', [G]),
        ( Prev == start -> true ; format('  "~w" -> "~w";~n', [Prev, G]) ),
        atom_concat(G, '_join', J),
        format('  "~w" [shape=point, width=.06];~n', [J]),
        forall(member(arm(L, As), Arms),
               (   As = [action(F, _, _, _, _, _, _) | _]
               ->  format('  "~w" -> "~w" [label="~w"];~n', [G, F, L]),
                   dot_seq(As, start, H, ArmLast),
                   format('  "~w" -> "~w";~n', [ArmLast, J])
               ;   format('  "~w" -> "~w" [label="~w"];~n', [G, J, L])
               )),
        dot_seq(Xs, J, H, Last)
    ;   dot_seq(Xs, Prev, H, Last)
    ).

dot_to_svg(DOT, SVG) :-
    catch(( process_create(path(dot), ['-Tsvg'], [stdin(pipe(In)), stdout(pipe(Out)), process(Pid)]),
            write(In, DOT), close(In),
            read_string(Out, _, SVG0), close(Out),
            process_wait(Pid, exit(0)) ),
          _, fail),
    (   sub_string(SVG0, B, _, _, "<svg") -> sub_string(SVG0, B, _, 0, SVG) ; SVG = SVG0 ).

%! write_reports(+Report, +Workspace, +Meta, +OutDir) is det.
%  Writes report.md, report.html, process_listed.dot/.svg, proposals.pl, analysis.pl.
write_reports(Report, W, Meta, OutDir) :- once(write_reports_(Report, W, Meta, OutDir)).

write_reports_(Report, W, Meta, OutDir) :-
    W = workspace(_, Structured, _),
    make_directory_path(OutDir),
    report_blocks(Report, Meta, Blocks),
    Report = analysis(_, _, _, Secs, Props),
    memberchk(custody(_, _, order_violations(OV), _, _), Secs),
    findall(I, ( member(c(A, B, _), OV), member(I, [A, B]) ), H0), sort(H0, H),
    process_dot(Structured, H, DOT),
    out(OutDir, 'process_listed.dot', DOTF), write_file(DOTF, DOT),
    (   dot_to_svg(DOT, SVG)
    ->  out(OutDir, 'process_listed.svg', SVGF), write_file(SVGF, SVG), Svg = SVG
    ;   Svg = ''
    ),
    blocks_markdown(Blocks, MD), out(OutDir, 'report.md', MDF), write_file(MDF, MD),
    Blocks = [h1(Title) | _],
    blocks_html(Title, Blocks, Svg, HTML), out(OutDir, 'report.html', HF), write_file(HF, HTML),
    out(OutDir, 'proposals.pl', PF),
    with_output_to(string(PS), forall(member(P, Props), format('~q.~n', [P]))),
    write_file(PF, PS),
    out(OutDir, 'analysis.pl', AF),
    with_output_to(string(AS), format('~q.~n', [Report])),
    write_file(AF, AS),
    % The analysed process itself, for the review workflow (R4) and export (R5).
    out(OutDir, 'workspace.pl', WF),
    with_output_to(string(WS), format('~q.~n', [W])),
    write_file(WF, WS).

out(Dir, Name, F) :- directory_file_path(Dir, Name, F).
write_file(F, S) :- once(setup_call_cleanup(open(F, write, St, [encoding(utf8)]), write(St, S), close(St))).

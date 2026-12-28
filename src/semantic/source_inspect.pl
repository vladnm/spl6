% source_inspect.pl — source-structure introspection (Phase III / FE-2)
%
% The companion to the engine_source self-model. Where engine_source models the
% engine's module load graph as a process the engine ORDERS, this module reads
% the ACTUAL source files and audits their static structure for code-level gaps,
% then routes verified findings to the human-gated amendment queue — exactly the
% self-maintenance discipline the ontology-level tooling already uses, lifted to
% the source-structure level.
%
% It detects two kinds of real, valuable code-structure gap:
%
%   * module_cycle(Members)   — a set of modules that import one another in a
%     cycle (a hidden mutual coupling; no valid load ORDER satisfies it). The
%     real src/ has one: process_model -> process_ontology ->
%     process_library_registry -> process_model.
%   * missing_export(Target, Pred/Arity, ImportedBy) — a module imports a
%     specific predicate from Target that Target does not export (a broken /
%     stale cross-module dependency).
%
% Findings are surfaced as proposed_amendment/4 terms of a new `source_structure`
% kind and appended (idempotently) to the human-review queue. The module ASSERTS
% NOTHING into the live system and only READS source files — it is a pure,
% deterministic audit.
%
% Exported predicates:
%   source_model/2            +Dir, -Infos          (parse all *.pl in Dir)
%   module_dependency/3       +Infos, ?Module, ?Dep
%   module_cycles/2           +Infos, -Cycles       (sorted, nontrivial SCCs)
%   missing_exports/2         +Infos, -Gaps         (import with no matching export)
%   source_structure_gaps/2   +Dir, -Gaps           (cycles + missing exports)
%   candidate_source_amendment/2  +Dir, -Amendment  (proposed_amendment/4)
%   write_source_amendments/1     +Dir              (append to the default queue)
%   write_source_amendments/2     +Dir, +File       (append to File; idempotent)
%   print_source_report/0                            (audit the real src/)
%   print_source_report/1     +Dir
%   default_source_dir/1      -Dir                   (the real src/ directory)

:- module(source_inspect, [
    source_model/2,
    module_dependency/3,
    module_cycles/2,
    missing_exports/2,
    source_structure_gaps/2,
    candidate_source_amendment/2,
    write_source_amendments/1,
    write_source_amendments/2,
    print_source_report/0,
    print_source_report/1,
    default_source_dir/1
]).
:- use_module('../sempl_paths').

:- use_module(library(lists)).
:- use_module(library(apply)).

% The real src/ directory (its modules sit in one subdirectory per layer).
source_inspect_dir(Dir) :- sempl_path(src, Dir).

%! default_source_dir(-Dir) is det.
default_source_dir(Dir) :- source_inspect_dir(Dir).

% ---------------------------------------------------------------------------
% Parsing: read module/use_module directives out of each *.pl file.
%
% module_info(Module, File, Exports, Deps, Imports)
%   Module  : the module atom (file basename if no :- module/2)
%   Exports : list of Name/Arity the module exports
%   Deps    : set of dependency module atoms (use_module targets, basenames)
%   Imports : list of import(TargetModule, [Name/Arity, ...]) for use_module
%             directives that carry an explicit import list
% ---------------------------------------------------------------------------

%! source_model(+Dir, -Infos:list) is det.
source_model(Dir, Infos) :-
    source_files(Dir, Files),
    maplist(parse_module_file, Files, Infos0),
    exclude(==(none), Infos0, Infos).

source_files(Dir, Files) :-
    atom_concat(Dir, '/*.pl', P1), atom_concat(Dir, '/*/*.pl', P2),
    expand_file_name(P1, Fs1), expand_file_name(P2, Fs2), append(Fs1, Fs2, Files0),
    sort(Files0, Files).

%! parse_module_file(+File, -Info) is det.  Info = none if not a module file.
parse_module_file(File, Info) :-
    catch(read_file_directives(File, Directives), _, Directives = []),
    ( member(module(Module, Exports), Directives)
    ->  findall(Dep,   ( member(D, Directives), use_module_target(D, Dep) ), Deps0),
        sort(Deps0, Deps),
        findall(import(T, Ps), ( member(D, Directives), use_module_imports(D, T, Ps) ), Imports),
        Info = module_info(Module, File, Exports, Deps, Imports)
    ;   Info = none ).

%! read_file_directives(+File, -Directives:list) is det.
%  The argument terms of every `:- Directive` in the file. Non-directive clauses
%  are ignored; a malformed term is skipped rather than aborting the scan.
read_file_directives(File, Directives) :-
    setup_call_cleanup(
        open(File, read, S),
        read_directives_loop(S, Directives),
        close(S)).

read_directives_loop(S, Directives) :-
    catch(read_term(S, Term, []), _, Term = read_error),
    ( Term == end_of_file
    ->  Directives = []
    ;   ( Term = (:- Body) -> Directives = [Body|Rest] ; Directives = Rest ),
        read_directives_loop(S, Rest) ).

%! use_module_target(+Directive, -Dep) is nondet.  Dep = dependency basename.
use_module_target(use_module(Spec), Dep)    :- spec_module(Spec, Dep).
use_module_target(use_module(Spec, _), Dep) :- spec_module(Spec, Dep).

%! use_module_imports(+Directive, -Target, -Preds) is nondet.
use_module_imports(use_module(Spec, Preds), Target, Preds) :-
    is_list(Preds), spec_module(Spec, Target).

%! spec_module(+Spec, -Module) is semidet.  Basename of a use_module target,
%  skipping library(...) and other non-file specs.
spec_module(library(_), _) :- !, fail.
spec_module(sempl(Module), Module) :- !, atom(Module).
spec_module(sempl_data(Module), Module) :- !, atom(Module).
spec_module(Spec, Module) :-
    atom(Spec),
    file_base_name(Spec, Base),
    ( atom_concat(Module, '.pl', Base) -> true ; Module = Base ).

% ---------------------------------------------------------------------------
% Dependency graph + cycle detection
% ---------------------------------------------------------------------------

%! module_dependency(+Infos, ?Module, ?Dep) is nondet.
%  An edge Module -> Dep where BOTH are modules present in Infos (intra-scan).
module_dependency(Infos, Module, Dep) :-
    member(module_info(Module, _, _, Deps, _), Infos),
    member(Dep, Deps),
    Dep \== Module,
    memberchk(module_info(Dep, _, _, _, _), Infos).

%! module_cycles(+Infos, -Cycles:list) is det.
%  Cycles = sorted list of sorted member-lists, one per nontrivial strongly
%  connected component (size >= 2) of the intra-scan dependency graph.
module_cycles(Infos, Cycles) :-
    findall(M, member(module_info(M, _, _, _, _), Infos), Nodes),
    findall(A-B, module_dependency(Infos, A, B), Edges),
    findall(SCC,
            ( member(N, Nodes),
              scc_of(N, Edges, SCC),
              SCC = [_,_|_] ),          % nontrivial only
            SCCs0),
    sort(SCCs0, Cycles).

%! scc_of(+Node, +Edges, -SCC) is det.
%  Sorted set of nodes mutually reachable with Node (including Node itself when
%  it participates in a cycle).
scc_of(Node, Edges, SCC) :-
    findall(M, ( ( M = Node ; member(_-M, Edges) ),
                 M \== Node, mutually_reachable(Edges, Node, M) ), Ms0),
    ( Ms0 == [] -> SCC = [Node] ; sort([Node|Ms0], SCC) ).

mutually_reachable(Edges, A, B) :-
    reachable(Edges, A, B), reachable(Edges, B, A).

reachable(Edges, A, B) :- reachable_(Edges, A, B, [A]).
reachable_(Edges, A, B, _)   :- member(A-B, Edges).
reachable_(Edges, A, B, Vis) :-
    member(A-C, Edges), C \== B, \+ memberchk(C, Vis),
    reachable_(Edges, C, B, [C|Vis]).

% ---------------------------------------------------------------------------
% Missing-export detection
% ---------------------------------------------------------------------------

%! missing_exports(+Infos, -Gaps:list) is det.
%  Gaps = sorted list of missing_export(Target, Pred/Arity, ImportedBy): a module
%  imports Pred/Arity from Target, Target is in the scan, but does not export it.
missing_exports(Infos, Gaps) :-
    findall(missing_export(Target, PA, Importer),
            ( member(module_info(Importer, _, _, _, Imports), Infos),
              member(import(Target, Preds), Imports),
              member(module_info(Target, _, TExports, _, _), Infos),
              member(PA, Preds),
              PA = _/_,
              \+ memberchk(PA, TExports) ),
            Gaps0),
    sort(Gaps0, Gaps).

% ---------------------------------------------------------------------------
% Unified gaps + amendment generation (human-gated, asserts nothing)
% ---------------------------------------------------------------------------

%! source_structure_gaps(+Dir, -Gaps:list) is det.
source_structure_gaps(Dir, Gaps) :-
    source_model(Dir, Infos),
    module_cycles(Infos, Cycles),
    missing_exports(Infos, Missing),
    findall(module_cycle(C), member(C, Cycles), CycleGaps),
    append(CycleGaps, Missing, Gaps).

%! candidate_source_amendment(+Dir, -Amendment) is nondet.
%  proposed_amendment(Id, source_structure, Proposal, provenance(source_inspect, Gap, Just)).
%  Proposal is the suggested FIX; the provenance Evidence carries the raw gap.
candidate_source_amendment(Dir, proposed_amendment(Id, source_structure, Proposal, provenance(source_inspect, Gap, Justification))) :-
    source_structure_gaps(Dir, Gaps),
    member(Gap, Gaps),
    gap_amendment(Gap, Id, Proposal, Justification).

gap_amendment(module_cycle(Members), Id, break_module_cycle(Members), Justification) :-
    atomic_list_concat(Members, '__', MembersAtom),
    atom_concat('ss__cycle__', MembersAtom, Id),
    atomic_list_concat(Members, ', ', Pretty),
    format(atom(Justification),
           'Break the module import cycle among [~w]: introduce an interface module or move shared predicates so the dependency graph is acyclic.',
           [Pretty]).
gap_amendment(missing_export(Target, Name/Arity, Importer), Id, add_export(Target, Name/Arity), Justification) :-
    atomic_list_concat([ss__export, Target, Name, Arity], '__', Id),
    format(atom(Justification),
           'Module ~w imports ~w/~w from ~w, which does not export it: add :- module(~w, [..., ~w/~w]) or correct the import.',
           [Importer, Name, Arity, Target, Target, Name, Arity]).

% ---------------------------------------------------------------------------
% Writer — idempotent append to the human-review queue.
% ---------------------------------------------------------------------------

%! write_source_amendments(+Dir) is det.  Append to the default queue file.
write_source_amendments(Dir) :-
    default_queue_file(File),
    write_source_amendments(Dir, File).

default_queue_file(File) :-
    source_inspect_dir(SrcDir),
    atom_concat(SrcDir, '/../data/proposed_amendments.pl', File).

%! write_source_amendments(+Dir, +File) is det.
%  Append every candidate source-structure amendment not already present (by Id).
%  Asserts nothing into the live system; only appends terms to File.
write_source_amendments(Dir, File) :-
    findall(A, candidate_source_amendment(Dir, A), All),
    existing_amendment_ids(File, Existing),
    exclude(amendment_present(Existing), All, New),
    ( New == []
    ->  true
    ;   setup_call_cleanup(
            open(File, append, S),
            forall(member(A, New), format(S, '~q.~n', [A])),
            close(S)) ).

amendment_present(Existing, proposed_amendment(Id, _, _, _)) :- memberchk(Id, Existing).

%! existing_amendment_ids(+File, -Ids:list) is det.
existing_amendment_ids(File, Ids) :-
    ( exists_file(File)
    ->  catch(read_file_terms(File, Terms), _, Terms = []),
        findall(Id, ( member(T, Terms), T = proposed_amendment(Id, _, _, _) ), Ids)
    ;   Ids = [] ).

read_file_terms(File, Terms) :-
    setup_call_cleanup(open(File, read, S), read_terms_loop(S, Terms), close(S)).
read_terms_loop(S, Terms) :-
    catch(read_term(S, T, []), _, T = read_error),
    ( T == end_of_file -> Terms = []
    ; T == read_error  -> read_terms_loop(S, Terms)
    ; Terms = [T|Rest], read_terms_loop(S, Rest) ).

% ---------------------------------------------------------------------------
% Reporting
% ---------------------------------------------------------------------------

%! print_source_report is det.  Audit the real src/ directory.
print_source_report :- default_source_dir(Dir), print_source_report(Dir).

%! print_source_report(+Dir) is det.
print_source_report(Dir) :-
    source_model(Dir, Infos),
    length(Infos, NMods),
    module_cycles(Infos, Cycles),
    missing_exports(Infos, Missing),
    length(Cycles, NC), length(Missing, NM),
    format("SOURCE STRUCTURE AUDIT (~w)~n", [Dir]),
    format("  modules parsed:        ~w~n", [NMods]),
    format("  module cycles:         ~w~n", [NC]),
    forall(member(C, Cycles), format("      cycle: ~w~n", [C])),
    format("  missing exports:       ~w~n", [NM]),
    forall(member(missing_export(T, PA, I), Missing),
           format("      ~w imports ~w from ~w (not exported)~n", [I, PA, T])).

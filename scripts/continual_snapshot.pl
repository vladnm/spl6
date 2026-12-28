% continual_snapshot.pl — one state of the persistent model, for the W5-D continual
% benchmark (docs/sempl_next_steps.md, Phase XXI). Run in any tree that has
% src/free_energy.pl and src/boundary.pl (2026-07-17 on); it uses only
% free_energy/3, free_energy_run/4 and boundary:within_coverage/2, which have not
% changed shape since then. Prints ONE term:
%   snapshot(Label, [d(Domain, Rest, RunMean, Covered, CaseHash), ...])
% CaseHash fingerprints the domain's ground truth (variant_sha1 of its action list):
% a rise on a domain whose ground truth changed is a different case, not forgetting.
% Rest = F at rest (complexity + surprise of the ground truth); RunMean = mean F
% over seeded shuffle repairs (seeds 1-3); Covered = true | false.
%
%   swipl -q scripts/continual_snapshot.pl -- <label>

:- use_module('../src/sempl_paths').
:- initialization(main, main).

main :-
    current_prolog_flag(argv, Argv), ( Argv = [Label | _] -> true ; Label = working ),
    use_module(sempl(free_energy)), use_module(sempl(boundary)),
    use_module(sempl(process_library_registry)),
    findall(D, process_library_registry:available_process(D), Ds0), sort(Ds0, Ds),
    findall(d(D, Rest, Run, Cov, H),
            ( member(D, Ds),
              catch(free_energy:free_energy(D, Rest, _), _, Rest = error),
              findall(F, ( member(S, [1, 2, 3]), catch(free_energy:free_energy_run(D, S, F, _), _, fail) ), Fs),
              ( Fs == [] -> Run = error ; sum_list(Fs, T), length(Fs, N), Run is T / N ),
              once(process_library_registry:process_actions(D, GT)), variant_sha1(GT, H),
              ( catch(boundary:within_coverage(D, GT), _, fail) -> Cov = true ; Cov = false ) ),
            Rows),
    format("~q.~n", [snapshot(Label, Rows)]).

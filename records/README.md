# records/ — recorded evaluations

Outputs of live language-model runs that published results rest on. They cannot be
regenerated without new live calls, so they are kept under version control and read
back, offline, by tests and by some engine modules (`analogy`, `l3_provenance`).
Nothing here is a declaration: the knowledge hash of the semantic contract covers
`data/` and `process_library/`, not this folder.

| Folder | Written by | What it holds |
|---|---|---|
| `believable/` | `scripts/believable_run.pl` | Processes extended by the model, one per domain, with the believability judgments |
| `filled/` | `scripts/filled_run.pl` | Processes the model completed, and their evaluation (`eval/`: judgments, process kinds, rendered versions) |
| `revised/` | `scripts/revise_run.pl`, `scripts/pairwise_run.pl` | Revision runs (`runs/`) and their evaluation, including the pairwise comparisons (`eval/`) |

Regenerable output (diagrams, check-run logs, summaries) goes to `test_results/`,
which is not tracked.

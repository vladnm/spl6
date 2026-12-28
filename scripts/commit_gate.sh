#!/bin/sh
# commit_gate.sh — the guardrail gate before a commit (Phase XX discovery K1, 2026-11-07)
#
# K1: the engine's self-maintenance loop ran the tests before a commit but never read
# their RESULT; the guardrails were run by convention. This script is the mechanism
# the engine_maintenance self-model's gate step (em5g) stands for: it runs every
# check (tests/run_all.sh: the aggregate suite, every standalone suite and the
# benchmark guardrails) and exits non-zero unless all pass, so a failed
# or skipped suite cannot precede a commit. It writes the verdict, with the tree it
# judged, to test_results/commit_gate.txt.
#
# Use it by hand before a commit, or as a git pre-commit hook:
#   ln -s ../../scripts/commit_gate.sh "$(git rev-parse --git-path hooks)/pre-commit"
# (run from the repository root; the hook is per clone and is not installed for you).

set -u
cd "$(dirname "$0")/.." || exit 1
mkdir -p test_results
out=test_results/commit_gate.txt
tree=$(git rev-parse HEAD 2>/dev/null || echo no-git)
dirty=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')

# Every check: the aggregate suite, every standalone suite, the guardrails.
# --quick (suite and guardrails only) when COMMIT_GATE_QUICK=1.
if [ "${COMMIT_GATE_QUICK:-0}" = 1 ]; then tests/run_all.sh --quick >test_results/commit_gate_checks.log 2>&1
else tests/run_all.sh >test_results/commit_gate_checks.log 2>&1; fi
checks=$?

if [ $checks -eq 0 ]; then verdict=passed; else verdict=failed; fi
printf 'commit_gate(%s, head(%s), uncommitted_paths(%s), checks(%s)).\n' \
    "$verdict" "$tree" "$dirty" "$checks" >"$out"
cat "$out"
[ "$verdict" = passed ]

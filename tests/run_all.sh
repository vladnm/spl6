#!/bin/sh
# run_all.sh — every check in one command: the aggregate suite, every standalone
# suite, and the benchmark guardrails.
#
#   tests/run_all.sh            run everything (about 10 minutes on 16 cores)
#   tests/run_all.sh --quick    the aggregate suite and the guardrails only
#
# A standalone suite is any tests/*.pl whose header gives its own run command
# ("swipl -q -g \"consult('tests/<file>'),(run_<name>_tests->..."). Suites listed in
# tests/known_failures.txt are reported as KNOWN; one of them passing is an error
# too, so the list cannot go stale. Logs go to test_results/run_all/.
# Every run has a time limit (RUN_ALL_LIMIT seconds, default 1200): a suite that
# loops is killed and reported as TIMEOUT instead of hanging the whole run.
# Exit 0 only if nothing unexpected happened.
#
# Parallel. Suites run in RUN_ALL_JOBS parallel lanes (default: the number of
# cores; RUN_ALL_JOBS=1 is the old sequential run). Each suite is its own
# SWI-Prolog process, so suites share nothing in memory. Suites that write the same
# fixed path share one lane and run one after the other (SERIAL below):
# run_tests.pl runs the process-visualizer tests, whose session files are named
# <process>-<date>-<time to the second>-sess_<n>, with n counted per process, so two
# processes opening the same session in the same second would write, then delete,
# the same file. The longest checks start first. The report is printed in the
# fixed order below, whatever order the lanes finish in.

set -u
cd "$(dirname "$0")/.." || exit 1
LOG=test_results/run_all
LIMIT=${RUN_ALL_LIMIT:-1200}

limited() { perl -e '$t=shift @ARGV; $pid=fork; if(!$pid){exec @ARGV or exit 127} $SIG{ALRM}=sub{kill 9,$pid; exit 124}; alarm $t; waitpid $pid,0; exit($? >> 8)' "$LIMIT" "$@"; }

#  run_one NAME — run one check, log to $LOG/NAME.log, exit code to $LOG/NAME.rc
run_one() {
    case "$1" in
        run_tests)  limited swipl tests/run_tests.pl </dev/null >"$LOG/$1.log" 2>&1 ;;
        guardrails) limited swipl scripts/benchmark_guardrails.pl </dev/null >"$LOG/$1.log" 2>&1 ;;
        *)  goal=$(grep -o "(run_[a-z0-9_]*_tests" "tests/$1.pl" | head -1 | tr -d '(')
            limited swipl -q -g "consult('tests/$1'),($goal->halt(0);halt(1))" -t "halt(1)" \
                </dev/null >"$LOG/$1.log" 2>&1 ;;
    esac
    echo $? >"$LOG/$1.rc"
}

#  Lane mode (internal): run the named checks one after the other.
if [ "${1:-}" = "--lane" ]; then
    shift
    for c in "$@"; do run_one "$c"; done
    exit 0
fi

mkdir -p "$LOG"
quick=0; [ "${1:-}" = "--quick" ] && quick=1
JOBS=${RUN_ALL_JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)}
SERIAL="run_tests test_process_visualizer"          # one lane, in this order

suites=""
if [ $quick -eq 0 ]; then
    for f in tests/*.pl; do
        grep -q "swipl -q -g \"consult('tests/" "$f" || continue
        grep -q "(run_[a-z0-9_]*_tests" "$f" || continue
        suites="$suites $(basename "$f" .pl)"
    done
fi
in_serial() { case " $SERIAL " in *" $1 "*) return 0 ;; esac; return 1; }

#  The lanes, longest first: the guardrails, the serial lane, then every other suite.
rm -f "$LOG"/*.rc
lanes=$(mktemp "${TMPDIR:-/tmp}/run_all_lanes.XXXXXX")
{
    echo guardrails
    if [ $quick -eq 0 ]; then echo "$SERIAL"; else echo run_tests; fi
    for s in $suites; do in_serial "$s" || echo "$s"; done
} >"$lanes"
#  -L 1: one lane per line, its words passed as separate check names.
xargs -P "$JOBS" -L 1 sh tests/run_all.sh --lane <"$lanes"
rm -f "$lanes"

known() { grep -v '^#' tests/known_failures.txt 2>/dev/null | cut -d'|' -f1 | tr -d ' ' | grep -qx "$1"; }
bad=0; n=0; nk=0
report() {  # name
    n=$((n + 1))
    if [ -f "$LOG/$1.rc" ]; then rc=$(cat "$LOG/$1.rc"); else rc=127; fi
    if known "$1"; then
        if [ "$rc" -eq 0 ]; then echo "UNEXPECTED PASS  $1 (remove it from tests/known_failures.txt)"; bad=1
        else echo "KNOWN            $1"; nk=$((nk + 1)); fi
    elif [ "$rc" -eq 0 ]; then echo "pass             $1"
    elif [ "$rc" -eq 124 ]; then echo "TIMEOUT          $1   (over ${LIMIT}s; see $LOG/$1.log)"; bad=1
    elif [ "$rc" -eq 127 ] && [ ! -f "$LOG/$1.rc" ]; then echo "NOT RUN          $1"; bad=1
    else echo "FAIL             $1   (see $LOG/$1.log)"; bad=1; fi
}

report run_tests
report guardrails
for s in $suites; do report "$s"; done

echo "---"
if [ $bad -eq 0 ]; then echo "ALL CHECKS PASSED ($n run, $nk known failures)"; else echo "CHECKS FAILED"; fi
exit $bad

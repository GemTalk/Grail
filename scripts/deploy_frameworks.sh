#!/bin/bash
# Deploy the framework closures (scripts/deployFrameworks.gs) before a test
# run, keeping topaz's output in LOG.  Prints the line that says what was
# deployed; when the deploy fails, prints the error and the top of its stack
# and exits 1.  On CI that is all there is to go by.
#
#   scripts/deploy_frameworks.sh LOG TOPAZ_CONFIG
#
# For run_tests.sh and run_isolated_classes.sh, which have set up the
# environment topaz needs.
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG="$1"
mkdir -p "$(dirname "$LOG")"

cd "$PROJECT_ROOT" || exit 1
GRAIL_DIR="$PROJECT_ROOT" LC_ALL=C topaz -lq -C "$2" -S scripts/deployFrameworks.gs \
    < /dev/null > "$LOG" 2>&1
grep -a -E "deployFrameworks|skipped" "$LOG" && exit 0

echo "framework deploy FAILED; its output is in $LOG" >&2
# A failed login prints no ERROR line, so then show the end of the log.
grep -a -m 1 -A 40 "^ERROR " "$LOG" >&2 || tail -n 40 "$LOG" >&2
exit 1

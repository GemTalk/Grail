#!/bin/bash

# Self-test for scripts/refresh_shard_timings.py's runner-speed fit.  Needs no
# stone and no network: it reads made-up shard logs laid out the way CI's
# artifacts are (<run>/grail-ci-logs-<arm>-shards-<letter>/out/shard_N.out).
#
# The rule checked here is the one whose failure is SILENT: a class that ran
# on a slow runner must not carry that runner into shard_timings.txt.  The
# file would still look plausible, and the plan it gives would simply be
# worse -- measured on 2026-12-19, a refresh that kept raw times balanced
# CI's shards less well than the file it was meant to replace.
#
# Usage: tests/scripts/test_refresh_shard_timings.sh

set -uo pipefail

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCRIPT="$ROOT/scripts/refresh_shard_timings.py"
PY=${PYTHON:-python3}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0
ok()  { pass=$((pass + 1)); }
bad() { echo "FAIL $*"; fail=$((fail + 1)); }

# shard DIR N CLASS:MS ... -- one shard's log
shard() {
    local dir="$1" n="$2"; shift 2
    mkdir -p "$dir"
    for cm in "$@"; do
        echo "GRAIL_CLASS_TIME|$n|${cm%%:*}|${cm##*:}|2" >> "$dir/shard_$n.out"
    done
}
# fresh DIR CLASS:MS -- a class that ran in a session of its own in that job
fresh() {
    mkdir -p "$1"
    echo "GRAIL_FRESH_CLASS_TIME|0|${2%%:*}|${2##*:}|1" >> "$1/fresh_classes.out"
}
# refresh CASE ARGS... -- runs the script into $TMP/CASE.txt; sets OUTPUT, RC
refresh() {
    OUTPUT=$("$PY" "$SCRIPT" --no-memory --output "$TMP/$1.txt" "${@:2}" 2>&1)
    RC=$?
    printf '%s\n' "$OUTPUT" > "$TMP/$1.log"
}
# cost CASE CLASS -- the ms the written file gives CLASS
cost() { awk -v c="$2" '$1 == c { print $2 }' "$TMP/$1.txt"; }
expect() { # CASE CLASS MS
    local got; got=$(cost "$1" "$2")
    [ "$got" = "$3" ] && ok || bad "$1: $2 written as '${got}', expected $3"
}

# --- one slow runner, two runs that partitioned differently ------------------
# True costs A=1000 B=2000 C=3000 D=4000, fixture F=300.  Run 1's ir-a runner
# is twice as slow as every other one, so its A, B and F read double.  The two
# runs put the classes on different jobs, which links all four jobs, so the
# slow one is found and divided out.  The old rule (largest raw figure) would
# have written A=2000 and B=4000.
r1="$TMP/slow/run1"; r2="$TMP/slow/run2"
shard "$r1/grail-ci-logs-ir-shards-a/out" 0 A:2000 B:4000
fresh "$r1/grail-ci-logs-ir-shards-a/out" F:600
shard "$r1/grail-ci-logs-ir-shards-b/out" 1 C:3000 D:4000
shard "$r2/grail-ci-logs-ir-shards-a/out" 0 A:1000 C:3000
shard "$r2/grail-ci-logs-ir-shards-b/out" 1 B:2000 D:4000 Z:0
fresh "$r2/grail-ci-logs-ir-shards-b/out" F:300
refresh slow --logs "$r1" "$r2"
[ "$RC" -eq 0 ] && ok || bad "slow: exit $RC: $OUTPUT"
expect slow A 1000
expect slow B 2000
expect slow C 3000
expect slow D 4000
expect slow F 300
expect slow Z 0
grep -q 'run1: ir-shards-a=2.00  ir-shards-b=1.00' <<<"$OUTPUT" && ok \
    || bad "slow: the slow runner is not reported as 2.00: $OUTPUT"
grep -q 'groups share no class' <<<"$OUTPUT" && bad "slow: linked jobs reported as separate groups" || ok
grep -q 'each sample divided by its runner' "$TMP/slow.txt" && ok || bad "slow: the header does not say how times were taken"

# --- one run, one partition --------------------------------------------------
# Only the two arms of a shard pair share classes, so the pairs are separate
# groups and cannot be compared: each keeps its raw times (a class's mean over
# its two arms), and the script says why.
r="$TMP/one/run1"
shard "$r/grail-ci-logs-ir-shards-a/out" 0 A:2000
shard "$r/grail-ci-logs-text-shards-a/out" 0 A:1000
shard "$r/grail-ci-logs-ir-shards-b/out" 1 B:5000
shard "$r/grail-ci-logs-text-shards-b/out" 1 B:3000
refresh one --logs "$r"
[ "$RC" -eq 0 ] && ok || bad "one: exit $RC: $OUTPUT"
expect one A 1500
expect one B 4000
grep -q '2 groups share no class' <<<"$OUTPUT" && ok || bad "one: separate groups not reported: $OUTPUT"

# --- a local run: every shard on one machine ---------------------------------
r="$TMP/local/out"
shard "$r" 0 A:700 B:100
shard "$r" 1 C:900
refresh local --logs "$r"
[ "$RC" -eq 0 ] && ok || bad "local: exit $RC: $OUTPUT"
expect local A 700
expect local B 100
expect local C 900
grep -q 'runner speed' <<<"$OUTPUT" && bad "local: one machine reported as several runners" || ok

# --- the real file is not touched by --output --------------------------------
before=$(cksum < "$ROOT/tests/scripts/shard_timings.txt")
refresh untouched --logs "$TMP/local/out"
[ "$(cksum < "$ROOT/tests/scripts/shard_timings.txt")" = "$before" ] && ok \
    || bad "--output still wrote tests/scripts/shard_timings.txt"

echo "refresh_shard_timings self-test: $pass passed, $fail failed"
[ "$fail" -eq 0 ]

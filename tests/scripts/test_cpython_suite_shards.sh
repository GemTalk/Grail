#!/bin/bash

# Self-test for the two stone-free modes of scripts/run_cpython_suite.sh that
# let the nightly run the suite as several CI jobs:
#
#   --plan-shards N   split the manifest into N lines of modules
#   --report-only     score the out/cpython outputs the shards left behind
#
# A plan that drops a module, or runs one twice, would not fail anything on its
# own: the board would just be built from whatever ran.  So the rules checked
# here are the ones that keep the sharded board equal to an unsharded one --
# every manifest module in exactly one shard, a module with no output scored as
# a failure rather than left off the board, and rows in manifest order.  Runs
# with $GEMSTONE unset, as the plan and gate jobs do.
#
# It also runs the suite itself against a stub topaz, to check that each module
# runs in an empty working directory of its own and logs in as before (#3100).
#
# Usage: tests/scripts/test_cpython_suite_shards.sh

set -uo pipefail

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SUITE="$ROOT/scripts/run_cpython_suite.sh"
TMP=$(mktemp -d)
trap 'chmod -R u+rwx "$TMP" 2>/dev/null; rm -rf "$TMP"' EXIT

pass=0
fail=0

ok()  { pass=$((pass + 1)); }
bad() { echo "FAIL $*"; fail=$((fail + 1)); }

grep -vE '^[[:space:]]*(#|$)' "$ROOT/scripts/cpython_suite_manifest.txt" > "$TMP/manifest"
n_manifest=$(wc -l < "$TMP/manifest" | tr -d ' ')

suite() { # run the suite script against $TMP/out, never the real board
    env -u GEMSTONE GRAIL_CPYTHON_OUTDIR="$TMP/out" \
        GRAIL_CPYTHON_SCOREBOARD="$TMP/board.md" "$SUITE" "$@"
}

# --- --plan-shards --------------------------------------------------------

mkdir -p "$TMP/out"
# A measured duration for two modules; the rest are estimated from the
# committed board, as on a runner with no duration cache.
echo 900 > "$TMP/out/$(sed -n 1p "$TMP/manifest").sec"
echo 800 > "$TMP/out/$(sed -n 2p "$TMP/manifest").sec"
cp "$ROOT/docs/CPython_Suite_Scoreboard.md" "$TMP/board.md"

for n in 1 4 7; do
    if ! suite --plan-shards "$n" > "$TMP/plan$n" 2> "$TMP/plan$n.err"; then
        bad "--plan-shards $n exited nonzero: $(cat "$TMP/plan$n.err")"
        continue
    fi
    lines=$(wc -l < "$TMP/plan$n" | tr -d ' ')
    [ "$lines" = "$n" ] && ok || bad "--plan-shards $n printed $lines lines"
    tr ' ' '\n' < "$TMP/plan$n" | grep -v '^$' | sort > "$TMP/planned$n"
    if sort "$TMP/manifest" | cmp -s - "$TMP/planned$n"; then ok
    else bad "--plan-shards $n does not hold every manifest module exactly once"; fi
done

# The two heaviest modules go to different shards.
first=$(sed -n 1p "$TMP/manifest"); second=$(sed -n 2p "$TMP/manifest")
if grep -qw -- "$first" "$TMP/plan4" && ! grep -w -- "$first" "$TMP/plan4" | grep -qw -- "$second"; then ok
else bad "the two heaviest modules share a shard"; fi

# Planned once per run, so the same weights must give the same plan.
suite --plan-shards 4 > "$TMP/plan4b" 2>/dev/null
cmp -s "$TMP/plan4" "$TMP/plan4b" && ok || bad "--plan-shards 4 is not deterministic"

suite --plan-shards 0 > /dev/null 2>&1 && bad "--plan-shards 0 was accepted" || ok

# --- --report-only --------------------------------------------------------

rm -rf "$TMP/out"; mkdir -p "$TMP/out"
timed_out=$(sed -n 3p "$TMP/manifest")
crashed=$(sed -n 4p "$TMP/manifest")
lost=$(sed -n 5p "$TMP/manifest")
while read -r m; do
    case "$m" in
        "$lost") continue ;;   # its shard never reported: no files at all
        "$timed_out") echo partial > "$TMP/out/$m.out"; echo 124 > "$TMP/out/$m.rc" ;;
        "$crashed") echo partial > "$TMP/out/$m.out"; echo 139 > "$TMP/out/$m.rc" ;;
        *) echo "GRAIL_RESULT|module=$m|status=OK|tests=3|failures=0|errors=0|skipped=1|detail=" > "$TMP/out/$m.out"
           echo 0 > "$TMP/out/$m.rc" ;;
    esac
    echo 1 > "$TMP/out/$m.sec"
done < "$TMP/manifest"

if suite --report-only > "$TMP/report.log" 2>&1; then ok
else bad "--report-only exited nonzero: $(tail -3 "$TMP/report.log")"; fi

grep -E '^\| test\.' "$TMP/board.md" | sed 's/^| \([^ ]*\) .*/\1/' > "$TMP/rows"
cmp -s "$TMP/manifest" "$TMP/rows" && ok || bad "board rows are not the manifest, in manifest order"

row() { grep -F "| $1 |" "$TMP/board.md"; }
row "$timed_out" | grep -q '| TIMEOUT |' && ok || bad "rc 124 with no result line is not TIMEOUT: $(row "$timed_out")"
row "$crashed" | grep -q '| CRASH |.*topaz exit 139' && ok || bad "rc 139 with no result line is not CRASH: $(row "$crashed")"
row "$lost" | grep -q '| CRASH |.*did not run' && ok || bad "a module with no output is not CRASH: $(row "$lost")"
n_ok=$(grep -c '| OK | 3 | 0 | 0 | 1 |' "$TMP/board.md")
[ "$n_ok" = $((n_manifest - 3)) ] && ok || bad "$n_ok OK rows, expected $((n_manifest - 3))"

# The .rc files are inputs here and must survive a report, so that a second
# report (or the shard's own parse before it) reads the same verdicts.
[ -f "$TMP/out/$timed_out.rc" ] && ok || bad "--report-only removed a .rc"

# --- a run: each module in a working directory of its own (#3100) ---------
#
# A real run, of a copy of the script with no .setenv beside it, so that the
# stub topaz first on PATH is the one it starts. The stub records where it was
# started and with what, and one module leaves a file and an unreadable
# directory behind, as test_pydoc left `tempcwd`.

mkdir -p "$TMP/root/scripts" "$TMP/launch" "$TMP/bin" "$TMP/calls"
cp "$SUITE" "$ROOT/scripts/launch_gate.sh" "$ROOT/scripts/cpython_suite_manifest.txt" "$TMP/root/scripts/"
echo 'set user nobody' > "$TMP/launch/.topazini"
cat > "$TMP/bin/topaz" <<'EOF'
#!/bin/bash
m="$GRAIL_TEST_MODULE"
{ echo "cwd=$(pwd -P)"; echo "args=$*"; echo "entries=$(ls -A | wc -l | tr -d ' ')"; } > "$STUB_CALLS/$m"
if [ "$m" = "$STUB_LEAVER" ]; then
    mkdir tempcwd locked && chmod 000 locked
fi
echo "GRAIL_RESULT|module=$m|status=OK|tests=1|failures=0|errors=0|skipped=0|detail="
EOF
chmod +x "$TMP/bin/topaz"
m1=$(sed -n 1p "$TMP/manifest"); m2=$(sed -n 2p "$TMP/manifest"); m3=$(sed -n 3p "$TMP/manifest")
launch=$(cd "$TMP/launch" && pwd)
launch_p=$(cd "$TMP/launch" && pwd -P)

run_suite() { # from $TMP/launch, with a RELATIVE output directory
    (cd "$TMP/launch" && env GEMSTONE="$TMP/no-product" PATH="$TMP/bin:$PATH" \
        GRAIL_MAX_LOAD=0 GRAIL_CPYTHON_WORKERS=2 GRAIL_CPYTHON_OUTDIR=runout \
        GRAIL_CPYTHON_SCOREBOARD="$TMP/runboard.md" STUB_CALLS="$TMP/calls" STUB_LEAVER="$m2" \
        "$TMP/root/scripts/run_cpython_suite.sh" "$m1" "$m2" "$m3") > "$TMP/run.log" 2>&1
}
call() { sed -n "s/^$2=//p" "$TMP/calls/$1" 2>/dev/null; }

run_suite || bad "a run exited nonzero: $(tail -3 "$TMP/run.log")"
for m in "$m1" "$m2" "$m3"; do
    [ "$(call "$m" cwd)" = "$launch_p/runout/cwd/$m" ] && ok \
        || bad "$m ran in '$(call "$m" cwd)', not a directory of its own under the output directory"
    [ "$(call "$m" entries)" = 0 ] && ok || bad "$m started in a directory that was not empty"
    case " $(call "$m" args) " in
        *" -I $launch/.topazini "*) ok ;;
        *) bad "$m's topaz was not given the launching directory's .topazini: $(call "$m" args)" ;;
    esac
    grep -q "^GRAIL_RESULT|module=$m|" "$TMP/launch/runout/$m.out" 2>/dev/null && ok \
        || bad "$m's output did not reach the output directory"
done
[ -e "$TMP/launch/runout/cwd/$m2/tempcwd" ] && ok || bad "what $m2 left behind was not kept"
[ -e "$TMP/launch/runout/cwd/$m1" ] || [ -e "$TMP/launch/runout/cwd/$m3" ] \
    && bad "an empty working directory was kept" || ok
grep -q "^left files in their working directory .*: $m2\$" "$TMP/run.log" && ok \
    || bad "the run did not name $m2, and only $m2, as leaving files: $(grep '^left files' "$TMP/run.log")"

# Run again, now with no .topazini where it starts, as in CI: no -I, and the
# module that left files behind starts in an empty directory again, the
# unreadable one included.
rm "$TMP/launch/.topazini"
run_suite || bad "a second run exited nonzero: $(tail -3 "$TMP/run.log")"
[ "$(call "$m2" entries)" = 0 ] && ok || bad "$m2 started among what its last run left"
case " $(call "$m1" args) " in
    *" -I "*) bad "-I was passed with no .topazini in the launching directory: $(call "$m1" args)" ;;
    *) ok ;;
esac

echo "cpython-suite shards self-test: $pass passed, $fail failed"
[ "$fail" -eq 0 ] || exit 1

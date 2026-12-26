#!/bin/bash

# Run the curated set of vendored CPython regression-test modules (see
# scripts/cpython_suite_manifest.txt) against Grail, one topaz session
# per module for crash + timeout isolation, and write a scoreboard.
#
# This is a CONFORMANCE MEASUREMENT harness, not a pass/fail gate: it
# always exits 0 (unless the environment is unusable) and records where
# Grail stands per module.  See docs/CPython_Suite_Scoreboard.md.
#
# Usage:
#   ./scripts/run_cpython_suite.sh                # run the whole manifest
#   ./scripts/run_cpython_suite.sh test.test_math # run just these modules
#   GRAIL_TEST_TIMEOUT=120 ./scripts/run_cpython_suite.sh
#   ./scripts/run_cpython_suite.sh --plan-shards 4  # print 4 balanced module lists
#   ./scripts/run_cpython_suite.sh --report-only    # score the existing outputs
#
# Assumes a stone is already running per .topazini (like run_tests.sh).
#
# Each module runs in a fresh working directory of its own,
# out/cpython/cwd/<module>, as CPython's regrtest gives each worker one (#3100).
# The modules used to share the directory the suite was started in, two at a
# time in a CI shard. So a file one module left behind failed a later one: a
# `tempcwd` that test_pydoc left failed test_fstring and test_warnings, and a
# months-old empty `@test_<pid>_tmp` whose name matched a later gem's pid
# failed all of test_univnewlines. Now what a module leaves stays in its own
# directory, which is emptied before that module's next run. The run names the
# modules that left files behind, and the files stay there for diagnosis.
#
# The last two run nothing and need no stone; they are how the nightly runs the
# suite as several CI jobs (.github/workflows/cpython-conformance.yml).
# --plan-shards N splits the module list into N lines with roughly equal
# wall-clock, from the same weights the launch order uses (see launch_order).
# Each shard job runs its line as an ordinary partial run.  --report-only then
# skips the launch and builds the scoreboard from the out/cpython/*.out and .rc
# files the shards left behind, exactly as a single run would have.  A module
# with no output there scores CRASH, so a lost shard fails the gate instead of
# shrinking the board.

PROJECT_ROOT=$(cd "$(dirname "$0")/.." && pwd)

MODE=run
case "$1" in
    --plan-shards) MODE=plan; N_SHARDS="$2"; shift 2 ;;
    --report-only) MODE=report; shift ;;
esac

# Always source .setenv when it exists (same as run_tests.sh): it is this
# checkout's source of truth for which product + stone to use, so it must win
# over whatever the launching shell happened to export.  Sourcing it only when
# $GEMSTONE was unset let an inherited GEMSTONE silently take over -- e.g. a
# 3.7.5 product against this worktree's gs40 stone, with no topaz on $PATH at
# all (every module then scored CRASH).  CI has no .setenv and exports its env
# inline, so the -f guard leaves that path alone.
if [ -f "$PROJECT_ROOT/.setenv" ]; then
    # shellcheck disable=SC1091
    source "$PROJECT_ROOT/.setenv"
fi
if [ -z "$GEMSTONE" ] && [ "$MODE" = run ]; then
    echo "Error: \$GEMSTONE is not set. 'source .setenv' first." >&2
    exit 1
fi

export GRAIL_DIR="$PROJECT_ROOT"

# Same sizing as run_tests.sh: the import surface of some test modules is
# large, and GC starvation in a too-small temp-object cache looks like
# spurious failures.  Per-module isolation means only intra-module working
# set matters, so this is comfortable.
# GEM_MAX_SMALLTALK_STACK_DEPTH: CPython's default recursion limit is
# 1000 PYTHON frames; each Grail Python call spans many Smalltalk frames
# (wrapper + closure + dispatch), so the default gem depth overflows on
# tests that are fine under CPython (test_functools' fib(100)).
#
# 80000 -> 74000, AND CACHE_SIZE 500000 -> 1000000, BECAUSE THERE IS A WINDOW.
# Both knobs are BYTE budgets (the depth in nominal 128-byte activations), and
# they were calibrated against the TEXT path's frame sizes.  IR-built methods
# are leaner -- measured at 5 Smalltalk frames per Python call against text's
# 6 for a module-function call, and identical for a method self-call -- so the
# same budget holds MORE Python frames on the IR path, and past roughly 93,000
# the RecursionError the guard converts stops being catchable.
#
# Measured, flag-on, one module at a time:
#   * test_set CRASHed with "VM temporary object memory is full" and is fixed
#     by the CACHE bump alone (630 tests, 0 failures);
#   * test_copy errored with an escaping RecursionError, is NOT fixed by more
#     memory, and IS fixed by the lower depth;
#   * both stay fixed together at 74000/1000000.
# The window is real in both directions: 68000 fixed test_copy but broke
# TracebackTestCase>>testRecursionContextChain, which needs the depth.
# ONE NUMBER CANNOT SERVE BOTH ARMS, which is what the paragraph above implies
# but the hardcoded 74000 did not act on.  The budget is a BYTE budget, so the
# same figure holds FEWER Python frames on the text path (6 Smalltalk frames per
# Python call against IR's 5).  Measured on a product that cannot build IR, so
# every local run is text: test_copy's test_deepcopy_reflexive_dict wants more
# depth than 74000 buys it there and errors with a RecursionError, while the
# IR-measured board records the module OK -- so a local gate reported a
# regression on a row nobody had touched (#1272).  At 88000, which is
# 74000 * 6/5, the row is OK and the rest of the corpus is unchanged.
#
# The IR default is untouched at 74000, so CI and the nightly measure exactly
# what they measured before; only GRAIL_IR_CODEGEN=0 selects the wider budget.
# GRAIL_STACK_DEPTH overrides either, which is what the window below wants when
# it is next re-measured.
case "${GRAIL_IR_CODEGEN:-1}" in
    0) STACK_DEPTH=${GRAIL_STACK_DEPTH:-88000} ;;
    *) STACK_DEPTH=${GRAIL_STACK_DEPTH:-74000} ;;
esac
TOPAZ_CFG="GEM_TEMPOBJ_CODE_SIZE=300000;GEM_TEMPOBJ_CACHE_SIZE=1000000;GEM_MAX_SMALLTALK_STACK_DEPTH=${STACK_DEPTH};"

# Per-module wall-clock cap, enforced by a portable poll-and-kill watchdog
# (no coreutils `timeout` dependency -- `topaz -l` is a linked gem, so
# killing the topaz pid kills its gem).  A module that exceeds this is
# classified TIMEOUT.  Default 600 (not 300): with CONCURRENCY modules sharing
# the host, a heavy module (test_enum, 1000+ tests) can run 2-3x its solo time,
# and a false TIMEOUT from contention would be a spurious CI regression.  A
# genuine hang still fails the gate, just after 600s.
PER_MODULE_TIMEOUT="${GRAIL_TEST_TIMEOUT:-600}"

# Run "$@" with a $1-second cap; return 124 if it had to be killed, else the
# process's own exit status.  Caller redirects stdout.
run_capped() { # $1=limit, then the command
    local limit="$1"; shift
    "$@" &
    # Wall-clock from bash's SECONDS, not a count of 2s naps: on a loaded host
    # one `sleep 2` iteration was measured at ~8.6s, so counting iterations
    # stretched the 600s cap to 2580s while a hung gem held the stone.
    local pid=$! started=$SECONDS
    while kill -0 "$pid" 2>/dev/null; do
        sleep 2
        if [ $((SECONDS - started)) -ge "$limit" ]; then
            kill -9 "$pid" 2>/dev/null
            wait "$pid" 2>/dev/null
            return 124
        fi
    done
    wait "$pid"
    return $?
}

# Both overridable for tests/scripts/test_cpython_suite_shards.sh, which scores
# made-up outputs and must not rewrite the real board.
OUTDIR="${GRAIL_CPYTHON_OUTDIR:-$PROJECT_ROOT/out/cpython}"
mkdir -p "$OUTDIR"
# Absolute, because each module's topaz runs from its own working directory
# (MODULE_CWD_ROOT, below) and its output is redirected from there.
OUTDIR=$(cd "$OUTDIR" && pwd)
MODULE_CWD_ROOT="$OUTDIR/cwd"
# A linked topaz reads .topazini from its working directory, so a module run
# from its own directory names, with -I, the file the suite was started beside.
# Measured from a temporary directory without it, the login failed (error
# 4065). CI writes only ~/.topazini, and its checkout has none, so CI passes no
# -I and logs in as before.
TOPAZ_INI=""
[ -f "$PWD/.topazini" ] && TOPAZ_INI="$PWD/.topazini"
MANIFEST="$PROJECT_ROOT/scripts/cpython_suite_manifest.txt"

# Drop per-module outputs for modules the manifest no longer lists.
#
# WHY: these files outlive the manifest.  test_datetime was once split three
# ways and later consolidated, and test.test_datetime_datetime.out /
# _tz.out / _time.out / _pickle.out sat here for three weeks afterwards,
# reporting 33 and 24 failures for modules that no longer run.  Anything
# surveying the board by globbing out/cpython/*.out -- which is the obvious
# way to ask "what is worst right now?" -- reads them as current.  That cost a
# full diagnostic session chasing an OffsetError in a module whose live
# successor scores OK with 525 tests.
#
# Only .out/.rc/.sec are pruned; scoreboard.json is the manifest-driven
# summary and is rewritten wholesale below.
if [ -f "$MANIFEST" ]; then
    for _f in "$OUTDIR"/*.out; do
        [ -e "$_f" ] || continue
        _mod=$(basename "$_f" .out)
        if ! grep -qx -- "$_mod" "$MANIFEST"; then
            echo "pruning stale output for de-listed module: $_mod"
            rm -f "$OUTDIR/$_mod.out" "$OUTDIR/$_mod.rc" "$OUTDIR/$_mod.sec"
        fi
    done
fi
DRIVER="$PROJECT_ROOT/scripts/run_one_cpython_module.gs"
SCOREBOARD_MD="${GRAIL_CPYTHON_SCOREBOARD:-$PROJECT_ROOT/docs/CPython_Suite_Scoreboard.md}"
SCOREBOARD_JSON="$OUTDIR/scoreboard.json"

# Concurrency: run N modules at once, each in its own isolated topaz + watchdog
# (the per-module isolation this harness already relies on makes it embarrassingly
# parallel).  4 matches a public GitHub Linux runner's core count and
# run_tests.sh's shard count; 4 x 500MB tempobj cache = the same ~2GB footprint
# that gate already runs.  Override with GRAIL_CPYTHON_WORKERS=1 for the old
# serial behavior.  Modules are LAUNCHED in parallel but PARSED serially in
# manifest order afterward, so the scoreboard stays byte-deterministic.
CONCURRENCY="${GRAIL_CPYTHON_WORKERS:-4}"
SUITE_T0=$SECONDS

# Per-module memory budget.  test___all__ imports every stdlib module that has
# an __all__ -- about 220 of them, django included -- into ONE session, and
# keeps them all: measured, 820MB of temporary object memory is still live after
# the last import (mark-swept), before the compiles' own transient garbage.  At
# the suite's 1000000 it died silently partway through the test package (the gem
# exits when temporary memory is exhausted); at 2000000 it passes.  The budget is
# a ceiling, not an allocation, so the other modules are unaffected.
# docs/Issues.md, ``A module's session footprint'', has where that memory goes.
#
# test_copy, test_descr and test_class run INTERPRETED, as a stopgap for a VM
# defect (#1739).  Under native code (Linux x86_64) a test that recurses until
# the stack runs out sometimes skips the yellow-zone trip altogether and runs
# on to the red zone: ERROR 2502, which no handler can catch, so the whole
# module CRASHes instead of one test raising RecursionError.  test_copy's
# test_deepcopy_reflexive_dict did it at depth 107281; the 2026-12-24 nightly
# did it to test_descr's test_repr_as_str (111124) and test_class's
# testClassCallRecursionLimit (96907), both of which had converted the night
# before on the same image.  Which Grail commits it hits depends on stack
# alignment and on when the VM delivers a signal near the yellow line (a
# finalization signal, on test_descr's stack), not on any one change.  Native
# code is off by default on Darwin arm64, so this changes nothing there.
# Remove the case once the VM is fixed.
module_topaz_cfg() { # $1=mod
    case "$1" in
        test.test___all__)
            echo "${TOPAZ_CFG/GEM_TEMPOBJ_CACHE_SIZE=1000000/GEM_TEMPOBJ_CACHE_SIZE=2000000}" ;;
        test.test_copy|test.test_descr|test.test_class)
            echo "${TOPAZ_CFG}GEM_NATIVE_CODE_ENABLED=0;" ;;
        *)
            echo "$TOPAZ_CFG" ;;
    esac
}

# Per-module wall-clock cap, beside module_topaz_cfg's per-module memory
# budget.  Every module gets PER_MODULE_TIMEOUT; give one more with a case
# here.  test_set had 2x (#1243) while its TestOperationsMutating defined a
# fresh class per call, which Kermit #52123 made slower as the run went on;
# its test now uses one class, and runs in a third of the time.
module_timeout() { # $1=mod
    case "$1" in
        *)
            echo "$PER_MODULE_TIMEOUT" ;;
    esac
}

run_module() { # $1=mod -- run one module capped; record exit code + duration sidecars
    local mod="$1" log="$OUTDIR/$1.out" cwd="$MODULE_CWD_ROOT/$1" t0 ini
    rm -f "$log" "$OUTDIR/$1.rc"
    export GRAIL_TEST_MODULE="$mod"
    # Its own empty working directory (see the header). The launch loop runs
    # each run_module in a subshell of its own, so this cd moves no other
    # module. A test can leave a directory it cannot write, hence the chmod.
    if [ -e "$cwd" ]; then
        chmod -R u+rwx "$cwd" 2>/dev/null
        rm -rf "$cwd" 2>/dev/null
        [ -e "$cwd" ] && echo "warning: could not empty $cwd; $mod runs among what its last run left there" >&2
    fi
    mkdir -p "$cwd" && cd "$cwd" || echo "warning: $mod runs in $PWD: could not enter $cwd" >&2
    ini=()
    [ -n "$TOPAZ_INI" ] && ini=(-I "$TOPAZ_INI")
    t0=$(date +%s)
    run_capped "$(module_timeout "$mod")" topaz -lq "${ini[@]}" -C "$(module_topaz_cfg "$mod")" -S "$DRIVER" < /dev/null > "$log" 2>&1
    echo $? > "$OUTDIR/$1.rc"
    # Kept only when the module left something there.
    rmdir "$cwd" 2>/dev/null
    # Wall clock, for the NEXT run's launch order (see launch_order).  Written
    # last and never removed at start-up: a `.sec' is the one artifact here that
    # is deliberately read across runs, and a crashed/timed-out module's honest
    # 600s belongs in the schedule as much as a fast one's 1s.
    echo $(( $(date +%s) - t0 )) > "$OUTDIR/$1.sec"
}

# Module list: explicit args override the manifest.  A run so narrowed is a
# PARTIAL run, and must not rewrite the committed scoreboard: that file is built
# from the rows this run parsed, so naming two modules replaced all 71 rows with
# 2 and silently destroyed the baseline check_cpython_regressions.sh diffs
# against.  Partial runs still write the JSON and print their summary.
if [ "$#" -gt 0 ]; then
    MODULES="$*"
    PARTIAL=1
else
    MODULES=$(grep -vE '^[[:space:]]*(#|$)' "$MANIFEST")
    PARTIAL=0
fi

# Status buckets + totals (bash 3.2: plain vars, no associative arrays).
n_OK=0; n_FAIL=0; n_ERROR=0; n_SKIP=0
n_IMPORTERROR=0; n_STERROR=0; n_CRASH=0; n_TIMEOUT=0
tot_tests=0; tot_failures=0; tot_errors=0; tot_skipped=0
n_modules=0

ROWS_MD="$(mktemp)"
ROWS_JSON="$(mktemp)"
first_json=1

field() { # $1=line $2=key
    echo "$1" | sed -n "s/.*|$2=\([^|]*\).*/\1/p"
}

json_escape() { # minimal: backslash and double-quote
    printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'
}

# Launch heaviest-first (longest-processing-time scheduling): start the big
# modules early so they run while the many light modules fill the other slots,
# instead of bunching at the end and starving each other.  PARSE order (phase 2)
# stays manifest order so the regenerated scoreboard is byte-deterministic.
#
# Weight is the module's MEASURED wall clock from the previous run (the `.sec'
# sidecars).  It used to be the committed scoreboard's TEST COUNT, which reads
# like a fair proxy and is not: test_enum runs 1077 tests in 25s while test_math
# runs 88 in 164s, so the count launched the suite's longest module twelfth and
# its shortest-per-test module first -- exactly backwards.
#
# Measured back-to-back at CONCURRENCY=4 on a 50-module manifest: 254s by test
# count, 227s by duration, then 206s on the next duration-ordered run -- ~19%
# once the weights settle.  The second-run gain is the point of feeding the
# schedule its own output: the first duration pass is weighted by timings taken
# under whatever load produced them, and each run re-measures under the load the
# schedule itself creates, so the weights converge on the conditions they are
# used in.  (Do not expect serial_total/CONCURRENCY.  Four modules sharing one
# stone inflate each other ~25%, and the makespan can never beat the single
# longest module -- 199s of the 206s here is test_math alone.  Splitting that
# module is worth more than any further scheduling work.)
#
# A module with no `.sec' yet (newly wired, or a fresh clone / CI runner with no
# cache) is estimated from its scoreboard test count at the suite-wide average
# of ~6 tests/second, so it still lands in roughly the right place; one with
# neither sorts last, as it did before.  Weights are centiseconds so the integer
# sort keeps some resolution among the sub-second modules.  Ties keep manifest
# order (field 2 = seq).
TESTS_PER_SEC=6
launch_weights() { # weight<TAB>module, heaviest first
    local mods durs sb
    mods="$(mktemp)"; durs="$(mktemp)"; sb="$(mktemp)"
    printf '%s\n' $MODULES > "$mods"
    for m in $MODULES; do
        [ -f "$OUTDIR/$m.sec" ] && printf '%s\t%s\n' "$m" "$(cat "$OUTDIR/$m.sec")"
    done > "$durs"
    # Copied, not passed by path: a MISSING scoreboard would make awk exit
    # before reading anything, discarding the `.sec' weights too and dropping
    # the whole order back to the manifest.  An empty stand-in keeps the
    # measured durations working on a board-less first run.
    [ -f "$SCOREBOARD_MD" ] && cat "$SCOREBOARD_MD" > "$sb"
    awk -v durfile="$durs" -v sbfile="$sb" -v tps="$TESTS_PER_SEC" '
        FILENAME == durfile { if ($2 ~ /^[0-9]+$/) sec[$1] = $2; next }
        FILENAME == sbfile {
            if ($0 !~ /^\| /) next
            line = $0; gsub(/^\| *| *\| *$/, "", line); split(line, f, / *\| */)
            if (f[3] ~ /^[0-9]+$/) cnt[f[1]] = f[3]
            next
        }
        { seq[++nm] = $1 }
        END {
            for (i = 1; i <= nm; i++) {
                m = seq[i]
                w = (m in sec) ? sec[m] * 100 : ((m in cnt) ? cnt[m] * 100 / tps : 0)
                printf "%d\t%d\t%s\n", w, i, m
            }
        }
    ' "$durs" "$sb" "$mods" 2>/dev/null | sort -k1,1rn -k2,2n | cut -f1,3
    rm -f "$mods" "$durs" "$sb"
}
launch_order() {
    launch_weights | cut -f2
}

# Shards for the nightly: deal the modules, heaviest first, each to the shard
# with the least weight so far (ties to the one with fewer modules, then the
# lower number).  That is the same greedy rule the launch order applies to
# concurrent slots, one level up.  Deterministic for a given set of weights,
# which is why the workflow plans ONCE and hands each shard its line, rather
# than letting each shard compute its own from a duration cache that another
# shard might have refreshed in the meantime.
plan_shards() { # $1=N -- print N lines, one shard's modules each
    launch_weights | awk -F'\t' -v n="$1" '
        {
            best = 1
            for (i = 2; i <= n; i++)
                if (load[i] < load[best] || (load[i] == load[best] && cnt[i] < cnt[best]))
                    best = i
            load[best] += $1; cnt[best]++
            mods[best] = mods[best] (cnt[best] > 1 ? " " : "") $2
        }
        END { for (i = 1; i <= n; i++) print mods[i] }'
}

if [ "$MODE" = plan ]; then
    case "$N_SHARDS" in
        ''|*[!0-9]*|0) echo "Error: --plan-shards needs a positive shard count." >&2; exit 1 ;;
    esac
    plan_shards "$N_SHARDS"
    exit 0
fi

if [ "$MODE" = report ]; then
    echo "Scoring the existing outputs in $OUTDIR (nothing is run)"
    echo
else
    echo "Running CPython suite against Grail (timeout=${PER_MODULE_TIMEOUT}s per module)"
    echo

    LAUNCH_MODULES=$(launch_order)
    [ -z "$LAUNCH_MODULES" ] && LAUNCH_MODULES="$MODULES"   # fallback: manifest order

    # Phase 1 -- launch modules with bounded concurrency.  Track PIDs and count the
    # live ones with `kill -0` (portable to bash 3.2, which lacks `wait -n`; and
    # unlike `jobs` in a $(...) subshell it sees the real job set).
    #
    # Each launch also passes the machine-wide load gate (scripts/launch_gate.sh):
    # a free slot here says only that THIS run is under its own concurrency, not
    # that the machine has room, and other worktrees' suites share the CPU.  The
    # gate is checked before a module starts, so a hold never counts against its
    # PER_MODULE_TIMEOUT.
    . "$PROJECT_ROOT/scripts/launch_gate.sh"
    launch_gate_init "$CONCURRENCY"
    echo "Launching (${CONCURRENCY} concurrent, heaviest-first)..."
    launch_pids=()
    for mod in $LAUNCH_MODULES; do
        while :; do
            live=0
            for p in "${launch_pids[@]}"; do kill -0 "$p" 2>/dev/null && live=$((live + 1)); done
            [ "$live" -lt "$CONCURRENCY" ] && break
            sleep 1
        done
        launch_gate "$mod" "$live"
        run_module "$mod" &
        launch_pids+=("$!")
    done
    wait
    launch_gate_summary
    # run_module keeps a module's working directory only when the module left
    # something in it, which in a shared directory would have reached whatever
    # ran next (#3100).
    left=""
    for mod in $LAUNCH_MODULES; do
        [ -d "$MODULE_CWD_ROOT/$mod" ] && left="$left $mod"
    done
    [ -n "$left" ] && echo "left files in their working directory ($MODULE_CWD_ROOT/<module>):$left"
fi

# Phase 2 -- parse results serially, in manifest order (deterministic scoreboard).
for mod in $MODULES; do
    n_modules=$((n_modules + 1))
    log="$OUTDIR/${mod}.out"
    # The .rc is kept: --report-only reads it after a shard's own run has
    # parsed it, and it tells a TIMEOUT from a CRASH.  run_module removes it
    # with the .out before each run, so the two are always from the same run.
    rc=$(cat "$OUTDIR/${mod}.rc" 2>/dev/null || echo 1)
    # Kept (not removed) -- next run's launch_order reads it.
    secs=$(cat "$OUTDIR/${mod}.sec" 2>/dev/null || echo 0)

    line=$(grep -m1 '^GRAIL_RESULT|' "$log" 2>/dev/null)

    if [ ! -f "$log" ]; then
        status="CRASH"; tests=0; failures=0; errors=0; skipped=0
        detail="no output: the module did not run"
    elif [ "$rc" -eq 124 ] && [ -z "$line" ]; then
        status="TIMEOUT"; tests=0; failures=0; errors=0; skipped=0
        detail="killed after $(module_timeout "$mod")s"
    elif [ -z "$line" ]; then
        status="CRASH"; tests=0; failures=0; errors=0; skipped=0
        detail="topaz exit ${rc}, no result line (see out/cpython/${mod}.out)"
    else
        status=$(field "$line" status)
        tests=$(field "$line" tests)
        failures=$(field "$line" failures)
        errors=$(field "$line" errors)
        skipped=$(field "$line" skipped)
        detail=$(echo "$line" | sed -n 's/.*|detail=\(.*\)$/\1/p')
    fi
    : "${tests:=0}" "${failures:=0}" "${errors:=0}" "${skipped:=0}"

    case "$status" in
        OK)          n_OK=$((n_OK+1)) ;;
        FAIL)        n_FAIL=$((n_FAIL+1)) ;;
        ERROR)       n_ERROR=$((n_ERROR+1)) ;;
        SKIP)        n_SKIP=$((n_SKIP+1)) ;;
        IMPORTERROR) n_IMPORTERROR=$((n_IMPORTERROR+1)) ;;
        STERROR)     n_STERROR=$((n_STERROR+1)) ;;
        TIMEOUT)     n_TIMEOUT=$((n_TIMEOUT+1)) ;;
        *)           status="CRASH"; n_CRASH=$((n_CRASH+1)) ;;
    esac

    tot_tests=$((tot_tests + tests))
    tot_failures=$((tot_failures + failures))
    tot_errors=$((tot_errors + errors))
    tot_skipped=$((tot_skipped + skipped))

    printf '  %-11s %s (t=%s f=%s e=%s s=%s)\n' "$status" "$mod" "$tests" "$failures" "$errors" "$skipped"

    printf '| %s | %s | %s | %s | %s | %s | %s |\n' \
        "$mod" "$status" "$tests" "$failures" "$errors" "$skipped" "$detail" >> "$ROWS_MD"

    [ "$first_json" -eq 0 ] && printf ',\n' >> "$ROWS_JSON"
    first_json=0
    printf '    {"module": "%s", "status": "%s", "tests": %s, "failures": %s, "errors": %s, "skipped": %s, "seconds": %s, "exit_code": %s, "detail": "%s"}' \
        "$mod" "$status" "$tests" "$failures" "$errors" "$skipped" "$secs" "$rc" "$(json_escape "$detail")" >> "$ROWS_JSON"
done

GENERATED=$(date -u +%Y-%m-%dT%H:%M:%SZ)
SUMMARY="OK $n_OK · FAIL $n_FAIL · ERROR $n_ERROR · SKIP $n_SKIP · IMPORTERROR $n_IMPORTERROR · STERROR $n_STERROR · CRASH $n_CRASH · TIMEOUT $n_TIMEOUT"

{
    echo "# CPython 3.14.4 Regression Suite Scoreboard — Grail"
    echo
    echo "Status legend: OK (all pass) · FAIL (assertion failures) · ERROR (exceptions in tests) · SKIP (all skipped / none discovered) · IMPORTERROR (module/support import failed) · STERROR (uncatchable Smalltalk error escaped) · CRASH (topaz died, e.g. SIGSEGV) · TIMEOUT."
    echo
    echo "This is a measurement harness over a curated starter set, not the full"
    echo "~480-module suite. See scripts/cpython_suite_manifest.txt and"
    echo "scripts/run_cpython_suite.sh. Per-module logs: out/cpython/<module>.out."
    echo
    echo "Run timestamp and aggregate totals are intentionally NOT committed here:"
    echo "they change on every run and would collide across concurrent sessions"
    echo "even when the sessions edit different modules.  Find them in"
    echo "out/cpython/scoreboard.json (gitignored) or this script's stdout summary."
    echo "Only the per-test rows below are committed, so unrelated work touches"
    echo "different rows and merges cleanly."
    echo
    echo "THE COMMITTED BASELINE IS CI-MEASURED (Linux x86_64), because that is"
    echo "where check_cpython_regressions.sh gates it. A local run is measured on"
    echo "whatever this machine is, and the two do not always agree: as of"
    echo "2026-08-27, test.test_traceback reads 14 fail+err on Darwin arm64 and 16"
    echo "in CI, deterministically in both -- MiscTracebackCases.test_extract_stack"
    echo "and TestTracebackFormat.test_format_stack fail only on Linux. So a local"
    echo "run reporting those rows as IMPROVED is reporting the platform, not a"
    echo "win, and committing a locally-measured board makes the nightly fail on a"
    echo "row nobody broke. Refresh the baseline from CI: run the CPython"
    echo "conformance workflow with refresh_baseline=true and merge the PR it"
    echo "opens. See .github/workflows/cpython-conformance.yml."
    echo
    echo "| Module | Status | tests | fail | err | skip | detail |"
    echo "|--------|--------|------:|-----:|----:|-----:|--------|"
    cat "$ROWS_MD"
} > "$SCOREBOARD_MD.new"

if [ "$PARTIAL" -eq 1 ]; then
    rm -f "$SCOREBOARD_MD.new"
else
    mv "$SCOREBOARD_MD.new" "$SCOREBOARD_MD"
fi

{
    echo "{"
    echo "  \"generated\": \"${GENERATED}\","
    echo "  \"gemstone\": \"${GEMSTONE##*/}\","
    echo "  \"totals\": {\"modules\": ${n_modules}, \"tests\": ${tot_tests}, \"failures\": ${tot_failures}, \"errors\": ${tot_errors}, \"skipped\": ${tot_skipped}},"
    echo "  \"status_counts\": {\"OK\": ${n_OK}, \"FAIL\": ${n_FAIL}, \"ERROR\": ${n_ERROR}, \"SKIP\": ${n_SKIP}, \"IMPORTERROR\": ${n_IMPORTERROR}, \"STERROR\": ${n_STERROR}, \"CRASH\": ${n_CRASH}, \"TIMEOUT\": ${n_TIMEOUT}},"
    echo "  \"modules\": ["
    cat "$ROWS_JSON"
    echo
    echo "  ]"
    echo "}"
} > "$SCOREBOARD_JSON"

rm -f "$ROWS_MD" "$ROWS_JSON"

echo
if [ "$PARTIAL" -eq 1 ]; then
    echo "Scoreboard: NOT rewritten (partial run of $n_modules module(s); the committed board is the full-manifest baseline)"
else
    echo "Scoreboard: $SCOREBOARD_MD"
fi
echo "JSON:       $SCOREBOARD_JSON"
echo "$SUMMARY"
printf 'TIMING | cpython-suite (%s mods, x%s) | %ds\n' "$n_modules" "$CONCURRENCY" "$((SECONDS - SUITE_T0))"
exit 0

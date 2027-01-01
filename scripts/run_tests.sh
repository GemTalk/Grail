#!/bin/bash

# This script assumes a stone is already running per the stone name defined in .topazini

# Always source .setenv when it exists.  Lets ``./scripts/run_tests.sh``
# succeed from a fresh shell without remembering to ``source .setenv`` first —
# a missing $GEMSTONE only sets $PATH up to topaz, but Grail-specific env (and
# indirectly the shim registration the committed installation depends on)
# needs the rest of .setenv too.
#
# Unconditional on purpose: .setenv is this checkout's source of truth for
# which product + stone to use, so it must win over whatever the launching
# shell exported.  Sourcing only when $GEMSTONE was unset let an inherited
# GEMSTONE silently take over — e.g. a 3.7.5 product against a worktree
# configured for gs40.  CI has no .setenv and exports its env inline, so the
# -f guard leaves that path alone.
PROJECT_ROOT=$(cd "$(dirname "$0")/.." && pwd)
if [ -f "$PROJECT_ROOT/.setenv" ]; then
    # shellcheck disable=SC1091
    source "$PROJECT_ROOT/.setenv"
fi

if [ -z "$GEMSTONE" ]; then
    echo "Error: \$GEMSTONE is not set. Set it to your GemStone installation directory (e.g., /path/to/GemStone64Bit4.0.0-arch.Darwin)."
    echo "  Tip: 'source .setenv' (if present at the project root) configures \$GEMSTONE + \$PATH."
    exit 1
fi

if [ -d /opt/gemstone/locks ]; then
  if [ -z "$GEMSTONE_GLOBAL_DIR" ]; then
    echo "using /opt/gemstone/locks"
  else
    echo "using GEMSTONE_GLOBAL_DIR = $GEMSTONE_GLOBAL_DIR"
  fi
else
  echo "directory /opt/gemstone/locks does not exist"
  if [ -z "$GEMSTONE_GLOBAL_DIR" ]; then
    echo "Error: \$GEMSTONE_GLOBAL_DIR is not set. Set it to the directory containing your GemStone locks and logs."
    exit 1
  else
    echo "using GEMSTONE_GLOBAL_DIR = $GEMSTONE_GLOBAL_DIR"
  fi
fi

# Lift the gem's transient code-gen area: a full suite run compiles enough
# Python methods + doit blocks (notably importing itsdangerous / Werkzeug /
# Flask once each) to overflow the default 20%-of-cache code space.  Topaz
# `-C` overrides take precedence over gem.conf.
#
# GEM_TEMPOBJ_CODE_SIZE is 600000 (600 MB, the most system.conf allows) because
# 300000 ran out on CI.  The code region holds every method and doit a shard
# compiles and, on Linux x86_64 only, their NATIVE code as well -- about
# three times the Mac's figure, so a Mac never comes near the cap.  Text-arm
# shard 2 died of it twice with the fatal "native code space full" (error
# 4067; runs 42327784296 and 43130377566), and on every green run between
# those two it peaked at 237-243 MB, 81% of the old cap (GRAIL_SHARD_CODE).
# What tipped it over the second time was the MIX of classes GrailShardPlan
# gave it: one new test class anywhere in the suite reshuffles the small
# classes across shards, so any PR could trip it.
#
# CACHE_SIZE governs the whole temp-object cache (new + old gen + code).
# It has been raised in step with the growing in-suite import surface to
# avoid spurious markSweep-exhaustion ("VM temporary object memory is
# full") in the late suite once the cumulative working set crosses the
# old-gen ceiling.  Vendoring Django (DjangoTestCase imports the whole
# framework once — asgiref + the ORM + template engine all load on the
# django.setup() path) pushed old gen past ~150MB, so CACHE_SIZE is now
# ~490MB (was ~195MB).  Comfortably within a 16GB host.
# GEM_TEMPOBJ_CACHE_SIZE is a CEILING the gem grows into, not a reservation,
# so raising it costs nothing until a session actually needs the room. 500000
# (~488 MB) was not enough for a sharded cold run: the gem signalled
# AlmostOutOfMemory during some import in every sweep, and importlib's
# module-body handler turns that notification into a dead module plus one red
# test (whichever test happened to be importing -- WeakReference,
# WarningRegistry, Zipfile, Twilio, WalrusPlacement have all taken the turn,
# each passing when run alone).  Resuming the notification instead is worse:
# the unload is what frees the module's AST and generated source, and without
# it two shards died on the hard "VM temporary object memory is full".  So give
# each worker headroom instead: 8 workers x ~879 MB of ceiling.
#
# 1400000 (~1.34 GB), up from 900000, for the WARM path this time.  The gem
# signals AlmostOutOfMemory at the end of a mark sweep that leaves more than
# 85% of System _tempObjSpaceMax in use -- and that maximum is about three
# quarters of CACHE_SIZE, not all of it: measured, 659 MB at 900000 and 1025
# MB at 1400000.  GRAIL_SHARD_MEM's pct= is the same ratio.  At 900000 the
# heaviest shard (index 6, which the plan always gives DjangoTestCase) ended
# at 86-89% on green merge-queue runs from 2026-11-12 on, and at 91-94% once
# #2270/#2271 reshuffled the classes -- where it failed six queue runs in two
# days, against StrEnumRebuildTestCase and
# SignatureThroughAMetaclassCallClassTestCase, on PRs that touched neither.
# The kernel's GsTestCase>>runCase turns the notification into an Error, so
# the red test is whichever one was running.  Its 611 MB reads 60% here.
# This buys headroom; GrailShardPlan balancing memory as well as time is what
# keeps one shard from collecting the heavy classes again.
#
# THIS AND THE EIGHT-PARTITION CHANGE BELOW ARE TWO FIXES FOR ONE DEFECT, found
# independently and both kept.  Partitioning lowers what a session HAS to hold;
# the ceiling raises what it MAY hold.  The default (warm) path is fixed by
# partitioning alone -- eight shards measured 75% of the old 500000 cap.  The
# cold sweep (GRAIL_TEST_COLD=1, which skips the framework deploy so every
# shard recompiles the frameworks itself) is the case that still wants the
# ceiling, and it is the sweep the IR-codegen flag-on gate runs.
#
# GEM_MAX_SMALLTALK_STACK_DEPTH IS NEW HERE, and it is an INCREASE: this script
# never set it, so every shard ran at the gem default of 1000 (nominal 128-byte
# activations).  Flag-off tolerates that; the IR path does not --
# PrivateNameManglingTestCase>>testPrivateNameMangling asserts that a private
# recursion raises a CATCHABLE RecursionError, and flag-on it escaped the
# Python ``except'' instead, failing in a shard while passing standalone.  More
# memory does not fix it (tried at 1600000: the failure is unchanged and shard
# usage falls to 33%); the depth does.
#
# 74000 was chosen from a measured window -- at 68000
# PrivateNameManglingTestCase passes but TracebackTestCase>>testRecursionContextChain
# fails; at 74000 both pass -- and the window was read as a pass/fail question
# when it was also a COST one.  THAT COST IS WHY THIS NUMBER CAME DOWN.
#
# testRecursionContextChain drives a runaway recursion to stack exhaustion and
# renders the __context__ chain it produces, so this variable also sets the
# LENGTH of that chain.  It does not get gradually slower with depth; it falls
# off a cliff.  Measured here, one variable moving:
#
#     setting     levels reached    shard 4      that one test
#     default              187        --            21.5 s
#     16000               1420       146 s          ~27 s
#     48000               4032       176 s          ~27 s
#     74000               6163     **25+ min**    **24.9 min**
#
# At 6163 levels EVERY check in that fixture runs 8-200x worse than its own
# linear extrapolation, the recursion itself included (962 ms at 1420 levels,
# 882 s at 6163).  That is a memory regime -- 6163 live exceptions each holding
# a 6163-frame traceback -- and no rendering fix reaches it: one was made
# anyway (format_exception was re-scanning the chain for a group once per link,
# O(N^2)), and it took this test from 1515 s to 1176 s at 74000 while taking it
# from 8.1 s to 1.5 s at 772 levels.  The lever that works is the depth.
#
# The cost landed on the FLAG-OFF gate, which is the only one CI runs: CI job
# `test-main (c, 4 5)` went 6 min -> 37 min across #956, against 5-14 min for
# the other three, so the PR gate's critical path roughly tripled.
#
# THE LOWER BOUND IS REAL AND ONLY A SHARD CAN SEE IT.  At 16000 the flag-on
# cold gate fails
# RecursionErrorTestCase>>testReflexiveDictComparisonRaisesACatchableRecursionError
# ("raised RecursionError instead") -- and that test PASSES STANDALONE at 16000,
# at 24000, at 32000 and at 48000, so probing it alone finds no bound at all.
# Same shape as the test the depth was raised for.  Bisected with whole gate
# runs instead: 16000 red, 32000 green (8/8, shard 4 = 158 s), 48000 green in
# BOTH arms -- flag-on cold 8/8 6662 passed, flag-off 8/8 6662 passed.
#
# 48000 is the value here because it keeps the margin on both sides: two thirds
# of what 74000 gave the tests that need depth, and 4032 levels is comfortably
# short of the regime that starts somewhere between 4032 and 6163.
# run_cpython_suite.sh keeps 74000 -- a different corpus with different
# evidence, and nothing measured here says anything about it.
TOPAZ_CFG="GEM_TEMPOBJ_CODE_SIZE=600000;GEM_TEMPOBJ_CACHE_SIZE=1400000;GEM_MAX_SMALLTALK_STACK_DEPTH=48000;"

EXIT=0

# IR STRICT MODE (P1.4 of the IR-only codegen plan): a def the IR eligibility
# check admits but whose IR build fails, or one refused for a broken internal
# invariant (an ``invariant:'' census row), RAISES a SystemError naming the def
# instead of silently compiling through the text path.  Users keep the silent
# fallback -- GRAIL_IR_STRICT is unset for them -- but the suite turns it on, so
# a new fallback fails the test that meets it rather than passing on the text
# path unnoticed.  Every session below inherits it: the framework deploy, the
# shards and the secondary sessions.  It does nothing on the text arm
# (GRAIL_IR_CODEGEN=0), where nothing is built through IR.  An explicit
# GRAIL_IR_STRICT=0 opts a run out; the shards' GRAIL_SHARD_IR lines then still
# count what fell back.
if [ -z "${GRAIL_IR_STRICT+x}" ]; then
  export GRAIL_IR_STRICT=1
fi

# --- Phase timing -----------------------------------------------------------
# Almost all of the CI wall-clock is in this script (install.sh is seconds), so
# print a per-phase breakdown.  Uses the portable bash `SECONDS` builtin (whole
# seconds; works identically on macOS and the Linux CI image -- BSD `date` has
# no %N).  Every line is prefixed `TIMING |` so it greps cleanly out of a log.
# `timed LABEL cmd...` wraps a single command: put env/redirects INSIDE the
# wrapped command (e.g. `env LC_ALL=C topaz ... < /dev/null`) so nothing leaks
# into the calling shell, and it preserves the command's exit status for the
# usual `|| EXIT=$?`.
SUITE_T0=$SECONDS
timed() {
  local label="$1"; shift
  local t0=$SECONDS rc=0
  "$@" || rc=$?
  printf 'TIMING | %-26s | %4ds\n' "$label" "$((SECONDS - t0))"
  return $rc
}

# Framework deployment (DEFAULT): deploy the heavy closures
# (flask/werkzeug/jinja2/twilio) once so the flag-on shards below warm-bind
# them instead of recompiling per shard (docs/Persistent_Modules_and_
# Classes.md par.4.1/par.10). Measured: full gate 194s -> 104s. Idempotent:
# ~23s cold, ~10ms on a source-hash match, so re-running is cheap. The
# suite runs clean warm (3014/3014) because fixtures are never deployed
# (their per-test re-imports stay cold) and every test that resets a
# framework module is deploy-aware (___resetImportedFramework___).
# GRAIL_TEST_COLD=1 skips the deploy, so nothing is committed for the shards
# to bind and everything recompiles -- the escape hatch and the warm-vs-cold
# discrepancy check.  (It works by NOT deploying, not by a feature flag: what
# is warm and what is cold is decided entirely by what has been committed.)
if [ -z "${GRAIL_TEST_COLD:-}" ]; then
  DEPLOY_T0=$SECONDS
  "$PROJECT_ROOT/scripts/deploy_frameworks.sh" "$PROJECT_ROOT/out/deployFrameworks.log" "$TOPAZ_CFG" 2>&1 || EXIT=1
  printf 'TIMING | %-26s | %4ds\n' "framework-deploy" "$((SECONDS - DEPLOY_T0))"
fi

# Main SUnit suite, sharded across GRAIL_TEST_WORKERS parallel topaz sessions
# (default 8; set GRAIL_TEST_WORKERS=1 for the classic single-session run).
#
# EIGHT, NOT FOUR, AND FOR MEMORY RATHER THAN TIME.  Each shard is a SESSION,
# and a session's temporary object memory is capped (TOPAZ_CFG below,
# GEM_TEMPOBJ_CACHE_SIZE) -- so the partition count decides how much of the
# corpus one session compiles, and therefore how close it runs to that cap.
# At four partitions the heaviest shard ended at 96% of it: no headroom, and
# CI duly began failing with AlmostOutOfMemory (notification 6013) reported
# against a different innocent test on every run.  Measured on one machine,
# same suite, from the GRAIL_SHARD_MEM lines runTestsShard.gs now emits:
#
#     partitions   heaviest shard        all 6533 tests
#     4            352 MB   96% used     pass
#     8            277 MB   75% used     pass
#
# It does not halve, because one shard's cost is dominated by a few
# framework-heavy classes that no partitioning splits further -- but 75% is
# the difference between a suite with headroom and one that fails whenever
# anything is added to it.
# Each worker runs a disjoint, complete slice of the PythonTestCase classes
# (GrailShardPlan: whole classes, longest first, by the measured times in
# tests/scripts/shard_timings.txt -- refresh them with
# scripts/refresh_shard_timings.py), so the framework-heavy classes (Flask,
# Django, ...) compile their imports on ONE shard rather than once per shard.  Besides the wall-clock win this is a
# genuine multi-session concurrency exercise against a single stone.  The
# suite does not commit, so the shards share the committed image read-only.
WORKERS="${GRAIL_TEST_WORKERS:-8}"
# Which of the WORKERS partitions THIS invocation runs (space-separated shard
# indices; default all).  The partition COUNT is always WORKERS, so the stable
# class->shard mapping in runTestsShard.gs is identical no matter how the shards
# are divided.  CI splits them across parallel runner jobs by setting e.g.
# GRAIL_TEST_SHARDS="0 1" on one runner and "2 3" on another, roughly halving
# the (dominant) shard wall-clock.  Note that this is only about which runner
# HOSTS a session: every shard is its own session either way, so regrouping
# jobs changes wall-clock and never the per-session memory the cap applies to.
# Only WORKERS changes that.
SHARDS="${GRAIL_TEST_SHARDS:-$(seq 0 $((WORKERS-1)))}"
N_SHARDS=$(set -- $SHARDS; echo "$#")

# CLASSES THAT RUN IN A SESSION OF THEIR OWN, beside the shards rather than in
# them (PythonTestCase class >> runsInAFreshSession).  The CPython-fixture
# classes build classes by the thousand, and the VM does not reclaim those, so
# in a shard each one was slowed by everything before it and slowed everything
# after: ValueOrDefByMroTestCase took 714s in a CI shard and 20s in a session of
# its own (CPythonFixtureTestCase says more).  GrailShardPlan still places each
# on one shard -- that is how this run knows which are its own -- but the shard
# does not run it: tests/scripts/listFreshClasses.gs names them, and
# scripts/run_isolated_classes.sh runs each in a new session WHILE the shards
# run.  A CI runner has spare cores for them: four, against two shards.
# Their results join the shards' below: the suite line, the coverage check,
# the IR fallback count.  GRAIL_FRESH_JOBS caps how many run at once (default
# the CPUs the shards leave, at least 1 and at most 4).
FRESH_PLAN="$PROJECT_ROOT/out/fresh_classes.out"
FRESH_OUT="$PROJECT_ROOT/out/fresh_classes"
mkdir -p "$PROJECT_ROOT/out"
rm -rf "$FRESH_PLAN" "$FRESH_OUT" "$PROJECT_ROOT/out/fresh_classes_run.out"
GRAIL_DIR="$PROJECT_ROOT" GRAIL_TEST_WORKERS="$WORKERS" LC_ALL=C \
  topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/listFreshClasses.gs < /dev/null 2>&1 \
  | grep '^GRAIL_FRESH_' > "$FRESH_PLAN"
FRESH_CLASSES=""
if grep -q '^GRAIL_FRESH_PLAN|' "$FRESH_PLAN"; then
  # This run's own, longest first (the listing's order).
  FRESH_CLASSES=$(awk -F'|' -v shards=" $(echo $SHARDS) " \
    '$1 == "GRAIL_FRESH_CLASS" && index(shards, " " $2 " ") { print $3 }' "$FRESH_PLAN")
else
  # Not a pass: the shards leave these classes out whatever happens here.
  echo "ERROR: could not list the fresh-session classes (tests/scripts/listFreshClasses.gs); they will not run" >&2
  EXIT=1
fi
FRESH_N=$(printf '%s\n' $FRESH_CLASSES | grep -c . || true)
CPUS=$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.logicalcpu 2>/dev/null || echo 2)
FRESH_JOBS="${GRAIL_FRESH_JOBS:-$(( CPUS - N_SHARDS ))}"
[ "$FRESH_JOBS" -ge 1 ] 2>/dev/null || FRESH_JOBS=1
[ "$FRESH_JOBS" -gt 4 ] && FRESH_JOBS=4
[ "$FRESH_JOBS" -gt "$FRESH_N" ] && FRESH_JOBS=$FRESH_N

# PREFLIGHT: refuse a run the stone has no room to finish.
#
# The stone's concurrent-session limit counts its OWN permanent gems.  Measured
# on gs40 (Community Edition, StnMaxSessions=10): `reclaimgcgem' and
# `symbolgem' hold two slots from the moment the stone starts, leaving EIGHT --
# exactly the shard count.  A solo, correctly serialized run therefore fits with
# ZERO headroom, and any single extra session (an editor's Jasper/MCP session, a
# topaz probe, another worktree's install.sh) costs a SHARD its login instead.
#
# A shard that cannot log in does not fail -- it contributes nothing, is not
# counted, and the total still reads green.  So the check has to happen HERE,
# before the shards race for the last slot: afterwards the measurement is
# already spoiled and only the shard accounting reveals it.
#
# Advisory-by-refusal, with an escape hatch: set GRAIL_ALLOW_TIGHT_SESSIONS=1 to
# proceed anyway (the run is then explicitly not a gate result).  A probe that
# cannot reach the stone WARNS and continues -- this check must never be the
# thing that breaks a working run.
if [ -z "${GRAIL_ALLOW_TIGHT_SESSIONS:-}" ]; then
  BUDGET=$(LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/checkSessionBudget.gs < /dev/null 2>/dev/null \
           | sed -n 's/.*GRAIL_SESSION_BUDGET|max=\([0-9]*\)|inuse=\([0-9]*\)|free=\([0-9]*\).*/\1 \2 \3/p')
  if [ -n "$BUDGET" ]; then
    # shellcheck disable=SC2086
    set -- $BUDGET
    echo "stone sessions: max=$1 in-use=$2 free-for-shards=$3 (need $N_SHARDS, and $FRESH_JOBS for fresh-session classes)"
    # The fresh-session classes need one session at least; with fewer free
    # than they asked for, they run fewer at a time.
    if [ "$3" -lt $(( N_SHARDS + (FRESH_JOBS > 0 ? 1 : 0) )) ]; then
      echo "ERROR: only $3 session(s) free but $N_SHARDS shards and $FRESH_JOBS fresh-session class(es) are about to launch." >&2
      echo "       $((N_SHARDS - $3)) shard(s) would fail to log in, contribute nothing," >&2
      echo "       and leave a GREEN total that is not a gate result." >&2
      echo "       Close other stone sessions (editor/MCP sessions, other worktrees)," >&2
      echo "       or set GRAIL_ALLOW_TIGHT_SESSIONS=1 to run anyway." >&2
      exit 1
    elif [ "$3" -lt $(( N_SHARDS + FRESH_JOBS )) ]; then
      FRESH_JOBS=$(( $3 - N_SHARDS ))
      echo "running $FRESH_JOBS fresh-session class(es) at a time, for the sessions free"
    fi
  else
    echo "warning: could not read the stone session budget; shard logins are unverified" >&2
  fi
fi

# Hold each shard's launch while the MACHINE is busy -- other worktrees'
# suites included -- rather than piling on until tests time out
# (scripts/launch_gate.sh says when and why; GRAIL_MAX_LOAD=0 turns it off).
. "$PROJECT_ROOT/scripts/launch_gate.sh"
launch_gate_init "$N_SHARDS"

SHARD_T0=$SECONDS
mkdir -p "$PROJECT_ROOT/out"
rm -f "$PROJECT_ROOT"/out/shard_*.out
SHARD_PIDS=()
for i in $SHARDS; do
  launch_gate "shard $i" "${#SHARD_PIDS[@]}"
  # Head each log with every GRAIL_* variable the shard inherits, so it can be
  # re-run by hand with the same switches (#1039): runTestsShard.gs prints the
  # two this loop sets, but not the modes taken from the caller's environment
  # (GRAIL_IR_CODEGEN=0 and friends), and re-running without one silently
  # tests the other arm. A name not listed is unset, i.e. at its default.
  # `exec` keeps $! the topaz PID, as it was before the subshell.
  ( export GRAIL_TEST_WORKERS="$WORKERS" GRAIL_TEST_SHARD="$i"
    echo "GRAIL_* environment (unlisted = unset):"
    env | grep '^GRAIL_' | sort | sed 's/^/  /'
    LC_ALL=C exec topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runTestsShard.gs < /dev/null
  ) > "$PROJECT_ROOT/out/shard_$i.out" 2>&1 &
  SHARD_PIDS+=("$!")
done
# Beside the shards, not after them.  GRAIL_TEST_COLD=1 only skips the runner's
# own framework deploy: this run has already deployed (or deliberately not),
# and that committed state is what every session binds, these included.
FRESH_PID=""
if [ "$FRESH_N" -gt 0 ]; then
  ( export GRAIL_ISOLATED_OUT="$FRESH_OUT" GRAIL_ISOLATED_JOBS="$FRESH_JOBS" GRAIL_TEST_COLD=1
    # shellcheck disable=SC2086
    exec "$PROJECT_ROOT/scripts/run_isolated_classes.sh" $FRESH_CLASSES
  ) > "$PROJECT_ROOT/out/fresh_classes_run.out" 2>&1 &
  FRESH_PID=$!
fi
for pid in "${SHARD_PIDS[@]}"; do
  wait "$pid" || EXIT=$?
done
SHARDS_DONE=$SECONDS
FRESH_RC=0
if [ -n "$FRESH_PID" ]; then
  wait "$FRESH_PID" || FRESH_RC=$?
fi
launch_gate_summary
# Aggregate shard results into one summary line (portable: no gawk-isms) and
# surface any per-shard failures/errors.
S_RUN=0; S_PASS=0; S_FAIL=0; S_ERR=0; S_SEEN=0
IR_FALLBACKS=0; IR_INVARIANTS=0; IR_STRICT_SHARDS=0
SHARD_MS=""
SHARD_TEMP=""
SHARD_CODE=""
PLAN_MS=""
PLAN_KB=""
DIGESTS=""
SUITE_TESTS=""
SKIPS=""
for i in $SHARDS; do
  f="$PROJECT_ROOT/out/shard_$i.out"
  line=$(grep GRAIL_SHARD_RESULT "$f" 2>/dev/null)
  if [ -z "$line" ]; then
    echo "  shard $i: NO RESULT (crash) -- see out/shard_$i.out"; EXIT=1; continue
  fi
  S_SEEN=$((S_SEEN+1))
  # The result printString singularizes a count of 1 ("1 error" vs "N
  # errors"), so match the optional plural -- otherwise a shard with exactly
  # one error fails to parse and breaks the whole aggregation.
  nums=$(echo "$line" | sed -E 's/.*\|([0-9]+) run, ([0-9]+) passed, ([0-9]+) failed, ([0-9]+) errors?.*/\1 \2 \3 \4/')
  # shellcheck disable=SC2086
  set -- $nums
  S_RUN=$((S_RUN+$1)); S_PASS=$((S_PASS+$2)); S_FAIL=$((S_FAIL+$3)); S_ERR=$((S_ERR+$4))
  # Per-shard seconds.  The shards run CONCURRENTLY, so the phase total below
  # is roughly the SLOWEST shard, not their sum -- without the individual
  # numbers a skewed phase gives no clue which shard to move work off.
  ms=$(echo "$line" | sed -n -E 's/.*\|ms=([0-9]+)\|.*/\1/p')
  [ -n "$ms" ] && SHARD_MS="$SHARD_MS $i=$((ms / 1000))s"
  # Per-shard memory, against each of the two caps in TOPAZ_CFG: temporary
  # object memory (GRAIL_SHARD_MEM, at the end) and the code region
  # (GRAIL_SHARD_CODE, its peak).  Printed in the job log, so CI's numbers can
  # be read without downloading the shard logs.
  temp=$(grep '^GRAIL_SHARD_MEM|' "$f" 2>/dev/null | head -1)
  [ -n "$temp" ] && SHARD_TEMP="$SHARD_TEMP $i=$(echo "$temp" | sed -n -E 's/.*\|usedMB=([0-9]+)\|pct=([0-9]+).*/\1MB\/\2%/p')"
  code=$(grep '^GRAIL_SHARD_CODE|' "$f" 2>/dev/null | head -1)
  if [ -n "$code" ]; then
    peak=$(echo "$code" | sed -n -E 's/.*\|peakKB=([0-9]+)\|.*/\1/p')
    SHARD_CODE="$SHARD_CODE $i=$((peak / 1024))MB/$(echo "$code" | sed -n -E 's/.*\|pct=([0-9]+).*/\1/p')%"
  fi
  # The partition each shard ran (GrailShardPlan): its digest, its planned
  # seconds and the size of the WHOLE suite as that shard saw it.  Checked
  # below: every shard must have run the same partition, and when all of them
  # ran here, their counts must add up to the whole suite.
  plan=$(grep '^GRAIL_SHARD_PLAN|' "$f" 2>/dev/null | head -1)
  if [ -n "$plan" ]; then
    DIGESTS="$DIGESTS $(echo "$plan" | sed -n -E 's/.*\|digest=([0-9]+)\|.*/\1/p')"
    SUITE_TESTS="$SUITE_TESTS $(echo "$plan" | sed -n -E 's/.*\|suiteTests=([0-9]+).*/\1/p')"
    pms=$(echo "$plan" | sed -n -E 's/.*\|plannedMs=([0-9]+)\|.*/\1/p')
    [ -n "$pms" ] && PLAN_MS="$PLAN_MS $i=$((pms / 1000))s"
    pkb=$(echo "$plan" | sed -n -E 's/.*\|plannedKB=([0-9]+)\|.*/\1/p')
    [ -n "$pkb" ] && [ "$pkb" -gt 0 ] && PLAN_KB="$PLAN_KB $i=$((pkb / 1024))MB"
  fi
  # runTestsShard.gs tags EVERY line of its defect report (header, message,
  # stack, repro) with this marker precisely so one line-oriented grep recovers
  # the whole multi-line block -- a Python traceback or a stack report would
  # otherwise be truncated to its first line.
  grep -E "^GRAIL_DEFECT\|" "$f" | sed 's/^GRAIL_DEFECT|/  /'
  # A between-class mark sweep found the session past the AlmostOutOfMemory
  # threshold (runTestsShard.gs re-arms it, so a test that crosses it later
  # still fails).  Not a failure in itself; the shard's plan is overloaded.
  grep -E "^GRAIL_SHARD_MEM_WARNING\|" "$f" | sed "s/^GRAIL_SHARD_MEM_WARNING|/  shard $i: past the AlmostOutOfMemory threshold between classes: /"
  # IR fallbacks over the whole shard session (P1.4).  In strict mode each
  # one already raised in the test that met it; a count here means one was
  # raised and SWALLOWED (an ``except Exception'' around an import), so it is
  # failed below rather than trusted.
  irl=$(grep '^GRAIL_SHARD_IR|' "$f" 2>/dev/null | head -1)
  if [ -n "$irl" ]; then
    irf=$(echo "$irl" | sed -n -E 's/.*\|fallbacks=([0-9]+)\|.*/\1/p')
    iri=$(echo "$irl" | sed -n -E 's/.*\|invariants=([0-9]+)\|.*/\1/p')
    irs=$(echo "$irl" | sed -n -E 's/.*\|strict=([a-z]+)\|.*/\1/p')
    IR_FALLBACKS=$((IR_FALLBACKS + ${irf:-0})); IR_INVARIANTS=$((IR_INVARIANTS + ${iri:-0}))
    [ "$irs" = true ] && IR_STRICT_SHARDS=$((IR_STRICT_SHARDS + 1))
    if [ "${irf:-0}" -gt 0 ] || [ "${iri:-0}" -gt 0 ]; then
      echo "  shard $i: IR fell back ${irf:-0} time(s), ${iri:-0} invariant refusal(s) -- $(echo "$irl" | sed -n -E 's/.*\|lastError=(.*)/last: \1/p')"
    fi
  fi
  # Tests a class's #skippedTests left out of the suite on this gem (GemStone's
  # SUnit has no skip, so they are simply not in the run count).  The owning
  # shard names each one once; they are listed under the summary line below.
  SKIPS="$SKIPS$(grep -E "^GRAIL_SKIP\|" "$f" | sed 's/^GRAIL_SKIP|/  skipped: /; s/|/ -- /')
"
done
# The fresh-session classes' results join the shards'.  Each class's time goes
# to out/fresh_classes.out as GRAIL_FRESH_CLASS_TIME|<owning shard>|<class>|
# <ms>|<tests>, for scripts/refresh_shard_timings.py.  A class that never
# reported (crash, refused login, timeout) is NO RESULT, as a shard would be.
F_SEEN=0; F_RUN=0; F_PASS=0; F_FAIL=0; F_ERR=0
if [ "$FRESH_N" -gt 0 ]; then
  echo "fresh-session classes ($FRESH_N, $FRESH_JOBS at a time, beside the shards; out/fresh_classes_run.out):"
  grep -E '^(ok|FAILED) ' "$PROJECT_ROOT/out/fresh_classes_run.out" 2>/dev/null | sed 's/^/  /'
fi
for cls in $FRESH_CLASSES; do
  f="$FRESH_OUT/$cls.out"
  line=$(grep '^GRAIL_CLASS_RESULT|' "$f" 2>/dev/null | head -1)
  if [ -z "$line" ]; then
    echo "  fresh-session class $cls: NO RESULT -- see out/fresh_classes/$cls.out"; EXIT=1; continue
  fi
  F_SEEN=$((F_SEEN+1))
  nums=$(echo "$line" | sed -E 's/.*\|([0-9]+) run, ([0-9]+) passed, ([0-9]+) failed, ([0-9]+) errors?.*/\1 \2 \3 \4/')
  # shellcheck disable=SC2086
  set -- $nums
  F_RUN=$((F_RUN+$1)); F_PASS=$((F_PASS+$2)); F_FAIL=$((F_FAIL+$3)); F_ERR=$((F_ERR+$4))
  owner=$(awk -F'|' -v c="$cls" '$1 == "GRAIL_FRESH_CLASS" && $3 == c { print $2; exit }' "$FRESH_PLAN")
  ms=$(echo "$line" | sed -n -E 's/.*\|ms=([0-9]+)\|.*/\1/p')
  tests=$(echo "$line" | sed -n -E 's/.*\|tests=([0-9]+)\|.*/\1/p')
  echo "GRAIL_FRESH_CLASS_TIME|$owner|$cls|${ms:-0}|${tests:-0}" >> "$FRESH_PLAN"
  grep -E "^GRAIL_DEFECT\|" "$f" | sed 's/^GRAIL_DEFECT|/  /'
  irl=$(grep '^GRAIL_CLASS_IR|' "$f" 2>/dev/null | head -1)
  irf=$(echo "$irl" | sed -n -E 's/.*\|fallbacks=([0-9]+)\|.*/\1/p')
  iri=$(echo "$irl" | sed -n -E 's/.*\|invariants=([0-9]+).*/\1/p')
  IR_FALLBACKS=$((IR_FALLBACKS + ${irf:-0})); IR_INVARIANTS=$((IR_INVARIANTS + ${iri:-0}))
  if [ "${irf:-0}" -gt 0 ] || [ "${iri:-0}" -gt 0 ]; then
    echo "  fresh-session class $cls: IR fell back ${irf:-0} time(s), ${iri:-0} invariant refusal(s)"
  fi
done
if [ "$FRESH_N" -gt 0 ]; then
  echo "fresh-session classes: $F_SEEN of $FRESH_N reported: $F_RUN run, $F_PASS passed, $F_FAIL failed, $F_ERR errors"
  # The runner fails a run it judged incomplete or red on grounds the counts
  # above do not show -- sessions that did not all start equally empty.
  [ "$FRESH_RC" -ne 0 ] && { echo "  the fresh-session runner failed (exit $FRESH_RC): see out/fresh_classes_run.out"; EXIT=1; }
fi
S_RUN=$((S_RUN+F_RUN)); S_PASS=$((S_PASS+F_PASS)); S_FAIL=$((S_FAIL+F_FAIL)); S_ERR=$((S_ERR+F_ERR))
# The listing planned what the shards planned, or a class could run twice or
# not at all: its digest joins theirs in the check below.
fd=$(sed -n -E 's/^GRAIL_FRESH_PLAN\|digest=([0-9]+)\|.*/\1/p' "$FRESH_PLAN" | head -1)
[ -n "$fd" ] && DIGESTS="$DIGESTS $fd"
# REPORT THE SHARDS THAT ANSWERED, NOT THE ONES WE ASKED FOR.  This line used
# to print $N_SHARDS -- the count REQUESTED -- so a run in which half the shards
# never logged in still announced "sharded: 8 of x8" above a green total.  That
# is the vacuous pass the stone-session limit produces, and it is the line a
# human reads: on 2026-09-20 a run printed "8 of x8: 3408 run, 3408 passed, 0
# failed, 0 errors" with four NO RESULT lines directly above it.  $S_SEEN knew
# the truth and only ever reached the exit code, which a scrollback does not
# show.  An incomplete run now says so in the same breath as its total, so the
# number can never be quoted as a gate result on its own.
if [ "$S_SEEN" -ne "$N_SHARDS" ] || [ "$F_SEEN" -ne "$FRESH_N" ]; then
  echo "main suite INCOMPLETE (only $S_SEEN of $N_SHARDS shards and $F_SEEN of $FRESH_N fresh-session classes reported; x$WORKERS partitions): $S_RUN run, $S_PASS passed, $S_FAIL failed, $S_ERR errors"
  echo "  NOT A GATE RESULT -- $((N_SHARDS - S_SEEN)) shard(s) and $((FRESH_N - F_SEEN)) fresh-session class(es) contributed nothing. Check out/shard_*.out and out/fresh_classes/ for 'Login failed' (stone session limit)."
else
  echo "main suite (sharded: $S_SEEN of x$WORKERS): $S_RUN run, $S_PASS passed, $S_FAIL failed, $S_ERR errors"
fi
# The summary line above is left exactly as it was (other tooling reads it);
# skips get lines of their own beneath it.
printf '%s' "$SKIPS" | grep -v '^$' || true
printf 'TIMING | %-26s | %4ds\n' "sunit shards [$SHARDS]" "$((SHARDS_DONE - SHARD_T0))"
if [ "$FRESH_N" -gt 0 ]; then
  fresh_s=$(sed -n -E 's/^TIMING \| isolated classes +\| *([0-9]+)s.*/\1/p' "$PROJECT_ROOT/out/fresh_classes_run.out" | head -1)
  printf 'TIMING | %-26s | %4ds\n' "  fresh-session classes" "${fresh_s:-0}"
fi
printf 'TIMING | %-26s | %4ds\n' "  shards + fresh, wall" "$((SECONDS - SHARD_T0))"
[ -n "$SHARD_MS" ] && printf 'TIMING | %-26s |%s\n' "  per shard (concurrent)" "$SHARD_MS"
[ -n "$PLAN_MS" ] && printf 'TIMING | %-26s |%s\n' "  planned (shard_timings)" "$PLAN_MS"
[ -n "$SHARD_TEMP" ] && printf 'MEMORY | %-26s |%s\n' "temp objects, by shard" "$SHARD_TEMP"
[ -n "$PLAN_KB" ] && printf 'MEMORY | %-26s |%s\n' "  planned (shard_timings)" "$PLAN_KB"
[ -n "$SHARD_CODE" ] && printf 'MEMORY | %-26s |%s\n' "code region peak, by shard" "$SHARD_CODE"
# EVERY TEST EXACTLY ONCE.  The shards never talk to each other: each builds
# the same GrailShardPlan and runs its own part, so the only way a test can run
# twice or not at all is for two shards to have built DIFFERENT plans (a
# different timings file, reserve or suite).  Their digests say whether they
# did.  When every partition ran here (not CI, where each runner hosts one),
# the counts must also add up to the suite every shard saw.
N_DIGESTS=$(printf '%s\n' $DIGESTS | sort -u | grep -c . || true)
if [ "$N_DIGESTS" -gt 1 ]; then
  echo "ERROR: the shards ran $N_DIGESTS different partitions (digests:$DIGESTS); some tests may have run twice or not at all" >&2
  EXIT=1
fi
N_SUITE=$(printf '%s\n' $SUITE_TESTS | sort -u | grep -c . || true)
if [ "$N_SUITE" -gt 1 ]; then
  echo "ERROR: the shards saw suites of different sizes:$SUITE_TESTS" >&2
  EXIT=1
elif [ "$N_SUITE" -eq 1 ] && [ "$S_SEEN" -eq "$WORKERS" ]; then
  SUITE_N=$(printf '%s\n' $SUITE_TESTS | head -1)
  if [ "$S_RUN" -ne "$SUITE_N" ]; then
    echo "ERROR: the $WORKERS shards and $FRESH_N fresh-session classes ran $S_RUN tests but the suite holds $SUITE_N" >&2
    EXIT=1
  else
    echo "coverage: the $WORKERS shards and $FRESH_N fresh-session classes ran all $SUITE_N tests of the suite, each once (one partition, digest$(printf '%s\n' $DIGESTS | head -1 | sed 's/^/ /'))"
  fi
fi
# ZERO IR FALLBACKS (P1.4).  Strict mode raises each one in its test; this is
# the check that none was raised and swallowed.  Only a strict run is held to
# it -- without strict mode a fallback is still the documented, correct text
# compile -- and the line is printed either way so a non-strict run says what
# it would have failed.
echo "IR fallbacks (all shards): $IR_FALLBACKS fallback(s), $IR_INVARIANTS invariant refusal(s); strict mode in $IR_STRICT_SHARDS of $S_SEEN shard(s)"
# Class-method install statements by outcome, summed over the shards
# (GRAIL_SHARD_II, P4.6a): informational, nothing fails on it.
II_SUM=$(grep -h '^GRAIL_SHARD_II|' "$PROJECT_ROOT"/out/shard_*.out 2>/dev/null | tr '|' '\n' | grep '=' | grep -v '^idx=' \
  | awk -F= '{n[$1]+=$2} END {for (k in n) printf "%s=%d ", k, n[k]}' | tr ' ' '\n' | sort | tr '\n' ' ' || true)
if [ -n "$II_SUM" ]; then echo "IR class-method installs (all shards): $II_SUM"; fi
# Doits by path, summed over the shards (GRAIL_SHARD_DOIT, plan P5.2): how many
# exec/eval/REPL/SUnit doits ran through IR (built) and how many as text, and
# why.  Informational until P5.5, when a doit on the text path is an error.
DOIT_SUM=$(grep -h '^GRAIL_SHARD_DOIT|' "$PROJECT_ROOT"/out/shard_*.out 2>/dev/null | tr '|' '\n' | grep '=' | grep -v '^idx=' \
  | awk -F= '{n[$1]+=$2} END {for (k in n) printf "%s=%d ", k, n[k]}' | tr ' ' '\n' | sort | tr '\n' ' ' || true)
if [ -n "$DOIT_SUM" ]; then echo "IR doits (all shards): $DOIT_SUM"; fi
if [ "$IR_STRICT_SHARDS" -gt 0 ] && [ $((IR_FALLBACKS + IR_INVARIANTS)) -gt 0 ]; then
  echo "ERROR: strict mode is on and the IR path fell back $IR_FALLBACKS time(s) and refused $IR_INVARIANTS def(s) for a broken invariant" >&2
  EXIT=1
fi
if [ "$S_SEEN" -ne "$N_SHARDS" ] || [ "$F_SEEN" -ne "$FRESH_N" ] || [ "$S_FAIL" -ne 0 ] || [ "$S_ERR" -ne 0 ]; then EXIT=1; fi

# THE FOLLOW-UP CHECKS: everything below runs after the shards, one check at a
# time, each a session or a shell driver of its own.  None of them depends on
# which shards ran here, so a run split over several runners need not repeat
# them on each: GRAIL_FOLLOWUP_PART="K/N" runs every Nth one, starting with the
# Kth (from 0), and N runners with K = 0..N-1 run each exactly once.  CI sets
# it; unset, all of them run, in order.  They took 213 to 250 seconds of every
# CI job when each job ran them all (2027-01-01).
FOLLOWUP_K=0; FOLLOWUP_N=1
if [ -n "${GRAIL_FOLLOWUP_PART:-}" ]; then
  if [[ "$GRAIL_FOLLOWUP_PART" =~ ^([0-9]+)/([0-9]+)$ ]] && [ "${BASH_REMATCH[1]}" -lt "${BASH_REMATCH[2]}" ]; then
    FOLLOWUP_K="${BASH_REMATCH[1]}"; FOLLOWUP_N="${BASH_REMATCH[2]}"
  else
    # Running all of them is the safe reading of a part that means nothing.
    echo "ERROR: GRAIL_FOLLOWUP_PART=$GRAIL_FOLLOWUP_PART is not K/N with K < N; running every follow-up check" >&2
    EXIT=1
  fi
fi
FOLLOWUP_I=0; FOLLOWUP_RAN=0
FOLLOWUP_T0=$SECONDS
followup() {
  local i=$FOLLOWUP_I
  FOLLOWUP_I=$((FOLLOWUP_I + 1))
  [ $((i % FOLLOWUP_N)) -eq "$FOLLOWUP_K" ] || return 0
  FOLLOWUP_RAN=$((FOLLOWUP_RAN + 1))
  timed "$@"
}

# Run embedded CPython tests in a separate session (can't coexist with shim)
followup "cpython-embedded" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runCPythonTests.gs < /dev/null || EXIT=$?

# Regression for commit 4a46289 (boxed SrePattern/SreMatch C pointers). The
# bug only manifests across a commit + session boundary, so it can't live in
# the in-session SUnit suite -- this script commits a pattern/match, re-logs
# in to fault them with a NULL CPointer, asserts the guards signal instead of
# SEGVing, then removes the key and commits to leave the repository clean.
followup "issue2-sre-ptr" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runIssue2Test.gs < /dev/null || EXIT=$?

# Functional test for gemstone.system.commit()/abort() (env-1 class-side
# methods on System reached via the gemstone module). Commit/abort cannot
# run inside the in-session SUnit suite -- this script commits a value via
# gemstone.system.commit(), re-logs in to verify persistence, discards an
# uncommitted overwrite via gemstone.system.abort(), then removes the key
# and commits to leave the repository clean.
followup "gemstone-system" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runGemstoneSystemTest.gs < /dev/null || EXIT=$?

# Functional test for the gemdb module (the public Python persistence API:
# gemdb.root, gemdb.transaction(), commit/abort/refresh and their guard
# rails). Commits and aborts, so it cannot live in the in-session SUnit
# suite; session 2 asserts the fresh-session properties (import leaves
# nothing to commit; committed values visible). The commit-conflict path
# needs two concurrent sessions and lives in run_gemdb_conflict_test.sh.
followup "gemdb" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runGemdbTest.gs < /dev/null || EXIT=$?
followup "gemdb-conflict" tests/scripts/run_gemdb_conflict_test.sh || EXIT=$?
# How much temporary memory a call across the C-extension shim leaves behind
# (docs/Shim_Memory.md, Step 0): a SHIM-MEMORY line with bytes per call. It
# reports and does not fail until a later step gives it a threshold; it fails
# only when the workload cannot run. Its own session, because it measures one.
followup "shim-memory" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runShimMemoryTest.gs < /dev/null || EXIT=$?
# contextvars' current Context, and a committed regex's recompiled pointer,
# are per-session state: two RPC sessions set one ContextVar and do Decimal
# arithmetic with overlapping transactions, and every commit must succeed.
followup "contextvars-session" tests/scripts/run_contextvars_session_test.sh || EXIT=$?
# The CPython shim across logout + login in ONE linked gem: a dlopen'd
# extension initialised in an earlier session must be refused with an
# ImportError (it used to segfault the gem), and the shim's built-in modules
# must keep working (docs/Support_Pydantic.md, W8).
followup "shim-relogin" tests/scripts/run_shim_relogin_test.sh || EXIT=$?

# Durable execution on GemStone continuations (stdlib durable, docs/Durable_Execution.md):
# one workflow crosses six gems -- parked on sleep() and recv(), resumed by
# timer and by send(), and one gem is kill -9ed after a checkpoint so another
# recovers it from the committed continuation.  Each phase is its own `grail`
# gem, so it lives in a shell driver rather than SUnit.
followup "durable" tests/scripts/run_durable_test.sh || EXIT=$?
# A program's change to a Grail-shipped module (stdlib, gemdb, durable) stays
# in its session (Persistent_Modules D14): one gem patches and commits, the
# next must see the modules as shipped.  Two gems, so a shell driver.
followup "module-globals" tests/scripts/run_module_globals_test.sh || EXIT=$?
# What exec() binds dies with its namespace (test_generators'
# test_generator_resurrect), and GrailMethodTable lets a dead method go.  Fresh
# gems, not SUnit: near a shard's memory cap the VM did not reclaim a method
# that had just died, which says nothing about Grail.
followup "exec-namespace" tests/scripts/run_exec_namespace_test.sh || EXIT=$?
# unicodedata's databases are deployed built (#1508): a fresh gem finds both
# in the committed cache, answers from them, and has nothing to commit.  It
# deploys first (scripts/deployUnicodedata.gs, idempotent), then a second gem
# checks, so a shell driver.
followup "unicodedata-deploy" tests/scripts/run_unicodedata_deploy_test.sh || EXIT=$?

# Functional test for gemdb.schema (layout/report/drop/rename/compact, the
# public surface for deliberate schema change). Every operation but layout()
# scans the repository for the instances it touches, which aborts first and
# so needs a clean transaction, and they commit themselves -- neither of
# which the in-session SUnit suite can do. IndexedSlotRebuildTestCase covers
# the same primitives over their session-only entry points.
followup "gemdb-schema" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runSchemaTest.gs < /dev/null || EXIT=$?
followup "gemdb-class-schema" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runClassSchemaTest.gs < /dev/null || EXIT=$?
# A class that leaves the schema (drop_class, forget, an install's drop of a
# vanished class) leaves the committed self-send override record too, unless a
# class that stays inherits from it (#2454). Two sessions and commits, so not
# SUnit.
followup "override-record-drop" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runOverrideRecordDropTest.gs < /dev/null || EXIT=$?
# A deployed module name stands for one source file (Persistent_Modules D10):
# a different file with different source under it is refused, and
# gemdb.modules.relocate / forget are the two ways past. Commits, so not SUnit.
followup "module-source-path" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runModulePathTest.gs < /dev/null || EXIT=$?
# Every build of a module from a file is reported to Rowan's source registry,
# and gemdb.modules.deployed() reads it back -- including under an app.
# Commits, and the app case needs a session of its own, so not SUnit.
followup "source-registry" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runSourceRegistryTest.gs < /dev/null || EXIT=$?
# Two apps each deploy a module of the same name from their own file and keep
# their own code (docs/App_Namespaces_Design.md, cut 2). Commits, so not SUnit.
followup "app-namespaces" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runAppNamespaceTest.gs < /dev/null || EXIT=$?
# __main__ in an app: persistent globals, a re-run that writes nothing,
# __transient__, gemdb.root as the alias, abort (cut 3). Commits.
followup "app-main" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runAppMainTest.gs < /dev/null || EXIT=$?
# Class methods install directly, by def id, with no source literal (IR plan
# P4.6b): an app's committed class statement run in a later session (a probe
# miss) rebuilds its defs from the source by id; a reload and an
# abort-and-reimport build from their own registrations. Commits.
followup "direct-install" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runDirectInstallTest.gs < /dev/null || EXIT=$?
# A method of a class a script defined, called from another session, never
# re-runs the script: builtins resolve, names only its body bound raise
# NameError, and nothing is written or committed (#1662). Commits.
followup "main-script-method" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runMainScriptMethodTest.gs < /dev/null || EXIT=$?
# A method of a committed class, in a session holding no instance of its
# module, reads the module's committed instance -- one a deploy un-registered,
# or an app's, from outside the app -- and never runs the module's body to
# make one (#2768, #2853). Commits.
followup "committed-module-instance" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runCommittedModuleInstanceTest.gs < /dev/null || EXIT=$?
# A frame of a deployed module the session never imported -- reached through
# committed code after a warm bind -- still has its f_globals. Commits.
followup "frame-globals-warm" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runFrameGlobalsWarmTest.gs < /dev/null || EXIT=$?
# Class-level __transient__: never committed, survives an abort, rebuilt by
# __session_init__ in a new session (docs/App_Namespaces_Design.md §6.3). Commits.
followup "class-transient" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runClassTransientTest.gs < /dev/null || EXIT=$?
# Class-level __session_local__: after the module is built, a committed
# object's declared attributes change per session and are never written; a
# module body's store is the object's. logging's configuration is per session
# (docs/Persistent_Modules_and_Classes.md D15, #3495). Commits.
followup "session-local-attrs" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runSessionLocalAttrsTest.gs < /dev/null || EXIT=$?

# An abort rolls the repository back but not the session: sys.modules keeps
# every module imported before it, while the generated class, the registry
# entry and the source hash -- written in the aborted transaction -- go with
# it. Serving the rolled-back module from cache used to persist instances of
# a class nothing names, so the next session's import built a DIFFERENT class
# and the committed objects answered isinstance() False against it, silently.
# Session 1 imports, aborts, re-imports (which must be COLD -- a fresh class)
# and commits an instance; session 2 asks whether the committed object is an
# instance of the class it just imported.
followup "abort-reimport" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runAbortReimportTest.gs < /dev/null || EXIT=$?

# Grail-side WeakReference commit-safety regression. Builds a Grail
# WeakReference, commits the UserGlobals graph that holds it, re-logs in,
# and verifies the post-commit contract: outer ref persists, the dbTransient
# holder reference persists by identity, the holder's slots come back nil
# (including the link to the inner ephemeron), the ref reports dead, and
# the frozen hashCache survives so the ref stays usable as a dict key.
followup "ephemeron-commit" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runEphemeronCommitTest.gs < /dev/null || EXIT=$?

# Phase-1 canonical-class regression (docs/Persistent_Modules_and_Classes.md).
# Reuse can only be observed across a commit + logout + login boundary, so it
# can't live in the in-session SUnit suite. Session 1 (flag on) imports the
# fixture and commits an instance; session 2 re-imports and asserts the
# re-imported class IS the committed instance's class, then removes the
# UserGlobals keys and commits to leave the repository clean. Also asserts
# the flag defaults OFF in a fresh session.
followup "canonical-class" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runCanonicalClassTest.gs < /dev/null || EXIT=$?

# Slot compaction (docs/Instance_Attribute_Indexed_Slots.md par.4 item 5).
# The maintenance entry point scans the repository for the instances to move,
# and a repository scan needs a CLEAN transaction, so the in-session suite
# cannot drive it. Session 1 commits instances of a slotted class and its
# subclass, drops a slot (tombstone), asserts the dirty-transaction refusal,
# commits and compacts; session 2 faults the instances back and verifies the
# compact layouts, moved values and shrunk sizes, then restores the registries.
followup "slot-compaction" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runSlotCompactionTest.gs < /dev/null || EXIT=$?

# Phase-2 persistent-module-state regression (__persistent__ marker; see
# docs/Persistent_Modules_and_Classes.md). Session 1 imports a module that
# declares persistent globals, rebinds one + mutates another in place, and
# commits via the Python-visible gemstone.system.commit() (the write-through
# point); session 2 re-imports and asserts the committed values win over the
# re-run initializers while unlisted globals stay session-local. Cleans up
# the store key and temp module file.
followup "persistent-state" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runPersistentStateTest.gs < /dev/null || EXIT=$?

# Canonical-class session-local attribute-overlay regression
# (docs/Persistent_Modules_and_Classes.md par.7). The overlay only carries
# values with the canonical flag ON, so the main (flag-off) suite never
# exercises it. This runs AttributeInheritanceTestCase +
# ClassFunctionBindingTestCase with the flag ON to regress two fixes: the
# per-class ___resetClassAttrOverlay___ (no stale overlay leaks across a
# re-import) and the instance-read descriptor binding through the overlay
# (a class-stored function binds self). No commit.
followup "overlay-reuse" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runOverlayReuseTest.gs < /dev/null || EXIT=$?

# A runtime store on a DEPLOYED class is session-local whichever name it uses
# (docs/Persistent_Modules_and_Classes.md D3).  Needs its own script rather than
# a SUnit case because "session-local" is only observable across a commit +
# logout + login boundary, and the suite must not commit.  Guards #1240: a name
# the class body declared leaves an accessor pair behind, __setattr__ dispatched
# to it before the overlay, and the store reached the COMMITTED holder -- so two
# gems configuring one framework class conflicted on commit.
followup "class-attr-session-local" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runClassAttrSessionLocalTest.gs < /dev/null || EXIT=$?
# An lru_cache in a DEPLOYED module is per-session, as CPython's is
# per-process (#1229).  Its own script because the wrapper under test has to be
# COMMITTED, and the suite must not commit.  Guards the leak where a module-level
# cache kept its entries in the committed wrapper: every hit wrote a shared
# object, and every miss's argument reached the repository with the next commit.
followup "lru-cache-session-local" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runLruCacheSessionLocalTest.gs < /dev/null || EXIT=$?

# A signal handler belongs to the session that set it.  _signal is deployed,
# and its handler table was a module-level dict, so a handler set before a
# commit was every later session's.  Its own script because the handlers under
# test have to be COMMITTED, and the suite must not commit.
followup "signal-handlers-session" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runSignalHandlersSessionTest.gs < /dev/null || EXIT=$?

# A WeakSet that has been COMMITTED does not grow with dead references (#1229):
# a committed weak reference reads back dead in every later session with no
# callback to remove it, so add() has to drop dead entries itself.
followup "committed-weakset" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runCommittedWeakSetTest.gs < /dev/null || EXIT=$?

# A module-level store to the module's own class survives deployment (#1242):
# a fresh session warm-binds the module without running its body, so the store
# has to be replayed.  Jinja2's Environment.template_class depends on it.
followup "module-body-store-replay" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runModuleBodyStoreReplayTest.gs < /dev/null || EXIT=$?

# re.sub / subn / Match.expand with a callable or a template, on a pattern from
# a DEPLOYED module (#1253).  A fresh session that warm-binds such a module has
# never registered re._parser, and the substitution path looked it up by name:
# an uncatchable LookupError that ended the process.  Also guards callability
# being decided by Python's callable(), not by class.
followup "re-sub-on-deployed-pattern" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runReSubOnDeployedPatternTest.gs < /dev/null || EXIT=$?

# Phase-5 module-bind acceptance (docs/Persistent_Modules_and_Classes.md
# par.10.6). Session A (flag on) imports a fixture exercising @dataclass,
# @enum.global_enum, and a decorator registry, then commits; session B must
# warm-BIND the committed module instance (identity, body not re-run, new
# instances get their defaults), importlib.reload() must be the explicit
# cold path, and delete-and-reimport of the deployed module must raise the
# par.10.5 ImportError. Session C cleans the repository.
followup "module-bind" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runModuleBindTest.gs < /dev/null || EXIT=$?

# Dependency coherence (docs/Persistent_Modules_and_Classes.md par.4.4): a
# deployed module is stale when anything its body imported changed, and a
# stale deployed module is rebuilt into its committed instance.  Edits a
# leaf of a three-module chain between sessions and checks all three rebuild
# in place, captures included, then that the next session binds warm and
# writes nothing.
followup "module-coherence" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runModuleCoherenceTest.gs < /dev/null || EXIT=$?

# A deployed package's carried submodules (issue #1223): a submodule bound on
# a committed package is reachable as ``pkg.mod'' without an import, so binding
# the package judges it.  Edits two submodules the package body never imports
# (one nested) and checks that binding the package alone rebuilds both in place,
# leaves an unchanged one unimported, writes nothing when nothing changed, and
# leaves a broken one to fail its own import.
followup "carried-submodule" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runCarriedSubmoduleTest.gs < /dev/null || EXIT=$?

# The lazy first-touch bind never serves a stale module (issue #1805): committed
# code reaches a module it never imported through ``module class >> instance''.
# Bumps GrailRuntimeGeneration with no redeploy, as an install with
# GRAIL_NO_REDEPLOY=1 leaves it, and checks that the lazy bind rebuilds a module
# and a submodule into their committed instances, writes nothing once they are
# current, and refuses one whose rebuild fails. Commits; restores the generation.
followup "lazy-bind-stale" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runLazyBindStaleTest.gs < /dev/null || EXIT=$?

# A warm-bound package imports what its body imported (issue #1475): the
# body does not run on a warm bind, so ``from . import api'' left pkg.api out
# of sys.modules and its __session_init__ unrun.  Checks the body's
# submodules, a sibling one of them imported, and an untouched one left alone.
followup "body-submodule-bind" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runBodySubmoduleBindTest.gs < /dev/null || EXIT=$?

# A deployed package's NAMESPACE subpackage (no __init__.py, so no hash to
# warm-bind by) binds without writing (#1239, #1667): the warm bind and a
# direct import both reuse the committed one rather than storing a new one on
# the committed parent. Commits.
followup "namespace-package-bind" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runNamespacePackageBindTest.gs < /dev/null || EXIT=$?

# A deployed module's functions keep their defaults where it is BOUND (#1717):
# __defaults__ / __kwdefaults__ read what a call binds, and the body's own
# assignments to them (same-shape and shape-changing) are in effect. Commits.
followup "function-defaults-bind" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runFunctionDefaultsBindTest.gs < /dev/null || EXIT=$?

# What a deployed module's body gives to atexit.register() is registered where
# the module is BOUND, too (#3853). Three sessions and commits, so not SUnit.
followup "exit-callbacks-bind" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runExitCallbacksBindTest.gs < /dev/null || EXIT=$?

# ...and their def-time names where it is BOUND (#2407): a def under a
# class-body if, a closure a function returned into a class body, a
# functools.wraps wrapper (with __wrapped__) and a PEP 695 generic method read
# CPython's __name__/__qualname__/__code__, not <closure>; a rebuild from new
# source replaces the record, and forgetting the module drops it. Commits.
followup "deployed-function-names" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runDeployedFunctionNamesTest.gs < /dev/null || EXIT=$?

# ...and one IDENTITY per function in every session (#3033): a module built
# against a committed one holds the handle a later session's ``a.f'' answers
# (b.f is a.f, os.path.exists is genericpath.exists, a stdlib census with no
# pair that differs), after a rebuild too, with rebinding still seen by a bare
# call; and a repr() of a committed dataclass, recursive_repr class, deque,
# defaultdict or ast node leaves nothing to commit (#2939). Commits.
followup "committed-handles" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runCommittedHandlesTest.gs < /dev/null || EXIT=$?

# ...and one __annotations__ dict per function per session (#2922): the same
# dict on every read, a key added to it kept, and neither the read nor the
# change written to the committed module -- a later session starts from the
# compiled annotations again. A PEP 563 module's namespace has no __annotate__
# (#2923). Commits.
followup "deployed-annotations" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runDeployedAnnotationsTest.gs < /dev/null || EXIT=$?

# A deployed module rebuilt from changed source holds what a fresh build would
# (#2779): the globals only the previous build bound are dropped, while one
# stored from outside, a package's submodule and what reload() leaves stay, and
# a module built before the record existed keeps its leftovers once. The body
# runs without those globals, as a fresh build does (#3097). Commits.
followup "rebuild-drops-globals" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runRebuildDropsGlobalsTest.gs < /dev/null || EXIT=$?

# A codec lookup's cache entry is never committed (#1731): encodings' and
# _codecs' caches are per session, so a lookup made before a commit cannot
# leave a later session a CodecInfo whose codec module nothing deploys --
# whose first use rebuilt that module's classes in place. Commits.
followup "codec-cache-session" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runCodecCacheSessionTest.gs < /dev/null || EXIT=$?

# A deployed threading knows each session's main thread: main_thread().ident is
# the caller's get_ident() on it, so signal.raise_signal delivers, and its
# thread registries are per session, so a thread running across a commit is
# not listed by later sessions. Deploys threading itself and commits.
followup "deployed-threading-session" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runDeployedThreadingSessionTest.gs < /dev/null || EXIT=$?

# A monkey-patch belongs to its session (docs/Persistent_Modules_and_Classes.md
# D8): patching builtins.len and a class's method writes no persistent object,
# and after a commit a fresh session sees both originals -- where persistent
# forwarders used to survive the commit and break len() in every later session.
followup "session-patch" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runSessionPatchTest.gs < /dev/null || EXIT=$?

# A runtime compile writes nothing it was not asked to (#1970): a class's
# __transient__, a module past 255 globals and a C extension import each
# compiled an env-0 method WITH a change stamp, which files the class in the
# user's committed session-method package. Each script, run and re-run
# session-local, and a deployed module's warm re-import leave the session
# clean. Commits, so not SUnit.
followup "runtime-compile-writes" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runRuntimeCompileWritesTest.gs < /dev/null || EXIT=$?

# The install removes the change stamps those compiles left before #2108
# (#1971): a stamp-only entry in the session-method package for a class Grail
# built kept the class persistent. Seeds stale and legitimate entries and
# checks the cleanup removes exactly the stale ones, idempotently. Commits.
followup "stale-change-stamps" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runStaleChangeStampsTest.gs < /dev/null || EXIT=$?

# REAL-APPLICATION acceptance (par.10): session A deploys a module-level
# Flask app (committing the whole flask/werkzeug closure); session B
# warm-binds it and the committed app must serve requests (routing, request
# context, dynamic converters, jsonify, 404s). Exercises the session-tier
# fixes this surfaced: dbTransient PyThreadLock, SrePattern per-session
# recompile, lazy first-touch canonical bind, strong-ref flask provider.
followup "flask-deploy" env LC_ALL=C topaz -lq -C "$TOPAZ_CFG" -S tests/scripts/runFlaskDeployTest.gs < /dev/null || EXIT=$?

# Interleaved-commit concurrency (par.10.7 phase 8): two concurrent topaz
# processes cold-import disjoint modules flag-on with overlapping
# transactions, then commit in sequence; the loser follows the abort-retry
# protocol and a fresh session must see both registry entries merged.
followup "concurrent-import" ./tests/scripts/run_concurrent_import_test.sh || EXIT=$?

# The ./grail launcher: console encoding and exit status. Both defects it
# guards live in the shell wrapper + scripts/grail.tpz, so neither is reachable
# from the in-session SUnit suite -- the evidence is the BYTES the command wrote
# and the STATUS it exited with, which only running the command can produce.
followup "grail-launcher" ./tests/scripts/test_grail_launcher.sh || EXIT=$?

# The stone lock's acquire/wait/break rules.  Needs no stone (it locks a scratch
# name), and guards a rule whose failure mode is silent: a lock seized from a
# live holder launches a second run's sessions into a stone that has none left,
# and the losing shards produce a green total rather than an error.
followup "stone-lock" ./tests/scripts/run_stone_lock_test.sh || EXIT=$?

# The launch gate's hold/release/cap rules.  Needs no stone: it fakes the load
# average and the gem count.
followup "launch-gate" ./tests/scripts/run_launch_gate_test.sh || EXIT=$?

# install.sh fails when its redeploy step dies without a summary, and warns
# when modules failed.  Needs no stone: it writes the step's output itself.
followup "redeploy-verdict" ./tests/scripts/run_redeploy_verdict_test.sh || EXIT=$?

# new_worktree.sh takes this machine's stone from the main checkout's .setenv,
# from the main checkout or any worktree.  Needs no stone: it builds a scratch
# repository and a fake product directory.
followup "new-worktree" ./tests/scripts/run_new_worktree_test.sh || EXIT=$?

echo "follow-up checks: part $FOLLOWUP_K of $FOLLOWUP_N, ran $FOLLOWUP_RAN of $FOLLOWUP_I"
printf 'TIMING | %-26s | %4ds\n' "follow-up checks" "$((SECONDS - FOLLOWUP_T0))"
printf 'TIMING | %-26s | %4ds\n' "TOTAL run_tests.sh" "$((SECONDS - SUITE_T0))"
exit $EXIT

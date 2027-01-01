#!/usr/bin/env python3
"""Rewrite tests/scripts/shard_timings.txt from measured per-class SUnit costs.

The SUnit gate places whole test classes on shards by measured cost
(GrailShardPlan, read by tests/scripts/runTestsShard.gs).  The costs come
from this file; every shard prints one line per class it ran,

    GRAIL_CLASS_TIME|<shard>|<class>|<ms>|<tests>

and this script collects them.  The numbers that matter are CI's -- the
gate's wall-clock is CI's -- so by default it downloads the logs of a CI run:

    scripts/refresh_shard_timings.py                 # latest 3 green merge-queue runs
    scripts/refresh_shard_timings.py 40562863481 ... # those runs
    scripts/refresh_shard_timings.py --local         # out/shard_*.out of a local run
    scripts/refresh_shard_timings.py --logs DIR...   # any directory of shard logs

Within one run a class's samples (one per arm) are averaged.  Across several
runs a class gets its LARGEST per-run figure, because per-class costs are not
additive: the first class in a session to import a shared module (flask,
pickle, ...) pays for compiling it and the classes after it ride free, so one
class measured 49s on one run and 116s on the next, and another 20s and 0.3s,
purely by what ran before them.  The largest figure is roughly the class's cost
when nothing before it shared its imports -- which is what it costs on a shard
of its own -- and over-costing a class that does share only makes its shard
finish early.  So refresh from two or three runs, ideally of different
partitions.  Classes that no longer exist simply drop out; new classes are absent
until the next refresh, and GrailShardPlan costs them by test count meanwhile,
so nothing is ever dropped from a run.

Every sample is first divided by its RUNNER'S SPEED.  CI's runners differ:
over the 16 jobs of two merge-queue runs (2026-12-18) one job ran at 0.58 of
the typical time and another at 1.31, and every class a job ran carries it,
so under the largest-figure rule a class's entry records the slowest runner
it happened to land on.  Each job's speed is fitted from the classes it
shares with other jobs (runner_speeds) and printed, which also names the
slow runner of a slow run.  It can be fitted only across jobs that share
classes, so runs of different partitions are what make it work.

What the division has NOT shown is a clear gain in balance.  Scored on runs
a file was not built from, with their runners divided out, the candidates
moved the slowest shard by a few percent either way: built from two runs and
scored on four later ones, dividing gave 1.057 of an even split, raw times
1.064 and the file then committed 1.094; built from three of the later ones
and scored on the first two, the order reversed (1.056, 1.041, 1.033).  A
class's cost also moves by up to 30% with what ran before it in its shard,
as much as the runners move it.  So the preview below -- nearly always an
even split -- cannot show that a refresh beats the file it replaces, and one
comparison cannot either.

MEMORY is the file's optional third column.  Every shard also prints

    GRAIL_CLASS_MEM|<shard>|<class>|<KB>|<liveKB>

the KB a class added to what its shard holds live (in use after a mark
sweep) -- but only when GRAIL_SHARD_CLASS_MEM is set, because the sweep per
class costs a few percent of a shard.  ci.yml sets it on the scheduled nightly
and on a manual dispatch, so memory comes from the latest scheduled runs
unless the logs read for times already have it (--memory-runs ID ... names
others, --no-memory writes times only).  A shard is one session with a capped memory: a time-only plan once
gave one shard enough to end at 91-94% of it, where the gem's AlmostOutOfMemory
failed whichever test was running.  These figures depend on what ran first
even more than times do -- the first class to import django pays for it --
but here the LARGEST is the wrong summary: it tends to a class's cost alone,
and those, summed over a shard, came to about twice what shards held.  So a
class's memory is the MEAN of its per-run figures (negative ones count as 0).
Runs from before the measurement have no such lines; a class absent from all
of them has no third column, and GrailShardPlan costs it at the mean per test.

A class that runs in a session of its own, beside the shards (PythonTestCase
class >> runsInAFreshSession, e.g. every CPythonFixtureTestCase), is timed by
scripts/run_tests.sh instead, in out/fresh_classes.out:

    GRAIL_FRESH_CLASS_TIME|<owning shard>|<class>|<ms>|<tests>

Its time is written to the file like any other -- GrailShardPlan balances such
classes among themselves -- and it is left out of the shard preview below.

After writing, it prints the plan the file gives for --workers shards
(default 16, CI's number, with --reserve seconds on shard 0, default the CI value) so a
refresh can be judged before it is committed -- and, when the file has
memory, the time-only plan beside it with the memory each of its shards would
hold.  This preview ignores the
order-of-classes effects a real run has, so treat it as a forecast.
"""

import argparse
import glob
import os
import re
import statistics
import subprocess
import sys
import tempfile
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TIMINGS = os.path.join(ROOT, "tests", "scripts", "shard_timings.txt")
REPO = "GemTalk/Grail"
LINE = re.compile(r"^GRAIL_CLASS_TIME\|(\d+)\|([^|]+)\|(\d+)\|(\d+)\s*$")
FRESH_LINE = re.compile(r"^GRAIL_FRESH_CLASS_TIME\|(\d+)\|([^|]+)\|(\d+)\|(\d+)\s*$")
MEM_LINE = re.compile(r"^GRAIL_CLASS_MEM\|(\d+)\|([^|]+)\|(-?\d+)\|(\d+)\s*$")
CI_RESERVE_S = 0


def ci_reserve_default():
    """GRAIL_TEST_SHARD0_RESERVE_S as ci.yml sets it, so the preview matches CI."""
    try:
        with open(os.path.join(ROOT, ".github", "workflows", "ci.yml")) as f:
            m = re.search(r"GRAIL_TEST_SHARD0_RESERVE_S=(\d+)", f.read())
            return int(m.group(1)) if m else CI_RESERVE_S
    except OSError:
        return CI_RESERVE_S


def latest_runs(n=3, event="merge_group"):
    out = subprocess.run(
        ["gh", "run", "list", "--repo", REPO, "--workflow", "ci.yml",
         "--event", event, "--status", "success", "--limit", str(n),
         "--json", "databaseId", "-q", ".[].databaseId"],
        check=True, capture_output=True, text=True).stdout.split()
    if not out:
        sys.exit(f"no successful {event} CI run found; pass a run id")
    return out


def download(run_id, dest):
    d = os.path.join(dest, run_id)
    os.makedirs(d)
    print(f"downloading shard logs of run {run_id} ...", file=sys.stderr)
    subprocess.run(["gh", "run", "download", run_id, "--repo", REPO,
                    "-p", "grail-ci-logs-*", "-D", d], check=True)
    return d


def job_of(run_dir, path):
    """The runner a shard log came from.  CI uploads each job's logs as an
    artifact of its own (grail-ci-logs-<arm>-shards-<letter>), and a job's
    shards share its runner, so the job is the first directory under the
    run's; a log directly in the run's directory (a local run's out/) shares
    one machine with every other one there."""
    parts = os.path.relpath(path, run_dir).split(os.sep)
    return (run_dir, parts[0] if len(parts) > 1 else "")


def read_samples(dirs):
    """Every timing sample, as (run, job, class, ms); and per class its test
    count, the classes that ran in sessions of their own, the memory samples
    by run, and the number of files read."""
    samples = []
    tests = {}
    fresh = set()
    mem = []
    files = 0
    for run, d in enumerate(dirs):
        mem_samples = defaultdict(list)
        paths = (glob.glob(os.path.join(d, "**", "shard_*.out"), recursive=True)
                 + glob.glob(os.path.join(d, "**", "fresh_classes.out"), recursive=True))
        for path in paths:
            files += 1
            job = job_of(d, path)
            with open(path, errors="replace") as f:
                for line in f:
                    m = FRESH_LINE.match(line)
                    if m:
                        fresh.add(m.group(2))
                    m = m or LINE.match(line)
                    if m:
                        samples.append((run, job, m.group(2), int(m.group(3))))
                        tests[m.group(2)] = int(m.group(4))
                        continue
                    m = MEM_LINE.match(line)
                    if m:
                        mem_samples[m.group(2)].append(max(0, int(m.group(3))))
        mem.append(mem_samples)
    return samples, tests, fresh, mem, files


def runner_speeds(samples, rounds=200):
    """How slow each job's runner was: job -> a multiplier on time, fitted
    with every class's cost as  time = cost x speed.

    One job's runner can be twice as fast as another's (measured: 0.58 to
    1.31 over the 16 jobs of two merge-queue runs), and every class a job ran
    carries it, so an unfitted figure says as much about the runner as about
    the class.  A class sampled in several jobs ties their speeds together:
    the two arms of one shard pair share their classes, and runs that
    partitioned differently link the pairs.  Speed is only relative WITHIN a
    group of jobs linked that way, so each group is fitted on its own and
    scaled so that its median job has speed 1 -- the typical runner, which
    one outlier does not move.  So a lone job (a local run) keeps its raw
    times, and so, in effect, does a group of two (one run's arms of one
    shard pair: a class's mean over the two is what it was unfitted).
    Answers (speeds, groups)."""
    by_class = defaultdict(list)
    for _, job, name, ms in samples:
        by_class[name].append((job, ms))
    # group jobs that share a class (union-find)
    parent = {}

    def find(j):
        parent.setdefault(j, j)
        while parent[j] != j:
            parent[j] = parent[parent[j]]
            j = parent[j]
        return j
    for v in by_class.values():
        for job, _ in v:
            parent[find(job)] = find(v[0][0])
    groups = defaultdict(list)
    for j in list(parent):
        groups[find(j)].append(j)

    speed = {j: 1.0 for j in parent}
    cost = {n: sum(ms for _, ms in v) / len(v) for n, v in by_class.items()}
    for _ in range(rounds):
        num = defaultdict(float)
        den = defaultdict(float)
        for n, v in by_class.items():
            for job, ms in v:
                num[job] += ms
                den[job] += cost[n]
        speed = {j: (num[j] / den[j] if den[j] > 0 and num[j] > 0 else 1.0) for j in speed}
        for members in groups.values():
            typical = statistics.median(speed[j] for j in members)
            for j in members:
                speed[j] /= typical
        cost = {n: sum(ms / speed[job] for job, ms in v) / len(v) for n, v in by_class.items()}
    return speed, list(groups.values())


def combine(samples, speeds, across=max):
    """Per class: within each run, the mean of its samples, each divided by
    its runner's speed; across runs, `across` of those (the largest -- see
    the module comment)."""
    per_run = defaultdict(lambda: defaultdict(list))
    for run, job, name, ms in samples:
        per_run[name][run].append(ms / speeds[job])
    return {name: round(across(sum(v) / len(v) for v in runs.values()))
            for name, runs in per_run.items()}


def report_speeds(speeds, groups):
    """Print each job's fitted speed, by group, so a slow runner is visible."""
    if len(speeds) < 2:
        return
    print("runner speed by job (a multiplier on time; 1.00 = the median job of its group):",
          file=sys.stderr)
    for members in sorted(groups, key=sorted):
        by_run = defaultdict(list)
        for run, art in sorted(members):
            by_run[run].append(f"{art.replace('grail-ci-logs-', '') or '(local)'}={speeds[(run, art)]:.2f}")
        for run, jobs in by_run.items():
            print(f"    {os.path.basename(run.rstrip(os.sep))}: {'  '.join(jobs)}", file=sys.stderr)
    if len(groups) > 1:
        print(f"    {len(groups)} groups share no class, so a speed compares only within its group "
              "and the groups keep their raw times; runs that partitioned differently join them",
              file=sys.stderr)


def collect(dirs):
    """Per class: time, the largest over the given runs of its runner-speed-
    divided mean within a run; memory, the mean over the runs that measured
    it of the same, undivided (a KB figure does not depend on the runner).
    Also answers the runner speeds and their groups."""
    samples, tests, fresh, mem, files = read_samples(dirs)
    speeds, groups = runner_speeds(samples)
    best = combine(samples, speeds)
    mem_runs = defaultdict(list)
    for mem_samples in mem:
        for name, v in mem_samples.items():
            mem_runs[name].append(sum(v) / len(v))
    memory = {name: round(sum(v) / len(v)) for name, v in mem_runs.items()}
    return best, tests, memory, files, fresh, (speeds, groups)


def mean_filled(costs, tests, values):
    """Every timed class, with GrailShardPlan's mean-per-test figure for one
    that has no value of its own."""
    known = [n for n in costs if n in values]
    known_tests = sum(tests.get(n, 1) for n in known)
    per_test = sum(values[n] for n in known) / known_tests if known_tests else 0
    return {n: values.get(n, round(tests.get(n, 1) * per_test)) for n in costs}


def plan(costs, workers, reserve_ms, mems=None):
    """GrailShardPlan's rule, answering (time loads, memory loads).

    Time only (no mems): longest first, to the least-loaded shard; mems, if
    given with time_only, are only tallied.  With memory: a class is ranked
    by the larger of its two shares and goes to the shard where the larger of
    the resulting two shares is smallest, compared as integer cross-products
    exactly as the Smalltalk does."""
    loads = [0] * workers
    mem_loads = [0] * workers
    if reserve_ms:
        loads[0] = reserve_ms
    total_kb = sum(mems.values()) if mems else 0
    if not total_kb:
        for name in sorted(costs, key=lambda n: (-costs[n], n)):
            i = min(range(workers), key=lambda k: (loads[k], k))
            loads[i] += costs[name]
        return loads, mem_loads
    total_ms = (sum(costs.values()) + loads[0]) or 1
    rank = {n: max(costs[n] * total_kb, mems[n] * total_ms) for n in costs}
    for name in sorted(costs, key=lambda n: (-rank[n], n)):
        i = min(range(workers), key=lambda k: (
            max((loads[k] + costs[name]) * total_kb, (mem_loads[k] + mems[name]) * total_ms), k))
        loads[i] += costs[name]
        mem_loads[i] += mems[name]
    return loads, mem_loads


def time_only_memory(costs, workers, reserve_ms, mems):
    """The memory each shard of the TIME-ONLY plan would hold."""
    loads = [0] * workers
    mem_loads = [0] * workers
    if reserve_ms:
        loads[0] = reserve_ms
    for name in sorted(costs, key=lambda n: (-costs[n], n)):
        i = min(range(workers), key=lambda k: (loads[k], k))
        loads[i] += costs[name]
        mem_loads[i] += mems[name]
    return loads, mem_loads


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("runs", nargs="*", help="CI run id(s); default the latest 3 green merge-queue runs")
    ap.add_argument("--local", action="store_true", help="read out/shard_*.out of a local run")
    ap.add_argument("--logs", nargs="+", metavar="DIR", help="read shard logs under these directories, one run each")
    ap.add_argument("--workers", type=int, default=16, help="preview the plan for this many shards")
    ap.add_argument("--reserve", type=int, default=None, help="preview reserve on shard 0, seconds")
    ap.add_argument("--dry-run", action="store_true", help="print the preview, do not write the file")
    ap.add_argument("--memory-runs", nargs="+", metavar="ID", help="CI run(s) to read memory from; default the latest 3 scheduled ones")
    ap.add_argument("--no-memory", action="store_true", help="write times only")
    ap.add_argument("--output", default=TIMINGS, metavar="FILE", help="write this file instead of tests/scripts/shard_timings.txt")
    args = ap.parse_args()

    with tempfile.TemporaryDirectory() as tmp:
        if args.local:
            dirs, source = [os.path.join(ROOT, "out")], "a local run (out/shard_*.out)"
        elif args.logs:
            dirs, source = args.logs, "shard logs in " + " ".join(args.logs)
        else:
            runs = args.runs or latest_runs()
            dirs = [download(r, tmp) for r in runs]
            source = "CI run(s) " + " ".join(runs)
        costs, tests, memory, files, fresh, (speeds, groups) = collect(dirs)
        report_speeds(speeds, groups)
        mem_source = source
        if args.no_memory:
            memory, mem_source = {}, "none"
        elif args.memory_runs or not (memory or args.local or args.logs):
            mruns = args.memory_runs or latest_runs(3, "schedule")
            mdirs = [download(r, tmp) for r in mruns]
            memory = collect(mdirs)[2]
            mem_source = "CI run(s) " + " ".join(mruns)

    if not costs:
        sys.exit(f"no GRAIL_CLASS_TIME lines in {files} shard log(s) from {source}")
    total = sum(costs.values())

    if not args.dry_run:
        with open(args.output, "w") as f:
            f.write(
                "# Measured per-class SUnit costs: '<ClassName> <ms> [<KB>]'.\n"
                "# GrailShardPlan places whole classes on the gate's shards by these numbers\n"
                "# (longest first, to the least-loaded shard, by time and -- where the KB\n"
                "# column is there -- by memory); a class missing from here is costed by\n"
                "# its test count, so nothing is ever dropped.\n"
                "#\n"
                "# GENERATED -- do not edit by hand.  Refresh with\n"
                "#     scripts/refresh_shard_timings.py [CI run id ...]\n"
                f"# Source: {source}; {len(costs)} classes, {total / 1000:.0f}s in all\n"
                "# (each sample divided by its runner's speed; per run, the mean of a\n"
                "# class's samples, so both arms count; across runs, the largest -- see\n"
                "# the script for why).\n"
                "# Third column, where measured: KB the class added to its shard's live\n"
                f"# memory (GRAIL_CLASS_MEM), the mean over runs; from {mem_source}.\n")
            for name in sorted(costs):
                kb = f" {memory[name]}" if name in memory else ""
                f.write(f"{name} {costs[name]}{kb}\n")
        print(f"wrote {os.path.relpath(args.output, ROOT)}: {len(costs)} classes, "
              f"{sum(tests.values())} tests, {total / 1000:.0f}s, "
              f"memory for {sum(1 for n in costs if n in memory)}", file=sys.stderr)
    if not memory and not args.no_memory:
        print(f"no GRAIL_CLASS_MEM lines in {mem_source}: the plan stays time-only", file=sys.stderr)

    reserve = ci_reserve_default() if args.reserve is None else args.reserve
    if fresh:
        fresh_total = sum(costs[n] for n in fresh)
        print(f"{len(fresh)} classes run in sessions of their own, beside the shards: "
              f"{fresh_total / 1000:.0f}s in all, left out of the preview below", file=sys.stderr)
        costs = {n: c for n, c in costs.items() if n not in fresh}
        total -= fresh_total
    mems = mean_filled(costs, tests, memory) if memory else {}
    previews = [("time + memory" if mems else "time only", plan(costs, args.workers, reserve * 1000, mems))]
    if mems:
        previews.append(("time only, for comparison", time_only_memory(costs, args.workers, reserve * 1000, mems)))
    for label, (loads, mem_loads) in previews:
        s = sorted(loads)
        print(f"preview, {label}, {args.workers} shards, {reserve}s reserve on shard 0: "
              f"max {s[-1] / 1000:.0f}s, median {s[len(s) // 2] / 1000:.0f}s, "
              f"min {s[0] / 1000:.0f}s, ideal {(total + reserve * 1000) / args.workers / 1000:.0f}s; "
              f"heaviest class {max(costs.values()) / 1000:.0f}s", file=sys.stderr)
        if mems:
            print("    per shard (s / MB added): " + "  ".join(
                f"{i}={loads[i] / 1000:.0f}/{mem_loads[i] // 1024}" for i in range(args.workers)),
                file=sys.stderr)


if __name__ == "__main__":
    main()

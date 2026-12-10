"""A minimal stand-in for pyperf, so pyperformance benchmarks run under Grail.

The real pyperf spawns worker processes through ``sys.executable``, which a
GemStone gem does not have, and pyperformance builds a venv with pip for each
benchmark.  This module keeps only the part a benchmark file talks to -- a
``Runner`` with ``bench_func`` / ``bench_time_func``, ``argparser``,
``parse_args`` and ``metadata`` -- and measures in-process, the same way under
CPython and under Grail.  It sits beside the benchmarks, so ``import pyperf``
finds it first (sys.path[0] is the script's directory) even where the real
pyperf is installed.

Method, per benchmark name:

* calibrate: double ``loops`` until one sample takes at least ``--min-time``;
  the very first call (loops=1) is reported separately as ``first``, the
  cold cost (lazy compiles, first-use caches);
* warm up: ``--warmups`` samples, discarded -- but only the first of them
  once the benchmark has used half of ``--max-time``, so a benchmark whose
  iteration takes minutes is not run for an hour;
* measure: ``--runs`` samples, stopping early (after at least 3) once the
  benchmark has used ``--max-time`` seconds in all.

A benchmark whose FIRST call alone exceeds ``--max-time`` skips the warmups
and stops after one sample: two iterations in all.  Under Grail some take
minutes each, and at ratios in the hundreds the noise one sample leaves
does not change what the number says.

Each sample is reported as seconds per iteration: elapsed / (loops *
inner_loops).  The result is one line on stdout,

    BENCH_RESULT {'name': ..., 'samples': [...], ...}

a Python literal (no json), which ``benchmarks/run_benchmarks.py`` collects.
"""

import argparse
import sys
import time

perf_counter = time.perf_counter


def python_implementation():
    return sys.implementation.name.lower()


class Runner:
    def __init__(self, *args, add_cmdline_args=None, **kwargs):
        self.metadata = {}
        self.argparser = argparse.ArgumentParser()
        p = self.argparser
        p.add_argument('--warmups', type=int, default=2)
        p.add_argument('--runs', type=int, default=7)
        p.add_argument('--min-time', type=float, default=0.2,
                       help='seconds one sample must reach (default 0.2)')
        p.add_argument('--max-time', type=float, default=60.0,
                       help='seconds after which to stop adding samples')
        p.add_argument('--fast', action='store_true',
                       help='1 warmup, 3 runs, 0.05s samples: a smoke test')
        self._options = None

    def parse_args(self, args=None):
        if self._options is None:
            self._options = self.argparser.parse_args(args)
            if self._options.fast:
                self._options.warmups = 1
                self._options.runs = 3
                self._options.min_time = 0.05
        return self._options

    def bench_time_func(self, name, time_func, *args, inner_loops=None):
        def sample(loops):
            return time_func(loops, *args)
        self._measure(name, sample, inner_loops)

    def bench_func(self, name, func, *args, inner_loops=None):
        def sample(loops):
            t0 = perf_counter()
            for _ in range(loops):
                func(*args)
            return perf_counter() - t0
        self._measure(name, sample, inner_loops)

    def bench_async_func(self, name, func, *args, inner_loops=None):
        import asyncio

        def sample(loops):
            async def body():
                t0 = perf_counter()
                for _ in range(loops):
                    await func(*args)
                return perf_counter() - t0
            return asyncio.run(body())
        self._measure(name, sample, inner_loops)

    def _measure(self, name, sample, inner_loops):
        opts = self.parse_args()
        inner = inner_loops or 1
        started = perf_counter()

        loops = 1
        first = sample(loops) / inner
        dt = first * inner
        while dt < opts.min_time:
            loops *= 2
            dt = sample(loops)

        # A first call longer than --max-time has warmed up by itself, and one
        # warm sample of it is enough to place a ratio that large.
        very_slow = first * inner > opts.max_time
        for i in range(0 if very_slow else opts.warmups):
            if i > 0 and perf_counter() - started > opts.max_time / 2:
                break       # a slow benchmark: one warmup after the first call
            sample(loops)

        min_runs = 1 if very_slow else 3
        samples = []
        while len(samples) < opts.runs:
            samples.append(sample(loops) / (loops * inner))
            if len(samples) >= min_runs and perf_counter() - started > opts.max_time:
                break

        result = {
            'name': name,
            'impl': python_implementation(),
            'first': first,
            'loops': loops,
            'inner_loops': inner,
            'samples': samples,
            'elapsed': perf_counter() - started,
        }
        print('BENCH_RESULT', repr(result))
        sys.stdout.flush()

# Grail vs CPython benchmarks

The same Python source runs under CPython and under Grail, timed in-process by
the same harness, and compared benchmark by benchmark.

```bash
python3.14 benchmarks/run_benchmarks.py                    # all, ~1-2 hours
python3.14 benchmarks/run_benchmarks.py --fast             # smoke test
python3.14 benchmarks/run_benchmarks.py -b nbody -b 'op_'  # by regex
python3.14 benchmarks/run_benchmarks.py --arms cpython,grail,grail-text
python3.14 benchmarks/run_benchmarks.py --list
```

Run it from the repository root, after `./install.sh`. It prints a markdown
report and writes it, with the raw samples as JSON, to `out/bench/`.
`--grail PATH` runs another checkout's launcher in that checkout's directory,
so its `.setenv` and `.topazini` pick the stone: that is how to measure a
machine's existing install from a copy of this directory.

Use `python3.14` explicitly: on the Macs here `.setenv` leaves a bare
`python3` resolving to the system 3.9.

## What runs

* **`pyperformance/`**: 33 benchmark files from
  [pyperformance](https://github.com/python/pyperformance) (commit `9700d8f`,
  MIT licence, `licenses/PYPERFORMANCE-LICENSE`). They're the files' unchanged
  `run_benchmark.py`, renamed `bm_<name>.py`, plus the two data files they read. The
  benchmarks chosen are the ones that need nothing outside the standard library and do
  not exist to measure one CPython subsystem (`gc_*`, `*_startup`, the
  asyncio servers). `pickle` runs only in its pure-Python variants, so both
  sides run the same `pickle.py`.
* **`pyperformance/pyperf.py`** stands in for pyperf. The real one starts
  worker processes through `sys.executable`, which a gem does not have. This
  one keeps the API the benchmark files use and measures in-process.
* **`micro/bm_micro.py`**: 34 single operations (a call, an attribute
  load and store, a missed `getattr`, raise-and-catch, …), each timed on
  its own. pyperformance says how far Grail is from CPython; this says where
  the time goes.

## The arms

| arm | what runs |
| --- | --- |
| `cpython` | `--python`, default `python3.14` |
| `grail` | `./grail`, codegen as installed (the IR path by default) |
| `grail-text` | `./grail` with `GRAIL_IR_CODEGEN=0` |

`GRAIL_IR_CODEGEN` governs code compiled in the run, which is the benchmark
file itself; the standard library keeps the codegen it was installed with.
The arms alternate per benchmark, so a change in machine load is shared
rather than landing on whichever arm ran last.

## Method

Per benchmark name (see `pyperformance/pyperf.py`):

1. **first**: one call, alone, before anything is warm. This is reported as
   a ratio of its own, because Grail's caches (method lookup, lazy compiles)
   make its first call much dearer than CPython's.
2. **calibrate**: double the loop count until one sample takes `--min-time`
   (0.2 s).
3. **warm up**: `--warmups` samples (2), discarded. The second is skipped
   once the benchmark has used half of `--max-time`.
4. **measure**: `--runs` samples (7), stopping early, after at least 3, once
   the benchmark has used `--max-time` (60 s).

A benchmark whose first call alone takes longer than `--max-time` skips the
warmups and stops after one sample. Some Grail iterations take minutes, and
at a ratio in the hundreds, one sample is precise enough. Its spread then
reads 0%.

The report gives the **median** time per iteration, the Grail/CPython
**ratio** (higher is slower) and the spread, (max − min) / median. It also
gives a **geometric mean** of the ratios per group:

* **interpreter**: time goes into Python code the benchmark defines. This
  is the comparison of the two implementations of the language.
* **library**: time goes into `json`, `re`, `binascii` (base64 and base16),
  `decimal` or long-integer arithmetic, which CPython implements in C. Grail
  runs its own implementations of these, or CPython's C through the shim
  (`_sre`). This group compares libraries, so it's kept out of the
  interpreter mean. base32 and the base85s are pure Python in CPython too,
  so they count as interpreter-bound. `LIBRARY` in `run_benchmarks.py` is
  the list.
* **micro**: the single operations.

Startup (`-c pass`, median of 10) is reported separately. It is the cost of
a process, which is not the question the other numbers answer.

## Reading the numbers honestly

* **Measure Grail on Linux x86_64.** There the gem runs native code
  (`GemNativeCodeEnabled` 2, which the report prints). Darwin arm64 cannot
  enable it, so a Mac measures Grail's interpreter only. Mac numbers are good
  for tracking change on one machine, not for the headline. To measure
  Linux with native code off, point `GEMSTONE_EXE_CONF` at a file holding
  `GEM_NATIVE_CODE_ENABLED = 0;` for the run.
* **Use a quiet machine.** Nothing here passes the launch gate
  (`scripts/launch_gate.sh`), and a test suite running in another worktree
  shares the CPU with the benchmark. The report prints the load average at
  the start and end of the run.
* **One process per benchmark.** pyperf averages over many worker
  processes, to sample address-space layout and hash seeds; this harness
  does not. The spread column shows how stable a number is in its process.
* **Results are not checked.** Some benchmarks assert their own answers
  (richards, deltablue, …); most do not. Correctness is the CPython suite's
  job (`scripts/run_cpython_suite.sh`). A benchmark that Grail fails to run
  is listed under *Did not run* with the error that stopped it.

`--render out/bench/<run>.json` prints a run's report again, for instance
after a change to the grouping. The latest measurement, with what the
numbers mean, is in
[docs/Performance_vs_CPython.md](../docs/Performance_vs_CPython.md).

## Updating pyperformance

Copy `pyperformance/data-files/benchmarks/bm_<name>/run_benchmark.py` over
`pyperformance/bm_<name>.py` and update the commit above. Keep the files
unchanged: if Grail cannot run one, that's a finding for the report, not
something to edit away. If a newer file uses a pyperf API the stand-in lacks,
add it to `pyperf.py`.

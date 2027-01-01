# Which CPython Regression Modules Should Grail Support?

A scope + priority classification of **all 434** distinct `test_*` modules in the
CPython **3.14.4** regression suite (`Lib/test/`, 398 files + 36 packages), for
Grail (Python-on-GemStone).

**Scope boundary (agreed):** *in-scope* = the whole Python language plus all
pure-Python standard library — including the web / async / networking / serialization
stack the project already vendors (flask, jinja2, requests, werkzeug, asyncio, http,
email, xml) — and the modules for files, threads, weak references and multiplexed I/O
that Python programs rely on. *Out-of-scope* = GUI/terminal, the C runtime &
interpreter internals, refcount/GC-timing & free-threading, and hardware/OS-platform
specifics, with what is left of OS process control.

A module is out of scope when its tests **cannot apply to Grail, however much work is
done**: reference counts, bytecode, CPython's private C test modules, Windows. "Hard"
or "not written yet" does not count.

**38 modules came into scope on 2026-12-31**, when all 254 on the previous list scored OK
on `main` ([run 53068732391](https://github.com/GemTalk/Grail/actions/runs/53068732391)).
Of these, 23 were in the harness and passing already, though listed here as out of scope.
The other 15 are `test_concurrent_futures`, `test_file`, `test_glob`, `test_memoryview`,
`test_os`, `test_posix`, `test_select`, `test_selectors`, `test_shutil`, `test_tarfile`,
`test_thread`, `test_threading`, `test_threading_local`, `test_weakref` and `test_weakset`.
Their Status stays blank until each is wired.

Every module is tagged **in-scope** (priority tier P1–P4) or **out-of-scope** (with a
bucket + reason). The leading **Status** column on each in-scope table says where
that module stands in the measurement harness. Only the two states that carry
news get a glyph; the majority state is a blank cell:

| Status | Meaning |
|:------:|---------|
| ✅ | Wired into `scripts/cpython_suite_manifest.txt` **and scoring OK** — every test it discovers passes. |
| ❗ | Wired into the manifest but **not** OK: FAIL / ERROR / IMPORTERROR / STERROR / CRASH / TIMEOUT. Per-module counts and the current blocker are in [CPython_Suite_Scoreboard.md](CPython_Suite_Scoreboard.md). |
|  | *(blank)* **Not measured** — absent from the manifest, so its real standing is unknown. A blank is not a claim that the module fails; nobody has run it. |

Where the in-scope tiers stand:

<!-- status-tally -->
| Tier | ✅ OK | ❗ not OK | not measured | Total |
|------|------:|----------:|-------------:|------:|
| P1 | 92 | 0 | 1 | 93 |
| P2 | 33 | 1 | 2 | 36 |
| P3 | 73 | 2 | 6 | 81 |
| P4 | 69 | 11 | 2 | 82 |
| **In-scope** | **267** | **14** | **11** | **292** |
<!-- /status-tally -->

A package wired a submodule at a time takes its glyph from the submodules wired
so far: `test_asyncio` is ✅ because its five wired submodules pass, which is 250
of the package's 2,856 tests. The tests table below shows how much of a row that
is.

The out-of-scope tables carry **no** Status column at all, on purpose: those
modules are deliberately excluded, so "not measured" is the intent there rather
than a gap worth tracking.

The column is **derived, not authored** — it comes from the manifest plus the
committed per-module rows of the scoreboard. Refresh it after any suite run that
moves a row:

```
python3 scripts/sync_scope_status.py            # rewrite the column
python3 scripts/sync_scope_status.py --check    # exit 1 if it is stale
```

### Sizing the blank cells

A blank Status is a module nobody has measured, and the tally at the top counts
them tier by tier. Wiring a module means vendoring its
test file into `src/python/stdlib/test/` first, which is why the measured set
grows slowly — but whether the module a test *exercises* can be imported at all
is one import away, and that is what says whether vendoring the test file is
worth doing:

```
./scripts/cpython_import_census.py            # probe every unmeasured in-scope row
./scripts/cpython_import_census.py --report   # re-print the last run
```

It maps each `test_x` to its subject module, imports each one through the same
`builtins.__import__` a Python `import` statement reaches, and buckets the
results into IMPORTS / MISSING / ERROR / NO_SUBJECT (a language test such as
`test_grammar`, which needs no subject). The whole survey is one Grail session
and a few seconds; the report is written to `out/cpython/import_census.tsv`
(gitignored). It measures **importability, not conformance** — a subject that
imports says the test file can be run, not that it will pass. Nothing here is
committed and nothing gates CI.

## Summary

| Bucket | Modules |
|--------|--------:|
| **In-scope — total** | **292** |
| &nbsp;&nbsp;P1 — Core language & built-in types | 93 |
| &nbsp;&nbsp;P2 — Core stdlib (data structures · numbers · algorithms · text) | 36 |
| &nbsp;&nbsp;P3 — Broader stdlib (serialization · io · dates · typing · introspection) | 81 |
| &nbsp;&nbsp;P4 — Web · async · net · security · advanced protocols | 82 |
| **Out-of-scope — total** | **142** |
| &nbsp;&nbsp;OS — process control, syscalls, real filesystem | 37 |
| &nbsp;&nbsp;GUI / terminal-UI / interactive REPL | 13 |
| &nbsp;&nbsp;C runtime · interpreter internals · bytecode · CPython tooling | 70 |
| &nbsp;&nbsp;Refcount/GC timing · free-threading | 4 |
| &nbsp;&nbsp;Hardware / OS-platform specific | 18 |
| **Total** | **434** |

<!-- wired-tally -->
Of the 292 in-scope modules, **281 are wired into the harness** (P1 92 · P2 34 · P3 75 · P4 80) and **267 of those score OK**.
<!-- /wired-tally -->

It was 19 wired when this document was written. **65** modules are genuinely
arguable — see [Judgment calls](#judgment-calls).

### How many TESTS, not modules

Modules are the unit this document plans in; **tests** are the unit progress is
made in, and the two are not proportional — `test_augassign` is 7 tests and
`test_asyncio` is 2,856. The scoreboard can only count what Grail can *import*:
a module that fails at import scores IMPORTERROR and reports `tests=0`, which is
indistinguishable from a module with no tests in it. So the denominator has to
come from somewhere else.

`scripts/count_cpython_tests.py` supplies it. Against CPython 3.14.10, with the
committed board of 2026-11-20:

| tier | modules | wired | tests | passing | remaining | done |
|------|--------:|------:|------:|--------:|----------:|-----:|
| P1 | 90 | 80 | 4,764 | 3,950 | 814 | 82.9% |
| P2 | 34 | 29 | 9,118 | 3,685 | 5,433 | 40.4% |
| P3 | 56 | 34 | 13,911 | 3,686 | 10,225 | 26.5% |
| P4 | 75 | 27 | 12,649 | 1,615 | 11,034 | 12.8% |
| **all** | **255** | **170** | **40,442** | **12,936** | **27,506** | **32.0%** |

*wired* here counts modules with a row of their own on the board. That leaves
out `test_asyncio`, `test_email` and `test_string`, which are wired a submodule
at a time, and the ten modules wired on 2026-12-13 until the next nightly gives
them rows.

The previous snapshot, against CPython 3.14.6 and the board of 2026-09-28, read
100 wired and 8,537 of 39,760 tests passing (21.5%).

*passing* is `tests − failures − errors − skipped` from
[CPython_Suite_Scoreboard.md](CPython_Suite_Scoreboard.md): a skip is not a pass,
it is a test still to be earned. Regenerate with
`scripts/count_cpython_tests.py --exact` (about 6s); `--per-module` gives one row
per module and `--json` feeds a chart.

That table is a dated snapshot: its denominator needs CPython's own
`Lib/test/`, so it is regenerated by hand. The board's side of it needs
nothing but the board, so `scripts/sync_scope_status.py` derives it and CI
keeps it current:

<!-- test-tally -->
| Tier | board rows | tests | skipped | passing | skipped % |
|------|-----------:|------:|--------:|--------:|----------:|
| P1 | 92 | 4856 | 582 | 4274 | 12% |
| P2 | 58 | 6305 | 729 | 5574 | 12% |
| P3 | 75 | 11003 | 1568 | 9434 | 14% |
| P4 | 93 | 10264 | 1283 | 8974 | 12% |
| **all** | **318** | **32428** | **4162** | **28256** | **13%** |

OK rows that skip at least 50% of their tests: `test_heapq` 34 of 68 · `test_traceback` 270 of 370 · `test_call` 182 of 189 · `test_hash` 16 of 30 · `test_uuid` 73 of 120 · `test_buffer` 80 of 95 · `test_utf8_mode` 13 of 12 · `test_signal` 41 of 57 · `test_sys` 69 of 103 · `test_stat` 14 of 22 · `test_strptime` 94 of 57 · `test_zipimport_support` 2 of 4 · `test_ftplib` 49 of 96 · `test_ordered_dict` 160 of 299 · `test_unittest` 15 of 25 · `test_queue` 86 of 164.
<!-- /test-tally -->

Most of the heavy skips are CPython's own, not Grail's. A module that tests a C
accelerator beside its pure-Python twin skips the C half on any implementation
without it, PyPy included: `requires _testcapi`, `requires_cdecimal`,
`skipUnless(c_heapq)`, `@cpython_only`. Grail's own skips are in
`scripts/cpython_suite_skips.txt`, whose header admits only tests that take
down the scoring session or that no non-CPython VM can satisfy. A test Grail
merely fails does not belong there.

Two ways of counting, and the difference is the point:

* `--exact` asks **CPython's own loader** — `loadTestsFromModule().countTestCases()`
  in a subprocess per module. Importing under CPython is safe (they are CPython's
  tests, and loading enumerates without running) and it is exact: `load_tests`
  hooks, doctest suites and classes built in an import-time loop are all counted.
  All 255 import cleanly here, so every figure above is exact.
* the default reads the **source** with `ast`, resolving base classes across
  files so `test_list`'s single `ListTest(list_tests.CommonTest)` is counted as
  the 68 tests it inherits. It totals 30,408 — 76% of the truth — because it
  cannot see tests built at import time. It exists for a tree CPython will not
  import (another platform, a partial checkout), and `--calibrate` measures its
  error rather than asserting it.

**Read 39,760 as CPython's denominator, not as Grail's ceiling.** Some of it
tests a *second implementation* of the same thing: `test_datetime` runs its
whole suite twice, pure-Python and C accelerator, for 3,608 of the total. It
also counts `test_xpickle`'s 3,016 cross-version pickle round-trips, which need
other CPython builds installed; that module left the scope on 2026-12-31. A
burn-down against this number asymptotes below 100%, and that is a property of
the target rather than of the progress.

---

## In-scope

### P1 — Core language & built-in types  ·  93 modules

The definition of "is Grail Python?" — grammar, control flow, the object model, and every built-in type. These must all pass.

| Status | Module | Rationale |
|:------:|--------|-----------|
| ✅ | `test_asyncgen` | Async generators — a core language feature. |
| ✅ | `test_augassign` | Augmented-assignment semantics (language). |
| ✅ | `test_baseexception` | BaseException hierarchy (language). |
| ✅ | `test_binop` | Binary-operator dispatch (language). |
| ✅ | `test_bool` | bool type (language). |
| ✅ | `test_buffer` | The buffer protocol as Python code sees it (PEP 688); the parts that need `_testbuffer` skip. *(edge — see below)* |
| ✅ | `test_builtin` | Built-in functions (language). |
| ✅ | `test_bytes` | bytes / bytearray (language/core type). |
| ✅ | `test_call` | Call protocol (language). |
| ✅ | `test_class` | Class definition/semantics (language). |
| ✅ | `test_compare` | Object comparison protocol (language). |
| ✅ | `test_complex` | complex type (language). |
| ✅ | `test_contains` | Membership (`in`) protocol (language). |
| ✅ | `test_coroutines` | Coroutines / async-await (language). |
| ✅ | `test_decorators` | Decorators (language). |
| ✅ | `test_descr` | Descriptors / new-style class machinery (language). |
| ✅ | `test_descrtut` | Descriptor tutorial doctests (language). |
| ✅ | `test_dict` | dict — core type (in harness). |
| ✅ | `test_dictcomps` | Dict comprehensions (language). |
| ✅ | `test_dictviews` | dict keys/values/items views (language). |
| ✅ | `test_dynamic` | Dynamic name binding / exec (language). |
| ✅ | `test_enumerate` | enumerate builtin (language). |
| ✅ | `test_eof` | Parser EOF handling (language). |
| ✅ | `test_except_star` | except* / PEP 654 (language). |
| ✅ | `test_exception_group` | ExceptionGroup (language). |
| ✅ | `test_exception_hierarchy` | Built-in exception hierarchy (language). |
| ✅ | `test_exception_variations` | try/except/finally variations (language). |
| ✅ | `test_exceptions` | Exceptions (language). |
| ✅ | `test_extcall` | Extended call syntax */** (language). |
| ✅ | `test_float` | float — core type (in harness). |
| ✅ | `test_flufl` | barry_as_FLUFL __future__ (language). |
| ✅ | `test_format` | str formatting / format() (language). |
| ✅ | `test_fstring` | f-strings (language). |
| ✅ | `test_funcattrs` | Function/method attributes (language). |
| ✅ | `test_future_stmt` | __future__ statements (language). |
| ✅ | `test_generator_stop` | PEP 479 StopIteration handling (language). |
| ✅ | `test_generators` | Generators (language). |
| ✅ | `test_genericclass` | __class_getitem__ / generic classes (language). |
| ✅ | `test_genexps` | Generator expressions (language). |
| ✅ | `test_global` | global statement (language). |
| ✅ | `test_grammar` | Grammar (language). |
| ✅ | `test_hash` | hash() protocol (language). |
| ✅ | `test_index` | __index__ protocol (language). |
| ✅ | `test_int` | int — core type (in harness). |
| ✅ | `test_int_literal` | Integer literal parsing (language). |
| ✅ | `test_isinstance` | isinstance/issubclass (language). |
| ✅ | `test_iter` | Iterator protocol (language). |
| ✅ | `test_iterlen` | __length_hint__ (language). |
| ✅ | `test_keywordonlyarg` | Keyword-only arguments (language). |
| ✅ | `test_list` | list — core type (in harness). |
| ✅ | `test_listcomps` | List comprehensions (language). |
| ✅ | `test_long` | Arbitrary-precision int (language). |
| ✅ | `test_longexp` | Very long expressions (parser stress). |
|  | `test_memoryview` | memoryview — a built-in type. *(edge — see below)* |
| ✅ | `test_metaclass` | Metaclasses (language). |
| ✅ | `test_module` | Module objects & namespace (language). |
| ✅ | `test_named_expressions` | Walrus := operator (language). |
| ✅ | `test_opcodes` | Statement and operator semantics (language); despite the name, no bytecode. |
| ✅ | `test_patma` | Structural pattern matching (language). |
| ✅ | `test_pep646_syntax` | Variadic generics syntax / PEP 646 (language). |
| ✅ | `test_positional_only_arg` | Positional-only args / (language). |
| ✅ | `test_pow` | pow() / ** (language). |
| ✅ | `test_print` | print() (language/builtin). |
| ✅ | `test_property` | property descriptor (language). |
| ✅ | `test_raise` | raise statement (language). |
| ✅ | `test_range` | range (language/builtin). |
| ✅ | `test_richcmp` | Rich comparison operators (language). |
| ✅ | `test_scope` | Lexical scoping / closures (language). |
| ✅ | `test_set` | set/frozenset — core type (in harness). |
| ✅ | `test_setcomps` | Set comprehensions (language). |
| ✅ | `test_slice` | slice objects (language). |
| ✅ | `test_sort` | list.sort / sorted (language/builtin). |
| ✅ | `test_source_encoding` | Source-file encoding declarations (parser). |
| ✅ | `test_str` | str — core type (language). |
| ✅ | `test_string_literals` | String-literal syntax (language). |
| ✅ | `test_subclassinit` | __init_subclass__ (language). |
| ✅ | `test_super` | super() (language). |
| ✅ | `test_syntax` | SyntaxError coverage (language). |
| ✅ | `test_tstring` | Template strings / PEP 750 (language, new in 3.14). |
| ✅ | `test_tuple` | tuple — core type (in harness). |
| ✅ | `test_type_aliases` | type X = ... aliases / PEP 695 (language). |
| ✅ | `test_type_annotations` | Annotation syntax/semantics (language). |
| ✅ | `test_type_comments` | # type: comments (language/ast). |
| ✅ | `test_type_params` | PEP 695 type parameters (language). |
| ✅ | `test_typechecks` | type()/isinstance checks (language). |
| ✅ | `test_types` | types module — built-in type objects (language). |
| ✅ | `test_unary` | Unary operators (language). |
| ✅ | `test_unicode_identifiers` | Unicode identifier support (language). |
| ✅ | `test_unpack` | Sequence unpacking (language). |
| ✅ | `test_unpack_ex` | Extended (starred) unpacking (language). |
| ✅ | `test_utf8source` | UTF-8 source files (parser). |
| ✅ | `test_with` | with statement / context managers (language). |
| ✅ | `test_yield_from` | yield from (language). |

### P2 — Core stdlib (data structures · numbers · algorithms · text)  ·  36 modules

Pure-Python (or thin-Smalltalk) foundations with no OS/C dependency. Highest payoff after the language core; several already pass.

| Status | Module | Rationale |
|:------:|--------|-----------|
| ✅ | `test_abc` | abc / ABCMeta — pure-Python, foundational to the type system. |
| ✅ | `test_abstract_numbers` | numbers ABC tower — pure Python. |
| ✅ | `test_bisect` | bisect — pure-Python algorithm. |
| ✅ | `test_cmath` | cmath — complex math. |
| ✅ | `test_collections` | collections — core containers. |
| ✅ | `test_copy` | copy — shallow/deep copy protocol. |
| ✅ | `test_datetime` | datetime — core data type (in harness). |
| ✅ | `test_decimal` | decimal — arbitrary-precision arithmetic. Scored for the first time here: the module reads `Context.flags` at IMPORT time, which the old hand-written decimal lacked, so the row could not be measured at all. 368 tests · 3 fail · 14 error · 200 skip. |
| ✅ | `test_defaultdict` | collections.defaultdict. |
| ✅ | `test_deque` | collections.deque. |
| ✅ | `test_dynamicclassattribute` | types.DynamicClassAttribute (used by enum). |
| ✅ | `test_enum` | enum — core (in harness). |
| ✅ | `test_fractions` | fractions — core numeric (in harness). |
| ✅ | `test_functools` | functools — core (in harness). |
| ✅ | `test_genericalias` | types.GenericAlias — list[int] etc. (language/typing). |
| ✅ | `test_graphlib` | graphlib.TopologicalSorter — pure algorithm. |
| ✅ | `test_heapq` | heapq — core (in harness). |
| ✅ | `test_itertools` | itertools — core (in harness). |
| ✅ | `test_keyword` | keyword module — language keyword set. |
| ✅ | `test_math` | math — core (in harness). |
| ✅ | `test_numeric_tower` | Numeric coercion tower (language/numbers). |
| ✅ | `test_operator` | operator — core (in harness). |
| ✅ | `test_ordered_dict` | OrderedDict. |
| ✅ | `test_random` | random — Mersenne Twister PRNG. CPython's random.py over a native `_random`; wired 2026-10-04 at 114t 0F/14E. |
| ✅ | `test_re` | re — core (in harness). |
| ✅ | `test_statistics` | statistics — pure Python. |
| ✅ | `test_string` | string module (vendored) — Formatter/Template (pure). |
| ✅ | `test_strtod` | String→double conversion (float parsing). |
| ✅ | `test_structseq` | Named-field tuples such as `time.struct_time` and `os.stat_result`. *(edge — see below)* |
| ✅ | `test_textwrap` | textwrap — core (in harness). |
| ❗ | `test_unittest` | unittest (vendored) — the test framework itself. |
| ✅ | `test_userdict` | collections.UserDict (vendored). |
| ✅ | `test_userlist` | collections.UserList (vendored). |
| ✅ | `test_userstring` | collections.UserString (vendored). |
|  | `test_weakref` | weakref — references, proxies, finalizers and the weak dictionaries. Tests that need an object freed at a given statement do not apply. |
|  | `test_weakset` | WeakSet — as `test_weakref`. |

### P3 — Broader stdlib (serialization · io · dates · typing · introspection)  ·  81 modules

Larger pure-Python stdlib. Mostly implementable; a few need modest runtime support (in-memory io, UCD/tz data tables, light introspection).

| Status | Module | Rationale |
|:------:|--------|-----------|
| ✅ | `test_annotationlib` | PEP 649 deferred annotations (new in 3.14) — annotation evaluation semantics. |
| ✅ | `test_argparse` | argparse — pure-Python CLI parsing. |
| ❗ | `test_atexit` | atexit callbacks — pure-ish, but 'interpreter exit' semantics differ in a persistent DB VM. *(edge — see below)* |
| ✅ | `test_base64` | base64 — pure-Python encoding. |
| ✅ | `test_binascii` | binascii encodings — pure semantics. |
| ✅ | `test_bufio` | Buffered I/O layer — in-scope for StringIO/BytesIO; real-file backing is OS. *(edge — see below)* |
| ✅ | `test_calendar` | calendar — pure Python. |
| ✅ | `test_charmapcodec` | charmap codec — pure text codec. |
| ✅ | `test_cmd` | cmd — line-command framework; its tests use ordinary streams, not a terminal. *(edge — see below)* |
| ✅ | `test_codeccallbacks` | Codec error-handler callbacks — pure. |
| ✅ | `test_codecs` | codecs core — encode/decode registry (pure). |
| ✅ | `test_colorsys` | colorsys — pure color-space math. |
| ✅ | `test_configparser` | configparser (INI) — pure Python. |
| ✅ | `test_context` | contextvars — pure-Python context state. |
| ✅ | `test_contextlib` | contextlib — pure Python. |
| ✅ | `test_contextlib_async` | async contextlib — pure Python. |
| ✅ | `test_copyreg` | copyreg — pickle/copy registry. |
| ✅ | `test_csv` | csv — reader/writer (pure semantics). |
| ✅ | `test_dataclasses` | dataclasses — pure-Python codegen over classes. |
| ✅ | `test_dbm` | dbm — on-disk key/value store. |
| ✅ | `test_dbm_dumb` | dbm.dumb — file-backed store in Python. |
| ✅ | `test_difflib` | difflib — pure Python. |
| ✅ | `test_doctest` | doctest — pure-Python test framework. |
| ✅ | `test_errno` | errno constants. |
|  | `test_file` | Built-in file objects on real files. |
| ✅ | `test_filecmp` | filecmp — file and directory comparison. |
| ✅ | `test_fileinput` | fileinput — lines from several files. |
| ✅ | `test_fileio` | FileIO — raw file I/O. |
| ✅ | `test_fnmatch` | fnmatch — pure glob-pattern matching on strings. |
| ✅ | `test_genericpath` | genericpath — pure string path operations. |
| ✅ | `test_getopt` | getopt — pure CLI parsing. |
| ✅ | `test_gettext` | gettext — pure-Python .mo/.po i18n. |
|  | `test_glob` | glob — pathname patterns over directories. |
| ✅ | `test_gzip` | gzip — over Grail's zlib. *(edge — see below)* |
| ✅ | `test_inspect` | inspect — needs frame/code/signature introspection depth. *(edge — see below)* |
| ✅ | `test_io` | io core — StringIO/BytesIO in-scope; FileIO backing is OS. *(edge — see below)* |
| ✅ | `test_json` | json package (vendored) — pure-Python. |
| ✅ | `test_largefile` | Files of more than 2 GB. |
| ✅ | `test_linecache` | linecache — caches source lines (reads files, but a caching layer). *(edge — see below)* |
| ✅ | `test_logging` | logging (vendored) — core stdlib; socket/file handlers are optional. |
| ✅ | `test_memoryio` | In-memory StringIO/BytesIO — pure. |
| ✅ | `test_ntpath` | ntpath — pure Windows path-string operations. |
| ✅ | `test_optparse` | optparse — pure (legacy CLI). |
|  | `test_os` | os module — files, environment and processes. What needs `fork` or replaces the running program does not apply. |
| ✅ | `test_pathlib` | pathlib — pure path algebra is in-scope; stat/IO methods are OS. *(edge — see below)* |
| ✅ | `test_pickle` | pickle (partial support today) — pure-Python protocol. |
| ✅ | `test_picklebuffer` | PickleBuffer — out-of-band pickle data. |
| ✅ | `test_pickletools` | pickletools — pure. |
|  | `test_posix` | posix — the system calls under `os`, with the same exceptions. |
| ✅ | `test_posixpath` | posixpath — pure POSIX path-string operations. |
| ✅ | `test_pprint` | pprint — pure Python. |
| ✅ | `test_queue` | queue — pure structures (thread-safety atop them). |
| ✅ | `test_reprlib` | reprlib — pure Python. |
| ✅ | `test_rlcompleter` | rlcompleter — name completion; no terminal needed. |
| ✅ | `test_sched` | sched — pure event scheduler. |
| ✅ | `test_shelve` | shelve — dbm and pickle persistence. |
| ✅ | `test_shlex` | shlex — pure lexer. |
|  | `test_shutil` | shutil — high-level file operations. |
| ✅ | `test_signal` | Signal handlers, masks and timers. |
| ✅ | `test_stat` | stat — file mode constants and helpers. |
| ✅ | `test_strftime` | time.strftime formatting — pure. |
| ✅ | `test_strptime` | _strptime parsing — pure. |
| ✅ | `test_struct` | struct — binary packing; C-accelerated but pure semantics. *(edge — see below)* |
| ✅ | `test_sundry` | Imports the standard modules that have no test of their own. |
| ✅ | `test_sys` | sys — what programs read and set; the interpreter-internal tests skip. *(edge — see below)* |
|  | `test_tarfile` | tarfile — tar archives. |
| ❗ | `test_tempfile` | tempfile (vendored) — files and directories in a temporary directory. |
| ✅ | `test_time` | time — clock/sleep; pure formatting parts in-scope, OS clock parts not. *(edge — see below)* |
| ✅ | `test_timeit` | timeit — pure timing harness. |
| ✅ | `test_tokenize` | tokenize — pure Python tokenizer. |
| ✅ | `test_tomllib` | tomllib — pure-Python TOML parser. |
| ✅ | `test_traceback` | traceback — needs frame/tb introspection. *(edge — see below)* |
| ✅ | `test_typing` | typing — pure-Python type hints. |
| ✅ | `test_ucn` | \N{...} unicode-name escapes — needs the UCD name table. |
| ✅ | `test_unicode_file_functions` | File functions on non-ASCII names. |
| ✅ | `test_unicodedata` | unicodedata — large UCD tables (C-backed). *(edge — see below)* |
| ✅ | `test_univnewlines` | Universal newline handling (text io). |
| ✅ | `test_utf8_mode` | UTF-8 mode; the tests that restart the interpreter with it skip. |
| ✅ | `test_warnings` | warnings — pure-Python warning framework. |
| ✅ | `test_zlib` | zlib — DEFLATE compression. *(edge — see below)* |
| ✅ | `test_zoneinfo` | zoneinfo — IANA tz database (needs the tz data files). |

### P4 — Web · async · net · security · advanced protocols  ·  82 modules

The vendored web/async/net ambition (flask/jinja/requests/asyncio point here). Pure-Python protocol code is reachable; transport (socket/ssl) needs a GemStone I/O bridge, and *net tests need a live server.

| Status | Module | Rationale |
|:------:|--------|-----------|
| ✅ | `test___all__` | Meta-test asserting every stdlib module's __all__; depends on importing the whole library — low-priority hygiene check. *(edge — see below)* |
| ✅ | `test_array` | array.array typed buffers — C-backed in CPython; Grail's `array.py` is a port of `arraymodule.c` over a bytearray. *(edge — see below)* |
| ✅ | `test_asyncio` | asyncio (vendored) — coroutine/task machinery is in-scope; the selector event loop needs a GemStone I/O bridge. *(edge — see below)* |
| ✅ | `test_codecencodings_cn` | CJK (GB*) codec tables — large, C-table-backed; low priority. *(edge — see below)* |
| ✅ | `test_codecencodings_hk` | CJK (HK) codec tables — large, C-table-backed; low priority. *(edge — see below)* |
| ✅ | `test_codecencodings_iso2022` | ISO-2022 stateful codecs — C-backed; low priority. *(edge — see below)* |
| ✅ | `test_codecencodings_jp` | Japanese codec tables — C-table-backed; low priority. *(edge — see below)* |
| ✅ | `test_codecencodings_kr` | Korean codec tables — C-table-backed; low priority. *(edge — see below)* |
| ✅ | `test_codecencodings_tw` | Traditional-Chinese codec tables — C-table-backed; low priority. *(edge — see below)* |
| ❗ | `test_codecmaps_cn` | CJK codec round-trip maps (network-fetched data) — low priority. *(edge — see below)* |
| ❗ | `test_codecmaps_hk` | CJK codec round-trip maps — low priority. *(edge — see below)* |
| ❗ | `test_codecmaps_jp` | CJK codec round-trip maps — low priority. *(edge — see below)* |
| ❗ | `test_codecmaps_kr` | CJK codec round-trip maps — low priority. *(edge — see below)* |
| ❗ | `test_codecmaps_tw` | CJK codec round-trip maps — low priority. *(edge — see below)* |
| ❗ | `test_concurrent_futures` | concurrent.futures — thread pools and futures. The process-pool, deadlock and sub-interpreter parts do not apply. *(edge — see below)* |
| ✅ | `test_docxmlrpc` | XML-RPC docserver — net + server; low priority. *(edge — see below)* |
| ✅ | `test_email` | email package (vendored) — pure-Python. |
| ✅ | `test_ftplib` | ftplib — FTP client (net stack). |
| ✅ | `test_hashlib` | hashlib — crypto digests; C/OpenSSL-accelerated but pure fallbacks exist. *(edge — see below)* |
| ✅ | `test_hmac` | hmac — pure-Python over a hash. |
| ✅ | `test_html` | html escaping/entities — pure (web stack). |
| ✅ | `test_htmlparser` | html.parser — pure (web stack). |
| ✅ | `test_http_cookiejar` | http.cookiejar — pure (web stack). |
| ✅ | `test_http_cookies` | http.cookies — pure (web stack). |
| ✅ | `test_httplib` | http.client — web stack (needs socket bridge). |
| ✅ | `test_httpservers` | http.server — web stack (needs socket bridge). |
| ✅ | `test_imaplib` | imaplib — IMAP client (net stack). |
| ❗ | `test_import` | Import system — Grail vendors importlib; heavy filesystem/C internals in the test. *(edge — see below)* |
| ✅ | `test_importlib` | importlib package (vendored) — import machinery; some C/fs internals out of reach. *(edge — see below)* |
| ✅ | `test_ipaddress` | ipaddress — pure Python. |
| ✅ | `test_mailbox` | mailbox — email adjacent, but backed by filesystem mailboxes. *(edge — see below)* |
| ✅ | `test_mimetypes` | mimetypes — pure lookup tables (web stack). |
| ✅ | `test_minidom` | xml.dom.minidom (vendored xml). |
| ✅ | `test_modulefinder` | modulefinder — static import graph analysis (tooling). *(edge — see below)* |
| ✅ | `test_multibytecodec` | Multibyte codec engine — C-backed CJK; low priority. *(edge — see below)* |
| ✅ | `test_netrc` | netrc — pure parser (net-config). |
| ✅ | `test_nturl2path` | nturl2path — url<->path conversion (pure). |
| ✅ | `test_pkg` | Package import semantics — import system. *(edge — see below)* |
| ✅ | `test_pkgutil` | pkgutil — package discovery utilities. |
| ✅ | `test_plistlib` | plistlib — pure XML/binary plist parsing (Apple format). *(edge — see below)* |
| ✅ | `test_poplib` | poplib — POP3 client (net stack). |
| ✅ | `test_pulldom` | xml.dom.pulldom (vendored xml). |
| ✅ | `test_pyclbr` | pyclbr — Python class browser (source parsing tool). *(edge — see below)* |
| ✅ | `test_pydoc` | pydoc — introspection + doc HTTP server. *(edge — see below)* |
| ✅ | `test_pyexpat` | pyexpat — C expat XML parser (needed under xml.etree). *(edge — see below)* |
| ✅ | `test_quopri` | quopri — quoted-printable (email encoding). |
| ✅ | `test_robotparser` | robotparser — robots.txt (pure, web stack). |
| ✅ | `test_runpy` | runpy — -m module execution (import/exec machinery). *(edge — see below)* |
| ✅ | `test_sax` | xml.sax (vendored xml). |
| ✅ | `test_secrets` | secrets — crypto-strong tokens (web/security). |
| ❗ | `test_select` | select() — used by the networking modules. |
| ❗ | `test_selectors` | selectors — I/O multiplexing, under asyncio and socketserver. |
| ✅ | `test_smtplib` | smtplib — SMTP client (net stack). |
| ✅ | `test_smtpnet` | smtplib against a live external server (needs real network). *(edge — see below)* |
| ❗ | `test_socket` | socket — net transport; requires a GemStone GsSocket bridge. *(edge — see below)* |
| ✅ | `test_socketserver` | socketserver — atop sockets. *(edge — see below)* |
| ✅ | `test_ssl` | ssl — C/OpenSSL TLS; needed by the secure net stack. *(edge — see below)* |
| ✅ | `test_stringprep` | stringprep (RFC 3454) — pure (net/security). |
| ✅ | `test_tabnanny` | tabnanny — indentation checker (tokenize-based tool). *(edge — see below)* |
| ❗ | `test_thread` | _thread — starting threads, and locks. |
|  | `test_threading` | threading — on GemStone's cooperative threads. Tests that need two threads running at once do not apply. |
|  | `test_threading_local` | threading.local. |
| ✅ | `test_timeout` | Socket timeout behavior (net). *(edge — see below)* |
| ✅ | `test_urllib` | urllib (vendored) — web stack. |
| ✅ | `test_urllib2` | urllib.request — web stack. |
| ✅ | `test_urllib2_localnet` | urllib against a local server (needs a running server). *(edge — see below)* |
| ✅ | `test_urllib2net` | urllib against the live internet (needs real network). *(edge — see below)* |
| ✅ | `test_urllib_response` | urllib response objects — web stack. |
| ✅ | `test_urllibnet` | urllib against the live internet (needs real network). *(edge — see below)* |
| ✅ | `test_urlparse` | urllib.parse — pure URL parsing (web stack). |
| ✅ | `test_uuid` | uuid — pure (some OS node-id lookups optional). |
| ✅ | `test_wave` | wave — pure WAV container parsing (audio format). *(edge — see below)* |
| ✅ | `test_wsgiref` | wsgiref (vendored) — WSGI reference (web stack). |
| ✅ | `test_xml_dom_minicompat` | xml.dom minicompat (vendored xml). |
| ✅ | `test_xml_dom_xmlbuilder` | xml.dom xmlbuilder (vendored xml). |
| ✅ | `test_xml_etree` | xml.etree.ElementTree (vendored xml). |
| ✅ | `test_xml_etree_c` | ElementTree, through the accelerator's test module. |
| ✅ | `test_xmlrpc` | xmlrpc — web stack. |
| ✅ | `test_zipapp` | zipapp — build/run .pyz apps (zip + exec). *(edge — see below)* |
| ✅ | `test_zipfile` | zipfile — ZIP archives (pure-ish + zlib codec). *(edge — see below)* |
| ✅ | `test_zipimport` | zipimport — importing modules from ZIPs. *(edge — see below)* |
| ✅ | `test_zipimport_support` | zipimport traceback/source support. *(edge — see below)* |

---

## Out-of-scope

### OS — process control, syscalls, real filesystem  ·  37 modules

Grail runs inside the GemStone object server; these need what it does not offer: replacing or forking the session's own process, or a platform facility Python programs rarely use.

| Module | Reason |
|--------|--------|
| `test__locale` | C locale (_locale) bindings. |
| `test_c_locale_coercion` | C-locale coercion at interpreter startup. |
| `test_dbm_gnu` | gdbm (C). |
| `test_dbm_ndbm` | ndbm (C). |
| `test_eintr` | EINTR syscall-retry semantics. |
| `test_ensurepip` | pip bootstrap (subprocess/packaging). |
| `test_fcntl` | fcntl syscalls. |
| `test_file_eintr` | File I/O EINTR retry. |
| `test_fileutils` | Internal file-descriptor utilities. |
| `test_fork1` | os.fork(). |
| `test_grp` | Unix group database. |
| `test_ioctl` | ioctl syscalls. |
| `test_locale` | locale — C locale. |
| `test_mmap` | mmap — memory-mapped files. |
| `test_multiprocessing_fork` | multiprocessing (fork start method). |
| `test_multiprocessing_forkserver` | multiprocessing (forkserver). |
| `test_multiprocessing_main_handling` | multiprocessing __main__ handling. |
| `test_multiprocessing_spawn` | multiprocessing (spawn). |
| `test_openpty` | openpty(). |
| `test_popen` | os.popen (subprocess). |
| `test_pty` | pseudo-terminals. |
| `test_pwd` | Unix password database. |
| `test_resource` | Unix resource limits. |
| `test_site` | site — startup/site-packages setup. |
| `test_subprocess` | subprocess — child processes.  *(Was excluded because Grail had no child processes; it now does, over `GsHostProcess`.  The module is a re-scoping candidate — the blocker is no longer the capability but the fd/signal control the test exercises.)* |
| `test_syslog` | syslog. |
| `test_termios` | termios — terminal I/O control. |
| `test_threadedtempfile` | Threads + temp files. |
| `test_threadsignals` | Signals delivered to threads. |
| `test_tty` | tty control. |
| `test_unicode_file` | Unicode filenames on the filesystem. |
| `test_venv` | venv — creates environments (subprocess/fs). |
| `test_wait3` | wait3() syscall. |
| `test_wait4` | wait4() syscall. |
| `test_webbrowser` | webbrowser — launches an external browser. |
| `test_xpickle` | Starts other CPython versions and exchanges pickles with them; needs those builds installed. CPython's own run skips it unless asked. |
| `test_zipfile64` | ZIP64 large-file archives. |

### GUI / terminal-UI / interactive REPL  ·  13 modules

No display, terminal, or interactive line editor in a server session.

| Module | Reason |
|--------|--------|
| `test__colorize` | Terminal ANSI color output helper. |
| `test_code_module` | code.InteractiveInterpreter (REPL). |
| `test_curses` | curses terminal UI. |
| `test_getpass` | getpass — terminal password entry. |
| `test_idle` | IDLE Tk GUI. |
| `test_pyrepl` | New interactive REPL. |
| `test_readline` | GNU readline (terminal). |
| `test_repl` | Interactive interpreter REPL. |
| `test_tcl` | Tcl interpreter (Tk). |
| `test_tkinter` | Tkinter GUI toolkit. |
| `test_ttk` | Tk themed widgets. |
| `test_ttk_textonly` | Tk ttk (text-only subset). |
| `test_turtle` | turtle graphics GUI. |

### C runtime · interpreter internals · bytecode · CPython tooling  ·  70 modules

These assert CPython's own C internals — bytecode, the compiler pipeline, the C-API, debuggers/profilers. Grail is a different implementation, so they are not applicable (the pattern already used in cpython_suite_skips.txt).

| Module | Reason |
|--------|--------|
| `test__interpchannels` | Sub-interpreter channels (C-level). |
| `test__interpreters` | Sub-interpreters (C-level). |
| `test__opcode` | Bytecode opcode internals. |
| `test_asdl_parser` | ASDL grammar parser used to generate CPython's AST. |
| `test_ast` | CPython's ast module reflects its own compiler AST; Grail has an independent AST. Python-level ast is arguably useful tooling. *(edge — see below)* |
| `test_audit` | sys.audit hooks (C). |
| `test_bdb` | bdb debugger framework — depends on sys.settrace hooks. *(edge — see below)* |
| `test_bigaddrspace` | Huge-address-space stress (bigmem). |
| `test_bigmem` | Multi-gigabyte object stress. |
| `test_build_details` | Interpreter build metadata. |
| `test_bz2` | bz2 — C compression codec (pure reimpl theoretically possible). *(edge — see below)* |
| `test_capi` | CPython C API. |
| `test_cext` | C-extension build/load. |
| `test_clinic` | Argument Clinic C code generator. |
| `test_cmd_line` | python(1) command-line handling. |
| `test_cmd_line_script` | Script/-m launch handling. |
| `test_code` | Code objects (C). |
| `test_codeop` | compile_command() REPL helper — needs the compiler. |
| `test_compile` | compile() / bytecode compilation. |
| `test_compileall` | .pyc precompilation. |
| `test_compiler_assemble` | Bytecode assembler. |
| `test_compiler_codegen` | Bytecode code generator. |
| `test_cppext` | C++ extension build. |
| `test_cprofile` | cProfile — C profiler (trace hooks). |
| `test_crossinterp` | Cross-interpreter data passing (C). |
| `test_ctypes` | ctypes FFI. |
| `test_dbm_sqlite3` | sqlite3-backed dbm (C extension). |
| `test_dis` | Bytecode disassembler. |
| `test_embed` | Embedding the CPython runtime. |
| `test_external_inspection` | Inspecting another process's interpreter state. |
| `test_faulthandler` | faulthandler (C, signals). |
| `test_frame` | Frame objects (C introspection). |
| `test_frozen` | Frozen modules. |
| `test_gdb` | gdb Python integration. |
| `test_generated_cases` | Generated interpreter opcode cases. |
| `test_getpath` | Interpreter path computation at startup. |
| `test_interpreters` | Sub-interpreters API. |
| `test_lltrace` | Low-level interpreter tracing. |
| `test_lzma` | lzma — C compression codec. *(edge — see below)* |
| `test_marshal` | marshal — bytecode/object serialization (impl format). |
| `test_math_property` | Property tests written for the third-party `hypothesis` package. Without it both tests skip, under CPython too. |
| `test_monitoring` | sys.monitoring (C hooks). |
| `test_opcache` | Adaptive opcode cache (C). |
| `test_optimizer` | Bytecode/tier-2 optimizer (C). |
| `test_pdb` | pdb debugger (trace hooks). |
| `test_peepholer` | Peephole optimizer (C). |
| `test_peg_generator` | PEG parser generator. |
| `test_perf_profiler` | Linux perf profiler integration. |
| `test_perfmaps` | perf map files (JIT symbolization). |
| `test_profile` | profile — trace-hook profiler. |
| `test_pstats` | pstats — profiler statistics. |
| `test_py_compile` | py_compile — source→.pyc. |
| `test_regrtest` | The CPython regression-test runner itself. |
| `test_remote_pdb` | Remote debugger attach. |
| `test_script_helper` | Test-suite helper for launching scripts. |
| `test_sqlite3` | sqlite3 — C database extension. |
| `test_stable_abi_ctypes` | Stable ABI surface (ctypes). |
| `test_support` | test.support harness helpers. |
| `test_symtable` | symtable — compiler symbol tables. |
| `test_sys_setprofile` | sys.setprofile hooks. |
| `test_sys_settrace` | sys.settrace hooks. |
| `test_sysconfig` | sysconfig — build configuration. |
| `test_tools` | CPython Tools/ scripts. |
| `test_trace` | trace — line/coverage tracing (hooks). |
| `test_tracemalloc` | tracemalloc — C allocator instrumentation. |
| `test_type_cache` | Type attribute cache (C). |
| `test_unparse` | ast.unparse — depends on the CPython ast module. *(edge — see below)* |
| `test_xxlimited` | Example limited-API C extension. |
| `test_xxtestfuzz` | Fuzz-test C harness. |
| `test_zstd` | zstandard — C compression codec (new in 3.14). |

### Refcount/GC timing · free-threading  ·  4 modules

GemStone uses mark-sweep GC (no refcounting, so no deterministic __del__) and cooperative green threads (no free-threading). Same rationale as the existing per-test skips.

| Module | Reason |
|--------|--------|
| `test_finalization` | __del__/finalization ordering — refcount/GC timing. |
| `test_free_threading` | Free-threading (GIL-disabled) build. |
| `test_gc` | gc module — refcount/cycle collector (Grail is mark-sweep). |
| `test_thread_local_bytecode` | Per-thread bytecode (free-threading). |

The same refcount dependence decides whether an object refuses a resize with
`BufferError` while a `memoryview` of it is alive. Without a refcount, Grail can
tell a view still in use from a dropped one only by running a mark-sweep: 4 ms
in a bare session, 25 to 30 ms with Flask loaded and about 120 ms once Django is
set up (measured 2026-12-14, `WeakReference class>>___collectUnreachable___`).
Ordinary code drops views and then resizes: `asyncio.StreamReader.read()` and
`readexactly()` do so on every call, so an arbitrary `memoryview` over a
`bytearray` registers no export (`bytearray>>size:`). The refusal is modelled
only where a view's lifetime is known or the collection's cost is confined:

- **A view held by a `with`** is alive until the `with` releases it, so a
  `bytearray` under such a view refuses resizes for exactly that long
  (`memoryview>>___holdExportForWith___`). That is what
  `test_release_buffer_with_exception_set` checks, and it passes. Not inside a
  generator or coroutine body, though: one can be abandoned mid-`with`, which
  CPython's refcount closes on the spot and Grail's GC only later, so an export
  held there would refuse resizes CPython allows.
- **A view a Python `__release_buffer__` keeps**:
  `test_release_saves_reference_no_subclassing`, now passing, where the hook is
  handed the view its `__buffer__` answered and stores it. A view such a hook
  does not release is registered weakly
  (`memoryview>>___keepExportWhileReachable___`), and a resize of the
  `bytearray` under it, while it is still unreleased, runs one collection to see
  whether anything reaches it (`ByteArray>>___isHeldByAKeptView___:`). Grail's
  stdlib and bundled packages define no Python `__release_buffer__`.
- **A view `BytesIO.getbuffer()` answers**: `test_memoryio`'s `test_getbuffer`,
  `test_getbuffer_empty`, `test_write_concurrent_export` and
  `test_writelines_concurrent_export`, in `CBytesIOTest` and `PyBytesIOTest`,
  now passing. The stream lists the view weakly, and a write, truncate, close,
  `__setstate__` or repeated `__init__` while it is unreleased runs one
  collection and refuses if the view survives it (`BytesIO>>___checkExports`).
  `_pyio.BytesIO.getbuffer` registers its view with its `bytearray` as a kept
  view (`grail._export_while_reachable`). A released view costs nothing; a
  dropped one costs that collection. In Grail's own tree only bundled
  Werkzeug's `send_file` dropped one, so it is patched to release it; Django's
  `FileResponse` never asks a seekable stream. Code outside the tree that sizes
  a stream with `getbuffer().nbytes` and then writes to it pays a collection
  per write.

Not modelled, for either kind of registered view: a view DERIVED from it
(`view[1:]`, a cast) keeps no export, where CPython's shares the one it came
from (`BytesioExportRefusalTestCase>>testADerivedViewKeepsNoExportIsAKnownGap`).

### Hardware / OS-platform specific  ·  18 modules

Bound to a specific OS/CPU/toolchain (Windows, macOS, Android, Solaris/BSD poll flavors).

| Module | Reason |
|--------|--------|
| `test__osx_support` | macOS build/toolchain support. |
| `test_android` | Android platform specifics. |
| `test_apple` | Apple (iOS/macOS) platform specifics. |
| `test_devpoll` | Solaris /dev/poll. |
| `test_dtrace` | DTrace static probes. |
| `test_epoll` | Linux epoll. |
| `test_kqueue` | BSD kqueue. |
| `test_launcher` | Windows py.exe launcher. |
| `test_msvcrt` | Microsoft C runtime. |
| `test_osx_env` | macOS environment specifics. |
| `test_platform` | platform — OS/architecture detection. *(edge — see below)* |
| `test_poll` | poll() syscall. |
| `test_startfile` | os.startfile (Windows). |
| `test_winapi` | Windows API. |
| `test_winconsoleio` | Windows console I/O. |
| `test_winreg` | Windows registry. |
| `test_winsound` | Windows sound. |
| `test_wmi` | Windows Management Instrumentation. |

---

## Judgment calls

Modules where the in/out line is genuinely arguable — flip any of these and I'll
re-tier. Grouped by the call to make:

| Module | Lean | The question |
|--------|------|--------------|
| `test_ast` | OUT | CPython's ast module reflects its own compiler AST; Grail has an independent AST. Python-level ast is arguably useful tooling. |
| `test_bdb` | OUT | bdb debugger framework — depends on sys.settrace hooks. |
| `test_buffer` | P1 | The buffer protocol as Python code sees it (PEP 688); the parts that need `_testbuffer` skip. |
| `test_bz2` | OUT | bz2 — C compression codec (pure reimpl theoretically possible). |
| `test_gzip` | P3 | gzip — over Grail's zlib. |
| `test_lzma` | OUT | lzma — C compression codec. |
| `test_memoryview` | P1 | memoryview — a built-in type. |
| `test_structseq` | P2 | Named-field tuples such as `time.struct_time` and `os.stat_result`. |
| `test_sys` | P3 | sys — what programs read and set; the interpreter-internal tests skip. |
| `test_unparse` | OUT | ast.unparse — depends on the CPython ast module. |
| `test_zlib` | P3 | zlib — DEFLATE compression. |
| `test_cmd` | P3 | cmd — line-command framework; its tests use ordinary streams, not a terminal. |
| `test_platform` | OUT | platform — OS/architecture detection. |
| `test_concurrent_futures` | P4 | concurrent.futures — thread pools and futures. The process-pool, deadlock and sub-interpreter parts do not apply. |
| `test_atexit` | P3 | atexit callbacks — pure-ish, but 'interpreter exit' semantics differ in a persistent DB VM. |
| `test_bufio` | P3 | Buffered I/O layer — in-scope for StringIO/BytesIO; real-file backing is OS. |
| `test_inspect` | P3 | inspect — needs frame/code/signature introspection depth. |
| `test_io` | P3 | io core — StringIO/BytesIO in-scope; FileIO backing is OS. |
| `test_linecache` | P3 | linecache — caches source lines (reads files, but a caching layer). |
| `test_pathlib` | P3 | pathlib — pure path algebra is in-scope; stat/IO methods are OS. |
| `test_struct` | P3 | struct — binary packing; C-accelerated but pure semantics. |
| `test_time` | P3 | time — clock/sleep; pure formatting parts in-scope, OS clock parts not. |
| `test_traceback` | P3 | traceback — needs frame/tb introspection. |
| `test_unicodedata` | P3 | unicodedata — large UCD tables (C-backed). |
| `test___all__` | P4 | Meta-test asserting every stdlib module's __all__; depends on importing the whole library — low-priority hygiene check. |
| `test_array` | P4 | array.array typed buffers — C-backed in CPython; Grail's `array.py` is a port of `arraymodule.c` over a bytearray. |
| `test_asyncio` | P4 | asyncio (vendored) — coroutine/task machinery is in-scope; the selector event loop needs a GemStone I/O bridge. |
| `test_codecencodings_cn` | P4 | CJK (GB*) codec tables — large, C-table-backed; low priority. |
| `test_codecencodings_hk` | P4 | CJK (HK) codec tables — large, C-table-backed; low priority. |
| `test_codecencodings_iso2022` | P4 | ISO-2022 stateful codecs — C-backed; low priority. |
| `test_codecencodings_jp` | P4 | Japanese codec tables — C-table-backed; low priority. |
| `test_codecencodings_kr` | P4 | Korean codec tables — C-table-backed; low priority. |
| `test_codecencodings_tw` | P4 | Traditional-Chinese codec tables — C-table-backed; low priority. |
| `test_codecmaps_cn` | P4 | CJK codec round-trip maps (network-fetched data) — low priority. |
| `test_codecmaps_hk` | P4 | CJK codec round-trip maps — low priority. |
| `test_codecmaps_jp` | P4 | CJK codec round-trip maps — low priority. |
| `test_codecmaps_kr` | P4 | CJK codec round-trip maps — low priority. |
| `test_codecmaps_tw` | P4 | CJK codec round-trip maps — low priority. |
| `test_docxmlrpc` | P4 | XML-RPC docserver — net + server; low priority. |
| `test_hashlib` | P4 | hashlib — crypto digests; C/OpenSSL-accelerated but pure fallbacks exist. |
| `test_import` | P4 | Import system — Grail vendors importlib; heavy filesystem/C internals in the test. |
| `test_importlib` | P4 | importlib package (vendored) — import machinery; some C/fs internals out of reach. |
| `test_mailbox` | P4 | mailbox — email adjacent, but backed by filesystem mailboxes. |
| `test_modulefinder` | P4 | modulefinder — static import graph analysis (tooling). |
| `test_multibytecodec` | P4 | Multibyte codec engine — C-backed CJK; low priority. |
| `test_pkg` | P4 | Package import semantics — import system. |
| `test_plistlib` | P4 | plistlib — pure XML/binary plist parsing (Apple format). |
| `test_pyclbr` | P4 | pyclbr — Python class browser (source parsing tool). |
| `test_pydoc` | P4 | pydoc — introspection + doc HTTP server. |
| `test_pyexpat` | P4 | pyexpat — C expat XML parser (needed under xml.etree). |
| `test_runpy` | P4 | runpy — -m module execution (import/exec machinery). |
| `test_smtpnet` | P4 | smtplib against a live external server (needs real network). |
| `test_socket` | P4 | socket — net transport; requires a GemStone GsSocket bridge. |
| `test_socketserver` | P4 | socketserver — atop sockets. |
| `test_ssl` | P4 | ssl — C/OpenSSL TLS; needed by the secure net stack. |
| `test_tabnanny` | P4 | tabnanny — indentation checker (tokenize-based tool). |
| `test_timeout` | P4 | Socket timeout behavior (net). |
| `test_urllib2_localnet` | P4 | urllib against a local server (needs a running server). |
| `test_urllib2net` | P4 | urllib against the live internet (needs real network). |
| `test_urllibnet` | P4 | urllib against the live internet (needs real network). |
| `test_wave` | P4 | wave — pure WAV container parsing (audio format). |
| `test_zipapp` | P4 | zipapp — build/run .pyz apps (zip + exec). |
| `test_zipfile` | P4 | zipfile — ZIP archives (pure-ish + zlib codec). |
| `test_zipimport` | P4 | zipimport — importing modules from ZIPs. |
| `test_zipimport_support` | P4 | zipimport traceback/source support. |

*65 flagged.*

---

## Where the harness stands

The manifest grew 19 → 32 → 50 modules in phases 1–4, then to 105 entries by
2026-09-27, 114 with the tracked baselines below, 115 with
`test_contextlib`, 215 by 2026-11-10, 225 with the ten modules wired after
the re-trial of 2026-12-13, 231 with the six P3 modules wired after the
re-trial of 2026-12-18, 252 on 2026-12-19 with ten P4 modules and `test_pkg`
and `test_zipimport_support` from that re-trial, `test_imaplib`,
`test_smtplib` and `test_ftplib` beside CPython's mail clients,
`test_mimetypes` beside its `mimetypes.py`, `test_tokenize`, `test_tabnanny`,
`test_pyclbr`, `test_socket` and `test_hmac` ([Trialed and deferred](#trialed-and-deferred)),
and 259 the same day with the seven test packages that `TestLoader.discover` (#1237) let
run: `test_doctest`, `test_future_stmt`, `test_importlib`, `test_tomllib`,
`test_unittest`, `test_zipfile` and `test_zoneinfo`, 260 with `test_class`, and 264 with
`test_argparse`, `test_getopt`, `test_optparse` and `test_runpy`, once `py_compile`, `optparse` and
CPython's `getopt` were vendored, and 266 with `test_xmlrpc` and
`test_docxmlrpc` beside CPython's `xmlrpc`, 267 with `test_httpservers`
beside CPython's `http.server` and `http.client`, 269 with `test_wsgiref` and
`test_urllib2` beside CPython's `wsgiref`, 270 with `test_pyexpat`, once its
parser object was CPython's, and 275 on 2026-12-20 with five more:
`test_hashlib`, once `hashlib` was CPython's over Python `_hashlib`, `_blake2`
and the builtin hash modules (#1432); `test_array`, once `array` was a port of
`arraymodule.c`; `test_poplib`, once `select()` and `time.sleep(0)` yield the
processor (#2676); `test_pydoc`; and `test_ordered_dict`, beside CPython's
pure-Python `OrderedDict`, 276 with `test_inspect`, once `inspect` had
every name in CPython's `__all__`, and 278 on 2026-12-21 with `test_time` and
`test_pathlib`, once an f-string could hold a lone surrogate (#2674) and a
method decorator could name a global its method rebinds (#2890). Live
per-module rows are
in [CPython_Suite_Scoreboard.md](CPython_Suite_Scoreboard.md). This section
records only what changes slowly: what is still open, and why.

The list below is generated from the committed board by
`scripts/sync_scope_status.py`, and CI fails a PR that leaves it stale. It
replaced a hand-written list that still named `test_ssl`, `test_statistics`
and `test_abc` as failing after the board had them OK. A module wired since
the last nightly is listed too; its trial score and causes go in its comment
in `scripts/cpython_suite_manifest.txt`, as `test_uuid`'s do.

<!-- not-ok-rows -->
**10 of the 318 rows on the committed board are not OK.**

- `test.test_codecmaps_tw` SKIP, 6 tests: 0 failed, 0 errors, 6 skipped
- `test.test_atexit` SKIP, 8 tests: 0 failed, 0 errors, 8 skipped
- `test.test_socket` ERROR, 749 tests: 0 failed, 6 errors, 457 skipped
- `test.test_codecmaps_cn` SKIP, 9 tests: 0 failed, 0 errors, 9 skipped
- `test.test_codecmaps_hk` SKIP, 3 tests: 0 failed, 0 errors, 3 skipped
- `test.test_codecmaps_jp` SKIP, 15 tests: 0 failed, 0 errors, 15 skipped
- `test.test_codecmaps_kr` SKIP, 9 tests: 0 failed, 0 errors, 9 skipped
- `test.test_unittest.testmock.testmock` ERROR, 147 tests: 0 failed, 2 errors, 0 skipped
- `test.test_import` ERROR, 119 tests: 0 failed, 1 errors, 64 skipped
- `test.test_tempfile` ERROR, 118 tests: 0 failed, 1 errors, 13 skipped

Wired, but not on the board until the next nightly measures them: `test_concurrent_futures`, `test_select`, `test_selectors`, `test_thread`.
<!-- /not-ok-rows -->

Every phase-4 module is green, including the eight this section used to list
as not yet green (`test_datetime`, `test_enum`, `test_copy`, `test_listcomps`,
`test_property`, `test_scope`, `test_functools`, `test_traceback`).

Two per-test entries in `scripts/cpython_suite_skips.txt` are worth knowing:

- `test_deque.test_extend` hangs the scoring session. `d.extend(d)`
  consumes the live deque it appends to, which is unbounded and uncatchable.
  Deleting that skip is its regression test.
- `test_format.test_common_format` asks for a 123456-fraction-digit float
  string. That exceeds GemStone's LargeInteger ceiling (~39000 decimal
  digits), so Grail raises `OverflowError`. The skip records a VM limit, not
  a missing fix.

## test_contextlib (tracked baseline, wired 2026-09-30)

Not part of the 26-candidate trial above — neither wired nor deferred there, so
it had simply never been considered. It meets that trial's rule (it RUNS today:
no IMPORTERROR, CRASH or TIMEOUT) and 81 of its 91 tests pass. The score below
was measured on the TEXT arm; the nightly measures IR, so the counts its first
run commits may differ.

| Module | Trial score | Main causes |
|--------|-------------|-------------|
| `test_contextlib` | 91t, 3F 7E (text arm) | `contextlib.chdir` is deliberately unsupported (3). `_GeneratorContextManager` is not callable, so a context manager cannot be used as a decorator (2). `Condition` and `RLock` lack `_is_owned` (2). One each: the `with`/`__exit__` frame position (#1272), a weakref not cleared in `test_nokeepref`, and an ExceptionGroup. |

**Why it is worth tracking.** Its async sibling `test_contextlib_async` has been
wired all along, and the two share `TestBaseExitStack`. So a defect in ordinary
`with` handling was being reported only through the async module: the frame
position bug on #1272 is IDENTICAL for the sync `ExitStack` — measured, same
`('measure', '1/0')` — and nothing on the board said so. Wiring the sync module
is what stops that class of bug hiding behind its async twin.

## Next tranche (tracked baselines, wired 2026-09-28)

26 unwired in-scope candidates were trialed with CPython 3.14.6's own test
files, on Darwin arm64 at `main` 84821c1e. Nine were wired as tracked
baselines. The rule was that a module must RUN today (no IMPORTERROR, CRASH or
TIMEOUT), so its row enters the board with a real count, and most of that count
should trace to one or two causes.

| Module | Trial score | Main cause |
|--------|-------------|------------|
| `test_statistics` | 371t, 37F 201E | `statistics` lacks `NormalDist` (36) and `StatisticsError` (22). `Decimal` does not understand `_generality` (19). **Since replaced by CPython's own `statistics.py` (#1301), and with CPython's `random.py` (#1305) OK: 371t 0F 0E.** |
| `test_abc` | 72t, 0F 64E | 62 are ONE "could not compile this method (codegen gap)", in `test_factory`'s nested classes. |
| `test_userstring` | 71t, 1F 59E | `UserString` lacks str methods (`find`, `strip`, ...), and `str + UserString` is unsupported. |
| `test_exception_group` | 52t, 23F 1E | Mostly "TypeError not raised" (10); a traceback kept that should be None (3). |
| `test_except_star` | 60t, 10F 11E | The same area as `test_exception_group`. |
| `test_generators` | 50t, 10F 10E | Frame `f_locals`, and a `None` where an exception was expected. |
| `test_long` | 47t, 6F 8E | Grail's integer capacity limit: "result exceeds Grail integer capacity", and "OverflowError not raised". |
| `test_exception_hierarchy` | 16t, 2F 3E | |
| `test_copyreg` | 6t, 2F 0E | |

### Trialed and deferred

The latest trial, on 2026-12-18 at `main` c60f37c21, covers all 72 in-scope
modules whose Status was blank. Its results are in
[a comment on #1382](https://github.com/GemTalk/Grail/issues/1382#issuecomment-7859564415):
19 run today, 29 are one missing name away, 14 are blocked by a defect
(ten of them on `TestLoader.discover`, #1237) and 10 need the network or
downloaded data. The six P3 modules among the 19 were wired then, and ten
P4 modules on 2026-12-19: the web, mail and `xml.dom` ones and the five CJK
codec modules, which score OK. Once `TestLoader.discover` existed, seven of
the ten it blocked ran and were wired, `test_pydoc` on 2026-12-20, once
`py_compile` was vendored, and `test_inspect` the same day, once its
`_pickle` import was guarded and `inspect` had CPython's names, and
`test_pathlib` on 2026-12-21, once it compiled (#2674, #2890). Their scores
and causes are in their comments in `scripts/cpython_suite_manifest.txt`.

`test_argparse`, `test_getopt` and `test_optparse` were wired on 2026-12-19,
once `py_compile`, `optparse` and CPython's `getopt` were vendored, and
`test_runpy` (P4) with them. `test_modulefinder` followed on 2026-12-28,
once `dis` answered the two private helpers `modulefinder` reads a module's
imports through, from the module's source rather than its bytecode.

The trial before it was a re-run on 2026-12-13 of #1382's 43 modules (all the P1
and P2 modules then unmeasured, plus `test_argparse` and `test_array`), at
`main` 298997e1b. Its results are in
[a comment on #1382](https://github.com/GemTalk/Grail/issues/1382#issuecomment-7677700777):
22 of the 43 now score OK, where the 2026-10-08 run had none, and none crashes
or times out. 27 had been wired in between. Ten more run and were wired then;
their scores and causes are in their comment in
`scripts/cpython_suite_manifest.txt`. Six remained unwired: `test_argparse`,
`test_array`, `test_ordered_dict` and `test_class` failed at import on the
blockers #1382 named, and `test_future_stmt` and `test_unittest` loaded no tests
until `TestLoader.discover` existed (#1237; it has since 2026-12-19, and both
are wired). `test_class`, `test_argparse`, `test_array` and
`test_ordered_dict` have since been wired too.

The tables that stood here before #1382 went stale in ten days: `test_str`'s
missing `_string` and `test_fstring`'s `\N{...}` had been fixed, and
`test_grammar` stopped somewhere else. So record the next trial in an issue as
well, not here.

**How to re-run this trial.** Copy candidates out of CPython **3.14.8**'s
`Lib/test/`, the release CI pins (`git -C <cpython clone> show
v3.14.8:Lib/test/<file>`), into `src/python/stdlib/test/`, then
`./scripts/run_cpython_suite.sh test.test_foo test.test_bar`. Explicit
arguments override the manifest, and a partial run leaves the committed board
alone ("Scoreboard: NOT rewritten"); the per-module results are in
`out/cpython/scoreboard.json`. Each run starts by deleting the logs of every
module not in the manifest and rewrites that JSON, so copy `out/cpython/`
aside between trial runs. Copy a test package's data directory whole: a
partly vendored one fails at import with a bare `2` (FileNotFoundError's
errno). To wire a module, add it to
`scripts/cpython_suite_manifest.txt`, then run
`python3 scripts/sync_scope_status.py` (CI checks it). When a module
IMPORTERRORs on a `test.support` name, add it to
`src/python/stdlib/test/support/` — that package is explicitly the growth
surface, and its header says so.

---

<sub>Generated from CPython 3.14.4 `Lib/test/`. Verdicts are recommendations for
review, not a final commitment; the Judgment-calls section lists the arguable ones.</sub>

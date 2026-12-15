# The package census — what fraction of pip's most-downloaded packages import

## Why this document exists

The goal is that **unmodified pip-installed packages work under Grail**. A
`kaggle` client now runs end to end, and a long run of stdlib and object-model
fixes landed in the days before this was written. None of that was measured
against the wider ecosystem: an earlier ad-hoc census put roughly 13 of 33
packages at "imports", but it was never written down and its package list is
gone, so it cannot be re-run and cannot be compared against.

This is that measurement, done so someone else can repeat it. Its real output
is not the headline fraction — it is the **ranked gap list** at the bottom,
which says which single fix unblocks the most packages.

## Top 100, re-measured (2026-12-14)

**This section is the current state; the sections below it are history.**
It is the same 100 projects, at the same versions and in the same venv as the
2026-10-15 measurement below, re-run on `main` two months later. The import
and submodule levels were re-measured, and so was the `Tests` column, the same
day (see "The tests column (2026-12-14)" below).

Setup:
- GemStone 4.0.0.a8, Grail `main` at `f704d6521`, Darwin arm64.
- The 2026-10-15 venv, copied to a new path. Its interpreter is now CPython
  3.14.10, because Homebrew upgraded the `python@3.14` it links to (it was
  3.14.8). No project's CPython submodule count changed.
- `./install.sh`, then `./scripts/run_tests.sh` (9156 / 9156, 8 of 8 shards).
- Then `python3.14 scripts/pypi_package_census.py --venv <venv> --submodules`,
  which took 33 minutes.

| Denominator | 2026-10-15 | **2026-12-14** |
| --- | ---: | ---: |
| **pure-Python projects** | 52 / 58 | **55 / 58** |
| depending on a C-extension project | 5 / 15 (+1 shadowed: jinja2) | **10 / 15** (+1 shadowed: jinja2) |
| shipping a C extension | 14 / 27 (+1 shadowed: markupsafe) | **17 / 27** |
| everything measured | 71 / 100 | **82 / 100** |
| **submodules, of those CPython imports** | 1,923 / 2,416 (79.6%) | **2,247 / 2,668** (84.2%) |

**The submodule totals are not like for like.** The 71 projects that imported
both times now import **2,007** of the same 2,416 modules (83.1%). The 11
newcomers add 240 of their 252.

**What moved at the top level.** Eleven projects import that did not. For each,
the fix that unblocked it:

| Project(s) | Was blocked by | Fixed by |
| --- | --- | --- |
| attrs, jsonschema, referencing, jsonschema-specifications | #1418 | #1418 (already re-measured on 2026-11-20, below) |
| rpds-py | its C module's `__all__` and slots | #2287, #2289 (re-measured on 2026-11-20) |
| aiohttp | #1418, through attrs | #1418 |
| fsspec, s3fs | #1413, no `ctypes` | a pure-Python `ctypes` (#1885). It imports, but cannot load a library |
| uvicorn | #1429, `multiprocessing.context` | #1676 |
| googleapis-common-protos | #1428, the `__weakref__` slot check in `type()` | #1659 |
| wrapt | #1428, `'MethodBinding' object is not subscriptable` | #1700 |

**Where the submodules moved**, among projects that imported both times:
- **numpy, 125 → 160 / 166.** Twenty modules needed `fileinput` (#1759).
  The six CompileError 1001s, six `unittest.case.SkipTest` failures and five
  `dlopen` failures are gone too.
- **aiobotocore 19 → 37, pip 169 → 188, rich 68 → 74:** mostly modules that
  needed attrs (#1418).
- **protobuf, 37 → 54 / 55:** 15 modules stopped on `descriptor_pb2` having
  no `FileDescriptorProto`, which was never root-caused, and 2 on the
  `__weakref__` slot check (#1659). All 17 import now.

**Two rows went down, and both are corrections.** #1651 (fixed 2026-10-21)
stopped a failed submodule import from staying bound on its parent package. In
October, a later `from PIL import Image` was answered by the half-built
`PIL.Image` that the first failure left behind, and some modules imported
against it. Now each one runs the import again and fails with the real cause:
- **pillow, 31 → 14 / 91.** 75 modules fail on the shim symbol that stopped
  `PIL.Image` in October as well: `PIL._imaging` needs `_PyBytes_Resize`.
- **google-auth, 40 → 39 / 75.** All 36 of its failures are now
  cryptography's Rust bindings. In October, 24 of them stopped first on #1650
  or #1651, both since fixed.

**markupsafe went from SHADOWED to FAILS.** Grail's bundled markupsafe is
deployed in the namespace the census runs in; the error names its bundled
path. #1713's framework-deploy item says how: `run_tests.sh` commits Flask
there, and with it jinja2. Since #1716 the bundled packages come after
`sys.path`, so `import markupsafe` now finds the venv's copy first. The
persistent-module rule (D10) then refuses it, because it is a different file
with different source under a deployed name. That is #1713's second item, and
the import answers neither copy. jinja2 is still SHADOWED: its import answers
the deployed bundled copy. Why the two differ was not looked into. The same
refusal stops `starlette.templating`. Its `import jinja2` runs the venv's
`jinja2/__init__.py` and is refused at `jinja2.environment`.

**No project crashes the session at either level**, as on 2026-10-15.
`pip._vendor.rich.tree`, which ended its session then, now imports.

**This run found four new walls, all Grail bugs.** None has an issue yet. Each
was reproduced in a few lines against CPython 3.14.10:
- **sqlalchemy, at the top level.** A `__slots__` assigned under an `if` in a
  class body is ignored, so the class keeps a `__dict__`. sqlalchemy's
  `HasMemoized` declares its slots under `if not TYPE_CHECKING:`:

  ```python
  from typing import TYPE_CHECKING
  class HasMemoized:
      if not TYPE_CHECKING:
          __slots__ = ()
  class Result(HasMemoized):
      __slots__ = ("_metadata", "__dict__")
  # CPython: a class.  Grail: TypeError: __dict__ slot disallowed: we already got one
  ```

  For the same reason, `HasMemoized().x = 1` stores an attribute in Grail; in
  CPython it raises `AttributeError`.
- **pandas at the top level, plus numpy (3) and tqdm (1) submodules.** A
  module-level `__doc__ += ...` raises `NameError`, though reading `__doc__`
  works. All four stop on line 218 of `numpy/typing/__init__.py`:

  ```python
  """Module doc."""
  if __doc__ is not None:   # reads fine
      __doc__ += " more"    # Grail: NameError: name '__doc__' is not defined
  ```

- **scipy, at the top level.** Suppose a package's `__init__` is still
  running, and has not yet defined its module `__getattr__`. A
  `from . import missing` then raises
  `NameError: name '__getattr__' is not defined` instead of `ImportError`, so
  scipy's `try: ... except ImportError:` in `_distributor_init.py` does not
  catch it.
- **aiohttp, 8 submodules.** Grail's `mimetypes` is a native module with
  `guess_type` and the maps, but no `MimeTypes` class. This is a stdlib gap of
  the kind #1429 collects.

**Five C-extension projects stop at `dlopen`**, each on one symbol the shim
does not export:
- grpcio: `PyCoro_Type`;
- greenlet: `PyContext_Type`;
- pyarrow: `PyWrapperDescr_Type`;
- regex: `PyExc_TimeoutError`;
- watchfiles: `PyExc_FileNotFoundError`.

`PyCoro_Type` also stops 23 submodules: lxml's `etree` and grpc's `cygrpc`,
and through them beautifulsoup4 and two Google projects. pyarrow got past the
symbol it stopped on in October, `PyArg_ValidateKeywordArguments`.
No issue covers these symbols; #2327 (stock wheels) is the nearest.

### The tests column (2026-12-14)

The `Tests` column was re-measured on the same install the same day, with
`python3.14 scripts/pypi_package_tests.py --venv <venv> --namespace
pypi_tests_2026_12` and the default bounds: a Grail session is recycled after
15 minutes and a project stops at 45. The run took 11 hours.

**Grail passes 17,935 of the 182,774 tests CPython passes (9.8%), down from
18,342 (10.0%) on 2026-10-16.** CPython's count and its 46 projects are
unchanged. One row accounts for the drop: idna fell from 6,420 to 38. Without
idna, Grail gained 5,975 passes. Without botocore, click and sqlalchemy the
total is 16,459 / 42,223 (39.0%, was 42.6%).

27 rows moved, 23 up and 4 down. Why each gain happened was not traced.
- **The largest gains:**
  - packaging: 6,532 → 8,526 / 8,528.
  - click: 346 → 1,476 / 32,990. It now finishes inside the budget.
  - wrapt: 0 → 1,081 / 1,363. Its collection error was #1428's.
  - pyyaml: 330 → 1,229 / 2,606. It also finishes inside the budget now.
  - tomlkit: 265 → 605 / 1,051.
  - requests: 183 → 400 / 414.
  - google-auth: 0 → 179 / 1,674.
- **Now passing all of CPython's tests:** typing-inspection, markupsafe and
  aiohappyeyeballs.
- **Four rows went down. Two are new Grail bugs**, and neither has an issue
  yet:
  - **idna, 6,420 → 38 / 6,424.** A `UnicodeError` subclass whose `__init__`
    calls `super().__init__()` (or `UnicodeError.__init__(self, ...)`)
    re-enters its own `__init__` until `RecursionError`. A plain
    `ValueError` or `Exception` subclass does not.

    ```python
    class IDNAError(UnicodeError):
        def __init__(self, *args, code=None):
            super().__init__(*args)
            self.code = code
    IDNAError("bad label")   # CPython: an instance.  Grail: RecursionError
    ```

    idna's `IDNAError` has this shape, so every test that expects it fails.
    After 48 failures, pytest's unittest traceback filter reads
    `frame.f_globals` from a frame where it is `None`. That is an
    INTERNALERROR, which ends the session. The resumed sessions ran ten more
    tests in what was left of the 45 minutes, and 6,327 were not run.
    `UnicodeError`'s construction changed after 2026-10-16 (47ec1ec3f,
    88b264a71). That is the likely cause, but it was not bisected.
  - **pyasn1, 289 → 10 / 1,242.** All 251 failures are in
    `tests/codec/ber/test_decoder.py`, with `TypeError: 'Decoder' object is not
    callable`. pyasn1 defines `Decoder.__call__` as a `classmethod`, and
    Grail no longer calls an instance through a `__call__` that is a
    `classmethod` or a `staticmethod`:

    ```python
    class Decoder:
        @classmethod
        def __call__(cls, substrate):
            return substrate
    Decoder()(1)   # CPython: 1.  Grail: TypeError: 'Decoder' object is not callable
    ```

  - **s3transfer, 141 → 70 / 676.** Both runs stopped at the budget. This
    time 4 tests timed out, so fewer ran. Not looked into.
  - **pluggy, 123 → 122 / 124.** The new failure is `AttributeError: 'int'
    object has no attribute '__basicsize__'`.

### Every row (2026-12-14)

`Submodules` is Grail's count over CPython's, for projects whose top level
imports; `—` means a single-module wheel. `First blocker` is what stops the
top-level import. A **bold** verdict or submodule count changed since
2026-10-15. `Tests` is the project's own tests that pass under Grail over
those that pass under CPython, measured on 2026-12-14. A **bold** count
changed since 2026-10-16 (rpds-py's since 2026-11-27). "(budget)" means the
run stopped at 45 minutes.

| # | Project | Version | Scope | Verdict | Submodules | Tests | First blocker |
| ---: | --- | --- | --- | --- | ---: | ---: | --- |
| 1 | boto3 | 1.43.106 | pure | IMPORTS | 37 / 37 | no tests |  |
| 2 | packaging | 26.3 | pure | IMPORTS | **21 / 21** | **8,526 / 8,528** |  |
| 3 | typing-extensions | 4.16.0 | pure | IMPORTS | — | no tests |  |
| 4 | idna | 3.20 | pure | IMPORTS | 8 / 8 | **38 / 6,424 (budget)** |  |
| 5 | urllib3 | 2.8.0 | pure | IMPORTS | 27 / 27 | CPython 0 |  |
| 6 | certifi | 2026.7.22 | pure | IMPORTS | 1 / 1 | no tests |  |
| 7 | requests | 2.34.2 | ext-dep | IMPORTS | 18 / 18 | **400 / 414** |  |
| 8 | charset-normalizer | 3.5.2 | ext | IMPORTS | 9 / 9 | 297 / 298 |  |
| 9 | cryptography | 50.0.2 | ext | IMPORTS | 17 / 77 | CPython 0 |  |
| 10 | setuptools | 84.0.0 | pure | FAILS |  | no tests | no `_osx_support` (#1429) |
| 11 | cffi | 2.1.1 | ext | IMPORTS | 16 / 19 | **50 / 1,673 (budget)** |  |
| 12 | pygments | 2.21.0 | pure | IMPORTS | 340 / 340 | **4 / 5,337 (budget)** |  |
| 13 | pyyaml | 6.0.3 | ext | IMPORTS | 15 / 17 | **1,229 / 2,606** |  |
| 14 | python-dateutil | 2.9.0.post0 | pure | IMPORTS | 15 / 15 | CPython 0 |  |
| 15 | six | 1.17.0 | pure | IMPORTS | — | **175 / 182** |  |
| 16 | pluggy | 1.6.0 | pure | IMPORTS | 7 / 7 | **122 / 124** |  |
| 17 | botocore | 1.43.106 | pure | IMPORTS | 73 / 73 | 0 / 80,607 |  |
| 18 | pydantic | 2.14.0 | ext-dep | FAILS |  | CPython 0 | #1414 (pydantic-core extension) |
| 19 | pycparser | 3.11 | pure | IMPORTS | 6 / 6 | **175 / 180** |  |
| 20 | click | 8.5.0 | pure | IMPORTS | 14 / 15 | **1,476 / 32,990** |  |
| 21 | pydantic-core | 2.50.0 | ext | FAILS |  | CPython 0 | #1414 (pydantic-core extension) |
| 22 | anyio | 4.15.1 | pure | IMPORTS | 44 / 44 | CPython 0 |  |
| 23 | numpy | 2.5.4 | ext | IMPORTS | **160 / 166** | no tests |  |
| 24 | pytest | 9.1.1 | pure | IMPORTS | 79 / 79 | 0 / 3,171 |  |
| 25 | iniconfig | 2.3.1 | pure | IMPORTS | 3 / 3 | 54 / 54 |  |
| 26 | annotated-types | 0.8.0 | pure | IMPORTS | 1 / 1 | 242 / 256 |  |
| 27 | h11 | 0.16.0 | pure | IMPORTS | 10 / 10 | no tests |  |
| 28 | typing-inspection | 0.4.4 | pure | IMPORTS | 2 / 2 | **96 / 96** |  |
| 29 | attrs | 26.1.0 | pure | **IMPORTS** | 18 / 18 | CPython 0 |  |
| 30 | s3transfer | 0.19.2 | pure | IMPORTS | 14 / 14 | **70 / 676 (budget)** |  |
| 31 | aiobotocore | 3.9.2 | ext-dep | IMPORTS | **37 / 37** | CPython 0 |  |
| 32 | protobuf | 7.36.2 | ext | IMPORTS | **54 / 55** | no tests |  |
| 33 | httpx | 0.28.1 | pure | IMPORTS | 21 / 22 | CPython 0 |  |
| 34 | markupsafe | 3.0.4 | ext | **FAILS** |  | **79 / 79** | Grail's bundled copy is deployed, so the venv's is refused (#1713) |
| 35 | httpcore | 1.0.9 | pure | IMPORTS | 25 / 25 | 26 / 26 |  |
| 36 | python-dotenv | 1.2.4 | pure | IMPORTS | 5 / 5 | **236 / 242** |  |
| 37 | pyjwt | 2.15.1 | pure | FAILS |  | 0 / 471 | C extension (cryptography's Rust bindings) |
| 38 | platformdirs | 4.13.0 | pure | IMPORTS | 10 / 10 | 682 / 733 |  |
| 39 | fsspec | 2026.9.0 | pure | **IMPORTS** | 41 / 41 | no tests |  |
| 40 | pandas | 3.0.6 | ext | FAILS |  | no tests | module-level `__doc__ +=` is a `NameError`, in `numpy.typing` (no issue yet) |
| 41 | jinja2 | 3.1.6 | ext-dep | SHADOWED |  | **759 / 784** | Grail's bundled copy answers (#1713) |
| 42 | jmespath | 1.1.0 | pure | IMPORTS | 7 / 7 | 1 / 1 |  |
| 43 | pathspec | 1.1.1 | pure | IMPORTS | 30 / 30 | 151 / 197 |  |
| 44 | filelock | 4.1.0 | pure | FAILS |  | CPython 0 | #1413: Grail's `ctypes` cannot load a library |
| 45 | starlette | 1.7.0 | pure | IMPORTS | 33 / 34 | CPython 0 |  |
| 46 | uvicorn | 0.54.0 | pure | **IMPORTS** | 34 / 35 | CPython 0 |  |
| 47 | multidict | 6.9.1 | ext | IMPORTS | 3 / 3 | CPython 0 |  |
| 48 | jsonschema | 4.26.0 | ext-dep | **IMPORTS** | 14 / 14 | no tests |  |
| 49 | rpds-py | 2026.9.1 | ext | **IMPORTS** | — | 132 / 132 |  |
| 50 | yarl | 1.25.1 | ext | IMPORTS | 7 / 7 | CPython 0 |  |
| 51 | aiohttp | 3.14.5 | ext | **IMPORTS** | 44 / 52 | CPython 0 |  |
| 52 | rich | 15.0.0 | pure | IMPORTS | **74 / 75** | no tests |  |
| 53 | tomlkit | 0.15.1 | pure | IMPORTS | 11 / 11 | **605 / 1,051 (budget)** |  |
| 54 | markdown-it-py | 4.2.0 | pure | IMPORTS | 65 / 65 | no tests |  |
| 55 | propcache | 0.5.4 | ext | IMPORTS | 3 / 3 | CPython 0 |  |
| 56 | referencing | 0.37.0 | ext-dep | **IMPORTS** | 6 / 6 | no tests |  |
| 57 | jsonschema-specifications | 2025.9.1 | ext-dep | **IMPORTS** | 1 / 1 | no tests |  |
| 58 | mdurl | 0.1.2 | pure | IMPORTS | 5 / 5 | no tests |  |
| 59 | pillow | 12.3.0 | ext | IMPORTS | **14 / 91** | CPython 0 |  |
| 60 | opentelemetry-api | 1.45.1 | pure | IMPORTS | **29 / 29** | **234 / 256** |  |
| 61 | frozenlist | 1.8.0 | ext | IMPORTS | — | CPython 0 |  |
| 62 | tqdm | 4.70.1 | pure | IMPORTS | 22 / 24 | **115 / 173** |  |
| 63 | pip | 26.2.1 | pure | IMPORTS | **188 / 383** | no tests |  |
| 64 | googleapis-common-protos | 1.75.5 | ext-dep | **IMPORTS** | 64 / 67 | **5 / 9** |  |
| 65 | pyasn1 | 0.6.4 | pure | IMPORTS | 31 / 31 | **10 / 1,242 (budget)** |  |
| 66 | aiosignal | 1.4.0 | ext-dep | IMPORTS | — | CPython 0 |  |
| 67 | aiohappyeyeballs | 2.7.1 | pure | IMPORTS | 4 / 4 | **18 / 18** |  |
| 68 | websockets | 17.2 | ext | IMPORTS | 44 / 44 | no tests |  |
| 69 | annotated-doc | 0.0.5 | pure | IMPORTS | 1 / 1 | 6 / 6 |  |
| 70 | wrapt | 2.5.0 | ext | **IMPORTS** | 13 / 13 | **1,081 / 1,363** |  |
| 71 | pytz | 2026.5 | pure | IMPORTS | 5 / 5 | no tests |  |
| 72 | sniffio | 1.3.1 | pure | IMPORTS | 2 / 2 | no tests |  |
| 73 | tzdata | 2026.5 | pure | IMPORTS | 21 / 21 | 30 / 30 |  |
| 74 | fastapi | 0.143.0 | ext-dep | FAILS |  | CPython 0 | #1414 (pydantic-core extension) |
| 75 | google-auth | 2.61.0 | ext-dep | IMPORTS | **39 / 75** | **179 / 1,674** |  |
| 76 | zipp | 4.1.1 | pure | IMPORTS | 6 / 6 | CPython 0 |  |
| 77 | greenlet | 3.5.6 | ext | FAILS |  | no tests | the shim lacks `PyContext_Type` |
| 78 | importlib-metadata | 9.0.1 | pure | IMPORTS | **11 / 11** | 0 / 56 |  |
| 79 | pydantic-settings | 2.15.0 | ext-dep | FAILS |  | 0 / 535 | #1414 (pydantic-core extension) |
| 80 | wheel | 0.48.0 | pure | IMPORTS | **11 / 13** | **67 / 70** |  |
| 81 | tenacity | 9.2.1 | pure | IMPORTS | 11 / 11 | **176 / 179** |  |
| 82 | trove-classifiers | 2026.9.21.13 | pure | IMPORTS | — | 15 / 18 |  |
| 83 | python-multipart | 0.0.32 | pure | IMPORTS | 7 / 7 | 0 / 158 |  |
| 84 | pyasn1-modules | 0.4.2 | pure | IMPORTS | 131 / 131 | 2 / 282 |  |
| 85 | grpcio-status | 1.84.0 | ext-dep | IMPORTS | 0 / 3 | no tests |  |
| 86 | pyarrow | 26.0.0 | ext | FAILS |  | no tests | the shim lacks `PyWrapperDescr_Type` |
| 87 | sqlalchemy | 2.1.4 | ext | FAILS |  | 0 / 26,954 | `__slots__` assigned under an `if` in a class body is ignored (no issue yet) |
| 88 | hatchling | 1.32.4 | pure | IMPORTS | **65 / 65** | CPython 0 |  |
| 89 | grpcio | 1.84.0 | ext | FAILS |  | no tests | the shim lacks `PyCoro_Type` |
| 90 | pyparsing | 3.3.3 | pure | IMPORTS | 14 / 14 | **25 / 2,028 (budget)** |  |
| 91 | lxml | 6.1.3 | ext | IMPORTS | 6 / 22 | no tests |  |
| 92 | jiter | 0.17.0 | ext | IMPORTS | — | no tests |  |
| 93 | regex | 2026.9.29 | ext | FAILS |  | no tests | the shim lacks `PyExc_TimeoutError` |
| 94 | watchfiles | 1.3.0 | ext | FAILS |  | CPython 0 | the shim lacks `PyExc_FileNotFoundError` |
| 95 | s3fs | 2026.9.0 | ext-dep | **IMPORTS** | 5 / 5 | no tests |  |
| 96 | ruff | 0.17.0 | pure | IMPORTS | 1 / 1 | no tests |  |
| 97 | scipy | 1.18.1 | ext | FAILS |  | no tests | `from . import x` before the package defines `__getattr__` is a `NameError` (no issue yet) |
| 98 | soupsieve | 3.0.1 | pure | IMPORTS | 6 / 6 | **347 / 391** |  |
| 99 | beautifulsoup4 | 4.15.0 | pure | IMPORTS | 11 / 13 | no tests |  |
| 100 | openai | 3.28.0 | ext-dep | FAILS |  | CPython 0 | #1414 (pydantic-core extension) |

### The gap list now, ranked

**By projects blocked at the top level:**

| Gap | Projects |
| --- | --- |
| #1414 pydantic-core's extension needs PEP 489 multi-phase init | pydantic, fastapi, pydantic-settings, openai (and pydantic-core itself) |
| A shim symbol: `PyCoro_Type`, `PyContext_Type`, `PyWrapperDescr_Type`, `PyExc_TimeoutError`, `PyExc_FileNotFoundError` | grpcio, greenlet, pyarrow, regex, watchfiles (all `ext`) |
| #1713 a bundled copy deployed in the namespace | markupsafe (refused), jinja2 (shadowed) |
| `__slots__` under an `if` is ignored (no issue yet) | sqlalchemy (`ext`, but it stops before reaching its extension) |
| module-level `__doc__ +=` is a `NameError` (no issue yet) | pandas (`ext`), in `numpy.typing` |
| `from . import x` before `__getattr__` exists is a `NameError` (no issue yet) | scipy (`ext`) |
| #1429 no `_osx_support` | setuptools |
| #1413 Grail's `ctypes` cannot load a library | filelock |
| cryptography's Rust bindings | pyjwt |

**By submodules blocked** (projects whose top level imports):

| Gap | Submodules | Where |
| --- | ---: | --- |
| #1429 `logging.addLevelName` (the next wall after `setLoggerClass`, #1573) | 184 | pip |
| cryptography's Rust bindings (`_rust` has no `exceptions`, `openssl`, `x509`, …) | 96 | cryptography 60, google-auth 36 |
| the shim lacks `_PyBytes_Resize` (`PIL._imaging`) | 75 | pillow |
| the shim lacks `PyCoro_Type` (`lxml.etree`, grpc's `cygrpc`) | 23 | lxml 16, googleapis-common-protos 3, grpcio-status 3, beautifulsoup4 1 |
| #1429 the rest: `mmap` 5, `_imp` 3, `xmlrpc.client` 2, `py_compile` 2, `_osx_support` 2, `termios`, `cProfile`, `types.CapsuleType` | 17 | pip 6, pillow 2, wheel 2, cffi 2, httpx, rich, tqdm, click, beautifulsoup4 |
| `mimetypes.MimeTypes` (no issue yet) | 8 | aiohttp |
| #1413 Grail's `ctypes` cannot load a library (truststore's `Security`) | 5 | pip |
| module-level `__doc__ +=` (no issue yet) | 4 | numpy 3, tqdm 1 |
| numpy, not root-caused: `'type' object is not subscriptable`, `'Array' object is not callable`, `PyArg_ParseTuple` format `e` | 3 | numpy |
| pyyaml's `_yaml`: the shim lacks `PyUnicode_Decode` | 2 | pyyaml |
| one each: cffi needs setuptools (#1429's `_osx_support`), protobuf's `pyext._message`, uvicorn's watchfiles (`PyExc_FileNotFoundError`), starlette's jinja2 (#1713) | 4 | cffi, protobuf, uvicorn, starlette |

**The biggest row has not moved since October.** #1429's
`logging.addLevelName` is still 184 of pip's 195 failing modules. The next
three are native: cryptography's Rust bindings, then two shim symbols. The
three new Grail bugs above each block one top-level project.

## Top 100, re-measured (2026-10-15)

**Superseded by the 2026-12-14 measurement above; kept as history.** So is
its tests column (2026-10-16).
It is the same 100 projects, at the same versions and in the same venv as the
2026-10-11 measurement below, re-run on `main` after a week of fixes. Most of
those fixes came from that measurement's gap list.

Setup:
- GemStone 4.0, Grail `main` at `c7ffa6b7`, CPython 3.14.8, Darwin arm64.
- `./install.sh`, then `./scripts/run_tests.sh` (8122 / 8122, 8 of 8 shards).
- Then `./scripts/pypi_package_census.py --venv <venv> --submodules`.

| Denominator | 2026-10-11 | **2026-10-15** |
| --- | ---: | ---: |
| **pure-Python projects** | 43 / 58 | **52 / 58** |
| depending on a C-extension project | 4 / 15 | **5 / 15** (+1 shadowed: jinja2) |
| shipping a C extension | 13 / 27 | **14 / 27** (+1 shadowed: markupsafe) |
| everything measured | 60 / 100 | **71 / 100** |
| **submodules, of those CPython imports** | 1,311 / 2,000 | **1,923 / 2,416** (79.6%) |
| **own tests passed, of those CPython passes** (46 projects) | not measured | **18,342 / 182,774** (10.0%) |

**The submodule totals are not like for like.** The denominator grew because
11 more projects import at the top level, and their 370 modules now count.
Over the projects that imported in both runs, Grail went from 1,357 to
**1,597** of the same 2,046 modules (66% to 78%). The 11 newcomers add 326 of
their 370.

**What moved at the top level.** Eleven projects import that did not. For each,
the fix that unblocked it:

| Project(s) | Was blocked by | Fixed by |
| --- | --- | --- |
| boto3, s3transfer | #1411, metaclass `__init__` under `six.add_metaclass` | #1411 |
| requests, click | Grail's own stand-ins answered (G10) | #1634, stand-ins renamed `_grail_requests` / `_grail_click` |
| pytest, iniconfig | #1452 `os.path` gaps, #1412 `\N{}` aliases | #1452, #1412 |
| pyparsing | #1419 `x: T = a, b` | #1419 |
| pytz | #1424, a class inside `__new__` on the IR arm | #1424 |
| soupsieve, beautifulsoup4 | #1420, `sys.version_info` a plain tuple | #1420 (#1586) |
| numpy | its C extension | numpy stage 3 (#1588) |

**No project crashes the session any more, at either level.** On 2026-10-11:
- pytz crashed at the top level;
- 156 submodules crashed: 142 on #1422, 13 on #1423, and `botocore.regions`.

All of those now import: #1422, #1423 and #1424 are fixed, and botocore
imports 73 / 73. One submodule still ends its session,
`pip._vendor.rich.tree`, and it has not been looked at.

**One row went down.** google-auth's submodules fell from 47 / 75 to
**40 / 75**. Two Grail bugs this run exposed account for 24 of its 35
failures (a 25th, newly reached, is #1413's `ctypes`):
- **18 modules hit a newly exposed wall.** They used to stop on the
  `http.client` status constants. #1602 added those, and the same 18 now stop on
  #1650: a decorated override with no docstring reports the base method's
  `__doc__`, which google-auth's `copy_docstring` refuses.
- **6 more fail far from their cause, on #1651.** A failed submodule import
  stays bound on its parent package. So `google.auth.crypt`, which fails on
  cryptography's Rust bindings, is later answered half-built:
  `module 'google.auth.crypt' has no attribute 'Signer'`.

### The tests column (2026-10-16)

`scripts/pypi_package_tests.py` runs each project's own test suite from its
sdist under CPython and under Grail, with the same pytest and the same venv,
and counts the tests that pass under both. The `Tests` column in the table
below is Grail's passes over CPython's.

Setup: Grail `main` at `9fb5d23a` (later than the import measurement above,
and including #1661), `./install.sh`, then
`./scripts/pypi_package_tests.py --venv <venv>` with the default bounds: a
Grail session is recycled after 15 minutes and a project stops at 45.

**Grail passes 18,342 of the 182,774 tests CPython passes (10.0%), over the
46 projects where CPython passes any.** Three large suites where Grail passes
almost none dominate that total: botocore (0 / 80,607, collection timed out),
click (346 / 32,990, stopped at the budget) and sqlalchemy (0 / 26,954).
Without those three it is **17,996 / 42,223 (42.6%)**. Per project, the
median is 65%:
- **All of CPython's passes:** 5 projects (iniconfig, httpcore, jmespath,
  annotated-doc, tzdata).
- **90% or more:** 14 projects, including idna (6,420 / 6,424),
  charset-normalizer, pluggy, six, pycparser, typing-inspection and tenacity.
- **None:** 13 projects. Most never get past collection:
  - **A C extension or its stand-in is missing:**
    - cffi: no `ctypes`, #1413.
    - pyjwt: cryptography's Rust bindings.
    - rpds-py: `execution of extension module rpds.rpds failed`. Since
      fixed: 130 / 132 on 2026-11-20 (see "Re-measured since" below).
    - googleapis-common-protos: grpc's `cygrpc` fails to `dlopen`.
    - pydantic-settings: `pydantic_core` has no `ArgsKwargs`.
  - **A Grail bug at collection:**
    - wrapt: `'MethodBinding' object is not subscriptable` (#1428).
    - pytest's own suite: `'code' object has no attribute 'co_names'`.
    - google-auth: `'Class' object has no attribute 'CollectError'`.
    - sqlalchemy: `directly inherits TypingOnly but has additional
      attributes {'_is_protocol'}`.
    - importlib-metadata: a forward-reference annotation, `Symlink`.
  - **Too slow or too big:**
    - botocore's collection timed out.
    - python-multipart runs out of memory in `parametrize_class`.
    - pygments ran 117 tests in its 45 minutes, all failing.
- **Stopped at the 45-minute budget**, with the rest scored as not run: 7
  projects (pygments, pyyaml, click, s3transfer, tomlkit, pyasn1, pyparsing).
  Their counts are a floor, not a measurement of the whole suite.

**54 projects have no comparison**, and the column says why:
- **30 have no tests in their sdist.** Many ship tests only in the git
  repository (boto3, numpy, pandas, rich, pip, scipy).
- **24 have a suite that CPython passes none of in this venv.** That is the
  harness, not Grail: the venv holds the projects' runtime dependencies, not
  their test ones.
  - **13 need a test-only package:**
    - `hypothesis`: attrs, pydantic-core.
    - `trustme`: urllib3, anyio.
    - one each: `moto` (aiobotocore), `trio` (httpx), `coverage`
      (aiohttp), `blockbuster` (starlette), `pytest_asyncio` (openai),
      `opentelemetry.sdk` (fastapi), `jaraco.*` (zipp),
      `cryptography_vectors` (cryptography).
    - pillow: `No module named 'tests'`.
  - **4 configure a pytest plugin** that is not installed:
    - pytest-asyncio's `asyncio_default_fixture_loop_scope` (filelock,
      aiosignal);
    - pytest-timeout's `timeout` (watchfiles);
    - pytest-run-parallel's `thread_unsafe` marker (pydantic).
  - **5 are lost to the runner itself:** uvicorn, multidict, yarl, propcache
    and frozenlist. They set `faulthandler_timeout`, the runner passes
    `-p no:faulthandler`, and their `filterwarnings = error` turns the
    resulting `Unknown config option` warning into an INTERNALERROR. That
    happens under CPython as well as Grail.
  - **2 others:** python-dateutil has 6 collection errors; hatchling
    collects no tests.

  Installing those dependencies, and dropping `-p no:faulthandler` for a
  project that configures it, would widen the comparison. Neither is done
  here.

**The run was interrupted and resumed.** At 04:00 a sweep of old files under
`/private/tmp` emptied the venv the census had been using since 2026-10-11.
The 38 projects after jinja2 then scored "CPython passes none" in a single
second. The venv was rebuilt at the same 100 pinned versions, outside `/tmp`,
and those 38 plus jinja2 were run again. jinja2 scored the same, 666 / 784,
both times. pytest is deployed once per venv path in the runner's namespace,
and importing it from the new path failed (`@pytest.fixture is being applied
more than once`). So the rerun used a new namespace, through the runner's new
`--namespace` option. The stale `pypi_package_tests` namespace is still on
the stone.

### Re-measured since: the jsonschema family (2026-11-20, 2026-11-27)

A teammate reported that rpds-py's native module created all five of its
classes, but its `__all__` was `[]`. So its package's `from .rpds import *`
exported nothing, and jsonschema failed on `HashTrieMap`. These five projects
were re-measured once that was fixed. **The headline numbers above were not.**

Setup:
- Grail `main` at `d2a4cb08`, CPython 3.14.8, Darwin arm64.
- A venv holding only these projects and their dependencies, at the census's
  versions, with pytest 9.1.1 as before.
- `--only attrs,referencing,rpds-py,jsonschema,jsonschema-specifications`, for
  `--submodules` and for the tests runner.
- Re-measured on 2026-11-27, in the same venv, once every gap below was
  fixed: Grail `main` at `ad6b3b369` plus #2372. The tests runner needs #2372:
  without it, no pytest imports under `--namespace` (#2371).

| Project | 2026-10-15 | **2026-11-20** | Submodules | Tests |
| --- | --- | --- | ---: | ---: |
| attrs | FAILS, #1418 | **IMPORTS** | 18 / 18 | CPython 0 |
| rpds-py | FAILS, C extension | **IMPORTS** | — | **132 / 132** (130 on 2026-11-20, 0 before) |
| jsonschema | FAILS, #1418 | **IMPORTS** | **14 / 14** (13 on 2026-11-20) | no tests |
| referencing | FAILS, #1418 | **IMPORTS** | 6 / 6 | no tests |
| jsonschema-specifications | FAILS, #1418 | **IMPORTS** | 1 / 1 | no tests |

jsonschema validates and rejects instances as it does under CPython. The fixes:
- **#1418**, attrs, closed late on 2026-10-15, after that day's measurement.
- **#2287:** a C module's `__all__` filled in place is exported whole; this
  was the reported bug. `PyMapping_Items` also answers its pairs in CPython's
  layout, so `HashTrieMap({'a': 1})` works.
- **#2289:** a PyO3 class's operators reach its slots. `PyType_FromSpec`
  keeps every suite slot, so `HashTrieMap` subscripts, has a `len()`, compares
  and hashes, and `HashTrieSet` supports `|`. `PyIter_Next` also answers tuples
  in CPython's layout, so `HashTrieMap(d.items())` works.

Nothing fails now. Every gap the 2026-11-20 run found is fixed. The
2026-11-27 run measured the first three, and on 2026-11-26 a probe of `main`
(`ad6b3b369`) found the two pytest ones behaving as they do in CPython:
- **`jsonschema.cli`** imports: Grail's `pkgutil` has `resolve_name` (#2297,
  PR #2303). jsonschema's eight `benchmarks` modules need `pyperf`, which
  CPython lacks in this venv too, so they are not counted.
- **rpds-py's `test_fromkeys_explicit_value_not_copied`** passes: a list
  passed into C comes back as the caller's own list, so the caller's `append`
  reaches the list `HashTrieMap.fromkeys(keys, [])` stores (#2301, PR #2337).
- **rpds-py's `test_reverse`** passes: `reversed()` calls a wheel class's
  `__reversed__` (#2300, PR #2316).
- **pytest's assertion rewriting** explains a failed comparison: Grail's
  `builtins` has `locals` (#2298, PR #2308).
- **pytest 9.2.0's** `importlib.util.source_hash` exists (#2299, PR #2309).
  The runs here still pin 9.1.1, to compare with 2026-11-20, so 9.2.0 itself
  is not measured.

Three more differences from CPython were found and fixed along the way. They
match CPython 3.14 now, but rpds-py's tests do not reach them: `reversed()` of a
wheel object that is not a sequence (#2313), `reversed()` of a wheel class
(#2314), and subclassing a wheel type that is not an acceptable base type
(#2315). PR #2344 fixed the first two and PR #2360 the third.

### Every row (2026-10-15)

`Submodules` is Grail's count over CPython's, for projects whose top level
imports; `—` means a single-module wheel. `First blocker` is what stops the
top-level import. `Tests` is the project's own tests that pass under Grail over those
that pass under CPython (see above); "(budget)" means the run stopped at 45 minutes. A **bold** verdict changed since 2026-10-11.
The five rows marked "re-measured" come from the section above, each on the date it names;
the rest are 2026-10-15's.

| # | Project | Version | Scope | Verdict | Submodules | Tests | First blocker |
| ---: | --- | --- | --- | --- | ---: | ---: | --- |
| 1 | boto3 | 1.43.106 | pure | **IMPORTS** | 37 / 37 | no tests |  |
| 2 | packaging | 26.3 | pure | IMPORTS | 20 / 21 | 6,532 / 8,528 |  |
| 3 | typing-extensions | 4.16.0 | pure | IMPORTS | — | no tests |  |
| 4 | idna | 3.20 | pure | IMPORTS | 8 / 8 | 6,420 / 6,424 |  |
| 5 | urllib3 | 2.8.0 | pure | IMPORTS | 27 / 27 | CPython 0 |  |
| 6 | certifi | 2026.7.22 | pure | IMPORTS | 1 / 1 | no tests |  |
| 7 | requests | 2.34.2 | ext-dep | **IMPORTS** | 18 / 18 | 183 / 414 |  |
| 8 | charset-normalizer | 3.5.2 | ext | IMPORTS | 9 / 9 | 297 / 298 |  |
| 9 | cryptography | 50.0.2 | ext | IMPORTS | 17 / 77 | CPython 0 |  |
| 10 | setuptools | 84.0.0 | pure | FAILS |  | no tests | no `_osx_support` (#1429); #1523 is fixed |
| 11 | cffi | 2.1.1 | ext | IMPORTS | 16 / 19 | 0 / 1,673 |  |
| 12 | pygments | 2.21.0 | pure | IMPORTS | 340 / 340 | 0 / 5,337 (budget) |  |
| 13 | pyyaml | 6.0.3 | ext | IMPORTS | 15 / 17 | 330 / 2,606 (budget) |  |
| 14 | python-dateutil | 2.9.0.post0 | pure | IMPORTS | 15 / 15 | CPython 0 |  |
| 15 | six | 1.17.0 | pure | IMPORTS | — | 166 / 182 |  |
| 16 | pluggy | 1.6.0 | pure | IMPORTS | 7 / 7 | 123 / 124 |  |
| 17 | botocore | 1.43.106 | pure | IMPORTS | 73 / 73 | 0 / 80,607 |  |
| 18 | pydantic | 2.14.0 | ext-dep | FAILS |  | CPython 0 | #1414 (pydantic-core extension) |
| 19 | pycparser | 3.11 | pure | IMPORTS | 6 / 6 | 174 / 180 |  |
| 20 | click | 8.5.0 | pure | **IMPORTS** | 14 / 15 | 346 / 32,990 (budget) |  |
| 21 | pydantic-core | 2.50.0 | ext | FAILS |  | CPython 0 | #1414 (pydantic-core extension) |
| 22 | anyio | 4.15.1 | pure | IMPORTS | 44 / 44 | CPython 0 |  |
| 23 | numpy | 2.5.4 | ext | **IMPORTS** | 125 / 166 | no tests |  |
| 24 | pytest | 9.1.1 | pure | **IMPORTS** | 79 / 79 | 0 / 3,171 |  |
| 25 | iniconfig | 2.3.1 | pure | **IMPORTS** | 3 / 3 | 54 / 54 |  |
| 26 | annotated-types | 0.8.0 | pure | IMPORTS | 1 / 1 | 242 / 256 |  |
| 27 | h11 | 0.16.0 | pure | IMPORTS | 10 / 10 | no tests |  |
| 28 | typing-inspection | 0.4.4 | pure | IMPORTS | 2 / 2 | 93 / 96 |  |
| 29 | attrs | 26.1.0 | pure | **IMPORTS** | 18 / 18 | CPython 0 | re-measured 2026-11-20 |
| 30 | s3transfer | 0.19.2 | pure | **IMPORTS** | 14 / 14 | 141 / 676 (budget) |  |
| 31 | aiobotocore | 3.9.2 | ext-dep | IMPORTS | 19 / 37 | CPython 0 |  |
| 32 | protobuf | 7.36.2 | ext | IMPORTS | 37 / 55 | no tests |  |
| 33 | httpx | 0.28.1 | pure | IMPORTS | 21 / 22 | CPython 0 |  |
| 34 | markupsafe | 3.0.4 | ext | SHADOWED |  | 54 / 79 | Grail's bundled copy answers (G10) |
| 35 | httpcore | 1.0.9 | pure | IMPORTS | 25 / 25 | 26 / 26 |  |
| 36 | python-dotenv | 1.2.4 | pure | IMPORTS | 5 / 5 | 205 / 242 |  |
| 37 | pyjwt | 2.15.1 | pure | FAILS |  | 0 / 471 | C extension (cryptography) |
| 38 | platformdirs | 4.13.0 | pure | IMPORTS | 10 / 10 | 682 / 733 |  |
| 39 | fsspec | 2026.9.0 | pure | FAILS |  | no tests | #1413 |
| 40 | pandas | 3.0.6 | ext | FAILS |  | no tests | `NameError: __doc__` at import, now that numpy imports (not yet root-caused) |
| 41 | jinja2 | 3.1.6 | ext-dep | SHADOWED |  | 666 / 784 | Grail's bundled copy answers (G10) |
| 42 | jmespath | 1.1.0 | pure | IMPORTS | 7 / 7 | 1 / 1 |  |
| 43 | pathspec | 1.1.1 | pure | IMPORTS | 30 / 30 | 151 / 197 |  |
| 44 | filelock | 4.1.0 | pure | FAILS |  | CPython 0 | #1413 |
| 45 | starlette | 1.7.0 | pure | IMPORTS | 33 / 34 | CPython 0 |  |
| 46 | uvicorn | 0.54.0 | pure | FAILS |  | CPython 0 | #1429 |
| 47 | multidict | 6.9.1 | ext | IMPORTS | 3 / 3 | CPython 0 |  |
| 48 | jsonschema | 4.26.0 | ext-dep | **IMPORTS** | 14 / 14 | no tests | re-measured 2026-11-27 |
| 49 | rpds-py | 2026.9.1 | ext | **IMPORTS** | — | 132 / 132 | re-measured 2026-11-27 |
| 50 | yarl | 1.25.1 | ext | IMPORTS | 7 / 7 | CPython 0 |  |
| 51 | aiohttp | 3.14.5 | ext | FAILS |  | CPython 0 | #1418 (attrs) |
| 52 | rich | 15.0.0 | pure | IMPORTS | 68 / 75 | no tests |  |
| 53 | tomlkit | 0.15.1 | pure | IMPORTS | 11 / 11 | 265 / 1,051 (budget) |  |
| 54 | markdown-it-py | 4.2.0 | pure | IMPORTS | 65 / 65 | no tests |  |
| 55 | propcache | 0.5.4 | ext | IMPORTS | 3 / 3 | CPython 0 |  |
| 56 | referencing | 0.37.0 | ext-dep | **IMPORTS** | 6 / 6 | no tests | re-measured 2026-11-20 |
| 57 | jsonschema-specifications | 2025.9.1 | ext-dep | **IMPORTS** | 1 / 1 | no tests | re-measured 2026-11-20 |
| 58 | mdurl | 0.1.2 | pure | IMPORTS | 5 / 5 | no tests |  |
| 59 | pillow | 12.3.0 | ext | IMPORTS | 31 / 91 | CPython 0 |  |
| 60 | opentelemetry-api | 1.45.1 | pure | IMPORTS | 28 / 29 | 168 / 256 |  |
| 61 | frozenlist | 1.8.0 | ext | IMPORTS | — | CPython 0 |  |
| 62 | tqdm | 4.70.1 | pure | IMPORTS | 22 / 24 | 111 / 173 |  |
| 63 | pip | 26.2.1 | pure | IMPORTS | 169 / 383 | no tests |  |
| 64 | googleapis-common-protos | 1.75.5 | ext-dep | FAILS |  | 0 / 9 | #1428 |
| 65 | pyasn1 | 0.6.4 | pure | IMPORTS | 31 / 31 | 289 / 1,242 (budget) |  |
| 66 | aiosignal | 1.4.0 | ext-dep | IMPORTS | — | CPython 0 |  |
| 67 | aiohappyeyeballs | 2.7.1 | pure | IMPORTS | 4 / 4 | 16 / 18 |  |
| 68 | websockets | 17.2 | ext | IMPORTS | 44 / 44 | no tests |  |
| 69 | annotated-doc | 0.0.5 | pure | IMPORTS | 1 / 1 | 6 / 6 |  |
| 70 | wrapt | 2.5.0 | ext | FAILS |  | 0 / 1,363 | #1428 (`'MethodBinding' object is not subscriptable`) |
| 71 | pytz | 2026.5 | pure | **IMPORTS** | 5 / 5 | no tests |  |
| 72 | sniffio | 1.3.1 | pure | IMPORTS | 2 / 2 | no tests |  |
| 73 | tzdata | 2026.5 | pure | IMPORTS | 21 / 21 | 30 / 30 |  |
| 74 | fastapi | 0.143.0 | ext-dep | FAILS |  | CPython 0 | #1414 (pydantic-core extension) |
| 75 | google-auth | 2.61.0 | ext-dep | IMPORTS | 40 / 75 | 0 / 1,674 |  |
| 76 | zipp | 4.1.1 | pure | IMPORTS | 6 / 6 | CPython 0 |  |
| 77 | greenlet | 3.5.6 | ext | FAILS |  | no tests | C extension |
| 78 | importlib-metadata | 9.0.1 | pure | IMPORTS | 10 / 11 | 0 / 56 |  |
| 79 | pydantic-settings | 2.15.0 | ext-dep | FAILS |  | 0 / 535 | #1414 (pydantic-core extension) |
| 80 | wheel | 0.48.0 | pure | IMPORTS | 9 / 13 | 30 / 70 |  |
| 81 | tenacity | 9.2.1 | pure | IMPORTS | 11 / 11 | 168 / 179 |  |
| 82 | trove-classifiers | 2026.9.21.13 | pure | IMPORTS | — | 15 / 18 |  |
| 83 | python-multipart | 0.0.32 | pure | IMPORTS | 7 / 7 | 0 / 158 |  |
| 84 | pyasn1-modules | 0.4.2 | pure | IMPORTS | 131 / 131 | 2 / 282 |  |
| 85 | grpcio-status | 1.84.0 | ext-dep | IMPORTS | 0 / 3 | no tests |  |
| 86 | pyarrow | 26.0.0 | ext | FAILS |  | no tests | C extension |
| 87 | sqlalchemy | 2.1.4 | ext | FAILS |  | 0 / 26,954 | #1428: its `TypingOnly` check sees attributes Grail adds to a class |
| 88 | hatchling | 1.32.4 | pure | IMPORTS | 63 / 65 | CPython 0 |  |
| 89 | grpcio | 1.84.0 | ext | FAILS |  | no tests | C extension |
| 90 | pyparsing | 3.3.3 | pure | **IMPORTS** | 14 / 14 | 10 / 2,028 (budget) |  |
| 91 | lxml | 6.1.3 | ext | IMPORTS | 6 / 22 | no tests |  |
| 92 | jiter | 0.17.0 | ext | IMPORTS | — | no tests |  |
| 93 | regex | 2026.9.29 | ext | FAILS |  | no tests | C extension |
| 94 | watchfiles | 1.3.0 | ext | FAILS |  | CPython 0 | C extension |
| 95 | s3fs | 2026.9.0 | ext-dep | FAILS |  | no tests | #1413 |
| 96 | ruff | 0.17.0 | pure | IMPORTS | 1 / 1 | no tests |  |
| 97 | scipy | 1.18.1 | ext | FAILS |  | no tests | `NameError: submodules` at import, now that numpy imports (not yet root-caused) |
| 98 | soupsieve | 3.0.1 | pure | **IMPORTS** | 6 / 6 | 346 / 391 |  |
| 99 | beautifulsoup4 | 4.15.0 | pure | **IMPORTS** | 11 / 13 | no tests |  |
| 100 | openai | 3.28.0 | ext-dep | FAILS |  | CPython 0 | #1414 (pydantic-core extension) |

### The gap list, ranked (2026-10-15)

**By projects blocked at the top level** (pure and ext-dep rows; C extensions
excluded):

| Gap | Projects |
| --- | --- |
| ~~#1418 `object.__setattr__.__get__(obj)` re-dispatches to the override (attrs)~~ fixed; all four import as of 2026-11-20 | ~~attrs, jsonschema, referencing, jsonschema-specifications~~ (aiohttp not re-measured) |
| #1414 pydantic-core's extension needs PEP 489 multi-phase init | pydantic, fastapi, pydantic-settings, openai (and pydantic-core itself) |
| #1413 no `ctypes` | fsspec, filelock, s3fs |
| #1428 object-model gaps | googleapis-common-protos (and wrapt, sqlalchemy) |
| #1429 stdlib gaps: `_osx_support`, `multiprocessing.context` | setuptools, uvicorn |
| cryptography's Rust bindings | pyjwt |

**By submodules blocked** (projects whose top level imports):

| Gap | Submodules | Where |
| --- | ---: | --- |
| #1429 `logging.addLevelName` (the next wall after `setLoggerClass`, #1573) | 184 | pip |
| cryptography's Rust bindings (`_rust` has no `openssl`, `exceptions`, `x509`, …) | 66 | cryptography 58, google-auth 8 |
| pillow's Python modules after its extension is missing (`PIL.ImageFile` has no `ImageFile`, …) | 45 | pillow; inferred, not root-caused |
| #1418 attrs (fixed since; these modules not re-measured) | 41 | pip 17, aiobotocore 16, rich 6, google-auth 2 |
| #1429 the rest: `types.CapsuleType`, `mmap`, `email.policy.EmailPolicy`, `unittest.case.SkipTest`, `importlib.metadata` (`Distribution`, and `version()` of an installed package), `xmlrpc.client`, `py_compile`, `plistlib`, `cProfile`, `termios`, `_imp` | 41 | pillow, numpy, pip, wheel, hatchling, aiobotocore, … |
| `dlopen` of a C extension fails | 27 | lxml 16, numpy 5, grpcio-status 2, pillow 2, beautifulsoup4 1, pyyaml 1 |
| #1429 no `fileinput` | 20 | numpy |
| #1650 a decorated override reports the base method's `__doc__` | 18 | google-auth |
| `google.protobuf.descriptor_pb2` has no `FileDescriptorProto` | 15 | protobuf; not yet root-caused |
| numpy: a CompileError 1001 compiling a method (6), `NameError: __doc__` (3), and two `TypeError`s; not yet root-caused | 11 | numpy 10, tqdm 1 |
| #1413 `ctypes` | 8 | pip 5, cffi, google-auth, wheel |
| #1651 a failed import's half-built module is answered later | 6 | google-auth |
| #1428 `__weakref__` slot check | 3 | protobuf 2, grpcio-status 1 |

**Most of the pure-Python queue is now two issues.** #1418 (attrs) blocks four
top-level projects and 41 submodules. (#1418 has since been fixed; see
"Re-measured since" above.) #1429's `logging.addLevelName` alone is
184 of pip's modules. The C-extension rows have not moved: pydantic-core,
cryptography and the `dlopen` failures are the native-extension track.

## Top 100, with submodules (2026-10-11)

**Superseded by the 2026-10-15 measurement above; kept as history.** Two
things changed from the measurement just below it. The list is now the top
**100** (the 2026-10-01 snapshot, so 51 new names). And `--submodules` (see
Method) scores every module each importing project installed, not just
`import X`.

**Updated 2026-10-12 for G5 only.** #1467 added `importlib.abc` and
`importlib.machinery.PathFinder`, and the three projects G5 blocked were
re-measured at the same versions, on `main` at `ddb1fdab` plus the #1523 fix.
importlib-metadata now imports (submodules 10 / 11). setuptools and pytest
still fail, at new first walls: #1523 and #1452. The rows, the gap tables and
the project totals below include this. The submodule totals do not, and
nothing else was re-measured.

**Updated 2026-10-13 for h11 and httpcore only.** Both CRASHed on
`InternalError 2261`, which turned out to be two defects stacked (see G12 in
the history below). h11's `Sentinel` metaclass makes each sentinel its own
type with `v.__class__ = v`; Grail refused that, and signalled the refusal
from inside a kernel handler that runs in protected mode, so the `except` that
caught it died on its first import. Behind that, a tuple holding a class whose
instances are unhashable (`__hash__ = None`, as h11's event classes are)
hashed to `None`. With both fixed, h11 0.16.0 and httpcore 1.0.9 import, and
an h11 client/server exchange matches CPython byte for byte. Their rows, the
totals and the gap tables below include this. The submodule counts were taken
in a venv holding only these two (and certifi), where all 11 / 11 and 25 / 25
that CPython imports also import; the census venv also has anyio, which adds
httpcore's anyio backend to that denominator. Nothing else was re-measured.

Setup: GemStone 4.0 (build 2026-09-23), Grail `main` at `322a9092`, CPython
3.14.8, Darwin arm64. `./install.sh`, then `./scripts/run_tests.sh` (7803/7803,
8 of 8 shards), then
`./scripts/pypi_package_census.py --venv <venv> --submodules` against a fresh
venv of all 100 (pip resolved every one).

Controls: `nosuchmodule_xyz` and `nosuchmodule_xyz.sub` report
`ModuleNotFoundError` through both the single-module and the `--list` probe,
and `numpy` reports a catchable `ImportError`. The list runner was tested
against a fake package whose submodules exit the process and hang. It marked
them `CRASH` and `TIMEOUT` and resumed with the rest.

| Denominator | Import |
| --- | --- |
| **pure-Python projects** | **43 / 58** (+1 shadowed: click) |
| depending on a C-extension project | 4 / 15 (+2 shadowed: requests, jinja2) |
| shipping a C extension | 13 / 27 (+1 shadowed: markupsafe) |
| everything measured | **60 / 100** |
| **submodules, of those CPython imports** | **1,311 / 2,000** (65.6%) |

**Continuity with the top 50.** Of the 49 names carried over, 28 import:
exactly the 28/50 measured earlier the same day, with `litellm` (which failed)
now outside the list. The 51 new names score 29/51, 20/26 of them pure.

**The submodule level.** 51 projects import at the top level and have
submodules. 23 of them import every submodule CPython can. The 2,056 modules
their wheels install include 56 that CPython itself cannot import:
Windows-only modules, urllib3's emscripten backend (vendored in pip as well),
and modules that need an optional dependency pip did not install (`trio`,
`docutils`, `_tkinter`, …). Those 56 are left out of the denominator. Two
projects dominate the 689 Grail failures: pip (217, of which 184 are one
missing `logging` function) and
pyasn1-modules (130, one uncatchable crash). Without them the figure is
1,144 / 1,486 (77%).

**One project crashes the session at the top level** (three did; h11 and
httpcore were fixed on 2026-10-13, see the note above):
* `pytz` crashes only on the IR arm (#1424); it imports with `GRAIL_IR_CODEGEN=0`.

**At the submodule level, 156 modules crash**:
* 142 on #1422;
* 13 on #1423;
* 1 more, `botocore.regions`, whose session died with no message and has not
  been looked at.

### Every row (2026-10-11)

`Submodules` is Grail's count over CPython's, for projects whose top level
imports; `—` means a single-module wheel. `First blocker` is what stops the
top-level import.

| # | Project | Version | Scope | Verdict | Submodules | First blocker |
| ---: | --- | --- | --- | --- | ---: | --- |
| 1 | boto3 | 1.43.106 | pure | FAILS |  | #1411 (via `dateutil.tz`) |
| 2 | packaging | 26.3 | pure | IMPORTS | 20 / 21 |  |
| 3 | typing-extensions | 4.16.0 | pure | IMPORTS | — |  |
| 4 | idna | 3.20 | pure | IMPORTS | 7 / 8 |  |
| 5 | urllib3 | 2.8.0 | pure | IMPORTS | 27 / 27 |  |
| 6 | certifi | 2026.7.22 | pure | IMPORTS | 1 / 1 |  |
| 7 | requests | 2.34.2 | ext-dep | SHADOWED |  | Grail's bundled copy answers (G10) |
| 8 | charset-normalizer | 3.5.2 | ext | IMPORTS | 9 / 9 |  |
| 9 | cryptography | 50.0.2 | ext | IMPORTS | 17 / 77 |  |
| 10 | setuptools | 84.0.0 | pure | FAILS |  | #1523, then four stdlib gaps |
| 11 | cffi | 2.1.1 | ext | IMPORTS | 16 / 19 |  |
| 12 | pygments | 2.21.0 | pure | IMPORTS | 311 / 340 |  |
| 13 | pyyaml | 6.0.3 | ext | IMPORTS | 15 / 17 |  |
| 14 | python-dateutil | 2.9.0.post0 | pure | IMPORTS | 8 / 15 |  |
| 15 | six | 1.17.0 | pure | IMPORTS | — |  |
| 16 | pluggy | 1.6.0 | pure | IMPORTS | 7 / 7 |  |
| 17 | botocore | 1.43.106 | pure | IMPORTS | 23 / 73 |  |
| 18 | pydantic | 2.14.0 | ext-dep | FAILS |  | #1414 (pydantic-core extension) |
| 19 | pycparser | 3.11 | pure | IMPORTS | 6 / 6 |  |
| 20 | click | 8.5.0 | pure | SHADOWED |  | Grail's bundled copy answers (G10) |
| 21 | pydantic-core | 2.50.0 | ext | FAILS |  | #1414 (pydantic-core extension) |
| 22 | anyio | 4.15.1 | pure | IMPORTS | 43 / 44 |  |
| 23 | numpy | 2.5.4 | ext | FAILS |  | C extension (numpy) |
| 24 | pytest | 9.1.1 | pure | FAILS |  | #1452, then #1412 (via iniconfig) |
| 25 | iniconfig | 2.3.1 | pure | FAILS |  | #1412 |
| 26 | annotated-types | 0.8.0 | pure | IMPORTS | 1 / 1 |  |
| 27 | h11 | 0.16.0 | pure | IMPORTS | 11 / 11 |  |
| 28 | typing-inspection | 0.4.4 | pure | IMPORTS | 2 / 2 |  |
| 29 | attrs | 26.1.0 | pure | FAILS |  | #1418 (attrs) |
| 30 | s3transfer | 0.19.2 | pure | FAILS |  | #1411 (via `dateutil.tz`) |
| 31 | aiobotocore | 3.9.2 | ext-dep | IMPORTS | 10 / 37 |  |
| 32 | protobuf | 7.36.2 | ext | IMPORTS | 37 / 55 |  |
| 33 | httpx | 0.28.1 | pure | IMPORTS | 21 / 22 |  |
| 34 | markupsafe | 3.0.4 | ext | SHADOWED |  | Grail's bundled copy answers (G10) |
| 35 | httpcore | 1.0.9 | pure | IMPORTS | 25 / 25 (see the 2026-10-13 note) |  |
| 36 | python-dotenv | 1.2.4 | pure | IMPORTS | 5 / 5 |  |
| 37 | pyjwt | 2.15.1 | pure | FAILS |  | C extension (cryptography) |
| 38 | platformdirs | 4.13.0 | pure | IMPORTS | 8 / 10 |  |
| 39 | fsspec | 2026.9.0 | pure | FAILS |  | #1413 |
| 40 | pandas | 3.0.6 | ext | FAILS |  | C extension (numpy) |
| 41 | jinja2 | 3.1.6 | ext-dep | SHADOWED |  | Grail's bundled copy answers (G10) |
| 42 | jmespath | 1.1.0 | pure | IMPORTS | 7 / 7 |  |
| 43 | pathspec | 1.1.1 | pure | IMPORTS | 30 / 30 |  |
| 44 | filelock | 4.1.0 | pure | FAILS |  | #1413 |
| 45 | starlette | 1.7.0 | pure | IMPORTS | 33 / 34 |  |
| 46 | uvicorn | 0.54.0 | pure | FAILS |  | #1429 |
| 47 | multidict | 6.9.1 | ext | IMPORTS | 3 / 3 |  |
| 48 | jsonschema | 4.26.0 | ext-dep | FAILS |  | #1418 (attrs) |
| 49 | rpds-py | 2026.9.1 | ext | FAILS |  | C extension |
| 50 | yarl | 1.25.1 | ext | IMPORTS | 7 / 7 |  |
| 51 | aiohttp | 3.14.5 | ext | FAILS |  | #1418 (attrs) |
| 52 | rich | 15.0.0 | pure | IMPORTS | 68 / 75 |  |
| 53 | tomlkit | 0.15.1 | pure | IMPORTS | 11 / 11 |  |
| 54 | markdown-it-py | 4.2.0 | pure | IMPORTS | 65 / 65 |  |
| 55 | propcache | 0.5.4 | ext | IMPORTS | 3 / 3 |  |
| 56 | referencing | 0.37.0 | ext-dep | FAILS |  | #1418 (attrs) |
| 57 | jsonschema-specifications | 2025.9.1 | ext-dep | FAILS |  | #1418 (attrs) |
| 58 | mdurl | 0.1.2 | pure | IMPORTS | 5 / 5 |  |
| 59 | pillow | 12.3.0 | ext | IMPORTS | 31 / 91 |  |
| 60 | opentelemetry-api | 1.45.1 | pure | IMPORTS | 28 / 29 |  |
| 61 | frozenlist | 1.8.0 | ext | IMPORTS | — |  |
| 62 | tqdm | 4.70.1 | pure | IMPORTS | 21 / 24 |  |
| 63 | pip | 26.2.1 | pure | IMPORTS | 166 / 383 |  |
| 64 | googleapis-common-protos | 1.75.5 | ext-dep | FAILS |  | #1428 |
| 65 | pyasn1 | 0.6.4 | pure | IMPORTS | 19 / 31 |  |
| 66 | aiosignal | 1.4.0 | ext-dep | IMPORTS | — |  |
| 67 | aiohappyeyeballs | 2.7.1 | pure | IMPORTS | 4 / 4 |  |
| 68 | websockets | 17.2 | ext | IMPORTS | 43 / 44 |  |
| 69 | annotated-doc | 0.0.5 | pure | IMPORTS | 1 / 1 |  |
| 70 | wrapt | 2.5.0 | ext | FAILS |  | #1428 |
| 71 | pytz | 2026.5 | pure | CRASH |  | #1424 (IR arm only) |
| 72 | sniffio | 1.3.1 | pure | IMPORTS | 2 / 2 |  |
| 73 | tzdata | 2026.5 | pure | IMPORTS | 21 / 21 |  |
| 74 | fastapi | 0.143.0 | ext-dep | FAILS |  | #1414 (pydantic-core extension) |
| 75 | google-auth | 2.61.0 | ext-dep | IMPORTS | 47 / 75 |  |
| 76 | zipp | 4.1.1 | pure | IMPORTS | 6 / 6 |  |
| 77 | greenlet | 3.5.6 | ext | FAILS |  | C extension |
| 78 | importlib-metadata | 9.0.1 | pure | IMPORTS | 10 / 11 |  |
| 79 | pydantic-settings | 2.15.0 | ext-dep | FAILS |  | #1414 (pydantic-core extension) |
| 80 | wheel | 0.48.0 | pure | IMPORTS | 9 / 13 |  |
| 81 | tenacity | 9.2.1 | pure | IMPORTS | 11 / 11 |  |
| 82 | trove-classifiers | 2026.9.21.13 | pure | IMPORTS | — |  |
| 83 | python-multipart | 0.0.32 | pure | IMPORTS | 5 / 7 |  |
| 84 | pyasn1-modules | 0.4.2 | pure | IMPORTS | 1 / 131 |  |
| 85 | grpcio-status | 1.84.0 | ext-dep | IMPORTS | 0 / 3 |  |
| 86 | pyarrow | 26.0.0 | ext | FAILS |  | C extension |
| 87 | sqlalchemy | 2.1.4 | ext | FAILS |  | #1428 |
| 88 | hatchling | 1.32.4 | pure | IMPORTS | 63 / 65 |  |
| 89 | grpcio | 1.84.0 | ext | FAILS |  | C extension |
| 90 | pyparsing | 3.3.3 | pure | FAILS |  | #1419 |
| 91 | lxml | 6.1.3 | ext | IMPORTS | 6 / 22 |  |
| 92 | jiter | 0.17.0 | ext | IMPORTS | — |  |
| 93 | regex | 2026.9.29 | ext | FAILS |  | C extension |
| 94 | watchfiles | 1.3.0 | ext | FAILS |  | C extension |
| 95 | s3fs | 2026.9.0 | ext-dep | FAILS |  | #1413 |
| 96 | ruff | 0.17.0 | pure | IMPORTS | 1 / 1 |  |
| 97 | scipy | 1.18.1 | ext | FAILS |  | C extension (numpy) |
| 98 | soupsieve | 3.0.1 | pure | FAILS |  | #1420 |
| 99 | beautifulsoup4 | 4.15.0 | pure | FAILS |  | #1420 |
| 100 | openai | 3.28.0 | ext-dep | FAILS |  | #1414 (pydantic-core extension) |

### The gap list now, ranked (2026-10-11)

**By projects blocked at the top level** (pure and ext-dep rows; C extensions
excluded):

| Gap | Projects |
| --- | --- |
| #1414 pydantic-core's extension needs PEP 489 multi-phase init | pydantic, fastapi, pydantic-settings, openai (and pydantic-core itself) |
| #1418 `object.__setattr__.__get__(obj)` re-dispatches to the override (attrs) | attrs, jsonschema, referencing, jsonschema-specifications (and aiohttp) |
| #1413 no `ctypes` | fsspec, filelock, s3fs |
| #1523 a submodule is not found through its parent's `__path__` (setuptools' `distutils` alias); after it, `_osx_support`, `email.message_from_file`, `tarfile.data_filter` and `importlib.util.module_from_spec` | setuptools |
| #1452 `os.path` lacks `expandvars` and seven more `posixpath` names | pytest |
| #1411 metaclass `__init__` attribute under `six.add_metaclass` | boto3, s3transfer |
| #1420 `sys.version_info` is a plain tuple | beautifulsoup4, soupsieve |
| #1428 three object-model gaps | googleapis-common-protos (and wrapt, sqlalchemy) |
| #1412 `\N{}` aliases | iniconfig (and pytest, behind #1452) |
| #1419 `x: T = a, b` is a SyntaxError | pyparsing |
| #1424 class inside `__new__`, IR arm | pytz |
| #1429 no `multiprocessing.context` | uvicorn |

**By submodules blocked** (projects whose top level imports):

| Gap | Submodules | Where |
| --- | ---: | --- |
| #1429 `logging.setLoggerClass` | 184 | pip |
| #1422 keyword call to a private method — **uncatchable** | 142 | pyasn1-modules 130, pyasn1 12 |
| #1411, then #1416 (`from .tz import *` over a declared `global`) | 79 | botocore 49, aiobotocore 23, python-dateutil 7 |
| #1418 attrs | 27 | pip 18, rich 6, aiobotocore 3 (optional attrs imports) |
| #1429 `http.client` status constants | 18 | google-auth |
| #1426 calling a class-body helper from the class body | 16 | pygments |
| `google.protobuf.descriptor_pb2` has no `FileDescriptorProto` | 15 | protobuf; not yet root-caused |
| #1423 a ~2,000-element literal — **uncatchable** | 13 | pygments 11, idna 1, pip 1 |
| #1429 the rest (`types.CapsuleType`, `mmap`, `email.policy.EmailPolicy`, `importlib.metadata.Distribution`, `os.getuid`, `xmlrpc.client`, `py_compile`, `_imp`) | 30 | pillow, pip, wheel, hatchling, … |
| #1413 `ctypes` | 7 | pip, cffi, wheel |
| #1419 `x: T = a, b` | 3 | pillow |
| #1428 `__weakref__` slot check | 3 | protobuf, grpcio-status |
| #1427 `rf'\{{'` is a SyntaxError | 2 | pygments |

The remaining failures fall into two groups. Some are C extensions:
cryptography's Rust bindings (68, including google-auth's 8), plus `dlopen`
failures in lxml, pillow and grpc. The other 44 are pillow's Python modules
after its extension is missing, which is inferred and not root-caused.

**A correction to the sections below.** They attribute attrs, and through it
aiohttp, to G11: assigning a dunder onto an existing class. That was inference
from the raising location, and it was wrong. G11's own reproducer now
behaves like CPython, and attrs still fails. The real cause is #1418:
`attrs.Attribute.__init__` writes its fields through
`object.__setattr__.__get__(self)`, and Grail's bound form re-dispatches to
the class's frozen `__setattr__`. One shape of G11 is still open: assigning a
`__setattr__` onto a class that never defined one has no effect. It blocks
nothing in this census.

**The uncatchable ones matter more than their counts.** #1422, #1423 and #1424
each end the session with a Smalltalk error that no `except` can see. Under a
real program that is a dead process, not a failed import.

**Most of this queue is cheap.** #1429's `logging.setLoggerClass` is the single
largest submodule blocker, and #1420 is a one-object change that unblocks two
top-100 projects outright.

## Re-measured 2026-10-11 (top 50)

Same 50 names (`scripts/pypi_census_packages.txt`, unchanged), same harness,
same method as below. GemStone 4.0 (build 2026-09-23), Grail `main` at
`5ee7aa1d`, CPython 3.14.8, Darwin arm64. `./install.sh` then
`./scripts/run_tests.sh` (7793/7793) then the census, so this is the
post-deploy image state the method section describes. pip resolved each name
afresh, so **versions moved** (boto3 1.43.56 → 1.43.106, pydantic 2.13.5 →
2.14.0, iniconfig 2.3.0 → 2.3.1, …). Two of the changes below come from that,
not from Grail, and say so.

Controls: `nosuchmodule_xyz` reports `ModuleNotFoundError`. `numpy` no longer
reports `CRASH`: it is now `FAILS ImportError`, because G4 (a failed `dlopen`
killing the session) is fixed. That control's expected answer moved for a good
reason.

| Denominator | 2026-08-30 | **2026-10-11** |
| --- | --- | --- |
| **pure-Python projects** | 17 / 32 | **20 / 32** |
| depending on a C-extension project | 2 / 6 | 2 / 6 |
| shipping a C extension | 3 / 12 | 6 / 12 |
| everything measured | 22 / 50 | **28 / 50** |

SHADOWED is unchanged (requests, click, jinja2, markupsafe).

### Every row that moved

| # | Project | Aug | **Oct** | Now stops at | Why it moved |
| --- | --- | --- | --- | --- | --- |
| 1 | boto3 | FAILS | FAILS | `type object 'tzutc' has no attribute '_TzSingleton__instance'` (dateutil.tz) | G7 fixed; next wall is **#1411** |
| 3 | typing-extensions | FAILS | **IMPORTS** | | G2, G3a fixed |
| 12 | cffi | FAILS | **IMPORTS** | | G6 fixed |
| 15 | pyyaml | CRASH | **IMPORTS** | | G1 fixed |
| 19 | numpy | CRASH | FAILS | catchable `ImportError` | G4 fixed (out of scope either way) |
| 21 | pydantic | IMPORTS | FAILS | `cannot import name 'ArgsKwargs'` | **package moved**: pydantic-core 2.50 needs multi-phase init, **#1414**; `pydantic==2.13.5` still imports |
| 22 | pytest | FAILS | FAILS | `cannot import name 'PathFinder' from 'importlib.machinery'` | G8 fixed; G5 is now first, and iniconfig (below) is behind it |
| 24 | iniconfig | IMPORTS | FAILS | bare `SyntaxError` | **package moved**: 2.3.1 uses `"\N{BYTE ORDER MARK}"`, a Unicode name alias Grail lacks, **#1412** |
| 25 | anyio | FAILS | **IMPORTS** | | G2, G9 fixed |
| 26 | pydantic-core | IMPORTS | FAILS | as pydantic | **package moved**, #1414 |
| 29 | s3transfer | FAILS | FAILS | as boto3 | G7 fixed; #1411 |
| 30 | h11 | FAILS | **CRASH** | G12 `__class__` assignment, then a fatal `InternalError 2261` | G2 fixed, so it reaches G12; see G12 below |
| 31 | fsspec | FAILS | FAILS | `No module named 'ctypes'` | G3b fixed; it now stops at **#1413** before reaching G13, which is unverified |
| 32 | annotated-types | FAILS | **IMPORTS** | | G14 fixed |
| 36 | httpcore | FAILS | **CRASH** | as h11 | as h11 |
| 38 | pandas | CRASH | FAILS | numpy's `ImportError` | G4 fixed |
| 40 | pathspec | FAILS | **IMPORTS** | | G2, G3a fixed |
| 43 | filelock | FAILS | FAILS | `No module named 'ctypes'` | G3a fixed; #1413 |
| 44 | pyjwt | FAILS | FAILS | `cannot import name 'exceptions' from 'cryptography.hazmat.bindings._rust'` | G3a fixed; next wall is cryptography's Rust extension |
| 45 | s3fs | FAILS | FAILS | `No module named 'ctypes'` | #1413 |
| 46 | litellm | FAILS | FAILS | as pydantic | #1414 |
| 49 | aiohttp | CRASH | FAILS | attrs' `FrozenInstanceError` | G4 fixed; now blocked by G11 through attrs |
| 50 | yarl | CRASH | **IMPORTS** | | G4 fixed (pure-Python fallback) |

Unchanged rows: setuptools (G5), attrs (G11), cryptography, botocore and the
other packages that already imported.

Each "fixed" claim above was checked directly on this build, not inferred from
the package getting further: `EnvironmentError is OSError`, `errno.ESPIPE`,
`typing.AnyStr`/`typing._Final`, `__init_subclass__` keywords (both the
`type(...)` and class-statement forms), `signal.Signals`, and
`_thread.allocate_lock()` returning a fresh lock each call all hold. G5 does
not: `importlib.abc` is still absent, and `importlib.machinery` has no
`PathFinder`.

### The gap list now, ranked by packages blocked

| Gap | Blocks (first wall) | Notes |
| --- | --- | --- |
| **#1413** no `ctypes` | filelock, fsspec, s3fs | **3** |
| **#1414** multi-phase module init (`PyModule_FromDefAndSpec2`/`PyModule_ExecDef`) | pydantic, pydantic-core, litellm | **3**; likely every recent PyO3 extension |
| **#1411** metaclass `__init__` attribute under `six.add_metaclass` in an imported module | boto3, s3transfer | **2**, PyPI's #1 among them |
| G5 `importlib.abc` (absent) / `importlib.machinery.PathFinder` (module exists, class does not) | setuptools, pytest | 2; pytest also needs #1412 next |
| G12 `__class__` assignment, plus a fatal 2261 | h11, httpcore | 2; see below |
| G11 dunder reassignment on a class | attrs, aiohttp | 2 |
| **#1412** `\N{}` name aliases (and the detail-less SyntaxError) | iniconfig | 1, and behind G5 for pytest |
| cryptography's Rust extension | pyjwt | 1, out of scope as a C extension |

**G12 now ends in a CRASH, not a FAILS.** h11's `Sentinel` metaclass assigns
`v.__class__ = v`. Grail refuses that with the catchable `TypeError: __class__
assignment: 'CLIENT' object layout differs from 'CLIENT class'`, and a minimal
copy of the pattern, even four imports deep, is caught by `except
BaseException` exactly as it should be. Inside h11's real import the same
TypeError instead takes the session down with `InternalError 2261 ... process
switch not allowed in protected mode`, which no `except` survives. That second
failure is not yet isolated. Fixing G12 would make it moot for these two
packages, but the 2261 deserves its own repro.

## Headline (first measurement, 2026-08-30)

Measured 2026-08-30, GemStone 3.7.5 (build 2026-03-11), Grail at `main`
commit `edb26dd9`, Darwin arm64.

| Denominator | Imports | Of |
| --- | --- | --- |
| **pure-Python projects** (the number that means something) | **17** | **32** |
| pure-Python projects depending on a C-extension project | 2 | 6 |
| projects that themselves ship a C extension | 3 | 12 |
| everything measured | 22 | 50 |

Four further rows are neither: `requests`, `click`, `jinja2` and `markupsafe`
**import, but not the pip copy** — Grail ships its own, and its bundled tree
beats `sys.path` by design. They are reported as `SHADOWED` rather than
counted, because counting them would be a straight falsehood about the pip
package.

So: **17 of 32**, and the earlier "roughly 13 of 33" was in the same
neighbourhood but is not comparable — different packages, different list.

## Method

Reproducible from a clean checkout:

```bash
source .setenv                              # python3 is 3.14.6 here
python3 -m venv /tmp/census-venv
/tmp/census-venv/bin/pip install -r scripts/pypi_census_packages.txt
./install.sh
./scripts/run_tests.sh                      # see "image state" below
./scripts/pypi_package_census.py --venv /tmp/census-venv --submodules
```

**Image state matters, and `run_tests.sh` changes it.** `run_tests.sh` runs
`scripts/deployFrameworks.gs`, which builds and **commits** framework modules —
`jinja2` and its `markupsafe` dependency among them — into the extent. Before
that step, `import markupsafe` re-executes Grail's bundled
`try: from ._speedups import ...`, finds the venv's `.so`, and the session
dies (see G4). After it, the import is a cache hit from the committed image and
reports `SHADOWED`. The table below is the **post-deploy** state, which is why
the recipe names the step. Neither reading touches the 17/32 headline —
`jinja2` and `markupsafe` are `ext-dep`/`ext` — but a census that did not say
which state it measured would be irreproducible.

**Package selection.** Rows 1–100, in rank order, of
[hugovk's top-pypi-packages](https://hugovk.dev/top-pypi-packages/) dump
(`top-pypi-packages.min.json`, `last_update 2026-10-01`, downloaded
2026-10-11). The first two measurements used rows 1–50 of the 2026-08-01
snapshot. Downloaded, not recalled: a list from memory is not a basis, and
the file is the thing another person can re-fetch. No hand-picking — "the 100
most-downloaded projects" is a rule; a curated list is a preference. That rule
is why `litellm`, measured twice, is no longer in the list: it fell below rank
100. The names are frozen in `scripts/pypi_census_packages.txt`, and a refresh
is a deliberate edit to that file.

**How `sys.path` reaches the venv.** Grail populates `sys.path` from
`$VIRTUAL_ENV`'s site-packages (see `docs/Sys_Path_Bootstrap.md`), so the
harness sets `VIRTUAL_ENV` and nothing else. It clears `$PYTHONPATH` so the
measurement is of the venv and Grail's own tree, and of nothing the launching
shell happened to export.

**One fresh process per package.** `./grail scripts/grail_import_probe.py
<name>`, one process each. A shared session would let one package's
half-finished import poison the next, and a package that kills the session
would take the remainder of the run with it — eight of these do kill it.

**Import names are derived, not guessed.** `pyyaml` is imported as `yaml`,
`pyjwt` as `jwt`, `python-dateutil` as `dateutil`. The harness reads the
top-level names out of each wheel's own `RECORD`. Four projects need a
hand-written entry, all for the same reason: their top level is a
**namespace** package (`google`, `opentelemetry`), and `import google`
succeeds while measuring nothing. They are `protobuf` → `google.protobuf`,
`google-auth` → `google.auth`, `opentelemetry-api` → `opentelemetry.trace`,
and `googleapis-common-protos` → `google.rpc.status_pb2`. That last wheel has
no `__init__.py` anywhere, so it is named by the module `grpcio-status`
imports.

**The submodule level (`--submodules`).** `import X` returning says little
about `X`. In the first census `python-dateutil` imported, while
`dateutil.tz`, the part anyone actually uses, did not. So for every project
whose top level IMPORTS, the harness also imports each module its wheel
installed:
* **The list comes from the wheel's `RECORD`**, not a walk of the import
  name's directory. pytest's code is in `_pytest`, setuptools also ships
  `pkg_resources`, and protobuf's import name is only one directory of a
  namespace. Directories and modules named `tests`, `test`, `conftest` and
  `__main__` are excluded.
* **CPython decides the denominator.** The same list is imported first by the
  venv's own interpreter, and only modules that import there count. A
  submodule that needs an optional dependency pip never installed
  (`dateutil.tz.win` wants `winreg`) is no more importable under CPython, and
  scoring it against Grail would be a phantom failure.
* **Both interpreters import the list the same way.** That is one process
  each, in the same sorted order, printing and flushing one line per module.
  When a Grail session dies or goes silent for `--timeout` seconds, the module
  it was importing is marked `CRASH` or `TIMEOUT` and the rest of the list
  resumes in a fresh process, so one bad submodule costs one row rather than
  the package.
* **A message count is not a gap count.** Later modules in the same process
  see whatever the first failure left behind, so one gap can show up under
  several messages. The verdict is what is scored. To root-cause a group,
  start from the earliest failure in its package.

**C extensions are measured, not pre-filtered.** Grail cannot load a CPython
extension, so a project that ships one is out of scope and its failure is not a
Grail defect. It is still run, and reported in its own row, for two reasons
found in this very census: `charset-normalizer` and `protobuf` ship pure-Python
fallbacks and import fine, and `pyyaml` never reaches its `.so` at all — it
dies earlier, on a Grail codegen bug that pre-filtering would have hidden.
Classification is mechanical: does the project's own wheel contain a
`.so`/`.dylib`/`.pyd` (`ext`), does anything in its installed dependency
closure (`ext-dep`), or neither (`pure`)?

**Proving the harness can see a failure.** Before the run: `nosuchmodule_xyz`
reported `FAILS ModuleNotFoundError`, and `numpy` reported `CRASH`. A census
that reports everything green because it swallowed the errors is the classic
outcome here, and the two controls are what rule it out. The rows below are
printed in full for the same reason — a total nobody can check is a number
describing nothing.

**`CRASH` is data, not a hole.** An uncatchable Smalltalk error
(`CompileError`, a fatal `dlopen`) unwinds past Python entirely, so no
`except BaseException` sees it and the process dies with no result line. The
harness reads a missing line as `CRASH` and says so.

## Results (first measurement, 2026-08-30)

`scope`: `pure` / `ext-dep` / `ext` as defined above. Full per-package output
lands in `out/pypi/<project>.out` (gitignored).

| # | Project | Version | Scope | Verdict | Error | Root-cause gap |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | boto3 | 1.43.56 | pure | FAILS | `AttributeError: 'super' object has no attribute '__call__'` | G7 six.moves |
| 2 | packaging | 26.3 | pure | **IMPORTS** | | |
| 3 | typing-extensions | 4.16.0 | pure | FAILS | `AttributeError: module '?' has no attribute '_Final'` | G2 typing, then G3 |
| 4 | certifi | 2026.7.22 | pure | **IMPORTS** | | |
| 5 | urllib3 | 2.7.0 | pure | **IMPORTS** | | |
| 6 | idna | 3.19 | pure | **IMPORTS** | | |
| 7 | requests | 2.34.2 | ext-dep | SHADOWED | Grail's own `src/python/stdlib/requests` answered | G10 |
| 8 | charset-normalizer | 3.5.1 | ext | **IMPORTS** | (pure-Python fallback) | |
| 9 | setuptools | 84.0.0 | pure | FAILS | `ModuleNotFoundError: No module named 'importlib.abc'` | G5 |
| 10 | botocore | 1.43.56 | pure | **IMPORTS** | | |
| 11 | cryptography | 50.0.1 | ext | **IMPORTS** | top level is metadata only | |
| 12 | cffi | 2.1.1 | ext | FAILS | `TypeError: 'PyThreadLock' object is not callable` | G6 |
| 13 | pluggy | 1.6.0 | pure | **IMPORTS** | | |
| 14 | pygments | 2.21.0 | pure | **IMPORTS** | | |
| 15 | pyyaml | 6.0.3 | ext | CRASH | `CompileError (error 1001), expected a right bracket (])` | G1 |
| 16 | python-dateutil | 2.9.0.post0 | pure | **IMPORTS** | (but `dateutil.tz` does not — see G7) | |
| 17 | six | 1.17.0 | pure | **IMPORTS** | | |
| 18 | aiobotocore | 3.9.0 | ext-dep | **IMPORTS** | | |
| 19 | numpy | 2.5.2 | ext | CRASH | fatal `dlopen` of `_multiarray_umath...so` | out of scope, via G4 |
| 20 | pycparser | 3.0 | pure | **IMPORTS** | | |
| 21 | pydantic | 2.13.5 | ext-dep | **IMPORTS** | re-measured 2026-10-02; `BaseModel` works on the abi3 `pydantic_core` build ([Support_Pydantic.md](Support_Pydantic.md)) | was G1 |
| 22 | pytest | 9.1.1 | pure | FAILS | `NameError: name 'EnvironmentError' is not defined` | G8, then G5 |
| 23 | click | 8.5.0 | pure | SHADOWED | Grail's own `src/python/stdlib/click` answered | G10 |
| 24 | iniconfig | 2.3.0 | pure | **IMPORTS** | | |
| 25 | anyio | 4.14.2 | pure | FAILS | `ImportError: cannot import name 'AnyStr' from 'typing'` | G2, then G9 |
| 26 | pydantic-core | 2.46.5 | ext | **IMPORTS** | re-measured 2026-10-02; the stock wheel imports but its first validation kills the gem (inline `str`/`float` layout, W5/W6) — validating needs the abi3 build | was G2 |
| 27 | grpcio-status | 1.83.1 | ext-dep | **IMPORTS** | | |
| 28 | attrs | 26.1.0 | pure | FAILS | `FrozenInstanceError: can't set attribute` | G11 |
| 29 | s3transfer | 0.19.2 | pure | FAILS | `AttributeError: 'super' object has no attribute '__call__'` | G7 six.moves |
| 30 | h11 | 0.16.0 | pure | FAILS | `ImportError: cannot import name 'AnyStr' from 'typing'` | G2, then G12 |
| 31 | fsspec | 2026.7.0 | pure | FAILS | `ImportError: cannot import name 'ESPIPE' from 'errno'` | G3, then G13 |
| 32 | annotated-types | 0.8.0 | pure | FAILS | `TypeError: GroupedMetadata.__init_subclass__() missing 1 required positional argument: 'cls'` | G14 |
| 33 | protobuf | 7.36.0 | ext | **IMPORTS** | (pure-Python fallback) | |
| 34 | markupsafe | 3.0.3 | ext | SHADOWED | Grail's own `src/python/stdlib/markupsafe` answered | G10 (pre-deploy: CRASH, **G4**) |
| 35 | httpx | 0.28.1 | pure | **IMPORTS** | | |
| 36 | httpcore | 1.0.9 | pure | FAILS | `ImportError: cannot import name 'AnyStr' from 'typing'` | G2, then G12 |
| 37 | typing-inspection | 0.4.4 | pure | **IMPORTS** | | |
| 38 | pandas | 3.0.5 | ext | CRASH | fatal `dlopen` (numpy's) | out of scope, via G4 |
| 39 | platformdirs | 4.11.5 | pure | **IMPORTS** | | |
| 40 | pathspec | 1.1.1 | pure | FAILS | `AttributeError: module '?' has no attribute '_Final'` | G2, then G3 |
| 41 | python-dotenv | 1.2.3 | pure | **IMPORTS** | | |
| 42 | jinja2 | 3.1.6 | ext-dep | SHADOWED | Grail's own `src/python/stdlib/jinja2` answered | G10 (pre-deploy: CRASH, **G4**) |
| 43 | filelock | 3.32.4 | pure | FAILS | `TypeError: object.__init_subclass__() takes no keyword arguments` | G3 |
| 44 | pyjwt | 2.13.0 | pure | FAILS | `TypeError: object.__init_subclass__() takes no keyword arguments` | G3 |
| 45 | s3fs | 2026.7.0 | ext-dep | FAILS | `ImportError: cannot import name 'ESPIPE' from 'errno'` | G3 errno, then G13 |
| 46 | litellm | 1.98.0 | ext | FAILS | `AttributeError: module '?' has no attribute '_Final'` | G2, then G3 |
| 47 | jmespath | 1.1.0 | pure | **IMPORTS** | | |
| 48 | tqdm | 4.70.0 | pure | **IMPORTS** | | |
| 49 | aiohttp | 3.14.3 | ext | CRASH | fatal `dlopen` of multidict's `.so` | out of scope, via G4 |
| 50 | yarl | 1.24.5 | ext | CRASH | fatal `dlopen` of multidict's `.so` | out of scope, via G4 |

**Rows 21 and 26 were re-measured on 2026-10-02**, after the pydantic work in
[Support_Pydantic.md](Support_Pydantic.md) (Phases 0–6); every other row, and
every total below, is the original measurement. The G1 and G2 walls those two
rows stopped at are gone for them, and pydantic's own test suite now runs —
see that document for the slice and its numbers.

(The "then Gx" entries come from the stubbed probe pass described below, not
from this run.)

## Probing past the first blocker

A package that dies on its first import line names one gap and hides the rest.
So a second, **stubbed** pass ran the failing packages again with the cheapest
possible shim in place for each named gap (`errno` constants filled from
CPython 3.14, `typing.AnyStr`/`typing._Final` fabricated,
`builtins.EnvironmentError = OSError`) to see what was behind it. **Nothing
from that pass is committed, and no number in the Headline or Results tables
above comes from it** — those are from a clean run with no stubs.

What it bought:

| Package | Behind the first blocker |
| --- | --- |
| pytest | `EnvironmentError` + `errno` cleared → `No module named 'importlib.machinery'` (same gap as setuptools' `importlib.abc`) |
| typing-extensions, pathspec, litellm | `typing` names cleared → `object.__init_subclass__() takes no keyword arguments` — the SAME gap that blocks filelock and pyjwt |
| anyio | `typing` cleared → `ImportError: cannot import name 'Signals' from 'signal'` |
| h11, httpcore | `typing` cleared → `TypeError: __class__ assignment: 'CLIENT' object layout differs from 'CLIENT class'` |
| fsspec, s3fs | `errno` cleared → `AttributeError: 'OrderedCollection' object has no attribute 'get'` |
| boto3, s3transfer, attrs, annotated-types, cffi | unchanged — none of these is a stdlib-surface gap |

The load-bearing result is the second row: **G3 blocks five packages, not two.**
The clean run could only see two of them, because `typing` failed first. That
is the reconnaissance argument in one line.

## The ranked gap list (first measurement, 2026-08-30)

Ranked by packages unblocked, counting only what the evidence supports.
"Blocks" means the package's import stops there; "behind" means a stubbed probe
reached it.

### G3 — `object.__init_subclass__()` rejects keyword arguments, and `errno` has 25 of 109 names

Two gaps that happen to share a rank; split them when picking work.

**G3a `__init_subclass__` keywords — 5 packages.** Blocks `filelock`, `pyjwt`
outright; behind G2 for `typing-extensions`, `pathspec`, `litellm`.
`typing-extensions` alone is a dependency of much of the rest of the ecosystem,
so this is the widest single object-model gap here. Note the naive repro
**passes** — `class Sub(Base, flavour='x')` with a `__init_subclass__(cls, **kw)`
works, as do `metaclass=`, `Protocol` and `Generic[T]` subclassing. The failing
shape is more specific and is in `filelock/_api.py`; find it there rather than
from the message.

**G3b `errno` — 2 packages, and trivially fixable.** Blocks `fsspec` and
`s3fs` on `ESPIPE`; `pytest` hits `EXDEV` one step later. Grail's `errno`
exposes **25 of CPython 3.14's 109** public names. Missing includes `ESPIPE`,
`EXDEV`, `ENOTSUP`, `EOPNOTSUPP`, `ENOSPC`, `ERANGE`, `EDOM`, `ELOOP`,
`errorcode`. This is a table, not a design problem.

### G2 — `typing` has 84 of 200 names

**4 packages blocked** (`typing-extensions`, `pathspec`, `pydantic-core`,
`litellm`) **and 3 more** (`anyio`, `h11`, `httpcore`) on `AnyStr`. Missing
public names include `AnyStr`, `Text`, `ChainMap`, `Counter`, `Deque`,
`DefaultDict`, `OrderedDict`, `TypeGuard`, `TypeIs`, `TypeAliasType`,
`ReadOnly`, `NoDefault`, `ParamSpecArgs`/`Kwargs`. Missing internals that
`typing_extensions` reaches for directly include `_Final`, `_SpecialForm`,
`_GenericAlias`, `_type_check`, `_eval_type`, `_ProtocolMeta`, `_TypedDictMeta`.

Note the error text: `AttributeError: module '?' has no attribute '_Final'`.
The module's name is rendered as `?`, which cost real time here — worth fixing
alongside.

### G4 — a failed `dlopen` kills the session instead of raising `ImportError`

**4 packages** land here in the measured run (`numpy`, `pandas`, `aiohttp`,
`yarl`), plus **2 more in the pre-deploy image state** (`markupsafe`, `jinja2`)
— and those two are where it is a genuine Grail defect rather than
C-extension scope, because both ship pure-Python fallbacks behind
`try: from ._speedups import ... except ImportError:`. Measured directly, and
independently of any of them:

```python
print("START")
try:
    import numpy._core._multiarray_umath
except ImportError as e:
    print("CAUGHT", e)
print("END")
```

prints `START`, then the process dies. No `CAUGHT`, no `END` — `except
BaseException` cannot see it either.

The sharpest form of it: `import markupsafe` and `import jinja2` **succeed**
with no venv on `sys.path`, and **kill the session** once a venv containing
`markupsafe`'s `.so` is present — that is exactly the pre-deploy reading above.
Installing a package into a venv breaks something that worked before. The
committed framework build hides it rather than fixing it: any bundled module
that reaches a venv `.so` through an `except ImportError` guard has the same
exposure the first time it is built. Fixing G4 costs nothing for numpy and pandas —
they really do need the extension — but it converts a process kill into the
clean `ModuleNotFoundError` that `docs/Sys_Path_Bootstrap.md` says is the point
of not adopting the host's site-packages.

### G1 — `from X import *` inside a nested block emits invalid Smalltalk

**2 packages**, both large: `pyyaml` and `pydantic`. Minimal repro:

```python
try:
    from json import *
except ImportError:
    pass
```

→ `a CompileError occurred (error 1001), expected a right bracket (])`,
uncatchable, session dead. At module top level the same statement is fine — it
compiles to `self @env1:___mergePublicAttrsFrom: …`. Inside a `try`, codegen
falls through to the named-import path and emits a *variable named `*`*
(dumped with `GRAIL_CODEGEN_TRACE_DIR`):

```smalltalk
* := ((((Python @env0:at: #builtins) instance) ___import__: { 'yaml.cyaml'. nil. nil. { '*' }. 0 } kw: nil) @env1:___pyAttrLoad___: #'*').
```

`pydantic/__init__.py` produces five of those lines,
`yaml/__init__.py` one. The guarded `from .cyaml import *` / `from .errors
import *` idiom is common, so expect more than these two in a wider census.

### G5 — `importlib.abc` and `importlib.machinery` do not exist

**Fixed by #1467 (2026-10-12).** See the top section for where the two
packages stop now.

**2 packages**: `setuptools` (`importlib.abc`) and, once G8 and G3b are
stubbed, `pytest` (`importlib.machinery`).

### G7 — `six.moves.<windows-only>` raises the wrong exception type

**2 packages**: `boto3` and `s3transfer`, both through `dateutil.tz`.
`dateutil/tz/__init__.py` imports `.win` inside `try/except ImportError`;
`win.py` does `from six.moves import winreg`. CPython raises `ImportError`
there and the guard swallows it. Grail raises `AttributeError: 'super' object
has no attribute '__call__'`, which the guard does not catch.

Worth stressing: `import dateutil` is one of the 17 successes, and
`import dateutil.tz` fails. See the caveat section.

### G6 — `_thread.allocate_lock` is a lock INSTANCE, not a factory

**1 package** (`cffi`), and a two-line fix. `_thread.allocate_lock` is a
`PyThreadLock` object. A direct `_thread.allocate_lock()` happens to work, but
the alias form `cffi/lock.py` uses does not:

```python
f = _thread.allocate_lock
f()      # TypeError: 'PyThreadLock' object is not callable
```

(`threading.Lock` is fine — it is a bound method.)

### G8 — `EnvironmentError` is not a builtin

**1 package** (`pytest`). A deprecated alias of `OSError`, still written.

### G11 — assigning a dunder onto an existing class has no effect

**1 package** (`attrs`). Reproduced directly:

```python
class A:
    def __setattr__(self, k, v): raise Exception("frozen")
A.__setattr__ = object.__setattr__
A().y = 3        # still raises Exception("frozen")
```

`attr/_make.py` does exactly this (`cls.__setattr__ = _OBJ_SETATTR`) to unfreeze
an inherited attrs `__setattr__`, and the import dies with
`FrozenInstanceError`. The mechanism is reproduced; that it is the *same*
failure attrs hits is inference from the location, not proof.
(`object.__setattr__(obj, k, v)` **does** correctly bypass a custom
`__setattr__`, including via an alias and with `__slots__` — that half is fine.)

### G14 — `__init_subclass__` not made an implicit classmethod in some shapes

**1 package** (`annotated-types`):
`GroupedMetadata.__init_subclass__() missing 1 required positional argument: 'cls'`.
The plain shape works, so this is a conditional/`Protocol` class-body variant.

### G12 — `__class__` assignment rejects a same-layout class

**2 packages** behind G2 (`h11`, `httpcore`):
`__class__ assignment: 'CLIENT' object layout differs from 'CLIENT class'`.
Plain `o.__class__ = SubClass` works, so the failing shape is narrower — h11's
sentinel classes.

### G13 — a Smalltalk `OrderedCollection` reaches Python code

**2 packages** behind G3b (`fsspec`, `s3fs`):
`AttributeError: 'OrderedCollection' object has no attribute 'get'`. Something
in the stdlib hands back a raw Smalltalk collection where a `dict` is due.

### G9 — `signal` has 32 of 65 names

**1 package** behind G2 (`anyio`), on `signal.Signals`. Also missing:
`Handlers`, `Sigmasks`, `pthread_kill`, `pthread_sigmask`, `setitimer`,
`getitimer`, `siginterrupt`, `sigwait`, `set_wakeup_fd`, `SIGTRAP`, `SIGPROF`.

### G10 — Grail's bundled tree silently shadows the pip package

**4 packages** (`requests`, `click`, `jinja2`, `markupsafe`). This is
deliberate — `docs/Sys_Path_Bootstrap.md` explains
why Grail's own stdlib must win — and it is not obviously wrong. It is listed
because it is invisible: `import requests` succeeds, `requests.__version__`
reads `2.32.0+grail.shim`, and the user's pinned 2.34.2 is simply not what ran.
Whatever the resolution, a census has to report these separately or it is
lying about its own numbers.

### Summary table

| Gap | Packages blocked (clean run) | + behind another gap | Total |
| --- | --- | --- | --- |
| G3a `__init_subclass__` keywords | filelock, pyjwt | typing-extensions, pathspec, litellm | **5** |
| G4 fatal `dlopen` | numpy, pandas, aiohttp, yarl | markupsafe, jinja2 (pre-deploy) | **6** (2 in scope) |
| G2 `typing` surface | typing-extensions, pathspec, pydantic-core, litellm, anyio, h11, httpcore | | **7** |
| G1 nested `import *` | pyyaml, pydantic | | **2** |
| G3b `errno` surface | fsspec, s3fs | pytest | **3** |
| G5 `importlib.abc`/`.machinery` | setuptools | pytest | **2** |
| G7 six.moves wrong exception | boto3, s3transfer | | **2** |
| G12 `__class__` assignment | | h11, httpcore | **2** |
| G13 `OrderedCollection` leak | | fsspec, s3fs | **2** |
| G6 `_thread.allocate_lock` | cffi | | 1 |
| G8 `EnvironmentError` | pytest | | 1 |
| G11 dunder reassignment on a class | attrs | | 1 |
| G14 `__init_subclass__` classmethod | annotated-types | | 1 |
| G9 `signal` surface | | anyio | 1 |

The columns are not disjoint and must not be summed: `pytest` needs G8 **and**
G5, `anyio` needs G2 **and** G9. The table ranks candidate fixes; it does not
predict how many packages go green.

**If you want the cheapest wins first:** G3b (`errno` — a table), G8
(`EnvironmentError` — an alias), G6 (`allocate_lock` — a factory), G4 (turn a
fatal `dlopen` into `ImportError`). Those four are small and between them touch
six distinct packages (`fsspec`, `s3fs`, `pytest`, `cffi`, `markupsafe`,
`jinja2`) — though only `cffi` and `pytest` plausibly go green on that fix
alone; the rest have a next blocker already named above. **If you want the widest win:** G2/G3a, which is most of the
`typing` stack and therefore most of the modern ecosystem.

## What this does NOT measure

* **Importing is not using.** Every "IMPORTS" here means `import <pkg>`
  returned. It says nothing about whether the package does its job. The census
  contains its own counterexample: `python-dateutil` is one of the 17
  successes, and `import dateutil.tz` — the part anyone actually wants — fails.
  `docs/Sys_Path_Bootstrap.md` records two more: `idna` imports and
  `idna.encode()` fails on `unicodedata.bidirectional`.
* **Submodules are scored only for projects whose top level imports.** A
  project that fails at the top has no submodule number, because every one of
  its submodules imports the top first. The submodule level also stops at
  importing; it does not call anything.
* **One platform.** Darwin arm64 (GemStone 3.7.5 for the first census, 4.0
  since). Nothing here has been run on Linux x86_64, and this project has been
  bitten before by a stable platform-only delta that turned out to be a real
  defect (PR #710).
* **One dependency resolution.** The top 100's versions are whatever pip
  resolved on 2026-10-11, and every top-100 measurement since has used that
  venv (the first census's 33 were resolved on 2026-08-30). A package that
  imports today can break on its next release. Pinning the versions keeps
  re-runs comparable, but it also means they say nothing about current
  releases.
* **The `ext`/`ext-dep`/`pure` split is from wheel contents**, not from what
  the code needs at runtime. A `pure` project can still fail on a C-only
  dependency imported lazily, and an `ext` project can be fine if its extension
  is optional — `charset-normalizer` and `protobuf` both are.
* **The first census had no traceback frames.** On 2026-08-30, an exception
  raised during an import came with its message and no frames, and
  `tb_frame.f_code.co_filename` named the wrong file. Root causes then came
  from the message plus a hand-rolled `__import__` spy or a
  `GRAIL_CODEGEN_TRACE_DIR` dump. That was gone by 2026-10-11. Every
  `out/pypi/<project>.out` since holds the full traceback, with each frame's
  file, line and source, down to the failing line.
* **The image is not pristine.** The measured extent has had `install.sh` and
  `run_tests.sh` run against it, so every framework module `deployFrameworks.gs`
  builds is committed. Two rows are known to move with that state; others may.
* **Nothing here gates CI.** This is a survey, like
  `scripts/cpython_import_census.py`. It is not in `ci.yml` and no number here
  is a threshold.

## Re-running it

```bash
./scripts/pypi_package_census.py --venv <venv> --only pyyaml,click   # a subset
./scripts/pypi_package_census.py --venv <venv> --submodules          # + level 2
./scripts/pypi_package_census.py --report                            # last TSV
```

The package test runner, for the "tests" column:

```bash
./scripts/pypi_package_tests.py --venv <venv> --only six,idna        # a subset
./scripts/pypi_package_tests.py --venv <venv>                         # the census list
./scripts/pypi_package_tests.py --report                              # last TSV
```

Pass `--namespace <name>` when the venv has moved. pytest is deployed in
the runner's namespace once per venv path, and the default namespace still
holds the old path's copy. Keep the venv out of `/tmp`: a sweep there deletes
files not accessed for a few days.

It writes `out/pypi-tests/results.tsv` (one row per project) and a per-test
TSV and two logs per project. It holds each Grail session for at most
`--session-minutes` (15) and each project for `--budget-minutes` (45). A
session runs in one transaction and cannot vote, so a long one stalls garbage
collection for every session on the stone. Run the full list when the stone is
quiet.

`out/pypi/census.tsv` is the machine-readable form and `out/pypi/<project>.out`
holds each probe's full output. With `--submodules`,
`out/pypi/submodules.tsv` has one row per module (CPython's verdict, then
Grail's), and `out/pypi/submodules/<project>.{cpython,grail}.out` hold the two
runs' full output, including where each crashed process resumed. All of it is
gitignored; the committed artefact is this document.

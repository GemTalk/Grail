# CPython License

Several C source files in `c/shim/` are derived from CPython
(https://github.com/python/cpython). These files are redistributed
under the Python Software Foundation License Version 2.

## Derived Files

| File | CPython Source | Notes |
|------|---------------|-------|
| `_statisticsmodule.c` | `Modules/_statisticsmodule.c` | Accelerator for the `statistics` module |
| `_bisectmodule.c` | `Modules/_bisectmodule.c` | Bisection algorithms |
| `_crc32cmodule.c` | (original) | CRC32C implementation |
| `_heapqmodule.c` | `Modules/_heapqmodule.c` | Heap queue algorithm |
| `_sre/sre.c` | `Modules/_sre/sre.c` | Regular expression engine |
| `_sre/sre.h` | `Modules/_sre/sre.h` | SRE type definitions |
| `_sre/sre_lib.h` | `Modules/_sre/sre_lib.h` | SRE matching engine (unmodified) |
| `_sre/sre_constants.h` | `Modules/_sre/sre_constants.h` | SRE opcode constants (unmodified) |
| `_sre/sre_targets.h` | `Modules/_sre/sre_targets.h` | SRE computed goto targets (unmodified) |
| `shim_getargs.cc` | `Python/getargs.c`, `Python/suggestions.c` | The `PyArg_Parse` family and the "Did you mean" of a keyword, from 3.14.8 |

Unless noted, files were taken from CPython 3.14 (tag `v3.14.0a4`) and modified
to compile against Grail's `cpython.h` shim instead of `Python.h`.
Modifications include: replacing internal `pycore_*` API calls with
public API equivalents, replacing Argument Clinic generated wrappers
with hand-written argument parsing, and adapting string handling for
GemStone's UTF-8 representation.

## Vendored Regression-Test Suite

The tree under `src/python/stdlib/test/` is vendored from CPython 3.14.8
(`Lib/test/`), the release CI pins, so Grail can run CPython's own
regression-test modules and score its conformance (see
`docs/CPython_Suite_Scoreboard.md`). Copy new files from the `v3.14.8` tag:
rows below that say 3.14.4 are older copies, and #2760 lists the ones that
still differ from 3.14.8. It is redistributed under the same Python Software
Foundation License Version 2.

| Path | CPython Source | Notes |
|------|---------------|-------|
| `src/python/stdlib/test/test_*.py` | `Lib/test/test_*.py` | The curated set wired into `scripts/cpython_suite_manifest.txt` (phases 1–4), vendored verbatim |
| `src/python/stdlib/test/test_decimal.py` | `Lib/test/test_decimal.py` | **One deviation** from the verbatim row above: the `os.listdir(directory)` in `load_tests` is guarded by the `skip_expected` flag the file already computes, because Grail does not vendor the multi-megabyte `Lib/test/decimaltestdata/` corpus |
| `src/python/stdlib/test/test_pyclbr.py` | `Lib/test/test_pyclbr.py` | Verbatim from 3.14.8 but for one GRAIL edit in `test_others`: the ignore list for `pickle` adds `Pickler`, `Unpickler`, `dump`, `dumps`, `load` and `loads`. Grail has no `_pickle`, so pickle binds those names to its pure-Python `_Pickler`, `_Unpickler`, `_dump`, ..., which pyclbr reads under their own names; CPython built without `_pickle` misses the same six (#3029) |
| `src/python/stdlib/test/test_genexps.py` | `Lib/test/test_genexps.py` | Verbatim from 3.14.8 but for one `GRAIL ADAPTATION`: the doctest example that checks that the ten tuples a generator expression makes share one `id()` is marked `# doctest: +SKIP`. CPython frees each tuple by reference counting and the next takes its memory; GemStone's garbage collector does not reclaim it that soon, so each keeps its own id |
| `src/python/stdlib/test/test_tstring.py` | `Lib/test/test_tstring.py` | Verbatim from **3.14.8**, not 3.14.4. 3.14.4's `test_debug_specifier` expected the expression `'value'` for `t"{value = }"`; 3.14.8 corrected it to `'value '`, and added tests of the expression text and of many t-strings in one module |
| `src/python/stdlib/test/test_type_annotations.py` | `Lib/test/test_type_annotations.py` | Verbatim from **3.14.8**, not 3.14.4 (#2760). 3.14.8 adds `test_conditional_annotations_rebound` (gh-154902): a module that rebinds `__conditional_annotations__` gets a TypeError at its next annotation |
| `src/python/stdlib/test/test_mimetypes.py`, `test/mime.types`, `test/mime.types2` | `Lib/test/` | Verbatim from **3.14.8**, not 3.14.4, to match `mimetypes.py`: 3.14.8's module opens its map files with `errors='surrogateescape'` (gh-117807), and 3.14.4's `test_read_mime_types` asserts the call without it. 3.14.8's tests read `mime.types2` too |
| `src/python/stdlib/test/test_syntax.py`, `test_tokenize.py`, `test_fstring.py`, `test_source_encoding.py`, `test_type_params.py`, `test_tabnanny.py` | `Lib/test/` | Verbatim from **3.14.8**, not 3.14.4, the version CI's fixture gate pins (#2760). They came in as 3.14.4 copies, which lack the tests 3.14.8 added beside its own fixes |
| `src/python/stdlib/test/test_dataclasses/` | `Lib/test/test_dataclasses/` | Verbatim from **3.14.8**, not 3.14.4: Grail's `dataclasses.py` is 3.14.8's, whose frozen `__setattr__`/`__delattr__` reach their class through a `__class__` cell, and 3.14.8's tests are the ones written against it (six more than 3.14.4's, all passing) |
| `src/python/stdlib/test/list_tests.py`, `seq_tests.py`, `mapping_tests.py`, `string_tests.py` | `Lib/test/*.py` | Sibling test mixins, vendored verbatim |
| `src/python/stdlib/test/support/script_helper.py` | `Lib/test/support/script_helper.py` | **Rewritten**: every helper spawns a subprocess in CPython; Grail's raise `unittest.SkipTest` instead (`run_test_script` too). `make_zip_script` only writes a file, so it is CPython 3.14.4's verbatim |
| `src/python/stdlib/test/support/numbers.py` | `Lib/test/support/numbers.py` | Verbatim (pure data) |
| `src/python/stdlib/test/support/testcase.py` | `Lib/test/support/testcase.py` | Verbatim |
| `src/python/stdlib/test/support/__init__.py` | `Lib/test/support/__init__.py` | **Trimmed**: only the names the corpus imports; CPython's ~3200-line original pulls in subprocess/socket/faulthandler which Grail lacks. The names the census modules needed are appended verbatim from 3.14.4, and test_socket's and test_logging's from 3.14.8 (marked `GRAIL:`), with `_opcode` and `sys._jit` read through guards because Grail has neither. `run_in_subinterp_with_config` is a Grail stand-in that raises `SkipTest`, as `run_in_subinterp` does (no subinterpreters) |
| `src/python/stdlib/linecache.py` | `Lib/linecache.py` | Vendored verbatim (needed by `traceback` / `test_traceback`). `_colorize.py` alongside it is an ORIGINAL Grail stub, not derived from CPython, so it carries no PSF attribution. |
| `src/python/stdlib/importlib/_bootstrap_external.py` | `Lib/importlib/_bootstrap_external.py` | **Parts**, not the module: `_bless_my_loader` (the warning machinery's loader check), unedited apart from its import line; 3.14.8's `_get_cached`, which `ModuleSpec.cached` calls (#2856), with `SOURCE_SUFFIXES` and `cache_from_source` imported from Grail's `importlib.machinery` and `importlib.util`; 3.14.8's `.pyc` helpers (`_classify_pyc`, `_validate_timestamp_pyc`, `_validate_hash_pyc`, `_compile_bytecode`, `_code_to_timestamp_pyc`, `_code_to_hash_pyc`, ...) and `_write_atomic`; and its POSIX path helpers, `_calc_mode`, `SourceLoader` and `SourceFileLoader`'s `path_stats`, `_cache_bytecode` and `set_data` (as the class `_SourceFileLoaderMethods`, since Grail's `SourceFileLoader` is the import's own class, whose methods call these). `SourceLoader` has no `_LoaderBasics` base, and each function imports `_imp`, `_bootstrap`, `marshal` and `importlib.util`'s functions where it uses them, because the warnings machinery imports this module; and 3.14.8's `_path_isfile` and `_get_sourcefile` (test_import's `test_get_sourcefile`), the latter importing `source_from_cache` from `importlib.util` |
| `src/python/stdlib/test/support/import_helper.py` | `Lib/test/support/import_helper.py` | **Trimmed** to the helpers used by the starter set (no fresh-import isolation in Grail). `make_legacy_pyc` is appended from 3.14.8, importing `shutil` where it is used. `DirsOnSysPath` is 3.14.8's, verbatim: Grail's had been a stub that added nothing to `sys.path`. It imports `unlink` from `os_helper`, as upstream's does |
| `src/python/stdlib/test/support/threading_helper.py` | `Lib/test/support/threading_helper.py` | **Trimmed** (Grail threading is cooperative). `wait_threads_exit` is a Grail stand-in that waits for nothing: upstream waits on `_thread._count()`, which Grail's `_thread` does not keep. `catch_threading_exception` is verbatim from 3.14.8: Grail's threading reports a thread's uncaught exception through `threading.excepthook` |
| `src/python/stdlib/test/support/warnings_helper.py` | `Lib/test/support/warnings_helper.py` | **Trimmed** to class-based context managers over the `warnings` shim; `import_deprecated` appended verbatim from 3.14.4. `check_no_resource_warning` is a function, as CPython's is, so that a test class can bind it as a method (test_logging does) |
| `src/python/stdlib/test/support/os_helper.py` | `Lib/test/support/os_helper.py` | **Trimmed** to the names the curated set imports (`TESTFN`, `unlink`, `temp_dir`, `create_empty_file`), and Windows retry loops left out. The unicode/undecodable/unencodable TESTFN variants, `can_symlink`, `skip_unless_symlink` and `make_bad_fd` are appended verbatim from 3.14.4, and `fd_count` from 3.14.8 without its Windows branch; `can_dac_override`, `skip_if_dac_override` and `skip_unless_dac_override` are appended verbatim from 3.14.8; `TESTFN` itself stays Grail's fixed name; `temp_umask` is 3.14.8's as a plain-class context manager |
| `src/python/stdlib/test/support/socket_helper.py` | `Lib/test/support/socket_helper.py` | 3.14.4's, without `transient_internet`'s unwrapping of a `URLError`'s `__cause__`; one GRAIL ADAPTATION in `skip_unless_bind_unix_socket`, which makes its AF_UNIX socket inside the `try` because GemStone's sockets refuse one with OSError |
| `src/python/stdlib/test/support/{ast,bytecode,hypothesis,pty,strace}_helper.py`, `support/venv.py`, `support/_hypothesis_stubs/` | `Lib/test/support/` | Verbatim from 3.14.4 |
| `src/python/stdlib/test/support/i18n_helper.py` | `Lib/test/support/i18n_helper.py` | 3.14.8's, with one `GRAIL ADAPTATION`: `test.test_tools` raises `SkipTest` as it is imported when there is no subprocess, so the import of `skip_if_missing` catches that and defines a stand-in that raises it when called |
| `src/python/stdlib/test/fork_wait.py`, `lock_tests.py`, `testcodec.py`, `_test_atexit.py` | `Lib/test/` | Verbatim from 3.14.4 (sibling helpers of test modules) |
| `src/python/stdlib/platform.py` | `Lib/platform.py` | Verbatim from 3.14.4 (identical in 3.14.8) but for one `GRAIL ADAPTATION`: `_sys_version` parses Grail's `sys.version`, `'Grail 0.1.0 (GemStone/S 4.0.0.a5)'`, which CPython's parser refuses. Replaces Grail's earlier hand-written stub, which answered `'Darwin'` on every host |
| `src/python/stdlib/test/mathdata/math_testcases.txt`, `cmath_testcases.txt` | `Lib/test/mathdata/*.txt` | Verbatim (pure test-vector data for `test_math`) |
| `src/python/stdlib/textwrap.py` | `Lib/textwrap.py` | Verbatim (replaces Grail's earlier reduced port; enabled by the LEGB scope fix and while-else semantics) |
| `src/python/stdlib/calendar.py` | `Lib/calendar.py` | Verbatim from 3.14.4. Replaces Grail's earlier subset, which had no Calendar, TextCalendar, HTMLCalendar, firstweekday or main |
| `src/python/stdlib/locale.py` | `Lib/locale.py` | Verbatim from 3.14.4. Replaces Grail's earlier 77-line stub; with no `_locale` module it takes its own emulation of the C locale |
| `src/python/stdlib/cmd.py`, `sched.py`, `fileinput.py`, `filecmp.py`, `rlcompleter.py`, `shelve.py`, `timeit.py` | `Lib/` | Verbatim from 3.14.4 |
| `src/python/stdlib/http/cookies.py` | `Lib/http/cookies.py` | Verbatim from 3.14.8. Replaces Grail's hand-written subset, which parsed with a character scanner instead of CPython's `_CookiePattern`, emitted an integer `expires` verbatim and had no pickling hooks |
| `src/python/stdlib/nturl2path.py`, `plistlib.py`, `urllib/robotparser.py` | `Lib/` | Verbatim from **3.14.8**, not 3.14.4 (#2760), to match their tests: 3.14.8's `robotparser` follows RFC 9309 and treats an unreachable robots.txt as disallow-all, `plistlib.dump()` handles `skipkeys` with `sort_keys`, and `nturl2path` uses the filesystem encoding |
| `src/python/stdlib/gzip.py`, `compression/` (`__init__.py`, `_common/`, `gzip.py`, `zlib.py`) | `Lib/gzip.py`, `Lib/compression/` | Verbatim from 3.14.4. Replaces Grail's earlier gzip stand-in. `_grail_zlib.py` beside them is ORIGINAL Grail code (zlib's `_ZlibDecompressor`, written in Python after `Modules/zlibmodule.c`'s behaviour), not derived source |
| `src/python/stdlib/email/` (all 29 modules), `src/python/stdlib/test/test_email/` (with its `data/`) | `Lib/email/`, `Lib/test/test_email/` | Verbatim from **3.14.8** (#2760: twelve modules and seven test files had been 3.14.4's, which predate 3.14.8's fixes to address-header parsing, `quoprimime.decode`, CRLF boundaries and the Japanese charsets). Replaces Grail's earlier partly hand-written email package |
| `src/python/stdlib/_pydecimal.py`, `decimal.py` | `Lib/_pydecimal.py`, `Lib/decimal.py` | From 3.14.8. `decimal.py` is verbatim: with no `_decimal` it puts `_pydecimal` in `sys.modules` in its own place, which the import answers since #3428 (it was a Grail-written star-import of `_pydecimal`). `_pydecimal.py` is verbatim but for the `__session_init__` at its end, which registers `Decimal` with `numbers.Number` again in each session (see its comment) |
| `src/python/stdlib/configparser.py` | `Lib/configparser.py` | Verbatim from **3.14.8**, not 3.14.4: 3.14.8's write() folds a value's `\r\n` and `\r` as well as `\n`, which Grail's earlier subset already did (`tests/python/stdlib_3148_fixes.py`), so 3.14.4's would have undone it. Replaces that subset |
| `src/python/stdlib/test/configdata/` | `Lib/test/configdata/` | Verbatim from 3.14.4: the INI files test_configparser reads |
| `src/python/stdlib/keyword.py` | `Lib/keyword.py` | Verbatim from 3.14.4 (CPython generates it from the grammar; identical in 3.14.8). Replaces Grail's earlier stub |
| `src/python/stdlib/token.py`, `tokenize.py`, `tabnanny.py` | `Lib/token.py`, `Lib/tokenize.py`, `Lib/tabnanny.py` | From 3.14.8 (`token.py` and `tokenize.py` are the same in 3.14.4). `token.py` and `tabnanny.py` are verbatim. `tokenize.py` has **one adaptation**, marked GRAIL ADAPTATION: `import _tokenize` is moved from the top of the module into `_generate_tokens_from_c_tokenizer`, because Grail's `_tokenize` is Python and costs about 0.45s to compile, and `linecache` imports `tokenize` on a session's first traceback. `tokenize.py` replaces Grail's earlier stand-in, which had only `open`, `detect_encoding` and `TokenError` |
| `src/python/stdlib/_tokenize.py` | (original) | ORIGINAL Grail code: the C module `_tokenize` (`Python/Python-tokenize.c`) rewritten in Python, following the C lexer (`Parser/lexer/`) so that its `TokenizerIter` yields the same tokens and raises the same errors |
| `src/python/stdlib/test/tokenizedata/` | `Lib/test/tokenizedata/` | Verbatim from 3.14.4: the sources and token streams the tokenizer and source-encoding tests read |
| `src/python/stdlib/test/encoded_modules/` | `Lib/test/encoded_modules/` | Verbatim from 3.14.4: the ISO-8859-1 and KOI8-R modules test_source_encoding imports |
| `src/python/stdlib/test/test_module/` | `Lib/test/test_module/` | Verbatim from 3.14.4: the test module and the helper modules it imports |
| `src/python/stdlib/pyclbr.py` | `Lib/pyclbr.py` | Verbatim from 3.14.4 |
| `src/python/stdlib/test/test_time.py`, `test_pathlib/` (with its `support/`) | `Lib/test/` | Verbatim from 3.14.8. For them, the trimmed `test/support/__init__.py` gained `_force_run` and `has_strftime_extensions`, and `support/os_helper.py` gained `can_hardlink`, `skip_unless_hardlink`, `can_xattr`, `skip_unless_xattr`, and the non-Windows `_rmtree`, `rmtree`, `_longpath` and `subst_drive`, all verbatim from 3.14.8; `rmtree` replaces Grail's `shutil.rmtree(ignore_errors=True)` |
| `src/python/stdlib/test/pyclbr_input.py` | `Lib/test/pyclbr_input.py` | Verbatim from 3.14.4: the module test_pyclbr browses |
| `src/python/stdlib/test/test_importlib/__init__.py`, `util.py` | `Lib/test/test_importlib/` | 3.14.4's, with one `GRAIL ADAPTATION` in `util.py`: its module-level `import_helper.import_module("_testmultiphase")`, which makes every importer skip without that C test extension, is dropped. Only test_pyclbr imports it, for `uncache`; test_importlib itself is not in the corpus |
| `src/python/stdlib/xml/dom/` (all eight modules) | `Lib/xml/dom/` | Verbatim from 3.14.8. `expatbuilder.py` builds through Grail's pure-Python `pyexpat` |
| `src/python/stdlib/test/multibytecodec_support.py`, `test/cjkencodings/` | `Lib/test/` | Verbatim from 3.14.4: the codec tests' shared base classes, and the encoded texts and their UTF-8 twins the `test_codecencodings_*` modules read |
| `src/python/stdlib/test/test_doctest/` | `Lib/test/test_doctest/` | Verbatim from 3.14.8. Wired as a package since `TestLoader.discover` exists (#1237); test_zipimport_support also imports its sample modules |
| `src/python/stdlib/test/test_zipimport_support.py` | `Lib/test/test_zipimport_support.py` | From **3.14.8**, with one GRAIL edit: `test_doctest_issue4197` leaves `test_debug` out of the zipped doctests it runs, because that doctest drives pdb, which is out of scope (`scripts/cpython_suite_skips.txt` skips it in test_doctest) |
| `src/python/stdlib/test/test_zipimport.py`, `test/zipimport_data/` | `Lib/test/test_zipimport.py`, `Lib/test/zipimport_data/` | Verbatim from 3.14.8: the test, and the three parts of the sparse zip64 archive its `testZip64LargeFile` reads |
| `src/python/stdlib/mimetypes.py` | `Lib/mimetypes.py` | Verbatim from 3.14.8. Replaces Grail's earlier Smalltalk `mimetypes`, which had no `MimeTypes`, `knownfiles`, `read_mime_types` or command line |
| `src/python/stdlib/ftplib.py`, `imaplib.py`, `poplib.py`, `smtplib.py` | `Lib/` | Verbatim from 3.14.8. `ftplib.py` was 3.14.4's; 3.14.8 no longer trusts the address in a PASV reply (the SSRF fix `test_ftplib` checks). `imaplib.py` adds a `# grail-tmp-ok` comment to five lines of its `__main__` demo, whose `/tmp/...` strings are IMAP mailbox names on the server, so that Grail's guard against fixed `/tmp` paths (`GrailTmpDirTestCase`) passes them |
| `src/python/stdlib/test/test_imaplib.py`, `test_ftplib.py`, `test/support/asynchat.py`, `support/smtpd.py`, `test/mock_socket.py` | `Lib/test/` | Verbatim from **3.14.8**: the two tests match their modules (`imaplib` changed substantially after 3.14.4), and the helpers are the mail tests' servers and fake socket, identical in 3.14.4 |
| `src/python/stdlib/test/test_socket.py` | `Lib/test/test_socket.py` | Verbatim from **3.14.8**, to match `socket.py`, which is 3.14.8's |
| `src/python/stdlib/hmac.py`, `src/python/stdlib/test/test_hmac.py` | `Lib/hmac.py`, `Lib/test/test_hmac.py` | Verbatim from 3.14.8. Replaces Grail's earlier minimal port of `hmac` |
| `src/python/stdlib/_operator.py` | `Modules/_operator.c` | Grail-authored. It re-exports `operator`'s names and adds `_compare_digest`, written in Python after the C function's `_operator__compare_digest_impl` and `_tscmp` |
| `src/python/stdlib/zoneinfo/` (`__init__.py`, `_common.py`, `_tzpath.py`, `_zoneinfo.py`) | `Lib/zoneinfo/` | Verbatim from 3.14.8: the pure-Python implementation, used since Grail has no `_zoneinfo`. It replaces Grail's UTC-only stub, and reads the system's tz database through `sysconfig`'s `TZPATH`, CPython's configure default |
| `src/python/stdlib/test/test_future_stmt/`, `test_importlib/` (all but `__init__.py` and `util.py`, above), `test_tomllib/`, `test_unittest/`, `test_zipfile/`, `test_zoneinfo/` | `Lib/test/` | Verbatim from 3.14.8. Wired as packages: each one's `load_tests` calls `TestLoader.discover` (#1237) |
| `src/python/stdlib/test/archivetestdata/` (`README.md`, `header.sh`, `exe_with_zip`, `exe_with_z64`, `zip_cp437_header.zip`, `zipdir.zip`, `zipdir_backslash.zip`) | `Lib/test/archivetestdata/` | Verbatim from 3.14.8: test_zipfile's fixtures. `README` is Grail's |
| `src/python/stdlib/test/archiver_tests.py` | `Lib/test/archiver_tests.py` | Verbatim from 3.14.8. test_zipfile's test_core imports it |
| `src/python/stdlib/test/test_class.py` | `Lib/test/test_class.py` | From **3.14.8**, with one GRAIL edit: the import of `_testinternalcapi.has_inline_values` is guarded, and Grail's stand-in raises `unittest.SkipTest`, so `TestInlineValues`'s layout tests skip and the rest of the module runs |
| `src/python/stdlib/test/support/isolation.py` | `Lib/test/support/isolation.py` | Verbatim from 3.14.8 |
| `src/python/stdlib/py_compile.py`, `optparse.py`, `modulefinder.py` | `Lib/` | Verbatim from 3.14.8. Grail had none of them. `py_compile.compile` writes a Grail `.pyc` (CPython's header, then `marshal.dumps(code)`), through `SourceFileLoader`'s `source_to_code`, `path_stats` and `_bootstrap_external._write_atomic`; `modulefinder` came for test_importlib's `test_threaded_import`, which imports it, and is now test_modulefinder's subject. `modulefinder.py` has one GRAIL edit: `scan_code` no longer reads `co.co_code` into a variable it never uses, as a Grail code object has no bytecode |
| `src/python/stdlib/importlib/abc.py` | `Lib/importlib/abc.py`, `Lib/importlib/_bootstrap_external.py` | Grail's own module, with 3.14.8's `SourceLoader`, whose base is `_bootstrap_external.SourceLoader` as in CPython (its `path_mtime`, `path_stats` and `set_data`; `is_package` is `_LoaderBasics`'), and `FileLoader`'s `__init__`, `__eq__`, `__hash__`, `load_module`, `get_filename` and `get_resource_reader`, which CPython's inherits from `_bootstrap_external.FileLoader` |
| `src/python/stdlib/importlib/machinery.py` | `Lib/importlib/machinery.py`, `Lib/importlib/_bootstrap_external.py` | Grail's own module, with 3.14.8's `ExtensionFileLoader` and `SourcelessFileLoader`, each with what it inherits from `FileLoader` and `_LoaderBasics` written in; `AppleFrameworkLoader`, with `os.path` for its `_path_split` and `_path_join`; `WindowsRegistryFinder`; `_check_name`; the `__getattr__` that answers the two deprecated suffix names; and `__all__`. Its `FileFinder` is Grail's, searching as CPython's does without CPython's cached directory listing, and `SourceFileLoader` is the import's own class |
| `src/python/stdlib/test/test_py_compile.py` | `Lib/test/test_py_compile.py` | Verbatim from 3.14.8, as a helper only: test_importlib's `source/test_file_loader.py` imports `without_source_date_epoch` and `SourceDateEpochTestMeta` from it. It is not in the suite manifest, as `test_py_compile` is out of scope (docs/Grail_CPython_Scope.md) |
| `src/python/stdlib/importlib/util.py` | `Lib/importlib/util.py`, `Lib/importlib/_bootstrap_external.py` | Grail's own module, with four of CPython 3.14.8's functions: `cache_from_source`, `source_from_cache` and `decode_source` from `_bootstrap_external.py`, and `resolve_name` from `util.py`. They are unchanged apart from Grail's imports and constants (`'/'` as the one separator, `'.py'` and `'.pyc'`). The private `_path_join`, `_path_split` and `_path_abspath` they use are CPython's POSIX versions |
| `src/python/stdlib/importlib/resources/` (`__init__.py`, `_adapters.py`, `_common.py`, `_functional.py`, `_itertools.py`, `abc.py`, `readers.py`, `simple.py`), `src/python/stdlib/importlib/readers.py`, `simple.py` | `Lib/importlib/resources/`, `Lib/importlib/readers.py`, `Lib/importlib/simple.py` | Verbatim from 3.14.8. Replaces Grail's own `importlib.resources`, a subset that read only the files in a package's own directory. The `get_resource_reader` methods it reads resources through, on `importlib.machinery`'s `SourceFileLoader` and `NamespaceLoader` and on Grail's `PySourceFileLoader`, follow CPython's `FileLoader` and `NamespaceLoader` |
| `src/python/stdlib/zipimport.py` | `Lib/zipimport.py`, `Lib/importlib/_bootstrap.py`, `Lib/importlib/_bootstrap_external.py` | From 3.14.8, with the GRAIL changes its header describes: the names it takes from the frozen bootstrap modules are written out after CPython's POSIX Python source, `_classify_pyc` and `_validate_hash_pyc` are `importlib._bootstrap_external`'s and `_imp` is imported where it is used, both when first needed, and `zipimporter`'s docstring is split across lines differently (its value is unchanged). Replaces Grail's earlier 13-line stub |
| `src/python/stdlib/getopt.py` | `Lib/getopt.py` | Verbatim from 3.14.8. Replaces Grail's own 134-line version, which lacked 3.14's optional arguments (`--opt=?`, `o::`) |
| `src/python/stdlib/test/test_tools/__init__.py` | `Lib/test/test_tools/__init__.py` | Verbatim from 3.14.8: `test.support.i18n_helper` imports it. Without subprocess support it raises `SkipTest` as it is imported |
| `src/python/stdlib/xmlrpc/` (`__init__.py`, `client.py`, `server.py`), `src/python/stdlib/test/test_xmlrpc.py`, `test_docxmlrpc.py` | `Lib/xmlrpc/`, `Lib/test/` | Verbatim from 3.14.8 |
| `src/python/stdlib/socketserver.py` | `Lib/socketserver.py` | Verbatim from 3.14.8. Replaces Grail's earlier 240-line subset, whose `shutdown()` was lost when it came before `serve_forever()` started |
| `src/python/stdlib/pydoc_data/__init__.py`, `_pydoc.css`, `topics.py`, `module_docs.py` | `Lib/pydoc_data/` | Verbatim from 3.14.8: the stylesheet `DocXMLRPCServer` serves, and the topic texts and online-documentation links pydoc's `help()` reads |
| `src/python/stdlib/http/client.py`, `http/server.py`, `src/python/stdlib/test/test_httplib.py`, `test_httpservers.py` | `Lib/http/`, `Lib/test/` | Verbatim from 3.14.8. `client.py` replaces Grail's earlier hand-written `http.client`, which had no CONNECT tunnel, proxy, `read1` or `peek`; `server.py` replaces its earlier subset, which parsed headers with its own `HTTPMessage`. `http/__init__.py` beside them is 3.14.6's with one `GRAIL ADAPTATION`, which its header describes |
| `src/python/stdlib/wsgiref/` (all seven modules), `src/python/stdlib/test/test_wsgiref.py`, `test_urllib2.py` | `Lib/wsgiref/`, `Lib/test/` | Verbatim from 3.14.8. Replaces Grail's earlier `wsgiref`, which had only its own `headers` and `util` |
| `src/python/stdlib/tomllib/` (`__init__.py`, `_parser.py`, `_re.py`, `_types.py`) | `Lib/tomllib/` | Verbatim from 3.14.8. Replaces Grail's own `tomllib.py`, a separate parser whose error messages and positions differed from CPython's. The files keep upstream's SPDX header: tomli's MIT licence, "Licensed to PSF under a Contributor Agreement" |
| `src/python/stdlib/test/test_pyexpat.py` | `Lib/test/test_pyexpat.py` | Verbatim from 3.14.8. The `pyexpat` it tests is Grail's own pure-Python stand-in, not CPython's C module |
| `src/python/stdlib/hashlib.py`, `src/python/stdlib/test/test_hashlib.py` | `Lib/hashlib.py`, `Lib/test/test_hashlib.py` | Verbatim from 3.14.8. Replaces Grail's earlier Smalltalk `hashlib`, which had no blake2, shake or KDFs and no `_hashlib` for `hmac` to use (#1432) |
| `src/python/stdlib/_hashlib.py` | `Modules/_hashopenssl.c`, `Modules/clinic/_hashopenssl.c.h` | Grail-authored port: the same types, functions, argument handling and messages, calling GemStone's OpenSSL through `_grail_openssl` |
| `src/python/stdlib/_blake2.py` | `Modules/blake2module.c`, `Modules/clinic/blake2module.c.h` | Grail-authored: BLAKE2b and BLAKE2s written in Python from RFC 7693, with the C module's parameters, checks and messages |
| `src/python/stdlib/_md5.py`, `_sha1.py`, `_sha2.py`, `_sha3.py`, `_grail_builtin_hash.py` | `Modules/md5module.c`, `sha1module.c`, `sha2module.c`, `sha3module.c` | Grail-authored: the builtin modules' types, names and messages over `_hashlib`'s digests, where CPython's use HACL* |
| `src/python/stdlib/array.py` | `Modules/arraymodule.c` | Ported from 3.14.8 into Python, keeping its logic, messages and docstrings: the items live in a `bytearray`, which `__buffer__` exports. Replaces Grail's earlier list-backed stub |
| `src/python/stdlib/test/test_array.py` | `Lib/test/test_array.py` | Verbatim from 3.14.8 |
| `src/python/stdlib/test/test_pydoc/` (`__init__.py`, `module_none.py`, `pydoc_mod.py`, `pydocfodder.py`, `test_pydoc.py`) | `Lib/test/test_pydoc/` | From 3.14.8, with one GRAIL edit in `test_pydoc.py`: the `_pickle` import is guarded, because Grail has no `_pickle`, and the two tests that document its C methods skip without it |
| `src/python/stdlib/collections/__init__.py` (`OrderedDict`, `_Link` and the three `_OrderedDict*View` classes) | `Lib/collections/__init__.py` | From **3.14.8**, replacing Grail's own `OrderedDict` (a `dict` subclass that kept its keys in a list). Three GRAIL edits: the links point at each other directly, not through `weakref.proxy`, because GemStone's collector reclaims cycles; `pop`'s sentinel is module-level, not the class-private `__marker`; and `__ne__` is the C type's (order-sensitive, never a subclass's `__eq__` negated), not `MutableMapping.__ne__`. The rest of `collections` is Grail's own |
| `src/python/stdlib/test/test_ordered_dict.py` | `Lib/test/test_ordered_dict.py` | From **3.14.8**, with three GRAIL edits: the C-variant classes' bodies read `c_coll.OrderedDict` at import, before `skipUnless(c_coll)` skips them, and Grail has no C `_collections`, so each read is guarded |
| `src/python/stdlib/inspect.py` (`__all__`, `Parameter`, `Signature`, `_ParameterKind`, `_signature_strip_non_python_syntax`, `_signature_fromstr`, `_signature_from_function`, `_signature_is_functionlike`, `_signature_get_user_defined_method`, `_descriptor_get`, the class and callable-object branches of `_signature_from_callable`, `getmembers`, `getmembers_static`, `getdoc`, `getcomments`, `getmodule`, `getmodulename`, `unwrap`, `getblock`, `BlockFinder`, `getcallargs`, `getargvalues`, `formatargvalues`, the generator, coroutine and async-generator state and locals functions, `getlineno`, `getinnerframes`, `trace`, `FrameInfo`, `Traceback`, `indentsize`, `ispackage`, `formatannotationrelativeto`) | `Lib/inspect.py` | From **3.14.8**, in Grail's own `inspect`. GRAIL edits: imports are made inside the functions that need them, `getmodule` tolerates a session with no `__main__`, and `FrameInfo` and `Traceback` carry `positions` as None, since Grail's frames have no column ranges. `_ParameterKind` spells each value beside its description (#2872), and `Signature` has two more slots, for a signature known only as text and for one whose parameters are unknown, which bind any call. `Signature.from_callable` goes through Grail's own `signature()`, which reads a Python function from the parameter spec Grail's compiler records instead of a code object, answers a signature that binds any call where CPython would read a builtin's text Grail does not have, and takes the class branch's last step (object's `()` or a ValueError) only for a class written wholly in Python. `_signature_fromstr` does not read a Python function's `__self__`, which Grail sets to its module |
| `src/python/stdlib/test/test_inspect/test_inspect.py`, `inspect_fodder.py`, `inspect_fodder2.py`, `inspect_deferred_annotations.py` | `Lib/test/test_inspect/` | From **3.14.8**, with one GRAIL edit in `test_inspect.py`: `import _pickle` is guarded, since Grail's pickle is the pure-Python one. The fodder files are verbatim |
| `src/python/stdlib/unittest/` (all but `mock.py`) | `Lib/unittest/` | Verbatim from 3.14.8. Replaces Grail's own unittest, a subset in one module. `mock.py` stays Grail's: it makes `unittest.mock` the top-level `mock` module, which is CPython's `unittest/mock.py` |
| `src/python/stdlib/csv.py` | `Lib/csv.py` | Verbatim from 3.14.8. Replaces Grail's own reduced `csv`, which took dialects only as keyword arguments, had no `Dialect`, `Sniffer`, registry or strict mode, and changed every line ending inside a quoted field to `\n` (#1235) |
| `src/python/stdlib/_csv.py` | `Modules/_csv.c`, `Modules/clinic/_csv.c.h` | Grail-authored port of 3.14.8: the same `Dialect` validation, reader state machine, writer quoting, dialect registry, field size limit and messages. The reader and writer types are named `Reader` and `Writer`, as `_csv` exports them, where CPython's are named `reader` and `writer` |
| `src/python/stdlib/test/test_import/` (`__init__.py`, `__main__.py` and `data/`), `test/relimport.py` | `Lib/test/` | Verbatim from 3.14.8. `data/package3/` and `data/package4/` came first, for testmock's testpatch `test_name_resolution_import_rebinding` and `...rebinding2`; `relimport.py` is what `RelativeImportTests.test_issue3221` and `test_relimport_star` import |
| `src/python/stdlib/test/test_io.py` | `Lib/test/test_io.py` | Verbatim from 3.14.8 |
| `src/python/stdlib/json/` (`__init__.py`, `decoder.py`, `encoder.py`, `scanner.py`, `tool.py`, `__main__.py`), `src/python/stdlib/test/test_json/` | `Lib/json/`, `Lib/test/test_json/` | From 3.14.8, replacing Grail's own Smalltalk `json` module. The tests are verbatim, and so is the package but for one GRAIL edit in `json/__init__.py`: `dump()` writes the text in one piece through `_json`'s encoder, as `dumps()` does, when the encoder's `iterencode` is `JSONEncoder`'s own, instead of streaming it in small chunks through the pure-Python encoder. The `_json` the package imports is Grail's own, in Smalltalk (`_json`, `PyJsonScanner`, `PyJsonEncoder`, `PyJsonParse`, `PyJsonEncode`), written to `Modules/_json.c`'s behaviour: its errors, positions and notes |
| `src/python/stdlib/pkgutil.py` | `Lib/pkgutil.py` | From 3.14.8, with the two GRAIL changes its header describes: `get_importer` makes a `FileFinder` for a directory, as Grail's `sys.path_hooks` has no FileFinder hook, and `iter_importers()` with no name walks `importlib._search_roots()`, as Grail's stdlib is not on `sys.path`. Replaces Grail's own partial `pkgutil`, which had no `extend_path` or `iter_importers`, read `get_data` beside `__file__` rather than through the loader, and listed nothing in a zip archive |
| `src/python/stdlib/test/test_pkgutil.py` | `Lib/test/test_pkgutil.py` | Verbatim from 3.14.8 |
| `src/python/stdlib/logging/handlers.py` | `Lib/logging/handlers.py` | From 3.14.8, with one GRAIL edit: `SysLogHandler._connect_unixsocket` raises `OSError` when `socket` has no `AF_UNIX`, as Grail's has not, and `createSocket` ignores it as it ignores a missing syslogd. Grail's `logging` had no `handlers` module (#3457) |
| `src/python/stdlib/logging/__init__.py` | `Lib/logging/__init__.py` | From 3.14.8, with GRAIL edits that keep logging's configuration per session when the module is deployed (#3495; docs/Persistent_Modules_and_Classes.md D15, D12): `Filterer`, `Handler`, `PlaceHolder`, `Manager` and `Logger` declare `__session_local__`; `Logger._cache` is `__transient__` and its `__session_init__` makes it again; the handler registry (`_handlers`, `_handlerList`) is the module's `__transient__`, and the module's `__session_init__` makes it again; `shutdown()` reads `_handlerList` when it is called, rather than binding it as a default. Replaces Grail's own minimal `logging` |
| `src/python/stdlib/logging/config.py` | `Lib/logging/config.py` | Verbatim from 3.14.8. Replaces Grail's stub |
| `src/python/stdlib/test/test_logging.py`, `test/support/logging_helper.py` | `Lib/test/` | Verbatim from 3.14.8 |
| `src/python/stdlib/test/test_select.py`, `test/test_selectors.py` | `Lib/test/` | Verbatim from 3.14.8 |
| `src/python/stdlib/asyncio/`, `src/python/stdlib/test/test_asyncio/` | `Lib/asyncio/`, `Lib/test/test_asyncio/` | Verbatim from 3.14.8, except five files whose edits are marked GRAIL: `base_events.py`, `coroutines.py`, `selector_events.py`, `tasks.py` and `unix_events.py` (#3926, #4052) |
| `src/python/stdlib/test/test_thread.py`, `test_threading.py`, `test_threading_local.py` | `Lib/test/` | Verbatim from 3.14.8 |
| `src/python/stdlib/multiprocessing/process.py`, `util.py` | `Lib/multiprocessing/` | Verbatim from 3.14.8. The rest of the package is Grail's own: it has `ThreadPool` and the names that other code imports, and starts no process |
| `src/python/stdlib/test/test_concurrent_futures/` (`__init__.py`, `executor.py`, `util.py`, and `test_as_completed.py`, `test_future.py`, `test_init.py`, `test_shutdown.py`, `test_thread_pool.py`, `test_wait.py`) | `Lib/test/test_concurrent_futures/` | Verbatim from 3.14.8 but for one `GRAIL ADAPTATION` in `util.py`: `InterpreterPoolMixin` skips its tests instead of naming `futures.InterpreterPoolExecutor`, which Grail does not have. The process-pool, deadlock and interpreter-pool files are not vendored: Grail has no process pool and no sub-interpreters |
| `src/python/stdlib/tempfile.py`, `src/python/stdlib/test/test_tempfile.py` | `Lib/tempfile.py`, `Lib/test/test_tempfile.py` | Verbatim from 3.14.8. The module replaces Grail's earlier small `tempfile`, which always used `/tmp` (#3596) |
| `src/python/stdlib/subprocess.py` | `Lib/subprocess.py` | From 3.14.8, with four edits marked GRAIL: `_posixsubprocess` is Grail's own, over posix_spawn(3), and a `Popen` nobody waited for gives no ResourceWarning |
| `src/python/stdlib/test/test_glob.py`, `test/test_shutil.py` | `Lib/test/` | Verbatim from 3.14.8 |
| `src/python/stdlib/test/test_file.py`, `test/test_posix.py`, `test/test_tarfile.py`, `test/archivetestdata/` (`recursion.tar`, `testtar.tar`, `testtar.tar.xz`) | `Lib/test/` | Verbatim from 3.14.8 |

Per PSF License clause 3, these are modified copies: the `support`
package was reduced to the subset Grail can satisfy, and every context
manager was rewritten as a plain `__enter__`/`__exit__` class because
Grail's `contextlib.contextmanager` is a no-op. `test/__init__.py` and
`test/_grail_harness.py` are Grail-authored.

## Python Software Foundation License Version 2

```
1. This LICENSE AGREEMENT is between the Python Software Foundation ("PSF"),
   and the Individual or Organization ("Licensee") accessing and otherwise
   using Python 3.14.0 software in source or binary form and its associated
   documentation.

2. Subject to the terms and conditions of this License Agreement, PSF hereby
   grants Licensee a nonexclusive, royalty-free, world-wide license to
   reproduce, analyze, test, perform and/or display publicly, prepare
   derivative works, distribute, and otherwise use Python 3.14.0 alone or
   in any derivative version, provided, however, that PSF's License Agreement
   and PSF's notice of copyright, i.e., "Copyright (c) 2001-2024 Python
   Software Foundation; All Rights Reserved" are retained in Python 3.14.0
   alone or in any derivative version prepared by Licensee.

3. In the event Licensee prepares a derivative work that is based on or
   incorporates Python 3.14.0 or any part thereof, and wants to make the
   derivative work available to others as provided herein, then Licensee
   hereby agrees to include in any such work a brief summary of the changes
   made to Python 3.14.0.

4. PSF is making Python 3.14.0 available to Licensee on an "AS IS" basis.
   PSF MAKES NO REPRESENTATIONS OR WARRANTIES, EXPRESS OR IMPLIED. BY WAY
   OF EXAMPLE, BUT NOT LIMITATION, PSF MAKES NO AND DISCLAIMS ANY
   REPRESENTATION OR WARRANTY OF MERCHANTABILITY OR FITNESS FOR ANY
   PARTICULAR PURPOSE OR THAT THE USE OF PYTHON 3.14.0 WILL NOT INFRINGE
   ANY THIRD PARTY RIGHTS.

5. PSF SHALL NOT BE LIABLE TO LICENSEE OR ANY OTHER USERS OF PYTHON 3.14.0
   FOR ANY INCIDENTAL, SPECIAL, OR CONSEQUENTIAL DAMAGES OR LOSS AS A RESULT
   OF MODIFYING, DISTRIBUTING, OR OTHERWISE USING PYTHON 3.14.0, OR ANY
   DERIVATIVE THEREOF, EVEN IF ADVISED OF THE POSSIBILITY THEREOF.

6. This License Agreement will automatically terminate upon a material breach
   of its terms and conditions.

7. Nothing in this License Agreement shall be deemed to create any
   relationship of agency, partnership, or joint venture between PSF and
   Licensee. This License Agreement does not grant permission to use PSF
   trademarks or trade name in a trademark sense to endorse or promote
   products or services of Licensee, or any third party.

8. By copying, installing or otherwise using Python 3.14.0, Licensee agrees
   to be bound by the terms and conditions of this License Agreement.
```

## SRE (Secret Labs' Regular Expression Engine)

The `_sre` files additionally carry the following copyright:

```
Copyright (c) 1997-2001 by Secret Labs AB.  All rights reserved.

This version of the SRE library can be redistributed under CNRI's
Python 1.6 license.  For any other use, please contact Secret Labs
AB (info@pythonware.com).
```

The CNRI Python 1.6 license permits redistribution of derivative works
provided copyright notices are retained. See the full CNRI license in
the CPython LICENSE file at https://github.com/python/cpython/blob/main/LICENSE

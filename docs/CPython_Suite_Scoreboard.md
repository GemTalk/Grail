# CPython 3.14.4 Regression Suite Scoreboard — Grail

Status legend: OK (all pass) · FAIL (assertion failures) · ERROR (exceptions in tests) · SKIP (all skipped / none discovered) · IMPORTERROR (module/support import failed) · STERROR (uncatchable Smalltalk error escaped) · CRASH (topaz died, e.g. SIGSEGV) · TIMEOUT.

This is a measurement harness over a curated starter set, not the full
~480-module suite. See scripts/cpython_suite_manifest.txt and
scripts/run_cpython_suite.sh. Per-module logs: out/cpython/<module>.out.

Run timestamp and aggregate totals are intentionally NOT committed here:
they change on every run and would collide across concurrent sessions
even when the sessions edit different modules.  Find them in
out/cpython/scoreboard.json (gitignored) or this script's stdout summary.
Only the per-test rows below are committed, so unrelated work touches
different rows and merges cleanly.

THE COMMITTED BASELINE IS CI-MEASURED (Linux x86_64), because that is
where check_cpython_regressions.sh gates it. A local run is measured on
whatever this machine is, and the two do not always agree: as of
2026-08-27, test.test_traceback reads 14 fail+err on Darwin arm64 and 16
in CI, deterministically in both -- MiscTracebackCases.test_extract_stack
and TestTracebackFormat.test_format_stack fail only on Linux. So a local
run reporting those rows as IMPROVED is reporting the platform, not a
win, and committing a locally-measured board makes the nightly fail on a
row nobody broke. Refresh the baseline from CI: run the CPython
conformance workflow with refresh_baseline=true and merge the PR it
opens. See .github/workflows/cpython-conformance.yml.

| Module | Status | tests | fail | err | skip | detail |
|--------|--------|------:|-----:|----:|-----:|--------|
| test.test_textwrap | OK | 68 | 0 | 0 | 0 |  |
| test.test_math | OK | 89 | 0 | 0 | 5 |  |
| test.test_int | OK | 52 | 0 | 0 | 17 |  |
| test.test_float | OK | 54 | 0 | 0 | 3 |  |
| test.test_heapq | OK | 68 | 0 | 0 | 34 |  |
| test.test_bisect | OK | 46 | 0 | 0 | 0 |  |
| test.test_operator | OK | 112 | 0 | 0 | 0 |  |
| test.test_fractions | OK | 50 | 0 | 0 | 0 |  |
| test.test_decimal | OK | 433 | 0 | 0 | 200 |  |
| test.test_datetime | OK | 528 | 0 | 0 | 3 |  |
| test.test_re | OK | 166 | 0 | 0 | 29 |  |
| test.test_functools | OK | 325 | 0 | 0 | 125 |  |
| test.test_list | OK | 68 | 0 | 0 | 4 |  |
| test.test_tuple | OK | 38 | 0 | 0 | 6 |  |
| test.test_dict | OK | 122 | 0 | 0 | 20 |  |
| test.test_set | OK | 630 | 0 | 0 | 21 |  |
| test.test_bytes | OK | 321 | 0 | 0 | 25 |  |
| test.test_collections | OK | 101 | 0 | 0 | 40 |  |
| test.test_itertools | OK | 136 | 0 | 0 | 31 |  |
| test.test_enum | OK | 1077 | 0 | 0 | 6 |  |
| test.test_unary | OK | 6 | 0 | 0 | 0 |  |
| test.test_int_literal | OK | 6 | 0 | 0 | 0 |  |
| test.test_unpack | OK | 2 | 0 | 0 | 0 |  |
| test.test_augassign | OK | 7 | 0 | 0 | 0 |  |
| test.test_contains | OK | 4 | 0 | 0 | 0 |  |
| test.test_dictcomps | OK | 10 | 0 | 0 | 0 |  |
| test.test_setcomps | OK | 2 | 0 | 0 | 0 |  |
| test.test_pow | OK | 7 | 0 | 0 | 0 |  |
| test.test_richcmp | OK | 11 | 0 | 0 | 0 |  |
| test.test_slice | OK | 11 | 0 | 0 | 0 |  |
| test.test_bool | OK | 31 | 0 | 0 | 0 |  |
| test.test_iter | OK | 57 | 0 | 0 | 4 |  |
| test.test_traceback | OK | 370 | 0 | 0 | 270 |  |
| test.test_compare | OK | 16 | 0 | 0 | 0 |  |
| test.test_iterlen | OK | 22 | 0 | 0 | 0 |  |
| test.test_keywordonlyarg | OK | 11 | 0 | 0 | 0 |  |
| test.test_dictviews | OK | 16 | 0 | 0 | 0 |  |
| test.test_sort | OK | 21 | 0 | 0 | 2 |  |
| test.test_generator_stop | OK | 2 | 0 | 0 | 0 |  |
| test.test_userdict | OK | 28 | 0 | 0 | 0 |  |
| test.test_userlist | OK | 54 | 0 | 0 | 1 |  |
| test.test_isinstance | OK | 23 | 0 | 0 | 2 |  |
| test.test_index | OK | 55 | 0 | 0 | 0 |  |
| test.test_baseexception | OK | 11 | 0 | 0 | 1 |  |
| test.test_listcomps | OK | 66 | 0 | 0 | 0 |  |
| test.test_property | OK | 31 | 0 | 0 | 5 |  |
| test.test_copy | OK | 81 | 0 | 0 | 0 |  |
| test.test_scope | OK | 41 | 0 | 0 | 4 |  |
| test.test_yield_from | OK | 43 | 0 | 0 | 0 |  |
| test.test_deque | OK | 81 | 0 | 0 | 6 |  |
| test.test_format | OK | 19 | 0 | 0 | 4 |  |
| test.test_binop | OK | 12 | 0 | 0 | 0 |  |
| test.test_complex | OK | 38 | 0 | 0 | 1 |  |
| test.test_enumerate | OK | 105 | 0 | 0 | 16 |  |
| test.test_raise | OK | 37 | 0 | 0 | 2 |  |
| test.test_funcattrs | OK | 38 | 0 | 0 | 4 |  |
| test.test_decorators | OK | 16 | 0 | 0 | 0 |  |
| test.test_print | OK | 9 | 0 | 0 | 0 |  |
| test.test_builtin | OK | 147 | 0 | 0 | 15 |  |
| test.test_call | OK | 189 | 0 | 0 | 182 |  |
| test.test_dynamic | OK | 11 | 0 | 0 | 2 |  |
| test.test_exception_variations | OK | 30 | 0 | 0 | 0 |  |
| test.test_global | OK | 20 | 0 | 0 | 0 |  |
| test.test_hash | OK | 30 | 0 | 0 | 16 |  |
| test.test_named_expressions | OK | 74 | 0 | 0 | 0 |  |
| test.test_subclassinit | OK | 17 | 0 | 0 | 0 |  |
| test.test_super | OK | 40 | 0 | 0 | 3 |  |
| test.test_typechecks | OK | 6 | 0 | 0 | 0 |  |
| test.test_with | OK | 54 | 0 | 0 | 0 |  |
| test.test_positional_only_arg | OK | 28 | 0 | 0 | 1 |  |
| test.test_string_literals | OK | 20 | 0 | 0 | 0 |  |
| test.test_genericclass | OK | 22 | 0 | 0 | 1 |  |
| test.test_annotationlib | OK | 118 | 0 | 0 | 8 |  |
| test.test_bufio | OK | 4 | 0 | 0 | 0 |  |
| test.test_codecs | OK | 288 | 0 | 0 | 23 |  |
| test.test_contextlib | OK | 91 | 0 | 0 | 0 |  |
| test.test_contextlib_async | OK | 58 | 0 | 0 | 0 |  |
| test.test_asyncgen | OK | 85 | 0 | 0 | 0 |  |
| test.test_coroutines | OK | 100 | 0 | 0 | 4 |  |
| test.test_difflib | OK | 59 | 0 | 0 | 0 |  |
| test.test_gettext | ERROR | 74 | 0 | 7 | 1 |  |
| test.test_linecache | OK | 29 | 0 | 0 | 1 |  |
| test.test_pickle | OK | 470 | 0 | 0 | 50 |  |
| test.test_reprlib | OK | 33 | 0 | 0 | 2 |  |
| test.test_struct | OK | 44 | 0 | 0 | 8 |  |
| test.test_typing | OK | 714 | 0 | 0 | 3 |  |
| test.test_warnings | OK | 197 | 0 | 0 | 35 |  |
| test.test___all__ | OK | 1 | 0 | 0 | 0 |  |
| test.test_codecencodings_kr | OK | 57 | 0 | 0 | 0 |  |
| test.test_codecmaps_tw | SKIP | 6 | 0 | 0 | 6 |  |
| test.test_htmlparser | OK | 68 | 0 | 0 | 2 |  |
| test.test_ipaddress | OK | 211 | 0 | 0 | 0 |  |
| test.test_netrc | OK | 24 | 0 | 0 | 1 |  |
| test.test_pulldom | OK | 11 | 0 | 0 | 0 |  |
| test.test_sax | OK | 191 | 0 | 0 | 0 |  |
| test.test_ssl | OK | 203 | 0 | 0 | 23 |  |
| test.test_urllib2_localnet | OK | 21 | 0 | 0 | 0 |  |
| test.test_wave | OK | 113 | 0 | 0 | 0 |  |
| test.test_xml_etree | OK | 233 | 0 | 0 | 7 |  |
| test.test_zipapp | OK | 35 | 0 | 0 | 0 |  |
| test.test_urlparse | OK | 77 | 0 | 0 | 5 |  |
| test.test_asyncio.test_context | OK | 1 | 0 | 0 | 0 |  |
| test.test_asyncio.test_waitfor | OK | 19 | 0 | 0 | 0 |  |
| test.test_asyncio.test_locks | OK | 75 | 0 | 0 | 0 |  |
| test.test_asyncio.test_queues | OK | 59 | 0 | 0 | 0 |  |
| test.test_asyncio.test_taskgroups | OK | 96 | 0 | 0 | 12 |  |
| test.test_statistics | OK | 400 | 0 | 0 | 6 |  |
| test.test_abc | OK | 74 | 0 | 0 | 0 |  |
| test.test_userstring | OK | 71 | 0 | 0 | 2 |  |
| test.test_exception_group | OK | 53 | 0 | 0 | 0 |  |
| test.test_except_star | OK | 60 | 0 | 0 | 0 |  |
| test.test_generators | OK | 59 | 0 | 0 | 6 |  |
| test.test_long | OK | 47 | 0 | 0 | 9 |  |
| test.test_exception_hierarchy | OK | 16 | 0 | 0 | 1 |  |
| test.test_copyreg | OK | 6 | 0 | 0 | 0 |  |
| test.test_random | OK | 116 | 0 | 0 | 6 |  |
| test.test_string.test_string | OK | 42 | 0 | 0 | 1 |  |
| test.test_shlex | OK | 45 | 0 | 0 | 1 |  |
| test.test_uuid | OK | 120 | 0 | 0 | 73 |  |
| test.test_abstract_numbers | OK | 7 | 0 | 0 | 0 |  |
| test.test_c_locale_coercion | SKIP | 8 | 0 | 0 | 8 |  |
| test.test_colorsys | OK | 7 | 0 | 0 | 0 |  |
| test.test_errno | OK | 3 | 0 | 0 | 0 |  |
| test.test_fnmatch | OK | 24 | 0 | 0 | 0 |  |
| test.test_html | OK | 2 | 0 | 0 | 0 |  |
| test.test_http_cookiejar | OK | 80 | 0 | 0 | 0 |  |
| test.test_longexp | OK | 1 | 0 | 0 | 0 |  |
| test.test_opcodes | OK | 8 | 0 | 0 | 0 |  |
| test.test_picklebuffer | OK | 9 | 0 | 0 | 3 |  |
| test.test_quopri | OK | 11 | 0 | 0 | 2 |  |
| test.test_stringprep | OK | 1 | 0 | 0 | 0 |  |
| test.test_sundry | OK | 1 | 0 | 0 | 0 |  |
| test.test_unicode_file_functions | OK | 30 | 0 | 0 | 0 |  |
| test.test_urllib_response | OK | 4 | 0 | 0 | 0 |  |
| test.test_xml_dom_minicompat | OK | 11 | 0 | 0 | 0 |  |
| test.test_xml_etree_c | OK | 252 | 0 | 0 | 25 |  |
| test.test_pickletools | OK | 190 | 0 | 0 | 17 |  |
| test.test_secrets | OK | 11 | 0 | 0 | 0 |  |
| test.test_range | OK | 29 | 0 | 0 | 0 |  |
| test.test_buffer | OK | 95 | 0 | 0 | 80 |  |
| test.test_numeric_tower | OK | 9 | 0 | 0 | 0 |  |
| test.test_largefile | OK | 16 | 0 | 0 | 6 |  |
| test.test_pprint | OK | 45 | 0 | 0 | 1 |  |
| test.test_multibytecodec | OK | 36 | 0 | 0 | 2 |  |
| test.test_str | OK | 138 | 0 | 0 | 12 |  |
| test.test_utf8_mode | OK | 12 | 0 | 0 | 13 |  |
| test.test_urllib | OK | 106 | 0 | 0 | 2 |  |
| test.test_ntpath | OK | 105 | 0 | 0 | 28 |  |
| test.test_signal | OK | 57 | 0 | 0 | 43 |  |
| test.test_posixpath | OK | 94 | 0 | 0 | 13 |  |
| test.test_genericpath | OK | 25 | 0 | 0 | 3 |  |
| test.test_sys | OK | 97 | 0 | 0 | 64 |  |
| test.test_descrtut | OK | 8 | 0 | 0 | 0 |  |
| test.test_fileio | OK | 99 | 0 | 0 | 3 |  |
| test.test_defaultdict | OK | 13 | 0 | 0 | 0 |  |
| test.test_exceptions | OK | 107 | 0 | 0 | 37 |  |
| test.test_descr | ERROR | 162 | 1 | 1 | 15 |  |
| test.test_cmd | OK | 7 | 0 | 0 | 3 |  |
| test.test_sched | OK | 11 | 0 | 0 | 0 |  |
| test.test_fileinput | OK | 57 | 0 | 0 | 1 |  |
| test.test_shelve | OK | 182 | 0 | 0 | 0 |  |
| test.test_dbm | OK | 18 | 0 | 0 | 3 |  |
| test.test_filecmp | OK | 16 | 0 | 0 | 0 |  |
| test.test_dbm_dumb | OK | 26 | 0 | 0 | 0 |  |
| test.test_robotparser | OK | 110 | 0 | 0 | 3 |  |
| test.test_rlcompleter | OK | 8 | 0 | 0 | 0 |  |
| test.test_timeit | OK | 41 | 0 | 0 | 0 |  |
| test.test_nturl2path | OK | 6 | 0 | 0 | 0 |  |
| test.test_plistlib | OK | 71 | 0 | 0 | 2 |  |
| test.test_gzip | OK | 75 | 0 | 0 | 10 |  |
| test.test_zlib | OK | 76 | 0 | 0 | 8 |  |
| test.test_email.test__encoded_words | OK | 39 | 0 | 0 | 0 |  |
| test.test_email.test__header_value_parser | OK | 390 | 0 | 0 | 0 |  |
| test.test_email.test_asian_codecs | OK | 5 | 0 | 0 | 0 |  |
| test.test_email.test_contentmanager | OK | 115 | 0 | 0 | 0 |  |
| test.test_email.test_defect_handling | OK | 60 | 0 | 0 | 0 |  |
| test.test_email.test_email | OK | 539 | 0 | 0 | 2 |  |
| test.test_email.test_generator | OK | 77 | 0 | 0 | 0 |  |
| test.test_email.test_headerregistry | OK | 194 | 0 | 0 | 0 |  |
| test.test_email.test_inversion | OK | 5 | 0 | 0 | 0 |  |
| test.test_email.test_message | OK | 310 | 0 | 0 | 0 |  |
| test.test_email.test_parser | OK | 8 | 0 | 0 | 0 |  |
| test.test_email.test_pickleable | OK | 12 | 0 | 0 | 0 |  |
| test.test_email.test_policy | OK | 33 | 0 | 0 | 0 |  |
| test.test_email.test_utils | OK | 23 | 0 | 0 | 1 |  |
| test.test_patma | OK | 328 | 0 | 0 | 7 |  |
| test.test_grammar | OK | 75 | 0 | 0 | 0 |  |
| test.test_fstring | OK | 94 | 0 | 0 | 9 |  |
| test.test_type_aliases | OK | 30 | 0 | 0 | 0 |  |
| test.test_type_params | OK | 109 | 0 | 0 | 0 |  |
| test.test_types | OK | 129 | 0 | 0 | 5 |  |
| test.test_cmath | OK | 33 | 0 | 0 | 1 |  |
| test.test_graphlib | OK | 17 | 0 | 0 | 1 |  |
| test.test_genericalias | OK | 36 | 0 | 0 | 0 |  |
| test.test_tstring | OK | 17 | 0 | 0 | 3 |  |
| test.test_string.test_templatelib | OK | 13 | 0 | 0 | 0 |  |
| test.test_dynamicclassattribute | OK | 12 | 0 | 0 | 1 |  |
| test.test_binascii | OK | 93 | 0 | 0 | 17 |  |
| test.test_base64 | OK | 41 | 0 | 0 | 6 |  |
| test.test_type_annotations | OK | 49 | 0 | 0 | 1 |  |
| test.test_keyword | OK | 11 | 0 | 0 | 0 |  |
| test.test_flufl | OK | 4 | 0 | 0 | 0 |  |
| test.test_unicode_identifiers | OK | 3 | 0 | 0 | 0 |  |
| test.test_utf8source | OK | 3 | 0 | 0 | 0 |  |
| test.test_tokenize | OK | 132 | 0 | 0 | 3 |  |
| test.test_tabnanny | OK | 20 | 0 | 0 | 6 |  |
| test.test_configparser | OK | 341 | 0 | 0 | 5 |  |
| test.test_structseq | OK | 25 | 0 | 0 | 1 |  |
| test.test_calendar | OK | 78 | 0 | 0 | 17 |  |
| test.test_context | OK | 56 | 0 | 0 | 23 |  |
| test.test_dataclasses | OK | 280 | 0 | 0 | 2 |  |
| test.test_memoryio | OK | 182 | 0 | 0 | 5 |  |
| test.test_unpack_ex | OK | 1 | 0 | 0 | 0 |  |
| test.test_extcall | OK | 1 | 0 | 0 | 0 |  |
| test.test_charmapcodec | OK | 4 | 0 | 0 | 0 |  |
| test.test_stat | OK | 22 | 0 | 0 | 15 |  |
| test.test_codeccallbacks | OK | 43 | 0 | 0 | 0 |  |
| test.test_syntax | OK | 48 | 0 | 0 | 8 |  |
| test.test_source_encoding | OK | 94 | 0 | 0 | 44 |  |
| test.test_type_comments | OK | 18 | 0 | 0 | 1 |  |
| test.test_eof | OK | 6 | 0 | 0 | 2 |  |
| test.test_strtod | OK | 9 | 0 | 0 | 1 |  |
| test.test_module | FAIL | 39 | 1 | 0 | 1 |  |
| test.test_genexps | OK | 1 | 0 | 0 | 0 |  |
| test.test_metaclass | OK | 1 | 0 | 0 | 0 |  |
| test.test_pep646_syntax | OK | 1 | 0 | 0 | 0 |  |
| test.test_math_property | SKIP | 2 | 0 | 0 | 2 |  |
| test.test_pyclbr | FAIL | 6 | 1 | 0 | 0 |  |
| test.test_strftime | OK | 4 | 0 | 0 | 0 |  |
| test.test_strptime | OK | 57 | 0 | 0 | 94 |  |
| test.test_csv | OK | 134 | 0 | 0 | 6 |  |
| test.test_ucn | OK | 18 | 0 | 0 | 2 |  |
| test.test_univnewlines | OK | 34 | 0 | 0 | 0 |  |
| test.test_atexit | SKIP | 8 | 0 | 0 | 8 |  |
| test.test_unicodedata | OK | 61 | 0 | 0 | 8 |  |
| test.test_http_cookies | OK | 33 | 0 | 0 | 1 |  |
| test.test_httplib | OK | 147 | 0 | 0 | 5 |  |
| test.test_mailbox | OK | 376 | 0 | 0 | 5 |  |
| test.test_minidom | OK | 133 | 0 | 0 | 1 |  |
| test.test_xml_dom_xmlbuilder | OK | 4 | 0 | 0 | 0 |  |
| test.test_codecencodings_cn | OK | 76 | 0 | 0 | 2 |  |
| test.test_codecencodings_hk | OK | 19 | 0 | 0 | 0 |  |
| test.test_codecencodings_iso2022 | OK | 95 | 0 | 0 | 1 |  |
| test.test_codecencodings_jp | OK | 133 | 0 | 0 | 0 |  |
| test.test_codecencodings_tw | OK | 19 | 0 | 0 | 0 |  |
| test.test_pkg | OK | 8 | 0 | 0 | 0 |  |
| test.test_zipimport_support | ERROR | 4 | 0 | 1 | 2 |  |
| test.test_mimetypes | OK | 44 | 0 | 0 | 12 |  |
| test.test_imaplib | OK | 234 | 0 | 0 | 2 |  |
| test.test_smtplib | OK | 85 | 0 | 0 | 0 |  |
| test.test_ftplib | OK | 96 | 0 | 0 | 49 |  |
| test.test_socket | ERROR | 749 | 22 | 114 | 456 |  |
| test.test_hashlib | FAIL | 82 | 1 | 0 | 14 |  |
| test.test_hmac | ERROR | 145 | 0 | 1 | 31 |  |
| test.test_doctest | FAIL | 73 | 8 | 0 | 4 |  |
| test.test_future_stmt | OK | 31 | 0 | 0 | 1 |  |
| test.test_importlib | ERROR | 1136 | 79 | 291 | 99 |  |
| test.test_tomllib | OK | 18 | 0 | 0 | 0 |  |
| test.test_unittest | ERROR | 438 | 118 | 123 | 49 |  |
| test.test_zipfile | ERROR | 386 | 9 | 1 | 111 |  |
| test.test_zoneinfo | OK | 24 | 0 | 0 | 1 |  |
| test.test_class | FAIL | 42 | 1 | 0 | 10 |  |
| test.test_argparse | ERROR | 1894 | 0 | 8 | 8 |  |
| test.test_getopt | OK | 10 | 0 | 0 | 1 |  |
| test.test_optparse | OK | 154 | 0 | 0 | 2 |  |
| test.test_runpy | ERROR | 40 | 0 | 3 | 8 |  |
| test.test_xmlrpc | OK | 94 | 0 | 0 | 9 |  |
| test.test_docxmlrpc | OK | 9 | 0 | 0 | 0 |  |
| test.test_timeout | SKIP | 14 | 0 | 0 | 14 |  |
| test.test_socketserver | SKIP | 0 | 0 | 0 | 0 | resource 'network' is not enabled |
| test.test_urllib2net | SKIP | 0 | 0 | 0 | 0 | resource 'network' is not enabled |
| test.test_urllibnet | SKIP | 0 | 0 | 0 | 0 | resource 'network' is not enabled |
| test.test_smtpnet | SKIP | 0 | 0 | 0 | 0 | resource 'network' is not enabled |
| test.test_codecmaps_cn | SKIP | 9 | 0 | 0 | 9 |  |
| test.test_codecmaps_hk | SKIP | 3 | 0 | 0 | 3 |  |
| test.test_codecmaps_jp | SKIP | 15 | 0 | 0 | 15 |  |
| test.test_codecmaps_kr | SKIP | 9 | 0 | 0 | 9 |  |
| test.test_httpservers | FAIL | 93 | 2 | 0 | 17 |  |
| test.test_wsgiref | OK | 45 | 0 | 0 | 1 |  |
| test.test_urllib2 | OK | 84 | 0 | 0 | 4 |  |
| test.test_pyexpat | OK | 81 | 0 | 0 | 16 |  |
| test.test_array | OK | 892 | 0 | 0 | 59 |  |
| test.test_poplib | OK | 71 | 0 | 0 | 0 |  |
| test.test_time | OK | 64 | 0 | 0 | 16 |  |
| test.test_pathlib | ERROR | 1369 | 0 | 3 | 422 |  |
| test.test_pydoc | ERROR | 121 | 16 | 7 | 17 |  |
| test.test_ordered_dict | ERROR | 299 | 2 | 4 | 162 |  |
| test.test_inspect | ERROR | 363 | 33 | 9 | 48 |  |

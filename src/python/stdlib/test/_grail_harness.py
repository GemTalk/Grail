# GRAIL: in-process scoring helper for the CPython regression-test
# harness.  Deliberately dunder-free at module level so it is not itself
# discovered as a test module, and named with a leading underscore so it
# is skipped by any package-level discovery.
#
# score(mod) discovers every unittest.TestCase subclass defined in the
# given module object (via the native unittest loader, which already
# guards Grail's uncatchable issubclass-on-non-class error) and runs
# them, returning a plain 4-tuple of counts:
#
#     (testsRun, failures, errors, skipped)
#
# The driver (scripts/run_one_cpython_module.gs) imports the module
# under its REAL dotted name -- not as __main__ -- so a trailing
# `if __name__ == "__main__": unittest.main()` does not fire, and then
# calls score() to get the numbers.

import unittest


def score(mod):
    suite = unittest.defaultTestLoader.loadTestsFromModule(mod)
    result = unittest.TestResult()
    suite.run(result)
    return (result.testsRun,
            len(result.failures),
            len(result.errors),
            len(result.skipped))


def cases(mod):
    # Flattened list of the module's individual TestCase instances, for
    # per-test bisection from the Smalltalk side (an uncatchable
    # Smalltalk error escaping one test must not hide the tests after
    # it, so the loop-with-rescue lives in topaz, not here).
    suite = unittest.defaultTestLoader.loadTestsFromModule(mod)
    found = []
    def _flat(s):
        for t in s:
            if isinstance(t, unittest.TestCase):
                found.append(t)
            else:
                _flat(t)
    _flat(suite)
    return found


# The module fixture, run ONCE around the whole per-test loop.
#
# The class fixture below is re-run per test, because the loop is handed one
# TestCase at a time and has no cheap way to see a class boundary.  The module
# fixture is not, and does not need to be: one topaz session scores exactly one
# module, so "once per session" IS "once per module" -- which is both what
# CPython does and the only affordable reading for a fixture that rebuilds the
# world (test.test_xml_etree's re-imports ElementTree and its parser).
#
# Held in a one-element list rather than rebound with ``global'' so the two
# functions and run_one share it without depending on that statement.
_module_setup_error = ['']

# A fixture that raises unittest.SkipTest -- ResourceDenied is one: a
# resource the run did not enable -- is not a fixture that failed.  CPython's
# suite counts it as a skip and runs none of the tests it covers
# (unittest/suite.py _handleModuleFixture, _handleClassSetUp), so the module's
# here are skipped likewise, where they used to run without their fixture and
# error on what it would have made (test_largefile, test_robotparser).
_module_skipped = [False]
_module_skip_reason = ['']

# Why the test run_one ran last was skipped: one line for each entry of the
# skipped count it answered, which the runner prints as GRAIL_SKIP lines and
# scripts/cpython_skip_reasons.py counts.  A skip nobody can explain looks the
# same on the board as one that is right.
_skip_reasons = []


def skip_reasons():
    return list(_skip_reasons)


def setup_module(mod):
    # Answers '' or a one-line description of the failure.  run_one appends it
    # to the detail of any test that then goes wrong, so a module whose fixture
    # could not run says so -- instead of reporting N unrelated AttributeErrors
    # naming objects the fixture was supposed to have created.
    _module_setup_error[0] = ''
    _module_skipped[0] = False
    _module_skip_reason[0] = ''
    fixture = getattr(mod, 'setUpModule', None)
    if fixture is None:
        return ''
    try:
        fixture()
    except unittest.SkipTest as e:
        _module_skipped[0] = True
        _module_skip_reason[0] = _first_line(e)
    except Exception as e:
        _module_setup_error[0] = type(e).__name__ + ': ' + str(e)
    return _module_setup_error[0]


def teardown_module(mod):
    # tearDownModule is skipped when setUpModule failed -- as CPython skips it,
    # since there is nothing to tear down -- but the cleanups are drained
    # either way, because a half-finished fixture may already have registered
    # some.
    if not (_module_setup_error[0] or _module_skipped[0]):
        fixture = getattr(mod, 'tearDownModule', None)
        if fixture is not None:
            try:
                fixture()
            except Exception:
                pass
    try:
        unittest.doModuleCleanups()
    except Exception:
        pass
    return ''


def _first_line(err):
    try:
        text = str(err)
    except Exception:
        return ''
    lines = [ln for ln in text.splitlines() if ln.strip()]
    line = lines[-1][:200] if lines else ''
    # A lone surrogate (a message quoting '\udcfe') cannot become a String
    # on the Smalltalk side, and run_one_cpython_module.gs dropped the whole
    # detail: the test was counted, and nothing said which it was.
    return line.encode('utf-8', 'backslashreplace').decode('utf-8')


def detail_full(tc):
    # Diagnostic helper (not used by the scoreboard): run one TestCase and
    # return the FULL failure/error/skip text, so a Smalltalk-side probe
    # can see every line self.fail() emitted, not just the last one.
    result = unittest.TestResult()
    tc.run(result)
    parts = []
    for _t, txt in result.errors:
        parts.append('E:\n' + str(txt))
    for _t, txt in result.failures:
        parts.append('F:\n' + str(txt))
    for _t, txt in result.skipped:
        parts.append('S: ' + str(txt))
    return '\n'.join(parts) if parts else 'PASS'


def _drain_class_cleanups(cls):
    # Run what the class registered with addClassCleanup, swallowing what a
    # cleanup raises.  tearDownClass alone is only half the fixture:
    # test.test_gettext registers its ``rmtree(LOCALEDIR)'' as a CLASS
    # CLEANUP, so without this the per-test loop left an ``xx/'' locale tree
    # behind in the checkout -- once per class, never removed.
    cleanups = getattr(cls, 'doClassCleanups', None)
    if cleanups is not None:
        try:
            cleanups()
        except Exception:
            pass


def run_one(tc):
    # Run a single TestCase; returns (failures, errors, skipped, detail)
    # where detail is a one-line summary of the first failure/error --
    # the shell-side scoreboard buckets these to find shared root
    # causes across a module's tail.
    _skip_reasons[:] = []
    if _module_skipped[0]:
        _skip_reasons.append(_module_skip_reason[0])
        return (0, 0, 1, '')
    result = unittest.TestResult()
    # Fire class fixtures around the single test.  The per-test bisection
    # loop (topaz-side) hands us individual TestCase instances, and a bare
    # ``tc.run()`` does NOT invoke setUpClass/tearDownClass -- those are the
    # TestSuite's job -- so a test relying on class-level setup (e.g.
    # ``cls.obj = cls.cls()`` in a shared mixin) saw an unset attribute.
    # Resilient by design: if setUpClass raises (a fixture that Grail can't
    # satisfy), fall back to the bare run so one broken class fixture does
    # not tank the tests that pass without it -- preserving the prior
    # per-test behaviour exactly where setUpClass was absent or trivial.
    cls = type(tc)
    did_setup = False
    setup_err = ''
    setup = getattr(cls, 'setUpClass', None)
    if setup is not None:
        try:
            setup()
            did_setup = True
        except unittest.SkipTest as e:
            # Skipped, not failed: see _module_skipped.  tearDownClass is not
            # run, as CPython does not run it after a setUpClass that raised;
            # the class cleanups are, as below.
            _drain_class_cleanups(cls)
            _skip_reasons.append(_first_line(e))
            return (0, 0, 1, '')
        except Exception as e:
            # Keep the message.  Swallowing it outright is the resilient
            # behaviour we want -- one unsatisfiable class fixture must not
            # tank the tests that pass without it -- but swallowing it
            # SILENTLY made a broken fixture indistinguishable from an absent
            # one.  test.test_gettext writes its .mo catalogs in setUpClass;
            # when that raised, 21 tests reported a bare FileNotFoundError
            # naming a file whose absence had nothing to do with the test.
            did_setup = False
            setup_err = type(e).__name__ + ': ' + str(e)
            # Tear down what setUpClass built before it raised, as CPython's
            # TestSuite._handleClassSetUp does (doClassCleanups after a
            # failed setUpClass), BEFORE the bare run below.  Otherwise the
            # test runs against a half-built fixture: test_robotparser's
            # setUpClass bound and listened on a server socket, registered
            # its server_close, then raised before the server thread
            # started, and the bare test's urlopen connected to that socket
            # and waited for a response nobody would write -- the module
            # timed out at 600 s instead of scoring five errors (#2825).
            _drain_class_cleanups(cls)
    try:
        # ``tc(result)'', as CPython's own TestSuite runs a case -- through
        # TestCase.__call__, which exists here to support exactly that.
        #
        # THIS WAS ``tc.run(result)'' UNTIL 2026-09-06, to save one frame.
        # Grail's recursion limit is PHYSICAL stack exhaustion (AlmostOutOfStack,
        # converted by ___recursionGuard___) rather than CPython's counter, so
        # the depth available to Python is whatever the gem has left, and on
        # 2026-08-19 the extra frame was measured to cost test_richcmp's
        # MiscTest.test_recursion (OK -> ERROR) while gaining test_traceback's
        # TestStack.test_extract_stack_limit the fifth frame it asserts on.
        # One real recursion test was not worth one frame-count assertion.
        #
        # THAT TRADE NO LONGER EXISTS, and the reason is dated: PR #800 (merged
        # 2026-09-02) doubled achievable method recursion depth under the suite's
        # settings, 1212 -> 2599, two weeks after the measurement above.
        # Re-measured 2026-09-06 as a full-corpus A/B, control and treatment one
        # after the other on the same machine: across all 102 modules the ONLY
        # row that moves is test.test_traceback, FAIL/2 -> FAIL/1.  test_richcmp
        # stays OK (4 runs), and no module that exhausts the stack -- test_copy
        # is the one that does it twice -- changes at all.
        #
        # Re-run that A/B before shrinking the stack budget again: this frame is
        # free at 2599 and was not at 1212.  Making the recursion limit
        # counter-based would remove the question permanently.
        tc(result)
    finally:
        if did_setup:
            teardown = getattr(cls, 'tearDownClass', None)
            if teardown is not None:
                try:
                    teardown()
                except Exception:
                    pass
            _drain_class_cleanups(cls)
    detail = ''
    if result.errors:
        detail = 'E: ' + _first_line(result.errors[0][1])
    elif result.failures:
        detail = 'F: ' + _first_line(result.failures[0][1])
    # Only annotate a test that actually went wrong: a class whose fixture
    # failed but whose tests pass anyway needs no noise.
    if setup_err and detail:
        detail = detail + ' [setUpClass failed: ' + setup_err[:120] + ']'
    if _module_setup_error[0] and detail:
        detail = (detail + ' [setUpModule failed: '
                  + _module_setup_error[0][:120] + ']')
    # ONE TEST, ONE VERDICT: an error if anything in it errored, else a
    # failure if anything failed.  A TestResult can hold several entries for
    # one test -- one per failing subTest, and a tearDown or cleanup error
    # beside the test's own -- and the board's failed and errors columns are
    # counts of TESTS, beside its tests column.  Counting entries made a row
    # move when only the bookkeeping did: CPython's unittest records every
    # failing subTest where Grail's stopped at the first, which read as six
    # new failures in test_pydoc with the same tests failing.
    nerr = 1 if result.errors else 0
    nfail = 1 if result.failures and not result.errors else 0
    for _test, reason in result.skipped:
        _skip_reasons.append(_first_line(reason))
    return (nfail, nerr, len(result.skipped), detail)

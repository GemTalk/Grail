"""GRAIL: unittest.case -- where TestCase and the rest of Grail's unittest live.

CPython defines TestCase in unittest/case.py and the package re-exports it.
Grail's unittest was one module, unittest/__init__.py, so every frame of
TestCase's said its module was 'unittest' where CPython's say 'unittest.case':
``sys._getframemodulename(1)'' in a test method -- the frame that called it --
answered 'unittest' (test_sys test_getframemodulename).  The body now lives
here and the package re-exports it, as CPython's does.

This is also the seam test.test_warnings uses to redirect unittest's warnings:

    self.old_unittest_module = unittest.case.warnings
    unittest.case.warnings = self.module

which is why ``warnings'' is imported at module level below.  A reassignment
does not redirect Grail's assertion contexts: _AssertWarnsContext drives
Grail's own recording protocol (``warnings._grail_start_recording''), and that
call has to be made on an import-bound NAME -- reaching a module method through
a stored attribute trips Grail's unary-getter protocol, which turns the send
into an attribute read answering None and then calls it -- so the contexts
import ``warnings'' directly and always use Grail's.  That leaves the
PyWarnTests half of test_warnings exercising Grail's warnings rather than the
vendored _py_warnings; those tests fail on ``_grail_start_recording'' either
way, so honouring the swap would change which error they report.
"""

# GRAIL unittest - the commonly used core of CPython's unittest as a
# single module: TestCase with the standard assertion set, TestSuite,
# TestLoader, TestResult, TextTestRunner, and main(module=...).
# Deviations from CPython, kept deliberately small for V1:
#   * unittest.mock is not provided;
#   * main() requires an explicit module argument (no __main__
#     introspection) and does not parse argv;
#   * subTest() runs its body inline; the first failing subTest fails
#     the whole test immediately (CPython records it and continues);
#   * assertWarns works by installing an 'error' warnings filter for
#     the expected category and resets ALL filters on exit;
#   * a TestResult keeps "ExceptionName: message" for each error where
#     CPython keeps the formatted traceback -- though add* is handed the
#     exc_info triple, as in CPython (see _exc_info).

# Three sys.modules reads were already here -- TestCase's __file__ lookup and
# the setUpModule/tearDownModule fixture walk -- with nothing importing sys, so
# each would have raised NameError on the path that reaches it.  main()'s
# sys.exit is what finally ran into it.
import functools
import sys
import types
import warnings

# CPython's marker, read from a frame's globals by whoever trims a test's
# traceback to the test's own frames -- pytest's unittest plugin does, and
# without it every failure's report also showed the assertEqual / _failWith
# frames inside this module.
__unittest = True

__all__ = ["TestCase", "TestSuite", "TestLoader", "TestResult",
           "TextTestRunner", "SkipTest", "main", "defaultTestLoader",
           "skip", "skipIf", "skipUnless", "expectedFailure",
           "addModuleCleanup", "enterModuleContext",
           "doModuleCleanups"]


class SkipTest(Exception):
    pass


# Text CPython substitutes for a diff longer than maxDiff.  Module-level, as it
# is in CPython's unittest.case, so the wording is in one place.
DIFF_OMITTED = ('\nDiff is %s characters long. '
                'Set self.maxDiff to None to see it.')


def _describe_exception(e):
    return type(e).__name__ + ": " + str(e)


def _exc_info(e):
    # What a TestResult's addError / addFailure / addExpectedFailure is handed,
    # as in CPython: the (type, value, traceback) triple, not a description.
    # A result class that formats the error itself reads all three -- pytest's
    # unittest plugin builds its report from the traceback, and was handed a
    # string, which it took for a sequence of traceback entries: every failing
    # unittest-style test under pytest ended the run with an INTERNALERROR
    # ('str' object has no attribute 'frame').
    return (type(e), e, e.__traceback__)


# ---- module cleanups, the companions of setUpModule ------------------------
#
# Module-level functions holding one module-level list, exactly as CPython has
# them, and for a reason rather than by imitation: addModuleCleanup is called
# from setUpModule, which is a plain function in the test module and owns no
# object to hang a list on.  The class-level pair live on the class because
# setUpClass has one.

_module_cleanups = []


def addModuleCleanup(function, *args, **kwargs):
    _module_cleanups.append((function, args, kwargs))


def enterModuleContext(cm):
    # TestCase.enterContext one scope out.  The dunders are looked up on the
    # TYPE for the same reason they are there: under Grail an instance
    # attribute read of a zero-arg dunder auto-invokes it, so cm.__enter__()
    # would call the RESULT of __enter__.
    cls = type(cm)
    enter = getattr(cls, '__enter__')
    exit_ = getattr(cls, '__exit__')
    entered = enter(cm)
    addModuleCleanup(exit_, cm, None, None, None)
    return entered


def doModuleCleanups():
    # Every cleanup runs even if an earlier one raised; the first exception is
    # then re-raised and the rest are dropped, which is what CPython does and
    # says so in a comment of its own.
    exceptions = []
    while len(_module_cleanups) > 0:
        entry = _module_cleanups.pop()
        try:
            entry[0](*entry[1], **entry[2])
        except Exception as e:
            exceptions.append(e)
    if len(exceptions) > 0:
        raise exceptions[0]


# ---- skip decorators: CPython 3.14.8's ----------------------------------
# A skipped FUNCTION is replaced by a wrapper that raises SkipTest, so a skip
# decorator on a helper a test calls (test_runpy's ``@requires_subprocess()
# def assertSigInt``) skips the calling test, and a bare ``@unittest.skip``
# skips.  Grail's used to set the two markers and return the function: the
# helper then ran, and a bare ``@skip`` replaced the test with ``decorator``,
# which a run called and counted as a pass.

def _id(obj):
    return obj


def skip(reason):
    """
    Unconditionally skip a test.
    """
    def decorator(test_item):
        if not isinstance(test_item, type):
            @functools.wraps(test_item)
            def skip_wrapper(*args, **kwargs):
                raise SkipTest(reason)
            test_item = skip_wrapper

        test_item.__unittest_skip__ = True
        test_item.__unittest_skip_why__ = reason
        return test_item
    if isinstance(reason, types.FunctionType):
        test_item = reason
        reason = ''
        return decorator(test_item)
    return decorator


def skipIf(condition, reason):
    """
    Skip a test if the condition is true.
    """
    if condition:
        return skip(reason)
    return _id


def skipUnless(condition, reason):
    """
    Skip a test unless the condition is true.
    """
    if not condition:
        return skip(reason)
    return _id


def expectedFailure(test_item):
    test_item.__unittest_expecting_failure__ = True
    return test_item


# ---- result ------------------------------------------------------------

class TestResult:
    # CPython defines TestResult in unittest.result and its repr names it
    # there; unittest/result.py re-exports this class so the name resolves.
    __module__ = 'unittest.result'

    def __init__(self):
        self.testsRun = 0
        self.errors = []
        self.failures = []
        self.skipped = []
        self.expectedFailures = []
        self.unexpectedSuccesses = []
        self.shouldStop = False

    def startTest(self, test):
        self.testsRun = self.testsRun + 1

    def stopTest(self, test):
        return None

    def startTestRun(self):
        return None

    def stopTestRun(self):
        return None

    def addSuccess(self, test):
        return None

    # err is an exc_info triple (see _exc_info) or, from a setUpClass or
    # setUpModule that failed, a description already.  What the lists keep is
    # the description either way, as CPython keeps a formatted string.
    def _exc_info_to_string(self, err, test):
        if isinstance(err, tuple) and len(err) == 3:
            return _describe_exception(err[1])
        return err

    def addError(self, test, err):
        self.errors.append((test, self._exc_info_to_string(err, test)))

    def addFailure(self, test, err):
        self.failures.append((test, self._exc_info_to_string(err, test)))

    def addSkip(self, test, reason):
        self.skipped.append((test, reason))

    def addExpectedFailure(self, test, err):
        self.expectedFailures.append((test, self._exc_info_to_string(err, test)))

    def addUnexpectedSuccess(self, test):
        self.unexpectedSuccesses.append(test)

    def wasSuccessful(self):
        # An UNEXPECTED SUCCESS counts against the run, as it does in CPython: a
        # test the author marked as known-broken and which now passes is a claim
        # that has gone stale, and saying nothing about it is how the marker
        # outlives the bug.
        return (len(self.errors) == 0 and len(self.failures) == 0
                and len(self.unexpectedSuccesses) == 0)

    def stop(self):
        self.shouldStop = True

    def __repr__(self):
        # CPython's: the class's dotted home, so a TextTestRunner's result reads
        # ``<unittest.runner.TextTestResult run=2 errors=0 failures=0>''
        # (test_statistics' assertApproxEqual doctest checks exactly that).
        cls = type(self)
        return "<%s.%s run=%i errors=%i failures=%i>" % (
            cls.__module__, cls.__qualname__, self.testsRun,
            len(self.errors), len(self.failures))


# ---- assertRaises context manager ---------------------------------------

class _AssertRaisesContext:
    def __init__(self, expected, expected_regex=None):
        self.expected = expected
        self.expected_regex = expected_regex
        self.exception = None

    def _expected_name(self):
        if isinstance(self.expected, tuple):
            names = []
            for e in self.expected:
                names.append(e.__name__)
            return "(" + ", ".join(names) + ")"
        return self.expected.__name__

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc_value, tb):
        if exc_type is None:
            raise AssertionError(self._expected_name() + " not raised")
        if not issubclass(exc_type, self.expected):
            return False
        self.exception = exc_value
        if self.expected_regex is not None:
            import re
            if re.search(self.expected_regex, str(exc_value)) is None:
                raise AssertionError(
                    "'" + self.expected_regex + "' does not match '"
                    + str(exc_value) + "'")
        return True

    # CPython's (Lib/unittest/case.py:289).
    __class_getitem__ = classmethod(__import__('types').GenericAlias)


# ---- subTest context manager ---------------------------------------------

class _SubTest:
    # Minimal subTest: the body runs inline and a FAILURE is not swallowed, so
    # the first failing subTest fails the enclosing test right away (CPython
    # would record it, continue, and report each params set).
    #
    # A SKIP is swallowed, as CPython's testPartExecutor does: it is recorded
    # against this subtest and the method carries on with the next one.  It
    # used to escape like a failure, so one skipped subtest silently took
    # every LATER subtest with it -- they never ran, and the test still
    # scored as a pass.  test_urlparse's test_attributes_bad_port skips its
    # bytes variant of one port and has more ports after it.
    def __init__(self, test_case, msg, params):
        self.test_case = test_case
        self._msg = msg
        self.params = params

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc_value, tb):
        if exc_type is None or not issubclass(exc_type, SkipTest):
            return False
        result = getattr(self.test_case, '_grail_subtest_result', None)
        if result is None:
            return False     # outside run() (debug()): let it propagate
        result.addSkip(self, str(exc_value))
        self.test_case._grail_subtest_skipped = True
        return True

    # CPython's _SubTest naming, so a skip line identifies the subtest.
    def _subDescription(self):
        parts = []
        if self._msg is not None:
            parts.append("[{}]".format(self._msg))
        if self.params:
            parts.append("({})".format(', '.join(
                "{}={!r}".format(k, v) for (k, v) in self.params.items())))
        return " ".join(parts) or '(<subtest>)'

    def id(self):
        return "{} {}".format(self.test_case.id(), self._subDescription())

    def shortDescription(self):
        return self.test_case.shortDescription()

    def __str__(self):
        return "{} {}".format(self.test_case, self._subDescription())



# ---- assertWarns context manager ------------------------------------------

class _AssertWarnsContext:
    # Grail's warnings module RECORDS warnings while a context is active
    # (warnings._grail_start_recording): warn() appends a WarningMessage to a
    # buffer and returns instead of raising, so code after the warn() call in
    # the with-block still runs -- matching CPython, which records warnings
    # rather than raising them.  __exit__ then inspects the buffer.  The
    # buffer is a STACK, so an assertWarns nested inside a
    # catch_warnings(record=True) does not steal the outer context's records.
    # (The earlier implementation installed an 'error' filter and caught the
    # raise, which aborted any statement in the block that triggered a
    # warning -- e.g. ``p = re.compile(...)'' left p unbound.)
    def __init__(self, expected, expected_regex=None):
        self.expected = expected
        self.expected_regex = expected_regex
        self.warning = None
        # Both come from the warning RECORD in __exit__, as CPython's do.
        # The filename TestCase.assertWarns stamps from the test's module is
        # kept as the fallback for the one case the record cannot answer: a
        # warning raised inside a function built by exec(), whose frame reports
        # no globals in Grail, so warn()'s stacklevel walk stops early and
        # blames the generated code.  ``<grail>'' is that frame's filename.
        # gettext's c2py plural functions are the live example; see
        # docs/Issues.md.
        self.filename = "<unknown>"
        self.lineno = 0

    def __enter__(self):
        # CPython's implementation, and for its reason: catch_warnings(record=True)
        # is the PUBLIC recording API, so this works against WHICHEVER warnings
        # module the name resolves to -- including the vendored _py_warnings that
        # test.test_warnings swaps into sys.modules to drive both implementations
        # through the same code.
        #
        # This used to drive Grail's private _grail_* recording protocol, which
        # the swapped module does not have: assertWarns then errored on the
        # missing selector, and every DeprecatedTests case died in setUp.
        #
        # resetwarnings() then simplefilter("always") is CPython's too: the
        # assertion is about whether the code warns, not about whatever filters
        # happen to be installed around it.  catch_warnings restores both the
        # filter list and -- in Grail -- the dedupe table on the way out.
        #
        # The manager and its list are kept under CPython's PUBLIC names,
        # ``warnings_manager'' and ``warnings'': a test reads the records
        # off the context -- ``len(cm.warnings) == 1'' in test_fstring's
        # test_fstring_backslash_before_double_bracket_warns_once -- and
        # found no attribute under the private names they had here.
        import warnings
        self.warnings_manager = warnings.catch_warnings(record=True)
        self.warnings = self.warnings_manager.__enter__()
        warnings.resetwarnings()
        warnings.simplefilter('always')
        return self

    def __exit__(self, exc_type, exc_value, tb):
        # Exit FIRST and read the live list after, in CPython's order.  The
        # exit can itself add a record: a coroutine dropped undriven in the
        # block warns as the capture closes (PythonCoroutine class >>
        # ___closeCapture___:), where CPython warned at the drop.
        self.warnings_manager.__exit__(exc_type, exc_value, tb)
        recorded = list(self.warnings or [])
        if exc_type is not None:
            # A real exception escaped the block -- let it propagate.
            return False
        category_matched = False
        for rec in recorded:
            # WarningMessage records, matching CPython's catch_warnings(record=True):
            # .message is the Warning INSTANCE, so str() of it is the text.
            message = rec.message
            category = rec.category
            if issubclass(category, self.expected):
                category_matched = True
                if self.expected_regex is not None:
                    import re
                    if re.search(self.expected_regex, str(message)) is None:
                        continue
                # FROM THE RECORD, which is where CPython gets them.  This was
                # tried once before and reverted, with the note "+4 in
                # test_gettext, -5 in test_re"; re-measured on 2026-09-02 it is
                # +4 and -0, the test_re half having been fixed by the frame and
                # traceback work that landed since.  A stale measurement is
                # worse than none: it had made the right change look wrong.
                #
                # The stamped filename below survives as the FALLBACK, for a
                # record whose own filename Grail could not resolve -- see
                # __init__.
                # BOTH or NEITHER.  A record whose filename is ``<grail>''
                # came from a frame Grail could not resolve, and its lineno is
                # a line of that generated code -- so taking the lineno while
                # falling back on the filename would report a position that
                # belongs to neither file.  Leaving both alone keeps the
                # stamped filename and the 0 that says ``no line''.
                self.warning = message
                if rec.filename and rec.filename != '<grail>':
                    self.filename = rec.filename
                    self.lineno = rec.lineno
                return None
        if category_matched and self.expected_regex is not None:
            raise AssertionError(
                "'" + self.expected_regex
                + "' does not match any triggered warning")
        raise AssertionError(self.expected.__name__ + " not triggered")


class _AssertNotWarnsContext(_AssertWarnsContext):
    # The opposite of _AssertWarnsContext: fails if the expected category
    # WAS recorded.  Reuses __enter__ (same recording setup) and just
    # inverts __exit__'s pass/fail condition.
    def __exit__(self, exc_type, exc_value, tb):
        # Exit FIRST and read the live list after, in CPython's order.  The
        # exit can itself add a record: a coroutine dropped undriven in the
        # block warns as the capture closes (PythonCoroutine class >>
        # ___closeCapture___:), where CPython warned at the drop.
        self.warnings_manager.__exit__(exc_type, exc_value, tb)
        recorded = list(self.warnings or [])
        if exc_type is not None:
            return False
        for rec in recorded:
            category = rec.category
            if issubclass(category, self.expected):
                raise AssertionError(self.expected.__name__ + " triggered")
        return None


# ---- TestCase -------------------------------------------------------------


def strclass(cls):
    # CPython's unittest.case.strclass, verbatim.  This shim used to render a
    # TestCase with a bare ``type(self).__name__``, which drops the module: an
    # id() read "TracebackCases.test_caret" where CPython says
    # "test.test_traceback.TracebackCases.test_caret", and a repr() rendered
    # inside a captured-locals traceback disagreed with CPython on exactly that
    # prefix (test_traceback's TestColorizedTraceback).
    return "%s.%s" % (cls.__module__, cls.__qualname__)


class TestCase:
    failureException = AssertionError

    # CPython's three tuning knobs, as CLASS attributes with CPython's values.
    #
    # Every use in the vendored corpus is an ASSIGNMENT -- ``self.maxDiff =
    # None'' in setUp (six modules) or ``maxDiff = None'' in a class body (three)
    # -- and those already worked without a class default, because an instance
    # attribute needs none.  What raised AttributeError was a READ through the
    # class: ``SomeTestCase.maxDiff'' where CPython answers 640.  So these fix a
    # gap the corpus does not currently exercise; they are here because the
    # attributes are part of TestCase's surface, not because a test moved.
    longMessage = True
    maxDiff = 80 * 8
    _diffThreshold = 2 ** 16

    def __init__(self, methodName="runTest"):
        self._testMethodName = methodName
        self._cleanups = []
        # addTypeEqualityFunc's registry, as CPython's TestCase keeps it.
        # CPython also pre-registers comparators for dict, list, tuple, set,
        # frozenset and str; those are NOT here, so assertEqual on built-in
        # types keeps Grail's message.  Only a type a test registers itself
        # -- test_email registers email.message.Message -- is dispatched.
        self._type_equality_funcs = {}

    @classmethod
    def setUpClass(cls):
        return None

    @classmethod
    def tearDownClass(cls):
        return None

    def setUp(self):
        return None

    def tearDown(self):
        return None

    def id(self):
        return "%s.%s" % (strclass(self.__class__), self._testMethodName)

    def shortDescription(self):
        return None

    def __str__(self):
        return "%s (%s.%s)" % (self._testMethodName,
                               strclass(self.__class__),
                               self._testMethodName)

    def __repr__(self):
        return "<%s testMethod=%s>" % (strclass(self.__class__),
                                       self._testMethodName)

    def countTestCases(self):
        return 1

    def skipTest(self, reason):
        raise SkipTest(reason)

    def subTest(self, msg=None, **params):
        return _SubTest(self, msg, params)

    def addCleanup(self, function, *args, **kwargs):
        self._cleanups.append((function, args, kwargs))

    # Where doCleanups records a failing cleanup while run() is running the
    # test -- CPython's self._outcome.  None outside run().
    _grail_cleanup_problems = None

    def doCleanups(self):
        """Execute all cleanup functions. Normally called for you after
        tearDown."""
        # Every cleanup runs, newest first, even when one raises: as in
        # CPython, each runs under its own testPartExecutor, which records a
        # SkipTest as a skip, a failureException as a failure and anything
        # else as an error, and goes on to the next.  Grail's stopped at the
        # first, so the older cleanups -- often the ones undoing an early
        # change to sys.path or sys.modules -- never ran.  Inside run() the
        # failures are kept for run() to report; called directly they are
        # dropped, as CPython's are, and the answer says whether there were
        # any.
        problems = self._grail_cleanup_problems
        if problems is None:
            problems = []
        before = len(problems)
        while self._cleanups:
            function, args, kwargs = self._cleanups.pop()
            try:
                self._callCleanup(function, *args, **kwargs)
            except SkipTest as e:
                problems.append(("skip", str(e)))
            except self.failureException as e:
                problems.append(("failure", _exc_info(e)))
            except Exception as e:
                problems.append(("error", _exc_info(e)))
        return len(problems) == before

    def _grail_run_cleanups(self):
        # doCleanups, called the way CPython's run() calls it, answering the
        # failures as ('skip' | 'failure' | 'error', message) in the order
        # they happened.  It goes through self.doCleanups so that an override
        # still runs; one that raises is reported as an error, as Grail's
        # run() always has.
        self._grail_cleanup_problems = []
        try:
            self.doCleanups()
        except Exception as e:
            self._grail_cleanup_problems.append(("error", _exc_info(e)))
        problems = self._grail_cleanup_problems
        self._grail_cleanup_problems = None
        return problems

    def _grail_report_cleanup_problems(self, result, problems):
        for kind, message in problems:
            if kind == "skip":
                result.addSkip(self, message)
            elif kind == "failure":
                result.addFailure(self, message)
            else:
                result.addError(self, message)

    def _cleanupsAfterFailedSetUp(self, result):
        # CPython runs the cleanups a setUp registered even when that setUp
        # then fails or skips: tearDown is not called, but "any cleanup
        # functions added will still be called".  Grail returned without them,
        # so whatever setUp had already entered -- a directory added to
        # sys.path, an isolated sys.modules, a changed working directory --
        # stayed in force for every later test in the session.
        self._grail_report_cleanup_problems(result, self._grail_run_cleanups())

    # ---- the four call hooks, plus __call__ -------------------------------
    #
    # CPython routes setUp, the test method, tearDown and each cleanup through
    # these rather than calling them directly, and they are a documented
    # extension point: IsolatedAsyncioTestCase overrides all four to drive a
    # coroutine, which is why they take the callable rather than looking it up.
    # Grail called each one inline, so a subclass had nothing to override.
    #
    # They also restore two frames that CPython's stack has and Grail's did not.
    # That is a side effect and not the reason they are here -- padding a stack to
    # satisfy an assertion would be worthless -- but it is the reason the gap was
    # noticed: TestStack.test_extract_stack_limit asks for 5 frames from inside a
    # test method and Grail could only offer 3, because run() called the method
    # directly and TestSuite called run() directly.  The walk itself was never
    # wrong; a controlled chain of 5 nested Python calls reports exactly 5.

    def _callSetUp(self):
        self.setUp()

    def _callTestMethod(self, method):
        result = method()
        if result is not None:
            import inspect
            import warnings
            msg = (
                'It is deprecated to return a value that is not None '
                'from a test case (%r returned %r)'
                % (method, type(result).__name__)
            )
            if inspect.iscoroutine(result):
                msg += ('. Maybe you forgot to use IsolatedAsyncioTestCase as '
                        'the base class?')
            warnings.warn(msg, DeprecationWarning, stacklevel=3)

    def _callTearDown(self):
        self.tearDown()

    def _callCleanup(self, function, *args, **kwargs):
        function(*args, **kwargs)

    def __call__(self, *args, **kwds):
        """CPython's TestSuite invokes a test as ``test(result)``, not
        ``test.run(result)``, and this is what makes that spelling work."""
        return self.run(*args, **kwds)

    # Class-level cleanups, the companion of setUpClass.  Stored on the CLASS,
    # not the instance, and drained once the last test of that class has run.
    #
    # The list is created HERE, lazily, rather than by whoever ran setUpClass.
    # Depending on the caller to seed it is what broke first: the CPython
    # harness (test/_grail_harness.py) invokes setUpClass itself, around each
    # individual test, so a list seeded only by TestSuite left addClassCleanup
    # raising AttributeError -- inside a setUpClass whose exception the harness
    # deliberately swallows.  Lazy init makes the two entry points independent.
    #
    # Set on ``cls'', never mutated through a base: a subclass that inherits
    # the attribute would otherwise append into its parent's list.
    @classmethod
    def addClassCleanup(cls, function, *args, **kwargs):
        if cls.__dict__.get("_class_cleanups") is None:
            cls._class_cleanups = []
        cls._class_cleanups.append((function, args, kwargs))

    @classmethod
    def enterClassContext(cls, cm):
        # Same as enterContext, but class-wide: cm's __exit__ runs with the
        # class cleanups, after tearDownClass (CPython 3.11+).  test_hmac's
        # pure-Python HMAC classes patch hmac.HMAC through it in setUpClass.
        ctype = type(cm)
        enter = getattr(ctype, '__enter__')
        exit_ = getattr(ctype, '__exit__')
        result = enter(cm)
        cls.addClassCleanup(exit_, cm, None, None, None)
        return result

    @classmethod
    def doClassCleanups(cls):
        # __dict__, not getattr: an inherited list belongs to the base class
        # and is that class's to drain.
        entries = cls.__dict__.get("_class_cleanups")
        if entries is None:
            return
        while len(entries) > 0:
            entry = entries.pop()
            entry[0](*entry[1], **entry[2])

    def fail(self, msg=None):
        if msg is None:
            msg = "fail() called"
        raise AssertionError(msg)

    # -- message helper --

    def _formatMessage(self, msg, standardMsg):
        # STANDARD MESSAGE FIRST.  This read ``str(msg) + " : " + standardMsg'',
        # which is the two halves the wrong way round: CPython answers
        # ``1 != 3 : expected three'', Grail answered ``expected three : 1 != 3''.
        # Every assertion failure carrying an explicit message has been printing
        # backwards, which is invisible until you compare against CPython --
        # nothing fails, the diagnosis just reads inside out.
        #
        # ``msg or standardMsg'', not ``msg if msg is not None'': with
        # longMessage off CPython falls back to the standard message for an
        # explicit message that is merely FALSY (''), not just for None.
        if not self.longMessage:
            return msg or standardMsg
        if msg is None:
            return standardMsg
        return "%s : %s" % (standardMsg, msg)

    def _truncateMessage(self, message, diff):
        # The one consumer of maxDiff.  Nothing in Grail's unittest produces a
        # diff yet (no assertMultiLineEqual / assertDictEqual, and assertEqual
        # does not dispatch by type), so this has no in-tree caller -- it is here
        # so that maxDiff means what it says the moment one is added, rather than
        # being a number nothing reads.
        max_diff = self.maxDiff
        if max_diff is None or len(diff) <= max_diff:
            return message + diff
        return message + (DIFF_OMITTED % len(diff))

    def _failWith(self, msg, standardMsg):
        raise AssertionError(self._formatMessage(msg, standardMsg))

    # -- assertions --

    # CPython's TestCase.addTypeEqualityFunc (Lib/unittest/case.py): the
    # function assertEqual uses when both operands are exactly typeobj.
    def addTypeEqualityFunc(self, typeobj, function):
        funcs = getattr(self, '_type_equality_funcs', None)
        if funcs is None:
            funcs = self._type_equality_funcs = {}
        funcs[typeobj] = function

    def _getAssertEqualityFunc(self, first, second):
        if type(first) == type(second):
            funcs = getattr(self, '_type_equality_funcs', None) or {}
            asserter = funcs.get(type(first))
            if asserter is not None:
                if isinstance(asserter, str):
                    asserter = getattr(self, asserter)
                return asserter
        return None

    def assertEqual(self, first, second, msg=None):
        asserter = self._getAssertEqualityFunc(first, second)
        if asserter is not None:
            asserter(first, second, msg=msg)
            return
        if not (first == second):
            self._failWith(msg, repr(first) + " != " + repr(second))

    def assertNotEqual(self, first, second, msg=None):
        if first == second:
            self._failWith(msg, repr(first) + " == " + repr(second))

    def assertSequenceEqual(self, seq1, seq2, msg=None, seq_type=None):
        # Length- and element-wise sequence equality with an optional type
        # check (test_fractions' testLargeArithmetic uses assertTupleEqual).
        if seq_type is not None:
            if not isinstance(seq1, seq_type):
                self._failWith(msg, "First sequence is not a %s: %r"
                               % (getattr(seq_type, '__name__', seq_type), seq1))
            if not isinstance(seq2, seq_type):
                self._failWith(msg, "Second sequence is not a %s: %r"
                               % (getattr(seq_type, '__name__', seq_type), seq2))
        if len(seq1) != len(seq2):
            self._failWith(msg, repr(seq1) + " != " + repr(seq2))
        for i in range(len(seq1)):
            if not (seq1[i] == seq2[i]):
                self._failWith(msg, repr(seq1) + " != " + repr(seq2))

    def assertTupleEqual(self, tuple1, tuple2, msg=None):
        self.assertSequenceEqual(tuple1, tuple2, msg, seq_type=tuple)

    def assertListEqual(self, list1, list2, msg=None):
        self.assertSequenceEqual(list1, list2, msg, seq_type=list)

    def assertDictEqual(self, d1, d2, msg=None):
        # CPython's: both must be dicts, then plain equality.  (test_pickle's
        # buffer and persistent-id tests compare pickler memos with it.)
        self.assertIsInstance(d1, dict, 'First argument is not a dictionary')
        self.assertIsInstance(d2, dict, 'Second argument is not a dictionary')
        if d1 != d2:
            self._failWith(msg, repr(d1) + " != " + repr(d2))

    def assertSetEqual(self, set1, set2, msg=None):
        # Set-specific equality with a symmetric-difference failure message
        # (test_operator's test___all__).
        try:
            diff1 = set1 - set2
            diff2 = set2 - set1
        except TypeError as e:
            self._failWith(msg, "invalid set arguments: " + str(e))
            return
        if diff1 or diff2:
            lines = []
            if diff1:
                lines.append("Items in the first set but not the second:")
                for item in diff1:
                    lines.append(repr(item))
            if diff2:
                lines.append("Items in the second set but not the first:")
                for item in diff2:
                    lines.append(repr(item))
            self._failWith(msg, "\n".join(lines))

    def assertTrue(self, expr, msg=None):
        if not expr:
            self._failWith(msg, repr(expr) + " is not true")

    def assertFalse(self, expr, msg=None):
        if expr:
            self._failWith(msg, repr(expr) + " is not false")

    def assertIs(self, first, second, msg=None):
        if first is not second:
            self._failWith(msg, repr(first) + " is not " + repr(second))

    def assertIsNot(self, first, second, msg=None):
        if first is second:
            self._failWith(msg, "unexpectedly identical: " + repr(first))

    def assertIsNone(self, obj, msg=None):
        if obj is not None:
            self._failWith(msg, repr(obj) + " is not None")

    def assertIsNotNone(self, obj, msg=None):
        if obj is None:
            self._failWith(msg, "unexpectedly None")

    def assertIn(self, member, container, msg=None):
        if member not in container:
            self._failWith(msg, repr(member) + " not found in " + repr(container))

    def assertNotIn(self, member, container, msg=None):
        if member in container:
            self._failWith(msg, repr(member) + " unexpectedly found in " + repr(container))

    def assertStartsWith(self, s, prefix, msg=None):
        # Python 3.12 addition (test_set et al. use it).
        if not s.startswith(prefix):
            self._failWith(msg, repr(s) + " doesn't start with " + repr(prefix))

    def assertNotStartsWith(self, s, prefix, msg=None):
        if s.startswith(prefix):
            self._failWith(msg, repr(s) + " starts with " + repr(prefix))

    def assertEndsWith(self, s, suffix, msg=None):
        if not s.endswith(suffix):
            self._failWith(msg, repr(s) + " doesn't end with " + repr(suffix))

    def assertNotEndsWith(self, s, suffix, msg=None):
        if s.endswith(suffix):
            self._failWith(msg, repr(s) + " ends with " + repr(suffix))

    def assertHasAttr(self, obj, name, msg=None):
        # Python 3.14 addition (test_enum et al. use it).
        if not hasattr(obj, name):
            self._failWith(msg, repr(obj) + " has no attribute " + repr(name))

    def assertNotHasAttr(self, obj, name, msg=None):
        if hasattr(obj, name):
            self._failWith(msg, repr(obj) + " unexpectedly has attribute " + repr(name))

    def assertIsInstance(self, obj, cls, msg=None):
        if not isinstance(obj, cls):
            self._failWith(msg, repr(obj) + " is not an instance of " + repr(cls))

    def assertNotIsInstance(self, obj, cls, msg=None):
        if isinstance(obj, cls):
            self._failWith(msg, repr(obj) + " is an instance of " + repr(cls))

    def assertIsSubclass(self, cls, superclass, msg=None):
        if not issubclass(cls, superclass):
            self._failWith(msg, repr(cls) + " is not a subclass of " + repr(superclass))

    def assertNotIsSubclass(self, cls, superclass, msg=None):
        if issubclass(cls, superclass):
            self._failWith(msg, repr(cls) + " is a subclass of " + repr(superclass))

    def enterContext(self, cm):
        # Enter a context manager for the duration of the test; its
        # __exit__ runs during doCleanups (CPython 3.11+).  Look the
        # dunders up on the TYPE (CPython semantics) -- under Grail an
        # instance attribute read of a zero-arg dunder auto-invokes it,
        # so cm.__enter__() would call the RESULT of __enter__.
        cls = type(cm)
        enter = getattr(cls, '__enter__')
        exit_ = getattr(cls, '__exit__')
        result = enter(cm)
        self.addCleanup(exit_, cm, None, None, None)
        return result

    def assertGreater(self, a, b, msg=None):
        if not (a > b):
            self._failWith(msg, repr(a) + " not greater than " + repr(b))

    def assertGreaterEqual(self, a, b, msg=None):
        if not (a >= b):
            self._failWith(msg, repr(a) + " not greater than or equal to " + repr(b))

    def assertLess(self, a, b, msg=None):
        if not (a < b):
            self._failWith(msg, repr(a) + " not less than " + repr(b))

    def assertLessEqual(self, a, b, msg=None):
        if not (a <= b):
            self._failWith(msg, repr(a) + " not less than or equal to " + repr(b))

    def assertAlmostEqual(self, first, second, places=None, msg=None, delta=None):
        if delta is not None and places is not None:
            raise TypeError("specify delta or places, not both")
        # abs() (not `if diff < 0`) so complex operands work: |a-b| is the
        # magnitude, and complex has no ordering (test_fractions asserts
        # almost-equality of complex powers, e.g. against 3.375j).
        diff = abs(first - second)
        if delta is not None:
            if diff <= delta:
                return None
            self._failWith(msg, repr(first) + " != " + repr(second)
                           + " within " + repr(delta) + " delta")
        else:
            if places is None:
                places = 7
            if round(diff, places) == 0:
                return None
            self._failWith(msg, repr(first) + " != " + repr(second)
                           + " within " + str(places) + " places")

    # CPython's TestCase.assertCountEqual (Lib/unittest/case.py), with its
    # helpers from unittest.util.  This used to SORT both sides, so elements
    # that cannot be ordered -- ``(('a', 'b'), {})`` beside ``((1, 2), {})``
    # -- raised TypeError instead of comparing (test_sched
    # test_args_kwargs).  CPython counts with a Counter, and pairs by
    # equality alone when an element is unhashable.
    def assertCountEqual(self, first, second, msg=None):
        import collections
        from unittest.util import _count_diff_all_purpose, _count_diff_hashable
        first_seq, second_seq = list(first), list(second)
        try:
            first = collections.Counter(first_seq)
            second = collections.Counter(second_seq)
        except TypeError:
            # Handle case with unhashable elements
            differences = _count_diff_all_purpose(first_seq, second_seq)
        else:
            if first == second:
                return
            differences = _count_diff_hashable(first_seq, second_seq)

        if differences:
            standardMsg = 'Element counts were not equal:\n'
            lines = ['First has %d, Second has %d:  %r' % diff for diff in differences]
            diffMsg = '\n'.join(lines)
            standardMsg = self._truncateMessage(standardMsg, diffMsg)
            self._failWith(msg, standardMsg)

    # CPython's TestCase.assertMultiLineEqual (Lib/unittest/case.py): both
    # must be str, and a mismatch reports an ndiff of the lines.
    def assertMultiLineEqual(self, first, second, msg=None):
        """Assert that two multi-line strings are equal."""
        self.assertIsInstance(first, str, "First argument is not a string")
        self.assertIsInstance(second, str, "Second argument is not a string")

        if first != second:
            # Don't use difflib if the strings are too long
            if (len(first) > self._diffThreshold or
                len(second) > self._diffThreshold):
                self.assertEqual(first, second, msg)

            # Append \n to both strings if either is missing the \n.
            # This allows the final ndiff to show the \n difference. The
            # exception here is if the string is empty, in which case no
            # \n should be added
            first_presplit = first
            second_presplit = second
            if first and second:
                if first[-1] != '\n' or second[-1] != '\n':
                    first_presplit += '\n'
                    second_presplit += '\n'
            elif second and second[-1] != '\n':
                second_presplit += '\n'
            elif first and first[-1] != '\n':
                first_presplit += '\n'

            import difflib
            from unittest.util import _common_shorten_repr
            firstlines = first_presplit.splitlines(keepends=True)
            secondlines = second_presplit.splitlines(keepends=True)

            # Generate the message and diff, then raise the exception
            standardMsg = '%s != %s' % _common_shorten_repr(first, second)
            diff = '\n' + ''.join(difflib.ndiff(firstlines, secondlines))
            standardMsg = self._truncateMessage(standardMsg, diff)
            self._failWith(msg, standardMsg)

    def assertRaises(self, expected_exception, *call_args, **call_kw):
        if len(call_args) == 0:
            return _AssertRaisesContext(expected_exception)
        fn = call_args[0]
        rest = call_args[1:]
        ctx = _AssertRaisesContext(expected_exception)
        with ctx:
            fn(*rest, **call_kw)
        return None

    def assertRaisesRegex(self, expected_exception, expected_regex,
                          *call_args, **call_kw):
        if len(call_args) == 0:
            return _AssertRaisesContext(expected_exception, expected_regex)
        fn = call_args[0]
        rest = call_args[1:]
        ctx = _AssertRaisesContext(expected_exception, expected_regex)
        with ctx:
            fn(*rest, **call_kw)
        return None

    def _warnSourceFile(self):
        # Best-effort filename for a warning caught by assertWarns.  Grail
        # has no frame/traceback introspection (BaseException.__traceback__
        # is nil), so the warn() call site CPython records for w.filename is
        # unavailable.  In the assertWarns idiom the warning is triggered by
        # code in the test method itself, whose file is the test class's
        # defining module -- so report that (test_re test_qualified_re_sub /
        # _re_subn / _re_split / test_possible_set_operations / test_misuse_flags
        # check w.filename == __file__).
        import sys
        try:
            return sys.modules.get(type(self).__module__).__file__
        except BaseException:
            return "<unknown>"

    def assertWarns(self, expected_warning, *call_args, **call_kw):
        ctx = _AssertWarnsContext(expected_warning)
        ctx.filename = self._warnSourceFile()
        if len(call_args) == 0:
            return ctx
        fn = call_args[0]
        rest = call_args[1:]
        with ctx:
            fn(*rest, **call_kw)
        return None

    def _assertNotWarns(self, expected_warning, *call_args, **call_kw):
        # Private due to low demand (matches CPython's unittest.case).
        ctx = _AssertNotWarnsContext(expected_warning)
        ctx.filename = self._warnSourceFile()
        if len(call_args) == 0:
            return ctx
        fn = call_args[0]
        rest = call_args[1:]
        with ctx:
            fn(*rest, **call_kw)
        return None

    def assertWarnsRegex(self, expected_warning, expected_regex,
                         *call_args, **call_kw):
        ctx = _AssertWarnsContext(expected_warning, expected_regex)
        ctx.filename = self._warnSourceFile()
        if len(call_args) == 0:
            return ctx
        fn = call_args[0]
        rest = call_args[1:]
        with ctx:
            fn(*rest, **call_kw)
        return None

    def assertRegex(self, text, expected_regex, msg=None):
        # Fail unless expected_regex (a str/bytes pattern or a compiled
        # pattern) matches somewhere in text (test_re test_match_repr).
        import re
        if isinstance(expected_regex, (str, bytes)):
            expected_regex = re.compile(expected_regex)
        if expected_regex.search(text) is None:
            self._failWith(msg, "Regex didn't match: %r not found in %r"
                           % (expected_regex.pattern, text))

    def assertNotRegex(self, text, unexpected_regex, msg=None):
        # Fail if unexpected_regex matches anywhere in text.
        import re
        if isinstance(unexpected_regex, (str, bytes)):
            unexpected_regex = re.compile(unexpected_regex)
        match = unexpected_regex.search(text)
        if match is not None:
            self._failWith(msg, "Regex matched: %r matches %r in %r"
                           % (text[match.start():match.end()],
                              unexpected_regex.pattern, text))

    # -- running --

    def run(self, result=None):
        if result is None:
            result = TestResult()
        result.startTest(self)

        # A @skip / @skipIf / @skipUnless marker on the CLASS or on the test
        # METHOD short-circuits before setUp, exactly as CPython's run() does.
        # The decorators recorded __unittest_skip__ all along; run() simply
        # never consulted it, so a gated test RAN and was reported as a failure
        # or an error instead of a skip.  That mis-scored every
        # unittest.skipIf-gated CPython test -- e.g. test.test_traceback's
        # @requires_debug_ranges / @cpython_only classes, which then executed
        # and died on the absent _testcapi.
        #
        # Class marker first, then the method's, matching CPython's precedence
        # for the reason string.
        skip_why = None
        if getattr(type(self), "__unittest_skip__", False):
            skip_why = getattr(type(self), "__unittest_skip_why__", "")
        else:
            try:
                test_method = getattr(self, self._testMethodName)
            except Exception:
                test_method = None
            if test_method is not None and getattr(
                    test_method, "__unittest_skip__", False):
                skip_why = getattr(test_method, "__unittest_skip_why__", "")
        if skip_why is not None:
            result.addSkip(self, skip_why)
            result.stopTest(self)
            return result

        status = "success"
        message = ""
        try:
            self._callSetUp()
        except SkipTest as e:
            result.addSkip(self, str(e))
            self._cleanupsAfterFailedSetUp(result)
            result.stopTest(self)
            return result
        except AssertionError as e:
            result.addFailure(self, _exc_info(e))
            self._cleanupsAfterFailedSetUp(result)
            result.stopTest(self)
            return result
        except Exception as e:
            result.addError(self, _exc_info(e))
            self._cleanupsAfterFailedSetUp(result)
            result.stopTest(self)
            return result
        # Where a skipped subTest records itself (see _SubTest).
        self._grail_subtest_result = result
        self._grail_subtest_skipped = False
        try:
            method = getattr(self, self._testMethodName)
            self._callTestMethod(method)
        except SkipTest as e:
            status = "skip"
            message = str(e)
        except AssertionError as e:
            status = "failure"
            message = _exc_info(e)
        except Exception as e:
            status = "error"
            message = _exc_info(e)
        try:
            self._callTearDown()
        except Exception as e:
            if status == "success":
                status = "error"
                message = _exc_info(e)
        cleanup_problems = self._grail_run_cleanups()
        # An @expectedFailure marker on the test METHOD reroutes the outcome, the
        # same oversight the @skip block above records one decorator earlier: the
        # decorator set __unittest_expecting_failure__ all along and run() never
        # read it, so a test CPython counts as an expected failure was reported
        # as a plain failure, and one that has quietly started passing was
        # reported as a pass.  Both mis-score the corpus -- three of
        # test.test_pulldom's six reported problems are this, not pulldom's.
        #
        # A SKIP is left alone: it never ran, so there is nothing to have
        # expected.  CPython reads the marker off the method only, never the
        # class.
        expecting_failure = False
        try:
            marked = getattr(self, self._testMethodName)
        except Exception:
            marked = None
        if marked is not None:
            expecting_failure = getattr(
                marked, "__unittest_expecting_failure__", False)

        # A test whose subtests were partly SKIPPED is neither a success nor
        # an unexpected success, exactly as in CPython (a skip clears
        # outcome.success there): its skips are already recorded, and only a
        # failure or error still gets reported.
        self._grail_subtest_result = None
        if cleanup_problems:
            # A cleanup that failed is reported as itself, each one, after the
            # test's own outcome -- as CPython reports them.  And as there, it
            # makes the test unsuccessful: a pass, an expected failure or an
            # unexpected success is then not reported at all, while a skip,
            # a failure or an error still is.  Grail used to report only the
            # first cleanup error, and only when the test had passed.
            if status == "skip":
                result.addSkip(self, message)
            elif status == "failure" and not expecting_failure:
                result.addFailure(self, message)
            elif status == "error" and not expecting_failure:
                result.addError(self, message)
            self._grail_report_cleanup_problems(result, cleanup_problems)
        elif status == "success" and self._grail_subtest_skipped:
            pass
        elif status == "skip":
            result.addSkip(self, message)
        elif expecting_failure:
            if status == "success":
                result.addUnexpectedSuccess(self)
            else:
                result.addExpectedFailure(self, message)
        elif status == "success":
            result.addSuccess(self)
        elif status == "failure":
            result.addFailure(self, message)
        else:
            result.addError(self, message)
        result.stopTest(self)
        return result

    def debug(self):
        """Run the test without collecting errors in a TestResult"""
        # CPython 3.14.8's, verbatim.  Grail's called setUp, the method and
        # tearDown directly, past the _call* hooks, so an
        # IsolatedAsyncioTestCase's debug() never ran asyncSetUp, the
        # coroutine test or asyncTearDown; and a skip marker was not honoured.
        testMethod = getattr(self, self._testMethodName)
        if (getattr(self.__class__, "__unittest_skip__", False) or
            getattr(testMethod, "__unittest_skip__", False)):
            # If the class or method was skipped.
            skip_why = (getattr(self.__class__, '__unittest_skip_why__', '')
                        or getattr(testMethod, '__unittest_skip_why__', ''))
            raise SkipTest(skip_why)

        self._callSetUp()
        self._callTestMethod(testMethod)
        self._callTearDown()
        while self._cleanups:
            function, args, kwargs = self._cleanups.pop()
            self._callCleanup(function, *args, **kwargs)

    def __call__(self, *call_args, **call_kw):
        return self.run(*call_args, **call_kw)


# ---- suite ---------------------------------------------------------------

class TestSuite:
    def __init__(self, tests=None):
        self._tests = []
        if tests is not None:
            self.addTests(tests)

    def addTest(self, test):
        self._tests.append(test)

    def addTests(self, tests):
        for test in tests:
            self.addTest(test)

    def countTestCases(self):
        total = 0
        for test in self._tests:
            total = total + test.countTestCases()
        return total

    def __iter__(self):
        return iter(self._tests)

    # ---- class fixtures ----------------------------------------------------
    #
    # setUpClass / tearDownClass / addClassCleanup were DECLARED on TestCase
    # (as no-op hooks) but nothing ever called them, so a class-level fixture
    # silently did not run.  That is not a missing feature so much as a quiet
    # wrong answer: test.test_gettext writes its eight .mo catalogs in
    # setUpClass, so 21 of its tests failed with FileNotFoundError on files
    # their own fixture was supposed to have created.
    #
    # Placed here rather than in TestCase.run because the fixture spans a RUN
    # OF TESTS, not one test: it fires when the class CHANGES.  The state lives
    # on ``result'' (as in CPython) so that nested suites, which each call
    # run() separately, share one notion of "the class we are in" instead of
    # re-running setUpClass per suite.

    def _setUpClass(self, test, result):
        """Run setUpClass if ``test'' begins a new class."""

        currentClass = type(test)
        if currentClass is getattr(result, "_previousTestClass", None):
            return
        # A module whose own fixture raised never built the world these classes
        # expect, so nothing in it sets up either.
        if getattr(result, "_moduleSetUpFailed", False):
            return
        # A skipped class never sets up -- CPython checks this before the
        # fixture, so @unittest.skip on a class costs nothing to honour.
        if getattr(currentClass, "__unittest_skip__", False):
            return
        currentClass._classSetupFailed = False
        currentClass._classSetupError = ""
        currentClass._class_cleanups = []
        setUpClass = getattr(currentClass, "setUpClass", None)
        if setUpClass is None:
            return
        try:
            setUpClass()
        except Exception as e:
            currentClass._classSetupFailed = True
            currentClass._classSetupError = ("setUpClass: " +
                                             _describe_exception(e))

    def _tearDownPreviousClass(self, test, result):
        """Run tearDownClass + class cleanups when leaving a class.

        ``test'' is None at the end of the top-level suite, which is what
        tears down the final class."""

        previousClass = getattr(result, "_previousTestClass", None)
        if previousClass is None:
            return
        if test is not None and type(test) is previousClass:
            return
        if getattr(previousClass, "_classSetupFailed", False):
            return
        # Nothing set up under a failed module fixture, so there is nothing to
        # tear down.
        if getattr(result, "_moduleSetUpFailed", False):
            return
        tearDownClass = getattr(previousClass, "tearDownClass", None)
        if tearDownClass is not None:
            try:
                tearDownClass()
            except Exception:
                # A failing teardown must not lose the results already
                # recorded for the class, nor stop the next class running.
                pass
        try:
            previousClass.doClassCleanups()
        except Exception:
            pass

    # ---- module fixtures ---------------------------------------------------
    #
    # One scope further out than the class fixtures above: setUpModule fires
    # when the MODULE changes, so a module holding five classes sets up ONCE,
    # not five times.  That is the whole of what the scope buys, and the reason
    # this cannot be folded into _setUpClass.
    #
    # Grail had declared neither hook, so a module-level fixture did not run and
    # said nothing about it -- the same quiet wrong answer the class fixtures
    # above were added to fix, one level out.  The tests then failed naming
    # whatever the fixture was supposed to have built, which is a long way from
    # naming the fixture.
    #
    # Two deliberate choices, both inherited from the class fixtures.  The state
    # lives on ``result'' so that nested suites share one notion of "the module
    # we are in" rather than re-running setUpModule per suite.  And a module
    # whose fixture RAISED reports an error against every test in it rather than
    # one synthetic entry, so testsRun still counts the tests the module has and
    # the scoreboard attributes them where they belong.

    def _moduleOf(self, aClass):
        if aClass is None:
            return None
        return getattr(aClass, "__module__", None)

    def _setUpModule(self, test, result):
        """Run setUpModule if ``test'' begins a new module."""

        import sys
        currentModule = self._moduleOf(type(test))
        if currentModule == self._moduleOf(
                getattr(result, "_previousTestClass", None)):
            return
        self._tearDownPreviousModule(result)
        result._moduleSetUpFailed = False
        result._moduleSetUpError = ""
        try:
            module = sys.modules[currentModule]
        except KeyError:
            return
        setUpModule = getattr(module, "setUpModule", None)
        if setUpModule is None:
            return
        try:
            setUpModule()
        except Exception as e:
            result._moduleSetUpFailed = True
            result._moduleSetUpError = ("setUpModule: " +
                                        _describe_exception(e))
            # A fixture that got half way still registered whatever it had
            # registered before it raised, and those cleanups are the reason
            # addModuleCleanup exists rather than a try/finally in the fixture.
            try:
                doModuleCleanups()
            except Exception:
                pass

    def _tearDownPreviousModule(self, result):
        """Run tearDownModule + module cleanups when leaving a module.

        Called when the module CHANGES and once more at the end of the
        top-level suite, which is what closes the final module."""

        import sys
        previousModule = self._moduleOf(
            getattr(result, "_previousTestClass", None))
        if previousModule is None:
            return
        if getattr(result, "_moduleSetUpFailed", False):
            return
        try:
            module = sys.modules[previousModule]
        except KeyError:
            return
        tearDownModule = getattr(module, "tearDownModule", None)
        if tearDownModule is not None:
            try:
                tearDownModule()
            except Exception:
                # As with tearDownClass: a failing teardown must not lose the
                # results already recorded, nor stop the next module running.
                pass
        try:
            doModuleCleanups()
        except Exception:
            pass

    def run(self, result):
        # Only the OUTERMOST suite tears down the last class, so a nested
        # suite does not close a class its parent is still filling.
        topLevel = False
        if getattr(result, "_testRunEntered", False) is False:
            result._testRunEntered = True
            topLevel = True
        for test in self._tests:
            if result.shouldStop:
                break
            if isinstance(test, TestSuite):
                test.run(result)
                continue
            self._tearDownPreviousClass(test, result)
            self._setUpModule(test, result)
            self._setUpClass(test, result)
            result._previousTestClass = type(test)
            if getattr(result, "_moduleSetUpFailed", False):
                # Reported against every test in the module, for the same
                # reason the class fixture is below.
                result.startTest(test)
                result.addError(test, getattr(result, "_moduleSetUpError", ""))
                result.stopTest(test)
                continue
            if getattr(type(test), "_classSetupFailed", False):
                # Report the fixture failure against EVERY test in the class,
                # rather than as one synthetic error, so the count of tests
                # stays honest and the scoreboard attributes it correctly.
                result.startTest(test)
                result.addError(test, getattr(type(test), "_classSetupError", ""))
                result.stopTest(test)
                continue
            # ``test(result)'', not ``test.run(result)'': CPython's TestSuite
            # goes through TestCase.__call__, which is the seam a subclass may
            # legitimately override.
            test(result)
        if topLevel:
            self._tearDownPreviousClass(None, result)
            self._tearDownPreviousModule(result)
            result._testRunEntered = False
        return result


# ---- loader ----------------------------------------------------------------
#
# CPython 3.14.8's unittest/loader.py, ported into the TestLoader Grail already
# had: loadTestsFromName, loadTestsFromNames and discover, with the helpers they
# share, keep upstream's logic and messages (#1237), and an abstract TestCase
# subclass loads no tests, as upstream's does.  Before them Grail's loader
# could only load a module or a class it was handed, so every test package whose
# load_tests calls test.support.load_package_tests -- which calls discover --
# ran no tests at all.
#
# What differs from upstream, and why:
#   * the modules discover needs (os, re, fnmatch, types, traceback, functools)
#     are imported where they are used, so ``import unittest'' costs what it
#     did;
#   * getTestCaseNames keeps Grail's probe of an INSTANCE's dir() (see it), and
#     adds upstream's testNamePatterns filter and sortTestMethodsUsing order.

def _three_way_cmp(x, y):
    # unittest.util.three_way_cmp, here so that the loader's default order does
    # not import unittest.util (and collections with it) on ``import unittest''.
    return (x > y) - (x < y)


_VALID_MODULE_NAME = []


def _valid_module_name():
    # Upstream's VALID_MODULE_NAME, compiled on first use rather than at import.
    if not _VALID_MODULE_NAME:
        import re
        _VALID_MODULE_NAME.append(re.compile(r'[_a-z]\w*\.py$', re.IGNORECASE))
    return _VALID_MODULE_NAME[0]


class _FailedTest(TestCase):
    """Upstream's: one test, named after what could not be loaded, whose run
    raises what loading it did.  So a module that fails to import, or a
    load_tests that raises, is scored as an error rather than as nothing."""
    __module__ = 'unittest.loader'
    _testMethodName = None

    def __init__(self, method_name, exception):
        self._exception = exception
        TestCase.__init__(self, method_name)

    def __getattr__(self, name):
        if name != self._testMethodName:
            raise AttributeError(name)
        def testFailure():
            raise self._exception
        return testFailure


def _make_failed_import_test(name, suiteClass):
    import traceback
    message = 'Failed to import test module: %s\n%s' % (
        name, traceback.format_exc())
    return _make_failed_test(name, ImportError(message), suiteClass, message)


def _make_failed_load_tests(name, exception, suiteClass):
    import traceback
    message = 'Failed to call load_tests:\n%s' % (traceback.format_exc(),)
    return _make_failed_test(name, exception, suiteClass, message)


def _make_failed_test(methodname, exception, suiteClass, message):
    test = _FailedTest(methodname, exception)
    return suiteClass((test,)), message


def _make_skipped_test(methodname, exception, suiteClass):
    @skip(str(exception))
    def testSkipped(self):
        pass
    # ``__module__'' given, where upstream's type() takes it from the calling
    # module, which there is unittest.loader.
    attrs = {methodname: testSkipped, '__module__': 'unittest.loader'}
    TestClass = type("ModuleSkipped", (TestCase,), attrs)
    return suiteClass((TestClass(methodname),))


def _splitext(path):
    import os
    return os.path.splitext(path)[0]


class TestLoader:
    __module__ = 'unittest.loader'
    testMethodPrefix = "test"
    sortTestMethodsUsing = staticmethod(_three_way_cmp)
    testNamePatterns = None
    suiteClass = TestSuite
    _top_level_dir = None

    def __init__(self):
        # What upstream's loader records about what it could not load: the
        # message of each module that failed to import or load_tests that raised.
        self.errors = []
        # Packages whose load_tests this loader has called into, so that one
        # whose load_tests calls discover on its own directory is not loaded
        # again from inside that call.
        self._loading_packages = set()

    def getTestCaseNames(self, testCaseClass):
        # Grail reads the names from an instance's dir(), not the class's as
        # upstream does: it is what this loader has always done, and the class
        # case is not known to agree with it under Grail.
        from fnmatch import fnmatchcase
        probe = testCaseClass("setUp")
        names = []
        for name in dir(probe):
            if name.startswith(self.testMethodPrefix):
                attr = getattr(probe, name)
                if callable(attr):
                    if self.testNamePatterns is not None:
                        fullName = '%s.%s.%s' % (testCaseClass.__module__,
                                                 testCaseClass.__qualname__,
                                                 name)
                        if not any(fnmatchcase(fullName, pattern)
                                   for pattern in self.testNamePatterns):
                            continue
                    names.append(name)
        if self.sortTestMethodsUsing:
            import functools
            names.sort(key=functools.cmp_to_key(self.sortTestMethodsUsing))
        return names

    def loadTestsFromTestCase(self, testCaseClass):
        # Upstream (3.14.8) loads no tests from an abstract base class, which
        # cannot be instantiated -- and getTestCaseNames instantiates one.
        import inspect
        if inspect.isabstract(testCaseClass):
            return self.suiteClass([])
        names = self.getTestCaseNames(testCaseClass)
        tests = []
        for name in names:
            tests.append(testCaseClass(name))
        return self.suiteClass(tests)

    def loadTestsFromModule(self, module, *, pattern=None):
        import inspect
        suite = self.suiteClass()
        for name in dir(module):
            # Skip dunders: a TestCase subclass never has a dunder
            # name, and attr-loading inherited protocol stubs like
            # __getstate__ executes them on Grail module objects.
            if name.startswith("__"):
                continue
            # dir() on a Grail module also reports Smalltalk-side
            # selectors that are not real attributes.
            try:
                obj = getattr(module, name)
            except AttributeError:
                continue
            # Only classes carry __mro__.  Both isinstance(obj, type)
            # and issubclass on a non-class raise Smalltalk-level
            # errors in Grail that a Python except cannot catch, so
            # filter BEFORE calling issubclass.
            if getattr(obj, "__mro__", None) is None:
                continue
            if obj is TestCase:
                continue
            if issubclass(obj, TestCase) and not inspect.isabstract(obj):
                suite.addTests(self.loadTestsFromTestCase(obj))
        # The load_tests protocol, as CPython's loader runs it: the module gets
        # the suite found so far and answers the suite to run.  This is how a
        # module adds its doctests (``tests.addTest(doctest.DocTestSuite())'').
        # Without it every such module was scored on its TestCase methods
        # alone, and a pure doctest module scored SKIP with no tests.
        load_tests = getattr(module, "load_tests", None)
        if load_tests is not None:
            try:
                return load_tests(self, suite, pattern)
            except Exception as e:
                error_case, error_message = _make_failed_load_tests(
                    module.__name__, e, self.suiteClass)
                self.errors.append(error_message)
                return error_case
        return suite

    def loadTestsFromName(self, name, module=None):
        """Return a suite of all test cases given a string specifier.

        The name may resolve either to a module, a test case class, a
        test method within a test case class, or a callable object which
        returns a TestCase or TestSuite instance.

        The method optionally resolves the names relative to a given module.
        """
        import types
        parts = name.split('.')
        error_case, error_message = None, None
        if module is None:
            parts_copy = parts[:]
            while parts_copy:
                try:
                    module_name = '.'.join(parts_copy)
                    module = __import__(module_name)
                    break
                except ImportError:
                    next_attribute = parts_copy.pop()
                    # Last error so we can give it to the user if needed.
                    error_case, error_message = _make_failed_import_test(
                        next_attribute, self.suiteClass)
                    if not parts_copy:
                        # Even the top level import failed: report that error.
                        self.errors.append(error_message)
                        return error_case
            parts = parts[1:]
        obj = module
        parent = None
        for part in parts:
            try:
                parent, obj = obj, getattr(obj, part)
            except AttributeError as e:
                # We can't traverse some part of the name.
                if (getattr(obj, '__path__', None) is not None
                    and error_case is not None):
                    # This is a package, and we encountered an error importing
                    # something.  We cannot tell package.WrongNameTestClass
                    # from package.wrong_module_name, so report the
                    # ImportError: it is more informative.
                    self.errors.append(error_message)
                    return error_case
                else:
                    # Otherwise, we signal that an AttributeError has occurred.
                    import traceback
                    error_case, error_message = _make_failed_test(
                        part, e, self.suiteClass,
                        'Failed to access attribute:\n%s' % (
                            traceback.format_exc(),))
                    self.errors.append(error_message)
                    return error_case

        if isinstance(obj, types.ModuleType):
            return self.loadTestsFromModule(obj)
        elif isinstance(obj, type) and issubclass(obj, TestCase):
            return self.loadTestsFromTestCase(obj)
        elif (isinstance(obj, types.FunctionType) and
              isinstance(parent, type) and
              issubclass(parent, TestCase)):
            import inspect
            if inspect.isabstract(parent):
                raise TypeError(
                    "Cannot instantiate abstract test case %s" % parent.__name__)
            name = parts[-1]
            inst = parent(name)
            # static methods follow a different path
            if not isinstance(getattr(inst, name), types.FunctionType):
                return self.suiteClass([inst])
        elif isinstance(obj, TestSuite):
            return obj
        if callable(obj):
            test = obj()
            if isinstance(test, TestSuite):
                return test
            elif isinstance(test, TestCase):
                return self.suiteClass([test])
            else:
                raise TypeError("calling %s returned %s, not a test" %
                                (obj, test))
        else:
            raise TypeError("don't know how to make test from: %s" % obj)

    def loadTestsFromNames(self, names, module=None):
        """Return a suite of all test cases found using the given sequence
        of string specifiers. See 'loadTestsFromName()'.
        """
        suites = [self.loadTestsFromName(name, module) for name in names]
        return self.suiteClass(suites)

    def discover(self, start_dir, pattern='test*.py', top_level_dir=None):
        """Find and return all test modules from the specified start
        directory, recursing into subdirectories to find them and return all
        tests found within them. Only test files that match the pattern will
        be loaded. (Using shell style pattern matching.)

        All test modules must be importable from the top level of the project.
        If the start directory is not the top level directory then the top
        level directory must be specified separately.

        If a test package name (directory with '__init__.py') matches the
        pattern then the package will be checked for a 'load_tests' function. If
        this exists then it will be called with (loader, tests, pattern) unless
        the package has already had load_tests called from the same discovery
        invocation, in which case the package module object is not scanned for
        tests - this ensures that when a package uses discover to further
        discover child tests that infinite recursion does not happen.

        If load_tests exists then discovery does *not* recurse into the package,
        load_tests is responsible for loading all tests in the package.

        The pattern is deliberately not stored as a loader attribute so that
        packages can continue discovery themselves. top_level_dir is stored so
        load_tests does not need to pass this argument in to loader.discover().

        Paths are sorted before being imported to ensure reproducible execution
        order even on filesystems with non-alphabetical ordering like ext3/4.
        """
        import os
        original_top_level_dir = self._top_level_dir
        set_implicit_top = False
        if top_level_dir is None and self._top_level_dir is not None:
            # make top_level_dir optional if called from load_tests in a package
            top_level_dir = self._top_level_dir
        elif top_level_dir is None:
            set_implicit_top = True
            top_level_dir = start_dir

        top_level_dir = os.path.abspath(top_level_dir)

        if not top_level_dir in sys.path:
            # all test modules must be importable from the top level directory
            sys.path.insert(0, top_level_dir)
        self._top_level_dir = top_level_dir

        is_not_importable = False
        is_namespace = False
        tests = []
        if os.path.isdir(os.path.abspath(start_dir)):
            start_dir = os.path.abspath(start_dir)
            if start_dir != top_level_dir:
                is_not_importable = not os.path.isfile(
                    os.path.join(start_dir, '__init__.py'))
        else:
            # support for discovery from dotted module names
            try:
                __import__(start_dir)
            except ImportError:
                is_not_importable = True
            else:
                the_module = sys.modules[start_dir]
                if (not hasattr(the_module, "__file__")
                        or the_module.__file__ is None):
                    # look for namespace packages
                    try:
                        spec = the_module.__spec__
                    except AttributeError:
                        spec = None

                    if spec and spec.submodule_search_locations is not None:
                        is_namespace = True

                        for path in the_module.__path__:
                            if (not set_implicit_top and
                                not path.startswith(top_level_dir)):
                                continue
                            self._top_level_dir = \
                                (path.split(the_module.__name__
                                        .replace(".", os.path.sep))[0])
                            tests.extend(self._find_tests(path, pattern,
                                                          namespace=True))
                    elif the_module.__name__ in sys.builtin_module_names:
                        # builtin module
                        raise TypeError('Can not use builtin modules '
                                        'as dotted module names') from None
                    else:
                        raise TypeError(
                            f"don't know how to discover from {the_module!r}"
                            ) from None

                else:
                    top_part = start_dir.split('.')[0]
                    start_dir = os.path.abspath(
                        os.path.dirname((the_module.__file__)))

                if set_implicit_top:
                    if not is_namespace:
                        if sys.modules[top_part].__file__ is None:
                            self._top_level_dir = os.path.dirname(
                                the_module.__file__)
                            if self._top_level_dir not in sys.path:
                                sys.path.insert(0, self._top_level_dir)
                        else:
                            self._top_level_dir = \
                                self._get_directory_containing_module(top_part)
                    sys.path.remove(top_level_dir)

        if is_not_importable:
            raise ImportError('Start directory is not importable: %r'
                              % start_dir)

        if not is_namespace:
            tests = list(self._find_tests(start_dir, pattern))

        self._top_level_dir = original_top_level_dir
        return self.suiteClass(tests)

    def _get_directory_containing_module(self, module_name):
        import os
        module = sys.modules[module_name]
        full_path = os.path.abspath(module.__file__)

        if os.path.basename(full_path).lower().startswith('__init__.py'):
            return os.path.dirname(os.path.dirname(full_path))
        else:
            # here we have been given a module rather than a package - so
            # all we can do is search the *same* directory the module is in
            return os.path.dirname(full_path)

    def _get_name_from_path(self, path):
        import os
        if path == self._top_level_dir:
            return '.'
        path = _splitext(os.path.normpath(path))

        _relpath = os.path.relpath(path, self._top_level_dir)
        assert not os.path.isabs(_relpath), "Path must be within the project"
        assert not _relpath.startswith('..'), "Path must be within the project"

        name = _relpath.replace(os.path.sep, '.')
        return name

    def _get_module_from_name(self, name):
        __import__(name)
        return sys.modules[name]

    def _match_path(self, path, full_path, pattern):
        # override this method to use alternative matching strategy
        from fnmatch import fnmatch
        return fnmatch(path, pattern)

    def _find_tests(self, start_dir, pattern, namespace=False):
        """Used by discovery. Yields test suites it loads."""
        import os
        # Handle the __init__ in this package
        name = self._get_name_from_path(start_dir)
        # name is '.' when start_dir == top_level_dir (and top_level_dir is by
        # definition not a package).
        if name != '.' and name not in self._loading_packages:
            # name is in self._loading_packages while we have called into
            # loadTestsFromModule with name.
            tests, should_recurse = self._find_test_path(
                start_dir, pattern, namespace)
            if tests is not None:
                yield tests
            if not should_recurse:
                # Either an error occurred, or load_tests was used by the
                # package.
                return
        # Handle the contents.
        paths = sorted(os.listdir(start_dir))
        for path in paths:
            full_path = os.path.join(start_dir, path)
            tests, should_recurse = self._find_test_path(
                full_path, pattern, False)
            if tests is not None:
                yield tests
            if should_recurse:
                # we found a package that didn't use load_tests.
                name = self._get_name_from_path(full_path)
                self._loading_packages.add(name)
                try:
                    yield from self._find_tests(full_path, pattern, False)
                finally:
                    self._loading_packages.discard(name)

    def _find_test_path(self, full_path, pattern, namespace=False):
        """Used by discovery.

        Loads tests from a single file, or a directories' __init__.py when
        passed the directory.

        Returns a tuple (None_or_tests_from_file, should_recurse).
        """
        import os
        basename = os.path.basename(full_path)
        if os.path.isfile(full_path):
            if not _valid_module_name().match(basename):
                # valid Python identifiers only
                return None, False
            if not self._match_path(basename, full_path, pattern):
                return None, False
            # if the test file matches, load it
            name = self._get_name_from_path(full_path)
            try:
                module = self._get_module_from_name(name)
            except SkipTest as e:
                return _make_skipped_test(name, e, self.suiteClass), False
            except:
                error_case, error_message = \
                    _make_failed_import_test(name, self.suiteClass)
                self.errors.append(error_message)
                return error_case, False
            else:
                mod_file = os.path.abspath(
                    getattr(module, '__file__', full_path))
                realpath = _splitext(
                    os.path.realpath(mod_file))
                fullpath_noext = _splitext(
                    os.path.realpath(full_path))
                if realpath.lower() != fullpath_noext.lower():
                    module_dir = os.path.dirname(realpath)
                    mod_name = _splitext(
                        os.path.basename(full_path))
                    expected_dir = os.path.dirname(full_path)
                    msg = ("%r module incorrectly imported from %r. Expected "
                           "%r. Is this module globally installed?")
                    raise ImportError(
                        msg % (mod_name, module_dir, expected_dir))
                return self.loadTestsFromModule(module, pattern=pattern), False
        elif os.path.isdir(full_path):
            if (not namespace and
                not os.path.isfile(os.path.join(full_path, '__init__.py'))):
                return None, False

            load_tests = None
            tests = None
            name = self._get_name_from_path(full_path)
            try:
                package = self._get_module_from_name(name)
            except SkipTest as e:
                return _make_skipped_test(name, e, self.suiteClass), False
            except:
                error_case, error_message = \
                    _make_failed_import_test(name, self.suiteClass)
                self.errors.append(error_message)
                return error_case, False
            else:
                load_tests = getattr(package, 'load_tests', None)
                # Mark this package as being in load_tests (possibly ;))
                self._loading_packages.add(name)
                try:
                    tests = self.loadTestsFromModule(package, pattern=pattern)
                    if load_tests is not None:
                        # loadTestsFromModule(package) has loaded tests for us.
                        return tests, False
                    return tests, True
                finally:
                    self._loading_packages.discard(name)
        else:
            return None, False


defaultTestLoader = TestLoader()


# ---- runner -----------------------------------------------------------------

class TextTestResult(TestResult):
    """The result a TextTestRunner answers, as in CPython.  Grail's runner
    still writes its own summary lines, so this adds nothing but CPython's
    constructor and class identity: ``runner.run(suite)'' reprs as
    ``<unittest.runner.TextTestResult ...>'', and code that subclasses
    unittest.TextTestResult (django's test runner) finds a class to subclass."""
    __module__ = 'unittest.runner'

    def __init__(self, stream=None, descriptions=True, verbosity=1, *,
                 durations=None):
        TestResult.__init__(self)
        self.stream = stream
        self.showAll = verbosity > 1
        self.dots = verbosity == 1
        self.descriptions = descriptions
        self.durations = durations


class TextTestRunner:
    __module__ = 'unittest.runner'

    def __init__(self, stream=None, verbosity=1):
        self.stream = stream
        self.verbosity = verbosity

    def _write(self, line):
        if self.stream is None:
            print(line)
        else:
            self.stream.write(line + "\n")

    def run(self, test):
        result = TextTestResult(self.stream, True, self.verbosity)
        result.startTestRun()
        test.run(result)
        result.stopTestRun()
        self._write("Ran " + str(result.testsRun) + " test"
                    + ("" if result.testsRun == 1 else "s"))
        for pair in result.failures:
            self._write("FAIL: " + str(pair[0]) + " - " + pair[1])
        for pair in result.errors:
            self._write("ERROR: " + str(pair[0]) + " - " + pair[1])
        for pair in result.skipped:
            self._write("SKIP: " + str(pair[0]) + " - " + pair[1])
        if result.wasSuccessful():
            self._write("OK")
        else:
            self._write("FAILED (failures=" + str(len(result.failures))
                        + ", errors=" + str(len(result.errors)) + ")")
        return result


def main(module=None, verbosity=1, exit=True):
    """Run all TestCase subclasses found in `module`, then exit with 1 if any
    of them did not pass.

    `module` defaults to `sys.modules['__main__']`, as CPython's does.  It used
    to be required, and the reason given was that "Grail has no __main__
    introspection" -- that is no longer true: under ./grail a script IS
    sys.modules['__main__'], with __name__ == '__main__', and
    loadTestsFromModule finds its tests.  A string is accepted too, since
    `main(module='__main__')` is a common spelling of the same thing.

    `exit` DEFAULTS TO TRUE, as CPython's does, and that is the point of this
    signature rather than a detail of it.  Returning the result instead meant a
    failing run left the process at 0: the summary said FAILED (failures=1) and
    `./grail failing_test.py` still exited 0, so any CI step calling main()
    reported every failing run as green (#1237).  Pass exit=False to get the
    result back instead.

    argv is still not parsed; `grail -m unittest` needs a TestProgram, which is
    its own piece of work."""
    if module is None:
        module = sys.modules.get('__main__')
        if module is None:
            raise TypeError(
                "unittest.main() found no '__main__' module to run: pass "
                "module= explicitly (there is no __main__ outside a script, "
                "e.g. in an embedded or topaz session)")
    elif isinstance(module, str):
        __import__(module)
        module = sys.modules[module]
    suite = defaultTestLoader.loadTestsFromModule(module)
    runner = TextTestRunner(verbosity=verbosity)
    result = runner.run(suite)
    if exit:
        sys.exit(not result.wasSuccessful())
    return result


# IsolatedAsyncioTestCase, imported LAST so the cycle resolves.
#

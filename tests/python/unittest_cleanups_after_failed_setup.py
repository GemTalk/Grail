"""unittest runs a test's cleanups even when its setUp fails, and runs all of them.

CPython's TestCase.run calls doCleanups after a setUp that raised -- an error,
a failure or a SkipTest -- and doCleanups runs every cleanup, newest first,
recording each one that raises (a SkipTest as a skip, an AssertionError as a
failure, anything else as an error) and carrying on.  Grail's run() returned
straight after a failing setUp, so nothing a setUp had registered was ever
undone; its doCleanups stopped at the first cleanup that raised; and run()
reported only that first error, and only when the test had passed.  debug()
went past the _call* hooks, so an IsolatedAsyncioTestCase's never ran.

The cost was not the test itself but every test after it.  test_importlib's
metadata.test_zip.TestZip enters sys.path and sys.modules fixtures in setUp
through an ExitStack it registers with addCleanup, then fails; with the
cleanups skipped, the later resources tests ran against its sys.modules and
failed with "No module named 'data01'".

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import contextlib
import sys
import unittest

EXPECTED = {
    'setup_error_runs_cleanups': (['cleanup'], 1, 1, 0, 0, 0, 0, False),
    'setup_failure_runs_cleanups': (['cleanup'], 1, 0, 1, 0, 0, 0, False),
    'setup_skip_runs_cleanups': (['cleanup'], 1, 0, 0, 1, 0, 0, True),
    'setup_error_runs_cleanups_newest_first':
        (['second', 'first'], 1, 1, 0, 0, 0, 0, False),
    'a_raising_cleanup_after_a_failed_setup_is_an_error_too':
        (['raises', 'first'], 1, 2, 0, 0, 0, 0, False),
    'a_raising_cleanup_does_not_stop_the_older_ones':
        (['test', 'third', 'second', 'first'], 1, 1, 0, 0, 0, 0, False),
    'a_passing_test_with_cleanups_passes':
        (['test', 'second', 'first'], 1, 0, 0, 0, 0, 0, True),
    'two_raising_cleanups_are_two_errors':
        (['test', 'second', 'first'], 1, 2, 0, 0, 0, 0, False),
    'two_raising_cleanups_messages':
        (["KeyError: 'second failed'", 'ValueError: first failed'], [], []),
    'a_cleanup_assertion_is_a_failure_and_its_skip_a_skip':
        (['test', 'skips', 'fails'], 1, 0, 1, 1, 0, 0, False),
    'cleanup_kinds_messages':
        ([], ['AssertionError: cleanup assertion'], ['cleanup skip']),
    'a_failing_test_and_a_failing_cleanup_are_both_reported':
        (['test', 'cleanup'], 1, 1, 1, 0, 0, 0, False),
    'failing_test_and_cleanup_messages':
        (['ValueError: cleanup failed'], ['AssertionError: the test failed'], []),
    'a_failing_cleanup_spoils_an_expected_failure':
        (['test', 'cleanup'], 1, 1, 0, 0, 0, 0, False),
    'run_calls_an_overridden_doCleanups':
        (['test', 'override', 'cleanup'], 1, 0, 0, 0, 0, 0, True),
    'doCleanups_called_directly_runs_all_and_answers_false':
        (False, ['boom', 'first'], 0),
    'debug_raises_the_first_cleanup_error_and_stops':
        ('ValueError', ['setUp', 'test', 'tearDown', 'raises'], 1),
    'debug_honours_a_skip_marker': ('SkipTest', 'the class is skipped'),
    'an_exit_stack_fixture_is_closed_after_a_failed_setup': (False, True),
    'the_next_test_sees_the_original_sys_path': True,
}

MARKER = '/unittest-cleanups-after-failed-setup-marker'


def _counts(result):
    return (result.testsRun, len(result.errors), len(result.failures),
            len(result.skipped), len(result.expectedFailures),
            len(result.unexpectedSuccesses), result.wasSuccessful())


def _run(case_class, name='test_it'):
    result = unittest.TestResult()
    case = case_class(name)
    case.run(result)
    return (list(case.log),) + _counts(result)


def _messages(case_class, name='test_it'):
    result = unittest.TestResult()
    case_class(name).run(result)
    return ([tb.strip().splitlines()[-1] for _, tb in result.errors],
            [tb.strip().splitlines()[-1] for _, tb in result.failures],
            [why for _, why in result.skipped])


def _setup_raising(exc):
    class Case(unittest.TestCase):
        def setUp(self):
            self.log = []
            self.addCleanup(self.log.append, 'cleanup')
            raise exc

        def test_it(self):
            self.log.append('test')
    return Case


class _NewestFirst(unittest.TestCase):
    def setUp(self):
        self.log = []
        self.addCleanup(self.log.append, 'first')
        self.addCleanup(self.log.append, 'second')
        raise RuntimeError('setUp failed')

    def test_it(self):
        self.log.append('test')


class _RaisingCleanupAfterFailedSetUp(unittest.TestCase):
    def setUp(self):
        self.log = []
        self.addCleanup(self.log.append, 'first')
        self.addCleanup(self._raise)
        raise RuntimeError('setUp failed')

    def _raise(self):
        self.log.append('raises')
        raise ValueError('cleanup failed')

    def test_it(self):
        self.log.append('test')


class _RaisingCleanupInTheMiddle(unittest.TestCase):
    def setUp(self):
        self.log = []
        self.addCleanup(self.log.append, 'first')
        self.addCleanup(self._raise)
        self.addCleanup(self.log.append, 'third')

    def _raise(self):
        self.log.append('second')
        raise ValueError('cleanup failed')

    def test_it(self):
        self.log.append('test')


class _Passing(unittest.TestCase):
    def setUp(self):
        self.log = []
        self.addCleanup(self.log.append, 'first')
        self.addCleanup(self.log.append, 'second')

    def test_it(self):
        self.log.append('test')


class _TwoRaisingCleanups(unittest.TestCase):
    def setUp(self):
        self.log = []
        self.addCleanup(self._raise, 'first', ValueError('first failed'))
        self.addCleanup(self._raise, 'second', KeyError('second failed'))

    def _raise(self, name, exc):
        self.log.append(name)
        raise exc

    def test_it(self):
        self.log.append('test')


class _CleanupKinds(unittest.TestCase):
    # A cleanup's AssertionError is a failure and its SkipTest a skip.
    def setUp(self):
        self.log = []
        self.addCleanup(self._fail)
        self.addCleanup(self._skip)

    def _fail(self):
        self.log.append('fails')
        self.fail('cleanup assertion')

    def _skip(self):
        self.log.append('skips')
        self.skipTest('cleanup skip')

    def test_it(self):
        self.log.append('test')


class _FailingTestAndCleanup(unittest.TestCase):
    def setUp(self):
        self.log = []
        self.addCleanup(self._raise)

    def _raise(self):
        self.log.append('cleanup')
        raise ValueError('cleanup failed')

    def test_it(self):
        self.log.append('test')
        self.fail('the test failed')


class _ExpectedFailureAndFailingCleanup(unittest.TestCase):
    def setUp(self):
        self.log = []
        self.addCleanup(self._raise)

    def _raise(self):
        self.log.append('cleanup')
        raise ValueError('cleanup failed')

    @unittest.expectedFailure
    def test_it(self):
        self.log.append('test')
        self.fail('expected')


class _OverriddenDoCleanups(unittest.TestCase):
    def setUp(self):
        self.log = []
        self.addCleanup(self.log.append, 'cleanup')

    def doCleanups(self):
        self.log.append('override')
        return super().doCleanups()

    def test_it(self):
        self.log.append('test')


def _do_cleanups_directly():
    log = []
    case = _Passing('test_it')

    def boom():
        log.append('boom')
        raise ValueError('cleanup failed')
    case.addCleanup(log.append, 'first')
    case.addCleanup(boom)
    answer = case.doCleanups()
    return (answer, log, len(case._cleanups))


class _Debugged(unittest.TestCase):
    log = []

    def setUp(self):
        type(self).log.append('setUp')
        self.addCleanup(type(self).log.append, 'first')
        self.addCleanup(self._raise)

    def _raise(self):
        type(self).log.append('raises')
        raise ValueError('cleanup failed')

    def test_it(self):
        type(self).log.append('test')

    def tearDown(self):
        type(self).log.append('tearDown')


def _debug():
    _Debugged.log = []
    case = _Debugged('test_it')
    try:
        case.debug()
        raised = None
    except Exception as exc:
        raised = type(exc).__name__
    return (raised, list(_Debugged.log), len(case._cleanups))


@unittest.skip('the class is skipped')
class _SkippedDebug(unittest.TestCase):
    def test_it(self):
        pass


def _debug_skipped():
    try:
        _SkippedDebug('test_it').debug()
    except unittest.SkipTest as exc:
        return ('SkipTest', str(exc))
    except Exception as exc:
        return (type(exc).__name__, str(exc))
    return 'no exception'


@contextlib.contextmanager
def _on_sys_path(entry):
    sys.path.append(entry)
    try:
        yield
    finally:
        sys.path.remove(entry)


class _ExitStackFixture(unittest.TestCase):
    # The shape of importlib's metadata.test_zip.TestZip: fixtures entered
    # through an ExitStack that a cleanup closes, then a failing setUp.
    seen_in_setup = None

    def setUp(self):
        self.fixtures = contextlib.ExitStack()
        self.addCleanup(self.fixtures.close)
        self.fixtures.enter_context(_on_sys_path(MARKER))
        type(self).seen_in_setup = MARKER in sys.path
        raise RuntimeError('setUp failed after entering its fixtures')

    def test_it(self):
        pass


class _Next(unittest.TestCase):
    seen = None

    def test_it(self):
        type(self).seen = MARKER not in sys.path


def _exit_stack_fixture():
    _ExitStackFixture('test_it').run(unittest.TestResult())
    return (MARKER in sys.path, _ExitStackFixture.seen_in_setup)


def _next_test():
    _Next('test_it').run(unittest.TestResult())
    return _Next.seen


# Each check runs on its own, so that one which raises -- as several do
# without the fix -- costs only itself.
CHECKS = [
    ('setup_error_runs_cleanups',
     lambda: _run(_setup_raising(RuntimeError('x')))),
    ('setup_failure_runs_cleanups',
     lambda: _run(_setup_raising(AssertionError('x')))),
    ('setup_skip_runs_cleanups',
     lambda: _run(_setup_raising(unittest.SkipTest('x')))),
    ('setup_error_runs_cleanups_newest_first', lambda: _run(_NewestFirst)),
    ('a_raising_cleanup_after_a_failed_setup_is_an_error_too',
     lambda: _run(_RaisingCleanupAfterFailedSetUp)),
    ('a_raising_cleanup_does_not_stop_the_older_ones',
     lambda: _run(_RaisingCleanupInTheMiddle)),
    ('a_passing_test_with_cleanups_passes', lambda: _run(_Passing)),
    ('two_raising_cleanups_are_two_errors', lambda: _run(_TwoRaisingCleanups)),
    ('two_raising_cleanups_messages', lambda: _messages(_TwoRaisingCleanups)),
    ('a_cleanup_assertion_is_a_failure_and_its_skip_a_skip',
     lambda: _run(_CleanupKinds)),
    ('cleanup_kinds_messages', lambda: _messages(_CleanupKinds)),
    ('a_failing_test_and_a_failing_cleanup_are_both_reported',
     lambda: _run(_FailingTestAndCleanup)),
    ('failing_test_and_cleanup_messages',
     lambda: _messages(_FailingTestAndCleanup)),
    ('a_failing_cleanup_spoils_an_expected_failure',
     lambda: _run(_ExpectedFailureAndFailingCleanup)),
    ('run_calls_an_overridden_doCleanups', lambda: _run(_OverriddenDoCleanups)),
    ('doCleanups_called_directly_runs_all_and_answers_false',
     _do_cleanups_directly),
    ('debug_raises_the_first_cleanup_error_and_stops', _debug),
    ('debug_honours_a_skip_marker', _debug_skipped),
    ('an_exit_stack_fixture_is_closed_after_a_failed_setup',
     _exit_stack_fixture),
    ('the_next_test_sees_the_original_sys_path', _next_test),
]


def _results():
    out = {}
    try:
        for key, check in CHECKS:
            try:
                out[key] = check()
            except BaseException as exc:
                out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    finally:
        while MARKER in sys.path:
            sys.path.remove(MARKER)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

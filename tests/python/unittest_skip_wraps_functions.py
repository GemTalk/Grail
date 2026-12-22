"""unittest's skip decorators replace a skipped function with one that raises SkipTest.

CPython's ``unittest.skip(reason)`` wraps anything that is not a class in a
``skip_wrapper`` (functools.wraps) whose call raises SkipTest, and sets the two
markers on the wrapper; ``skip`` used bare, as ``@unittest.skip``, skips with
the reason ''.  ``skipIf``/``skipUnless`` answer ``skip(reason)`` or the
identity function.

Grail's only set the markers and returned the function itself.  A run reads
the markers of a test METHOD, so a skipped test method still skipped, but:

* a helper the test calls kept running.  test_runpy's TestExit decorates its
  ``assertSigInt`` helper with ``@requires_subprocess()``; under Grail, which
  has no subprocess support, all seven of its tests then spawned
  ``sys.executable`` and failed with FileNotFoundError instead of skipping;
* a bare ``@unittest.skip`` replaced the test with ``skip``'s inner
  ``decorator``, which the run called with the test case and counted as a
  pass.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import functools
import sys
import unittest

EXPECTED = {
    'a_skipped_helper_skips_the_test_that_calls_it': (1, 0, 0, ['needs a subprocess'], ['before']),
    'a_helper_kept_by_skipIf_false_runs': (1, 0, 0, [], [('helper', 'y')]),
    'a_bare_skip_skips_with_an_empty_reason': (1, 0, 0, [''], []),
    'method_skips_and_keeps': (5, 0, 0, ['a reason', 'if true', 'unless false'], ['setUp', 'runsIf', 'setUp', 'runsUnless']),
    'a_skipped_class_is_the_class_itself': (True, True, True, 'class reason'),
    'a_skipped_class_skips_every_test': (2, 0, 0, ['class reason', 'class reason'], []),
    'skipIf_false_and_skipUnless_true_answer_the_function': (True, True, 3),
    'a_skipped_function_is_a_wrapper_with_its_name': (False, 'f', 'f', "f's doc", True, True, 'why'),
    'calling_a_skipped_function_raises_SkipTest': ('SkipTest', 'why', ('why',)),
    'the_original_is_unmarked': (False, 4),
    'bare_skip_of_a_function': (False, 'f', ''),
    'calling_a_bare_skipped_function': '',
    'skipIf_true_answers_a_decorator': (False, 'r'),
}

ran = []


def _run(case_cls):
    del ran[:]
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(case_cls)
    result = unittest.TestResult()
    suite.run(result)
    return (result.testsRun, len(result.errors), len(result.failures),
            sorted(reason for _, reason in result.skipped), list(ran))


class HelperSkips(unittest.TestCase):
    @unittest.skipUnless(False, 'needs a subprocess')
    def assertSpawns(self, cmd, *args, **kwargs):
        ran.append(('helper', cmd, args, kwargs))

    def test_calls_the_helper(self):
        ran.append('before')
        self.assertSpawns(['x'], 1, cwd='here')
        ran.append('after')


class HelperRuns(unittest.TestCase):
    @unittest.skipIf(False, 'never')
    def assertSpawns(self, cmd):
        ran.append(('helper', cmd))

    def test_calls_the_helper(self):
        self.assertSpawns('y')


class BareSkip(unittest.TestCase):
    def setUp(self):
        ran.append('setUp')

    @unittest.skip
    def test_bare(self):
        ran.append('bare')


class MethodSkips(unittest.TestCase):
    def setUp(self):
        ran.append('setUp')

    @unittest.skip('a reason')
    def test_skip(self):
        ran.append('skip')

    @unittest.skipIf(True, 'if true')
    def test_skip_if(self):
        ran.append('skipIf')

    @unittest.skipUnless(False, 'unless false')
    def test_skip_unless(self):
        ran.append('skipUnless')

    @unittest.skipIf(False, 'if false')
    def test_runs_if(self):
        ran.append('runsIf')

    @unittest.skipUnless(True, 'unless true')
    def test_runs_unless(self):
        ran.append('runsUnless')


class SkippedClass(unittest.TestCase):
    def setUp(self):
        ran.append('setUp')

    def test_one(self):
        ran.append('one')

    def test_two(self):
        ran.append('two')


def f(a, b=2):
    """f's doc"""
    return a + b


def _results():
    out = {}
    out['a_skipped_helper_skips_the_test_that_calls_it'] = _run(HelperSkips)
    out['a_helper_kept_by_skipIf_false_runs'] = _run(HelperRuns)
    out['a_bare_skip_skips_with_an_empty_reason'] = _run(BareSkip)
    out['method_skips_and_keeps'] = _run(MethodSkips)

    same = unittest.skip('class reason')(SkippedClass)
    out['a_skipped_class_is_the_class_itself'] = (
        same is SkippedClass, isinstance(same, type),
        SkippedClass.__unittest_skip__, SkippedClass.__unittest_skip_why__)
    out['a_skipped_class_skips_every_test'] = _run(SkippedClass)

    out['skipIf_false_and_skipUnless_true_answer_the_function'] = (
        unittest.skipIf(False, 'r')(f) is f,
        unittest.skipUnless(True, 'r')(f) is f,
        f(1))

    w = unittest.skip('why')(f)
    out['a_skipped_function_is_a_wrapper_with_its_name'] = (
        w is f, w.__name__, w.__qualname__, w.__doc__, w.__wrapped__ is f,
        w.__unittest_skip__, w.__unittest_skip_why__)
    try:
        w(1, b=3)
        out['calling_a_skipped_function_raises_SkipTest'] = 'returned'
    except unittest.SkipTest as e:
        out['calling_a_skipped_function_raises_SkipTest'] = (
            type(e).__name__, str(e), e.args)
    out['the_original_is_unmarked'] = (
        hasattr(f, '__unittest_skip__'), f(1, 3))

    bare = unittest.skip(f)
    out['bare_skip_of_a_function'] = (
        bare is f, bare.__name__, bare.__unittest_skip_why__)
    try:
        bare(1)
        out['calling_a_bare_skipped_function'] = 'returned'
    except unittest.SkipTest as e:
        out['calling_a_bare_skipped_function'] = str(e)

    out['skipIf_true_answers_a_decorator'] = (
        unittest.skipIf(True, 'r')(f) is f,
        unittest.skipIf(True, 'r')(f).__unittest_skip_why__)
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

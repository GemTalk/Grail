"""Fixture: TestCase is defined in unittest.case, as CPython's is.

Grail's unittest was one module, unittest/__init__.py, so TestCase's frames
said their module was 'unittest': a test method asking
``sys._getframemodulename(1)'' for the frame that called it got 'unittest'
where CPython answers 'unittest.case' (test_sys test_getframemodulename).
The body now lives in unittest/case.py and the package re-exports it.

CPython also splits TestSuite, TestLoader and the runner into modules of
their own; Grail keeps them in unittest.case, so their __module__ is not
checked here.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import sys
import unittest
import warnings
from unittest.case import SkipTest, TestCase, expectedFailure, skip

r = {}

r['testcase_lives_in_unittest_case'] = [TestCase.__module__, unittest.TestCase is unittest.case.TestCase,
                                        SkipTest is unittest.SkipTest, skip is unittest.skip,
                                        expectedFailure is unittest.expectedFailure]

seen = []


class Probe(unittest.TestCase):
    def test_caller_module(self):
        seen.append(sys._getframemodulename(1))
        seen.append(sys._getframe(1).f_globals['__name__'])


outcome = Probe('test_caller_module').run()
r['a_test_methods_caller_is_unittest_case'] = [seen, outcome.wasSuccessful()]

r['the_warnings_seam_is_there'] = unittest.case.warnings is warnings
r['the_package_exports'] = ['TestCase' in unittest.__all__, 'IsolatedAsyncioTestCase' in unittest.__all__,
                            hasattr(unittest, 'IsolatedAsyncioTestCase'), hasattr(unittest, 'TextTestRunner')]

EXPECTED = {
    'testcase_lives_in_unittest_case': ['unittest.case', True, True, True, True],
    'a_test_methods_caller_is_unittest_case': [['unittest.case', 'unittest.case'], True],
    'the_warnings_seam_is_there': True,
    'the_package_exports': [True, True, True, True],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-40s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)

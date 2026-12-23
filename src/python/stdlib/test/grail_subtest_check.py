# GRAIL: fixture for the CPython test harness's per-test scoring.
#
# NOT a vendored CPython module and NOT in the manifest -- see
# grail_selfcheck.py.  CPythonHarnessTestCase >> testRunOneScoresEachTestOnce
# hands each test below to _grail_harness.run_one, which must answer one
# verdict per test however many entries its TestResult holds:
#   SubtestCheck.test_two_failing_subtests -> one failure (two entries)
#   SubtestCheck.test_failure_then_error   -> one error (a failure beside it)
#
# A module rather than code the SUnit test evaluates: CPython's unittest
# cleans a traceback by reading each frame's f_globals, which a module gives.

import unittest


class SubtestCheck(unittest.TestCase):
    def test_two_failing_subtests(self):
        for i in (1, 2):
            with self.subTest(i=i):
                self.assertEqual(i, 0)

    def test_failure_then_error(self):
        with self.subTest(i=1):
            self.fail("x")
        raise ValueError("y")

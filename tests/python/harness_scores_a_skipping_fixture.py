"""Fixture: the CPython-suite harness scores a fixture's SkipTest as a skip.

CPython's suite counts a setUpModule or setUpClass that raises
unittest.SkipTest -- ResourceDenied is one, for a resource the run did not
enable -- as a skip, and runs none of the tests it covers
(Lib/unittest/suite.py).  Grail's per-test harness ran them anyway, as it
runs the tests of a fixture that FAILED, and they errored on what the fixture
would have made: test_largefile and test_robotparser scored ERROR for
resources that were simply not enabled.

A fixture that raises after registering a class cleanup is torn down
before the harness goes on, as CPython's TestSuite._handleClassSetUp runs
doClassCleanups after a failed setUpClass: the bare test that follows a
failed one sees the cleanup done, not a half-built fixture (#2825).

Each skip's reason is kept for the runner, which prints it beside the count.

Not self-running: it drives Grail's own harness, test/_grail_harness.py,
which CPython does not have.
"""

import types
import unittest
from test import _grail_harness as harness

r = {}


class SkippingClass(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        raise unittest.SkipTest('the resource is not enabled')

    def test_needs_the_fixture(self):
        self.assertTrue(self.made)


class FailingClass(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        raise RuntimeError('the fixture cannot be built here')

    def test_runs_without_it(self):
        pass


class HalfBuiltClass(unittest.TestCase):
    """setUpClass registers a cleanup, then raises: test_robotparser's
    server, bound and listening, whose thread never started."""
    events = []

    @classmethod
    def setUpClass(cls):
        cls.addClassCleanup(cls.events.append, 'cleanup')
        raise RuntimeError('raised after registering a cleanup')

    def test_sees_the_cleanup_done(self):
        self.events.append('test')


class HalfBuiltSkippingClass(unittest.TestCase):
    events = []

    @classmethod
    def setUpClass(cls):
        cls.addClassCleanup(cls.events.append, 'cleanup')
        raise unittest.SkipTest('skipped after registering a cleanup')

    def test_never_runs(self):
        self.events.append('test')


class PlainClass(unittest.TestCase):
    def test_plain(self):
        pass


class TwoSkippedSubtests(unittest.TestCase):
    def test_subtests(self):
        for i in range(2):
            with self.subTest(i=i):
                self.skipTest('reason %d' % i)


def module_with(fixture):
    module = types.ModuleType('fixture_module')
    if fixture is not None:
        module.setUpModule = fixture
    return module


def skipping_module_fixture():
    raise unittest.SkipTest('the module needs a resource')


r['a_class_fixture_that_skips'] = harness.run_one(SkippingClass('test_needs_the_fixture'))
r['the_reason_of_a_class_fixture'] = harness.skip_reasons()
r['a_class_fixture_that_fails'] = harness.run_one(FailingClass('test_runs_without_it'))
r['a_failed_fixture_is_cleaned_up_before_the_bare_test'] = [
    harness.run_one(HalfBuiltClass('test_sees_the_cleanup_done')), HalfBuiltClass.events]
r['a_skipping_fixture_is_cleaned_up'] = [
    harness.run_one(HalfBuiltSkippingClass('test_never_runs')), HalfBuiltSkippingClass.events]
skipping = module_with(skipping_module_fixture)
r['a_module_fixture_that_skips'] = [harness.setup_module(skipping), harness.run_one(PlainClass('test_plain'))]
r['the_reason_of_a_module_fixture'] = harness.skip_reasons()
harness.teardown_module(skipping)
plain = module_with(None)
r['the_next_module_runs'] = [harness.setup_module(plain), harness.run_one(PlainClass('test_plain'))]
r['a_test_that_ran_has_no_reason'] = harness.skip_reasons()
harness.teardown_module(plain)
r['one_reason_for_each_skip_counted'] = [
    harness.run_one(TwoSkippedSubtests('test_subtests'))[2], harness.skip_reasons()]

EXPECTED = {
    'a_class_fixture_that_skips': (0, 0, 1, ''),
    'a_class_fixture_that_fails': (0, 0, 0, ''),
    'a_failed_fixture_is_cleaned_up_before_the_bare_test': [(0, 0, 0, ''), ['cleanup', 'test']],
    'a_skipping_fixture_is_cleaned_up': [(0, 0, 1, ''), ['cleanup']],
    'a_module_fixture_that_skips': ['', (0, 0, 1, '')],
    'the_next_module_runs': ['', (0, 0, 0, '')],
    'the_reason_of_a_class_fixture': ['the resource is not enabled'],
    'the_reason_of_a_module_fixture': ['the module needs a resource'],
    'a_test_that_ran_has_no_reason': [],
    'one_reason_for_each_skip_counted': [2, ['reason 0', 'reason 1']],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))

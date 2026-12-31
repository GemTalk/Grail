# Fixture for CPythonHarnessTestCase>>testBigmemDecorators.
#
# test.support's @bigmemtest and @bigaddrspacetest are CPython's.  Without a
# memory limit (Grail's runner has no ``-M''):
#
#   * @bigmemtest calls the test with size 5147, a dry run;
#   * @bigmemtest(dry_run=False) skips the test;
#   * a bare @bigaddrspacetest skips it.
#
# In both spellings, the imported name and the attribute of ``support'', and
# the decorated method is still found by unittest's dir()-based loader.

import unittest

from test import support
from test.support import bigaddrspacetest, bigmemtest


class BigmemFixture:
    @bigmemtest(2**32, memuse=0.85)
    def test_name_form(self, size):
        return size

    @support.bigmemtest(size=2**31, memuse=0.1)
    def test_attr_form(self, size):
        return size

    @bigmemtest(size=2**31, memuse=2, dry_run=False)
    def test_no_dry_run(self, size):
        return 'ran'

    @bigaddrspacetest
    def test_addrspace_name(self):
        return 'ran'

    @support.bigaddrspacetest
    def test_addrspace_attr(self):
        return 'ran'


def _outcome(method):
    try:
        return method()
    except unittest.SkipTest as e:
        return 'skipped: ' + str(e)


NAMES = ['test_addrspace_attr', 'test_addrspace_name', 'test_attr_form',
         'test_name_form', 'test_no_dry_run']


def _run():
    f = BigmemFixture()
    return (
        _outcome(f.test_name_form),
        _outcome(f.test_attr_form),
        _outcome(f.test_no_dry_run),
        _outcome(f.test_addrspace_name),
        _outcome(f.test_addrspace_attr),
        [n for n in dir(f) if n.startswith('test_')] == NAMES,
        BigmemFixture.test_name_form.size == 2**32,
    )


RESULT = _run()

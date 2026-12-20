# GRAIL unittest: the package.  Everything it defines lives in unittest/case.py,
# as TestCase does in CPython's; see that module's docstring for why it moved
# and its header for how Grail's unittest differs from CPython's.  Re-exported
# here, so ``unittest.TestCase'' and ``from unittest import ...'' read the same
# objects as ``unittest.case.TestCase''.

# CPython's marker, read from a frame's globals by whoever trims a test's
# traceback to the test's own frames -- pytest's unittest plugin does.  The
# package carries it as CPython's does; the frames that matter are
# unittest.case's, which carries it too.
__unittest = True

from unittest import case
# Every name unittest/case.py defines, the private ones too: the package was
# that module until it moved, and code reads its names through either.
from unittest.case import (SkipTest, DIFF_OMITTED,
    _describe_exception, _exc_info, _module_cleanups, addModuleCleanup,
    enterModuleContext, doModuleCleanups, skip, skipIf, skipUnless,
    expectedFailure, TestResult, _AssertRaisesContext, _SubTest,
    _AssertWarnsContext, _AssertNotWarnsContext, strclass, TestCase,
    TestSuite, _FailedTest, TestLoader, defaultTestLoader,
    TextTestResult, TextTestRunner, main)

__all__ = case.__all__ + ["IsolatedAsyncioTestCase"]

# async_case does ``from unittest import TestCase'', which reaches back into this
# module while it is still executing -- fine, because by this line TestCase is
# bound.  CPython has the same cycle through unittest/case.py; the only
# difference is which file holds TestCase.
#
# Upstream does this LAZILY instead, through a PEP 562 module __getattr__, and
# says so in a comment: "IsolatedAsyncioTestCase will be imported lazily."  Grail
# has no PEP 562 -- measured, a module-level __getattr__ is never consulted -- so
# the import has to be eager here.  What that would otherwise cost is paid for in
# async_case instead, which imports asyncio lazily so that ``import unittest''
# stays as cheap as it was.  Implementing PEP 562 is what would let this line go
# back to upstream's form.
from unittest.async_case import IsolatedAsyncioTestCase

# The submodules CPython's package imports as it initialises, so that
# ``unittest.loader'', ``unittest.result'' and ``unittest.runner'' are
# attributes after a bare ``import unittest'', as they are there.  Each is a
# seam onto names defined above, so importing them costs next to nothing.
from unittest import loader, result, runner

"""GRAIL: unittest.loader, the module CPython defines TestLoader in.

Grail defines TestLoader, and the helpers its discovery shares, in
unittest/case.py.  TestLoader's ``__module__'' names this module, as CPython's
does, so this module exists to make that name resolve: code that reads
``unittest.loader.TestLoader'', or imports the module to override one of its
helpers, finds the same objects.  Like unittest/result.py, it is a seam, not a
port.
"""

from unittest.case import (TestLoader, defaultTestLoader, _FailedTest,
    _make_failed_import_test, _make_failed_load_tests, _make_failed_test,
    _make_skipped_test, _splitext)

# GRAIL: expose the vendored `mock` module as `unittest.mock`.
#
# `from unittest import mock` and `import unittest.mock` are used by some
# CPython test modules (test_int, test_functools).  The implementation
# lives in the top-level mock.py (exercised by MockTestCase).
#
# This module answers the mock module ITSELF, not a copy of its names:
# ``unittest.mock is mock`` has to hold however the name was first reached.
# mock.py registers itself as ``unittest.mock`` when its body runs, but when
# this file is loaded instead -- the sys.modules entry is gone, as it is after
# a canonical-registry restore -- a re-export made a second module, and
# ``sys.modules["unittest.mock"] is sys.modules["mock"]`` was False.  So the
# entry is replaced here, as CPython permits a module to do during its own
# import.  The import answers what the entry holds once this body has run,
# and binds it on the package, as CPython's does (#3428).

import sys as _sys

import mock as _mock

_sys.modules[__name__] = _mock

"""A library that blames its CALLER, with stacklevel=2, for warning_stacklevel_attribution.

The warn() call is in THIS module and the blamed frame is the caller's, so a
filter's ``module=`` and ``lineno=`` can tell which of the two a runtime
matches them against.  CPython matches the blamed frame: that is how
test_argparse scopes an ``ignore`` of argparse.FileType's deprecation to its
own module.
"""

import warnings


def deprecated_api():
    warnings.warn("lib api is deprecated", PendingDeprecationWarning,
                  stacklevel=2)

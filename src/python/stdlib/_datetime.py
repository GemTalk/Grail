"""Grail's ``_datetime``: the name of CPython's C datetime accelerator.

CPython's datetime.py re-exports ``_datetime`` when the C module is built and
falls back to ``_pydatetime`` otherwise. Grail's datetime is native, so this
module provides the same classes under the accelerator's name. test_types
imports it at module level.

``datetime_CAPI`` is a capsule, as CPython's is (types.CapsuleType, named
"datetime.datetime_CAPI"), so code that checks for it finds it. It is opaque.
C extensions get the datetime C API from the shim through
``PyCapsule_Import``, not through this object (see _types.py).
"""

from datetime import (MAXYEAR, MINYEAR, UTC, date, datetime, time, timedelta,
                      timezone, tzinfo)

import _types

datetime_CAPI = _types._capsule('datetime.datetime_CAPI')

del _types

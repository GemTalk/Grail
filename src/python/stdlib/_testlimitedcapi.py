# GRAIL stub for CPython's test-only `_testlimitedcapi` C extension.
#
# CPython builds `_testlimitedcapi` (Modules/_testlimitedcapi/) as part of its
# test suite to exercise the Limited API.  Grail has no such extension, so
# test.test_bytes -- whose ByteArrayTest class body does
# `_testlimitedcapi = import_helper.import_module('_testlimitedcapi')` -- would
# otherwise SkipTest the ENTIRE module at import time.
#
# test_bytes uses three thin wrappers over the abstract sequence protocol
# (PySequence_GetItem / SetItem / DelItem), and test_class uses
# object_hasattrstring (PyObject_HasAttrString).  Pure-Python equivalents
# suffice; nothing else in the vendored suite references the module.

import sys

__all__ = ['sequence_getitem', 'sequence_setitem', 'sequence_delitem',
           'object_hasattrstring']


def sequence_getitem(obj, i):
    "PySequence_GetItem(obj, i)"
    return obj[i]


def sequence_setitem(obj, i, value):
    "PySequence_SetItem(obj, i, value)"
    obj[i] = value


def sequence_delitem(obj, i):
    "PySequence_DelItem(obj, i)"
    del obj[i]


def object_hasattrstring(obj, name):
    """PyObject_HasAttrString(obj, name): 1 or 0, with name as bytes.

    An error other than AttributeError is not propagated: CPython hands it to
    sys.unraisablehook and answers 0 (Objects/object.c PyObject_HasAttrString).
    """
    try:
        getattr(obj, name.decode('utf-8'))
    except AttributeError:
        return 0
    except Exception as exc:
        sys.unraisablehook(type('UnraisableHookArgs', (), {
            'exc_type': type(exc), 'exc_value': exc,
            'exc_traceback': exc.__traceback__,
            'err_msg': 'Exception ignored in PyObject_HasAttrString(); consider '
                       'using PyObject_HasAttrStringWithError(), '
                       'PyObject_GetOptionalAttrString() or '
                       'PyObject_GetAttrString()',
            'object': None})())
        return 0
    return 1

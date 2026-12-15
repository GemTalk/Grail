"""GRAIL ``_types``: the one type ``types`` cannot define for itself.

CPython 3.14's types.py begins ``from _types import *``. The C module ``_types``
holds every type ``types`` names. When it is missing, types.py derives each type
from a live object instead (``FunctionType = type(_f)``, and so on). Only one
type has no such object: ``CapsuleType``, the type of the capsules C extensions
use to hand each other C pointers. So the pure-Python ``types`` has no
``CapsuleType``, and test_types checks this by importing ``types`` with
``_types`` blocked (``test_names``).

Grail's types.py defines all the other types itself. This module holds only
``CapsuleType``, and types.py imports it from here. So, as in CPython, ``types``
has ``CapsuleType`` when ``_types`` can be imported and lacks it when it cannot.

Grail makes one capsule, ``_datetime.datetime_CAPI``. It is opaque, like any
capsule seen from Python. A C extension that imports the datetime C API with
``PyCapsule_Import("datetime.datetime_CAPI")`` gets the shim's own table
(src/c/shim/cpython.cc); the shim does not read this object.
"""


def _not_a_base(name):
    """``__init_subclass__`` for a type CPython implements in C without
    Py_TPFLAGS_BASETYPE, as _typing.py spells it for TypeVar."""
    def __init_subclass__(cls, *args, **kwargs):
        raise TypeError(f"type '{name}' is not an acceptable base type")
    return classmethod(__init_subclass__)


class PyCapsule:
    # CPython's doc string, word for word (Objects/capsule.c).
    __doc__ = '''Capsule objects let you wrap a C "void *" pointer in a Python
object.  They're a way of passing data through the Python interpreter
without creating your own custom type.

Capsules are used for communication between extension modules.
They provide a way for an extension module to export a C interface
to other extension modules, so that extension modules can use the
Python import mechanism to link to one another.
'''

    __slots__ = ('___capsuleName___',)

    __init_subclass__ = _not_a_base('PyCapsule')

    def __new__(cls, *args, **kwargs):
        raise TypeError("cannot create 'PyCapsule' instances")

    def __repr__(self):
        # object.__new__(CapsuleType) is refused in CPython but makes a
        # nameless capsule here, so read the name as C reads a NULL one.
        name = getattr(self, '___capsuleName___', None)
        shown = 'NULL' if name is None else '"%s"' % name
        return '<capsule object %s at %#x>' % (shown, id(self))

    def __reduce_ex__(self, protocol):
        raise TypeError("cannot pickle 'PyCapsule' object")


PyCapsule.__module__ = 'builtins'
CapsuleType = PyCapsule
del PyCapsule


def _capsule(name):
    """A new capsule called ``name``, a str or None, as C's PyCapsule_New
    names it. Its type refuses Python callers, so this builds it directly."""
    capsule = object.__new__(CapsuleType)
    capsule.___capsuleName___ = name
    return capsule

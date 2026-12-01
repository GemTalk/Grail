"""Helper for enum_metaclass_reimport.py (#2322): an enum whose base names a
Python metaclass, and a subclass that writes no ``metaclass='' and so
inherits it.  Imported more than once in one process; each import logs what
the metaclass's __new__ sees into ``sys._grail_2322_log``.
"""
import sys
from enum import EnumMeta, StrEnum

LOG = sys.__dict__.setdefault('_grail_2322_log', [])


class IDM(EnumMeta):
    # Which import built this metaclass: read through a class that is an
    # instance of it (``E2.GENERATION''), it says which IDM E2 dispatches to.
    GENERATION = getattr(sys, '_grail_2322_generation', 0)

    def __new__(metacls, cls, bases, classdict, **kwds):
        LOG.append((cls, metacls is IDM))
        return super().__new__(metacls, cls, bases, classdict, **kwds)


class IDE(StrEnum, metaclass=IDM):
    pass


class E2(IDE):
    A = 'a'
    B = 'b'


class E3(IDE):
    C = 'c'

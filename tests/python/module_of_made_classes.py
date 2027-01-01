"""A class that type() or the functional Enum API makes has a __module__ of its
own, also on a built-in base from another module (#3944).

Every expected answer is CPython 3.14's.
"""
import functools
import io
import pickle
from datetime import date, datetime, time, timedelta, tzinfo
from enum import Enum

r = {}
BASES = (date, datetime, time, timedelta, tzinfo, io.BytesIO, io.StringIO, io.FileIO,
         functools.partial, int, dict, object)

for base in BASES:
    Y = type('Y', (base,), {})
    first = Y.__module__ == __name__
    Y.__module__ = 'zz'
    Z = type('Z', (base,), {'__module__': 'mm'})
    r[base.__name__] = (first, Y.__module__, Y.__dict__['__module__'], Z.__module__,
                        type('W', (Z,), {}).__module__ == __name__, base.__module__)


class Stated(date):
    pass


class Renamed(date):
    __module__ = 'renamed'


r['a class statement'] = (Stated.__module__ == __name__, Renamed.__module__,
                          type('A', (Stated,), {}).__module__ == __name__,
                          type('B', (Renamed,), {}).__module__ == __name__)
Made = type('Made', (date,), {})
E = Enum('E', {'A': (2026, 1, 2)}, type=date, module=__name__)
F = Enum('F', {'A': (2026, 1, 2)}, type=date)
G = Enum('G', {'A': (2026, 1, 2)}, type=date, module='elsewhere')
r['enum'] = (E.__module__ == __name__, F.__module__ == __name__, G.__module__)
r['pickle'] = [pickle.loads(pickle.dumps(x)) == x and type(pickle.loads(pickle.dumps(x))) is type(x)
               for x in (Made(2026, 1, 2), E.A)]
r['repr'] = (repr(type('R', (date,), {'__module__': 'mm'})), repr(type('S', (io.BytesIO,), {'__module__': 'mm'})),
             repr(type('T', (date,), {'__module__': 'mm'})(2026, 1, 2)))

EXPECTED = {
    'date':
        (True, 'zz', 'zz', 'mm', True, 'datetime'),
    'datetime':
        (True, 'zz', 'zz', 'mm', True, 'datetime'),
    'time':
        (True, 'zz', 'zz', 'mm', True, 'datetime'),
    'timedelta':
        (True, 'zz', 'zz', 'mm', True, 'datetime'),
    'tzinfo':
        (True, 'zz', 'zz', 'mm', True, 'datetime'),
    'BytesIO':
        (True, 'zz', 'zz', 'mm', True, '_io'),
    'StringIO':
        (True, 'zz', 'zz', 'mm', True, '_io'),
    'FileIO':
        (True, 'zz', 'zz', 'mm', True, '_io'),
    'partial':
        (True, 'zz', 'zz', 'mm', True, 'functools'),
    'int':
        (True, 'zz', 'zz', 'mm', True, 'builtins'),
    'dict':
        (True, 'zz', 'zz', 'mm', True, 'builtins'),
    'object':
        (True, 'zz', 'zz', 'mm', True, 'builtins'),
    'a class statement':
        (True, 'renamed', True, True),
    'enum':
        (True, True, 'elsewhere'),
    'pickle':
        [True, True],
    'repr':
        ("<class 'mm.R'>", "<class 'mm.S'>", 'T(2026, 1, 2)'),
}


def mismatches():
    return ['%s: %r, CPython %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


if __name__ == '__main__':
    for k in sorted(set(r) | set(EXPECTED)):
        print('OK  ' if r.get(k) == EXPECTED.get(k) else 'FAIL', k)
    for line in mismatches():
        print(line)

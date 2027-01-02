"""``from m import f'' answers what the module holds, for a function too."""

import functools
import math
import sys
import time
import types
from unittest import mock

r = {}


def fake(*a):
    return 'fake', a


def sleep():
    from time import sleep

    return sleep


def several():
    from math import floor as f, pi, sqrt

    return [f is fake, pi, sqrt is fake]


before = sleep()
r['the function'] = [before is time.sleep, before.__name__]
with mock.patch('time.sleep', fake):
    r['patched'] = [sleep() is fake, time.sleep is fake, sleep()(3)]
r['and back'] = [sleep() is fake, sleep().__name__]

old = math.floor
math.floor = fake
try:
    r['assigned'] = several()
    ns = {}
    exec('from math import floor\nfrom math import *\nhere = floor', ns)
    r['in exec'] = [ns['here'] is fake, ns['floor'] is fake]
finally:
    math.floor = old
r['restored'] = several()[0]

with mock.patch.object(functools, 'cmp_to_key', None):
    from functools import cmp_to_key

    r['None'] = cmp_to_key is None

stand_in = types.ModuleType('math')
stand_in.floor = fake
with mock.patch.dict(sys.modules, math=stand_in):
    from math import floor

    r['another module'] = floor is fake
    try:
        from math import sqrt
    except ImportError as e:
        r['without the name'] = [e.name, str(e).startswith("cannot import name 'sqrt' from 'math'")]
from math import floor, sqrt

r['the real one again'] = [floor(2.5), sqrt(4)]


# CPython 3.14.
EXPECTED = {
    'the function': [True, 'sleep'],
    'patched': [True, True, ('fake', (3,))],
    'and back': [False, 'sleep'],
    'assigned': [True, 3.141592653589793, False],
    'in exec': [True, True],
    'restored': False,
    'None': True,
    'another module': True,
    'without the name': ['math', True],
    'the real one again': [2, 2.0],
}


def mismatches():
    """The names of the checks whose result is not CPython's."""
    return sorted(
        k for k in set(r) | set(EXPECTED) if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]
    )


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k, 'missing')
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('FAIL %s is not in EXPECTED' % extra)

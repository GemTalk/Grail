"""A star import of a native module binds its names over the builtins, for a name
that is read as well as one that is called (#3741).
"""

import builtins
import math
import posix
import sys

# A name read before the star import is still the builtin.
before = pow is builtins.pow, open is builtins.open

from math import *
from posix import *

r = {}
r['before'] = before
r['read'] = pow is math.pow, open == posix.open, open is builtins.open
r['called'] = pow(2, 3), type(open('/', 0)).__name__
r['in a display'] = {pow} == {math.pow}, [open] == [posix.open], {open, stat} <= {posix.open, posix.stat}
r['in globals'] = 'pow' in globals(), globals()['pow'] is math.pow


def read():
    return pow is math.pow, open == posix.open


class InAClass:
    p = pow
    o = [open]


r['in a function'] = read()
r['in a lambda'] = (lambda: pow is math.pow)()
r['in a comprehension'] = [pow is math.pow for _ in 'a']
r['in a class'] = InAClass.p is math.pow, InAClass.o == [posix.open]
r['as an argument'] = list(map(pow, [2, 3], [2, 2]))
# A builtin that neither module has.
r['others'] = len is builtins.len, len('abc'), sum is builtins.sum
del pow
r['deleted'] = pow is builtins.pow, pow(2, 3), read()[0]


def shadow(open):
    return open


r['a parameter'] = shadow(1)

EXPECTED = {
    'before': (True, True),
    'read': (True, True, False),
    'called': (8.0, 'int'),
    'in a display': (True, True, True),
    'in globals': (True, True),
    'in a function': (True, True),
    'in a lambda': True,
    'in a comprehension': [True],
    'in a class': (True, True),
    'as an argument': [4.0, 9.0],
    'others': (True, 3, True),
    'deleted': (True, 8, False),
    'a parameter': 1,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

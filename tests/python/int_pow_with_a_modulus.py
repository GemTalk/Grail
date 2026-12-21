"""``int.__pow__(self, exp, mod)`` called directly is CPython's long_pow.

Builtin ``pow(x, y, z)`` was already right; the dunder was not (#2886).  It
computed ``(self raisedTo: exp) \\\\ mod`` whatever the operands were:

    (2).__pow__(object(), 3)   # CPython NotImplemented; Grail an uncatchable
                               # ArgumentTypeError that killed the gem
    (2).__pow__(3, 0)          # ValueError; Grail an uncatchable ZeroDivide
    (2).__pow__(-1, 5)         # 3 (the modular inverse); Grail Fraction(1, 2)
    (3).__pow__(2**200, 1000003)   # 552269; Grail overflowed computing 3**2**200

An exponent or modulus that is no int answers NotImplemented, a zero modulus is
CPython's ValueError, a negative exponent takes the base's modular inverse, and
the result has the modulus's sign.  Each case runs in its own lambda, and an
exception is recorded as its type and message.  Every expectation was measured
against CPython 3.14.8 with ``--emit``.
"""

import sys

RESULTS = {}


class I(int):
    pass


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


CASES = {
    'exponent not an int': lambda: (2).__pow__(object(), 3),
    'modulus not an int': lambda: (2).__pow__(3, object()),
    'float exponent': lambda: (2).__pow__(3.0, 5),
    'str modulus': lambda: (2).__pow__(3, 'x'),
    'zero modulus': lambda: (2).__pow__(3, 0),
    'negative exponent': lambda: (2).__pow__(-1, 5),
    'negative exponent, base not invertible': lambda: (2).__pow__(-1, 4),
    'negative modulus': lambda: (2).__pow__(10, -7),
    'negative base': lambda: (-2).__pow__(3, 5),
    'modulus 1': lambda: (2).__pow__(3, 1),
    'bool exponent': lambda: (2).__pow__(True, 5),
    'bool modulus': lambda: (2).__pow__(3, True),
    'huge exponent': lambda: (3).__pow__(2 ** 200, 1000003),
    'None modulus': lambda: (2).__pow__(3, None),
    'int subclass receiver, negative exponent': lambda: I(2).__pow__(-1, 5),
    'int subclass receiver, zero modulus': lambda: I(2).__pow__(3, 0),
    'int subclass receiver, exponent not an int': lambda: I(2).__pow__(object(), 5),
    'int subclass modulus': lambda: (2).__pow__(3, I(5)),
    'rpow, base not an int': lambda: (3).__rpow__(object(), 5),
    'rpow, modulus not an int': lambda: (3).__rpow__(2, object()),
    'rpow, zero modulus': lambda: (3).__rpow__(2, 0),
    'rpow, negative exponent': lambda: (-1).__rpow__(2, 5),
    'rpow, base not invertible': lambda: (-1).__rpow__(2, 4),
    'rpow': lambda: (3).__rpow__(2, 5),
    'rpow, huge exponent': lambda: (2 ** 200).__rpow__(3, 1000003),
    'rpow, None modulus': lambda: (3).__rpow__(2, None),
    'builtin pow, negative exponent': lambda: pow(2, -1, 5),
    'builtin pow, int subclasses': lambda: pow(I(2), 10, I(7)),
}

ACTUAL = {name: outcome(fn) for name, fn in CASES.items()}

EXPECTED = {'exponent not an int': NotImplemented,
            'modulus not an int': NotImplemented,
            'float exponent': NotImplemented,
            'str modulus': NotImplemented,
            'zero modulus': 'ValueError: pow() 3rd argument cannot be 0',
            'negative exponent': 3,
            'negative exponent, base not invertible': 'ValueError: base is not invertible for the given '
                                                      'modulus',
            'negative modulus': -5,
            'negative base': 2,
            'modulus 1': 0,
            'bool exponent': 2,
            'bool modulus': 0,
            'huge exponent': 552269,
            'None modulus': 8,
            'int subclass receiver, negative exponent': 3,
            'int subclass receiver, zero modulus': 'ValueError: pow() 3rd argument cannot be 0',
            'int subclass receiver, exponent not an int': NotImplemented,
            'int subclass modulus': 3,
            'rpow, base not an int': NotImplemented,
            'rpow, modulus not an int': NotImplemented,
            'rpow, zero modulus': 'ValueError: pow() 3rd argument cannot be 0',
            'rpow, negative exponent': 3,
            'rpow, base not invertible': 'ValueError: base is not invertible for the given modulus',
            'rpow': 3,
            'rpow, huge exponent': 552269,
            'rpow, None modulus': 8,
            'builtin pow, negative exponent': 3,
            'builtin pow, int subclasses': 2}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            if got is True:
                print('OK', name)
            else:
                print('FAIL', name, got)

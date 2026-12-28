"""Ordering two lists or tuples finds the first difference by Python equality.

To order two sequences, CPython's list_richcompare and tuple_richcompare
look for the first pair of elements that are not equal, by
PyObject_RichCompareBool(v, w, Py_EQ): identity, then the element's
``__eq__``.  Only that pair is then compared with the operator.  Grail
looked for it with a Smalltalk ``=``, so a NaN never matched itself, an
element whose ``__eq__`` answers True was ordered anyway, True did not match
1, and two strs that differ in code points but not under Unicode collation
matched (#3397).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name and message."""
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


nan = float('nan')

r['a NaN element is equal to itself'] = [
    outcome(lambda: (nan,) <= (nan,)),
    outcome(lambda: [nan] <= [nan]),
    outcome(lambda: (nan, 1) < (nan, 2)),
    outcome(lambda: [nan, 1] < [nan, 2]),
    outcome(lambda: (nan,) < (nan,)),
    outcome(lambda: [nan] >= [nan]),
]


class Same:
    """Equal to everything, orderable against nothing."""

    def __eq__(self, other):
        return True

    __hash__ = None


r['an element __eq__ decides equality'] = [
    outcome(lambda: (Same(), 1) < (Same(), 2)),
    outcome(lambda: [Same(), 1] < [Same(), 2]),
    outcome(lambda: (Same(),) <= (Same(),)),
    outcome(lambda: [Same()] > [Same()]),
]

r['True is equal to 1'] = [
    outcome(lambda: (True, 2) < (1, 3)),
    outcome(lambda: [True, 2] < [1, 3]),
    outcome(lambda: (1, 2) <= (1.0, 2)),
]

composed, decomposed = '\u00e9', 'e\u0301'
r['strs are equal by code point'] = [
    outcome(lambda: (decomposed, 2) < (composed, 1)),
    outcome(lambda: (composed, 1) < (decomposed, 2)),
    outcome(lambda: [composed, 1] > [decomposed, 2]),
]

r['a str is not equal to bytes'] = [
    outcome(lambda: ['a', 1] < [b'a', 2]),
    outcome(lambda: ('a', 1) < (b'a', 2)),
]

r['nested sequences'] = [
    outcome(lambda: ((1, nan), 1) < ((1, nan), 2)),
    outcome(lambda: [[nan], 1] < [[nan], 2]),
    outcome(lambda: [(Same(),), 1] < [(Same(),), 2]),
]

log = []


class Logged:
    """Records which of its comparisons run."""

    def __init__(self, name):
        self.name = name

    def __eq__(self, other):
        log.append('%s == %s' % (self.name, other.name))
        return False

    def __lt__(self, other):
        log.append('%s < %s' % (self.name, other.name))
        return True

    __hash__ = None


outcome(lambda: (Logged('a'), 1) < (Logged('b'), 2))
r['the first pair is compared with == and then the operator'] = log

shrink_a, shrink_b = [], []


class Clears:
    """Empties both lists from its __eq__, as bpo-38588's test does."""

    def __eq__(self, other):
        del shrink_a[:]
        del shrink_b[:]
        return False

    __hash__ = None


def compare_cleared(op):
    shrink_a[:] = [Clears(), 1]
    shrink_b[:] = [Clears(), 2]
    return outcome(lambda: op(shrink_a, shrink_b))


r['lists an element __eq__ empties compare by their sizes'] = [
    compare_cleared(lambda x, y: x < y),
    compare_cleared(lambda x, y: x <= y),
]

r['ordinary ordering is unchanged'] = [
    outcome(lambda: (1, 2) < (1, 3)),
    outcome(lambda: [1, 2] < [1, 2, 0]),
    outcome(lambda: ('a', 'b') > ('a',)),
    outcome(lambda: b'ab' < b'ac'),
    outcome(lambda: (1, 'a') < (1, 2)),
    outcome(lambda: (1, 2) < [1, 3]),
]

EXPECTED = {
    'True is equal to 1': [True, True, True],
    'a NaN element is equal to itself': [True, True, True, True, False, True],
    'a str is not equal to bytes': ["TypeError: '<' not supported between instances of 'str' and 'bytes'", "TypeError: '<' not supported between instances of 'str' and 'bytes'"],
    'an element __eq__ decides equality': [True, True, True, False],
    'lists an element __eq__ empties compare by their sizes': [False, True],
    'nested sequences': [True, True, True],
    'ordinary ordering is unchanged': [True, True, True, True, "TypeError: '<' not supported between instances of 'str' and 'int'", "TypeError: '<' not supported between instances of 'tuple' and 'list'"],
    'strs are equal by code point': [True, False, True],
    'the first pair is compared with == and then the operator': ['a == b', 'a < b'],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

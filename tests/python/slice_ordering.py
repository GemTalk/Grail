"""Slices are ordered by their (start, stop, step) tuples.

CPython's slice_richcompare answers all six comparisons by packing each
slice's bounds into a tuple and comparing the tuples, so
``slice(1, 2) < slice(1, 3)`` is True and ``sorted()`` orders a list of
slices.  Grail's slice had only ``__eq__``: ``<``, ``<=``, ``>`` and ``>=``
read object's, which answers NotImplemented, so every ordering raised
TypeError.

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


r['operators order by (start, stop, step)'] = [
    outcome(lambda: slice(1, 2) < slice(1, 3)),
    outcome(lambda: slice(1, 3) > slice(1, 2)),
    outcome(lambda: slice(1, 2, 1) <= slice(1, 2, 2)),
    outcome(lambda: slice(2) >= slice(1)),
    outcome(lambda: slice(0, 5) < slice(1, 0)),
    outcome(lambda: slice(1, 2, 3) < slice(1, 2, 3)),
    outcome(lambda: slice(1, 2, 3) <= slice(1, 2, 3)),
    outcome(lambda: slice(1, 2, 3) >= slice(1, 2, 3)),
    outcome(lambda: slice(None, 2) < slice(None, 3)),
    outcome(lambda: slice(1, 2) != slice(1, 2)),
    outcome(lambda: slice(1, 2) != slice(1, 3)),
]

r['sorted orders slices'] = outcome(lambda: [repr(s) for s in sorted(
    [slice(3, 4), slice(1, 5), slice(1, 2, 1), slice(0, 9, 2), slice(1, 2, -1)])])

r['bounds compare as Python values'] = [
    outcome(lambda: slice(1, 2) == slice(1.0, 2.0)),
    outcome(lambda: slice(1, 2) < slice(1.0, 2.5)),
    outcome(lambda: slice('a', 'b') < slice('a', 'c')),
    outcome(lambda: slice((1, 2)) > slice((1, 1))),
]

r['bounds that cannot be ordered raise'] = [
    outcome(lambda: slice(1, 2) < slice(None, 2)),
    outcome(lambda: slice(1, 'a') >= slice(1, 2)),
]

r['a non-slice is NotImplemented'] = [
    slice.__lt__(slice(1), 1) is NotImplemented,
    slice.__le__(slice(1), 1) is NotImplemented,
    slice.__gt__(slice(1), 1) is NotImplemented,
    slice.__ge__(slice(1), 1) is NotImplemented,
    slice.__eq__(slice(1), 1) is NotImplemented,
    slice.__ne__(slice(1), 1) is NotImplemented,
    outcome(lambda: slice(1) == 1),
    outcome(lambda: slice(1) != 1),
    outcome(lambda: slice(1) < 1),
    outcome(lambda: 1 >= slice(1)),
]


class Above:
    """Orders above anything, through the reflected operation."""

    def __gt__(self, other):
        return 'Above.__gt__'

    def __le__(self, other):
        return 'Above.__le__'


r['the reflected operation runs'] = [
    outcome(lambda: slice(1) < Above()),
    outcome(lambda: slice(1) >= Above()),
]

nan = float('nan')
same = slice(nan)
r['the same slice is equal to itself'] = [
    outcome(lambda: same < same), outcome(lambda: same <= same),
    outcome(lambda: same > same), outcome(lambda: same >= same),
    same == same, same != same]

r['the methods are slice own'] = [
    name in vars(slice)
    for name in ('__lt__', '__le__', '__gt__', '__ge__', '__eq__', '__ne__')]

EXPECTED = {
    'a non-slice is NotImplemented': [True, True, True, True, True, True, False, True, "TypeError: '<' not supported between instances of 'slice' and 'int'", "TypeError: '>=' not supported between instances of 'int' and 'slice'"],
    'bounds compare as Python values': [True, True, True, True],
    'bounds that cannot be ordered raise': ["TypeError: '<' not supported between instances of 'int' and 'NoneType'", "TypeError: '>=' not supported between instances of 'str' and 'int'"],
    'operators order by (start, stop, step)': [True, True, True, True, True, False, True, True, True, False, True],
    'sorted orders slices': ['slice(0, 9, 2)', 'slice(1, 2, -1)', 'slice(1, 2, 1)', 'slice(1, 5, None)', 'slice(3, 4, None)'],
    'the methods are slice own': [True, True, True, True, True, True],
    'the reflected operation runs': ['Above.__gt__', 'Above.__le__'],
    'the same slice is equal to itself': [False, True, False, True, True, False],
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

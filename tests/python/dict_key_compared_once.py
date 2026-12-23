"""A dict compares a key with ``__eq__`` once per lookup, as CPython does.

Grail asked the table twice: ``includesKey:`` and then ``at:``, for ``d[k]``,
``d.get(k)``, ``d.setdefault(k)`` and for every key of ``d1 == d2``; and
``d[k] = v`` probed for the key before storing it.  A key equal to the stored
one but not identical with it had its ``__eq__`` run twice.  Anything that
counts the calls sees that, and so does an ``__eq__`` with a side effect:
test_ordered_dict's test_issue119004_attribute_error deletes a key from
inside the second call, which must be OrderedDict.__eq__'s order check and
not dict equality.

Not covered, because Grail still differs: ``d.pop(k)`` and ``del d[k]``
compare more than once, and storing under an equal key replaces the key object
in the table while the order list keeps the original, so a later ``items()``
or ``values()`` walk compares the two with ``__eq__``.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import operator
import sys
from collections import OrderedDict
from test.support import import_helper

# The pure-Python OrderedDict, as test_ordered_dict's PurePythonOrderedDictTests
# loads it: CPython's C one raises RuntimeError where this one meets the
# unlinked node.  Grail has only this one.
py_coll = import_helper.import_fresh_module('collections',
                                            blocked=['_collections'])

r = {}


class Key:
    """Equal by value, hashed by value, and counts its __eq__ calls."""
    calls = 0

    def __init__(self, v):
        self.v = v

    def __hash__(self):
        return hash(self.v)

    def __eq__(self, other):
        Key.calls += 1
        return isinstance(other, Key) and self.v == other.v


def calls(f):
    """f's answer (or its exception's type name) and the __eq__ calls it made."""
    Key.calls = 0
    try:
        answer = f()
    except Exception as e:
        answer = type(e).__name__
    return [answer, Key.calls]


def fresh():
    return {Key(1): 'a', Key(2): 'b'}


d = fresh()
r['d1 == d2'] = calls(lambda: d == fresh())
r['d1 != d2'] = calls(lambda: d != fresh())
r['d[k]'] = calls(lambda: d[Key(1)])
r['d[k] missing'] = calls(lambda: d[Key(3)])
r['d.get(k)'] = calls(lambda: d.get(Key(2)))
r['d.get(k, default) missing'] = calls(lambda: d.get(Key(3), 'z'))
r['k in d'] = calls(lambda: Key(1) in d)
r['d.setdefault(k) present'] = calls(lambda: d.setdefault(Key(1), 'z'))
r['d.setdefault(k) missing'] = calls(lambda: fresh().setdefault(Key(3), 'z'))


present = fresh()


def store_present():
    present[Key(1)] = 'A'


r['d[k] = v present'] = calls(store_present)
r['d[k] = v present, the value'] = sorted(
    (k.v, v) for k, v in present.items())


def store_missing():
    e = fresh()
    e[Key(3)] = 'c'
    return [k.v for k in e]


r['d[k] = v missing keeps order'] = calls(store_missing)


class Sub(dict):
    pass


r['dict subclass s[k]'] = calls(lambda: Sub(fresh())[Key(2)])
r['OrderedDict o[k]'] = calls(lambda: OrderedDict(fresh())[Key(2)])

nan = float('nan')
r['{nan: 1} == {nan: 1}, one nan'] = {nan: 1} == {nan: 1}


class TriggerOnSecondEq:
    """test_ordered_dict's _TriggerSideEffectOnEqual: every instance is one
    key, and the second __eq__ call runs side_effect."""
    count = 0
    trigger = 1

    def __eq__(self, other):
        if self.__class__.count == self.__class__.trigger:
            self.side_effect()
        self.__class__.count += 1
        return True

    def __hash__(self):
        return -1


def ordered_dict_mutated_by_eq():
    class K(TriggerOnSecondEq):
        def side_effect(self):
            del dict1[TODEL]

    TODEL = K()
    dict1 = py_coll.OrderedDict(dict.fromkeys((0, TODEL, 4.2)))
    dict2 = py_coll.OrderedDict(dict.fromkeys((0, K(), 4.2)))
    try:
        operator.eq(dict1, dict2)
        outcome = 'no exception'
    except AttributeError as e:
        outcome = 'AttributeError: %s' % e
    return [outcome, K.count, list(dict1)]


r['OrderedDict == whose key __eq__ deletes'] = ordered_dict_mutated_by_eq()


def dict_eq_mutated_by_eq():
    """dict == itself makes ONE comparison per key, so the side effect of the
    second key's first comparison is all that happens."""
    class K(TriggerOnSecondEq):
        trigger = 0

        def side_effect(self):
            pass

    a = dict.fromkeys((0, K(), 4.2))
    b = dict.fromkeys((0, K(), 4.2))
    return [a == b, K.count]


r['dict == counts one comparison per key'] = dict_eq_mutated_by_eq()


EXPECTED = {
    'OrderedDict == whose key __eq__ deletes': ["AttributeError: 'NoneType' object has no attribute 'key'", 2, [0, 4.2]],
    'OrderedDict o[k]': ['b', 1],
    'd.get(k)': ['b', 1],
    'd.get(k, default) missing': ['z', 0],
    'd.setdefault(k) missing': ['z', 0],
    'd.setdefault(k) present': ['a', 1],
    'd1 != d2': [False, 2],
    'd1 == d2': [True, 2],
    'd[k]': ['a', 1],
    'd[k] = v missing keeps order': [[1, 2, 3], 0],
    'd[k] = v present': [None, 1],
    'd[k] = v present, the value': [(1, 'A'), (2, 'b')],
    'd[k] missing': ['KeyError', 0],
    'dict == counts one comparison per key': [True, 1],
    'dict subclass s[k]': ['b', 1],
    'k in d': [True, 1],
    '{nan: 1} == {nan: 1}, one nan': True,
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

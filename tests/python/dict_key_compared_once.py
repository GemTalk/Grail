"""A dict compares a key with ``__eq__`` once per lookup, as CPython does.

Grail asked the table twice: ``includesKey:`` and then ``at:``, for ``d[k]``,
``d.get(k)``, ``d.setdefault(k)`` and for every key of ``d1 == d2``; and
``d[k] = v`` probed for the key before storing it.  A key equal to the stored
one but not identical with it had its ``__eq__`` run twice.  Anything that
counts the calls sees that, and so does an ``__eq__`` with a side effect:
test_ordered_dict's test_issue119004_attribute_error deletes a key from
inside the second call, which must be OrderedDict.__eq__'s order check and
not dict equality.

Taking a key out compares once too: ``del d[k]``, ``d.pop(k)``, and a set's
remove() and discard(), which walked the whole set, comparing with each element
until one was equal.

Not covered, because Grail still differs: storing under an equal key replaces
the key object in the table while the order list keeps the original, so a later
``items()`` or ``values()`` walk compares the two with ``__eq__``.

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



def deleted(d, k):
    def delete():
        del d[k]
        return [(q.v, v) for q, v in d.items()]
    return delete


r['del d[k]'] = calls(deleted(fresh(), Key(1)))
r['del d[k] missing'] = calls(deleted(fresh(), Key(3)))
r['d.pop(k)'] = calls(lambda: fresh().pop(Key(2)))
r['d.pop(k) missing'] = calls(lambda: fresh().pop(Key(3)))
r['d.pop(k, default) missing'] = calls(lambda: fresh().pop(Key(3), 'z'))
r['dict subclass del s[k]'] = calls(deleted(Sub(fresh()), Key(1)))


class Collides(Key):
    def __hash__(self):
        return 7


def colliding():
    d = {Collides(i): i for i in range(6)}
    del d[Collides(3)]
    d[Collides(9)] = 9
    popped = d.pop(Collides(0))
    return popped, [k.v for k in d], Collides(3) in d, Collides(9) in d


r['equal hashes'] = colliding()


def set_calls(name, k, elements=(0, 1, 2, 3, 4)):
    s = {Key(v) for v in elements}

    def run():
        getattr(s, name)(k)
        return sorted(e.v for e in s)
    return calls(run)


r['s.remove(k)'] = set_calls('remove', Key(3))
r['s.remove(k) missing'] = set_calls('remove', Key(8))
r['s.discard(k)'] = set_calls('discard', Key(3))
r['s.discard(k) missing'] = set_calls('discard', Key(8))
r['s.pop() until empty'] = (lambda s: ([s.pop() for _ in range(3)], s))({5, 6, 7})
r['remove by an equal number'] = (
    lambda s: (s.remove(1.0), s.discard(2 + 0j), s))({1, 2, 3})
r['discard a set'] = (lambda s: (s.discard({1}), s))({frozenset({1})})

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
    'd.pop(k)': ['b', 1],
    'd.pop(k) missing': ['KeyError', 0],
    'd.pop(k, default) missing': ['z', 0],
    'd.setdefault(k) missing': ['z', 0],
    'd.setdefault(k) present': ['a', 1],
    'd1 != d2': [False, 2],
    'd1 == d2': [True, 2],
    'd[k]': ['a', 1],
    'd[k] = v missing keeps order': [[1, 2, 3], 0],
    'd[k] = v present': [None, 1],
    'd[k] = v present, the value': [(1, 'A'), (2, 'b')],
    'd[k] missing': ['KeyError', 0],
    'del d[k]': [[(2, 'b')], 1],
    'del d[k] missing': ['KeyError', 0],
    'dict == counts one comparison per key': [True, 1],
    'dict subclass del s[k]': [[(2, 'b')], 1],
    'dict subclass s[k]': ['b', 1],
    'discard a set': (None, set()),
    'equal hashes': (0, [1, 2, 4, 5, 9], False, True),
    'k in d': [True, 1],
    'remove by an equal number': (None, None, {3}),
    's.discard(k)': [[0, 1, 2, 4], 1],
    's.discard(k) missing': [[0, 1, 2, 3, 4], 0],
    's.pop() until empty': ([5, 6, 7], set()),
    's.remove(k)': [[0, 1, 2, 4], 1],
    's.remove(k) missing': ['KeyError', 0],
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

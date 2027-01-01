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

The comparison is the stored key's ``__eq__`` with the key that is looked up
(#2833).  Storing under an equal key keeps the key the dict has, so a later
``items()`` or ``del`` finds it without comparing (#3123).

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



class Named:
    """Equal to every other, and tells which __eq__ ran with which operand."""
    log = []

    def __init__(self, name):
        self.name = name

    def __hash__(self):
        return 7

    def __eq__(self, other):
        Named.log.append('%s.__eq__(%s)' % (self.name, getattr(other, 'name', other)))
        return True

    def __repr__(self):
        return self.name


def order(f):
    stored, looked_up = Named('stored'), Named('looked up')
    Named.log = []
    answer = f(stored, looked_up)
    return repr(answer), Named.log


def stored_again(s, k):
    d = {0: 1, s: 2}
    d[k] = 3
    return d, list(d.items()), list(d.values()), len(Named.log), list(d)[1] is s


def stored_and_deleted(s, k):
    d = {s: 2}
    d[k] = 3
    first = len(Named.log)
    del d[s]
    return d, len(Named.log) - first


r["the stored key's __eq__"] = {
    name: order(f) for name, f in {
        'in': lambda s, k: k in {s: 1},
        'd[k]': lambda s, k: {s: 1}[k],
        'd.get(k)': lambda s, k: {s: 1}.get(k),
        'd.pop(k)': lambda s, k: {s: 1}.pop(k),
        'setdefault': lambda s, k: {s: 1}.setdefault(k, 2),
        'd == e': lambda s, k: {s: 1} == {k: 1},
        'update': lambda s, k: {s: 1}.update({k: 2}),
        'display': lambda s, k: {s: 1, k: 2},
        'in keys': lambda s, k: k in {s: 1}.keys(),
        'in items': lambda s, k: (k, 1) in {s: 1}.items(),
        'in a set': lambda s, k: k in {s},
        'set.add': lambda s, k: {s}.add(k),
        'set display': lambda s, k: {s, k},
        'set.remove': lambda s, k: {s}.remove(k),
        'in a frozenset': lambda s, k: k in frozenset([s]),
        'd[k] = v': stored_again,
        'd[k] = v, del d[s]': stored_and_deleted,
    }.items()}
r['a number keeps its first spelling'] = (
    lambda d: (d.update({1.0: 'b', True: 'c'}), d))({1: 'a'}), {1, 1.0, True}


class Text(str):
    def __eq__(self, other):
        Named.log.append('Text')
        return str.__eq__(self, other)
    __hash__ = str.__hash__


def text(f):
    Named.log = []
    return f(), len(Named.log)


r['a str subclass beside a str'] = (
    text(lambda: Text('x') in {'x': 1}), text(lambda: 'x' in {Text('x'): 1}),
    text(lambda: Text('x') in {Text('x'): 1}), text(lambda: Text('y') in {'x': 1}))
r['an item is a tuple'] = ([1, 2] in {1: 2}.items(), (1, 2) in {1: 2}.items(),
                           'ab' in {'a': 'b'}.items(), (1, 3) in {1: 2}.items())


def moved_by_eq():
    """An __eq__ that empties the dict while it is stored into."""
    class K(Named):
        def __eq__(self, other):
            d.clear()
            return True
        __hash__ = Named.__hash__
    d = {K('stored'): 1}
    d[K('looked up')] = 2
    return d


r['a store whose __eq__ clears the dict'] = repr(moved_by_eq())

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
    'a number keeps its first spelling': ((None, {1: 'c'}), {1}),
    'a store whose __eq__ clears the dict': '{looked up: 2}',
    'a str subclass beside a str': ((True, 1), (True, 1), (True, 1), (False, 0)),
    'an item is a tuple': (False, True, False, False),
    "the stored key's __eq__": {'in': ('True', ['stored.__eq__(looked up)']), 'd[k]': ('1', ['stored.__eq__(looked up)']), 'd.get(k)': ('1', ['stored.__eq__(looked up)']), 'd.pop(k)': ('1', ['stored.__eq__(looked up)']), 'setdefault': ('1', ['stored.__eq__(looked up)']), 'd == e': ('True', ['looked up.__eq__(stored)']), 'update': ('None', ['stored.__eq__(looked up)']), 'display': ('{stored: 2}', ['stored.__eq__(looked up)']), 'in keys': ('True', ['stored.__eq__(looked up)']), 'in items': ('True', ['stored.__eq__(looked up)']), 'in a set': ('True', ['stored.__eq__(looked up)']), 'set.add': ('None', ['stored.__eq__(looked up)']), 'set display': ('{stored}', ['stored.__eq__(looked up)']), 'set.remove': ('None', ['stored.__eq__(looked up)']), 'in a frozenset': ('True', ['stored.__eq__(looked up)']), 'd[k] = v': ('({0: 1, stored: 3}, [(0, 1), (stored, 3)], [1, 3], 1, True)', ['stored.__eq__(looked up)']), 'd[k] = v, del d[s]': ('({}, 0)', ['stored.__eq__(looked up)'])},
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

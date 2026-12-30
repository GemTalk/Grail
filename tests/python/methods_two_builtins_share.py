"""Methods of two built-in types that Grail implements once (#3555).

``list.__lt__ == tuple.__lt__`` was True: list and tuple inherit the method
from one Smalltalk class that has no Python name, and two methods read through
a class compared equal when one class implements both.  CPython's types each
define their own, so only object's methods, and those a class inherits, are
equal.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type and message."""
    try:
        return f()
    except Exception as e:
        return [type(e).__name__, str(e)]


def check(label, f):
    r[label] = outcome(f)


def equal(a, b, names):
    """The names whose methods are equal, both ways round."""
    return [n for n in names.split()
            if getattr(a, n) == getattr(b, n) or getattr(b, n) == getattr(a, n)
            or not getattr(a, n) != getattr(b, n)]


ORDER = '__lt__ __le__ __gt__ __ge__ __eq__ __ne__'
SEQUENCE = ORDER + ' __len__ __contains__ __getitem__ __rmul__ count index'
SET = (ORDER + ' __len__ __contains__ __iter__ __and__ __or__ __sub__ __xor__'
       ' __rand__ __ror__ __rsub__ __rxor__ copy difference intersection'
       ' isdisjoint issubset issuperset symmetric_difference union')
OBJECT = '__setattr__ __delattr__ __format__ __reduce_ex__ __getstate__'
keys, values, items = type({}.keys()), type({}.values()), type({}.items())


class L(list):
    pass


class LL(L):
    def index(self, x):
        return 0


class T(tuple):
    pass


check('list and tuple', lambda: equal(list, tuple, SEQUENCE))
check('list and bytes', lambda: equal(list, bytes, ORDER + ' __rmul__'))
check('tuple and bytes', lambda: equal(tuple, bytes, ORDER + ' __rmul__'))
check('list and range', lambda: equal(list, range, ORDER))
check('set and frozenset', lambda: equal(set, frozenset, SET))
check('the views of a dict', lambda: [
    equal(keys, values, '__len__ __reversed__ mapping'),
    equal(keys, items, '__len__ __reversed__ mapping isdisjoint ' + ORDER),
    equal(values, items, '__len__ __reversed__ mapping')])
check('iterators', lambda: equal(type(iter([])), enumerate, '__iter__'))
check('subclasses of two types', lambda: equal(L, T, SEQUENCE))
check("a subclass has its base's methods", lambda: [
    equal(L, list, SEQUENCE) == SEQUENCE.split(),
    equal(LL, L, SEQUENCE + ' append'), equal(L, LL, 'index'),
    equal(T, tuple, SEQUENCE) == SEQUENCE.split()])
check("a subclass and another type", lambda: equal(L, tuple, SEQUENCE))
check("object's methods are shared", lambda: [
    equal(list, tuple, OBJECT), equal(keys, values, OBJECT),
    equal(set, frozenset, '__setattr__ __format__'), equal(L, T, OBJECT)])
check('in a set', lambda: [
    len({list.__lt__, tuple.__lt__}), len({set.__or__, frozenset.__or__}),
    len({list.__setattr__, tuple.__setattr__}), len({L.count, list.count})])
check('as the keys of a dict', lambda: [
    {list.__lt__: 'list', tuple.__lt__: 'tuple'}[k]
    for k in (list.__lt__, tuple.__lt__, L.__lt__, T.__lt__)])
check('equal methods hash alike', lambda: [
    hash(getattr(L, n)) == hash(getattr(list, n)) for n in SEQUENCE.split()])


EXPECTED = {
    'list and tuple': [],
    'list and bytes': [],
    'tuple and bytes': [],
    'list and range': [],
    'set and frozenset': [],
    'the views of a dict': [[], [], []],
    'iterators': [],
    'subclasses of two types': [],
    "a subclass has its base's methods": [True, ['__lt__', '__le__', '__gt__', '__ge__', '__eq__', '__ne__', '__len__', '__contains__', '__getitem__', '__rmul__', 'count', 'append'], [], True],
    'a subclass and another type': [],
    "object's methods are shared": [['__setattr__', '__delattr__', '__format__', '__reduce_ex__', '__getstate__'], ['__setattr__', '__delattr__', '__format__', '__reduce_ex__', '__getstate__'], ['__setattr__', '__format__'], ['__setattr__', '__delattr__', '__format__', '__reduce_ex__', '__getstate__']],
    'in a set': [2, 2, 1, 1],
    'as the keys of a dict': ['list', 'tuple', 'list', 'tuple'],
    'equal methods hash alike': [True, True, True, True, True, True, True, True, True, True, True, True],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)

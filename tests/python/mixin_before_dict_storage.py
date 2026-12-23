"""A base written left of a dict storage base wins, as C3 has it (#2657).

``class C(Mixin, OrderedDict)`` and ``class C(Mixin, dict)`` put Mixin
before dict in the MRO, so Mixin's ``__init__``, ``__setitem__``, ``update``
and the rest are what C's instances run.  Grail merged such a mixin in only
where dict's own Smalltalk classes left a gap, so the mixin lost every name
dict has: test_ordered_dict's PySimpleLRUCacheTests ran OrderedDict's
``__init__`` with the cache size, and werkzeug's
``ImmutableDict(ImmutableDictMixin, dict)`` stayed mutable.

Once the mixin wins, dict's own initialiser must not dispatch to it:
``dict.__init__``, ``dict.update(self, x)`` and ``d |= x`` merge without
calling a subclass's ``update``, so an immutable mixin can still be built
from pairs, and an update hook is not run before ``__init__`` has set it up.

A mixin def with defaults or ``*args`` (werkzeug's ``pop(self, key,
default=None)``) must win at every argument count dict answers, as a def in
the class body does: ``d.pop(k)`` and ``d.pop(k, x)`` run the mixin's.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import sys
from collections import OrderedDict

r = {}


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class Sized:
    def __init__(self, size):
        super().__init__()
        self.size = size

    def __setitem__(self, k, v):
        super().__setitem__(k, ('wrapped', v))


class OverOrderedDict(Sized, OrderedDict):
    pass


class OverDict(Sized, dict):
    pass


class MyDict(dict):
    def __init__(self, *a):
        super().__init__(*a)

    def __setitem__(self, k, v):
        super().__setitem__(k, v)


class OverMyDict(Sized, MyDict):
    pass


def sized(cls):
    o = cls(2)
    o['a'] = 1
    return [o.size, dict(o)]


r['class C(Sized, OrderedDict)'] = outcome(lambda: sized(OverOrderedDict))
r['class C(Sized, dict)'] = outcome(lambda: sized(OverDict))
r['class C(Sized, MyDict)'] = outcome(lambda: sized(OverMyDict))
r['C.__mro__ names'] = [c.__name__ for c in OverOrderedDict.__mro__]


class LRU:
    """test_ordered_dict's SimpleLRUCache."""

    def __init__(self, size):
        super().__init__()
        self.size = size
        self.counts = dict.fromkeys(('get', 'set', 'del'), 0)

    def __getitem__(self, item):
        self.counts['get'] += 1
        value = super().__getitem__(item)
        self.move_to_end(item)
        return value

    def __setitem__(self, key, value):
        self.counts['set'] += 1
        while key not in self and len(self) >= self.size:
            self.popitem(last=False)
        super().__setitem__(key, value)
        self.move_to_end(key)


class LRUOrderedDict(LRU, OrderedDict):
    pass


def lru():
    c = LRUOrderedDict(2)
    c['t1'] = 1
    c['t2'] = 2
    c['t3'] = 3
    first = list(c)
    got = c['t2']
    return [first, got, list(c), c.counts]


r['LRU cache over OrderedDict'] = outcome(lru)


def is_immutable(self):
    raise TypeError('%r objects are immutable' % type(self).__name__)


class ImmutableDictMixin:
    """werkzeug's, cut down."""

    @classmethod
    def fromkeys(cls, keys, value=None):
        instance = super().__new__(cls)
        instance.__init__(zip(keys, [value] * len(keys)))
        return instance

    def __hash__(self):
        return hash(frozenset(self.items()))

    def __setitem__(self, key, value):
        is_immutable(self)

    def __delitem__(self, key):
        is_immutable(self)

    def update(self, *args, **kwargs):
        is_immutable(self)

    def setdefault(self, key, default=None):
        is_immutable(self)

    def pop(self, key, default=None):
        is_immutable(self)

    def clear(self):
        is_immutable(self)


class ImmutableDict(ImmutableDictMixin, dict):
    pass


def immutable(f):
    d = ImmutableDict([('a', 1), ('b', 2)])
    return [outcome(lambda: f(d)), sorted(d.items())]


r['ImmutableDict from pairs'] = outcome(lambda: sorted(ImmutableDict([('a', 1)]).items()))
r['ImmutableDict from a dict'] = outcome(lambda: sorted(ImmutableDict({'a': 1}).items()))
r['ImmutableDict from keywords'] = outcome(lambda: sorted(ImmutableDict(a=1).items()))
r['ImmutableDict.fromkeys'] = outcome(lambda: sorted(ImmutableDict.fromkeys(['x', 'y'], 0).items()))
r['ImmutableDict d[k] = v'] = immutable(lambda d: d.__setitem__('c', 3))
r['ImmutableDict d.update'] = immutable(lambda d: d.update(c=3))
r['ImmutableDict d.pop'] = immutable(lambda d: d.pop('a'))
r['ImmutableDict d.clear'] = immutable(lambda d: d.clear())
r['ImmutableDict is hashable'] = outcome(lambda: hash(ImmutableDict(a=1)) == hash(frozenset({('a', 1)})))
r['ImmutableDict dict.update(d, x)'] = immutable(lambda d: dict.update(d, [('c', 3)]))
r['ImmutableDict d.pop(k, default)'] = immutable(lambda d: d.pop('a', 0))
r['ImmutableDict d.setdefault'] = immutable(lambda d: d.setdefault('z'))


def type_only(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__


class GetFirst:
    """A def with a default compiles to its varargs form only: the mixin
    has no ``get(k)'' of the arity a call sends, and dict has."""

    def get(self, key, default=None):
        return ('mixin', key, default)


class StarPop:
    def pop(self, *args):
        return ('mixin', args)


class OneArgPop:
    def pop(self, key):
        return ('mixin', key)


class GetFirstDict(GetFirst, dict):
    pass


class StarPopDict(StarPop, dict):
    pass


class OneArgPopDict(OneArgPop, dict):
    pass


r['class C(GetFirst, dict): d.get, one and two arguments'] = outcome(
    lambda: [GetFirstDict(a=1).get('a'), GetFirstDict(a=1).get('a', 5)])
r['class C(StarPop, dict): d.pop, one and two arguments'] = outcome(
    lambda: [StarPopDict(a=1).pop('a'), StarPopDict(a=1).pop('a', 0)])
r['class C(OneArgPop, dict): d.pop, one argument'] = outcome(
    lambda: OneArgPopDict(a=1).pop('a'))
r['class C(OneArgPop, dict): d.pop with two arguments'] = type_only(
    lambda: OneArgPopDict(a=1).pop('a', 0))


class UpdateHook:
    """werkzeug's UpdateDictMixin shape: every mutator calls on_update,
    which __init__ sets only after dict.__init__ has filled the dict."""

    def __init__(self, initial=(), on_update=None):
        super().__init__(initial)
        self.on_update = on_update

    def update(self, *args, **kwargs):
        super().update(*args, **kwargs)
        self.on_update(self)


class CallbackDict(UpdateHook, dict):
    pass


def callback():
    seen = []
    d = CallbackDict([('a', 1)], seen.append)
    d.update(b=2)
    return [sorted(d.items()), len(seen)]


r['CallbackDict from pairs, then update'] = outcome(callback)


class CountsUpdate(dict):
    calls = 0

    def update(self, *a, **k):
        CountsUpdate.calls += 1
        super().update(*a, **k)


def merge_routes():
    """None of dict's own merges calls a subclass's update."""
    d = CountsUpdate([('a', 1)])
    d |= [('b', 2)]
    dict.update(d, [('c', 3)])
    d.update([('e', 5)])
    return [sorted(d), CountsUpdate.calls]


r['dict merges do not call a subclass update'] = outcome(merge_routes)


class Namespace:
    locals().update({'a': 1}, b=2)
    ns = locals()
    ns |= {'c': 3}


r['class body locals().update and |='] = [
    getattr(Namespace, n, None) for n in ('a', 'b', 'c')]


EXPECTED = {
    'C.__mro__ names': ['OverOrderedDict', 'Sized', 'OrderedDict', 'dict', 'object'],
    'CallbackDict from pairs, then update': [[('a', 1), ('b', 2)], 1],
    'ImmutableDict d.clear': ["TypeError: 'ImmutableDict' objects are immutable", [('a', 1), ('b', 2)]],
    'ImmutableDict d.pop': ["TypeError: 'ImmutableDict' objects are immutable", [('a', 1), ('b', 2)]],
    'ImmutableDict d.pop(k, default)': ["TypeError: 'ImmutableDict' objects are immutable", [('a', 1), ('b', 2)]],
    'ImmutableDict d.setdefault': ["TypeError: 'ImmutableDict' objects are immutable", [('a', 1), ('b', 2)]],
    'ImmutableDict d.update': ["TypeError: 'ImmutableDict' objects are immutable", [('a', 1), ('b', 2)]],
    'ImmutableDict d[k] = v': ["TypeError: 'ImmutableDict' objects are immutable", [('a', 1), ('b', 2)]],
    'ImmutableDict dict.update(d, x)': [None, [('a', 1), ('b', 2), ('c', 3)]],
    'ImmutableDict from a dict': [('a', 1)],
    'ImmutableDict from keywords': [('a', 1)],
    'ImmutableDict from pairs': [('a', 1)],
    'ImmutableDict is hashable': True,
    'ImmutableDict.fromkeys': [('x', 0), ('y', 0)],
    'LRU cache over OrderedDict': [['t2', 't3'], 2, ['t3', 't2'], {'get': 1, 'set': 3, 'del': 0}],
    'class C(GetFirst, dict): d.get, one and two arguments': [('mixin', 'a', None), ('mixin', 'a', 5)],
    'class C(OneArgPop, dict): d.pop with two arguments': 'TypeError',
    'class C(OneArgPop, dict): d.pop, one argument': ('mixin', 'a'),
    'class C(Sized, MyDict)': [2, {'a': ('wrapped', 1)}],
    'class C(Sized, OrderedDict)': [2, {'a': ('wrapped', 1)}],
    'class C(Sized, dict)': [2, {'a': ('wrapped', 1)}],
    'class C(StarPop, dict): d.pop, one and two arguments': [('mixin', ('a',)), ('mixin', ('a', 0))],
    'class body locals().update and |=': [1, 2, 3],
    'dict merges do not call a subclass update': [['a', 'b', 'c', 'e'], 1],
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

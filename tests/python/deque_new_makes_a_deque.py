"""deque.__new__ gives the deque its state, and leaves the arguments to __init__.

``deque.__new__(deque, "ab")'' answers an empty deque in CPython (deque_new,
Modules/_collectionsmodule.c), so a subclass may pass its arguments on to it,
and one whose __init__ never calls deque's is still an empty, working deque.
Grail's deque is a Python class that set its state in __init__ only: the
arguments were refused, and the deque __new__ made had no items list (#3854).

EXPECTED is what CPython 3.14 gives.
"""
import copy
import pickle
from collections import deque

r = {}


def row(name, f):
    try:
        r[name] = repr(f())
    except Exception as e:
        r[name] = '%s: %s' % (type(e).__name__, e)


class D(deque):
    def __new__(cls, *args, **kwargs):
        return super().__new__(cls, *args, **kwargs)


class NoInit(deque):
    def __init__(self, *args):
        self.a = args


class BelowNoInit(NoInit):
    pass


class Filled(deque):
    def __new__(cls, *args):
        self = deque.__new__(cls)
        self.append(9)
        return self

    def __init__(self, *args):
        pass


class Plain(deque):
    pass


class M:
    pass


class Mixed(M, deque):
    pass


class MixedNoInit(M, deque):
    def __init__(self):
        self.q = 1


class Slotted(deque):
    __slots__ = ()


class ObjectsNew(deque):
    def __new__(cls):
        return object.__new__(cls)


class N:
    def __new__(cls, *args, **kwargs):
        return super().__new__(cls, *args, **kwargs)


class AfterN(N, deque):
    pass


def used(d):
    d.append(1)
    d.extend('ab')
    d.appendleft(0)
    d.rotate(1)
    return d, len(d), d.pop(), d.popleft(), 1 in d, list(d), d == deque([0, 1]), d.maxlen


def initialized_again():
    d = deque('ab')
    d.__init__('xy', 1)
    return d


row('a __new__ that passes the arguments on', lambda: D('ab'))
row('and keywords', lambda: D('abc', maxlen=2))
row('__new__ alone', lambda: deque.__new__(deque, 'ab'))
row('__new__ with any arguments', lambda: deque.__new__(deque, 1, 2, 3, x=4))
row('its deque works', lambda: used(deque.__new__(deque)))
row('no __init__ call', lambda: NoInit('ab'))
row('no __init__ call, its attribute', lambda: NoInit('ab').a)
row('no __init__ call, its deque works', lambda: used(NoInit()))
row('no __init__ call, inherited', lambda: used(BelowNoInit('ab')))
row('filled by __new__', lambda: Filled(1, 2))
row('a plain subclass', lambda: (Plain('ab'), Plain('abc', 2), Plain.__new__(Plain, 'x')))
row('after a mixin', lambda: (Mixed('ab'), Mixed.__new__(Mixed)))
row('after a mixin, no __init__ call', lambda: used(MixedNoInit()))
row('slots', lambda: (Slotted('ab'), Slotted.__new__(Slotted, 'ab')))
row('after a class with a __new__', lambda: (AfterN('ab'), AfterN('abc', maxlen=1)))
row('type()', lambda: type('T', (deque,), {})('ab'))
row('type(), no __init__ call', lambda: used(type('T', (deque,), {'__init__': lambda self: None})()))
row('object.__new__ of deque', lambda: object.__new__(deque))
row('object.__new__ of a subclass', lambda: object.__new__(Plain))
row('object.__new__ of one with a __new__', lambda: object.__new__(D))
row('object.__new__ in __new__', ObjectsNew)
row('no class', lambda: deque.__new__())
row('another class', lambda: deque.__new__(int))
row('not a class', lambda: deque.__new__(3))
row('__init__ again', initialized_again)
row('copy', lambda: (copy.copy(Plain('ab')), copy.deepcopy(D('ab')), copy.copy(deque('ab', 3))))
for p in range(pickle.HIGHEST_PROTOCOL + 1):
    row('pickle %d' % p, lambda: [pickle.loads(pickle.dumps(d, p))
                                  for d in (deque('ab', 3), Plain('ab'), D('ab'), NoInit('ab'))])
row('the same __new__', lambda: (Plain.__new__ is deque.__new__, deque.__new__ is object.__new__))
row('its __self__', lambda: deque.__new__.__self__)

EXPECTED = {
    'a __new__ that passes the arguments on': "D(['a', 'b'])",
    'and keywords': "D(['b', 'c'], maxlen=2)",
    '__new__ alone': 'deque([])',
    '__new__ with any arguments': 'deque([])',
    'its deque works': "(deque([0, 1]), 4, 'a', 'b', True, [0, 1], True, None)",
    'no __init__ call': 'NoInit([])',
    'no __init__ call, its attribute': "('ab',)",
    'no __init__ call, its deque works': "(NoInit([0, 1]), 4, 'a', 'b', True, [0, 1], True, None)",
    'no __init__ call, inherited': "(BelowNoInit([0, 1]), 4, 'a', 'b', True, [0, 1], True, None)",
    'filled by __new__': 'Filled([9])',
    'a plain subclass': "(Plain(['a', 'b']), Plain(['b', 'c'], maxlen=2), Plain([]))",
    'after a mixin': "(Mixed(['a', 'b']), Mixed([]))",
    'after a mixin, no __init__ call': "(MixedNoInit([0, 1]), 4, 'a', 'b', True, [0, 1], True, None)",
    'slots': "(Slotted(['a', 'b']), Slotted([]))",
    'after a class with a __new__': "(AfterN(['a', 'b']), AfterN(['c'], maxlen=1))",
    'type()': "T(['a', 'b'])",
    'type(), no __init__ call': "(T([0, 1]), 4, 'a', 'b', True, [0, 1], True, None)",
    'object.__new__ of deque': 'TypeError: object.__new__(collections.deque) is not safe, use '
                               'collections.deque.__new__()',
    'object.__new__ of a subclass': 'TypeError: object.__new__(Plain) is not safe, use Plain.__new__()',
    'object.__new__ of one with a __new__': 'TypeError: object.__new__(D) is not safe, use '
                                            'collections.deque.__new__()',
    'object.__new__ in __new__': 'TypeError: object.__new__(ObjectsNew) is not safe, use '
                                 'collections.deque.__new__()',
    'no class': 'TypeError: collections.deque.__new__(): not enough arguments',
    'another class': 'TypeError: collections.deque.__new__(int): int is not a subtype of collections.deque',
    'not a class': 'TypeError: collections.deque.__new__(X): X is not a type object (int)',
    '__init__ again': "deque(['y'], maxlen=1)",
    'copy': "(Plain(['a', 'b']), D(['a', 'b']), deque(['a', 'b'], maxlen=3))",
    'pickle 0': "[deque(['a', 'b'], maxlen=3), Plain(['a', 'b']), D(['a', 'b']), NoInit([])]",
    'pickle 1': "[deque(['a', 'b'], maxlen=3), Plain(['a', 'b']), D(['a', 'b']), NoInit([])]",
    'pickle 2': "[deque(['a', 'b'], maxlen=3), Plain(['a', 'b']), D(['a', 'b']), NoInit([])]",
    'pickle 3': "[deque(['a', 'b'], maxlen=3), Plain(['a', 'b']), D(['a', 'b']), NoInit([])]",
    'pickle 4': "[deque(['a', 'b'], maxlen=3), Plain(['a', 'b']), D(['a', 'b']), NoInit([])]",
    'pickle 5': "[deque(['a', 'b'], maxlen=3), Plain(['a', 'b']), D(['a', 'b']), NoInit([])]",
    'the same __new__': '(True, False)',
    'its __self__': "<class 'collections.deque'>",
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

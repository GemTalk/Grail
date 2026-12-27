"""A Python class over a built-in reads the methods it inherits as its base does.

CPython keeps one slot wrapper or method descriptor per name in the class
that defines it, and a read off a subclass answers that very object:
``class N(str)`` gives ``N.__setattr__ is object.__setattr__`` and
``N.count is str.count``.  PEP 702's @deprecated asks
``cls.__init__ is object.__init__`` to decide whether extra arguments are an
error, and pickle saves a method by its qualified name only if that name
resolves back to the same object.

Grail answered the base's own handle for every name, so a name the base
inherits from ``object`` was a different object from ``object``'s: none of
``N.__setattr__ is object.__setattr__``, ``L.__delattr__ is
object.__delattr__`` or ``Color.__getattribute__ is
object.__getattribute__`` held, while ``str.__setattr__ is
object.__setattr__`` did (#3230).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import collections
import enum
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


class N(str):
    pass


class L(list):
    pass


class E(Exception):
    pass


class D(dict):
    pass


class I(int):
    pass


class O(collections.OrderedDict):
    pass


class Color(enum.Enum):
    RED = 1


class F(enum.IntFlag):
    A = 1


class P:
    pass


SUBCLASSES = [(N, str), (L, list), (E, Exception), (D, dict), (I, int),
              (O, collections.OrderedDict), (Color, enum.Enum),
              (F, enum.IntFlag), (P, object)]

# The classes whose every inherited name below reads as their base's.  An
# enum class's __dir__ (#3353) is another defect, so Color and F are left out
# of that comparison.  I joined it when an int subclass began reading int's
# own methods off the class (#3106).
SAME_AS_BASE = [(N, str), (L, list), (E, Exception), (D, dict), (I, int),
                (O, collections.OrderedDict), (P, object)]

# Names object defines that a read answers one object for, whoever reads it.
# __init_subclass__ and __subclasshook__ are class methods, bound anew on
# every read, so they are left out.
NAMES = ['__setattr__', '__delattr__', '__getattribute__', '__dir__',
         '__init__', '__reduce__', '__reduce_ex__', '__format__',
         '__sizeof__', '__eq__', '__ne__', '__lt__', '__hash__', '__repr__',
         '__str__']

for sub, base in SAME_AS_BASE:
    def differs(sub=sub, base=base):
        return [n for n in NAMES if getattr(sub, n) is not getattr(base, n)]
    r['%s reads what %s reads' % (sub.__name__, base.__name__)] = \
        outcome(differs)

for sub, base in SUBCLASSES:
    def from_object(sub=sub):
        return [n for n in ('__setattr__', '__delattr__',
                            '__getattribute__', '__dir__')
                if getattr(sub, n) is getattr(object, n)]
    r["%s's methods that are object's" % sub.__name__] = outcome(from_object)


def objclass():
    return [(c.__name__, c.__setattr__.__objclass__.__name__,
             c.__setattr__.__qualname__)
            for c in (N, L, E, I, Color)]


r['__objclass__ and __qualname__ of __setattr__'] = outcome(objclass)


def calling(c, *args):
    def f():
        o = c(*args)
        c.__setattr__(o, 'a', 1)
        got = (c.__getattribute__(o, 'a'), 'a' in c.__dir__(o))
        c.__delattr__(o, 'a')
        return got + (hasattr(o, 'a'),)
    return outcome(f)


r['calling them off N'] = calling(N, 'x')
r['calling them off L'] = calling(L, [1])
r['calling them off E'] = calling(E, 'boom')
r['calling them off D'] = calling(D)
r['calling them off I'] = calling(I, 5)


def an_override_reaching_object():
    log = []

    class S(str):
        def __setattr__(self, k, v):
            log.append(k)
            object.__setattr__(self, k, v)

    s = S('x')
    s.b = 2
    return (log, s.b, S.__setattr__ is object.__setattr__)


r["an override reaching object's __setattr__"] = \
    outcome(an_override_reaching_object)


def inherited_builtin_method():
    return (N.count is str.count, L.append is list.append,
            D.get is dict.get)


r['a method the built-in defines is the built-in\'s'] = \
    outcome(inherited_builtin_method)


EXPECTED = {
    "Color's methods that are object's": ['__setattr__', '__delattr__', '__getattribute__'],
    'D reads what dict reads': [],
    "D's methods that are object's": ['__setattr__', '__delattr__', '__getattribute__', '__dir__'],
    'E reads what Exception reads': [],
    "E's methods that are object's": ['__setattr__', '__delattr__', '__getattribute__', '__dir__'],
    "F's methods that are object's": ['__setattr__', '__delattr__', '__getattribute__'],
    'I reads what int reads': [],
    "I's methods that are object's": ['__setattr__', '__delattr__', '__getattribute__', '__dir__'],
    'L reads what list reads': [],
    "L's methods that are object's": ['__setattr__', '__delattr__', '__getattribute__', '__dir__'],
    'N reads what str reads': [],
    "N's methods that are object's": ['__setattr__', '__delattr__', '__getattribute__', '__dir__'],
    'O reads what OrderedDict reads': [],
    "O's methods that are object's": ['__setattr__', '__delattr__', '__getattribute__', '__dir__'],
    'P reads what object reads': [],
    "P's methods that are object's": ['__setattr__', '__delattr__', '__getattribute__', '__dir__'],
    '__objclass__ and __qualname__ of __setattr__': [('N', 'object', 'object.__setattr__'), ('L', 'object', 'object.__setattr__'), ('E', 'object', 'object.__setattr__'), ('I', 'object', 'object.__setattr__'), ('Color', 'object', 'object.__setattr__')],
    "a method the built-in defines is the built-in's": (True, True, True),
    "an override reaching object's __setattr__": (['b'], 2, False),
    'calling them off D': (1, True, False),
    'calling them off E': (1, True, False),
    'calling them off I': (1, True, False),
    'calling them off L': (1, True, False),
    'calling them off N': (1, True, False),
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

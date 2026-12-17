"""A def replaces a value the class body gave the name earlier.

CPython's class dict has one entry for a name, and the last binding wins:

    class Codec:
        decode = None
        def decode(self, data): return data

    Codec().decode(b'x')        # b'x'

Grail compiles the def to a method before the body runs and stores the value in
the class when the body gets there, and every read asks for the stored value
first.  So the value stood for good, Codec().decode was None, and nothing said
that the def was lost.  The same held for a @property, a @classmethod and a
@staticmethod, for anything that binds a name (an import, a nested class, a loop,
a def under an ``if''), and for a def after a property with a setter.

Every expectation was measured against CPython 3.14.
"""

import abc
import dataclasses
import enum
import functools
import re

RESULTS = {}


def describe(value):
    if isinstance(value, (int, str, tuple, list, dict, type(None))):
        return value
    if isinstance(value, type):
        return 'class ' + value.__name__
    return type(value).__name__ + ' ' + getattr(value, '__name__', '').rstrip('0123456789')


def outcome(fn):
    try:
        return describe(fn())
    except Exception as e:
        return type(e).__name__


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


# ---------------------------------------------------------------- the two, crossed

class Manager:
    def __enter__(self): return 'entered'
    def __exit__(self, *a): return False


class Ro:
    """A data descriptor, which an attribute read asks before the instance."""
    def __get__(self, obj, cls): return 'ro'
    def __set__(self, obj, value): raise AttributeError('read only')


def outer(self, *args):
    return ('outer', args)


def traced(f):
    def wrapper(*args, **kwargs):
        return ('traced', f(*args, **kwargs))
    return wrapper


BINDERS = {
    'none': 'm = None',
    'number': 'm = 3',
    'annotated': 'm: int = 3',
    'lambda': 'm = lambda self, *a: ("lambda", a)',
    'function': 'm = outer',
    'other def': 'def other(self, *a): return ("other", a)\nm = other',
    'decorated def': '@traced\ndef other(self, *a): return ("other", a)\nm = other',
    'static def': '@staticmethod\ndef other(*a): return ("other", a)\nm = other',
    'chain': 'm = n = 3',
    'chain, second': 'n = m = 3',
    'unpack': 'm, n = 1, 2',
    'twice': 'm = 1\nm = 2',
    'augmented': 'm = 1\nm += 1',
    'walrus': 'n = (m := 8)',
    'import': 'import functools as m',
    'from import': 'from functools import reduce as m',
    'nested class': 'class m:\n    x = 1',
    'for': 'for m in (1, 2):\n    pass',
    'with': 'with Manager() as m:\n    pass',
    'if': 'if YES:\n    m = 1',
    'else': 'if NO:\n    pass\nelse:\n    m = 1',
    'if not taken': 'if NO:\n    m = 1',
    'try': 'try:\n    import nosuchmodule as m\nexcept ImportError:\n    m = None',
    'def in if': 'if YES:\n    def m(self): return "conditional"',
    'class in if': 'if YES:\n    class m:\n        pass',
    'def in while': 'while True:\n    def m(self): return "looped"\n    break',
    'property object': 'm = property(lambda self: "property object")',
    'classmethod object': 'm = classmethod(lambda cls, *a: ("classmethod object", a))',
    'staticmethod object': 'm = staticmethod(lambda *a: ("staticmethod object", a))',
    'data descriptor': 'm = Ro()',
    'locals': 'locals()["m"] = 9',
    'deleted': 'm = 1\ndel m',
    'property': '@property\ndef m(self): return "property"',
    'property, setter': '@property\ndef m(self): return "property"\n@m.setter\ndef m(self, v): self.set = v',
    'property, deleter': '@property\ndef m(self): return "property"\n@m.deleter\ndef m(self): self.gone = 1',
    'staticmethod': '@staticmethod\ndef m(*a): return ("static", a)',
    'classmethod': '@classmethod\ndef m(cls, *a): return ("class", a)',
    'value, def': 'm = 1\ndef m(self, a, b): return "first"',
    'def, value': 'def m(self, a, b): return "first"\nm = 1',
}

#        source, then what .m, .m(), .m(1), C.m, self.m() and self.m(1) answer,
#        and the type of the class dict's entry
METHOD = 'method m'
FUNCTION = 'function m'
DEFS = {
    'no argument': ('def m(self): return "def"',
        METHOD, 'def', 'TypeError', FUNCTION, 'function'),
    'one argument': ('def m(self, x): return ("def", x)',
        METHOD, 'TypeError', ('def', 1), FUNCTION, 'function'),
    'default': ('def m(self, x=5): return ("def", x)',
        METHOD, ('def', 5), ('def', 1), FUNCTION, 'function'),
    'star': ('def m(self, *a, k=2, **kw): return ("def", a, k, kw)',
        METHOD, ('def', (), 2, {}), ('def', (1,), 2, {}), FUNCTION, 'function'),
    'property': ('@property\ndef m(self): return "got"',
        'got', 'TypeError', 'TypeError', 'property m', 'property'),
    'property, setter': ('@property\ndef m(self): return "got"\n@m.setter\ndef m(self, v): self.put = v',
        'got', 'TypeError', 'TypeError', 'property m', 'property'),
    'classmethod': ('@classmethod\ndef m(cls): return cls.__name__',
        METHOD, 'C', 'TypeError', METHOD, 'classmethod'),
    'staticmethod': ('@staticmethod\ndef m(*a): return a',
        FUNCTION, (), (1,), FUNCTION, 'staticmethod'),
    'decorated': ('@traced\ndef m(self): return "def"',
        'method wrapper', ('traced', 'def'), 'TypeError', 'function wrapper', 'function'),
    'generator': ('def m(self): yield 1',
        METHOD, 'generator m', 'TypeError', FUNCTION, 'function'),
}

BASES = {
    '': '',
    ' over a method': 'def m(self, *a): return ("base", a)',
    ' over a property': '@property\ndef m(self): return "base"',
    ' over a value': 'm = "base"',
}

# The binders to put over a base: one for each way Grail stores a value.
OVER_A_BASE = {'none', 'function', 'other def', 'chain, second', 'import', 'nested class',
    'if', 'def in if', 'property object', 'data descriptor', 'property, setter',
    'staticmethod', 'classmethod', 'value, def', 'def, value'}


def renamed(source, number):
    """source with the names m, n and other numbered, so that one class can hold
    every def."""
    return re.sub(r'\b(m|n|other)\b', lambda match: match[0] + str(number), source)


def indented(source):
    return ''.join('    ' + line + '\n' for line in source.split('\n'))


def crossed():
    """Every binder before every def: m0 is the first def."""
    for base, base_source in BASES.items():
        for binder, first in BINDERS.items():
            if base and binder not in OVER_A_BASE:
                continue
            parent = 'class B:\n    pass\n'
            child = 'class C(B):\n    pass\n'
            for number, (second, *want) in enumerate(DEFS.values()):
                if base_source:
                    parent += indented(renamed(base_source, number))
                child += (indented(renamed(first, number)) + indented(renamed(second, number))
                    + '    def read%d(self): return self.m%d\n' % (number, number)
                    + '    def call%d(self): return self.m%d()\n' % (number, number)
                    + '    def one%d(self): return self.m%d(1)\n' % (number, number))
            space = {'Manager': Manager, 'Ro': Ro, 'outer': outer, 'traced': traced,
                'YES': True, 'NO': False, '__name__': 'crossed'}
            exec(parent + child, space)
            C = space['C']
            S = type('S', (C,), {})
            for number, (name, (second, read, call, one, cls, kind)) in enumerate(DEFS.items()):
                tag = '%s then %s%s: ' % (binder, name, base)
                m = 'm%d' % number
                check(tag + 'read', lambda: getattr(C(), m), read)
                check(tag + 'call', lambda: getattr(C(), m)(), call)
                check(tag + 'call(1)', lambda: getattr(C(), m)(1), one)
                check(tag + 'from the class', lambda: getattr(C, m), cls)
                check(tag + 'self.m', lambda: getattr(C(), 'read%d' % number)(), read)
                check(tag + 'self.m()', lambda: getattr(C(), 'call%d' % number)(), call)
                check(tag + 'self.m(1)', lambda: getattr(C(), 'one%d' % number)(), one)
                check(tag + 'in the class dict', lambda: type(vars(C)[m]).__name__, kind)
                check(tag + 'subclass', lambda: getattr(S(), m), read)


crossed()


# ---------------------------------------------------------------- written out

class Handler:
    on_start = None
    on_stop = None

    def on_start(self): return 'started'
    @property
    def on_stop(self): return 'stopped'

    def run(self): return self.on_start(), self.on_stop


check('two names', lambda: Handler().run(), ('started', 'stopped'))


class Private:
    __key = None
    def __key(self): return 'private'
    def key(self): return self.__key()


check('a private name', lambda: Private().key(), 'private')
check('a private name in the class dict', lambda: type(vars(Private)['_Private__key']).__name__, 'function')


class OldValue:
    size = 10
    def size(self, scale=size, *, also=size): return (scale, also)


check('a default reads the value the def replaces', lambda: OldValue().size(), (10, 10))


class OldChain:
    first = second = 4
    def first(self, old=first): return old
    def second(self, old=second): return old


check('a default reads a chained value', lambda: (OldChain().first(), OldChain().second()), (4, 4))


class BetweenReads:
    a = 1
    seen = a
    def a(self): return 'def'
    then = a


check('a read between the two', lambda: BetweenReads.seen, 1)
check('a read after the def', lambda: BetweenReads().then(), 'def')


class Docs:
    run = None
    def run(self):
        """What run does."""
    run.mark = 5


check('the function keeps its doc', lambda: Docs.run.__doc__, 'What run does.')
check('the function keeps its attributes', lambda: (Docs.run.mark, Docs().run.mark), (5, 5))


class Base:
    def step(self): return 'base'
    __hash__ = None


class Sub(Base):
    step = None
    def step(self): return 'sub+' + super().step()
    __hash__ = None
    def __hash__(self): return 11


class SubSub(Sub):
    def step(self): return 'subsub+' + super().step()


check('super() from the def', lambda: Sub().step(), 'sub+base')
check('super() to the def', lambda: SubSub().step(), 'subsub+sub+base')
check('a hash after None', lambda: hash(Sub()), 11)


class Special:
    __eq__ = None
    def __eq__(self, other): return 'eq'
    __hash__ = None
    def __hash__(self): return 7
    __len__ = None
    def __len__(self): return 3
    __iter__ = None
    def __iter__(self): return iter((1, 2))
    __contains__ = None
    def __contains__(self, x): return x == 9
    __call__ = None
    def __call__(self, *a): return ('call', a)
    __bool__ = None
    def __bool__(self): return False
    __getitem__ = None
    def __getitem__(self, i): return ('item', i)
    __setitem__ = None
    def __setitem__(self, i, v): self.put = (i, v)
    __add__ = None
    def __add__(self, other): return ('add', other)
    __radd__ = None
    def __radd__(self, other): return ('radd', other)
    __lt__ = None
    def __lt__(self, other): return 'lt'
    __str__ = None
    def __str__(self): return 'str'
    __repr__ = None
    def __repr__(self): return 'repr'
    __enter__ = None
    def __enter__(self): return 'entered'
    __exit__ = None
    def __exit__(self, *a): return True
    __getattr__ = None
    def __getattr__(self, name): return 'missing ' + name
    __init__ = None
    def __init__(self, put='init'): self.put = put


def special_statements():
    s = Special()
    s[1] = 2
    with s as got:
        raise ValueError
    return s.put, got


check('special methods', lambda: (
    Special() == 1, hash(Special()), len(Special()), list(Special()), 9 in Special(),
    8 in Special(), Special()(1), bool(Special()), Special()[4], Special() + 1, 1 + Special(),
    Special() < 1, str(Special()), repr(Special()), Special().nothing, Special('a').put),
    ('eq', 7, 3, [1, 2], True, False, ('call', (1,)), False, ('item', 4), ('add', 1),
     ('radd', 1), 'lt', 'str', 'repr', 'missing nothing', 'a'))
check('special methods in statements', special_statements, ((1, 2), 'entered'))


@dataclasses.dataclass
class Record:
    a: int
    b: int = 3
    def b(self): return 'def'


check('a dataclass takes the def for the default',
    lambda: [f.default is Record.__dict__['b'] for f in dataclasses.fields(Record)], [False, True])


def enum_with_a_repeated_name():
    class Colour(enum.Enum):
        red = 1
        def red(self): return 'def'


check('an enum still refuses a repeated name', enum_with_a_repeated_name, 'TypeError')

NAMED = []


class Named:
    def __init__(self, label): self.label = label
    def __set_name__(self, owner, name): NAMED.append((self.label, name))


class Names:
    a = Named(1)
    def a(self): pass
    b = Named(2)


check('__set_name__ runs only for what the class keeps', lambda: list(NAMED), [(2, 'b')])
check('the class dict keeps the order',
    lambda: [k for k in vars(Names) if not k.startswith('__')], ['a', 'b'])


class Log(dict):
    def __init__(self):
        self.writes = []

    def __setitem__(self, key, value):
        if not key.startswith('__'):
            self.writes.append((key, type(value).__name__))
        dict.__setitem__(self, key, value)


class Meta(type):
    @classmethod
    def __prepare__(mcs, name, bases): return Log()

    def __new__(mcs, name, bases, space):
        cls = type.__new__(mcs, name, bases, dict(space))
        cls.writes = space.writes
        return cls


class Prepared(metaclass=Meta):
    a = 1
    def a(self): return 'a'
    b = None
    @property
    def b(self): return 'b'


check('a prepared namespace sees both', lambda: Prepared.writes,
    [('a', 'int'), ('a', 'function'), ('b', 'NoneType'), ('b', 'property')])
check('the class of a prepared namespace', lambda: (Prepared().a(), Prepared().b), ('a', 'b'))


class Abstract(abc.ABC):
    m = None
    @abc.abstractmethod
    def m(self): pass


class Concrete(Abstract):
    m = None
    def m(self): return 'concrete'


check('an abstract def after a value', lambda: sorted(Abstract.__abstractmethods__), ['m'])
check('the abstract class', lambda: Abstract(), 'TypeError')
check('a concrete def after a value', lambda: Concrete().m(), 'concrete')


def local(v):
    class Local:
        g = v
        def g(self): return ('g', v)
        class Inner:
            h = None
            def h(self): return ('h', v)
        k = g
    return Local().g(), Local.Inner().h(), Local().k()


check('in a function', lambda: (local(1), local(2)),
    ((('g', 1), ('h', 1), ('g', 1)), (('g', 2), ('h', 2), ('g', 2))))


class Cached:
    a = functools.cached_property(lambda self: 1)
    def a(self): return 'a'
    b = functools.partialmethod(outer, 5)
    def b(self): return 'b'


check('over a cached_property and a partialmethod', lambda: (Cached().a(), Cached().b()), ('a', 'b'))


# ---------------------------------------------------------------- after the class statement

class Later:
    v = None
    def v(self): return 'def'


check('an instance value over the def', lambda: setattr(Later, 'probe', Later()) or
    setattr(Later.probe, 'v', 5) or (Later.probe.v, Later().v()), (5, 'def'))
check('a new value', lambda: setattr(Later, 'v', 6) or (Later().v, Later.v), (6, 6))
check('a new function', lambda: setattr(Later, 'v', outer) or Later().v(1), ('outer', (1,)))
# Not ``del Later.v``: a change to an imported class after its class statement
# is the session's own (D3 in docs/Persistent_Modules_and_Classes.md), so the
# def is still there for the class itself.


def mismatches():
    return [name + ': ' + str(got) for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, result in RESULTS.items():
        print('OK' if result is True else 'FAIL', name, '' if result is True else result)

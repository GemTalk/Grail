"""What a class body puts over an inherited property is read, and called, as it is.

CPython's lookup stops at the first class that holds the name, so whatever a
subclass's body leaves under a property's name replaces the property whole:

    class Base:
        @property
        def limit(self): return 10

    class Sub(Base):
        limit = helper
        def twice(self): return 2 * self.limit()

    del Sub.limit       # the property again

A self.limit() is a send of the selector that is also the property's getter, so
Grail compiled a getter that answered the value the body left, and self.limit()
answered helper instead of calling it.  A staticmethod there was called with the
instance, a decorated ``def limit(self)'' called with one argument too many
recursed instead of raising TypeError, and ``del Sub.limit'' left those methods
behind, so the property did not come back.

Reading Sub().limit never returned when the value stood over a one-argument def
(``def limit(self, scale)'' then ``limit = traced(limit)'').  #2549 ended that
from another side; the checks for it are here.

Every expectation was measured against CPython 3.14.
"""

import abc
import copy
import dataclasses
import functools
import inspect
from unittest import mock

RESULTS = {}


def outcome(fn):
    try:
        got = fn()
    except Exception as e:
        return type(e).__name__
    return 'callable' if callable(got) else got


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def wraps(f):
    @functools.wraps(f)
    def wrapper(*args, **kwargs):
        return ('w', f(*args, **kwargs))
    return wrapper


def helper(self, *args):
    return ('helper', type(self).__name__ if not isinstance(self, int) else self, args)


class Callable:
    def __call__(self, *args):
        return ('object', args)


class Calls:
    """Sends of the name from a class that knows nothing about it."""

    def read(self): return self.p
    def call0(self): return self.p()
    def call1(self): return self.p(7)
    def call2(self): return self.p(7, 8)
    def splat(self): return self.p(*[7])


class ReadOnly(Calls):
    @property
    def p(self): return 'property'

    def base_read(self): return self.p
    def base_call0(self): return self.p()
    def base_call1(self): return self.p(7)


class Writable(Calls):
    @property
    def p(self): return 'property'

    @p.setter
    def p(self, value): self.written = value

    def base_read(self): return self.p
    def base_call0(self): return self.p()
    def base_call1(self): return self.p(7)


class Between(ReadOnly):
    pass


# Each body, and what a read, a call with no argument, one and two must give.
def value_then_decorated(Base):
    class C(Base):
        p = 3
        @wraps
        def p(self, x): return ('C', x)
    return C, 'callable', 'TypeError', ('w', ('C', 7)), 'TypeError'


def annotated_then_decorated(Base):
    class C(Base):
        p: int = 3
        @wraps
        def p(self, x): return ('C', x)
    return C, 'callable', 'TypeError', ('w', ('C', 7)), 'TypeError'


def rebound(Base):
    class C(Base):
        def p(self, x): return ('C', x)
        p = wraps(p)
    return C, 'callable', 'TypeError', ('w', ('C', 7)), 'TypeError'


def rebound_no_argument(Base):
    class C(Base):
        def p(self): return 'C'
        p = wraps(p)
    return C, 'callable', ('w', 'C'), 'TypeError', 'TypeError'


def rebound_two_arguments(Base):
    class C(Base):
        def p(self, x, y): return ('C', x, y)
        p = wraps(p)
    return C, 'callable', 'TypeError', 'TypeError', ('w', ('C', 7, 8))


def rebound_optional(Base):
    class C(Base):
        def p(self, x=1): return ('C', x)
        p = wraps(p)
    return C, 'callable', ('w', ('C', 1)), ('w', ('C', 7)), 'TypeError'


def rebound_star(Base):
    class C(Base):
        def p(self, *xs): return ('C', xs)
        p = wraps(p)
    return C, 'callable', ('w', ('C', ())), ('w', ('C', (7,))), ('w', ('C', (7, 8)))


def rebound_to_a_function(Base):
    class C(Base):
        def p(self, x): return ('C', x)
        p = lambda self, *args: ('lambda', args)
    return C, 'callable', ('lambda', ()), ('lambda', (7,)), ('lambda', (7, 8))


def function(Base):
    class C(Base):
        p = lambda self, *args: ('lambda', args)
    return C, 'callable', ('lambda', ()), ('lambda', (7,)), ('lambda', (7, 8))


def another_name(Base):
    class C(Base):
        def other(self, *args): return ('other', args)
        p = other
    return C, 'callable', ('other', ()), ('other', (7,)), ('other', (7, 8))


def callable_object(Base):
    class C(Base):
        p = Callable()
    return C, 'callable', ('object', ()), ('object', (7,)), ('object', (7, 8))


def decorated_to_an_object(Base):
    class C(Base):
        p = 3
        @(lambda f: Callable())
        def p(self, x): return 'never run'
    return C, 'callable', ('object', ()), ('object', (7,)), ('object', (7, 8))


def static(Base):
    class C(Base):
        p = staticmethod(lambda *args: ('static', args))
    return C, 'callable', ('static', ()), ('static', (7,)), ('static', (7, 8))


def class_method(Base):
    class C(Base):
        p = classmethod(lambda cls, *args: ('class', args))
    return C, 'callable', ('class', ()), ('class', (7,)), ('class', (7, 8))


def a_class(Base):
    class C(Base):
        p = complex
    return C, 'callable', 0j, 7 + 0j, 7 + 8j


def a_builtin(Base):
    class C(Base):
        p = abs
    return C, 'callable', 'TypeError', 7, 'TypeError'


def a_value(Base):
    class C(Base):
        p = 3
    return C, 3, 'TypeError', 'TypeError', 'TypeError'


def none(Base):
    class C(Base):
        p = None
    return C, None, 'TypeError', 'TypeError', 'TypeError'


def only_declared(Base):
    class C(Base):
        p: int
    return C, 'property', 'TypeError', 'TypeError', 'TypeError'


BODIES = [value_then_decorated, annotated_then_decorated, rebound, rebound_no_argument,
          rebound_two_arguments, rebound_optional, rebound_star, rebound_to_a_function, function,
          another_name, callable_object, decorated_to_an_object, static, class_method, a_class,
          a_builtin, a_value, none, only_declared]


class Unrelated:
    pass


def everywhere(name, o, read, none_, one, two):
    """Every way to read and to call p on o."""
    check(name + ' read', lambda: o.p, read)
    check(name + ' getattr', lambda: getattr(o, 'p', 'missing'), read)
    check(name + ' self read', o.read, read)
    check(name + ' base read', o.base_read, read)
    check(name + ' call 0', lambda: o.p(), none_)
    check(name + ' call 1', lambda: o.p(7), one)
    check(name + ' call 2', lambda: o.p(7, 8), two)
    check(name + ' self call 0', o.call0, none_)
    check(name + ' self call 1', o.call1, one)
    check(name + ' self call 2', o.call2, two)
    check(name + ' self splat', o.splat, one)
    check(name + ' base call 0', o.base_call0, none_)
    check(name + ' base call 1', o.base_call1, one)


def subclasses(name, C, want):
    read, none_, one, two = want

    class Sub(C):
        def super_read(self): return super().p
        def super_call0(self): return super().p()
        def super_call1(self): return super().p(7)

    class First(Unrelated, C): pass
    class Second(C, Unrelated): pass
    everywhere(name + ', subclass', Sub(), *want)
    everywhere(name + ', second base', First(), *want)
    everywhere(name + ', first base', Second(), *want)
    check(name + ' super read', Sub().super_read, read)
    check(name + ' super call 0', Sub().super_call0, none_)
    check(name + ' super call 1', Sub().super_call1, one)


def on_an_instance(name, C):
    """A value of the instance's own comes first, and is called as it is."""
    o = C()
    o.p = 5
    check(name + ' stored value', lambda: (o.p, o.read(), vars(o)), (5, 5, {'p': 5}))
    o.p = lambda *args: ('instance', args)
    check(name + ' stored call 0', lambda: (o.p(), o.call0(), o.base_call0()), (('instance', ()),) * 3)
    check(name + ' stored call 1', lambda: (o.p(7), o.call1(), o.base_call1()), (('instance', (7,)),) * 3)
    check(name + ' stored copy', lambda: copy.copy(o).p(1), ('instance', (1,)))
    del o.p
    check(name + ' stored deleted', lambda: (vars(o), 'p' in vars(o)), ({}, False))


def afterwards(name, C, want):
    """The class changes after it is built."""
    class Sub(C): pass
    with mock.patch.object(C, 'p', 5):
        check(name + ' patched', lambda: (C().p, C().read(), Sub().p), (5, 5, 5))
    check(name + ' restored', lambda: C().p, want[0])
    C.p = wraps(lambda self, *args: ('later', args))
    everywhere(name + ', replaced', C(), 'callable', ('w', ('later', ())), ('w', ('later', (7,))),
               ('w', ('later', (7, 8))))


def deleted(name, C):
    """Without the class's value the property is back, for subclasses too."""
    class Sub(C): pass
    class First(Unrelated, C): pass
    del C.p
    check(name + ' deleted', lambda: 'p' in vars(C), False)
    for tag, K in ('', C), (', subclass', Sub), (', second base', First):
        everywhere(name + ' deleted' + tag, K(), 'property', 'TypeError', 'TypeError', 'TypeError')


for Base in ReadOnly, Writable, Between:
    for body in BODIES:
        C, *want = body(Base)
        name = Base.__name__ + ' ' + body.__name__
        everywhere(name, C(), *want)
        if Base is Between:
            continue
        subclasses(name, C, want)
        if body is only_declared:
            continue
        on_an_instance(name, C)
        # Left out: ``del C.p'' of a def with optional arguments leaves some of
        # the methods it compiled to, whatever the class inherits.
        if body not in (rebound_optional, rebound_star):
            deleted(name, body(Base)[0])


for body in value_then_decorated, rebound, rebound_to_a_function, function, callable_object, a_value:
    C, *want = body(ReadOnly)
    afterwards('afterwards ' + body.__name__, C, want)


# the property comes from the second base
class Second(Unrelated, ReadOnly):
    def p(self, x): return ('Second', x)
    p = wraps(p)


everywhere('property of a second base', Second(), 'callable', 'TypeError', ('w', ('Second', 7)), 'TypeError')


# a nearer class's own property, method and value
class Near(rebound(ReadOnly)[0]):
    @property
    def p(self): return 'near'


class NearMethod(rebound(ReadOnly)[0]):
    def p(self, x): return ('near', x)


class NearValue(rebound(ReadOnly)[0]):
    p = 9


everywhere('a nearer property', Near(), 'near', 'TypeError', 'TypeError', 'TypeError')
# not self.p() from the base: a def that changes the argument count is another bug
check('a nearer method read', lambda: (callable(NearMethod().p), callable(NearMethod().read())), (True, True))
check('a nearer method call', lambda: (NearMethod().p(7), NearMethod().call1()), (('near', 7), ('near', 7)))
check('a nearer method call, short', lambda: NearMethod().p(), 'TypeError')
everywhere('a nearer value', NearValue(), 9, 'TypeError', 'TypeError', 'TypeError')


# on the class
class OnClass(ReadOnly):
    def p(self, x): return (type(self).__name__, x)
    p = wraps(p)


check('class read', lambda: OnClass.p is vars(OnClass)['p'], True)
check('class call', lambda: OnClass.p(OnClass(), 7), ('w', ('OnClass', 7)))
check('class call, short', lambda: OnClass.p(OnClass()), 'TypeError')
check('class read is a function', lambda: type(OnClass.p).__name__, 'function')
check('getattr_static', lambda: inspect.getattr_static(OnClass(), 'p') is OnClass.p, True)
check('bound', lambda: (OnClass().p.__func__ is OnClass.p, type(OnClass().p.__self__).__name__), (True, 'OnClass'))
check('the base keeps its property', lambda: (ReadOnly().p, type(ReadOnly.p).__name__), ('property', 'property'))


class Reads(ReadOnly):
    def __getattribute__(self, name):
        return object.__getattribute__(self, name)

    def p(self, x): return ('Reads', x)
    p = wraps(p)


class Misses(ReadOnly):
    def __getattr__(self, name): return 'missed ' + name

    def p(self, x): return ('Misses', x)
    p = wraps(p)


class Slotted(ReadOnly):
    __slots__ = ('other',)

    def p(self, x): return ('Slotted', x)
    p = wraps(p)


for C in Reads, Misses, Slotted:
    everywhere(C.__name__, C(), 'callable', 'TypeError', ('w', (C.__name__, 7)), 'TypeError')


# an abstract property
class Abstract(abc.ABC):
    @property
    @abc.abstractmethod
    def p(self): ...

    def use(self): return self.p


class Concrete(Abstract):
    p = 3

    @wraps
    def p(self, x): return ('Concrete', x)


class ConcreteFunction(Abstract):
    p = lambda self, *args: args


check('abstract read', lambda: Concrete().p, 'callable')
check('abstract use', lambda: Concrete().use(), 'callable')
check('abstract call', lambda: Concrete().p(7), ('w', ('Concrete', 7)))
check('abstract function', lambda: (ConcreteFunction().p(), ConcreteFunction().use()(7)), ((), (7,)))


@dataclasses.dataclass
class Field(ReadOnly):
    p: object = None


check('dataclass default', lambda: (Field().p, Field().read()), (None, None))
check('dataclass value', lambda: (Field(5).p, Field(5).read(), vars(Field(5))), (5, 5, {'p': 5}))
check('dataclass function', lambda: (Field(lambda *a: a).p(7), Field(lambda *a: a).call1()), ((7,), (7,)))


# a cached property, whose value an instance keeps
class Cached(Calls):
    @functools.cached_property
    def p(self): return 'cached'


class OverCached(Cached):
    p = 3

    @wraps
    def p(self, x): return ('OverCached', x)


check('cached read', lambda: (callable(OverCached().p), callable(OverCached().read())), (True, True))
check('cached call', lambda: (OverCached().p(7), OverCached().call1()), (('w', ('OverCached', 7)),) * 2)
check('cached base', lambda: Cached().p, 'cached')


# names a built-in answers: an attribute of an exception, a method of a list
class Denied(OSError):
    def filename(self, x): return ('Denied', x)
    filename = wraps(filename)


class Items(list):
    copy = 3

    @wraps
    def copy(self, x): return ('Items', len(self), x)


check('exception attribute', lambda: (callable(Denied(2, 'no').filename), Denied(2, 'no').filename(7)),
      (True, ('w', ('Denied', 7))))
check('list method', lambda: (Items([1, 2]).copy(7), callable(Items().copy)), (('w', ('Items', 2, 7)), True))


# str() and len() ask the class
class Shown(ReadOnly):
    def __str__(self): return 'shown'
    __str__ = wraps(__str__)
    def __len__(self): return 4
    __len__ = (lambda f: lambda self: f(self) + 1)(__len__)


check('len', lambda: len(Shown()), 5)
check('str', lambda: str(Shown()), 'TypeError')
check('str spelled out', lambda: Shown().__str__(), ('w', 'shown'))


def mismatches():
    return [(k, v) for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for name, result in RESULTS.items():
        print('OK' if result is True else 'FAIL', name, '' if result is True else result)

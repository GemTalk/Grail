"""A method with a private name keeps its decorator.

``def __m(self)'' in class C binds ``_C__m''.  Grail compiled the method under
that name and stored what the decorators returned under ``__m'', where nothing
looks:

    class Client:
        @retry
        def __send(self, data): ...

        def send(self, data):
            return self.__send(data)        # ran without @retry

Nothing was raised.  The same mix of the two spellings made a decorated private
property unreadable, recorded an abstract ``__m'' under a name no subclass can
define, kept private methods out of a metaclass's namespace, and left a private
def unknown to a decorator, an alias or a ``del'' below it in the body.

A private name must behave as any other name does, which is what most of this
file compares.  Every expectation was measured against CPython 3.14.
"""

import abc
import contextlib
import dataclasses
import enum
import functools
import types

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def wraps(f):
    @functools.wraps(f)
    def wrapper(*args, **kwargs):
        return ('w', f(*args, **kwargs))
    return wrapper


def tagged(tag):
    def decorate(f):
        @functools.wraps(f)
        def wrapper(*args, **kwargs):
            return (tag, f(*args, **kwargs))
        return wrapper
    return decorate


def mark(f):
    f.mark = 'marked'
    return f


class Callable:
    def __init__(self, f):
        self.f = f

    def __call__(self, *args):
        return ('callable', len(args))


class Descriptor:
    def __init__(self, f):
        self.f = f

    def __set_name__(self, owner, name):
        self.name = name

    def __get__(self, instance, owner=None):
        return ('descriptor', instance is not None, self.name)


# --- Every kind of method, over four kinds of base, reached every way ---

def every_kind(Base):
    class C(Base):
        @wraps
        def __none(self): return 'none'
        @wraps
        def __one(self, x): return x
        @wraps
        def __opt(self, x, y=5): return (x, y)
        @wraps
        def __star(self, *a, **k): return (a, k)
        @staticmethod
        @wraps
        def __st0(): return 'st0'
        @staticmethod
        @wraps
        def __st1(x): return x
        @classmethod
        @wraps
        def __cl0(cls): return cls.__name__
        @classmethod
        @wraps
        def __cl1(cls, x): return (cls.__name__, x)
        @wraps
        @staticmethod
        def __under(x): return x
        @tagged('outer')
        @wraps
        def __two(self, x): return x
        @Callable
        def __obj(self): pass
        @Descriptor
        def __desc(self): pass
        @property
        @wraps
        def __prop(self): return 'prop'

        def inside(self):
            return {
                'none': self.__none(), 'one': self.__one(1), 'opt': self.__opt(1),
                'opt 2': self.__opt(1, 2), 'opt key': self.__opt(1, y=3),
                'star': self.__star(1, k=2), 'unpacked': self.__one(*[4]),
                'keywords': self.__opt(**{'x': 1}),
                'st0': self.__st0(), 'st1': self.__st1(1),
                'cl0': self.__cl0(), 'cl1': self.__cl1(1),
                'two': self.__two(1), 'obj': self.__obj(), 'desc': self.__desc,
                'prop': self.__prop, 'bound': (lambda f: f(9))(self.__one),
                'C.st1': C.__st1(2), 'C.cl1': C.__cl1(2), 'C.one': C.__one(self, 2),
                'C.under': C.__under(2),
            }

        @classmethod
        def from_class(cls):
            return (cls.__st0(), cls.__st1(1), cls.__cl0(), cls.__cl1(1))

        def stores(self):
            try:
                self.__prop = 1
            except AttributeError as e:
                return str(e)

    class D(C):
        pass

    return C, D


def expected(cls):
    return {
        'none': ('w', 'none'), 'one': ('w', 1), 'opt': ('w', (1, 5)),
        'opt 2': ('w', (1, 2)), 'opt key': ('w', (1, 3)),
        'star': ('w', ((1,), {'k': 2})), 'unpacked': ('w', 4),
        'keywords': ('w', (1, 5)),
        'st0': ('w', 'st0'), 'st1': ('w', 1),
        'cl0': ('w', cls), 'cl1': ('w', (cls, 1)),
        'two': ('outer', ('w', 1)), 'obj': ('callable', 0),
        'desc': ('descriptor', True, '_C__desc'),
        'prop': ('w', 'prop'), 'bound': ('w', 9),
        'C.st1': ('w', 2), 'C.cl1': ('w', ('C', 2)), 'C.one': ('w', 2),
        'C.under': ('w', 2),
    }


for Base in (object, list, dict, Exception):
    for K in every_kind(Base):
        o = K()
        where = '%s(%s)' % (K.__name__, Base.__name__)
        got = {}
        check(where + ' runs', lambda: got.update(o.inside()), None)
        for key, want in expected(K.__name__).items():
            check(where + ' ' + key, lambda: got[key], want)
        check(where + ' through cls', lambda: K.from_class(),
              (('w', 'st0'), ('w', 1), ('w', K.__name__), ('w', (K.__name__, 1))))
        check(where + ' from outside', lambda: (
            o._C__none(), o._C__one(1), o._C__st1(1), o._C__cl1(1), o._C__prop,
            K._C__one(o, 1), K._C__st1(1), K._C__cl1(1), getattr(o, '_C__one')(3)),
            (('w', 'none'), ('w', 1), ('w', 1), ('w', (K.__name__, 1)), ('w', 'prop'),
             ('w', 1), ('w', 1), ('w', (K.__name__, 1)), ('w', 3)))
        check(where + ' not as written', lambda: [
            n for n in ('__none', '__one', '__st1', '__cl1', '__prop', '__desc')
            if hasattr(o, n) or hasattr(K, n)], [])
        check(where + ' dir', lambda: [n for n in dir(K) if n.endswith(('__one', '__prop', '__cl1'))],
              ['_C__cl1', '_C__one', '_C__prop'])
        check(where + ' read-only', lambda: o.stores(),
              "property '_C__prop' of '%s' object has no setter" % K.__qualname__)


# --- What the class dict holds, and the names it reports ---

class Names:
    @mark
    def __i(self): pass
    @staticmethod
    @mark
    def __s(): pass
    @classmethod
    @mark
    def __c(cls): pass
    @wraps
    def __w(self, x, y=2, *, z=3): return (x, y, z)
    @classmethod
    def __plain(cls): pass

    def own(self):
        return [(f.__name__, f.__qualname__) for f in (self.__i, self.__s, self.__c, self.__plain)]


WRITTEN = [('__i', 'Names.__i'), ('__s', 'Names.__s'), ('__c', 'Names.__c'),
           ('__plain', 'Names.__plain')]
check('vars', lambda: [n for n in vars(Names) if n[-3:-1] == '__'],
      ['_Names__i', '_Names__s', '_Names__c', '_Names__w'])
check('kinds in vars', lambda: [type(vars(Names)['_Names__' + n]).__name__ for n in 'iscw'],
      ['function', 'staticmethod', 'classmethod', 'function'])
check('names from inside', lambda: Names().own(), WRITTEN)
check('names in vars', lambda: [vars(Names)['_Names__' + n].__name__ for n in ('i', 's', 'c', 'plain')],
      ['__i', '__s', '__c', '__plain'])
check('names under __func__', lambda: [vars(Names)['_Names__' + n].__func__.__name__ for n in ('s', 'c', 'plain')],
      ['__s', '__c', '__plain'])
check('the mark', lambda: (Names._Names__i.mark, Names._Names__s.mark, Names._Names__c.mark),
      ('marked', 'marked', 'marked'))
check('__wrapped__', lambda: (Names._Names__w.__wrapped__.__name__, Names._Names__w.__wrapped__.__qualname__,
                              Names._Names__w.__wrapped__.__defaults__, Names._Names__w.__wrapped__.__kwdefaults__,
                              Names._Names__w.__wrapped__.__code__.co_name),
      ('__w', 'Names.__w', (2,), {'z': 3}, '__w'))


# --- Which names are mangled, and into what ---

class _Under:
    @wraps
    def __m(self): return 'under'
    def run(self): return self.__m()


class __Two:
    @wraps
    def __m(self): return 'two'
    def run(self): return self.__m()


class __:
    @wraps
    def __m(self): return 'bare'
    def run(self): return self.__m()


class NotPrivate:
    @wraps
    def __x_(self): return 'x_'
    @wraps
    def _y(self): return 'y'
    @wraps
    def __z__(self): return 'z'
    @wraps
    def _NotPrivate__lit(self): return 'lit'
    def run(self): return (self.__x_(), self._y(), self.__z__(), self.__lit())


class Outer:
    class Inner:
        @wraps
        def __m(self): return 'inner'
        def run(self): return self.__m()

    class __Private:
        @wraps
        def __m(self): return 'private'
        def run(self): return self.__m()

    def make(self): return self.__Private()


check('class _Under', lambda: (_Under().run(), _Under()._Under__m()), (('w', 'under'), ('w', 'under')))
check('class __Two', lambda: (__Two().run(), __Two()._Two__m()), (('w', 'two'), ('w', 'two')))
check('class __', lambda: (__().run(), getattr(__(), '__m')()), (('w', 'bare'), ('w', 'bare')))
check('not private', lambda: NotPrivate().run(), (('w', 'x_'), ('w', 'y'), ('w', 'z'), ('w', 'lit')))
check('not private, name', lambda: NotPrivate._NotPrivate__lit.__name__, '_NotPrivate__lit')
check('nested', lambda: (Outer.Inner().run(), Outer.Inner()._Inner__m()), (('w', 'inner'), ('w', 'inner')))
check('private nested', lambda: (Outer().make().run(), Outer().make()._Private__m()),
      (('w', 'private'), ('w', 'private')))


# --- Inheritance ---

class Base1:
    @tagged('1')
    def __m(self, x): return x
    def run1(self): return self.__m(1)


class Both(Base1):
    @tagged('2')
    def __m(self, x): return x
    def run2(self): return (self.__m(2), self._Base1__m(3))


class Spelled(Base1):
    @tagged('3')
    def _Base1__m(self, x): return x


class Base2:
    @tagged('4')
    def __m(self, x): return x
    @staticmethod
    @wraps
    def __s(x): return x
    def run4(self): return (self.__m(4), self.__s(5))


class Multiple(Base1, Base2):
    pass


class Supers(Base1):
    def up(self): return super()._Base1__m(6)


check('a name of its own', lambda: (Both().run1(), Both().run2()), (('1', 1), (('2', 2), ('1', 3))))
check('overridden by spelling it', lambda: Spelled().run1(), ('3', 1))
check('two bases', lambda: (Multiple().run1(), Multiple().run4()), (('1', 1), (('4', 4), ('w', 5))))
check('super()', lambda: Supers().up(), ('1', 6))


# --- The standard library's decorators ---

class Library:
    calls = 0

    @functools.lru_cache(None)
    def __cached(self, x):
        Library.calls += 1
        return x * 2

    @functools.cached_property
    def __once(self):
        Library.calls += 1
        return 'once'

    @contextlib.contextmanager
    def __manager(self, x):
        yield ('managed', x)

    @functools.singledispatchmethod
    def __by_type(self, arg): return 'other'

    @__by_type.register
    def _(self, arg: int): return 'int'

    @staticmethod
    @functools.cache
    def __static_cached(x):
        Library.calls += 1
        return x

    @types.coroutine
    def __coroutine(self): yield 5

    def run(self):
        Library.calls = 0
        out = [self.__cached(2), self.__cached(2), self.__once, self.__once]
        with self.__manager(7) as value:
            out.append(value)
        out += [self.__by_type('a'), self.__by_type(1), self.__static_cached(5), self.__static_cached(5)]
        return out + [list(self.__coroutine()), Library.calls]


check('the standard library', lambda: Library().run(),
      [4, 4, 'once', 'once', ('managed', 7), 'other', 'int', 5, 5, [5], 3])
check('cached_property in __dict__', lambda: (lambda o: (o._Library__once, list(o.__dict__)))(Library()),
      ('once', ['_Library__once']))


# --- Properties ---

class Property:
    def __init__(self): self.v = 1

    @property
    @wraps
    def __p(self): return self.v
    @__p.setter
    def __p(self, v): self.v = v * 10
    @__p.deleter
    def __p(self): self.v = 'gone'

    @property
    def __q(self): return self.v
    @__q.setter
    @wraps
    def __q(self, v): self.v = v

    def run(self):
        out = [self.__p]
        self.__p = 3
        out.append(self.__p)
        del self.__p
        out.append(self.__p)
        self.__q = 4
        return out + [self.__q]


class UserDescriptor:
    def __init__(self, getter, setter=None):
        self.getter, self.set = getter, setter
    def __get__(self, o, t=None): return self if o is None else ('got', self.getter(o))
    def __set__(self, o, v): self.set(o, v)
    def setter(self, f): return UserDescriptor(self.getter, f)


class WithUserDescriptor:
    @UserDescriptor
    def __f(self): return self.v
    @__f.setter
    def __f(self, v): self.v = v
    def run(self):
        self.__f = 5
        return self.__f


class Assigned:
    __x = property(lambda self: self._v, doc='doc')
    @__x.setter
    def __x(self, v): self._v = v
    def run(self):
        self.__x = 9
        return self.__x


class Second:
    @property
    def __x(self): return getattr(self, '_v', 0)
    @__x.setter
    def y(self, v): self._v = v
    def run(self):
        self.y = 3
        return (self.y, self.__x)
    def refused(self): self.__x = 1


check('a decorated property', lambda: Property().run(), [('w', 1), ('w', 30), ('w', 'gone'), 4])
check('its accessors', lambda: [f is not None for f in (
    Property._Property__p.fget, Property._Property__p.fset, Property._Property__p.fdel,
    Property._Property__q.fget, Property._Property__q.fset, Property._Property__q.fdel)],
      [True, True, True, True, True, False])
check('a user descriptor', lambda: (WithUserDescriptor().run(), type(vars(WithUserDescriptor)['_WithUserDescriptor__f'])),
      (('got', 5), UserDescriptor))
check('a setter over an assigned property', lambda: (Assigned().run(), Assigned._Assigned__x.__doc__), (9, 'doc'))
check('a second property', lambda: Second().run(), (3, 3))
check('a second property, the first', lambda: Second().refused(),
      "AttributeError: property '_Second__x' of 'Second' object has no setter")


# --- The body reads a private def: as a decorator, an alias, a value ---

class Decorates:
    __n = 3

    def __plain(f):
        @functools.wraps(f)
        def wrapper(*args): return ('p', f(*args))
        return wrapper

    def __with(n):
        return tagged(n)

    @__plain
    def a(self): return 'a'
    @__plain
    def __b(self): return 'b'
    @__with(__n)
    def c(self): return 'c'
    @staticmethod
    @__plain
    def __d(): return 'd'
    @classmethod
    @__plain
    def __e(cls): return 'e'
    @property
    @__plain
    def __f(self): return 'f'
    if True:
        @__plain
        def __g(self): return 'g'
    def run(self): return (self.a(), self.__b(), self.c(), self.__d(), self.__e(), self.__f, self.__g())


class Aliases:
    def __init__(self, v): self.v = v
    def __less(self, other): return self.v < other.v
    __lt__ = __less
    def __text(self): return 'text %d' % self.v
    __repr__ = __text
    @wraps
    def __deco(self): return self.v
    deco = __deco
    @staticmethod
    @wraps
    def __static(x): return x
    static = __static
    @property
    def __prop(self): return 'prop'
    prop = __prop
    __own = __deco
    def run(self): return (self.deco(), self.static(1), self.prop, self.__own(), self.__deco())


check('a private decorator', lambda: Decorates().run(),
      (('p', 'a'), ('p', 'b'), (3, 'c'), ('p', 'd'), ('p', 'e'), ('p', 'f'), ('p', 'g')))
check('operators by alias', lambda: (Aliases(1) < Aliases(2), Aliases(3) < Aliases(2), repr(Aliases(4))),
      (True, False, 'text 4'))
check('aliases', lambda: Aliases(5).run(), (('w', 5), ('w', 1), 'prop', ('w', 5), ('w', 5)))
check('an alias is the def', lambda: (Aliases.deco is Aliases._Aliases__deco, Aliases.deco.__name__), (True, '__deco'))


class Redefined:
    @wraps
    def __a(self): return 'first'
    def __a(self): return 'second'
    def __b(self): return 'first'
    @wraps
    def __b(self): return 'second'
    @wraps
    def __c(self): return 'first'
    __c = 5
    @wraps
    def _Redefined__d(self): return 'first'
    def __d(self): return 'second'
    @staticmethod
    def __e(): return 'first'
    def __e(self): return 'second'
    def __f(self): return 'first'
    def __f(self, x): return x
    def run(self): return (self.__a(), self.__b(), self.__c, self.__d(), self.__e(), self.__f(1))


check('redefined', lambda: Redefined().run(), ('second', ('w', 'second'), 5, 'second', 'second', 1))


# --- del of a nested class, private or not ---

N = 'module N'


class Deletes:
    class __P: pass
    class N: pass
    kept, __v = (N, __P), 3
    del __P, __v, N
    after = N


class DeletesAgain:
    class N: which = 1
    del N
    class N: which = 2


def deletes_in_a_function():
    N = 'never read: a name the class body binds is looked up there, then globally'

    class C:
        class N: pass
        before = N.__name__
        del N
        after = N
    return (C.before, C.after, hasattr(C, 'N'))


class DeletesMissing:
    class __P: pass
    del __P
    try:
        __P
    except NameError as e:
        error = str(e)


check('del', lambda: [hasattr(Deletes, n) for n in ('_Deletes__P', '_Deletes__v', 'N')], [False, False, False])
check('del, aliases stay', lambda: [c.__name__ for c in Deletes.kept], ['N', '__P'])
check('del, then read', lambda: Deletes.after, 'module N')
check('del, then again', lambda: DeletesAgain.N.which, 2)
check('del in a function', deletes_in_a_function, ('N', 'module N', False))
check('del, then a missing read', lambda: DeletesMissing.error, "name '_DeletesMissing__P' is not defined")


# --- The namespace: metaclass, locals(), abstract methods, hooks ---

class Meta(type):
    def __new__(mcls, name, bases, ns):
        mcls.seen = [(k, type(v).__name__) for k, v in ns.items() if k[-1].isdigit()]
        return super().__new__(mcls, name, bases, ns)


class WithMeta(metaclass=Meta):
    @wraps
    def __m1(self): return 1
    @staticmethod
    @wraps
    def __m2(): return 2
    @classmethod
    @wraps
    def __m3(cls): return 3
    @property
    def __m4(self): return 4
    def __m5(self): return 5
    class __m6: pass
    __m7 = 7
    def run(self): return (self.__m1(), self.__m2(), self.__m3(), self.__m4, self.__m5(), self.__m7)


class Prepared(type):
    def __prepare__(name, bases):
        return dict(given=1)


class WithPrepare(metaclass=Prepared):
    @wraps
    def __m(self): return given
    def __n(self): return 'n'
    keys = sorted(k for k in locals() if k.startswith('_With'))
    def run(self): return (self.__n(), self.given)


class Locals:
    @wraps
    def __m(self): return 'm'
    class __N: pass
    names = sorted(k for k in locals() if k.startswith('_Locals'))
    read = locals()['_Locals__m'](None)


class Abstract(abc.ABC):
    @abc.abstractmethod
    def __a(self): ...
    @property
    @abc.abstractmethod
    def __b(self): ...
    @staticmethod
    @abc.abstractmethod
    def __c(): ...
    @abc.abstractmethod
    @wraps
    def __d(self): ...
    def run(self): return (self.__a(), self.__b, self.__c(), self.__d())


class Concrete(Abstract):
    def _Abstract__a(self): return 'a'
    _Abstract__b = 'b'
    @staticmethod
    def _Abstract__c(): return 'c'
    @wraps
    def _Abstract__d(self): return 'd'


class Hooked:
    def __init_subclass__(cls):
        cls.found = sorted(n for n in vars(cls) if n.startswith('_Hooks'))


class Hooks(Hooked):
    @wraps
    def __a(self): pass
    @property
    @wraps
    def __b(self): pass
    @classmethod
    @wraps
    def __c(cls): pass


check('a metaclass', lambda: Meta.seen, [
    ('_WithMeta__m1', 'function'), ('_WithMeta__m2', 'staticmethod'), ('_WithMeta__m3', 'classmethod'),
    ('_WithMeta__m4', 'property'), ('_WithMeta__m5', 'function'), ('_WithMeta__m6', 'type'), ('_WithMeta__m7', 'int')])
check('a metaclass, called', lambda: WithMeta().run(), (('w', 1), ('w', 2), ('w', 3), 4, 5, 7))
check('__prepare__', lambda: (WithPrepare.keys, WithPrepare().run()),
      (['_WithPrepare__m', '_WithPrepare__n'], ('n', 1)))
check('locals()', lambda: (Locals.names, Locals.read), (['_Locals__N', '_Locals__m'], ('w', 'm')))
check('abstract', lambda: sorted(Abstract.__abstractmethods__),
      ['_Abstract__a', '_Abstract__b', '_Abstract__c', '_Abstract__d'])
check('concrete', lambda: Concrete().run(), ('a', 'b', 'c', ('w', 'd')))
check('__init_subclass__', lambda: Hooks.found, ['_Hooks__a', '_Hooks__b', '_Hooks__c'])


# --- Other shapes of class ---

def in_a_function(tag):
    class Local:
        @tagged(tag)
        def __m(self): return 'm'
        @staticmethod
        @tagged(tag)
        def __s(x): return x
        def run(self): return (self.__m(), self.__s(1))
    return Local


@dataclasses.dataclass(slots=True)
class Slotted:
    x: int = 1
    @wraps
    def __m(self): return self.x
    @staticmethod
    @wraps
    def __s(a): return a
    def run(self): return (self.__m(), self.__s(2))


class WithSlots:
    __slots__ = ('__v',)
    @wraps
    def __m(self):
        self.__v = 3
        return self.__v
    def run(self): return self.__m()


class Colour(enum.Enum):
    RED = 1
    @wraps
    def __m(self): return self.name
    @property
    @wraps
    def __p(self): return self.value
    def run(self): return (self.__m(), self.__p)


class Generators:
    @wraps
    def __g(self): yield 1
    @wraps
    async def __a(self): return 'a'
    def run(self):
        tag, g = self.__g()
        tag2, c = self.__a()
        try:
            c.send(None)
        except StopIteration as e:
            return (tag, list(g), tag2, e.value)


def local_def_in_a_method():
    class C:
        def run(self):
            @wraps
            def __h(x): return x
            return (__h(1), __h.__name__)
    return C().run()


def store_and_delete():
    class C:
        @wraps
        def __m(self): return 'm'
        def run(self): return self.__m()
    o = C()
    out = [o.run()]
    o._C__m = lambda: 'instance'
    out.append(o.run())
    del o._C__m
    out.append(o.run())
    kept, C._C__m = C.__dict__['_C__m'], lambda self: 'patched'
    out.append(o.run())
    C._C__m = kept
    return out + [o.run()]


def refuses(f):
    raise ValueError('refused ' + f.__name__)


def a_decorator_raises():
    class C:
        @refuses
        def __m(self): pass


class NotCallable:
    @(lambda f: None)
    def __a(self): pass
    @(lambda f: 7)
    def __b(self): pass
    def run(self): return (self.__a, self.__b)


check('in a function', lambda: (in_a_function('p')().run(), in_a_function('q')().run()),
      ((('p', 'm'), ('p', 1)), (('q', 'm'), ('q', 1))))
check('a slots dataclass', lambda: Slotted(4).run(), (('w', 4), ('w', 2)))
check('__slots__', lambda: WithSlots().run(), ('w', 3))
check('an enum', lambda: (Colour.RED.run(), list(Colour.__members__)), ((('w', 'RED'), ('w', 1)), ['RED']))
check('generators', lambda: Generators().run(), ('w', [1], 'w', 'a'))
check('a def in a method', local_def_in_a_method, (('w', 1), '__h'))
check('store and delete', store_and_delete, [('w', 'm'), 'instance', ('w', 'm'), 'patched', ('w', 'm')])
check('a decorator that raises', a_decorator_raises, 'ValueError: refused __m')
check('a result that is not callable', lambda: NotCallable().run(), (None, 7))
check('a missing argument', lambda: Names()._Names__w(),
      "TypeError: Names.__w() missing 1 required positional argument: 'x'")


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

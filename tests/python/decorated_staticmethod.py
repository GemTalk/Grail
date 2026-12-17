"""@staticmethod over a decorated def is static through an instance too.

``@staticmethod @functools.lru_cache def f(x)'' is staticmethod(lru_cache(f)).
Grail ran the decorators under @staticmethod and stored what they returned as
it was, so the class held an ordinary function and an instance bound itself to
it:

    class Text:
        @staticmethod
        @functools.lru_cache
        def slug(title): ...

        def url(self):
            return self.slug(self.title)

raised "slug() takes 1 positional argument but 2 were given".  Text.slug(t) was
right, and so was a @staticmethod with no other decorator.

Every expectation was measured against CPython 3.14.
"""

import abc
import contextlib
import dataclasses
import functools
import inspect
from unittest import mock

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


def bare(f):
    def wrapper(*args):
        return ('b', f(*args))
    return wrapper


def same(f):
    return f


def tagged(tag):
    def decorate(f):
        @functools.wraps(f)
        def wrapper(*args, **kwargs):
            return (tag, f(*args, **kwargs))
        return wrapper
    return decorate


class Callable:
    def __init__(self, f):
        self.f = f

    def __call__(self, *args):
        return ('c', self.f(*args))


class Text:
    @staticmethod
    @wraps
    def wrapped(x, y=2):
        return (x, y)

    @staticmethod
    @bare
    def plain_wrapper(x):
        return x

    @staticmethod
    @same
    def unchanged(x):
        return x

    @staticmethod
    @functools.lru_cache
    def cached(x):
        return [x]

    @staticmethod
    @functools.lru_cache(maxsize=2)
    def cached2(x):
        return [x]

    @staticmethod
    @contextlib.contextmanager
    def opened(x):
        yield ('open', x)

    @staticmethod
    @tagged('outer')
    @tagged('inner')
    def twice(x):
        return x

    @staticmethod
    @Callable
    def instance(x):
        return x

    @staticmethod
    @wraps
    def nothing():
        return 'nothing'

    @staticmethod
    @wraps
    def anything(*args, **kwargs):
        return args, kwargs

    @staticmethod
    def undecorated(x):
        return x

    @classmethod
    @wraps
    def of_class(cls, x):
        return (cls.__name__, x)

    @wraps
    def of_instance(self, x):
        return (type(self).__name__, x)

    def through_self(self):
        return (self.wrapped(1), self.wrapped(1, y=3), self.plain_wrapper(2),
                self.cached(3), self.twice(4), self.instance(5),
                self.nothing(), self.undecorated(7))

    @classmethod
    def through_cls(cls):
        return cls.wrapped(1), cls.cached(3)


class Sub(Text):
    pass


class Overrides(Text):
    @staticmethod
    @wraps
    def wrapped(x, y=2):
        return ('sub', x, y)

    @staticmethod
    @wraps
    def of_instance(x):
        return ('static now', x)

    def both(self):
        return self.wrapped(1), super().wrapped(1), super().of_instance(2)


ALL = ((('w', (1, 2)), ('w', (1, 3)), ('b', 2), [3],
        ('outer', ('inner', 4)), ('c', 5), ('w', 'nothing'), 7))

for where, obj in (('instance', Text()), ('subclass instance', Sub()),
                   ('class', Text), ('subclass', Sub)):
    check(where + ': wraps', lambda: obj.wrapped(1), ('w', (1, 2)))
    check(where + ': a keyword', lambda: obj.wrapped(1, y=5), ('w', (1, 5)))
    check(where + ': a plain wrapper', lambda: obj.plain_wrapper(1), ('b', 1))
    check(where + ': the def itself', lambda: obj.unchanged(1), 1)
    check(where + ': lru_cache', lambda: obj.cached(1), [1])
    check(where + ': lru_cache(maxsize)', lambda: obj.cached2(1), [1])
    check(where + ': two decorators', lambda: obj.twice(1), ('outer', ('inner', 1)))
    check(where + ': a callable object', lambda: obj.instance(1), ('c', 1))
    check(where + ': no parameters', lambda: obj.nothing(), ('w', 'nothing'))
    check(where + ': *args', lambda: obj.anything(1, 2, k=3),
          ('w', ((1, 2), {'k': 3})))
    check(where + ': getattr', lambda: getattr(obj, 'wrapped')(1), ('w', (1, 2)))
    check(where + ': a classmethod still binds', lambda: obj.of_class(1)[1][1], 1)

    def held():
        f = obj.wrapped
        return f(1)
    check(where + ': held first', held, ('w', (1, 2)))

    def opened():
        with obj.opened(1) as value:
            return value
    check(where + ': contextmanager', opened, ('open', 1))
    check(where + ': is a function', lambda: (inspect.isfunction(obj.wrapped),
                                              inspect.ismethod(obj.wrapped)),
          (True, False))
    check(where + ': one too many', lambda: obj.wrapped(1, 2, 3),
          'TypeError: Text.wrapped() takes from 1 to 2 positional arguments '
          'but 3 were given')

check('through self', lambda: Text().through_self(), ALL)
check('through self in a subclass', lambda: Sub().through_self(), ALL)
check('through cls', lambda: Text().through_cls(), (('w', (1, 2)), [3]))
check('a method still binds', lambda: Text().of_instance(1), ('w', ('Text', 1)))


# ---- the class holds a staticmethod ---------------------------------------

def held_by_the_class():
    names = 'wrapped plain_wrapper cached opened twice undecorated'.split()
    return {type(vars(Text)[name]).__name__ for name in names}


def one_cache():
    Text.cached.cache_clear()
    first = Text().cached(8)
    again = Text.cached(8)
    info = Text().cached.cache_info()
    return first is again, info.hits, info.misses


check('held by the class', held_by_the_class, {'staticmethod'})
check('its function', lambda: vars(Text)['wrapped'].__func__ is Text.wrapped, True)
check('one function everywhere', lambda: Text().wrapped is Text.wrapped, True)
check('one cache everywhere', one_cache, (True, 1, 1))
check('names', lambda: (Text().wrapped.__name__, Text().wrapped.__qualname__),
      ('wrapped', 'Text.wrapped'))


# ---- overriding, patching and storing -------------------------------------

def patched():
    with mock.patch.object(Text, 'wrapped', return_value=7) as m:
        got = Text().wrapped(1), Text.wrapped(2)
        calls = [c.args for c in m.call_args_list]
    return got, calls, Text().wrapped(1)


def patched_through_self():
    with mock.patch.object(Text, 'cached', return_value=7):
        got = Text().through_self()[3]
    return got, Text().through_self()[3]


def moved():
    class Other:
        taken = vars(Text)['wrapped']
        again = staticmethod(wraps(lambda x: x))
    return Other().taken(1), Other().again(2)


check('overridden', lambda: Overrides().both(),
      (('w', ('sub', 1, 2)), ('w', (1, 2)), ('w', ('Overrides', 2))))
check('a static over a method', lambda: Overrides().of_instance(1),
      ('w', ('static now', 1)))
check('patched', patched, ((7, 7), [(1,), (2,)], ('w', (1, 2))))
check('patched, through self', patched_through_self, (7, [3]))
check('moved to another class', moved, (('w', (1, 2)), ('w', 2)))


# ---- other kinds of class -------------------------------------------------

class Abstract(abc.ABC):
    @staticmethod
    @abc.abstractmethod
    def build(x):
        return ('abstract', x)


class Concrete(Abstract):
    @staticmethod
    @wraps
    def build(x):
        return ('concrete', x)


class Meta(type):
    def __new__(mcls, name, bases, ns):
        cls = super().__new__(mcls, name, bases, ns)
        cls.kinds = {k: type(v).__name__ for k, v in ns.items() if k == 'sm'}
        return cls


class WithMeta(metaclass=Meta):
    @staticmethod
    @wraps
    def sm(x):
        return x


@dataclasses.dataclass(slots=True)
class Slotted:
    n: int = 1

    @staticmethod
    @wraps
    def sm(x):
        return x

    def use(self):
        return self.sm(self.n)


def in_a_function(tag):
    def local(f):
        @functools.wraps(f)
        def wrapper(*args):
            return (tag, f(*args))
        return wrapper

    class Local:
        @staticmethod
        @local
        def sm(x):
            return (tag, x)

        def use(self):
            return self.sm(1)
    return Local().use(), Local().sm(2), Local.sm(3)


class Conditional:
    if True:
        @staticmethod
        @wraps
        def sm(x):
            return x


check('abstract', lambda: Abstract(),
      "TypeError: Can't instantiate abstract class Abstract without an "
      "implementation for abstract method 'build'")
check('abstract, called', lambda: Abstract.build(1), ('abstract', 1))
check('concrete', lambda: Concrete().build(1), ('w', ('concrete', 1)))
check('a metaclass', lambda: (WithMeta().sm(1), WithMeta.kinds), (('w', 1), {'sm': 'staticmethod'}))
check('a slots dataclass', lambda: (Slotted(3).use(), Slotted.sm(4)), (('w', 3), ('w', 4)))
check('a class in a function', lambda: in_a_function('t'),
      (('t', ('t', 1)), ('t', ('t', 2)), ('t', ('t', 3))))
check('a def under if', lambda: Conditional().sm(1), ('w', 1))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

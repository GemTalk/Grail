"""A property over a base class's method is what the base's own calls of it read.

CPython's ``self.m()`` reads the attribute and calls what it finds, so a
subclass that makes m a property has the base's calls read the property and
call its value:

    class Base:
        def m(self): return 'base'
        def use(self): return self.m()

    class Sub(Base):
        @property
        def m(self): return helper

    Sub().use()           # helper()

Grail compiles ``self.m()`` in Base to a send of Base's own def, and a
@property to a getter that answers to that same send, so ``Sub().use()``
answered helper without calling it.  A def with a default or ``*args``, sent
another way, reached the getter's argument check instead ("Sub.m() takes 1
positional argument but 2 were given"), and a decorated property, one assigned
in the body or one stored after the class statement left the base's own def
running.

Every expectation was measured against CPython 3.14.
"""

import functools
import inspect

RESULTS = {}


def outcome(fn):
    try:
        got = fn()
    except Exception as e:
        return type(e).__name__
    if got is target:
        return 'target'
    return 'callable' if callable(got) else got


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def target(*args, **kwargs):
    return ('target', args, kwargs)


def wraps(f):
    @functools.wraps(f)
    def wrapper(self):
        return f(self)
    return wrapper


# The base's def, in each shape a call can be compiled for, and the base's own
# calls of it.  In the SAME class body: that is what makes ``self.m()'' a send
# of the def rather than a read of the attribute.
class Fixed0:
    def m(self): return ('base',)

    def read(self): return self.m
    def call0(self): return self.m()
    def call1(self): return self.m(1)
    def call2(self): return self.m(1, 2)
    def keyword(self): return self.m(a=1)
    def splat(self): return self.m(*[1])


class Fixed1:
    def m(self, a): return ('base', a)

    def read(self): return self.m
    def call0(self): return self.m()
    def call1(self): return self.m(1)
    def call2(self): return self.m(1, 2)
    def keyword(self): return self.m(a=1)
    def splat(self): return self.m(*[1])


class Fixed2:
    def m(self, a, b): return ('base', a, b)

    def read(self): return self.m
    def call0(self): return self.m()
    def call1(self): return self.m(1)
    def call2(self): return self.m(1, 2)
    def keyword(self): return self.m(a=1)
    def splat(self): return self.m(*[1])


class Star:
    def m(self, *a): return ('base',) + a

    def read(self): return self.m
    def call0(self): return self.m()
    def call1(self): return self.m(1)
    def call2(self): return self.m(1, 2)
    def keyword(self): return self.m(a=1)
    def splat(self): return self.m(*[1])


class Default:
    def m(self, a=1): return ('base', a)

    def read(self): return self.m
    def call0(self): return self.m()
    def call1(self): return self.m(1)
    def call2(self): return self.m(1, 2)
    def keyword(self): return self.m(a=1)
    def splat(self): return self.m(*[1])


class KeywordOnly:
    def m(self, *, a=1): return ('base', a)

    def read(self): return self.m
    def call0(self): return self.m()
    def call1(self): return self.m(1)
    def call2(self): return self.m(1, 2)
    def keyword(self): return self.m(a=1)
    def splat(self): return self.m(*[1])


class Class:
    @classmethod
    def m(cls, *a): return ('base',) + a

    def read(self): return self.m
    def call0(self): return self.m()
    def call1(self): return self.m(1)
    def call2(self): return self.m(1, 2)
    def keyword(self): return self.m(a=1)
    def splat(self): return self.m(*[1])


class Static:
    @staticmethod
    def m(*a): return ('base',) + a

    def read(self): return self.m
    def call0(self): return self.m()
    def call1(self): return self.m(1)
    def call2(self): return self.m(1, 2)
    def keyword(self): return self.m(a=1)
    def splat(self): return self.m(*[1])


# Each way of putting a property under the name, in a subclass of Base.
def plain(Base):
    class Sub(Base):
        @property
        def m(self): return target
    return Sub


def with_setter(Base):
    class Sub(Base):
        @property
        def m(self): return target

        @m.setter
        def m(self, value): self.written = value
    return Sub


def decorated(Base):
    class Sub(Base):
        @property
        @wraps
        def m(self): return target
    return Sub


def assigned(Base):
    class Sub(Base):
        m = property(lambda self: target)
    return Sub


def stored_later(Base):
    class Sub(Base):
        pass
    Sub.m = property(lambda self: target)
    return Sub


def below(Base):
    class Below(plain(Base)):
        pass
    return Below


CALLS = (
    ('read', lambda o: o.read(), 'target'),
    ('call0', lambda o: o.call0(), ('target', (), {})),
    ('call1', lambda o: o.call1(), ('target', (1,), {})),
    ('call2', lambda o: o.call2(), ('target', (1, 2), {})),
    ('keyword', lambda o: o.keyword(), ('target', (), {'a': 1})),
    ('splat', lambda o: o.splat(), ('target', (1,), {})),
    ('outside', lambda o: o.m(1), ('target', (1,), {})),
)

SHAPES = (Fixed0, Fixed1, Fixed2, Star, Default, KeywordOnly, Class, Static)

for Base in SHAPES:
    shape = Base.__name__
    for form in (plain, with_setter, decorated, assigned, stored_later, below):
        Sub = form(Base)
        for call, fn, want in CALLS:
            check(' '.join((form.__name__, 'over', shape, call)), lambda: fn(Sub()), want)


# The property itself: read, from the class, its accessors and their metadata.
class Base:
    def m(self): return 'base'
    def md(self, a=1): return ('base', a)
    def use(self): return self.m()
    def used(self, *a): return self.md(*a)


class Sub(Base):
    @property
    def m(self):
        "the docstring"
        return target

    @property
    def md(self): return self._md

    @md.setter
    def md(self, value): self._md = value

    @md.deleter
    def md(self): del self._md


def written(o, value):
    o.md = value
    return o.md is value, o.used(), o.used(5)


def message(fn):
    try:
        fn()
    except AttributeError as e:
        return str(e)


def deleted(o):
    o.md = target
    del o.md
    return o.md


check('read', lambda: Sub().m, 'target')
check('class read', lambda: (type(Sub.m).__name__, Sub.m is Sub.__dict__['m'], 'm' in vars(Sub)), ('property', True, True))
check('docstring', lambda: (Sub.m.__doc__, Sub.__dict__['m'].__doc__), ('the docstring', 'the docstring'))
check('getter', lambda: (Sub.m.fget.__name__, Sub.m.fget.__qualname__, Sub.m.fget(Sub()) is target), ('m', 'Sub.m', True))
check('getter signature', lambda: str(inspect.signature(Sub.m.fget)), '(self)')
check('__get__', lambda: Sub.m.__get__(Sub(), Sub), 'target')
check('getattr', lambda: (getattr(Sub(), 'm') is target, hasattr(Sub(), 'm'), 'm' in dir(Sub())), (True, True, True))
check('getattr_static', lambda: type(inspect.getattr_static(Sub(), 'm')).__name__, 'property')
check('store refused', lambda: message(lambda: setattr(Sub(), 'm', 1)), "property 'm' of 'Sub' object has no setter")
check('delete refused', lambda: message(lambda: delattr(Sub(), 'm')), "property 'm' of 'Sub' object has no deleter")
check('setter', lambda: written(Sub(), target), (True, ('target', (), {}), ('target', (5,), {})))
check('deleter', lambda: deleted(Sub()), 'AttributeError')
check('accessor names', lambda: (Sub.md.fget.__name__, Sub.md.fset.__name__, Sub.md.fdel.__name__), ('md', 'md', 'md'))
check('use', lambda: Sub().use(), ('target', (), {}))


# super() from a subclass reads the property; a subclass's own property wins.
class Reads(Sub):
    def read_super(self): return super().m
    def call_super(self): return super().m()


class Again(Sub):
    @property
    def m(self): return ('again', super().m is target)


check('super read', lambda: Reads().read_super(), 'target')
check('super call', lambda: Reads().call_super(), ('target', (), {}))
check('below use', lambda: Reads().use(), ('target', (), {}))
check('property over the property', lambda: Again().m, ('again', True))
check('property over the property, used', lambda: Again().use(), 'TypeError')


# A getter that raises: the traceback names the base's call and the getter.
class Raises(Base):
    @property
    def m(self):
        raise ValueError('from the getter')


def raised():
    try:
        Raises().use()
    except ValueError as e:
        frames = e.__traceback__.tb_next
        names = []
        while frames is not None:
            names.append(frames.tb_frame.f_code.co_name)
            frames = frames.tb_next
        return names


check('getter raises', raised, ['use', 'm'])


# A cached property over the def, and two properties over it, one below the other.
class Cached(Base):
    @functools.cached_property
    def m(self): return target


class First(Base):
    @property
    def m(self): return lambda: 'first'


class Second(First):
    @property
    def m(self): return lambda: 'second'


check('cached property', lambda: (Cached().use(), Cached().m is target), (('target', (), {}), True))
check('two properties', lambda: (First().use(), Second().use(), Second().m()), ('first', 'second', 'second'))


# A property over a classmethod: the class reads the property object.
class ClassBase:
    @classmethod
    def m(cls): return 'class'
    def use(self): return self.m()

    @classmethod
    def use_on_class(cls): return cls.m()


class OverClass(ClassBase):
    @property
    def m(self): return target


check('over a classmethod', lambda: OverClass().use(), ('target', (), {}))
check('over a classmethod, from the class', lambda: OverClass.use_on_class(), 'TypeError')


# Unchanged: a property over nothing, and a def over a base's property.
class Alone:
    @property
    def m(self): return 3
    def use(self): return self.m


class PropertyBase:
    @property
    def m(self): return 5
    def use(self): return self.m


class DefOver(PropertyBase):
    def m(self): return 'def'


check('property over nothing', lambda: (Alone().use(), type(Alone.__dict__['m']).__name__), (3, 'property'))
check('def over a property', lambda: (DefOver().m(), callable(DefOver().use())), ('def', True))


def mismatches():
    return [(k, v) for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for name, result in RESULTS.items():
        print('OK' if result is True else 'FAIL', name, '' if result is True else result)

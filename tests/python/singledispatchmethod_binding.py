"""Fixture: singledispatchmethod dispatches and binds as CPython's does.

CPython picks the implementation by the first argument the CALLER passed, then
binds that implementation through its own __get__:

    self._dispatch(args[0].__class__).__get__(self._obj, self._cls)(*args, **kwargs)

Grail decided both from the default implementation.  ``A.m(a, x)`` chose by x
instead of a; a staticmethod registered on an ordinary method was passed self; and
a classmethod always received the class that defined it, or, once a subclass
existed, sometimes that subclass.  Every check holds under CPython 3.14.
"""

import functools
import inspect
from functools import lru_cache, partial, partialmethod, singledispatchmethod

r = {}


def name(value):
    return value.__name__ if isinstance(value, type) else type(value).__name__


def answer(tag):
    """An implementation that answers its tag and what it was passed."""
    def implementation(*args, **keywords):
        return [tag] + [name(each) for each in args] + sorted(keywords)
    return implementation


def error(function, *args, **keywords):
    try:
        return function(*args, **keywords)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class A:
    @singledispatchmethod
    def m(self, value=None, **keywords):
        return ['default', name(self), name(value)] + sorted(keywords)

    @m.register(int)
    def _(self, value=None, **keywords):
        return ['int', name(self), name(value)] + sorted(keywords)

    @m.register(str)
    def _(self, value=None):
        return ['str', name(self), name(value)]

    def through_self(self, value):
        return self.m(value)

    def through_type(self, value):
        return type(self).m(self, value)

    @classmethod
    def through_cls(cls, instance, value):
        return cls.m(instance, value)


class B(A):
    def m(self, value):
        return super().m(value)

    def explicit_super(self, value):
        return super(B, self).m(value)

    def base_by_name(self, value):
        return A.m(self, value)


class C(A):
    pass


a, b, c = A(), B(), C()

# Read through an instance, the argument chooses.
r['through_an_instance'] = [a.m(1), a.m('s'), a.m(1.5), c.m(1), a.through_self(1),
                            b.m(1), b.explicit_super('s'), a.m(1, key=2)]

# Read through the class, the instance is the first argument, so it chooses.
r['through_the_class'] = [A.m(a, 1), A.m(a, 's'), C.m(c, 1), a.through_type(1),
                          A.through_cls(a, 1), b.base_by_name(1), A.m(a, value=1)]

r['the_class_read_as_a_value'] = [
    getattr(A, 'm')(a, 1), partial(A.m, a)(1), list(map(A.m, [a, 1], [1, 's'])),
    A.m(*[a, 1]), super(B, B).m(b, 1)]

# No instance has to be involved.
r['through_the_class_with_other_values'] = [A.m(1, 's'), A.m('s', 1), A.m(1), A.m(None, 1)]


class D(A):
    pass


# The method's own class can be registered once it exists.
A.m.register(D, answer('D'))
r['the_class_itself_registered'] = [A.m(D(), 1), D.m(D(), 1), D().m(1), D().m(D()), a.m(D())]


# Each implementation binds in its own way, whatever kind the default is.
def kinds(decorate):
    class Mixed:
        m = singledispatchmethod(decorate(answer('default')))

    class Sub(Mixed):
        pass

    Mixed.m.register(int, staticmethod(answer('static')))
    Mixed.m.register(str, classmethod(answer('class')))
    Mixed.m.register(float, answer('function'))
    Mixed.m.register(bytes, partialmethod(answer('partialmethod'), [5]))
    Mixed.m.register(dict, partial(answer('partial'), [5]))
    Mixed.m.register(set, singledispatchmethod(answer('nested')))
    Mixed.m.register(tuple, lru_cache(answer('cached')))
    return [[read.m(value, 2) for value in (1, 's', 1.5, b'', {}, set(), (), None)]
            for read in (Mixed, Mixed(), Sub, Sub())]


plain, static, class_ = kinds(lambda f: f), kinds(staticmethod), kinds(classmethod)
r['a_plain_default'] = plain
r['only_the_default_depends_on_the_default'] = [
    [row[:-1] for row in rows] == [row[:-1] for row in plain] for rows in (static, class_)]
r['static_and_class_defaults'] = [[row[-1] for row in rows] for rows in (static, class_)]


# A classmethod receives the class it was read through.
class Base:
    @singledispatchmethod
    @classmethod
    def make(cls, value):
        return 'default', name(cls)

    @make.register(int)
    @classmethod
    def _(cls, value):
        return 'int', name(cls)

    @singledispatchmethod
    @staticmethod
    def plain(value):
        return 'default'

    @plain.register(int)
    @staticmethod
    def _(value):
        return 'int'


before = [Base.make(1), Base.make('s')]


class Derived(Base):
    pass


class MoreDerived(Derived):
    pass


r['a_classmethod_on_a_subclass'] = [
    before, [read.make(value) for read in (Base, Base(), Derived, Derived(), MoreDerived)
             for value in (1, 's')]]
r['a_staticmethod_on_a_subclass'] = [
    read.plain(value) for read in (Base, Base(), Derived, Derived()) for value in (1, 's')]


# An object with its own __get__ decides, and one without cannot be used.
class Binds:
    def __get__(self, instance, owner=None):
        return lambda *args: [name(instance), name(owner)] + [name(each) for each in args]

    def __call__(self, *args):
        return 'called unbound'


class OnlyCallable:
    def __call__(self, *args):
        return 'called unbound'


class Custom:
    m = singledispatchmethod(Binds())
    m.register(int, OnlyCallable())
    m.register(str, dict)


r['its_own_get'] = [Custom().m(None), Custom.m(None), Custom.m(Custom(), 1)]
r['no_get'] = [error(Custom().m, 1), error(Custom.m, 1), error(Custom().m, 's')]

r['no_argument'] = [error(a.m), error(A.m), error(a.m, value=1), error(Base.make),
                    error(Custom.m)]

# The descriptor is not callable; what a read answers is.
descriptor = A.__dict__['m']
r['the_descriptor'] = [callable(descriptor), callable(A.m), callable(a.m),
                       error(descriptor, a, 1), error(singledispatchmethod(answer('x')), 1)]
r['get_called_by_hand'] = [
    descriptor.__get__(a, A)(1), descriptor.__get__(None, A)(a, 1), descriptor.__get__(a)(1)]


# What a read answers takes its metadata from the wrapped method.
class Documented:
    @singledispatchmethod
    def m(self, value: int) -> str:
        "The docstring."

    @m.register(list)
    def _(self, value):
        pass


def metadata(read):
    return [read.__name__, read.__qualname__, read.__module__ == __name__, read.__doc__,
            sorted(read.__annotations__), read.__type_params__,
            hasattr(read, '__isabstractmethod__'), str(inspect.signature(read)),
            type(read).__name__, type(read).__module__]


r['metadata'] = [metadata(Documented.m), metadata(Documented().m)]
r['no_metadata'] = [hasattr(Custom.m, '__name__'), hasattr(Custom.m, '__qualname__'),
                    repr(Custom.m)]


EXPECTED = {
    'through_an_instance': [
        ['int', 'A', 'int'], ['str', 'A', 'str'], ['default', 'A', 'float'], ['int', 'C', 'int'],
        ['int', 'A', 'int'], ['int', 'B', 'int'], ['str', 'B', 'str'], ['int', 'A', 'int', 'key']],
    'through_the_class': [
        ['default', 'A', 'int'], ['default', 'A', 'str'], ['default', 'C', 'int'],
        ['default', 'A', 'int'], ['default', 'A', 'int'], ['default', 'B', 'int'],
        ['default', 'A', 'int']],
    'the_class_read_as_a_value': [
        ['default', 'A', 'int'], ['default', 'A', 'int'],
        [['default', 'A', 'int'], ['int', 'int', 'str']],
        ['default', 'A', 'int'], ['default', 'B', 'int']],
    'through_the_class_with_other_values': [
        ['int', 'int', 'str'], ['str', 'str', 'int'], ['int', 'int', 'NoneType'],
        ['default', 'NoneType', 'int']],
    'the_class_itself_registered': [
        ['D', 'D', 'int'], ['D', 'D', 'int'], ['int', 'D', 'int'], ['D', 'D', 'D'], ['D', 'A', 'D']],
    'a_plain_default': [
        [['static', 'int', 'int'], ['class', owner, 'str', 'int'],
         ['function'] + instance + ['float', 'int'],
         ['partialmethod'] + (instance + ['list', 'bytes'] if instance else ['bytes', 'list']) + ['int'],
         ['partial', 'list'] + instance + ['dict', 'int'],
         ['nested'] + instance + ['set', 'int'],
         ['cached'] + instance + ['tuple', 'int'],
         ['default'] + instance + ['NoneType', 'int']]
        for owner, instance in (('Mixed', []), ('Mixed', ['Mixed']), ('Sub', []), ('Sub', ['Sub']))],
    'only_the_default_depends_on_the_default': [True, True],
    'static_and_class_defaults': [
        [['default', 'NoneType', 'int']] * 4,
        [['default', owner, 'NoneType', 'int'] for owner in ('Mixed', 'Mixed', 'Sub', 'Sub')]],
    'a_classmethod_on_a_subclass': [
        [('int', 'Base'), ('default', 'Base')],
        [(tag, owner) for owner in ('Base', 'Base', 'Derived', 'Derived', 'MoreDerived')
         for tag in ('int', 'default')]],
    'a_staticmethod_on_a_subclass': ['int', 'default'] * 4,
    'its_own_get': [['Custom', 'Custom', 'NoneType'], ['NoneType', 'Custom', 'NoneType'],
                    ['NoneType', 'Custom', 'Custom', 'int']],
    'no_get': ["AttributeError: 'OnlyCallable' object has no attribute '__get__'"] * 2
              + ["AttributeError: type object 'dict' has no attribute '__get__'"],
    'no_argument': ['TypeError: m requires at least 1 positional argument'] * 3
                   + ['TypeError: make requires at least 1 positional argument',
                      'TypeError: singledispatchmethod method requires at least 1 positional argument'],
    'the_descriptor': [False, True, True]
                      + ["TypeError: 'singledispatchmethod' object is not callable"] * 2,
    'get_called_by_hand': [['int', 'A', 'int'], ['default', 'A', 'int'], ['int', 'A', 'int']],
    'metadata': [['m', 'Documented.m', True, 'The docstring.', ['return', 'value'], (), False,
                  '(self, value: int) -> str', '_singledispatchmethod_get', 'functools']] * 2,
    'no_metadata': [False, False, '<single dispatch method ?>'],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-42s -> %s' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, ascii(actual)))
    print(SUMMARY)

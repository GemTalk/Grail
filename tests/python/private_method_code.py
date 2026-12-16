"""Fixture: a private method (``def __m`` in a class body) has a ``__code__``
(#2406).

A class-body def's code object lives in its class's ``___methodCodeTable___``,
which a method handle reads by its SELECTOR.  The table was keyed by the name
as WRITTEN (``__m``), while the selector is the mangled binding (``_P__m``),
so every private method answered AttributeError for ``__code__`` -- and
``hasattr(f, '__code__')``, the usual is-this-a-function probe, said it was not
one.  The other per-method tables (doc, signature, defaults, annotations) were
keyed by the mangled name already.

Every expectation is CPython 3.14's, verified by running this file directly.

KNOWN holds CPython's answer where Grail does not give it yet, kept out of
DISAGREEMENTS: a property with a private name (``def __p`` under
``@property``) reads from its class as its getter FUNCTION, not as a
property, so its accessors cannot be reached through ``fget``/``fset``.
The class records its property names as written (``__p``) while the
attribute is looked up by the mangled name (``_Prop__p``), the same mismatch
as #2406 in a different table.

* ``plain``: the issue's repro, through the class and through an instance.
* ``kinds``: @classmethod, @staticmethod, a def with defaults, a
  ``__m_`` that mangles and a ``__m__`` that does not.
* ``class_names``: a class whose name has leading underscores (mangled
  without them) and a class nested in a class.
* ``function_local``: a class defined in a function.
* ``class_cell``: a private method that uses zero-argument ``super()``
  closes over the class cell.
* ``private_property``: a property with a private name, its getter, setter
  and deleter.
* ``probes``: what inspect and functools read from ``__code__``.
"""

import functools
import inspect

r = {}


def rec(k, fn):
    try:
        r[k] = fn()
    except BaseException as e:
        r[k] = '%s: %s' % (type(e).__name__, e)


class P:
    def __m(self):
        pass

    @classmethod
    def __c(cls):
        return cls

    @staticmethod
    def __s(a, b):
        return a + b

    def __d(self, a, b=2, *, c=3):
        return a + b + c

    def __t_(self):
        pass

    def __u__(self):
        pass


def _plain():
    code = P._P__m.__code__
    return (P._P__m.__qualname__, code.co_name, code.co_qualname,
            P()._P__m.__code__.co_qualname, P()._P__m.__code__ is code)


def _kinds():
    return tuple(f.__code__.co_qualname for f in
                 (P._P__c, P._P__s, P._P__d, P()._P__d, P._P__t_, P.__u__))


def _defaults_and_arity():
    code = P._P__d.__code__
    return (code.co_argcount, code.co_kwonlyargcount, code.co_varnames[:4])


class __Under:
    def __m(self):
        pass


class Outer:
    class Inner:
        def __m(self):
            pass


def _class_names():
    return (_Under__m_code(), Outer.Inner._Inner__m.__code__.co_qualname)


def _Under__m_code():
    return globals()['__Under']._Under__m.__code__.co_qualname


def _function_local():
    class L:
        def __m(self):
            return 1
    return L._L__m.__code__.co_qualname, L()._L__m()


class Base:
    def __init__(self):
        self.tag = 'base'


class WithSuper(Base):
    def __init__(self):
        self.__setup()

    def __setup(self):
        super().__init__()

    def __plain(self):
        pass


def _class_cell():
    f = WithSuper._WithSuper__setup
    g = WithSuper._WithSuper__plain
    return (f.__code__.co_freevars,
            f.__closure__ is not None and f.__closure__[0].cell_contents is WithSuper,
            g.__code__.co_freevars, g.__closure__, WithSuper().tag)


class Prop:
    @property
    def __p(self):
        return self.__v

    @__p.setter
    def __p(self, v):
        self.__v = v

    @__p.deleter
    def __p(self):
        del self.__v


def _private_property():
    p = Prop._Prop__p
    return (p.fget.__code__.co_qualname, p.fset.__code__.co_qualname,
            p.fdel.__code__.co_qualname, p.fset.__code__.co_argcount)


def _probes():
    f = P._P__m
    return (hasattr(f, '__code__'), inspect.isfunction(f),
            functools.wraps(f)(lambda: None).__qualname__,
            str(inspect.signature(P._P__d)))


rec('plain', _plain)
rec('kinds', _kinds)
rec('defaults_and_arity', _defaults_and_arity)
rec('class_names', _class_names)
rec('function_local', _function_local)
rec('class_cell', _class_cell)
rec('private_property', _private_property)
rec('probes', _probes)


EXPECTED = {
    'plain': ('P.__m', '__m', 'P.__m', 'P.__m', True),
    'kinds': ('P.__c', 'P.__s', 'P.__d', 'P.__d', 'P.__t_', 'P.__u__'),
    'defaults_and_arity': (3, 1, ('self', 'a', 'b', 'c')),
    'class_names': ('__Under.__m', 'Outer.Inner.__m'),
    'function_local': ('_function_local.<locals>.L.__m', 1),
    'class_cell': (('__class__',), True, (), None, 'base'),
    'probes': (True, True, 'P.__m', '(self, a, b=2, *, c=3)'),
}

KNOWN = {'private_property': ('Prop.__p', 'Prop.__p', 'Prop.__p', 2)}
KNOWN_DISAGREEING = sorted(k for k in KNOWN if r.get(k, '<missing>') != KNOWN[k])

KEYS = sorted(EXPECTED)
DISAGREEMENTS = sorted(k for k in KEYS if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS,
    sorted(r) == sorted(list(EXPECTED) + list(KNOWN)))


if __name__ == '__main__':
    for key in KEYS:
        actual = r.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    for key in KNOWN:
        actual = r.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == KNOWN[key] else 'KNOWN', key, actual))
    print(SUMMARY)

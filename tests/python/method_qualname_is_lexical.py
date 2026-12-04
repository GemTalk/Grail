"""Fixture: a method's qualified name is LEXICAL, fixed when its def compiles
(#2329, #2331).

CPython builds a function's ``__qualname__`` from where the def sits in the
source -- ``f.<locals>.C.m``, ``O.I.m`` -- and stores it in the code object
as ``co_qualname``; the function copies it when the def runs.  Neither
changes when the class is renamed afterwards, whether by a
``__qualname__ = ...`` in the class body or by a later
``C.__qualname__ = ...``.

Grail had two defects here:

* #2329 -- a method's ``__code__.co_qualname`` was built from the bare class
  name, so a class nested in a class or defined in a function gave ``I.m``
  and ``C.m``, while the method's own ``__qualname__`` was right;
* #2331 -- a method's ``__qualname__`` was derived at read time from the
  class's CURRENT ``__qualname__``, so renaming the class renamed its
  methods (and which name stuck depended on when it was first read).

Every expectation is CPython 3.14's, verified by running this file directly.

* ``module_class``: the control -- a top-level class, always right.
* ``nested_class``: a class nested in a class (``O.I.m``), and one deeper.
* ``function_local_class``: a class defined in a function, and a class
  nested in that one (``f.<locals>.C.Inner.im``).
* ``class_in_a_method``: a class defined inside a method.
* ``global_class``: a class its function declares ``global`` -- bare.
* ``kinds``: @classmethod, @staticmethod, a @property getter and
  ``__init__`` in a nested class.
* ``body_rename``: ``__qualname__ = ...`` in the class body renames the
  class and not its methods (#2331), at module level, in a function and in a
  nested class.
* ``later_rename``: ``C.__qualname__ = ...`` after the class exists; the
  method is read for the first time only afterwards.
* ``rename_kinds``: the same for @classmethod, @staticmethod and a
  @property getter.
* ``arity_errors``: a missing-argument TypeError names the def lexically,
  for an instance, static and class method of a renamed class.
* ``super_repr``: a method reached through super() is named lexically.
* ``decorator_in_renamed_body``: a method decorator in a renamed class body
  is handed the lexical name.
* ``reprs``: a function's and a bound method's repr name it lexically.
* ``inner_defs``: a def, a lambda and a generator def inside a method of a
  nested class -- a nested def's ``co_qualname`` was its bare name too.
* ``generator``: a generator method's generator and its code agree with the
  method's code (``types.py``'s ``_grail_code_key`` used to have to step
  around the difference).
* ``frame``: the running frame's ``f_code.co_qualname``.
* ``inherited``: a method read through a subclass names its defining class,
  through single and multiple inheritance.
* ``assigned``: assigning a method's ``__qualname__`` still works and leaves
  ``co_qualname`` alone.
* ``wraps``: ``functools.wraps`` copies the lexical name.
* ``pickled``: pickle finds a nested class's method by its qualname, and
  a renamed class's by its lexical one.
* ``builtin_standins``: a class standing in for a CPython built-in type --
  a namedtuple, ``array.array``, ``types.FunctionType`` -- names its methods
  after the type, as CPython's descriptors (and namedtuple's renamed
  functions) are named, while a subclass's own def stays lexical.
* ``dataclass``: a dataclass's generated ``__init__`` in a function-local
  class.
"""

import dataclasses
import functools
import pickle
import sys

r = {}


def q(fn):
    """(__qualname__, __code__.co_qualname) of a function."""
    return fn.__qualname__, fn.__code__.co_qualname


class Top:
    def m(self):
        pass


r['module_class'] = q(Top.m)


class O:
    class I:
        def m(self):
            pass

        class J:
            def m(self):
                pass


r['nested_class'] = (q(O.I.m), q(O.I.J.m))


def make_local():
    class C:
        def m(self):
            pass

        class Inner:
            def im(self):
                pass
    return C


C = make_local()
r['function_local_class'] = (q(C.m), q(C.Inner.im), q(C().m))


class Host:
    def meth(self):
        class K:
            def m(self):
                pass
        return K


r['class_in_a_method'] = q(Host().meth().m)


def make_global():
    global GlobalClass

    class GlobalClass:
        def m(self):
            pass


make_global()
r['global_class'] = q(GlobalClass.m)


def make_kinds():
    class Outer:
        class K:
            def __init__(self):
                self.x = 1

            @classmethod
            def cm(cls):
                pass

            @staticmethod
            def sm():
                pass

            @property
            def p(self):
                return 3
    return Outer.K


K = make_kinds()
r['kinds'] = (q(K.__init__), q(K.cm), q(K.sm), q(K.p.fget),
              K.cm.__func__.__qualname__)


class T:
    __qualname__ = 'TT'

    def m(self):
        pass


def make_renamed():
    class R:
        __qualname__ = 'Z.Q'

        def m(self):
            pass
    return R


R = make_renamed()


class P:
    class N:
        __qualname__ = 'Elsewhere'

        def m(self):
            pass


r['body_rename'] = (T.__qualname__, q(T.m), R.__qualname__, q(R.m),
                    P.N.__qualname__, q(P.N.m))


def make_later():
    class L:
        def m(self):
            pass
    return L


L = make_later()
L.__qualname__ = 'Moved'
r['later_rename'] = (L.__qualname__, q(L.m), L().m.__qualname__)


class RK:
    __qualname__ = 'RenamedKinds'

    @classmethod
    def cm(cls):
        pass

    @staticmethod
    def sm():
        pass

    @property
    def p(self):
        return 1


r['rename_kinds'] = (q(RK.cm), q(RK.sm), q(RK.p.fget), RK.cm.__func__.__qualname__)


def shown(obj):
    text = repr(obj)
    return min(text.split(' at ')[0], text.split(' of ')[0], key=len)


class AE:
    __qualname__ = 'ArityErrors'

    def m(self, a):
        pass

    @staticmethod
    def sm(a):
        pass

    @classmethod
    def cm(cls, a):
        pass


def message(call):
    try:
        call()
    except TypeError as e:
        return str(e)
    return 'no error'


r['arity_errors'] = (message(lambda: AE().m()), message(lambda: AE.sm()),
                     message(lambda: AE.cm()))


class SuperBase:
    __qualname__ = 'RenamedBase'

    def m(self):
        pass


class SuperChild(SuperBase):
    def m(self):
        return super().m


r['super_repr'] = shown(SuperChild().m())


_seen = []


def _record(fn):
    _seen.append(fn.__qualname__)
    return fn


class D:
    __qualname__ = 'DD'

    @_record
    def m(self):
        pass


r['decorator_in_renamed_body'] = (_seen, D.m.__qualname__)


r['reprs'] = (shown(T.m), shown(T().m), shown(C.Inner.im), shown(O.I().m))


def make_inner():
    class W:
        class V:
            def m(self):
                def inner():
                    pass

                def gen():
                    yield 1
                return inner, (lambda: 0), gen
    return W.V


inner, lam, ngen = make_inner()().m()
r['inner_defs'] = (q(inner), q(lam), q(ngen), ngen().gi_code.co_qualname)


def make_gen():
    class G:
        def gen(self):
            yield 1
    return G


G = make_gen()
_g = G().gen()
r['generator'] = (G.gen.__code__.co_qualname, _g.__qualname__, _g.gi_code.co_qualname)


def make_frame():
    class F:
        __qualname__ = 'Renamed'

        def m(self):
            return sys._getframe().f_code.co_qualname
    return F


r['frame'] = make_frame()().m()


class Base:
    def method(self):
        pass


class Derived(Base):
    pass


class Mixin:
    def mixed(self):
        pass


class Multi(Base, Mixin):
    pass


r['inherited'] = (q(Derived.method), q(Multi.mixed), Multi().mixed.__qualname__)


class A:
    def m(self):
        pass


A.m.__qualname__ = 'assigned'
r['assigned'] = q(A.m)


def make_wrapped():
    class Wr:
        __qualname__ = 'WrongName'

        def m(self):
            pass
    return functools.wraps(Wr.m)(lambda *a: None).__qualname__


r['wraps'] = make_wrapped()


def pickled(fn):
    try:
        return pickle.loads(pickle.dumps(fn)).__qualname__
    except Exception as e:
        return type(e).__name__


r['pickled'] = (pickled(O.I.m), pickled(T.m))


def builtin_standins():
    import array
    import collections
    import inspect
    import types
    Pt = collections.namedtuple('Pt', 'a b')

    class Sub(Pt):
        def extra(self):
            pass
    return (Pt._make.__qualname__, Pt.__repr__.__qualname__, Pt.__new__.__qualname__,
            Sub.extra.__qualname__, Sub._make.__qualname__,
            array.array.append.__qualname__, types.FunctionType.__call__.__qualname__,
            types.MethodType.__call__.__qualname__, inspect.FullArgSpec._make.__qualname__)


r['builtin_standins'] = builtin_standins()


def make_dataclass():
    @dataclasses.dataclass
    class DC:
        x: int = 0
    return DC


r['dataclass'] = make_dataclass().__init__.__qualname__


EXPECTED = {
    'module_class': ('Top.m', 'Top.m'),
    'nested_class': (('O.I.m', 'O.I.m'), ('O.I.J.m', 'O.I.J.m')),
    'function_local_class': (('make_local.<locals>.C.m', 'make_local.<locals>.C.m'),
                             ('make_local.<locals>.C.Inner.im',
                              'make_local.<locals>.C.Inner.im'),
                             ('make_local.<locals>.C.m', 'make_local.<locals>.C.m')),
    'class_in_a_method': ('Host.meth.<locals>.K.m', 'Host.meth.<locals>.K.m'),
    'global_class': ('GlobalClass.m', 'GlobalClass.m'),
    'kinds': (('make_kinds.<locals>.Outer.K.__init__', 'make_kinds.<locals>.Outer.K.__init__'),
              ('make_kinds.<locals>.Outer.K.cm', 'make_kinds.<locals>.Outer.K.cm'),
              ('make_kinds.<locals>.Outer.K.sm', 'make_kinds.<locals>.Outer.K.sm'),
              ('make_kinds.<locals>.Outer.K.p', 'make_kinds.<locals>.Outer.K.p'),
              'make_kinds.<locals>.Outer.K.cm'),
    'body_rename': ('TT', ('T.m', 'T.m'),
                    'Z.Q', ('make_renamed.<locals>.R.m', 'make_renamed.<locals>.R.m'),
                    'Elsewhere', ('P.N.m', 'P.N.m')),
    'later_rename': ('Moved', ('make_later.<locals>.L.m', 'make_later.<locals>.L.m'),
                     'make_later.<locals>.L.m'),
    'rename_kinds': (('RK.cm', 'RK.cm'), ('RK.sm', 'RK.sm'), ('RK.p', 'RK.p'), 'RK.cm'),
    'arity_errors': ("AE.m() missing 1 required positional argument: 'a'",
                     "AE.sm() missing 1 required positional argument: 'a'",
                     "AE.cm() missing 1 required positional argument: 'a'"),
    'super_repr': '<bound method SuperBase.m',
    'decorator_in_renamed_body': (['D.m'], 'D.m'),
    'reprs': ('<function T.m', '<bound method T.m',
              '<function make_local.<locals>.C.Inner.im', '<bound method O.I.m'),
    'inner_defs': (('make_inner.<locals>.W.V.m.<locals>.inner',
                    'make_inner.<locals>.W.V.m.<locals>.inner'),
                   ('make_inner.<locals>.W.V.m.<locals>.<lambda>',
                    'make_inner.<locals>.W.V.m.<locals>.<lambda>'),
                   ('make_inner.<locals>.W.V.m.<locals>.gen',
                    'make_inner.<locals>.W.V.m.<locals>.gen'),
                   'make_inner.<locals>.W.V.m.<locals>.gen'),
    'generator': ('make_gen.<locals>.G.gen', 'make_gen.<locals>.G.gen',
                  'make_gen.<locals>.G.gen'),
    'frame': 'make_frame.<locals>.F.m',
    'inherited': (('Base.method', 'Base.method'), ('Mixin.mixed', 'Mixin.mixed'),
                  'Mixin.mixed'),
    'assigned': ('assigned', 'A.m'),
    'wraps': 'make_wrapped.<locals>.Wr.m',
    'pickled': ('O.I.m', 'T.m'),
    'dataclass': 'make_dataclass.<locals>.DC.__init__',
    'builtin_standins': ('Pt._make', 'Pt.__repr__', 'Pt.__new__',
                         'builtin_standins.<locals>.Sub.extra', 'Pt._make',
                         'array.append', 'function.__call__', 'method.__call__',
                         'FullArgSpec._make'),
}


KEYS = sorted(EXPECTED)
DISAGREEMENTS = sorted(k for k in KEYS if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == KEYS)


if __name__ == '__main__':
    for key in KEYS:
        actual = r.get(key, '<missing>')
        print('%-5s %-26s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)

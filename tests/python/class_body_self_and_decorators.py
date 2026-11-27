"""Fixture: class-body names called ``self``, ``self.m()`` through a parameter
that is not the receiver, and bare decorators on class-body value defs
(#2363, #2366, #2350).

Grail compiles a class-body def to a Smalltalk method, so inside one the
Python ``self`` IS the Smalltalk receiver, and three emits took that as true
of every name spelled ``self``:

* #2363: a class-body read of a name ``self`` -- one the body bound, or none at
  all -- answered the receiver of the method the class is built in (the module
  instance for a module-level class), and since #2304 ``self.attr = v`` stored
  on it.  CPython reads the class namespace, then the enclosing scopes.
* #2366: ``self.m()`` through a lambda's or a nested def's own ``self``
  parameter took the class self-send fast path, a Smalltalk send to the
  receiver, and so called ``m`` on the module (``lambda self: self.hi()`` in a
  class body) or on the enclosing method's receiver.  The text arm's
  ``self.x += v`` in a nested def did the same.
* #2350: a bare decorator naming something the class body binds, on a def the
  body builds as a value (a def in a class-body ``if``, loop, ``try`` or
  ``with``), was read in the module scope: NameError, or the module global the
  class-body name shadows.

Every expectation is CPython 3.14's, verified by running this file directly;
the IR arm, the text helper (``GRAIL_IR_CLASS_HELPER=0``) and the text arm
(``GRAIL_IR_CODEGEN=0``) all agree with it.  ``_m`` cases are module-level
classes (built by the text class build on both arms), ``_l`` ones method-local.

* ``self_bound``: ``self = NS(); y = self; self.attr = 1`` in a class body --
  the binding, not the module, and the module gains nothing.
* ``self_blocks``: the same inside a class-body ``if`` and ``for``.
* ``self_global``: a module-level class that binds no ``self`` reads the module
  global ``self``; a class-body lambda does too, the class namespace being
  invisible to it; with none, NameError.
* ``self_param``: an enclosing function's parameter ``self``.
* ``self_receiver``: a class built in a method reads the method's receiver
  ``self``, unless its body binds ``self`` or the method calls its receiver
  something else.
* ``self_aug_nested``: ``self.x += 1`` in a nested def whose own parameter is
  ``self``.
* ``lambda_self``: ``lambda self: self.m()`` in a class body, for a method, a
  staticmethod, a classmethod, an attribute, more than one argument and a
  keyword.
* ``value_def_self``: ``self.m()`` in a def built as a value (in a class-body
  ``if`` and ``for``).
* ``nested_self``: ``self.m()`` in a nested def and a lambda, inside a method,
  whose own first parameter is ``self``.
* ``real_method``: a method's own ``self.m()``, the fast path's case.
* ``deco_blocks``: a bare class-body decorator in a class-body ``if``, ``for``,
  ``try``, ``with``, with and without parameter defaults, keyword-only, and
  beside ``@staticmethod`` and an imported decorator.
* ``deco_shadow``: a class-body name shadowing a module global and an imported
  name; an imported name nothing shadows.
* ``deco_late``: a decorator the same ``if`` or ``for`` binds, ahead of the def.
* ``deco_not_taken``: a decorator bound only in a branch that did not run reads
  the module global, or raises NameError -- never an enclosing function's
  local, which a name the class body binds does not see.
* ``deco_chain``: a chain of two bare decorators, one class-body, one module.
* ``deco_enclosing``: an enclosing function's parameter as the decorator.
"""

import contextlib
import functools
from functools import cache as cached
import sys

r = {}


def record(key, fn):
    try:
        r[key] = fn()
    except Exception as exc:
        r[key] = '%s: %s' % (type(exc).__name__, exc)


class NS:
    pass


def mark(fn):
    fn.tag = 'module'
    return fn


def mark3(fn):
    fn.tag = 'module3'
    return fn


_module = sys.modules[__name__]


# -- self_bound ---------------------------------------------------------------

class SelfBound:
    self = NS()
    y = self
    self.attr = 1
    z = getattr(self, 'attr')

    def __init__(self):
        self.inst = 1

    def get(self):
        return self.inst


r['self_bound_m'] = (type(SelfBound.y).__name__, SelfBound.y is SelfBound.self,
                     vars(SelfBound.self), SelfBound.z, hasattr(_module, 'attr'),
                     SelfBound().get())


def self_bound_l():
    class C:
        self = NS()
        y = self
        self.attr = 1
        z = getattr(self, 'attr')

        def get(self):
            return 2
    return type(C.y).__name__, C.y is C.self, vars(C.self), C.z, C().get()


record('self_bound_l', self_bound_l)


# -- self_blocks --------------------------------------------------------------

class SelfBlocks:
    self = NS()
    if True:
        a = self
        self.in_if = 2
    for _i in range(1):
        b = self
        self.in_for = 3

    def m(self):
        return self


r['self_blocks_m'] = (type(SelfBlocks.a).__name__, type(SelfBlocks.b).__name__,
                      sorted(vars(SelfBlocks.self)))


def self_blocks_l():
    class C:
        self = NS()
        if True:
            a = self
            self.in_if = 2
        for _i in range(1):
            b = self
            self.in_for = 3

        def m(self):
            return self
    return type(C.a).__name__, type(C.b).__name__, sorted(vars(C.self))


record('self_blocks_l', self_blocks_l)


# -- self_global --------------------------------------------------------------

self = 'module-global'


class SelfGlobal:
    y = self
    f = lambda: self

    def m(self):
        return 1


r['self_global_m'] = (SelfGlobal.y, SelfGlobal.f())


class SelfGlobalLambda:
    self = 'class'
    f = lambda: self

    def m(self):
        return 1


r['self_global_lambda_m'] = (SelfGlobalLambda.self, SelfGlobalLambda.f())
del self


def self_unbound():
    class C:
        f = lambda: self

        def m(self):
            return 1
    return C.f()


record('self_unbound_l', self_unbound)


# -- self_param ---------------------------------------------------------------

def self_param(self):
    class C:
        y = self
        self.x = 1

        def m(self):
            return 2
    return C.y is self, getattr(self, 'x', None)


record('self_param_l', lambda: self_param(NS()))


# -- self_receiver ------------------------------------------------------------

class Receiver:
    def same(self):
        class C:
            y = self

            def m(self):
                return 3
        return C.y is self

    def rebound(self):
        class C:
            self = 5
            y = self

            def m(self):
                return 3
        return C.y, isinstance(self, Receiver)

    def other_name(this):
        class C:
            def __init__(self):
                pass
            y = self
        return C.y

    def other_class_name(self):
        class C:
            def __init__(this):
                pass
            y = self
        return C.y is self


record('self_receiver_l', lambda: (Receiver().same(), Receiver().rebound(),
                                   Receiver().other_class_name()))
record('self_receiver_other_l', lambda: Receiver().other_name())


# -- self_aug_nested ----------------------------------------------------------

class AugNested:
    def run(self):
        def inner(self):
            self.x += 1
            return self.x
        other = NS()
        other.x = 5
        return inner(other), getattr(self, 'x', None)


record('self_aug_nested_l', lambda: AugNested().run())


# -- lambda_self --------------------------------------------------------------

class LambdaSelf:
    x = 'cx'

    def hi(self):
        return 'D'

    @staticmethod
    def st():
        return 'st'

    @classmethod
    def cm(cls):
        return 'cm' + cls.__name__

    def add(self, a, b):
        return a + b

    f = lambda self: self.hi()
    g = lambda self: self.st()
    h = lambda self: self.cm()
    a = lambda self: self.x
    k = lambda self, n: self.add(n, 1)
    kw = lambda self: self.add(1, b=2)


record('lambda_self_m', lambda: tuple(getattr(LambdaSelf(), n)(*args)
                                      for n, args in (('f', ()), ('g', ()), ('h', ()),
                                                      ('a', ()), ('k', (5,)), ('kw', ()))))


def lambda_self_l():
    class E:
        def hi(self):
            return 'E'

        def add(self, a, b):
            return a * b

        f = lambda self: self.hi()
        k = lambda self, n: self.add(n, 3)
    return E().f(), E().k(2)


record('lambda_self_l', lambda_self_l)


# -- value_def_self -----------------------------------------------------------

class ValueDefSelf:
    def hi(self):
        return 'V'
    if True:
        def v(self, j=1):
            return self.hi() + '!' * j
    for _i in range(1):
        def w(self):
            return self.hi() + '?'


record('value_def_self_m', lambda: (ValueDefSelf().v(), ValueDefSelf().w()))


def value_def_self_l():
    class C:
        def hi(self):
            return 'L'
        if True:
            def v(self):
                return self.hi() + '!'
    return C().v()


record('value_def_self_l', value_def_self_l)


# -- nested_self / real_method ------------------------------------------------

class Other:
    def hi(self):
        return 'other'


class Nested:
    def hi(self):
        return 'nested'

    def add(self, a, b):
        return a + b

    def by_def(self):
        def inner(self):
            return self.hi()
        return inner(Other())

    def by_lambda(self):
        return (lambda self: self.hi())(Other())

    def closure(self):
        return (lambda: self.hi())()

    def real(self):
        return self.hi() + str(self.add(2, 3))


record('nested_self_m', lambda: (Nested().by_def(), Nested().by_lambda(), Nested().closure()))
record('real_method_m', lambda: Nested().real())


# -- deco_blocks --------------------------------------------------------------

class DecoBlocks:
    def mark(fn):
        fn.tag = 'bare'
        return fn
    if True:
        @mark
        def f(self, j=1):
            return j

        @mark
        def f0(self):
            return 0
    for _i in range(1):
        @mark
        def g(self, j=2):
            return j
    try:
        @mark
        def t(self, *, j=3):
            return j
    except Exception:
        pass
    with contextlib.nullcontext():
        @mark
        def w(self, k=4):
            return k
    if True:
        @staticmethod
        def s(j=5):
            return j

        @functools.cache
        def fc(self, j=6):
            return j


r['deco_blocks_m'] = (DecoBlocks.f.tag, DecoBlocks.f0.tag, DecoBlocks.g.tag, DecoBlocks.t.tag,
                      DecoBlocks.w.tag, DecoBlocks().f(), DecoBlocks().g(), DecoBlocks().t(),
                      DecoBlocks().w(), DecoBlocks.s(), DecoBlocks.fc.__wrapped__.__name__)


def deco_blocks_l():
    class C:
        def mark(fn):
            fn.tag = 'bare'
            return fn
        if True:
            @mark
            def f(self, j=1):
                return j
        for _i in range(1):
            @mark
            def g(self):
                return 2
        try:
            @mark
            def t(self, *, j=3):
                return j
        finally:
            pass
        with contextlib.nullcontext():
            @mark
            def w(self, k=4):
                return k
    return C.f.tag, C.g.tag, C.t.tag, C.w.tag, C().f(), C().t()


record('deco_blocks_l', deco_blocks_l)


# -- deco_shadow --------------------------------------------------------------

class DecoShadowImport:
    def cached(fn):
        fn.tag = 'shadow'
        return fn
    if True:
        @cached
        def f(self, j=1):
            return j


class DecoImport:
    if True:
        @cached
        def f(self, j=1):
            return j


r['deco_shadow_m'] = (DecoShadowImport.f.tag, DecoImport.f.__wrapped__.__name__)


# -- deco_late ----------------------------------------------------------------

class DecoLate:
    if True:
        def mark2(fn):
            fn.tag = 'late'
            return fn

        @mark2
        def f(self, j=1):
            return j
    for _i in range(1):
        def mark4(fn):
            fn.tag = 'late4'
            return fn

        @mark4
        def g(self):
            return 2


r['deco_late_m'] = (DecoLate.f.tag, DecoLate.g.tag)


def deco_late_l():
    class C:
        if True:
            def mark2(fn):
                fn.tag = 'late'
                return fn

            @mark2
            def f(self, j=1):
                return j
        for _i in range(1):
            def mark4(fn):
                fn.tag = 'late4'
                return fn

            @mark4
            def g(self):
                return 2
    return C.f.tag, C.g.tag


record('deco_late_l', deco_late_l)


# -- deco_not_taken / deco_chain / deco_enclosing -----------------------------

class DecoNotTaken:
    if False:
        def mark3(fn):
            fn.tag = 'class3'
            return fn
    if True:
        @mark3
        def f(self):
            return 1


r['deco_not_taken_m'] = DecoNotTaken.f.tag


def deco_not_taken_l(deco, mark3):
    class C:
        if False:
            def deco(fn):
                return fn

            def mark3(fn):
                return fn
        if True:
            try:
                @deco
                def g(self):
                    return 1
            except NameError as exc:
                err = str(exc)

            @mark3
            def h(self):
                return 1
    return C.err, C.h.tag


record('deco_not_taken_l', lambda: deco_not_taken_l(None, None))


class DecoChain:
    def outer(fn):
        fn.order = getattr(fn, 'order', ()) + ('outer',)
        return fn
    if True:
        @outer
        @mark
        def f(self, j=1):
            return j


r['deco_chain_m'] = (DecoChain.f.tag, DecoChain.f.order)


def deco_enclosing(deco):
    class C:
        if True:
            @deco
            def f(self, j=1):
                return j
    return C.f.tag


record('deco_enclosing_l', lambda: deco_enclosing(mark))


EXPECTED = {
    'deco_blocks_l': ('bare', 'bare', 'bare', 'bare', 1, 3),
    'deco_blocks_m': ('bare', 'bare', 'bare', 'bare', 'bare', 1, 2, 3, 4, 5, 'fc'),
    'deco_chain_m': ('module', ('outer',)),
    'deco_enclosing_l': 'module',
    'deco_late_l': ('late', 'late4'),
    'deco_late_m': ('late', 'late4'),
    'deco_not_taken_l': ("name 'deco' is not defined", 'module3'),
    'deco_not_taken_m': 'module3',
    'deco_shadow_m': ('shadow', 'f'),
    'lambda_self_l': ('E', 6),
    'lambda_self_m': ('D', 'st', 'cmLambdaSelf', 'cx', 6, 3),
    'nested_self_m': ('other', 'other', 'nested'),
    'real_method_m': 'nested5',
    'self_aug_nested_l': (6, None),
    'self_blocks_l': ('NS', 'NS', ['in_for', 'in_if']),
    'self_blocks_m': ('NS', 'NS', ['in_for', 'in_if']),
    'self_bound_l': ('NS', True, {'attr': 1}, 1, 2),
    'self_bound_m': ('NS', True, {'attr': 1}, 1, False, 1),
    'self_global_lambda_m': ('class', 'module-global'),
    'self_global_m': ('module-global', 'module-global'),
    'self_param_l': (True, 1),
    'self_receiver_l': (True, (5, True), True),
    'self_receiver_other_l': "NameError: name 'self' is not defined",
    'self_unbound_l': "NameError: name 'self' is not defined",
    'value_def_self_l': 'L!',
    'value_def_self_m': ('V!', 'V?'),
}


KEYS = sorted(EXPECTED)


if __name__ == '__main__':
    for key in KEYS:
        print('%-5s %-24s -> %r' % ('OK' if r[key] == EXPECTED[key] else 'FAIL', key, r[key]))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-5s %-24s is not in EXPECTED' % ('FAIL', extra))

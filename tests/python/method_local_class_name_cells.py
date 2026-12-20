# A METHOD-LOCAL class's methods read the class's NAME as the enclosing
# function's variable, and ``__class__'' / zero-argument super() as the class
# the class statement built -- two different things (#2400, #2426, #2585).
#
# CPython: a method of a class defined in a function reads the class's name
# through a closure cell over the function's local, which the class statement
# assigns once the class is built AND decorated, and which a later statement
# may rebind.  ``__class__'' is a separate cell holding the class type()
# built, whatever the decorators answer.  Grail kept one cell for both, holding
# the class, and stored it again on whatever the decorators answered:
#
#   - a decorator answering a function raised AttributeError at the class
#     statement (#2400);
#   - ``class B(B)'' handed the first B's methods the first B for the name B,
#     and a rebinding of the name after the class statement was not seen
#     (#2426);
#   - a decorator answering another class had this class's cells stored on it.
#
# And a method-local class in a @classmethod could not read the classmethod's
# ``cls'' (nor one in an instance method a receiver not spelled ``self''):
# the method compiled to a codegen-gap stub (#2585).
#
# Self-running: ``python3 method_local_class_name_cells.py'' prints one OK /
# FAIL line per check; ``--emit'' regenerates EXPECTED under CPython.
# MethodLocalClassNameCellsTestCase runs it on the session's codegen arm.

import sys


def _try(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__


def _name(v):
    return getattr(v, '__name__', type(v).__name__)


# ---------------------------------------------------------------- decorators

def deco_identity():
    def same(c):
        return c

    @same
    class C:
        def me(self): return C
        def cl(self): return __class__
        def sup(self): return super().__repr__ is not None
    i = C()
    return (i.me() is C, i.cl() is C, i.sup())


def deco_function():
    # #2400's program.
    def factory(cls):
        def make(*a):
            return cls(*a)
        make.cls = cls
        return make

    @factory
    class C:
        def me(self): return C
        def cl(self): return __class__
        def sup(self): return super().__init__ is not None
    i = C()
    return (i.me() is C, C.cls is type(i), i.cl() is type(i), i.sup())


def deco_no_dict():
    # The decorator answers an object that cannot take attributes at all.
    class Box:
        __slots__ = ('cls',)

    def boxed(cls):
        b = Box()
        b.cls = cls
        return b

    @boxed
    class C:
        def me(self): return C
        def cl(self): return __class__
    i = C.cls()
    return (type(i.me()).__name__, i.cl() is type(i))


def deco_subclass():
    def sub(cls):
        class W(cls):
            pass
        return W

    @sub
    class C:
        def me(self): return C
        def cl(self): return __class__
        def f(self): return 'C' + super().__class__.__name__
    i = C()
    return (i.me().__name__, i.cl().__name__, type(i).__name__, i.f())


def deco_other_class():
    # The decorator answers an unrelated class with a closure cell of the same
    # name: that class's methods must still read their own variable.
    def make_other():
        x = 'other'

        class Other:
            def x(self): return x
        return Other
    Other = make_other()
    x = 'c'

    @(lambda c: Other)
    class C:
        def x(self): return x
        def me(self): return C
    return (C.__name__, C().x(), hasattr(C, 'me'))


def deco_stacked():
    log = []

    def d1(c):
        log.append('d1')
        return c

    def d2(c):
        log.append('d2')
        return lambda: c()

    @d1
    @d2
    class C:
        def me(self): return C
    i = C()
    return (log, callable(i.me()), _name(i.me()))


def deco_raises():
    # A decorator that raises leaves the name unbound; a method of the
    # undecorated class then finds no binding.
    C = 'prev'

    def bad(c):
        bad.cls = c
        raise ValueError('no')
    try:
        @bad
        class C:
            def me(self): return C
    except ValueError:
        pass
    return (C, bad.cls().me())


def deco_from_beyond_class():
    # The decorator is a variable of the function beyond the enclosing method's
    # class: the method reads it through that class's cell.
    def deco(c):
        c.tag = 'd'
        return c

    class C:
        def m(self):
            @deco
            class K:
                def who(self): return K
            return (K.tag, K().who() is K)
    return C().m()


# ---------------------------------------------------------- class B(B), super

def shadow_one_level():
    # #2426's program, plus the name and __class__ reads.
    class A:
        def f(self): return 'A'

    class B(A):
        def f(self): return 'B' + super().f()
        def name(self): return B.__name__ + str(B is first)
        def cl(self): return __class__ is first
    first = B

    class B(B):
        def f(self): return 'B2' + super().f()
    i = B()
    return (i.f(), i.name(), i.cl(), first().f())


def shadow_two_levels():
    class A:
        def f(self): return 'A'

    class B(A):
        def f(self): return 'B' + super().f()
        def cl1(self): return __class__
    b1 = B

    class B(B):
        def f(self): return 'B2' + super().f()
        def cl2(self): return __class__
    b2 = B

    class B(B):
        def f(self): return 'B3' + super().f()
        def who(self): return B
    i = B()
    return (i.f(), i.cl1() is b1, i.cl2() is b2, i.who() is B, b1().f())


def shadow_explicit_super():
    class A:
        def f(self): return 'A'

    class B(A):
        def f(self): return 'B' + super(B, self).f()
    first = B
    r1 = first().f()

    class B(B):
        def f(self): return 'B2' + super(first, self).f()
    return (r1, B().f())


def construction_reads():
    # A method that runs while the class is being built: __class__ is the
    # class under construction, the NAME is still the enclosing binding.
    seen = []

    class Base:
        def __init_subclass__(cls, **kw):
            super().__init_subclass__(**kw)
            seen.append(cls.probe())
    C = 'prev'

    class C(Base):
        @classmethod
        def probe(cls): return (C, __class__.__name__)
    return (seen, C.probe()[0] is C)


# ------------------------------------------------------- nested, PEP 695

def nested_in_class_body():
    class Outer:
        class Inner:
            def cl(self): return __class__
            def sup(self): return super().__repr__ is not None
            def name(self): return Inner
    i = Outer.Inner()
    return (i.cl() is Outer.Inner, i.sup(), _try(i.name))


def nested_class_in_method():
    class Outer:
        def make(self):
            class L:
                def me(self): return L
                def cl(self): return __class__
            return L
    L = Outer().make()
    return (L().me() is L, L().cl() is L)


def pep695():
    class C[T]:
        def me(self): return C
        def cl(self): return __class__
        def sup(self): return super().__repr__ is not None
        def t(self): return T.__name__
    i = C()
    return (i.me() is C, i.cl() is C, i.sup(), i.t())


def pep695_rebound():
    class C[T]:
        def me(self): return C
    i = C()
    C = 'rebound'
    return i.me()


# -------------------------------------------------- the name follows the local

def rebind_method():
    class C:
        def me(self): return C
        def cl(self): return __class__.__name__
    i = C()
    C = 5
    return (i.me(), i.cl())


def rebind_lambda_in_method():
    class C:
        def me(self): return (lambda: C)()
    i = C()
    C = 'x'
    return i.me()


def rebind_comprehension_in_method():
    class C:
        def me(self): return [C for _ in range(2)]
    i = C()
    C = 7
    return i.me()


def rebind_lambda_in_body():
    class C:
        f = lambda self: C
        g = staticmethod(lambda: [C for _ in range(1)][0])
    i = C()
    C = 'y'
    return (i.f(), i.g())


def body_reads_previous_binding():
    C = 'prev'

    class C:
        x = C
        y = [C for _ in range(1)][0]
    return (C.x, C.y)


def deleted_after():
    class C:
        def me(self): return C
    i = C()
    del C
    return _try(i.me)


def global_name():
    global _GlobalLocal

    class _GlobalLocal:
        def me(self): return _GlobalLocal
    return _GlobalLocal().me() is _GlobalLocal


def nonlocal_name():
    C = None

    def inner():
        nonlocal C

        class C:
            def me(self): return C
    inner()
    return C().me() is C


def exec_class():
    g = {}
    exec('class C:\n    def me(self): return C\nr = C().me() is C\n', g)
    return g['r']


def local_enum():
    from enum import Enum

    class Color(Enum):
        RED = 1

        def __new__(cls, v):
            obj = object.__new__(cls)
            obj._value_ = v
            return obj

        def me(self): return Color

        def sup(self): return super().__repr__ is not None
    r = (Color.RED.me() is Color, Color(1) is Color.RED, Color.RED.sup())
    red = Color.RED
    Color = 'rebound'
    return r + (red.me(),)


# ------------------------------------------- the enclosing method's receiver

class _Host:
    @classmethod
    def method_read(cls):
        class Local:
            def owner(self): return cls.__name__
        return Local().owner()

    @classmethod
    def body_read(cls):
        class Inner:
            owner = cls
            lam = staticmethod(lambda: cls)
            comp = [cls for _ in range(1)]
        return (Inner.owner is cls, Inner.lam() is cls, Inner.comp[0] is cls)

    @classmethod
    def nested_function(cls):
        def g():
            class Local:
                def owner(self): return cls
                here = cls
            return Local
        L = g()
        return (L().owner() is cls, L.here is cls)

    def this_receiver(this):
        class Local:
            def owner(self): return this
            here = this
        return (Local().owner() is this, Local.here is this)

    @staticmethod
    def static_param(cls):
        class Local:
            def owner(self): return cls
            here = cls
        return (Local().owner(), Local.here)

    @classmethod
    def shadowed_in_body(cls):
        class Local:
            cls = 'shadow'
            seen = cls
            def owner(self): return cls
        return (Local.seen, Local().owner() is _Host)


class _SubHost(_Host):
    pass


def receiver_classmethod():
    return (_Host.method_read(), _SubHost.method_read())


def receiver_class_body():
    return _Host.body_read()


def receiver_nested_function():
    return _SubHost.nested_function()


def receiver_this():
    return _Host().this_receiver()


def receiver_static():
    return _Host.static_param(42)


def receiver_shadowed():
    return _Host.shadowed_in_body()


CHECKS = [
    deco_identity, deco_function, deco_no_dict, deco_subclass,
    deco_other_class, deco_stacked, deco_raises, deco_from_beyond_class,
    shadow_one_level, shadow_two_levels, shadow_explicit_super,
    construction_reads,
    nested_in_class_body, nested_class_in_method, pep695, pep695_rebound,
    rebind_method, rebind_lambda_in_method, rebind_comprehension_in_method,
    rebind_lambda_in_body, body_reads_previous_binding, deleted_after,
    global_name, nonlocal_name, exec_class, local_enum,
    receiver_classmethod, receiver_class_body, receiver_nested_function,
    receiver_this, receiver_static, receiver_shadowed,
]


def _results():
    return {fn.__name__: _try(fn) for fn in CHECKS}


# Measured with CPython 3.14 (``--emit'').
EXPECTED = {
    'deco_identity': (True, True, True),
    'deco_function': (True, True, True, True),
    'deco_no_dict': ('Box', True),
    'deco_subclass': ('W', 'C', 'W', 'Csuper'),
    'deco_other_class': ('Other', 'other', False),
    'deco_stacked': (['d2', 'd1'], True, '<lambda>'),
    'deco_raises': ('prev', 'prev'),
    'deco_from_beyond_class': ('d', True),
    'shadow_one_level': ('B2BA', 'BFalse', True, 'BA'),
    'shadow_two_levels': ('B3B2BA', True, True, True, 'BA'),
    'shadow_explicit_super': ('BA', 'B2A'),
    'construction_reads': ([('prev', 'C')], True),
    'nested_in_class_body': (True, True, 'NameError'),
    'nested_class_in_method': (True, True),
    'pep695': (True, True, True, 'T'),
    'pep695_rebound': 'rebound',
    'rebind_method': (5, 'C'),
    'rebind_lambda_in_method': 'x',
    'rebind_comprehension_in_method': [7, 7],
    'rebind_lambda_in_body': ('y', 'y'),
    'body_reads_previous_binding': ('prev', 'prev'),
    'deleted_after': 'NameError',
    'global_name': True,
    'nonlocal_name': True,
    'exec_class': True,
    'local_enum': (True, True, True, 'rebound'),
    'receiver_classmethod': ('_Host', '_SubHost'),
    'receiver_class_body': (True, True, True),
    'receiver_nested_function': (True, True),
    'receiver_this': (True, True),
    'receiver_static': (42, 42),
    'receiver_shadowed': ('shadow', True),
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

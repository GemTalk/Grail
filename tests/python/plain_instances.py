"""Making an instance asks the class what it is now, also after many were made the
same way (#4069).

Grail remembers how the last instance of a class was made.  Each check makes some
first, changes something, and makes more.
"""

import gc

RESULTS = {}


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = type(e).__name__, str(e)
    RESULTS[name] = True if got == expected else got


def make(K, *a, **k):
    try:
        o = K(*a, **k)
    except TypeError as e:
        return str(e)
    return type(o).__name__, sorted(vars(o).items()) if hasattr(o, '__dict__') else o


def fresh():
    class A:
        pass

    class B(A):
        def __init__(self, x=0): self.x = x

    class C(B):
        pass
    return A, B, C


def warm(*classes):
    for _ in range(3):
        for K in classes:
            K()


def after(change, *args):
    A, B, C = fresh()
    warm(A, B, C)
    change(A, B, C)
    return [make(K, *args) for K in (A, B, C, A, B, C)]


NO_ARGS = 'A() takes no arguments'
check('plain', lambda: after(lambda A, B, C: None),
      [('A', []), ('B', [('x', 0)]), ('C', [('x', 0)])] * 2)
check('argument', lambda: after(lambda A, B, C: None, 7),
      [NO_ARGS, ('B', [('x', 7)]), ('C', [('x', 7)])] * 2)


def init(self, *a): self.new = a


check('store_init_on_the_base', lambda: after(lambda A, B, C: setattr(A, '__init__', init), 7),
      [('A', [('new', (7,))]), ('B', [('x', 7)]), ('C', [('x', 7)])] * 2)
check('store_init_on_the_middle', lambda: after(lambda A, B, C: setattr(B, '__init__', init), 7),
      [NO_ARGS, ('B', [('new', (7,))]), ('C', [('new', (7,))])] * 2)
check('store_init_on_the_last', lambda: after(lambda A, B, C: setattr(C, '__init__', init), 7),
      [NO_ARGS, ('B', [('x', 7)]), ('C', [('new', (7,))])] * 2)


def delete_init(A, B, C): del B.__init__


check('delete_init', lambda: after(delete_init), [('A', []), ('B', []), ('C', [])] * 2)
check('delete_init_argument', lambda: after(delete_init, 7),
      [NO_ARGS, 'B() takes no arguments', 'C() takes no arguments'] * 2)


def store_then_delete(A, B, C):
    C.__init__ = init
    C()
    del C.__init__


check('store_then_delete_init', lambda: after(store_then_delete, 7),
      [NO_ARGS, ('B', [('x', 7)]), ('C', [('x', 7)])] * 2)


def store_new(K, **more):
    def __new__(cls, *a):
        o = object.__new__(cls)
        o.made = len(a)
        return o
    K.__new__ = __new__


check('store_new_on_the_base', lambda: after(lambda A, B, C: store_new(A), 7),
      [('A', [('made', 1)]), ('B', [('made', 1), ('x', 7)]), ('C', [('made', 1), ('x', 7)])] * 2)
check('store_new_on_the_last', lambda: after(lambda A, B, C: store_new(C)),
      [('A', []), ('B', [('x', 0)]), ('C', [('made', 0), ('x', 0)])] * 2)


def new_answers_another(A, B, C): B.__new__ = lambda cls, *a: 'other'


check('new_answers_another', lambda: after(new_answers_another),
      [('A', []), ('str', 'other'), ('str', 'other')] * 2)


class Other:
    def __init__(self, *a): self.other = a


class WithNew:
    def __new__(cls, *a):
        o = super().__new__(cls)
        o.with_new = a
        return o


def bases(*new):
    def change(A, B, C): C.__bases__ = new
    return change


check('new_bases_with_init', lambda: after(bases(Other), 7),
      [NO_ARGS, ('B', [('x', 7)]), ('C', [('other', (7,))])] * 2)
check('new_bases_with_new', lambda: after(bases(WithNew), 7),
      [NO_ARGS, ('B', [('x', 7)]), ('C', [('with_new', (7,))])] * 2)


def metaclass_call():
    class M(type):
        pass

    class K(metaclass=M):
        pass
    warm(K)
    r = [make(K)]
    M.__call__ = lambda cls, *a: ('called', cls.__name__, a)
    r.append(make(K, 1))
    del M.__call__
    return r + [make(K)]


check('metaclass_call', metaclass_call,
      [('K', []), ('tuple', ('called', 'K', (1,))), ('K', [])])


def deleted_objects():
    """A __del__ that comes later is run for the instances made after it."""
    A, B, C = fresh()
    warm(A, B, C)
    gone = []
    A.__del__ = lambda self: gone.append(type(self).__name__)

    def use():
        for K in (A, B, C):
            K()
    use()
    for _ in range(3):
        gc.collect()
    return sorted(gone)


check('del_comes_later', deleted_objects, ['A', 'B', 'C'])


def abstract():
    import abc

    class A(abc.ABC):
        def f(self): pass

    class B(A):
        pass
    warm(A, B)
    r = [make(A), make(B)]

    class D(A):
        @abc.abstractmethod
        def f(self): pass
    r.append(make(D))
    D.f = lambda self: 0
    abc.update_abstractmethods(D)
    return r + [make(D), make(D)]


check('abstract', abstract, [
    ('A', []), ('B', []), "Can't instantiate abstract class D without an implementation for abstract method 'f'",
    ('D', []), ('D', [])])


def built_in_bases():
    class L(list): pass
    class D(dict): pass
    class T(tuple): pass
    class S(str): pass
    class I(int): pass
    class E(Exception): pass
    class Z(set): pass
    r = []
    for _ in range(3):
        r.append((L('ab'), D(a=1), T('ab'), S('ab'), I(5), E('e').args, Z('a'), L(), D(), T(), S(), I()))
    return r


check('built_in_bases', built_in_bases, [
    (['a', 'b'], {'a': 1}, ('a', 'b'), 'ab', 5, ('e',), {'a'}, [], {}, (), '', 0)] * 3)


def slots():
    class P:
        __slots__ = 'x', 'y'
        def __init__(self, x, y=2): self.x, self.y = x, y

    class Q:
        __slots__ = ()
    return [((p := P(n)).x, p.y, P(n, y=3).y, type(Q()).__name__, make(Q, 1)) for n in range(3)]


check('slots', slots, [(n, 2, 3, 'Q', 'Q() takes no arguments') for n in range(3)])


def while_defining():
    """Instances made in the class statement's own hooks come before the rest."""
    seen = []

    class Base:
        def __init_subclass__(cls): seen.append(make(cls))

    class K(Base):
        def __init__(self): self.k = 1

    def deco(cls):
        seen.append(make(cls))
        cls.__init__ = lambda self: setattr(self, 'deco', 1)
        return cls

    @deco
    class N(Base):
        pass
    return seen, [make(K), make(N), make(K), make(N)]


check('while_defining', while_defining, (
    [('K', [('k', 1)]), ('N', []), ('N', [])],
    [('K', [('k', 1)]), ('N', [('deco', 1)])] * 2))


def init_result():
    class R:
        def __init__(self): return self.r
        r = None
    warm(R)
    r = [make(R)]
    R.r = 5
    return r + [make(R), make(R)]


check('init_result', init_result,
      [('R', [])] + ["__init__() should return None, not 'int'"] * 2)


def init_raises():
    class R:
        def __init__(self, n): self.a = [1][n]
    r = []
    for n in (0, 1, 0, 1):
        try:
            r.append(R(n).a)
        except IndexError:
            r.append('IndexError')
    return r + [make(R), make(R, 0, z=1)]


check('init_raises', init_raises, [
    1, 'IndexError', 1, 'IndexError',
    "init_raises.<locals>.R.__init__() missing 1 required positional argument: 'n'",
    "init_raises.<locals>.R.__init__() got an unexpected keyword argument 'z'"])


def type_built():
    K = type('K', (), {'__init__': init})
    N = type('N', (), {})
    return [make(K, 1), make(N), make(N, 1)] * 2


check('type_built', type_built,
      [('K', [('new', (1,))]), ('N', []), 'N() takes no arguments'] * 2)


def dataclasses_():
    from dataclasses import dataclass

    class Plain:
        x: int = 0
    warm(Plain)
    D = dataclass(Plain)
    return [make(D, 1), make(D), make(D, 1)]


check('dataclass_made_later', dataclasses_,
      [('Plain', [('x', 1)]), ('Plain', [('x', 0)]), ('Plain', [('x', 1)])])


def freed():
    import weakref
    A, B, C = fresh()
    warm(A, B, C)
    refs = [weakref.ref(K) for K in (A, B, C)]
    del A, B, C
    for _ in range(3):
        gc.collect()
    return [r() is None for r in refs]


check('freed', freed, [True] * 3)


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK ' + name if got is True else 'FAIL %s %s' % (name, got))

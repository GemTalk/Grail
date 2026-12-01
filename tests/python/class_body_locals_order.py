"""Fixture: what a class body's ``locals()`` lists, and a decorator bound
through it (#2323, #2324, #2352).

CPython runs a class body into a dict, so ``locals()`` (and zero-argument
``vars()``) there is that namespace: every name the body has bound so far, in
the order it first bound it, a deleted name gone and a name bound again after
its delete at the end.  Grail's class body is not a dict, so it keeps a record
of that order as the body runs (``object >> ___classBodyBindingOrder___``):

* #2324: a name bound by an earlier write through ``locals()`` was left out;
* #2352: a name bound inside a ``try``, ``for`` or ``except`` was left out;
* the names were listed in a hash order, not the body's, and a ``del`` of an
  attribute before a ``locals()`` call stopped the class build;
* #2323: a bare-name method decorator bound only through ``locals()`` raised
  NameError.

Every expectation is CPython 3.14's, checked by running this file directly.
Grail does not seed a class namespace with CPython's implicit ``__module__`` /
``__qualname__`` / ``__firstlineno__`` (#2346), so the checks leave those out
(``own``).  Each check is a module-level class or a class in a function, which
on the IR arm is built by an IR helper of its own.

* ``issue_2324`` / ``issue_2324_local``: the issue's repro, at module level
  and in a function, through ``locals()`` and ``vars()``.
* ``issue_2352`` / ``issue_2352_local``: the issue's repro.
* ``issue_2323`` / ``issue_2323_vars`` / ``issue_2323_local``: the issue's
  repro.  ``deco_chain``: two such decorators on one def.
  ``deco_class_first``: the class's binding outranks the enclosing function's
  of the same name.  ``deco_enclosing``: with no class binding, the enclosing
  function's.  ``deco_function_scope``: a def nested in a method, or in a def
  the body builds in an ``if``, decorates from its own scope, not the
  class's.  ``deco_in_if``: a def in a class-body ``if``.
  ``deco_sibling``: a sibling def bound again through ``locals()``.
* ``order_forms``: every binding form, in a function's class.
* ``order_module``: the same order at module level, with a delete and a
  rebinding that moves the name to the end.
* ``deletes``: ``del`` by statement and through the mapping, ``pop``, a
  ``locals()`` write after a delete, and an ``except ... as`` name, which is
  listed in its handler and gone after it.
* ``inner_calls``: ``locals()`` called inside a ``for`` and a ``try``.
* ``values``: what the names are bound to.
* ``metaclass``: a ``__prepare__`` namespace, whose seeded key is listed.
* ``dataclass``, ``enum_names``, ``enum_ignore``: those class bodies.
* ``docstring``: ``__doc__`` is a binding only when there is a docstring.
* ``nested``: a class in such a body, each body with its own names.
* ``repeat``: the same class statement run twice.
"""

import contextlib
import dataclasses
import enum

HIDE = {'__module__', '__qualname__', '__firstlineno__'}


def own(ns):
    return [k for k in ns if k not in HIDE]


r = {}


def record(key, fn):
    try:
        r[key] = fn()
    except Exception as exc:
        r[key] = '%s: %s' % (type(exc).__name__, exc)


g_mod = 'module'


# #2324
class R:
    locals()['w'] = 1
    seen = own(locals())
    seen_v = own(vars())


record('issue_2324', lambda: (R.seen, R.seen_v, R.w))


def issue_2324_local():
    class R:
        locals()['w'] = 1
        seen = own(locals())
    return R.seen, R.w


record('issue_2324_local', issue_2324_local)


# #2352
class A:
    try:
        x = 1
        in_try = 'x' in locals()
    finally:
        pass
    for i in range(1):
        y = 2
        in_loop = 'y' in locals()
    try:
        1 / 0
    except ZeroDivisionError as e:
        in_handler = 'e' in locals()
    after = ('x' in locals(), 'y' in locals(), 'i' in locals())


record('issue_2352', lambda: (A.in_try, A.in_loop, A.in_handler, A.after))


def issue_2352_local():
    class A:
        try:
            x = 1
            in_try = 'x' in locals()
        finally:
            pass
        for i in range(1):
            y = 2
            in_loop = 'y' in locals()
        try:
            1 / 0
        except ZeroDivisionError as e:
            in_handler = 'e' in locals()
        after = ('x' in locals(), 'y' in locals(), 'i' in locals())
    return A.in_try, A.in_loop, A.in_handler, A.after


record('issue_2352_local', issue_2352_local)


# #2323
class S:
    locals()['deco'] = staticmethod

    @deco
    def s():
        return 's'


record('issue_2323', lambda: S.s())


class V:
    vars()['deco'] = staticmethod

    @deco
    def s():
        return 'v'


record('issue_2323_vars', lambda: V.s())


def issue_2323_local():
    class S:
        locals()['deco'] = staticmethod

        @deco
        def s():
            return 'local'
    return S.s()


record('issue_2323_local', issue_2323_local)


def deco_chain():
    class D:
        vars()['d1'] = staticmethod
        locals()['d2'] = lambda f: f

        @d1
        @d2
        def s():
            return 'chain'
        locals()['cm'] = classmethod

        @cm
        def c(cls):
            return cls.__name__
        names = own(locals())
    return D.s(), D.c(), D.names


record('deco_chain', deco_chain)


def deco_class_first():
    def deco(f):
        return 'enclosing'

    class D:
        locals()['deco'] = staticmethod

        @deco
        def s():
            return 'class'
    return D.s()


record('deco_class_first', deco_class_first)


def deco_enclosing():
    def deco(f):
        return 'enclosing'

    class D:
        x = locals()

        @deco
        def s():
            return 'class'
    return D.s


record('deco_enclosing', deco_enclosing)


def deco_function_scope():
    class D:
        locals()['deco'] = 1
        if True:
            def outer(self):
                def deco(f):
                    return 'outer'

                @deco
                def g():
                    pass
                return g

        def meth(self):
            def deco(f):
                return 'meth'

            @deco
            def g():
                pass
            return g
    return D().outer(), D().meth()


record('deco_function_scope', deco_function_scope)


def deco_in_if():
    class D:
        locals()['deco'] = staticmethod
        if True:
            @deco
            def s():
                return 'if'
    return D.s()


record('deco_in_if', deco_in_if)


def deco_sibling():
    class D:
        def mk(f):
            return staticmethod(f)
        locals()['alias'] = mk

        @alias
        def s():
            return 'sibling'
        names = own(locals())
    return D.s(), D.names


record('deco_sibling', deco_sibling)


def order_forms():
    class A:
        a = 1

        def m(self):
            pass

        class N:
            pass

        @staticmethod
        def s():
            pass
        import os as osx
        for i in range(2):
            j = i
        with contextlib.nullcontext(5) as w:
            k = w
        try:
            t1 = 1
            raise KeyError
        except KeyError as ex:
            t2 = 2
        else:
            t3 = 3
        finally:
            t4 = 4
        n = 0
        while n < 1:
            n += 1
            wl = n
        if True:
            yes = 1
        else:
            no = 1
        (wal := 7)
        ann: int = 8
        ann2: str
        aug = 1
        aug += 1
        u1, (u2, *u3) = 1, (2, 3, 4)
        c1 = c2 = 9
        match (1, 2):
            case (mx, my):
                pass
        locals()['dyn'] = 10
        vars().update(upd=11)
        vars().setdefault('sd', 12)
        __priv = 13
        last = own(locals())
    return A.last


record('order_forms', order_forms)


class M:
    x = 1
    try:
        y = 2
    finally:
        pass
    locals()['z'] = 3
    q = 4
    del x
    seen = own(locals())
    x = 5
    seen2 = own(locals())


record('order_module', lambda: (M.seen, M.seen2))


def deletes():
    class B:
        a = 1
        b = 2
        del a
        s1 = own(locals())
        a = 3
        s2 = own(locals())
        locals()['c'] = 4
        del locals()['b']
        s3 = own(locals())
        locals()['b'] = 5
        try:
            1 / 0
        except ZeroDivisionError as e:
            s4 = own(locals())
        s5 = own(locals())
        vars().pop('c')
        s6 = own(locals())
    return B.s1, B.s2, B.s3, B.s4, B.s5, B.s6


record('deletes', deletes)


def inner_calls():
    class C:
        x = 1
        for i in range(2):
            snap = own(locals())
        try:
            y = 1
            in_try = own(locals())
        finally:
            in_fin = own(locals())
    return C.snap, C.in_try, C.in_fin


record('inner_calls', inner_calls)


def values():
    class V:
        a = 1
        try:
            b = 'bee'
        finally:
            pass
        locals()['c'] = [3]

        def f(self):
            return 'f'
        lv = dict(locals())
    lv = V.lv
    return lv['a'], lv['b'], lv['c'], lv['f'](None), own(lv)


record('values', values)


def metaclass():
    class Meta(type):
        @classmethod
        def __prepare__(mcls, name, bases):
            return {'pre': 0}

        def __new__(mcls, name, bases, ns):
            mcls.ns_keys = [k for k in own(ns) if k != '__static_attributes__']
            return super().__new__(mcls, name, bases, ns)

    class K(metaclass=Meta):
        a = 1
        try:
            b = 2
        finally:
            pass
        locals()['c'] = 3
        seen = own(locals())
    return K.seen, Meta.ns_keys


record('metaclass', metaclass)


def dataclass():
    @dataclasses.dataclass
    class P:
        x: int = 1
        try:
            y: int = 2
        finally:
            pass
        seen = own(locals())
    p = P()
    return P.seen, [f.name for f in dataclasses.fields(P)], (p.x, p.y)


record('dataclass', dataclass)


def enum_names():
    seen = []

    class F(enum.Enum):
        A = 1
        try:
            C = 3
        finally:
            pass
        vars()['D'] = 4
        seen.extend(k for k in locals() if not k.startswith('_'))
    return seen, [m.name for m in F]


record('enum_names', enum_names)


def enum_ignore():
    seen = []

    class G(enum.Enum):
        _ignore_ = 'i'
        X = 1
        for i in range(2):
            vars()['Y%d' % i] = 10 + i
        seen.extend(k for k in locals() if not k.startswith('_'))
    return seen, sorted(m.name for m in G), hasattr(G, 'i')


record('enum_ignore', enum_ignore)


def docstring():
    class Ds:
        """doc"""
        a = 1
        seen = own(locals())

    class Nd:
        a = 1
        seen = own(locals())
    return Ds.seen, Nd.seen


record('docstring', docstring)


def nested():
    class O:
        a = 1

        class I:
            locals()['b'] = 2
            try:
                c = 3
            finally:
                pass
            seen = own(locals())
        try:
            d = 4
        finally:
            pass
        seen = own(locals())
    return O.I.seen, O.seen


record('nested', nested)


def repeat():
    res = []
    for k in range(2):
        class Rp:
            try:
                x = k
            finally:
                pass
            seen = own(locals())
        res.append((Rp.seen, Rp.x))
    return res


record('repeat', repeat)


EXPECTED = {
    'issue_2324': (['w'], ['w', 'seen'], 1),
    'issue_2324_local': (['w'], 1),
    'issue_2352': (True, True, True, (True, True, True)),
    'issue_2352_local': (True, True, True, (True, True, True)),
    'issue_2323': 's',
    'issue_2323_vars': 'v',
    'issue_2323_local': 'local',
    'deco_chain': ('chain', 'D', ['d1', 'd2', 's', 'cm', 'c']),
    'deco_class_first': 'class',
    'deco_enclosing': 'enclosing',
    'deco_function_scope': ('outer', 'meth'),
    'deco_in_if': 'if',
    'deco_sibling': ('sibling', ['mk', 'alias', 's']),
    'order_forms': ['a', 'm', 'N', 's', 'osx', 'i', 'j', 'w', 'k', 't1', 't2',
                    't4', 'n', 'wl', 'yes', 'wal', 'ann', 'aug', 'u1', 'u2', 'u3',
                    'c1', 'c2', 'mx', 'my', 'dyn', 'upd', 'sd', '_A__priv'],
    'order_module': (['y', 'z', 'q'], ['y', 'z', 'q', 'seen', 'x']),
    'deletes': (['b'], ['b', 's1', 'a'], ['s1', 'a', 's2', 'c'],
                ['s1', 'a', 's2', 'c', 's3', 'b', 'e'],
                ['s1', 'a', 's2', 'c', 's3', 'b', 's4'],
                ['s1', 'a', 's2', 's3', 'b', 's4', 's5']),
    'inner_calls': (['x', 'i', 'snap'], ['x', 'i', 'snap', 'y'],
                    ['x', 'i', 'snap', 'y', 'in_try']),
    'values': (1, 'bee', [3], 'f', ['a', 'b', 'c', 'f']),
    'metaclass': (['pre', 'a', 'b', 'c'], ['pre', 'a', 'b', 'c', 'seen']),
    'dataclass': (['x', 'y'], ['x', 'y'], (1, 2)),
    'enum_names': (['A', 'C', 'D'], ['A', 'C', 'D']),
    'enum_ignore': (['X', 'i', 'Y0', 'Y1'], ['X', 'Y0', 'Y1'], False),
    'docstring': (['__doc__', 'a'], ['a']),
    'nested': (['b', 'c'], ['a', 'I', 'd']),
    'repeat': [(['x'], 0), (['x'], 1)],
}


KEYS = sorted(EXPECTED)


if __name__ == '__main__':
    for key in KEYS:
        print('%-5s %-22s -> %r' % ('OK' if r[key] == EXPECTED[key] else 'FAIL', key, r[key]))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-5s %-22s is not in EXPECTED' % ('FAIL', extra))

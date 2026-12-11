"""Fixture: a walrus in a class body, built through the IR class helper (plan
P4.4f).

PEP 572 binds a walrus target in the scope that contains the walrus, and in a
class body that scope is the CLASS namespace: ``x = (y := 5) + 1`` leaves both
``x`` and ``y`` in ``C.__dict__``, and binds nothing in the enclosing function
or module.  The exceptions are the declarations (``global y`` / ``nonlocal y``
in the class body send the store there) and the scopes of their own inside the
body (a lambda's or def's BODY, a nested class's body).  A walrus inside a
comprehension in a class body, or in a comprehension's iterable, is a
SyntaxError at compile time.

The class body reads a name it binds anywhere with LOAD_NAME: the class
namespace, then the GLOBALS -- never an enclosing function's local.  So once a
walrus in the body binds ``u``, a read of ``u`` that runs before (or instead
of) it is a NameError even when the enclosing function has a ``u``.

Until P4.4f the IR class helper refused every such class: a method-local one
made its enclosing def compile from text (``classDef:walrus``), and a
module-level one stayed a text statement (``msr:class:walrus``).  Every
expectation is CPython 3.14's, verified by running this file directly; the
IR arm, IR strict (``GRAIL_IR_STRICT=1``) and the text arm
(``GRAIL_IR_CODEGEN=0``) all agree with it.

Keys starting ``m_`` are module-level classes, ``f_`` method-local ones,
``syn_`` the compile-time SyntaxErrors.
"""

import contextlib

r = {}


def record(key, fn):
    try:
        r[key] = fn()
    except Exception as exc:
        r[key] = '%s: %s' % (type(exc).__name__, exc)


g_mod = 'module-g'
y = 'module-y'
mr = 'module-mr'


def deco_cls(c):
    c.decorated = True
    return c


# ---------------------------------------------------------------- module level

class Top:
    x = (y := 5) + 1
    after = y


record('m_top', lambda: (Top.x, Top.y, Top.after, 'y' in Top.__dict__, y))


class TopExprStmt:
    (e := 5)


record('m_expr_stmt', lambda: TopExprStmt.e)


class TopIf:
    if (n := 3) > 2:
        a = n
    elif (m := 9):
        b = 1


record('m_if', lambda: (TopIf.n, TopIf.a, 'm' in TopIf.__dict__))


class TopFor:
    for i in (s := [1, 2]):
        last = (li := i)


record('m_for', lambda: (TopFor.s, TopFor.i, TopFor.last, TopFor.li))


class TopWhile:
    k = 3
    c = 0
    while (k := k - 1) > 0:
        c = c + 1


record('m_while', lambda: (TopWhile.k, TopWhile.c))


class TopWith:
    with contextlib.nullcontext(wv := 'WV') as got:
        inner = (wi := got + '!')


record('m_with', lambda: (TopWith.wv, TopWith.got, TopWith.wi))


class TopTry:
    try:
        t1 = (tw := 'T')
        1 / 0
    except ZeroDivisionError:
        t2 = (te := 'E')
    finally:
        t3 = (tf := 'F')


record('m_try', lambda: (TopTry.tw, TopTry.te, TopTry.tf))


class TopMatch:
    match (ms := 3):
        case 3:
            hit = (mh := ms + 1)


record('m_match', lambda: (TopMatch.ms, TopMatch.hit, TopMatch.mh))


class TopAssert:
    assert (av := 'A')


record('m_assert', lambda: TopAssert.av)


class TopDefaults:
    g = staticmethod(lambda v=(w := 'W'): v)
    h = staticmethod(lambda: (lw := 'LW') + 'x')

    def m(self, v=(dw := 'DW')):
        return v

    @(deco := staticmethod)
    def s():
        return 'S'


record('m_defaults', lambda: (TopDefaults.w, TopDefaults.g(), TopDefaults.h(),
                              'lw' in TopDefaults.__dict__, TopDefaults.dw,
                              TopDefaults().m(), TopDefaults.deco is staticmethod,
                              TopDefaults.s()))


class TopDead:
    z = False and (u := 1)
    try:
        r_ = u
    except NameError:
        r_ = 'NameError'


record('m_dead', lambda: (TopDead.z, TopDead.r_, 'u' in TopDead.__dict__))


class TopShadow:
    before = g_mod
    w2 = (g_mod := 'class-g')
    after = g_mod


record('m_shadow', lambda: (TopShadow.before, TopShadow.after, g_mod))


gw = 'old'


class TopGlobal:
    global gw
    v = (gw := 'new')
    for _ in (gw := 'loop',):
        pass


record('m_global', lambda: (gw, 'gw' in TopGlobal.__dict__, TopGlobal.v))


class TopNested:
    p = (op := 1)

    class Inner((ib := object)):
        q = (iq := 7)
    outer_sees = 'iq' in dir()


record('m_nested', lambda: (TopNested.op, TopNested.ib is object, TopNested.Inner.iq,
                            hasattr(TopNested.Inner, 'op'), TopNested.outer_sees,
                            hasattr(TopNested, 'iq')))


class TopLocals:
    v = (lv := 1)
    names = sorted(k for k in locals() if not k.startswith('__'))


record('m_locals', lambda: TopLocals.names)


class TopCell:
    v = (sv := 1)

    def m(self):
        return __class__


record('m_cell', lambda: (TopCell().m() is TopCell, TopCell.sv))


class TopMethodReads:
    v = (mr := 'class-mr')

    def m(self):
        return mr


record('m_method_reads', lambda: (TopMethodReads().m(), TopMethodReads.mr))


class TopRebind:
    v = (rb := 1)
    v2 = (rb := rb + 1)
    rb = rb + 10


record('m_rebind', lambda: TopRebind.rb)


class TopDel:
    v = (dl := 1)
    del dl


record('m_del', lambda: hasattr(TopDel, 'dl'))


class TopSlots:
    __slots__ = (sl := ('a',))


record('m_slots', lambda: (TopSlots.sl, TopSlots.__slots__))


class TopOwnName:
    x = (TopOwnName := 'inner')


record('m_own_name', lambda: (TopOwnName.TopOwnName, TopOwnName.__name__))


class TopPrivate:
    v = (__p := 1)
    w = __p + 1


record('m_private', lambda: (sorted(k for k in TopPrivate.__dict__ if 'p' in k.lower()),
                             TopPrivate.w))


class TopIfDef:
    if True:
        def m(self, v=(idw := 'IDW')):
            return v

        class Kid:
            k = (kw := 'KW')


record('m_if_def', lambda: (TopIfDef.idw, TopIfDef().m(), TopIfDef.Kid.kw,
                            hasattr(TopIfDef, 'kw')))


@(cd := deco_cls)
class TopHeader((hb := object), metaclass=(hm := type)):
    v = (hw := 1)


record('m_header', lambda: (cd is deco_cls, hb is object, hm is type,
                            TopHeader.decorated, TopHeader.hw))


if True:
    class InModuleIf:
        v = (mi := 'MI')


record('m_in_module_if', lambda: InModuleIf.mi)


# ---------------------------------------------------------------- method-local

def f_top():
    y = 'fn-y'

    class C:
        x = (y := 5) + 1
        after = y
    return (C.x, C.y, C.after, y)


record('f_top', f_top)


def f_statements():
    class C:
        if (n := 3) > 2:
            a = n
        for i in (s := [1, 2]):
            pass
        k = 3
        while (k := k - 1) > 0:
            pass
        try:
            1 / 0
        except ZeroDivisionError:
            te = (tx := 'E')
        with contextlib.nullcontext(wv := 'WV'):
            pass
    return (C.n, C.a, C.s, C.i, C.k, C.tx, C.wv)


record('f_statements', f_statements)


def f_defaults():
    class C:
        g = staticmethod(lambda v=(w := 'W'): v)

        def m(self, v=(dw := 'DW')):
            return v

        @(deco := staticmethod)
        def s():
            return 'S'
    return (C.w, C.g(), C.dw, C().m(), C.deco is staticmethod, C.s())


record('f_defaults', f_defaults)


def f_captures(p):
    class C:
        v = (cw := p + 1)
        later = cw * 10
    return (C.cw, C.v, C.later)


record('f_captures', lambda: f_captures(1))


def f_nonlocal():
    n = 'old'
    seen = []

    class C:
        nonlocal n
        v = (n := 'new')
        seen.append(n)
        if (n := 'if'):
            seen.append(n)
        for _ in (n := ('loop',)):
            seen.append(n)
    return (n, 'n' in C.__dict__, C.v, seen)


record('f_nonlocal', f_nonlocal)


def f_global():
    class C:
        global gw2
        v = (gw2 := 'G2')
        if (gw2 := 'G2-if'):
            pass
    return (gw2, 'gw2' in C.__dict__, C.v)


record('f_global', f_global)


def f_nested():
    class C:
        class Inner((ib := object)):
            q = (iq := 7)
        p = (op := 8)
    return (C.Inner.iq, C.op, C.ib is object, hasattr(C, 'iq'))


record('f_nested', f_nested)


def f_dead():
    u = 'fn-u'

    class C:
        z = False and (u := 1)
        try:
            r_ = u
        except NameError:
            r_ = 'NameError'
    return (C.z, C.r_, 'u' in C.__dict__, u)


record('f_dead', f_dead)


def f_shadow():
    z = 'fn-z'

    class C:
        try:
            before = z
        except NameError:
            before = 'NameError'
        v = (z := 'class-z')
        after = z
    return (C.before, C.after, z)


record('f_shadow', f_shadow)


def f_super():
    class B:
        def hi(self):
            return 'B'

    class C(B):
        v = (sw := 1)

        def hi(self):
            return super().hi() + 'C' + str(__class__.sw)
    return C().hi()


record('f_super', f_super)


def f_method_reads():
    mr = 'fn-mr'

    class C:
        v = (mr := 'class-mr')

        def m(self):
            return mr
    return (C().m(), C.mr)


record('f_method_reads', f_method_reads)


def f_locals():
    class C:
        v = (lv := 1)
        names = sorted(k for k in locals() if not k.startswith('__'))
    return C.names


record('f_locals', f_locals)


def f_loop():
    out = []
    for i in range(3):
        class C:
            v = (tw := i * 2)
        out.append(C.tw)
    return out


record('f_loop', f_loop)


def f_generator():
    class C:
        v = (gw := 'GEN')
    yield C.gw


record('f_generator', lambda: list(f_generator()))


def f_header():
    @(cd := deco_cls)
    class C((hb := object), metaclass=(hm := type)):
        v = (hw := 1)
    return (cd is deco_cls, hb is object, hm is type, C.decorated, C.hw)


record('f_header', f_header)


def f_if_def():
    class C:
        if True:
            def m(self, v=(idw := 'IDW')):
                return v
    return (C.idw, C().m())


record('f_if_def', f_if_def)


def f_raises():
    class C:
        v = (rw := 'before')
        boom = (bw := 1 // 0)
    return C


def f_raises_caught():
    try:
        f_raises()
    except ZeroDivisionError as exc:
        return 'ZeroDivisionError'


record('f_raises', f_raises_caught)


# ---------------------------------------------------------------- SyntaxErrors

def syn(src):
    try:
        compile(src, '<s>', 'exec')
        return 'compiled'
    except SyntaxError as exc:
        return 'SyntaxError: %s' % exc.msg


record('syn_comp', lambda: syn('class C:\n    xs = [(j := i) for i in range(3)]\n'))
record('syn_comp_iter', lambda: syn('class C:\n    xs = [i for i in (q := [1])]\n'))
record('syn_genexp', lambda: syn('class C:\n    xs = list((j := i) for i in range(3))\n'))
record('syn_annotation', lambda: syn('class C:\n    x: (y := int) = 1\n'))
record('syn_unparenthesised', lambda: syn('class C:\n    y := 1\n'))
record('syn_method_local_comp',
       lambda: syn('def f():\n    class C:\n        xs = [(j := i) for i in range(3)]\n'))
record('syn_method_comp_ok',
       lambda: syn('class C:\n    def m(self):\n        return [(j := i) for i in range(3)]\n'))


COMP = 'SyntaxError: assignment expression within a comprehension cannot be used in a class body'

EXPECTED = {
    'f_captures': (2, 2, 20),
    'f_dead': (False, 'NameError', False, 'fn-u'),
    'f_defaults': ('W', 'W', 'DW', 'DW', True, 'S'),
    'f_generator': ['GEN'],
    'f_global': ('G2-if', False, 'G2'),
    'f_header': (True, True, True, True, 1),
    'f_if_def': ('IDW', 'IDW'),
    'f_locals': ['lv', 'v'],
    'f_loop': [0, 2, 4],
    'f_method_reads': ('fn-mr', 'class-mr'),
    'f_nested': (7, 8, True, False),
    'f_nonlocal': (('loop',), False, 'new', ['new', 'if', ('loop',)]),
    'f_raises': 'ZeroDivisionError',
    'f_shadow': ('NameError', 'class-z', 'fn-z'),
    'f_statements': (3, 3, [1, 2], 2, 0, 'E', 'WV'),
    'f_super': 'BC1',
    'f_top': (6, 5, 5, 'fn-y'),
    'm_assert': 'A',
    'm_cell': (True, 1),
    'm_dead': (False, 'NameError', False),
    'm_defaults': ('W', 'W', 'LWx', False, 'DW', 'DW', True, 'S'),
    'm_del': False,
    'm_expr_stmt': 5,
    'm_for': ([1, 2], 2, 2, 2),
    'm_global': ('loop', False, 'new'),
    'm_header': (True, True, True, True, 1),
    'm_if': (3, 3, False),
    'm_if_def': ('IDW', 'IDW', 'KW', False),
    'm_in_module_if': 'MI',
    'm_locals': ['lv', 'v'],
    'm_match': (3, 4, 4),
    'm_method_reads': ('module-mr', 'class-mr'),
    'm_nested': (1, True, 7, False, False, False),
    'm_own_name': ('inner', 'TopOwnName'),
    'm_private': (['_TopPrivate__p'], 2),
    'm_rebind': 12,
    'm_shadow': ('module-g', 'class-g', 'module-g'),
    'm_slots': (('a',), ('a',)),
    'm_top': (6, 5, 5, True, 'module-y'),
    'm_try': ('T', 'E', 'F'),
    'm_while': (0, 2),
    'm_with': ('WV', 'WV', 'WV!'),
    'syn_annotation': 'SyntaxError: named expression cannot be used within an annotation',
    'syn_comp': COMP,
    'syn_comp_iter': 'SyntaxError: assignment expression cannot be used in a comprehension iterable expression',
    'syn_genexp': COMP,
    'syn_method_comp_ok': 'compiled',
    'syn_method_local_comp': COMP,
    'syn_unparenthesised': 'SyntaxError: invalid syntax',
}


KEYS = sorted(EXPECTED)


if __name__ == '__main__':
    for key in KEYS:
        print('%-5s %-22s -> %r' % ('OK' if r[key] == EXPECTED[key] else 'FAIL', key, r[key]))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-5s %-22s is not in EXPECTED' % ('FAIL', extra))

"""Fixture: three things a class body does in CPython's order (#2364, #2365, #2330).

#2364.  A class-body read of a ``@staticmethod`` / ``@classmethod`` def's name
answers the staticmethod / classmethod OBJECT the decorator made, and the class
holds that same object: ``y = sm; sm.mark = 1'' leaves ``C.__dict__['y'] is
C.__dict__['sm']'' and the mark on it.  Grail answered the bare function (or a
bound method), so the mark went nowhere.  And ``f.mark = v'' after the body
REBOUND ``f'' (``f = staticmethod(f)'') marks what ``f'' is then, not the def.

#2365.  ``a, b = value'' in a class body evaluates ``value'' once and unpacks
it as an ITERABLE, checking the length.  Grail evaluated ``value[i]'' once per
name: twice the side effects, no iterator or generator, no ValueError.

#2330.  The decorators of a ``@property'' def run AT THE DEF, in source order
with every other decorator of the body.  Grail ran them after the body.

Each shape runs in a module-level class (``mod_'') and, where it matters, in a
class defined inside a function (``local_''), inside a class-body ``if'' /
``for``, under a private (mangled) name, and in a nested class.

ClassBodyDefReadsUnpacksAndPropertyOrderTestCase loads this file under each
codegen path and asserts every recorded value is EXPECTED, which is CPython
3.14's answer (run this file directly).
"""
import enum

r = {}


def record(key, fn):
    try:
        got = fn()
    except Exception as exc:
        got = '%s: %s' % (type(exc).__name__, exc)
    r[key] = repr(got)


def kind(v):
    return type(v).__name__


# --------------------------------------------------------------------------
# #2364: a class-body read of a @staticmethod / @classmethod def
# --------------------------------------------------------------------------

def static_and_class_reads():
    class M:
        @staticmethod
        def sm():
            return 'smv'
        y = sm
        sm.mark = 'sm'

        @classmethod
        def cm(cls):
            return cls.__name__
        z = cm
        cm.mark = 'cm'
        called = sm()
        func = sm.__func__
    d = M.__dict__
    return (kind(d['y']), kind(d['z']), d['y'] is d['sm'], d['z'] is d['cm'],
            getattr(d['sm'], 'mark', None), getattr(d['cm'], 'mark', None),
            M.sm(), M().sm(), M.cm(), M().cm(), M.called, M.func is M.sm,
            d['sm'].__func__ is M.sm)


record('mod_static_and_class_reads', static_and_class_reads)


def local_static_and_class_reads():
    tag = 'local'

    class L:
        @staticmethod
        def sm():
            return tag
        y = sm
        sm.mark = 'sm'

        @classmethod
        def cm(cls):
            return cls.__name__ + tag
        z = cm
    d = L.__dict__
    return (kind(d['y']), kind(d['z']), d['y'] is d['sm'], d['z'] is d['cm'],
            getattr(d['sm'], 'mark', None), L.sm(), L().sm(), L.cm(), L().cm())


record('local_static_and_class_reads', local_static_and_class_reads)


def classmethod_called_in_body():
    class M:
        @classmethod
        def cm(cls):
            return 1
        try:
            v = cm()
        except TypeError:
            v = 'not callable'
        w = kind(cm)
    return M.v, M.w


record('mod_classmethod_called_in_body', classmethod_called_in_body)


def static_read_in_if_and_for():
    class M:
        @staticmethod
        def sm():
            return 'smv'
        if True:
            y = sm
        for _ in (0,):
            sm.mark = 'loop'
    d = M.__dict__
    return kind(d['y']), d['y'] is d['sm'], getattr(d['sm'], 'mark', None), M.sm()


record('mod_static_read_in_if_and_for', static_read_in_if_and_for)


def private_static_read():
    class M:
        @staticmethod
        def __sm():
            return 'p'
        y = __sm
        __sm.mark = 'private'

        def get(self):
            return self.__sm()
    d = M.__dict__
    return kind(d['y']), d['y'] is d['_M__sm'], getattr(d['_M__sm'], 'mark', None), M().get()


record('mod_private_static_read', private_static_read)


def nested_class_static_read():
    class Outer:
        class Inner:
            @staticmethod
            def sm():
                return 'inner'
            y = sm
            sm.mark = 'nested'
    d = Outer.Inner.__dict__
    return kind(d['y']), getattr(d['sm'], 'mark', None), Outer.Inner.sm()


record('mod_nested_class_static_read', nested_class_static_read)


def decorated_static_read():
    def deco(f):
        f.deco = True
        return f

    class M:
        @deco
        @staticmethod
        def sm():
            return 'd'
        y = sm
    d = M.__dict__
    return kind(d['y']), d['y'] is d['sm'], getattr(d['sm'], 'deco', None), M.sm()


record('mod_decorated_static_read', decorated_static_read)


def unread_static_is_untouched():
    class M:
        @staticmethod
        def sm():
            return 's'

        @classmethod
        def cm(cls):
            return cls.__name__
    class N(M):
        pass
    return (kind(M.__dict__['sm']), kind(M.__dict__['cm']), M.sm(), N.cm(),
            N().cm(), 'sm' in N.__dict__)


record('mod_unread_static_is_untouched', unread_static_is_untouched)


def subclass_of_read_static():
    class M:
        @staticmethod
        def sm():
            return 's'
        y = sm

        @classmethod
        def cm(cls):
            return cls.__name__
        z = cm
    class N(M):
        pass
    return N.sm(), N().sm(), N.cm(), N().cm(), N.y(), N.z()


record('mod_subclass_of_read_static', subclass_of_read_static)


def enum_static_gnv():
    class E(enum.Enum):
        @staticmethod
        def _generate_next_value_(name, start, count, last_values):
            return name.lower()
        A = enum.auto()
        B = enum.auto()
    return [m.value for m in E]


record('mod_enum_static_gnv', enum_static_gnv)


# A def the body REBINDS: a later ``f.attr = v'' marks what f is THEN.

def rebound_then_marked():
    class M:
        def g(self):
            return 'g'
        g = staticmethod(g)
        g.mark = 'rebound'
    d = M.__dict__
    return kind(d['g']), getattr(d['g'], 'mark', None), getattr(d['g'].__func__, 'mark', None)


record('mod_rebound_then_marked', rebound_then_marked)


def local_rebound_then_marked():
    class L:
        def g(self):
            return 'g'
        g = staticmethod(g)
        g.mark = 'rebound'
    return kind(L.__dict__['g']), getattr(L.__dict__['g'], 'mark', None)


record('local_rebound_then_marked', local_rebound_then_marked)


def rebound_by_wrapper():
    def wrap(f):
        def w(self):
            return 'w' + f(self)
        return w

    class M:
        def q(self):
            return 'q'
        q.before = 1
        q = wrap(q)
        q.after = 2
    return getattr(M.q, 'before', None), getattr(M.q, 'after', None), M().q()


record('mod_rebound_by_wrapper', rebound_by_wrapper)


def private_rebound_then_marked():
    class M:
        def __g(self):
            return 'g'
        __g = staticmethod(__g)
        __g.mark = 'private'
    return kind(M.__dict__['_M__g']), getattr(M.__dict__['_M__g'], 'mark', None)


record('mod_private_rebound_then_marked', private_rebound_then_marked)


def private_def_marked():
    class M:
        def __f(self):
            return 'f'
        __f.mark = 1
        seen = __f.mark

        def __g(self):
            return 'g'
        __g.mark = 1
        __g = staticmethod(__g)
        __g.mark2 = 2
    d = M.__dict__
    return (M._M__f.mark, M.seen, kind(d['_M__g']), getattr(d['_M__g'], 'mark', None),
            getattr(d['_M__g'], 'mark2', None))


record('mod_private_def_marked', private_def_marked)


def plain_def_marked():
    class M:
        def f(self):
            return 'f'
        f.mark = 1
        seen = f.mark
        h = f
        h.alias = 2
    return M.f.mark, M.seen, M.f.alias, M.__dict__['h'] is M.__dict__['f']


record('mod_plain_def_marked', plain_def_marked)


# --------------------------------------------------------------------------
# #2365: a class-body unpack
# --------------------------------------------------------------------------

CALLS = []


def val(x):
    CALLS.append(x)
    return x


def gen(*xs):
    CALLS.append('gen')
    yield from xs


def unpack_once():
    del CALLS[:]

    class C:
        a, b = val((1, 2))
    return C.a, C.b, list(CALLS)


record('mod_unpack_once', unpack_once)


def unpack_iterators():
    del CALLS[:]

    class C:
        p, q = gen(1, 2)
        s, t = iter([3, 4])
        u, = {5}
        k1, k2 = {'x': 1, 'y': 2}
        m, n = map(str, (6, 7))
    return C.p, C.q, C.s, C.t, C.u, C.k1, C.k2, C.m, C.n, list(CALLS)


record('mod_unpack_iterators', unpack_iterators)


def unpack_too_many():
    class C:
        a, b = (1, 2, 3)
    return C.a


record('mod_unpack_too_many', unpack_too_many)


def unpack_too_few():
    class C:
        a, b = (1,)
    return C.a


record('mod_unpack_too_few', unpack_too_few)


def unpack_not_iterable():
    class C:
        a, b = 5
    return C.a


record('mod_unpack_not_iterable', unpack_not_iterable)


def unpack_nested_and_list():
    del CALLS[:]

    class C:
        (a, b), c = val(((1, 2), 3))
        [d, e] = val([4, 5])
        (func, f), = [(len, 'abc')]
        n = func(f)
    return C.a, C.b, C.c, C.d, C.e, C.n, list(CALLS)


record('mod_unpack_nested_and_list', unpack_nested_and_list)


def unpack_then_read():
    class C:
        a, b = 1, 2
        c = a + b

        def m(self, d=a):
            return d + self.b
    return C.c, C().m(), C().a, hasattr(C, 'b'), 'a' in C.__dict__


record('mod_unpack_then_read', unpack_then_read)


def unpack_private_names():
    class C:
        __a, b = 1, 2

        def get(self):
            return self.__a
    return C().get(), C._C__a, C.b


record('mod_unpack_private_names', unpack_private_names)


def unpack_rebinds_earlier():
    class C:
        a = 0
        a, b = a + 1, a + 2
    return C.a, C.b


record('mod_unpack_rebinds_earlier', unpack_rebinds_earlier)


def make_ops(name):
    def fwd(a, b):
        return '%s(%s,%s)' % (name, a.v if isinstance(a, Num) else a,
                              b.v if isinstance(b, Num) else b)

    def rev(b, a):
        return 'r' + fwd(a, b)
    return fwd, rev


class Num:
    def __init__(self, v):
        self.v = v
    __add__, __radd__ = make_ops('add')
    __mul__, __rmul__ = make_ops('mul')
    __eq__, __ne__ = (lambda s, o: 'eq', lambda s, o: 'ne')


def unpack_protocol_dunders():
    a, b = Num(1), Num(2)
    return a + b, 1 + b, a * b, 3 * a, a == b, a != b, Num.__add__.__name__


record('mod_unpack_protocol_dunders', unpack_protocol_dunders)


def unpack_subclass_and_store():
    class C:
        a, b = 1, 2
    class D(C):
        a, b = 3, 4
    C.a = 9
    x = C()
    x.b = 7
    return C.a, C.b, D.a, D.b, x.a, x.b, C().b


record('mod_unpack_subclass_and_store', unpack_subclass_and_store)


def unpack_in_enum():
    class E(enum.Enum):
        RED, GREEN = 1, 2
    return [m.name for m in E], E.GREEN.value


record('mod_unpack_in_enum', unpack_in_enum)


def local_unpack():
    del CALLS[:]
    base = 10

    class L:
        a, b = val((base, base + 1))
        p, q = gen(base, 2)
        c = a + p
    try:
        class T:
            a, b = (1, 2, 3)
    except ValueError as e:
        err = str(e)
    return L.a, L.b, L.p, L.q, L.c, list(CALLS), err


record('local_unpack', local_unpack)


def unpack_in_if_and_for():
    del CALLS[:]

    class C:
        if True:
            a, b = val((1, 2))
        for i in (0,):
            c, d = gen(3, 4)
    return C.a, C.b, C.c, C.d, list(CALLS)


record('mod_unpack_in_if_and_for', unpack_in_if_and_for)


def unpack_in_nested_class():
    del CALLS[:]

    class Outer:
        class Inner:
            a, b = val((1, 2))
        x, y = gen(5, 6)
    return Outer.Inner.a, Outer.Inner.b, Outer.x, Outer.y, list(CALLS)


record('mod_unpack_in_nested_class', unpack_in_nested_class)


# --------------------------------------------------------------------------
# #2330: a decorator under @property runs at its def
# --------------------------------------------------------------------------

LOG = []


def d(tag):
    def deco(fn):
        LOG.append(tag)
        return fn
    return deco


def property_decorator_order():
    del LOG[:]

    class C:
        @d('a')
        def a(self):
            pass

        @property
        @d('p')
        def p(self):
            return 1

        @d('b')
        def b(self):
            pass
    return list(LOG), C().p


record('mod_property_decorator_order', property_decorator_order)


def property_setter_deleter_order():
    del LOG[:]

    class C:
        @property
        @d('get')
        def p(self):
            return self._p

        @d('mid')
        def mid(self):
            pass

        @p.setter
        @d('set')
        def p(self, v):
            self._p = v * 2

        @p.deleter
        @d('del')
        def p(self):
            self._p = 'gone'

        @d('end')
        def end(self):
            pass
    c = C()
    c.p = 5
    got = c.p
    del c.p
    return list(LOG), got, c._p, type(C.__dict__['p']).__name__


record('mod_property_setter_deleter_order', property_setter_deleter_order)


def property_before_nested_class():
    del LOG[:]

    class C:
        @property
        @d('p')
        def p(self):
            return 1

        class Inner:
            @d('inner')
            def m(self):
                pass
        LOG.append('body')
    return list(LOG)


record('mod_property_before_nested_class', property_before_nested_class)


def property_read_in_body():
    del LOG[:]

    class C:
        @property
        @d('p')
        def p(self):
            return 'pv'
        mid = p
        LOG.append(type(p).__name__)

        @p.setter
        @d('s')
        def p(self, v):
            self._v = v
        after = p
    c = C()
    c.p = 1
    return (list(LOG), type(C.mid).__name__, C.mid.fset is None, C.after.fset is not None,
            c._v, c.p)


record('mod_property_read_in_body', property_read_in_body)


def private_property_order():
    del LOG[:]

    class C:
        @property
        @d('pp')
        def __p(self):
            return 'private'

        @d('after')
        def after(self):
            pass
    # Only the order: reading a private property back is #2449.
    return list(LOG)


record('mod_private_property_order', private_property_order)


def local_property_decorator_order():
    del LOG[:]
    tag = 'L'

    class L:
        @d('a')
        def a(self):
            pass

        @property
        @d('p' + tag)
        def p(self):
            return tag

        @p.setter
        @d('s' + tag)
        def p(self, v):
            self._v = v

        @d('b')
        def b(self):
            pass
    x = L()
    x.p = 3
    return list(LOG), x.p, x._v


record('local_property_decorator_order', local_property_decorator_order)


def raising_property_decorator():
    del LOG[:]

    def boom(fn):
        raise KeyError('boom')
    try:
        class C:
            @d('before')
            def a(self):
                pass

            @property
            @boom
            def p(self):
                return 1

            @d('after')
            def b(self):
                pass
    except KeyError as e:
        return list(LOG), repr(e)
    return list(LOG), 'no error'


record('mod_raising_property_decorator', raising_property_decorator)


EXPECTED = {
    'mod_static_and_class_reads': "('staticmethod', 'classmethod', True, True, 'sm', 'cm', 'smv', 'smv', 'M', 'M', 'smv', True, True)",
    'local_static_and_class_reads': "('staticmethod', 'classmethod', True, True, 'sm', 'local', 'local', 'Llocal', 'Llocal')",
    'mod_classmethod_called_in_body': "('not callable', 'classmethod')",
    'mod_static_read_in_if_and_for': "('staticmethod', True, 'loop', 'smv')",
    'mod_private_static_read': "('staticmethod', True, 'private', 'p')",
    'mod_nested_class_static_read': "('staticmethod', 'nested', 'inner')",
    'mod_decorated_static_read': "('staticmethod', True, True, 'd')",
    'mod_unread_static_is_untouched': "('staticmethod', 'classmethod', 's', 'N', 'N', False)",
    'mod_subclass_of_read_static': "('s', 's', 'N', 'N', 's', 'N')",
    'mod_enum_static_gnv': "['a', 'b']",
    'mod_rebound_then_marked': "('staticmethod', 'rebound', None)",
    'local_rebound_then_marked': "('staticmethod', 'rebound')",
    'mod_rebound_by_wrapper': "(None, 2, 'wq')",
    'mod_private_rebound_then_marked': "('staticmethod', 'private')",
    'mod_private_def_marked': "(1, 1, 'staticmethod', None, 2)",
    'mod_plain_def_marked': '(1, 1, 2, True)',
    'mod_unpack_once': '(1, 2, [(1, 2)])',
    'mod_unpack_iterators': "(1, 2, 3, 4, 5, 'x', 'y', '6', '7', ['gen'])",
    'mod_unpack_too_many': "'ValueError: too many values to unpack (expected 2, got 3)'",
    'mod_unpack_too_few': "'ValueError: not enough values to unpack (expected 2, got 1)'",
    'mod_unpack_not_iterable': "'TypeError: cannot unpack non-iterable int object'",
    'mod_unpack_nested_and_list': '(1, 2, 3, 4, 5, 3, [((1, 2), 3), [4, 5]])',
    'mod_unpack_then_read': '(3, 3, 1, True, True)',
    'mod_unpack_private_names': '(1, 1, 2)',
    'mod_unpack_rebinds_earlier': '(1, 2)',
    'mod_unpack_protocol_dunders': "('add(1,2)', 'radd(1,2)', 'mul(1,2)', 'rmul(3,1)', 'eq', 'ne', 'fwd')",
    'mod_unpack_subclass_and_store': '(9, 2, 3, 4, 9, 7, 2)',
    'mod_unpack_in_enum': "(['RED', 'GREEN'], 2)",
    'local_unpack': "(10, 11, 10, 2, 20, [(10, 11), 'gen'], 'too many values to unpack (expected 2, got 3)')",
    'mod_unpack_in_if_and_for': "(1, 2, 3, 4, [(1, 2), 'gen'])",
    'mod_unpack_in_nested_class': "(1, 2, 5, 6, [(1, 2), 'gen'])",
    'mod_property_decorator_order': "(['a', 'p', 'b'], 1)",
    'mod_property_setter_deleter_order': "(['get', 'mid', 'set', 'del', 'end'], 10, 'gone', 'property')",
    'mod_property_before_nested_class': "['p', 'inner', 'body']",
    'mod_property_read_in_body': "(['p', 'property', 's'], 'property', True, True, 1, 'pv')",
    'mod_private_property_order': "['pp', 'after']",
    'local_property_decorator_order': "(['a', 'pL', 'sL', 'b'], 'L', 3)",
    'mod_raising_property_decorator': '([\'before\'], "KeyError(\'boom\')")',
}


def mismatches():
    """The rows that differ from CPython's, as 'key: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        print('%-4s %-40s %s' % ('OK' if r[k] == EXPECTED[k] else 'DIFF', k, r[k]))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('DIFF %s is not in EXPECTED' % extra)

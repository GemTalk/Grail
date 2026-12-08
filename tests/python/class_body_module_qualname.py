"""Fixture: a class body's implicit ``__module__`` and ``__qualname__``
bindings (#2346, #2354).

CPython's class body opens with ``__module__ = __name__`` and
``__qualname__ = '<qualname>'`` stored into the class namespace, so both are
ordinary class-body names: a read in the body finds them, a rebinding or a
``del`` acts on them, and ``type.__new__`` takes ``__qualname__`` out of the
namespace and fills a missing ``__module__`` in from the globals'
``__name__`` (``type_new_set_module``).  Grail stored both from outside the
body, so a read raised NameError, and a ``del __module__`` left the class with
no ``__module__`` at all.

Every expectation is CPython 3.14's, verified by running this file directly;
the IR arm and the text arm (``GRAIL_IR_CODEGEN=0``) agree with it.  Each case
is checked for a module-level class (``_m``) and a method-local one (``_l``)
where both apply.

* ``read``: both names read in the body; the class's attributes after.
* ``nested`` / ``in_if`` / ``in_try`` / ``in_for``: a class in a class, and
  classes defined under an ``if``, a ``try`` and a ``for`` at the same level
  (at module level, built through IR's module-class helper since P4.4c);
  ``del_for_m`` and ``del_if_m`` unbind ``__module__`` in such a class, and
  every iteration of the loop gets it back.
* ``rebind``: the body rebinds each name, reads it back, and the class keeps
  the rebound ``__module__`` and ``__qualname__``.
* ``del_*``: the body deletes a name and reads it again (NameError, the
  globals have none), then the class's ``__module__`` / ``__qualname__``;
  in a ``try``/``finally`` and through ``except E as __module__``.
* ``lambda_default`` / ``comprehension``: a lambda default is a class-body
  read; a comprehension is a scope of its own that skips the class.
* ``method``: a method body reads neither from the class.
* ``global_shadow``: a module global named ``__qualname__`` does not change
  what the body reads, until the body deletes its own; then the read finds
  the global.
* ``prepare``: a ``__prepare__`` mapping sees the two stores first, and the
  ``del``; ``meta_ns``: a metaclass's ``__new__`` is handed a namespace
  without the names the body deleted, and the class still gets both.
* ``locals`` / ``dir``: ``locals()`` and ``dir()`` in the body list both
  names, and ``__firstlineno__`` (#2377's dunders).
* ``decorator``: a method decorator's argument is a class-body read.
* ``exec``: a class built by ``exec()`` reads the ``__name__`` of the
  globals it was handed.
* ``firstlineno``: ``__firstlineno__`` is a class-body name too.
"""

r = {}


def norm(v):
    """The module's own name as ``<mod>``, so the expectations hold whatever
    name the fixture is loaded under (``__main__`` run directly)."""
    if isinstance(v, str):
        if v == __name__ or v.startswith(__name__ + '.'):
            return '<mod>' + v[len(__name__):]
        return v
    if isinstance(v, tuple):
        return tuple(norm(e) for e in v)
    if isinstance(v, list):
        return [norm(e) for e in v]
    return v


def record(key, fn):
    try:
        r[key] = norm(fn())
    except Exception as exc:
        r[key] = '%s: %s' % (type(exc).__name__, exc)


def attrs(cls):
    return (cls.__module__, cls.__qualname__, cls.__name__)


# -- read -------------------------------------------------------------------

class ReadM:
    m = __module__
    q = __qualname__


record('read_m', lambda: (ReadM.m, ReadM.q, attrs(ReadM)))


def read_l():
    class ReadL:
        m = __module__
        q = __qualname__
    return (ReadL.m, ReadL.q, attrs(ReadL))


record('read_l', read_l)


# -- nested / in_if / in_try -------------------------------------------------

class OuterM:
    q = __qualname__

    class InnerM:
        m = __module__
        q = __qualname__
    after = __qualname__


record('nested_m', lambda: (OuterM.q, OuterM.after, OuterM.InnerM.m, OuterM.InnerM.q,
                            attrs(OuterM.InnerM)))


def nested_l():
    class OuterL:
        class InnerL:
            q = __qualname__

            def meth(self):
                class Deep:
                    q = __qualname__
                    m = __module__
                return Deep
        q = __qualname__
    deep = OuterL.InnerL().meth()
    return (OuterL.q, OuterL.InnerL.q, deep.q, deep.m, attrs(deep))


record('nested_l', nested_l)

if True:
    class InIfM:
        q = __qualname__
        m = __module__

record('in_if_m', lambda: (InIfM.q, InIfM.m))

try:
    class InTryM:
        q = __qualname__
        m = __module__
except Exception as exc:
    InTryM = exc

record('in_try_m', lambda: (InTryM.q, InTryM.m))

_in_for = []
for _i in range(2):
    class InForM:
        q = __qualname__
        m = __module__
        f = __firstlineno__
        n = _i
    _in_for.append((InForM.q, InForM.m, InForM.f == InForM.__firstlineno__, InForM.n))

record('in_for_m', lambda: _in_for)

_del_for = []
for _i in range(2):
    class DelForM:
        del __module__
        try:
            m = __module__
        except NameError as exc:
            m = str(exc)
    _del_for.append((DelForM.m, attrs(DelForM), '__module__' in vars(DelForM)))

record('del_for_m', lambda: _del_for)

if True:
    class DelIfM:
        try:
            raise KeyError
        except KeyError as __module__:
            pass
        q = __qualname__

record('del_if_m', lambda: (attrs(DelIfM), DelIfM.q, '__module__' in vars(DelIfM)))


def in_if_l(flag=True):
    if flag:
        class InIfL:
            q = __qualname__
            m = __module__
    try:
        class InTryL:
            q = __qualname__
            m = __module__
    finally:
        pass
    return (InIfL.q, InIfL.m, InTryL.q, InTryL.m)


record('in_if_l', in_if_l)


class InBodyIfM:
    if True:
        q = __qualname__
    try:
        m = __module__
    except NameError:
        m = 'missing'


record('in_body_if_m', lambda: (InBodyIfM.q, InBodyIfM.m))


# -- rebind -----------------------------------------------------------------

class RebindM:
    __module__ = 'elsewhere'
    __qualname__ = 'Some.Other'
    m = __module__
    q = __qualname__


record('rebind_m', lambda: (RebindM.m, RebindM.q, attrs(RebindM)))


def rebind_l():
    class RebindL:
        m0 = __module__
        __module__ = __module__ + '.sub'
        __qualname__ = __qualname__ + '.x'
        m = __module__
        q = __qualname__
    return (RebindL.m0, RebindL.m, RebindL.q, attrs(RebindL))


record('rebind_l', rebind_l)


# -- del --------------------------------------------------------------------

def del_read_l():
    class DelReadL:
        del __module__
        try:
            m = __module__
        except NameError as exc:
            m = str(exc)
    return (DelReadL.m, attrs(DelReadL), '__module__' in vars(DelReadL))


class DelM:
    del __module__


record('del_m', lambda: (attrs(DelM), '__module__' in vars(DelM)))
record('del_read_l', del_read_l)


def del_l():
    class DelL:
        del __module__
    return (attrs(DelL), '__module__' in vars(DelL))


record('del_l', del_l)


def del_qualname_l():
    class DelQ:
        del __qualname__
        try:
            q = __qualname__
        except NameError as exc:
            q = str(exc)
    return (DelQ.q, attrs(DelQ))


record('del_qualname_l', del_qualname_l)


class DelQM:
    del __qualname__


record('del_qualname_m', lambda: attrs(DelQM))


def del_try_l():
    class DelTry:
        __module__ = 'zz'
        try:
            pass
        finally:
            del __module__
    return attrs(DelTry)


record('del_try_l', del_try_l)


def del_except_as_l():
    class DelExcept:
        try:
            1 / 0
        except ZeroDivisionError as __module__:
            pass
    return (attrs(DelExcept), '__module__' in vars(DelExcept))


record('del_except_as_l', del_except_as_l)


class DelExceptM:
    try:
        1 / 0
    except ZeroDivisionError as __module__:
        pass


record('del_except_as_m', lambda: attrs(DelExceptM))


def del_twice_l():
    class DelTwice:
        del __module__
        try:
            del __module__
        except NameError as exc:
            e = str(exc)
    return (DelTwice.e, attrs(DelTwice))


record('del_twice_l', del_twice_l)


def del_rebind_l():
    class DelRebind:
        del __module__
        __module__ = 'back'
        m = __module__
    return (DelRebind.m, attrs(DelRebind))


record('del_rebind_l', del_rebind_l)


# -- lambda default / comprehension / method -----------------------------------

class LambdaM:
    f = lambda v=__module__, w=__qualname__: (v, w)


record('lambda_default_m', lambda: LambdaM.f())


def lambda_l():
    class LambdaL:
        f = lambda v=__module__, w=__qualname__: (v, w)

        def m(self, d=__qualname__):
            return d
    return (LambdaL.f(), LambdaL().m())


record('lambda_default_l', lambda_l)


def comprehension_l():
    class Comp:
        first = [__module__ for _ in range(1)]
        try:
            names = [__qualname__ for _ in range(1)]
        except NameError as exc:
            names = str(exc)
    return (Comp.first, Comp.names)


record('comprehension_l', comprehension_l)


class CompM:
    try:
        names = [__qualname__ for _ in range(1)]
    except NameError as exc:
        names = str(exc)


record('comprehension_m', lambda: CompM.names)


class MethodM:
    def mod(self):
        try:
            return __module__
        except NameError as exc:
            return str(exc)


record('method_m', lambda: MethodM().mod())


# -- global_shadow ----------------------------------------------------------

def global_shadow():
    g = globals()
    g['__qualname__'] = 'module-global'
    try:
        class Shadow:
            q = __qualname__
            del __qualname__
            q2 = __qualname__
        return (Shadow.q, Shadow.q2, attrs(Shadow))
    finally:
        del g['__qualname__']


record('global_shadow', global_shadow)


# -- prepare ----------------------------------------------------------------

class Log(dict):
    def __init__(self):
        super().__init__()
        self.log = []

    def __setitem__(self, k, v):
        self.log.append(('set', k))
        super().__setitem__(k, v)

    def __delitem__(self, k):
        self.log.append(('del', k))
        super().__delitem__(k)


class Meta(type):
    @classmethod
    def __prepare__(mcls, name, bases):
        return Log()

    def __new__(mcls, name, bases, ns):
        cls = super().__new__(mcls, name, bases, dict(ns))
        cls.log = [entry for entry in ns.log if entry[1].startswith('__') is False
                   or entry[1] in ('__module__', '__qualname__')]
        return cls


def prepare_l():
    class P(metaclass=Meta):
        m = __module__
        q = __qualname__
        del __module__
    return (P.log, P.m, P.q, attrs(P))


record('prepare_l', prepare_l)


class PM(metaclass=Meta):
    q = __qualname__


record('prepare_m', lambda: (PM.log, PM.q))


class Spy(type):
    def __new__(mcls, name, bases, ns):
        cls = super().__new__(mcls, name, bases, ns)
        cls.seen = ('__module__' in ns, '__qualname__' in ns, ns.get('__qualname__'))
        return cls


def meta_ns_l():
    class Kept(metaclass=Spy):
        pass

    class Gone(metaclass=Spy):
        del __module__
        del __qualname__
    return (Kept.seen, Gone.seen, attrs(Gone))


record('meta_ns_l', meta_ns_l)


# -- locals -----------------------------------------------------------------

def locals_l():
    class L:
        names = sorted(k for k in locals() if k in ('__module__', '__qualname__'))
        snap = (locals()['__module__'], locals()['__qualname__'])
    return (L.names, L.snap)


record('locals_l', locals_l)


class LocalsM:
    snap = (locals()['__module__'], locals()['__qualname__'])


record('locals_m', lambda: LocalsM.snap)


# -- decorators / exec / firstlineno / dir -------------------------------------

def deco_l():
    seen = []

    def deco(arg):
        seen.append(arg)
        return lambda f: f

    class D:
        @deco(__qualname__)
        def m(self):
            pass

        @deco(__module__)
        def n(self):
            pass
    return seen


record('decorator_l', deco_l)


def exec_l():
    ns = {'__name__': 'execmod'}
    exec('class E:\n    m = __module__\n    q = __qualname__\n    del __module__\n', ns)
    E = ns['E']
    return (E.m, E.q, E.__module__, E.__qualname__)


record('exec_l', exec_l)


class FirstM:
    f = __firstlineno__


record('firstlineno_m', lambda: FirstM.f == FirstM.__firstlineno__)


def dir_l():
    class C:
        a = 1
        d = dir()
    return C.d


record('dir_l', dir_l)


class DirM:
    a = 1
    d = dir()


record('dir_m', lambda: DirM.d)


EXPECTED = {
    'comprehension_l': "NameError: name '__module__' is not defined",
    'comprehension_m': "name '__qualname__' is not defined",
    'decorator_l': ['deco_l.<locals>.D', '<mod>'],
    'del_except_as_l': (('<mod>', 'del_except_as_l.<locals>.DelExcept', 'DelExcept'), True),
    'del_except_as_m': ('<mod>', 'DelExceptM', 'DelExceptM'),
    'del_for_m': [("name '__module__' is not defined", ('<mod>', 'DelForM', 'DelForM'), True),
                  ("name '__module__' is not defined", ('<mod>', 'DelForM', 'DelForM'), True)],
    'del_if_m': (('<mod>', 'DelIfM', 'DelIfM'), 'DelIfM', True),
    'del_l': (('<mod>', 'del_l.<locals>.DelL', 'DelL'), True),
    'del_m': (('<mod>', 'DelM', 'DelM'), True),
    'del_qualname_l': ("name '__qualname__' is not defined", ('<mod>', 'DelQ', 'DelQ')),
    'del_qualname_m': ('<mod>', 'DelQM', 'DelQM'),
    'del_read_l': ("name '__module__' is not defined", ('<mod>', 'del_read_l.<locals>.DelReadL', 'DelReadL'), True),
    'del_rebind_l': ('back', ('back', 'del_rebind_l.<locals>.DelRebind', 'DelRebind')),
    'del_try_l': ('<mod>', 'del_try_l.<locals>.DelTry', 'DelTry'),
    'del_twice_l': ("name '__module__' is not defined", ('<mod>', 'del_twice_l.<locals>.DelTwice', 'DelTwice')),
    'dir_l': ['__firstlineno__', '__module__', '__qualname__', 'a'],
    'dir_m': ['__firstlineno__', '__module__', '__qualname__', 'a'],
    'exec_l': ('execmod', 'E', 'execmod', 'E'),
    'firstlineno_m': True,
    'global_shadow': ('global_shadow.<locals>.Shadow', 'module-global', ('<mod>', 'Shadow', 'Shadow')),
    'in_body_if_m': ('InBodyIfM', '<mod>'),
    'in_for_m': [('InForM', '<mod>', True, 0), ('InForM', '<mod>', True, 1)],
    'in_if_l': ('in_if_l.<locals>.InIfL', '<mod>', 'in_if_l.<locals>.InTryL', '<mod>'),
    'in_if_m': ('InIfM', '<mod>'),
    'in_try_m': ('InTryM', '<mod>'),
    'lambda_default_l': (('<mod>', 'lambda_l.<locals>.LambdaL'), 'lambda_l.<locals>.LambdaL'),
    'lambda_default_m': ('<mod>', 'LambdaM'),
    'locals_l': (['__module__', '__qualname__'], ('<mod>', 'locals_l.<locals>.L')),
    'locals_m': ('<mod>', 'LocalsM'),
    'meta_ns_l': ((True, True, 'meta_ns_l.<locals>.Kept'), (False, False, None), ('<mod>', 'Gone', 'Gone')),
    'method_m': "name '__module__' is not defined",
    'nested_l': ('nested_l.<locals>.OuterL', 'nested_l.<locals>.OuterL.InnerL', 'nested_l.<locals>.OuterL.InnerL.meth.<locals>.Deep', '<mod>', ('<mod>', 'nested_l.<locals>.OuterL.InnerL.meth.<locals>.Deep', 'Deep')),
    'nested_m': ('OuterM', 'OuterM', '<mod>', 'OuterM.InnerM', ('<mod>', 'OuterM.InnerM', 'InnerM')),
    'prepare_l': ([('set', '__module__'), ('set', '__qualname__'), ('set', 'm'), ('set', 'q'), ('del', '__module__')], '<mod>', 'prepare_l.<locals>.P', ('<mod>', 'prepare_l.<locals>.P', 'P')),
    'prepare_m': ([('set', '__module__'), ('set', '__qualname__'), ('set', 'q')], 'PM'),
    'read_l': ('<mod>', 'read_l.<locals>.ReadL', ('<mod>', 'read_l.<locals>.ReadL', 'ReadL')),
    'read_m': ('<mod>', 'ReadM', ('<mod>', 'ReadM', 'ReadM')),
    'rebind_l': ('<mod>', '<mod>.sub', 'rebind_l.<locals>.RebindL.x', ('<mod>.sub', 'rebind_l.<locals>.RebindL.x', 'RebindL')),
    'rebind_m': ('elsewhere', 'Some.Other', ('elsewhere', 'Some.Other', 'RebindM')),
}


KEYS = sorted(EXPECTED)


if __name__ == '__main__':
    for key in KEYS:
        print('%-5s %-24s -> %r' % ('OK' if r[key] == EXPECTED[key] else 'FAIL', key, r[key]))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-5s %-24s is not in EXPECTED -> %r' % ('FAIL', extra, r[extra]))

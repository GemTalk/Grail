"""A class-body ``def`` or ``class`` that is not a method or a nested class
it keeps (#2402, #2430).

CPython runs a class body as ordinary code: ``def f`` binds the name f in the
class namespace, ``del f`` takes it out again, and under ``global f`` or
``nonlocal f`` both bind the module's or the enclosing function's f instead.

    class NullSession:
        def _fail(self, *args, **kwargs): raise RuntimeError
        __setitem__ = __delitem__ = _fail
        del _fail                  # flask: the alias stays, the name goes

    class C:
        global helper
        def helper(): ...          # a module function, not a method of C

Grail compiled every class-body def to a method and every nested class to a
class the class holds, so ``del f`` had nothing to unbind and was dropped
silently, and a declared def or class bound the class.  A def the body
deletes later, and a def or class of a declared name, are now built where
they stand and stored where CPython stores them.

Every expectation was measured against CPython 3.14.
"""

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def own(cls):
    """The names a class body left in the class, without the dunders."""
    return sorted(k for k in vars(cls) if not k.startswith('__'))


# --- del of a def, with reads before and after ----------------------------

class Deleted:
    def f(self):
        return 'f'
    before = f(None)
    del f
    try:
        f
        after = 'still bound'
    except NameError:
        after = 'NameError'
    def g(self):
        return 'g'

check('del: the read before the del sees the def',
      lambda: Deleted.before, 'f')
check('del: a read after it raises NameError',
      lambda: Deleted.after, 'NameError')
check('del: the class has no f',
      lambda: (hasattr(Deleted, 'f'), hasattr(Deleted(), 'f'), 'f' in Deleted.__dict__,
               'f' in vars(Deleted)),
      (False, False, False, False))
check('del: the other def stays a method',
      lambda: (Deleted().g(), own(Deleted)), ('g', ['after', 'before', 'g']))


def f(self):
    return 'module f'


class DeletedThenModule:
    def f(self):
        return 'class f'
    del f
    seen = f(None)

check('del: a read after it goes on to the module',
      lambda: DeletedThenModule.seen, 'module f')


def method_local_del():
    marker = 'closure'

    class Local:
        def lf(self):
            return marker
        g = lf
        del lf
        try:
            lf
            after = 'still bound'
        except NameError:
            after = 'NameError'
    return (hasattr(Local, 'lf'), Local().g(), Local.after, own(Local))

check('del: in a method-local class',
      method_local_del, (False, 'closure', 'NameError', ['after', 'g']))


class Host:
    def build(self):
        class Inner:
            def f(self):
                return 'inner'
            keep = f
            del f
        return hasattr(Inner, 'f'), Inner().keep()

check('del: in a class built by a method',
      lambda: Host().build(), (False, 'inner'))


# --- a bare eval() default of a def the body deletes (#3036) ---------------
# The default is evaluated in the class body, so a bare eval() there reads
# the class namespace.  IR read past it: the module's ``shade'' below, or
# NameError for a name only the class binds.

shade = 'module'


class EvalDefault:
    shade = 'class'
    only = 'only class'
    def m(self, k=eval('shade'), *, j=eval('only')):
        return k, j
    g = m
    del m

check('eval default: at module level',
      lambda: EvalDefault().g(), ('class', 'only class'))


def eval_default_in_function():
    shade = 'function'

    class Local:
        shade = 'class'
        only = 'only class'
        def m(self, k=eval('shade'), *, j=eval('only')):
            return k, j
        g = m
        del m
    return Local().g()

check('eval default: in a method-local class',
      eval_default_in_function, ('class', 'only class'))


class EvalDefaultHost:
    def build(self):
        class Inner:
            shade = 'class'
            def m(self, k=eval('shade')):
                return k
            g = m
            del m
        return Inner().g()

check('eval default: in a class built by a method',
      lambda: EvalDefaultHost().build(), 'class')


class EvalDefaultInList:
    shade = 'class'
    def m(self, k=[eval('shade')]):
        return k
    g = m
    del m

check('eval default: inside a list display',
      lambda: EvalDefaultInList().g(), ['class'])


# --- an alias made before the del ------------------------------------------

class NullSession:
    def _fail(self, *args, **kwargs):
        raise RuntimeError('null session: ' + type(self).__name__)
    __setitem__ = __delitem__ = clear = pop = _fail
    del _fail


def null_session_store():
    try:
        NullSession()['k'] = 1
    except RuntimeError as e:
        return str(e)

check('alias: the flask NullSession shape',
      lambda: (hasattr(NullSession, '_fail'), NullSession.clear.__name__,
               type(NullSession.__dict__['pop']).__name__, null_session_store()),
      (False, '_fail', 'function', 'null session: NullSession'))


class Alias:
    def f(self, x=1):
        return ('f', type(self).__name__, x)
    g = f
    del f

check('alias: g holds the function, called through the class and an instance',
      lambda: (Alias.g(None, 2), Alias().g(), Alias.g.__name__, Alias.g.__qualname__),
      (('f', 'NoneType', 2), ('f', 'Alias', 1), 'f', 'Alias.f'))


# --- decorated defs ----------------------------------------------------------

def mark(fn):
    fn.marked = True
    return fn


def wrap(fn):
    def wrapper(*args):
        return ('wrapped', fn(*args))
    return wrapper


class Decorated:
    @mark
    def f(self):
        return 'f'
    seen = f.marked

    @wrap
    def w(self):
        return 'w'
    kept = w
    del f, w

check('decorated: the decorators ran, and the names are gone',
      lambda: (Decorated.seen, hasattr(Decorated, 'f'), hasattr(Decorated, 'w'),
               Decorated().kept()),
      (True, False, False, ('wrapped', 'w')))


class StaticAndClass:
    @staticmethod
    def s(x):
        return ('s', x)

    @classmethod
    def c(cls):
        return ('c', cls.__name__)
    s2 = s
    c2 = c
    del s, c

class StaticAndClassSub(StaticAndClass):
    pass

check('decorated: a deleted staticmethod and classmethod',
      lambda: (hasattr(StaticAndClass, 's'), hasattr(StaticAndClass, 'c'),
               StaticAndClass.s2(1), StaticAndClass().s2(2),
               StaticAndClassSub.c2(), StaticAndClassSub().c2()),
      (False, False, ('s', 1), ('s', 2), ('c', 'StaticAndClassSub'), ('c', 'StaticAndClassSub')))


# --- a deleted property accessor --------------------------------------------

class Prop:
    def _get(self):
        return self._v * 2

    def _set(self, v):
        self._v = v
    value = property(_get, _set)
    del _get, _set


def prop_round_trip():
    p = Prop()
    p.value = 21
    return p.value

check('property: the accessors are deleted, the property works',
      lambda: (hasattr(Prop, '_get'), hasattr(Prop, '_set'), prop_round_trip(), own(Prop)),
      (False, False, 42, ['value']))


# --- del of a nested class ----------------------------------------------------

class Outer:
    class Inner:
        x = 1
    keep = Inner
    del Inner

check('nested class: del takes it, the alias keeps it',
      lambda: (hasattr(Outer, 'Inner'), Outer.keep.x, Outer.keep.__qualname__),
      (False, 1, 'Outer.Inner'))


# --- deleted, then defined again --------------------------------------------

class Redefined:
    def rf(self):
        return 1
    first = rf(None)
    del rf
    try:
        rf
        between = 'still bound'
    except NameError:
        between = 'NameError'

    def rf(self):
        return 2

check('redefined: each read sees the def above it, the class keeps the last',
      lambda: (Redefined.first, Redefined.between, Redefined().rf(), own(Redefined)),
      (1, 'NameError', 2, ['between', 'first', 'rf']))


class RedefinedArity:
    def m(self):
        return 'old'
    old = m
    del m

    def m(self, a):
        return ('new', a)

check('redefined: the new def takes another argument count',
      lambda: (RedefinedArity().m(5), RedefinedArity().old()),
      (('new', 5), 'old'))


class Rebound:
    def f(self):
        return 1
    del f
    f = 'value'

check('redefined: rebound to a plain value',
      lambda: Rebound.f, 'value')


class DeletedTwice:
    def f(self):
        return 1
    del f
    try:
        del f
    except NameError as e:
        second = str(e)

check('del: a second del raises NameError',
      lambda: DeletedTwice.second, "name 'f' is not defined")


class DeletedBeforeDef:
    try:
        del f
    except NameError:
        first = 'NameError'

    def f(self):
        return 'f'

check('del: before the def, there is nothing to delete',
      lambda: (DeletedBeforeDef.first, DeletedBeforeDef().f()), ('NameError', 'f'))


# --- other ways a body takes a name back -------------------------------------

class InIf:
    def f(self):
        return 1
    if True:
        del f

check('unbind: a del in an if',
      lambda: hasattr(InIf, 'f'), False)


class ExceptAs:
    def f(self):
        return 1
    try:
        raise ValueError
    except ValueError as f:
        pass

check('unbind: an except-as name ends its handler unbound',
      lambda: hasattr(ExceptAs, 'f'), False)


class ThroughLocals:
    def f(self):
        return 1
    del locals()['f']

check('unbind: del locals()[name]',
      lambda: hasattr(ThroughLocals, 'f'), False)


class PrivateName:
    def __helper(self):
        return 'h'
    keep = __helper
    del __helper

check('unbind: a private name',
      lambda: (hasattr(PrivateName, '_PrivateName__helper'), PrivateName().keep()),
      (False, 'h'))


# --- what a deleted def's body still sees ------------------------------------

class Base:
    def who(self):
        return 'base'


class Child(Base):
    def who(self):
        return 'child+' + super().who()

    def cls_name(self):
        return __class__.__name__
    keep_who = who
    keep_cls = cls_name
    del who, cls_name

check('body: super() and __class__ in a deleted def',
      lambda: (Child().keep_who(), Child().who(), Child().keep_cls()),
      ('child+base', 'base', 'Child'))


class Defaults:
    K = 5

    def f(self, a=K):
        return a
    keep = f
    K = 6
    del f

check('body: a default is evaluated at the def',
      lambda: Defaults().keep(), 5)


class Generator:
    def g(self):
        yield 1
        yield 2
    keep = g
    del g

check('body: a deleted generator',
      lambda: list(Generator().keep()), [1, 2])


class Slotted:
    __slots__ = ('a',)

    def get(self):
        return self.a
    read = get
    del get


def slotted():
    s = Slotted()
    s.a = 3
    return s.read(), hasattr(Slotted, 'get')

check('body: a class with __slots__',
      slotted, (3, False))


class Dunder:
    def __repr__(self):
        return 'R'
    r = __repr__
    del __repr__

check('body: a deleted dunder is not the class protocol',
      lambda: (Dunder().r(), '__repr__' in Dunder.__dict__, repr(Dunder()).startswith('<')),
      ('R', False, True))


class Namespace:
    def f(self):
        return 1

    def h(self):
        return 2
    del f
    names = sorted(k for k in locals() if not k.startswith('__'))

check('namespace: locals(), __dict__, vars() and hasattr agree',
      lambda: (Namespace.names, sorted(k for k in Namespace.__dict__ if not k.startswith('__')),
               own(Namespace), hasattr(Namespace, 'f'), hasattr(Namespace(), 'h')),
      (['h'], ['h', 'names'], ['h', 'names'], False, True))


# --- global ------------------------------------------------------------------

class DeclaresGlobal:
    global g_def, g_cls, g_static
    def g_def():
        return 'g_def'

    class g_cls:
        x = 1

    @staticmethod
    def g_static():
        return 'g_static'
    seen = g_def()

check('global: a def binds the module',
      lambda: ('g_def' in globals(), 'g_def' in vars(DeclaresGlobal), g_def(),
               g_def.__qualname__, DeclaresGlobal.seen),
      (True, False, 'g_def', 'g_def', 'g_def'))
check('global: a class binds the module',
      lambda: ('g_cls' in globals(), 'g_cls' in vars(DeclaresGlobal), g_cls.x, g_cls.__qualname__),
      (True, False, 1, 'g_cls'))
check('global: a @staticmethod def binds the staticmethod',
      lambda: (type(g_static).__name__, g_static.__func__(), 'g_static' in vars(DeclaresGlobal)),
      ('staticmethod', 'g_static', False))


def decorate(cls):
    cls.tag = 'decorated'
    return cls


class DeclaresGlobalDecorated:
    global g_decorated
    @decorate
    class g_decorated:
        pass

check('global: a decorated class binds the decorated class',
      lambda: (g_decorated.tag, 'g_decorated' in vars(DeclaresGlobalDecorated)),
      ('decorated', False))


def method_local_global():
    class Local:
        global lg_def, lg_cls
        def lg_def():
            return 'lg_def'

        class lg_cls:
            z = 4
    return lg_def(), lg_cls.z, own(Local)

check('global: in a method-local class',
      method_local_global, ('lg_def', 4, []))


def method_local_global_shadowed():
    sg_cls = 'local'

    class Local:
        global sg_cls
        class sg_cls:
            z = 5

        def m(self):
            return 1
    return sg_cls, globals()['sg_cls'].z, own(Local)

check('global: in a method-local class whose function binds the name',
      method_local_global_shadowed, ('local', 5, ['m']))


# --- nonlocal ------------------------------------------------------------------

def declares_nonlocal():
    n_def = n_cls = n_static = 'old'

    class Local:
        nonlocal n_def, n_cls, n_static
        def n_def():
            return 'n_def'

        class n_cls:
            x = 2

        @staticmethod
        def n_static():
            return 'n_static'
        seen = n_def()
    return (n_def(), n_def.__qualname__, n_cls.x, n_cls.__qualname__,
            type(n_static).__name__, Local.seen, own(Local))

check('nonlocal: a def, a class and a @staticmethod bind the function\'s names',
      declares_nonlocal,
      ('n_def', 'declares_nonlocal.<locals>.Local.n_def', 2,
       'declares_nonlocal.<locals>.Local.n_cls', 'staticmethod', 'n_def', ['seen']))


def nonlocal_decorated():
    k = 0

    class Local:
        nonlocal k
        @mark
        def k():
            return 'k'
    return k(), k.marked, own(Local)

check('nonlocal: a decorated def',
      nonlocal_decorated, ('k', True, []))


class NonlocalHost:
    def build(self):
        v = w = 0

        class Local:
            nonlocal v, w
            def v():
                return 'v'

            class w:
                q = 1
        return v(), w.q, own(Local)

check('nonlocal: in a class built by a method',
      lambda: NonlocalHost().build(), ('v', 1, []))


def nonlocal_two_hops():
    x = y = 0

    class C:
        def m(self):
            class D:
                nonlocal x, y
                def x():
                    return 'two'

                class y:
                    q = 2
            return own(D)
    inner = C().m()
    return x(), y.q, inner

check('nonlocal: two hops, past a method of a function-local class',
      nonlocal_two_hops, ('two', 2, []))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

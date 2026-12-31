"""A decorator runs before the name it decorates is bound (#3788).

CPython evaluates the decorator expressions, then the defaults, then makes the
function, applies the decorators, and only then binds the name.  EXPECTED is
CPython 3.14's answer.
"""
import types

r = {}
seen = []


def taken():
    out = seen[:]
    seen.clear()
    return out


def look(name):
    """A decorator that notes whether name is bound, and to what it was given."""
    def decorator(fn):
        space = globals()
        seen.append((name in space, space.get(name) is fn))
        return fn
    return decorator


# the def statement of a module

@look('plain')
def plain():
    return 1


r['plain'] = taken(), plain()

value = 'old'


@look('value')
def value():
    return 'new'


r['over a value'] = taken(), value()


def again():
    return 1


@look('again')
def again():
    return 2


r['over a def'] = taken(), again()


@look('chain')
@look('chain')
def chain():
    return 1


r['chain'] = taken(), chain()


def reads(fn):
    try:
        return named
    except NameError as e:
        return str(e)


@reads
def named():
    pass


r['read by name'] = named


def calls(fn):
    try:
        return called()
    except NameError as e:
        return str(e)


@calls
def called():
    return 'the undecorated one'


r['called by name'] = called


def calls_old(fn):
    return kept_function(), fn()


def kept_function():
    return 'the old one'


@calls_old
def kept_function():
    return 'the new one'


r['the earlier def called by name'] = kept_function


def through(fn):
    def wrapper(n):
        return ('w',) + fn(n)
    return wrapper


@through
def recursive(n):
    return (n,) if n == 0 else (n,) + recursive(n - 1)


r['recursion goes through the wrapper'] = recursive(2), recursive.__name__


def order(label):
    seen.append('make ' + label)

    def decorator(fn):
        seen.append('apply ' + label)
        return fn
    return decorator


def default(label):
    seen.append('default ' + label)
    return label


@order('a')
@order('b')
def ordered(x=default('x'), *, k=default('k')):
    return x, k


r['order'] = taken(), ordered()


def tag(fn):
    fn.tag = 'tagged'
    return fn


@tag
def tagged():
    """The docstring."""


r['the same function comes back'] = (
    tagged.tag, tagged.__name__, tagged.__doc__, tagged is globals()['tagged'], type(tagged).__name__)

# a def the compiler makes a closure of

if True:
    @look('inner')
    def inner():
        return 3
r['in an if'] = taken(), inner()

for _i in range(2):
    @look('looped')
    def looped():
        return _i
r['in a loop'] = taken(), looped()

if True:
    @order('c')
    @order('d')
    def ordered_too(x=default('y')):
        return x
r['order, in an if'] = taken(), ordered_too()

if True:
    @order('e')
    def ordered_once(x=default('z')):
        return x
r['order, one decorator'] = taken(), ordered_once()


def refuse(fn):
    raise ValueError('refused')


kept = 'kept'
try:
    @refuse
    def kept():
        pass
except ValueError:
    pass
r['refused'] = kept

try:
    @refuse
    def never():
        pass
except ValueError:
    pass
r['refused, never bound'] = 'never' in globals()


def binds_global():
    global made
    @look('made')
    def made():
        return 4


binds_global()
r['a global in a function'] = taken(), made()
binds_global()
r['a global, again'] = taken(), made()


def local():
    out = []

    def note(fn):
        try:
            out.append(x is fn)
        except NameError as e:
            out.append(type(e).__name__)
        return fn

    @note
    def x():
        return 1

    @note
    @note
    def x():
        return 2
    return out, x()


r['in a function'] = local()


def local_refused():
    x = 'kept'
    try:
        @refuse
        def x():
            pass
    except ValueError:
        pass
    return x


r['refused, in a function'] = local_refused()


def past_a_class():
    x = 'old'

    class C:
        def bind(self):
            nonlocal x
            def note(fn):
                return x, fn()
            @note
            def x():
                return 'new'
    C().bind()
    return x


r['nonlocal, past a class'] = past_a_class()


def factory_reads():
    class G:
        def __init__(self, items=()):
            self.items = list(items)

        def register(self, fn):
            return G(self.items + [fn()])
    g = G()

    @g.register
    def g():
        return 1

    @g.register
    def g():
        return 2
    return g.items


r['the decorator is read from the name'] = factory_reads()


class K:
    log = []

    def note(fn, log=log):
        log.append(fn.__name__)
        return fn

    @note
    def m(self):
        return 1

    if True:
        @note
        def n(self):
            return 2

        @property
        def p(self):
            return self._p

        @p.setter
        def p(self, value):
            self._p = value * 2


k = K()
k.p = 4
r['in a class'] = K.log, k.m(), k.n(), k.p

# source that exec() runs

SRC = """
@look('e')
def e(): return 1
f = 'old'
@look('f')
def f(): return 2
@look('g')
@look('g')
def g(): return 3
try:
    @refuse
    def h(): pass
except ValueError: pass
"""


def exec_look(space):
    def look(name):
        def decorator(fn):
            seen.append((name in space, space.get(name) is fn))
            return fn
        return decorator
    return look


for kind, space in ('dict', {}), ('module', vars(types.ModuleType('m'))):
    space['look'] = exec_look(space)
    space['refuse'] = refuse
    exec(SRC, space)
    r['exec, ' + kind] = taken(), space['e'](), space['f'](), space['g'](), 'h' in space


EXPECTED = {
    'plain': ([(False, False)], 1),
    'over a value': ([(True, False)], 'new'),
    'over a def': ([(True, False)], 2),
    'chain': ([(False, False), (False, False)], 1),
    'read by name': "name 'named' is not defined",
    'called by name': "name 'called' is not defined",
    'the earlier def called by name': ('the old one', 'the new one'),
    'recursion goes through the wrapper': (('w', 2, 'w', 1, 'w', 0), 'wrapper'),
    'order': (['make a', 'make b', 'default x', 'default k', 'apply b', 'apply a'], ('x', 'k')),
    'the same function comes back': ('tagged', 'tagged', 'The docstring.', True, 'function'),
    'in an if': ([(False, False)], 3),
    'in a loop': ([(False, False), (True, False)], 1),
    'order, in an if': (['make c', 'make d', 'default y', 'apply d', 'apply c'], 'y'),
    'order, one decorator': (['make e', 'default z', 'apply e'], 'z'),
    'refused': 'kept',
    'refused, never bound': False,
    'a global in a function': ([(False, False)], 4),
    'a global, again': ([(True, False)], 4),
    'in a function': (['NameError', False, False], 2),
    'refused, in a function': 'kept',
    'nonlocal, past a class': ('old', 'new'),
    'the decorator is read from the name': [1, 2],
    'in a class': (['m', 'n'], 1, 2, 8),
    'exec, dict': ([(False, False), (True, False), (False, False), (False, False)], 1, 2, 3, False),
    'exec, module': ([(False, False), (True, False), (False, False), (False, False)], 1, 2, 3, False),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

"""A def statement evaluates its decorator expressions first.

CPython runs a decorated def in this order: each decorator expression, top
to bottom; the parameter defaults; then it makes the function, applies the
decorators bottom-up, and binds the name.  Grail evaluated the defaults
before the decorator expressions (#2933).  At module level it also cleared
the name's slot before evaluating them, so a decorator that read the def's
own name got the new, undecorated function (#2943).

Each check records the order of side effects, or what a decorator saw, in
one def shape: a module-level def, a def in a module-level block, a
function's def, and a class body's.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

RESULTS = {}
log = []


def tag(t):
    log.append(t)
    return t


def deco(t):
    log.append('deco ' + t)
    return lambda f: f


def named(t):
    log.append('eval ' + t)

    def apply(f):
        log.append('apply ' + t)
        return f
    return apply


def twice(f):
    return lambda *a, **k: 2 * f(*a, **k)


def take(name):
    RESULTS[name] = list(log)
    log.clear()


# --- a module-level def ----------------------------------------------------

@deco('module')
def m_defaults(a=tag('default'), *, k=tag('kwdefault')): return a


take('module: the decorator before the defaults')


class Wrapper:
    def __init__(self, f): self.f = f
    def wrap(self, g): return ('wrapped', self.f('a'), g('b'))


@Wrapper
def m_own(x): return x


@(m_own.wrap if isinstance(m_own, Wrapper)
  else (log.append('saw ' + type(m_own).__name__) or (lambda f: f)))
def m_own(x): return x * 3


RESULTS['module: a decorator reads the name it replaces'] = (m_own, list(log))
log.clear()


def m_prev(): return 'previous'


def m_factory():
    log.append('factory called ' + m_prev())
    return lambda f: f


@m_factory()
def m_prev(): return 'new'


take('module: a decorator call reads the previous binding')
RESULTS['module: the new binding afterwards'] = m_prev()


def d_old(f):
    log.append('old applied')
    return f


def d_new(f):
    log.append('new applied')
    return f


m_dd = d_old


@m_dd
def m_rebind(a=(m_dd := d_new)): pass


take('module: a default rebinds a bare decorator name')


@named('a')
@named('b')
def m_two(x=tag('default')): return x


take('module: two decorators')


@twice
def m_wrapped(x=tag('default')): return len(x)


take('module: a wrapping decorator')
RESULTS['module: the wrapped function is what the name calls'] = (
    m_wrapped(), m_wrapped('abc'), m_wrapped.__name__)


@deco('async')
async def m_async(a=tag('async default')): pass


take('module: an async def')


@deco('generic')
def m_generic[T](a=tag('generic default')): pass


take('module: a generic def')


# --- a def in a module-level block (it binds a module name) ----------------

if True:
    def b_prev(): return 'previous'

    def b_factory():
        log.append('factory called ' + b_prev())
        return lambda f: f

    @b_factory()
    def b_prev(): return 'new'

take('block: a decorator call reads the previous binding')

for b_i in range(2):
    @deco('loop %d' % b_i)
    def b_loop(a=tag('loop default %d' % b_i)): return a

take('block: a def in a loop')
RESULTS['block: the last def is bound'] = b_loop()


def g_definer():
    global g_target

    @deco('global')
    def g_target(a=tag('global default')): return a


g_definer()
take('block: a def under global')
RESULTS['block: the global is bound'] = g_target()


# --- a function's def ------------------------------------------------------

def f_defaults():
    @deco('nested')
    def g(a=tag('default'), *, k=tag('kwdefault')): return a
    return g()


RESULTS['function: the decorator before the defaults'] = (f_defaults(), list(log))
log.clear()


def f_rebind():
    dd = d_old

    def rebind():
        nonlocal dd
        dd = d_new
        return 0

    @dd
    def h(a=rebind()): pass


f_rebind()
take('function: a default rebinds a bare decorator name')


def f_two():
    @named('a')
    @named('b')
    def g(x=tag('default')): return x
    return g()


RESULTS['function: two decorators'] = (f_two(), list(log))
log.clear()


def f_own():
    class W:
        def __init__(self, f): self.f = f
        def wrap(self, g): return ('w', g('b'))

    @W
    def k(x): return x

    @k.wrap
    def k(x, y=tag('default')): return x * 2
    return k


RESULTS['function: a decorator reads the name it replaces'] = (f_own(), list(log))
log.clear()


def f_async():
    @deco('async')
    async def g(a=tag('async default')): pass


f_async()
take('function: an async def')


def f_generic():
    @deco('generic')
    def g[T](a=tag('generic default')): return a
    return g()


RESULTS['function: a generic def'] = (f_generic(), list(log))
log.clear()


def f_constant():
    @twice
    def g(a=21): return a
    return g()


RESULTS['function: a constant default'] = f_constant()


def f_undecorated():
    def g(a=tag('default')): return a
    log.append('after the def')
    return g()


RESULTS['function: an undecorated def'] = (f_undecorated(), list(log))
log.clear()


# --- a class body's def ----------------------------------------------------

class C:
    @deco('method')
    def method(self, a=tag('method default')): return a


take('class: a method')


class D:
    if True:
        @deco('class block')
        def method(self, a=tag('class block default')): return a


take('class: a def in a class-body block')
RESULTS['class: the class-body block def is bound'] = D().method()


EXPECTED = {
    'module: the decorator before the defaults': ['deco module', 'default', 'kwdefault'],
    'module: a decorator reads the name it replaces': (('wrapped', 'a', 'bbb'), []),
    'module: a decorator call reads the previous binding': ['factory called previous'],
    'module: the new binding afterwards': 'new',
    'module: a default rebinds a bare decorator name': ['old applied'],
    'module: two decorators': ['eval a', 'eval b', 'default', 'apply b', 'apply a'],
    'module: a wrapping decorator': ['default'],
    'module: the wrapped function is what the name calls': (14, 6, '<lambda>'),
    'module: an async def': ['deco async', 'async default'],
    'module: a generic def': ['deco generic', 'generic default'],
    'block: a decorator call reads the previous binding': ['factory called previous'],
    'block: a def in a loop': ['deco loop 0', 'loop default 0', 'deco loop 1', 'loop default 1'],
    'block: the last def is bound': 'loop default 1',
    'block: a def under global': ['deco global', 'global default'],
    'block: the global is bound': 'global default',
    'function: the decorator before the defaults': ('default', ['deco nested', 'default', 'kwdefault']),
    'function: a default rebinds a bare decorator name': ['old applied'],
    'function: two decorators': ('default', ['eval a', 'eval b', 'default', 'apply b', 'apply a']),
    'function: a decorator reads the name it replaces': (('w', 'bb'), ['default']),
    'function: an async def': ['deco async', 'async default'],
    'function: a generic def': ('generic default', ['deco generic', 'generic default']),
    'function: a constant default': 42,
    'function: an undecorated def': ('default', ['default', 'after the def']),
    'class: a method': ['deco method', 'method default'],
    'class: a def in a class-body block': ['deco class block', 'class block default'],
    'class: the class-body block def is bound': 'class block default',
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

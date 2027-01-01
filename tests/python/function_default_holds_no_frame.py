"""A nested function's defaults do not keep its enclosing frame alive (#3975).

Python evaluates a default once, at the def, and the function keeps the value.
It does not keep what the value was read from: the enclosing function's self
and locals are held only if the body names them.
"""

import gc
import sys
import weakref
from concurrent import futures

RESULTS = {}


def check(name, expected):
    def decorate(function):
        try:
            got = function()
        except BaseException as e:
            got = repr(e)
        RESULTS[name] = (got, expected)
        return function
    return decorate


class Owner:
    attr = 3

    def by_position(self):
        def f(x=self.attr): return x
        return f

    def keyword_only(self):
        def f(*, x=self.attr): return x
        return f

    def both(self):
        def f(a, x=self.attr, *, y=self.attr): return x + y
        return f

    def by_lambda(self):
        return lambda x=self.attr: x

    def keyword_only_lambda(self):
        return lambda *, x=self.attr: x

    def from_a_call(self):
        def f(x=len([self, self])): return x
        return f

    def in_a_generator(self):
        def f(x=self.attr): yield x
        return f

    def names_self(self):
        def f(x=self.attr): return self and x
        return f


def freed(make, *args):
    owner = Owner()
    ref = weakref.ref(owner)
    f = make(owner)
    del owner
    gc.collect()
    return f, ref() is None


for _name in ('by_position', 'keyword_only', 'by_lambda', 'keyword_only_lambda'):
    @check(_name, (3, True))
    def _():
        f, gone = freed(getattr(Owner, _name))
        return f(), gone


@check('both', (6, True))
def _():
    f, gone = freed(Owner.both)
    return f(0), gone


@check('from a call', (2, True))
def _():
    f, gone = freed(Owner.from_a_call)
    return f(), gone


@check('a generator function', ([3], True))
def _():
    f, gone = freed(Owner.in_a_generator)
    return list(f()), gone


@check('a body that names self holds it', (3, False))
def _():
    f, gone = freed(Owner.names_self)
    return f(), gone


@check('a local', (3, True))
def _():
    def make():
        owner = Owner()
        ref = weakref.ref(owner)
        def f(x=owner.attr): return x
        return f, ref
    f, ref = make()
    gc.collect()
    return f(), ref() is None


@check('a weak-reference callback', [[1]])
def _():
    class Pool:
        def __init__(self, log):
            self.log = log

        def watch(self):
            def gone(_, log=self.log):
                log.append([1])
            return weakref.ref(self, gone)
    log = []
    pool = Pool(log)
    ref = pool.watch()
    del pool
    gc.collect()
    return log


@check('an executor is freed and its threads end', (True, [False]))
def _():
    executor = futures.ThreadPoolExecutor(max_workers=2)
    executor.submit(abs, -1).result()
    ref = weakref.ref(executor)
    threads = list(executor._threads)
    del executor
    gc.collect()
    gone = ref() is None
    if not gone:
        ref().shutdown(wait=False)
    for t in threads:
        t.join(5)
    return gone, [t.is_alive() for t in threads]


# What moving the evaluation must leave as it was.

@check('evaluated once, in order', ['a', 'b', 'k', 'a b k'])
def _():
    log = []

    def note(x):
        log.append(x)
        return x

    def f(a=note('a'), b=note('b'), *, k=note('k')):
        return '%s %s %s' % (a, b, k)
    f()
    log.append(f())
    return log


@check('a default that is the parameter\'s own name', (1, 2))
def _():
    missing = 1

    def f(missing=missing): return missing
    g = lambda missing=missing: missing + 1
    return f(), g()


@check('a mutable default is shared', [1, 2])
def _():
    def f(x, acc=[]):
        acc.append(x)
        return acc
    f(1)
    return f(2)


@check('each def has its own', ([1], [2]))
def _():
    def make():
        def f(x, acc=[]):
            acc.append(x)
            return acc
        return f
    return make()(1), make()(2)


@check('a walrus binds in the enclosing scope', (5, 5))
def _():
    def f(x=(n := 5)): return x
    return f(), n


@check('a yield', [1, ('sent', 'sent')])
def _():
    def g():
        def f(x=(yield 1)): return x
        yield f(), f.__defaults__[0]
    it = g()
    return [next(it), it.send('sent')]


@check('__defaults__ and __kwdefaults__', ((1, 2), {'k': 3}, {'k': 8}, 8))
def _():
    one = 1

    def f(a, b=one, c=one + 1, *, j=0, k=one + 2): return c, k
    del f.__kwdefaults__['j']
    out = (f.__defaults__, dict(f.__kwdefaults__))
    f.__kwdefaults__ = {'k': 8}
    return out + (f.__kwdefaults__, f(0, 1, j=0)[1])


@check('keyword-only, none with a default', (None, 4))
def _():
    def f(*, k): return k
    return f.__kwdefaults__, f(k=4)


@check('free variables and defaults', (30, (10,), [20]))
def _():
    free = 20

    def f(x=free - 10): return x + free
    return f(), f.__defaults__, [c.cell_contents for c in f.__closure__]


@check('a lambda\'s free variables and defaults', (30, (10,), [20]))
def _():
    free = 20
    f = lambda x=free - 10: x + free
    return f(), f.__defaults__, [c.cell_contents for c in f.__closure__]


@check('a nested function in a default', (7, 7))
def _():
    seven = 7

    def f(x=lambda y=seven: y): return x()
    g = lambda x=lambda *, y=seven: y: x()
    return f(), g()


@check('many defaults', (0, 29, 435))
def _():
    ns = {}
    names = ', '.join('a%d=base + %d' % (i, i) for i in range(30))
    exec('def outer(base):\n    def f(%s): return a0, a29, %s\n    return f'
         % (names, ' + '.join('a%d' % i for i in range(30))), ns)
    return ns['outer'](0)()


@check('an error in a default', ('f_maker', 2))
def _():
    def f_maker(o):
        def f(a=1,
              b=o.missing): return a
        return f
    try:
        f_maker(None)
    except AttributeError as e:
        tb = e.__traceback__
        while tb.tb_next is not None:
            tb = tb.tb_next
        code = tb.tb_frame.f_code
        return code.co_name, tb.tb_lineno - code.co_firstlineno


def mismatches():
    return ['%s: %r, expected %r' % (name, got, expected)
            for name, (got, expected) in RESULTS.items() if got != expected]


if __name__ == '__main__':
    for _name, (_got, _expected) in RESULTS.items():
        if _got == _expected:
            print('OK', _name)
        else:
            print('FAIL', _name, repr(_got), 'expected', repr(_expected))
    sys.exit(1 if mismatches() else 0)

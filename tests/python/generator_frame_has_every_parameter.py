"""A generator's, coroutine's or async generator's frame has every parameter.

CPython binds every parameter when the call makes the generator, so
``gi_frame.f_locals`` lists them all before the first ``next()``, and the
frame keeps them after.  Grail runs the body as a block, and GemStone keeps
in a block's context only the variables some block reads: a parameter the
body never read was missing from the frame, before the start and after it.
A def's first parameters could also be read with a later one's value,
because the slots were named by position: ``def f(x, y): yield x``
reported ``{'x': 2}``.

test_inspect's test_getgeneratorlocals and test_getasyncgenlocals ask for
exactly this.

Not covered, because Grail still differs:

* a closure's free variables.  CPython lists them in an unstarted frame's
  f_locals too, which test_getcoroutinelocals asks for.
* a parameter named ``_`` or ``self`` in a module function: every frame,
  not only a generator's, leaves it out (#3143).
* the order of a STARTED frame's f_locals, which is not co_varnames order;
  that row compares by name.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import inspect
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def items(d):
    """A frame's f_locals as a list of pairs, in its order."""
    return [[k, v] for k, v in d.items()]


def unstarted(gen):
    return outcome(lambda: items(inspect.getgeneratorlocals(gen)))


# --- generator functions ---------------------------------------------------

def each(lst, a=None):
    b = (1, 2, 3)
    for v in lst:
        if v == 3:
            c = 12
        yield v


r['unused default parameter'] = unstarted(each([1, 2, 3]))
r['unused parameter passed'] = unstarted(each([1, 2, 3], 'x'))


def fixed(x, y):
    yield x


r['fixed arity: each name has its own value'] = unstarted(fixed(1, 2))


def none_read(x, y):
    yield


r['no parameter read'] = unstarted(none_read(1, 2))


def every_kind(p, /, q, *args, k=5, **kws):
    yield p


r['positional-only, *args, keyword-only, **kwargs, in co_varnames order'] = (
    unstarted(every_kind(1, 2, 3, k=6, z=7)))


started = each([1, 2, 3], 'x')
next(started)
r['started: every parameter, then the body locals'] = outcome(
    lambda: sorted(inspect.getgeneratorlocals(started)))
r['started: the unused parameter value'] = outcome(
    lambda: inspect.getgeneratorlocals(started).get('a'))
next(started)
next(started)
r['after the third next, by name'] = outcome(
    lambda: sorted(items(inspect.getgeneratorlocals(started))))


# --- methods ----------------------------------------------------------------

class C:
    def method(self, a, b=2):
        yield

    @classmethod
    def cmethod(cls, a):
        yield

    @staticmethod
    def smethod(a, b):
        yield


obj = C()
r['method: self and the parameters'] = outcome(
    lambda: [[k, v is obj if k == 'self' else v]
             for k, v in inspect.getgeneratorlocals(obj.method(1)).items()])
r['classmethod: cls and the parameter'] = outcome(
    lambda: [[k, v is C if k == 'cls' else v]
             for k, v in inspect.getgeneratorlocals(C.cmethod(1)).items()])
r['staticmethod'] = unstarted(C.smethod(1, 2))


# --- nested defs ------------------------------------------------------------

def outer():
    def inner(a, b=2):
        yield
    return inner(1)


r['nested generator def'] = unstarted(outer())


class D:
    def make(self):
        def inner(a, b):
            yield
        return inner(1, 2)


r['generator def nested in a method'] = unstarted(D().make())


# --- coroutines and async generators ---------------------------------------

async def coro(a, b=2):
    pass


async def coro_fixed(a, b):
    pass


def coro_locals(c):
    try:
        return items(inspect.getcoroutinelocals(c))
    finally:
        c.close()


r['coroutine'] = outcome(lambda: coro_locals(coro(1)))
r['coroutine, fixed arity, empty body'] = outcome(
    lambda: coro_locals(coro_fixed(1, 2)))


async def agen(a, b=2):
    yield


r['async generator'] = outcome(
    lambda: items(inspect.getasyncgenlocals(agen(1))))


# --- a generator expression has only .0 ------------------------------------

r['generator expression'] = outcome(
    lambda: sorted(inspect.getgeneratorlocals(x for x in [1])))


EXPECTED = {
    'after the third next, by name': [['a', 'x'], ['b', (1, 2, 3)], ['c', 12], ['lst', [1, 2, 3]], ['v', 3]],
    'async generator': [['a', 1], ['b', 2]],
    'classmethod: cls and the parameter': [['cls', True], ['a', 1]],
    'coroutine': [['a', 1], ['b', 2]],
    'coroutine, fixed arity, empty body': [['a', 1], ['b', 2]],
    'fixed arity: each name has its own value': [['x', 1], ['y', 2]],
    'generator def nested in a method': [['a', 1], ['b', 2]],
    'generator expression': ['.0'],
    'method: self and the parameters': [['self', True], ['a', 1], ['b', 2]],
    'nested generator def': [['a', 1], ['b', 2]],
    'no parameter read': [['x', 1], ['y', 2]],
    'positional-only, *args, keyword-only, **kwargs, in co_varnames order': [['p', 1], ['q', 2], ['k', 6], ['args', (3,)], ['kws', {'z': 7}]],
    'started: every parameter, then the body locals': ['a', 'b', 'lst', 'v'],
    'started: the unused parameter value': 'x',
    'staticmethod': [['a', 1], ['b', 2]],
    'unused default parameter': [['lst', [1, 2, 3]], ['a', None]],
    'unused parameter passed': [['lst', [1, 2, 3]], ['a', 'x']],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

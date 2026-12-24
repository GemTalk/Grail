"""An unstarted generator's frame lists the closure's free variables.

CPython's function copies its closure into the frame before the call makes
the generator, so ``gi_frame.f_locals`` lists each free variable that is
bound, after the frame's own variables, in co_freevars order.  Grail's
unstarted frame listed only the parameters: the body block captured the
free variables in the enclosing def's context, which only that def's code
names, and missed one the body reads only through a nested def.

test_inspect's test_getcoroutinelocals asks for exactly this.

The frame reads the cell as it is now, so a variable rebound after the
generator was made shows its new value, one not bound yet (or deleted) is
left out, and a write through f_locals sets the cell, which the enclosing
scope then sees.

Not covered, because Grail still differs:

* a def compiled to a method has no closure of its own here, so a method
  that calls ``super()`` does not list ``__class__`` (#3151 is the same gap
  in co_freevars).
* a generator lambda, which has no gi_code (#3154), and a generator
  expression (#3155): neither has a function whose cells name the
  variables.
* a STARTED frame, or any live frame, leaves out a free variable that
  only a nested def reads (#3156).
* the order of a STARTED frame's f_locals, which is not CPython's; those
  rows compare by name.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import inspect
import sys
import types

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def shown(v):
    """v, or its type's name for a value whose repr is an address."""
    if isinstance(v, (int, str, tuple, type(None))):
        return v
    return type(v).__name__


def items(d):
    """A frame's f_locals as a list of pairs, in its order."""
    return [[k, shown(v)] for k, v in d.items()]


def by_name(d):
    return sorted(items(d))


# --- test_inspect's coroutine ----------------------------------------------

def coroutine_case():
    @types.coroutine
    def gencoro():
        yield
    gencoro = gencoro()

    async def func(a=None):
        b = 'spam'
        await gencoro
    coro = func()
    out = {}
    before = inspect.getcoroutinelocals(coro)
    out['unstarted'] = [[k, 'gencoro' if v is gencoro else shown(v)]
                        for k, v in before.items()]
    coro.send(None)
    after = inspect.getcoroutinelocals(coro)
    out['started'] = sorted([k, 'gencoro' if v is gencoro else shown(v)]
                            for k, v in after.items())
    coro.close()
    return out


c = outcome(coroutine_case)
r['coroutine, unstarted: the parameter, then the free variable'] = \
    c['unstarted'] if isinstance(c, dict) else c
r['coroutine, started: by name'] = c['started'] if isinstance(c, dict) else c


# --- generators ------------------------------------------------------------

def make_ordered():
    zz = 1
    aa = 2

    def gen(m, n):
        k = 0
        yield aa + zz + k
    return gen


r['after the parameters, in co_freevars order'] = outcome(
    lambda: items(inspect.getgeneratorlocals(make_ordered()(1, 2))))


def started_ordered():
    g = make_ordered()(1, 2)
    next(g)
    return by_name(inspect.getgeneratorlocals(g))


r['started: parameters, locals and free variables, by name'] = \
    outcome(started_ordered)


def make_grandchild():
    gp = 'GP'

    def mid():
        def gen():
            yield gp
        return gen
    return mid()


r['from two scopes out'] = outcome(
    lambda: items(inspect.getgeneratorlocals(make_grandchild()())))


def make_passthrough():
    x = 1

    def gen():
        def inner():
            return x
        yield inner()
    return gen


r['read only by a nested def'] = outcome(
    lambda: items(inspect.getgeneratorlocals(make_passthrough()())))


def rebound():
    x = 1

    def gen():
        yield x
    g = gen()
    x = 2
    return items(inspect.getgeneratorlocals(g))


r['rebound after the generator was made'] = outcome(rebound)


def not_yet_bound():
    def gen():
        yield z
    g = gen()
    before = items(inspect.getgeneratorlocals(g))
    z = 3
    return [before, items(inspect.getgeneratorlocals(g))]


r['not bound yet, then bound'] = outcome(not_yet_bound)


def deleted():
    x = 1

    def gen():
        yield x
    g = gen()
    del x
    return items(inspect.getgeneratorlocals(g))


r['deleted'] = outcome(deleted)


def write_through():
    x = 1

    def gen():
        yield x

    def peek():
        return x
    g = gen()
    g.gi_frame.f_locals['x'] = 99
    return [items(g.gi_frame.f_locals), peek(), next(g)]


r['a write through f_locals sets the cell'] = outcome(write_through)


def enclosing_parameter(n):
    def gen():
        yield n
    return items(inspect.getgeneratorlocals(gen()))


r["the enclosing function's parameter"] = outcome(
    lambda: enclosing_parameter(4))


class K:
    def m(self):
        k = 1

        def gen(p):
            yield p + k
        return gen(2)


r['generator def nested in a method'] = outcome(
    lambda: items(inspect.getgeneratorlocals(K().m())))


def make_agen():
    w = 'w'

    async def agen(a):
        yield a + w
    return agen


r['async generator'] = outcome(
    lambda: items(inspect.getasyncgenlocals(make_agen()('a'))))


EXPECTED = {
    'a write through f_locals sets the cell': [[['x', 99]], 99, 99],
    'after the parameters, in co_freevars order': [['m', 1], ['n', 2], ['aa', 2], ['zz', 1]],
    'async generator': [['a', 'a'], ['w', 'w']],
    'coroutine, started: by name': [['a', None], ['b', 'spam'], ['gencoro', 'gencoro']],
    'coroutine, unstarted: the parameter, then the free variable': [['a', None], ['gencoro', 'gencoro']],
    'deleted': [],
    'from two scopes out': [['gp', 'GP']],
    'generator def nested in a method': [['p', 2], ['k', 1]],
    'not bound yet, then bound': [[], [['z', 3]]],
    'read only by a nested def': [['x', 1]],
    'rebound after the generator was made': [['x', 2]],
    'started: parameters, locals and free variables, by name': [['aa', 2], ['k', 0], ['m', 1], ['n', 2], ['zz', 1]],
    "the enclosing function's parameter": [['n', 4]],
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

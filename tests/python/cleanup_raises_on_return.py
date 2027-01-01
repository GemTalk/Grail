"""A finally or an __exit__ that raises while a return leaves the try (#3995).

The exception takes the return's place.  Python has left the try by then, so
the finally runs once, and no except or with inside the try sees the exception.
Verified by running this file with CPython.
"""
import asyncio
import traceback

log = []
RESULTS = {}


def boom(what='fin'):
    log.append(what)
    raise KeyError(what)


def check(name, op, expected, steps):
    del log[:]
    try:
        got = op()
    except Exception as e:
        got = (type(e).__name__, e.args, type(e.__context__).__name__)
    got = (got, list(log))
    RESULTS[name] = got == (expected, steps) or ascii(got)


KEY = ('KeyError', ('fin',), 'NoneType')


class CM:
    def __init__(self, name='cm', swallow=False):
        self.name = name
        self.swallow = swallow

    def __enter__(self):
        return self

    def __exit__(self, t, v, tb):
        log.append((self.name, t and t.__name__))
        return self.swallow


class Boom(CM):
    def __exit__(self, t, v, tb):
        log.append(('boom', t and t.__name__))
        raise KeyError('fin')


# ---- the finally runs once
def plain():
    try:
        return 1
    finally:
        boom()


def in_a_loop():
    for i in range(3):
        try:
            return i
        finally:
            boom()


def breaks():
    for i in range(3):
        try:
            break
        finally:
            boom()


def continues():
    for i in range(3):
        try:
            continue
        finally:
            boom()


def from_an_inner_loop():
    try:
        for i in range(3):
            for j in [5, 6]:
                return i, j
    finally:
        boom()


def module_style_lambda():
    return [plain_or(x) for x in (0, 1)]


def plain_or(x):
    try:
        return x
    finally:
        if x:
            boom()


check('return', plain, KEY, ['fin'])
check('return in a loop', in_a_loop, KEY, ['fin'])
check('break', breaks, KEY, ['fin'])
check('continue', continues, KEY, ['fin'])
check('return from an inner loop', from_an_inner_loop, KEY, ['fin'])
check('return in a called function', module_style_lambda, KEY, ['fin'])


# ---- nothing inside the try sees the exception
def own_except():
    try:
        return 1
    except KeyError:
        return 'its own except'
    finally:
        boom()


def own_bare_except():
    try:
        return 1
    except:
        return 'its own except'
    finally:
        boom()


def inner_except():
    try:
        try:
            return 1
        except KeyError:
            return 'inner except'
    finally:
        boom()


def inner_finally():
    try:
        try:
            return 1
        finally:
            log.append('inner')
    finally:
        boom()


def inner_with():
    try:
        with CM():
            return 1
    finally:
        boom()


def inner_with_that_swallows():
    try:
        with CM(swallow=True):
            return 1
    finally:
        boom()


check('own except', own_except, KEY, ['fin'])
check('own bare except', own_bare_except, KEY, ['fin'])
check('inner except', inner_except, KEY, ['fin'])
check('inner finally', inner_finally, KEY, ['inner', 'fin'])
check('inner with', inner_with, KEY, [('cm', None), 'fin'])
check('inner with that swallows', inner_with_that_swallows, KEY, [('cm', None), 'fin'])


# ---- what is outside does
def outer_except():
    try:
        try:
            return 1
        finally:
            boom()
    except KeyError as e:
        return 'caught', e.args


def outer_finally():
    try:
        try:
            return 1
        finally:
            boom()
    finally:
        log.append('outer')


def goes_on_after():
    for i in range(2):
        try:
            try:
                return i
            finally:
                boom()
        except KeyError:
            log.append(i)
    return 'after'


def both_raise():
    try:
        try:
            return 1
        finally:
            boom('one')
    finally:
        boom('two')


check('outer except', outer_except, ('caught', ('fin',)), ['fin'])
check('outer finally', outer_finally, KEY, ['fin', 'outer'])
check('goes on after', goes_on_after, 'after', ['fin', 0, 'fin', 1])
check('both raise', both_raise, ('KeyError', ('two',), 'KeyError'), ['one', 'two'])


# ---- a finally that does not raise, and one that returns
def quiet():
    try:
        with CM():
            try:
                return 1
            finally:
                log.append('a')
    finally:
        log.append('b')


def finally_catches_its_own():
    try:
        return 1
    finally:
        try:
            boom()
        except KeyError:
            log.append('caught')


check('quiet', quiet, 1, ['a', ('cm', None), 'b'])
check('a finally that catches its own', finally_catches_its_own, 1, ['fin', 'caught'])


# ---- with
def with_return():
    with Boom():
        return 1


def with_break():
    for i in range(3):
        with Boom():
            break


def with_over_with():
    with Boom():
        with CM(swallow=True):
            return 1


def with_over_except():
    with Boom():
        try:
            return 1
        except KeyError:
            return 'inner except'


def with_three():
    with CM('a'), Boom(), CM('c'):
        return 1


def with_swallowed_outside():
    with CM('a', swallow=True), Boom():
        return 1
    return 'after'


check('with', with_return, KEY, [('boom', None)])
check('with and break', with_break, KEY, [('boom', None)])
check('with over with', with_over_with, KEY, [('cm', None), ('boom', None)])
check('with over except', with_over_except, KEY, [('boom', None)])
check('with of three', with_three, KEY, [('c', None), ('boom', None), ('a', 'KeyError')])
check('with swallowed outside', with_swallowed_outside, 'after', [('boom', None), ('a', 'KeyError')])


# ---- generators and coroutines
def gen():
    try:
        yield 1
        return 2
    except KeyError:
        yield 'its own except'
    finally:
        boom()


def gen_closed():
    g = gen()
    next(g)
    g.close()


async def coro():
    class A:
        async def __aenter__(self):
            return self

        async def __aexit__(self, t, v, tb):
            log.append(('aexit', t and t.__name__))
            await asyncio.sleep(0)
            raise KeyError('fin')
    async with A():
        try:
            return 1
        except KeyError:
            return 'inner except'


check('generator', lambda: list(gen()), KEY, ['fin'])
check('generator closed', gen_closed, ('KeyError', ('fin',), 'GeneratorExit'), ['fin'])
check('async with', lambda: asyncio.run(coro()), KEY, [('aexit', None)])


# ---- the exception itself
def same_object():
    error = KeyError('mine')

    def f():
        try:
            return 1
        finally:
            raise error
    try:
        f()
    except KeyError as e:
        return e is error


def frames_of(f):
    try:
        f()
    except KeyError as e:
        return [(x.name, x.line) for x in traceback.extract_tb(e.__traceback__)[1:]]


check('same object', same_object, True, [])
check('traceback', lambda: frames_of(plain),
      [('plain', 'boom()'), ('boom', 'raise KeyError(what)')], ['fin'])
check('traceback through an outer finally', lambda: frames_of(outer_finally),
      [('outer_finally', 'boom()'), ('boom', 'raise KeyError(what)')], ['fin', 'outer'])
# Without the lines: text-built code names the return's for the with (#2385).
check('traceback of with', lambda: [name for name, line in frames_of(with_return)],
      ['with_return', '__exit__'], [('boom', None)])


def many():
    n = 0
    for _ in range(2000):
        try:
            inner_finally()
        except KeyError:
            n += 1
    del log[:]
    return n


check('two thousand times', many, 2000, [])


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for _name, _got in RESULTS.items():
        print('OK' if _got is True else 'FAIL', _name, '' if _got is True else _got)

"""An exception that is caught and re-raised, again and again, on its way out.

Each except clause adds the frames the exception has left since the one before,
and only those: in recursive functions (#3657), where every frame has the same
name, and without going over the earlier ones again (#3659).
"""
import time

LOG = []


def frames(e):
    """(function, its n, the line's source text) for every traceback entry."""
    out = []
    tb = e.__traceback__
    while tb is not None:
        frame = tb.tb_frame
        name = frame.f_code.co_name
        n = frame.f_locals.get('n') if name in RECURSIVE else '-'
        out.append((name, n, LINES[tb.tb_lineno - 1].strip()))
        tb = tb.tb_next
    return out


def short(e):
    return [(name, line) for name, n, line in frames(e)]


def callers(e):
    """Whether each frame's caller is the frame before it."""
    out = []
    tb = e.__traceback__
    while tb.tb_next is not None:
        out.append(tb.tb_next.tb_frame.f_back is tb.tb_frame)
        tb = tb.tb_next
    return out


def log(e):
    LOG.append([(name, line if n == '-' else n) for name, n, line in frames(e)])


def run(f, *args, how=frames):
    """What the except clauses on the way logged, and the last traceback."""
    del LOG[:]
    try:
        f(*args)
    except KeyError as e:
        return list(LOG), how(e)[1:]


def bare(n):
    try:
        if n:
            bare(n - 1)
        else:
            raise KeyError
    except KeyError as e:
        log(e)
        raise


def quiet(n):
    try:
        if n:
            quiet(n - 1)
        else:
            raise KeyError
    except KeyError:
        raise


def twice(n):
    try:
        try:
            if n:
                twice(n - 1)
            else:
                raise KeyError
        except KeyError as e:
            log(e)
            raise
    except KeyError as e:
        log(e)
        raise


def thrice(n):
    try:
        try:
            try:
                raise KeyError
            except KeyError:
                raise
        except KeyError:
            raise
    except KeyError as e:
        log(e)
        raise


def mixed(n):
    """Only every other call catches it."""
    if n % 2:
        mixed(n - 1)
    try:
        if n:
            mixed(n - 1)
        else:
            raise KeyError
    except KeyError as e:
        log(e)
        raise


def even(n):
    try:
        if n:
            odd(n - 1)
        else:
            raise KeyError
    except KeyError as e:
        log(e)
        raise


def odd(n):
    even(n - 1)


def gen(n):
    try:
        if n:
            yield from gen(n - 1)
        else:
            raise KeyError
    except KeyError as e:
        log(e)
        raise


def loop(n):
    try:
        if n:
            for x in loop(n - 1):
                yield x
        else:
            raise KeyError
    except KeyError as e:
        log(e)
        raise


def lister(n, value):
    for v in value:
        try:
            yield 1
            if isinstance(v, list):
                chunks = lister(n + 1, v)
            else:
                chunks = top(n + 1, v)
            yield from chunks
        except BaseException as e:
            log(e)
            raise


def top(n, value):
    if isinstance(value, list):
        yield from lister(n, value)
    else:
        raise KeyError


async def agen(n):
    try:
        if n:
            async for x in agen(n - 1):
                yield x
        else:
            raise KeyError
    except KeyError as e:
        log(e)
        raise


async def coro(n):
    try:
        if n:
            await coro(n - 1)
        else:
            raise KeyError
    except KeyError as e:
        log(e)
        raise


async def each(n):
    async for x in agen(n):
        pass


def drive(aw):
    aw.send(None)


def in_a_generator():
    """Caught and let go inside a generator, then outside it."""
    def g():
        try:
            bare(1)
        except KeyError as e:
            LOG.append('g')
            raise
        yield
    for x in g():
        pass


def closures():
    def inner(n):
        try:
            if n:
                inner(n - 1)
            else:
                raise KeyError
        except KeyError:
            raise
    inner(2)


def steps():
    """How much longer four times the depth takes: near 4, not near 16."""
    def one(n):
        try:
            if n:
                yield from other(n - 1)
            else:
                raise KeyError
        except KeyError:
            raise

    def other(n):
        try:
            yield from one(n - 1)
        except KeyError:
            raise

    def once(n):
        start = time.perf_counter()
        try:
            next(one(n))
        except KeyError:
            return time.perf_counter() - start
    best = [min(times) for times in
            zip(*[(once(100), once(400)) for i in range(5)])]
    return best[1] < 9 * best[0] or best


# The functions whose frames are told apart by their n.
RECURSIVE = ('bare', 'quiet', 'twice', 'thrice', 'mixed', 'even', 'odd')
with open(__file__) as f:
    LINES = f.read().split('\n')
CHECKS = [
    ('bare raise', lambda: run(bare, 3),
     ([[('bare', 0)], [('bare', 1), ('bare', 0)],
       [('bare', 2), ('bare', 1), ('bare', 0)],
       [('bare', 3), ('bare', 2), ('bare', 1), ('bare', 0)]],
      [('bare', 3, 'bare(n - 1)'), ('bare', 2, 'bare(n - 1)'),
       ('bare', 1, 'bare(n - 1)'), ('bare', 0, 'raise KeyError')])),
    ('nothing logged', lambda: run(quiet, 2),
     ([],
      [('quiet', 2, 'quiet(n - 1)'), ('quiet', 1, 'quiet(n - 1)'),
       ('quiet', 0, 'raise KeyError')])),
    ('two tries', lambda: run(twice, 1),
     ([[('twice', 0)], [('twice', 0)], [('twice', 1), ('twice', 0)],
       [('twice', 1), ('twice', 0)]],
      [('twice', 1, 'twice(n - 1)'), ('twice', 0, 'raise KeyError')])),
    ('three tries', lambda: run(thrice, 0),
     ([[('thrice', 0)]], [('thrice', 0, 'raise KeyError')])),
    ('some do not catch', lambda: run(mixed, 3),
     ([[('mixed', 0)], [('mixed', 2), ('mixed', 1), ('mixed', 0)]],
      [('mixed', 3, 'mixed(n - 1)'), ('mixed', 2, 'mixed(n - 1)'),
       ('mixed', 1, 'mixed(n - 1)'), ('mixed', 0, 'raise KeyError')])),
    ('through another function', lambda: run(even, 4),
     ([[('even', 0)], [('even', 2), ('odd', 1), ('even', 0)],
       [('even', 4), ('odd', 3), ('even', 2), ('odd', 1), ('even', 0)]],
      [('even', 4, 'odd(n - 1)'), ('odd', 3, 'even(n - 1)'),
       ('even', 2, 'odd(n - 1)'), ('odd', 1, 'even(n - 1)'),
       ('even', 0, 'raise KeyError')])),
    ('generators', lambda: run(list, gen(2)),
     ([[('gen', 'raise KeyError')],
       [('gen', 'yield from gen(n - 1)'), ('gen', 'raise KeyError')],
       [('gen', 'yield from gen(n - 1)'), ('gen', 'yield from gen(n - 1)'),
        ('gen', 'raise KeyError')]],
      [('gen', '-', 'yield from gen(n - 1)'),
       ('gen', '-', 'yield from gen(n - 1)'),
       ('gen', '-', 'raise KeyError')])),
    ('for loops', lambda: run(list, loop(2)),
     ([[('loop', 'raise KeyError')],
       [('loop', 'for x in loop(n - 1):'), ('loop', 'raise KeyError')],
       [('loop', 'for x in loop(n - 1):'), ('loop', 'for x in loop(n - 1):'),
        ('loop', 'raise KeyError')]],
      [('loop', '-', 'for x in loop(n - 1):'),
       ('loop', '-', 'for x in loop(n - 1):'),
       ('loop', '-', 'raise KeyError')])),
    ('two generator functions', lambda: run(list, top(0, [[5]])),
     ([[('lister', 'yield from chunks'), ('top', 'raise KeyError')],
       [('lister', 'yield from chunks'), ('lister', 'yield from chunks'),
        ('top', 'raise KeyError')]],
      [('top', '-', 'yield from lister(n, value)'),
       ('lister', '-', 'yield from chunks'),
       ('lister', '-', 'yield from chunks'),
       ('top', '-', 'raise KeyError')])),
    ('async generators', lambda: run(drive, each(2)),
     ([[('agen', 'raise KeyError')],
       [('agen', 'async for x in agen(n - 1):'), ('agen', 'raise KeyError')],
       [('agen', 'async for x in agen(n - 1):'),
        ('agen', 'async for x in agen(n - 1):'),
        ('agen', 'raise KeyError')]],
      [('drive', '-', 'aw.send(None)'),
       ('each', '-', 'async for x in agen(n):'),
       ('agen', '-', 'async for x in agen(n - 1):'),
       ('agen', '-', 'async for x in agen(n - 1):'),
       ('agen', '-', 'raise KeyError')])),
    ('coroutines', lambda: run(drive, coro(2)),
     ([[('coro', 'raise KeyError')],
       [('coro', 'await coro(n - 1)'), ('coro', 'raise KeyError')],
       [('coro', 'await coro(n - 1)'), ('coro', 'await coro(n - 1)'),
        ('coro', 'raise KeyError')]],
      [('drive', '-', 'aw.send(None)'), ('coro', '-', 'await coro(n - 1)'),
       ('coro', '-', 'await coro(n - 1)'), ('coro', '-', 'raise KeyError')])),
    ('generator over functions', lambda: run(in_a_generator),
     ([[('bare', 0)], [('bare', 1), ('bare', 0)], 'g'],
      [('in_a_generator', '-', 'for x in g():'), ('g', '-', 'bare(1)'),
       ('bare', 1, 'bare(n - 1)'), ('bare', 0, 'raise KeyError')])),
    ('closures', lambda: run(closures, how=short),
     ([],
      [('closures', 'inner(2)'), ('inner', 'inner(n - 1)'),
       ('inner', 'inner(n - 1)'), ('inner', 'raise KeyError')])),
    ('callers', lambda: run(bare, 3, how=callers)[1],
     [True, True, True]),
    ('steps', lambda: steps(),
     True),
]


RESULTS = {}
for _label, _f, _want in CHECKS:
    try:
        _got = _f()
    except BaseException as _e:
        _got = type(_e).__name__, str(_e)
    RESULTS[_label] = _got == _want or 'got: %s want: %r' % (repr(_got)[:600], _want)


def mismatches():
    return [label + ' ' + got for label, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for label, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', label, '' if got is True else got)

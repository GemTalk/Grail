"""A raise in an except clause of a recursive function (#3684).

Its traceback starts at the raise.  The frames of the exception being handled
are not on it, though they are calls of the same function.
"""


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


def run(f, *args):
    """The frames of what f raises, and of each exception behind it."""
    try:
        f(*args)
    except Exception as e:
        out = [frames(e)[1:]]
        while e.__context__ is not None:
            e = e.__context__
            out.append(frames(e))
        return out


def new(n):
    if not n:
        raise KeyError
    try:
        new(n - 1)
    except KeyError:
        raise ValueError(n)


def chained(n):
    try:
        if not n:
            raise KeyError
        chained(n - 1)
    except Exception as e:
        raise ValueError(n) from e


def same(n):
    try:
        if n:
            same(n - 1)
        else:
            raise KeyError
    except KeyError as e:
        raise e


def fail(n):
    raise ValueError(n)


def called(n):
    if not n:
        raise KeyError
    try:
        called(n - 1)
    except KeyError:
        fail(n)


def again(n):
    """The clause calls the function once more."""
    if n > 2:
        raise ValueError(n)
    try:
        1 // 0
    except ZeroDivisionError:
        again(n + 1)


def inner_try(n):
    if not n:
        raise KeyError
    try:
        inner_try(n - 1)
    except KeyError:
        try:
            inner_try(n - 1)
        except KeyError:
            raise ValueError(n)


def in_finally(n):
    if not n:
        raise KeyError
    try:
        in_finally(n - 1)
    finally:
        raise ValueError(n)


def no_names():
    """Neither the clause nor the try body closes over anything."""
    global COUNT
    COUNT -= 1
    if COUNT < 0:
        raise KeyError
    try:
        no_names()
    except KeyError:
        raise ValueError


def count():
    global COUNT
    COUNT = 1
    no_names()


class Exits:
    def __enter__(self):
        pass

    def __exit__(self, kind, value, tb):
        raise ValueError('exit')


def managed(n):
    if not n:
        raise KeyError
    with Exits():
        managed(n - 1)


def gen(n):
    if not n:
        raise KeyError
    try:
        yield from gen(n - 1)
    except KeyError:
        raise ValueError(n)


def drive(aw):
    aw.send(None)


async def coro(n):
    if not n:
        raise KeyError
    try:
        await coro(n - 1)
    except KeyError:
        raise ValueError(n)


def closure():
    def inner(n):
        if not n:
            raise KeyError
        try:
            inner(n - 1)
        except KeyError:
            raise ValueError(n)
    inner(2)


class Tree:
    def walk(self, n):
        if not n:
            raise KeyError
        try:
            self.walk(n - 1)
        except KeyError:
            raise ValueError(n)


RECURSIVE = ('new', 'chained', 'same', 'called', 'again', 'inner_try')
with open(__file__) as f:
    LINES = f.read().split('\n')
CHECKS = [
    ('one call', lambda: run(new, 1),
     [[('new', 1, 'raise ValueError(n)')],
      [('new', 1, 'new(n - 1)'), ('new', 0, 'raise KeyError')]]),
    ('two calls', lambda: run(new, 2),
     [[('new', 2, 'new(n - 1)'), ('new', 1, 'raise ValueError(n)')],
      [('new', 1, 'new(n - 1)'), ('new', 0, 'raise KeyError')]]),
    ('from', lambda: run(chained, 2),
     [[('chained', 2, 'raise ValueError(n) from e')],
      [('chained', 2, 'chained(n - 1)'),
       ('chained', 1, 'raise ValueError(n) from e')],
      [('chained', 1, 'chained(n - 1)'),
       ('chained', 0, 'raise ValueError(n) from e')],
      [('chained', 0, 'raise KeyError')]]),
    ('the same exception', lambda: run(same, 2),
     [[('same', 2, 'raise e'), ('same', 2, 'same(n - 1)'),
       ('same', 1, 'raise e'), ('same', 1, 'same(n - 1)'),
       ('same', 0, 'raise e'), ('same', 0, 'raise KeyError')]]),
    ('in a call', lambda: run(called, 2),
     [[('called', 2, 'called(n - 1)'), ('called', 1, 'fail(n)'),
       ('fail', '-', 'raise ValueError(n)')],
      [('called', 1, 'called(n - 1)'), ('called', 0, 'raise KeyError')]]),
    ('the clause recurses', lambda: run(again, 0),
     [[('again', 0, 'again(n + 1)'), ('again', 1, 'again(n + 1)'),
       ('again', 2, 'again(n + 1)'), ('again', 3, 'raise ValueError(n)')],
      [('again', 2, '1 // 0')], [('again', 1, '1 // 0')],
      [('again', 0, '1 // 0')]]),
    ('two tries', lambda: run(inner_try, 1),
     [[('inner_try', 1, 'raise ValueError(n)')],
      [('inner_try', 1, 'inner_try(n - 1)'),
       ('inner_try', 0, 'raise KeyError')],
      [('inner_try', 1, 'inner_try(n - 1)'),
       ('inner_try', 0, 'raise KeyError')]]),
    ('finally', lambda: run(in_finally, 1)[:1],
     [[('in_finally', '-', 'raise ValueError(n)')]]),
    ('no names', lambda: run(count),
     [[('count', '-', 'no_names()'), ('no_names', '-', 'raise ValueError')],
      [('no_names', '-', 'no_names()'), ('no_names', '-', 'raise KeyError')]]),
    ('with', lambda: [[name for name, n, line in tb] for tb in run(managed, 1)],
     [['managed', '__exit__'], ['managed', 'managed']]),
    ('generator', lambda: run(list, gen(2)),
     [[('gen', '-', 'yield from gen(n - 1)'),
       ('gen', '-', 'raise ValueError(n)')],
      [('gen', '-', 'yield from gen(n - 1)'),
       ('gen', '-', 'raise KeyError')]]),
    ('coroutine', lambda: run(drive, coro(2)),
     [[('drive', '-', 'aw.send(None)'), ('coro', '-', 'await coro(n - 1)'),
       ('coro', '-', 'raise ValueError(n)')],
      [('coro', '-', 'await coro(n - 1)'), ('coro', '-', 'raise KeyError')]]),
    ('closure', lambda: run(closure),
     [[('closure', '-', 'inner(2)'), ('inner', '-', 'inner(n - 1)'),
       ('inner', '-', 'raise ValueError(n)')],
      [('inner', '-', 'inner(n - 1)'), ('inner', '-', 'raise KeyError')]]),
    ('method', lambda: run(Tree().walk, 2),
     [[('walk', '-', 'self.walk(n - 1)'),
       ('walk', '-', 'raise ValueError(n)')],
      [('walk', '-', 'self.walk(n - 1)'), ('walk', '-', 'raise KeyError')]]),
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

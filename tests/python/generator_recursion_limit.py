"""Endless recursion through generators raises RecursionError (#3452).

Each generator runs on a stack of its own in Grail, so the stack-depth limit
never saw such a recursion, and it ran until the session was out of memory.
"""
import json
import sys


def message(f, *args):
    try:
        return f(*args)
    except BaseException as e:
        return type(e).__name__, str(e)


OVER = ('RecursionError', 'maximum recursion depth exceeded')


def delegating(n):
    yield from delegating(n + 1)


def looping(n):
    for x in looping(n + 1):
        yield x


def by_next(n):
    yield next(by_next(n + 1))


def by_list(n):
    yield list(by_list(n + 1))


def by_expression(n):
    return sum(by_expression(n + 1) for _ in (1,))


def ping(n):
    yield from pong(n + 1)


def pong(n):
    for x in ping(n + 1):
        yield x


class Tree:
    """A node that is its own child."""

    def __iter__(self):
        yield 0
        yield from self.walk()

    def walk(self):
        for x in self:
            if x:
                yield x
        yield 1


async def awaiting(n):
    await awaiting(n + 1)


async def agen(n):
    async for x in agen(n + 1):
        yield x


async def over_agen():
    async for x in agen(0):
        pass


def walk_all(depth):
    """depth nested generators, each yielding on the way in and on the way out."""
    yield depth
    if depth > 1:
        yield from walk_all(depth - 1)
    yield -depth


def deep_enough():
    """900 nested generators are within the limit."""
    got = list(walk_all(900))
    return len(got), got[0], got[899], got[900], got[-1], sum(got)


def twice():
    """The limit is on what is nested now, so nothing is left after an error."""
    return message(next, delegating(0)), message(next, delegating(0)), deep_enough()


def many():
    """Generators that are not nested do not count."""
    return sum(next(walk_all(1)) for _ in range(3000))


def many_open():
    """Nor do suspended ones."""
    held = [walk_all(1) for _ in range(1500)]
    return sum(map(next, held)) + sum(map(next, held))


def unwinding():
    """Every generator that ran sees the error, and its finally runs."""
    log = []

    def g(n):
        try:
            yield from g(n + 1)
        except RecursionError:
            log.append(n)
            raise
        finally:
            log.append(-n)
    result = message(next, g(1))
    return result, len(log) > 500, log[-2:], log == [
        s * n for n in range(len(log) // 2, 0, -1) for s in (1, -1)]


def recovers():
    """An except clause part of the way out ends the error."""
    def g(n):
        if n == 50:
            try:
                yield from g(n + 1)
            except RecursionError:
                yield 'recovered'
        else:
            yield from g(n + 1)
    return list(g(0))


def refused():
    """The innermost generator is finished."""
    ran, made = [], []

    def g(n):
        ran.append(n)
        made.append(g(n + 1))
        yield from made[-1]
    result = message(next, g(0))
    last = made[-1]
    return (result, len(ran) - len(made) in (0, 1), last.gi_frame, last.gi_running,
            message(next, last), message(last.send, None), last.close())


def moved():
    """What counts is the depth a generator is resumed at, not where it began."""
    box = []

    def child(n):
        yield n
        if n:
            yield from child(n - 1)

    def late():
        yield 'started'
        yield from child(600)

    def start_deep(n):
        if n:
            yield from start_deep(n - 1)
        else:
            box.append(late())
            yield next(box[0])
    first = list(start_deep(600))
    rest = list(box[0])
    return first, len(rest), rest[0], rest[-1]


def json_endless():
    class Endless(json.JSONEncoder):
        def default(self, o):
            return [o]
    encoder = Endless(check_circular=False)
    make = json.encoder._make_iterencode(
        None, encoder.default, json.encoder.py_encode_basestring_ascii, None,
        float.__repr__, ': ', ', ', False, False, False)
    return message(lambda: ''.join(make(object(), 0)))[0]


CHECKS = [
    ('yield from', lambda: message(next, delegating(0)), OVER),
    ('for', lambda: message(next, looping(0)), OVER),
    ('for loop over one', lambda: message(list, looping(0)), OVER),
    ('next', lambda: message(next, by_next(0)), OVER),
    ('list', lambda: message(next, by_list(0)), OVER),
    ('generator expression', lambda: message(by_expression, 0)[0], OVER[0]),
    ('mutual', lambda: message(next, ping(0)), OVER),
    ('iterator class', lambda: message(list, Tree())[0], OVER[0]),
    ('await', lambda: message(awaiting(0).send, None), OVER),
    ('async for', lambda: message(over_agen().send, None), OVER),
    ('deep enough', deep_enough, (1800, 900, 1, -1, -900, 0)),
    ('twice', twice, (OVER, OVER, (1800, 900, 1, -1, -900, 0))),
    ('many', many, 3000),
    ('many open', many_open, 0),
    ('unwinding', unwinding, (OVER, True, [1, -1], True)),
    ('recovers', recovers, ['recovered']),
    ('refused', refused, (OVER, True, None, False, ('StopIteration', ''),
                          ('StopIteration', ''), None)),
    ('moved', moved, (['started'], 601, 600, 0)),
    ('json', json_endless, 'RecursionError'),
    ('the limit', sys.getrecursionlimit, 1000),
]


RESULTS = {}
for _label, _f, _want in CHECKS:
    _got = message(_f)
    RESULTS[_label] = _got == _want or 'got: %s want: %r' % (repr(_got)[:300], _want)


def mismatches():
    return [label + ' ' + got for label, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for label, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', label, '' if got is True else got)

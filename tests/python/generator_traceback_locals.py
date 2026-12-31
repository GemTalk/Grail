"""The variables in a generator's frames on a traceback (#3686).

Coroutines and async generators, functions a generator called, and exceptions
caught inside the generator are the same.
"""


def shown(f, *args):
    """(function, its n and local) for every frame below the caller's."""
    try:
        f(*args)
    except Exception as e:
        return entries(e.__traceback__.tb_next)


def entries(tb):
    out = []
    while tb is not None:
        frame = tb.tb_frame
        seen = frame.f_locals
        out.append((frame.f_code.co_name, seen.get('n', 'missing'),
                    seen.get('local', 'missing')))
        tb = tb.tb_next
    return out


def nested(n):
    local = n * 10
    if n:
        yield from nested(n - 1)
    else:
        raise KeyError


def reraises(n):
    local = n * 10
    try:
        if n:
            yield from reraises(n - 1)
        else:
            raise KeyError
    except KeyError:
        raise


def fails(n):
    local = n * 10
    raise KeyError


def calls(n):
    local = n * 10
    yield n
    fails(n + 1)


def middle(n):
    local = n * 10
    fails(n + 1)


def calls_two(n):
    local = n * 10
    yield n
    middle(n + 1)


def in_a_finally(n):
    local = 'before'
    try:
        yield n
        middle(n + 1)
    finally:
        local = 'after'


def in_a_loop(n):
    for local in range(3):
        yield local
        if local:
            raise KeyError


def unused(n):
    local = 5
    yield 1
    raise KeyError


def consumer(n):
    local = n * 10
    for i in calls(n + 1):
        pass


def catches(n):
    local = n * 10
    try:
        yield n
        middle(n + 1)
    except KeyError as e:
        yield entries(e.__traceback__)


async def coro(n):
    local = n * 10
    if n:
        await coro(n - 1)
    else:
        raise KeyError


def drive(n):
    local = n * 10
    coro(n).send(None)


async def agen(n):
    local = n * 10
    yield n
    fails(n + 1)


async def reads(n):
    local = n * 10
    async for i in agen(n + 1):
        pass


def drive_agen(n):
    local = n * 10
    reads(n + 1).send(None)


def expression(n):
    local = n * 10
    return list(fails(n + 1) for i in range(3))


def thrown(n):
    local = n * 10
    g = waits(n + 1)
    next(g)
    g.throw(KeyError())


def waits(n):
    local = n * 10
    yield n


class Tree:
    def walk(self, n):
        local = n * 10
        if n:
            yield from self.walk(n - 1)
        else:
            raise KeyError


def with_self():
    try:
        list(Tree().walk(1))
    except KeyError as e:
        tb = e.__traceback__.tb_next
        return [type(t.tb_frame.f_locals.get('self')).__name__
                for t in (tb, tb.tb_next)]


def closure(n):
    local = n * 10

    def inner(n):
        local = n * 10
        yield n
        raise KeyError
    list(inner(n + 1))


def cleared():
    try:
        list(nested(1))
    except KeyError as e:
        frame = e.__traceback__.tb_next.tb_frame
        before = frame.f_locals.get('n')
        frame.clear()
        return before, dict(frame.f_locals)


def interleaved(n):
    local = n * 10
    try:
        list(in_a_finally(n + 1))
    finally:
        pass


CHECKS = [
    ('nested', lambda: shown(list, nested(2)),
     [('nested', 2, 20), ('nested', 1, 10), ('nested', 0, 0)]),
    ('reraises', lambda: shown(list, reraises(2)),
     [('reraises', 2, 20), ('reraises', 1, 10), ('reraises', 0, 0)]),
    ('calls', lambda: shown(list, calls(1)),
     [('calls', 1, 10), ('fails', 2, 20)]),
    ('calls two', lambda: shown(list, calls_two(1)),
     [('calls_two', 1, 10), ('middle', 2, 20), ('fails', 3, 30)]),
    ('in a finally', lambda: shown(list, in_a_finally(1)),
     [('in_a_finally', 1, 'after'), ('middle', 2, 20), ('fails', 3, 30)]),
    ('in a loop', lambda: shown(list, in_a_loop(1)), [('in_a_loop', 1, 1)]),
    ('unused', lambda: shown(list, unused(1)), [('unused', 1, 5)]),
    ('consumer', lambda: shown(consumer, 1),
     [('consumer', 1, 10), ('calls', 2, 20), ('fails', 3, 30)]),
    ('caught inside', lambda: list(catches(1))[1],
     [('catches', 1, 10), ('middle', 2, 20), ('fails', 3, 30)]),
    ('coroutine', lambda: shown(drive, 1),
     [('drive', 1, 10), ('coro', 1, 10), ('coro', 0, 0)]),
    ('async generator', lambda: shown(drive_agen, 1),
     [('drive_agen', 1, 10), ('reads', 2, 20), ('agen', 3, 30),
      ('fails', 4, 40)]),
    ('expression', lambda: shown(expression, 1),
     [('expression', 1, 10), ('<genexpr>', 1, 'missing'), ('fails', 2, 20)]),
    ('thrown', lambda: shown(thrown, 1),
     [('thrown', 1, 10), ('waits', 2, 20)]),
    ('self', with_self, ['Tree', 'Tree']),
    ('closure', lambda: shown(closure, 1),
     [('closure', 1, 10), ('inner', 2, 20)]),
    ('cleared', cleared, (1, {})),
    ('interleaved', lambda: shown(interleaved, 1),
     [('interleaved', 1, 10), ('in_a_finally', 2, 'after'),
      ('middle', 3, 30), ('fails', 4, 40)]),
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

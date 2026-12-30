"""A StopIteration that leaves a generator keeps its traceback (#3649).

It becomes the __cause__ of 'generator raised StopIteration', and says there
where it was raised.
"""
import contextlib
import traceback


def frames(e):
    if e.__traceback__ is None:
        return None
    return [(f.name, f.line) for f in traceback.extract_tb(e.__traceback__)]


def names(e):
    return [name for name, line in frames(e) or [('no traceback', '')]]


def caught(f, *args):
    """The RuntimeError f raises, the frames of its cause, and its own."""
    try:
        f(*args)
    except RuntimeError as e:
        c = e.__cause__
        return (str(e), type(c).__name__, frames(c), c is e.__context__,
                e.__suppress_context__, names(e)[1:])
    return 'no RuntimeError'


def stop(kind=StopIteration):
    raise kind('x')


def calling():
    yield 1
    stop()


def bare():
    yield 1
    raise StopIteration


def at_once():
    raise StopIteration(3)
    yield


def exhausted():
    yield 1
    yield next(iter(()))


def outer():
    yield 0
    yield from calling()


def passes_on():
    try:
        yield from outer()
    except RuntimeError as e:
        raise


def reraised():
    try:
        stop()
    except StopIteration:
        raise
    yield


def reraised_below():
    def below():
        try:
            stop()
        except StopIteration:
            raise
    below()
    yield


def in_finally():
    try:
        stop()
    finally:
        len('')
    yield


async def coro():
    stop()


async def agen_stop():
    yield 1
    stop()


async def agen_async():
    yield 1
    stop(StopAsyncIteration)


def drive(aw):
    try:
        aw.send(None)
    except StopIteration as e:
        return e.value


async def read(agen):
    return [x async for x in agen]


def thrown():
    """An exception thrown in keeps its own frames, under the generator's."""
    def g():
        yield 1
    it = g()
    next(it)
    try:
        stop()
    except StopIteration as e:
        before = names(e)
        try:
            it.throw(e)
        except RuntimeError as r:
            return before, r.__cause__ is e, names(e)


def managed():
    @contextlib.contextmanager
    def cm():
        yield
    try:
        with cm():
            stop()
    except StopIteration as e:
        return names(e)[0], names(e)[-1], e.args


def nested():
    def inner(n):
        if n:
            yield from inner(n - 1)
        stop()
    return caught(list, inner(2))[2:3]


def again():
    """The cause can be raised once more, and its frames grow."""
    try:
        list(calling())
    except RuntimeError as e:
        cause = e.__cause__
    try:
        raise cause
    except StopIteration as e:
        return e is cause, names(e)


GEN = 'generator raised StopIteration'
CALLED = ('stop', "raise kind('x')")
CHECKS = [
    ('calling', lambda: caught(list, calling()),
     (GEN, 'StopIteration', [('calling', 'stop()'), CALLED], True, True, [])),
    ('bare', lambda: caught(list, bare()),
     (GEN, 'StopIteration', [('bare', 'raise StopIteration')], True, True, [])),
    ('at once', lambda: caught(next, at_once()),
     (GEN, 'StopIteration', [('at_once', 'raise StopIteration(3)')],
      True, True, [])),
    ('exhausted', lambda: caught(list, exhausted()),
     (GEN, 'StopIteration', [('exhausted', 'yield next(iter(()))')],
      True, True, [])),
    ('delegated', lambda: caught(list, outer()),
     (GEN, 'StopIteration', [('calling', 'stop()'), CALLED],
      True, True, ['outer'])),
    ('passed on', lambda: caught(list, passes_on()),
     (GEN, 'StopIteration', [('calling', 'stop()'), CALLED],
      True, True, ['passes_on', 'outer'])),
    ('re-raised', lambda: caught(list, reraised()),
     (GEN, 'StopIteration', [('reraised', 'stop()'), CALLED],
      True, True, [])),
    ('re-raised below', lambda: caught(list, reraised_below()),
     (GEN, 'StopIteration', [('reraised_below', 'below()'),
                             ('below', 'stop()'), CALLED],
      True, True, [])),
    ('finally', lambda: caught(list, in_finally()),
     (GEN, 'StopIteration', [('in_finally', 'stop()'), CALLED],
      True, True, [])),
    ('coroutine', lambda: caught(drive, coro()),
     ('coroutine raised StopIteration', 'StopIteration',
      [('coro', 'stop()'), CALLED], True, True, ['drive'])),
    ('async generator', lambda: caught(drive, read(agen_stop())),
     ('async generator raised StopIteration', 'StopIteration',
      [('agen_stop', 'stop()'), CALLED], True, True, ['drive', 'read'])),
    ('async generator, async',
     lambda: caught(drive, read(agen_async())),
     ('async generator raised StopAsyncIteration', 'StopAsyncIteration',
      [('agen_async', 'stop(StopAsyncIteration)'), CALLED],
      True, True, ['drive', 'read'])),
    ('thrown', thrown,
     (['thrown', 'stop'], True, ['g', 'thrown', 'stop'])),
    ('contextmanager', managed, ('managed', 'stop', ('x',))),
    ('nested', nested, ([('inner', 'stop()'), CALLED],)),
    ('raised again', again, (True, ['again', 'calling', 'stop'])),
]


RESULTS = {}
for _label, _f, _want in CHECKS:
    try:
        _got = _f()
    except BaseException as _e:
        _got = type(_e).__name__, str(_e)
    RESULTS[_label] = _got == _want or 'got: %s want: %r' % (repr(_got)[:400], _want)


def mismatches():
    return [label + ' ' + got for label, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for label, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', label, '' if got is True else got)

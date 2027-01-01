"""An exception that a handler on every level sends on (#3642).

Each function below recurses, and on every level something handles the exception
and lets it go on, or raises another: a with statement, a raise in an except
clause, an except* or a finally.  FAR levels are more than an exception could
pass before, and the runaway forms, called with a negative level, never reach
their end at all: they raise RecursionError.
"""
import contextlib
import sys

FAR = 100
NEAR = 12       # deep enough that the stack is unwound on the way


class CM:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


def a_with(n, end):
    if n == 0:
        return end()
    with CM():
        return a_with(n - 1, end)


def two_managers(n, end):
    if n == 0:
        return end()
    with CM() as a, CM() as b:
        return two_managers(n - 1, end)


def bare_raise(n, end):
    if n == 0:
        return end()
    try:
        return bare_raise(n - 1, end)
    except Exception:
        raise


def bare_clause(n, end):
    if n == 0:
        return end()
    try:
        return bare_clause(n - 1, end)
    except:
        raise


def raise_name(n, end):
    if n == 0:
        return end()
    try:
        return raise_name(n - 1, end)
    except Exception as e:
        raise e


def second_clause(n, end):
    if n == 0:
        return end()
    try:
        return second_clause(n - 1, end)
    except KeyError:
        return 'wrong clause'
    except Exception:
        raise
    except BaseException:
        return 'wrong clause'


def star_no_match(n, end):
    if n == 0:
        return end()
    try:
        return star_no_match(n - 1, end)
    except* KeyError:
        pass


def in_a_finally(n, end):
    if n == 0:
        return end()
    try:
        return in_a_finally(n - 1, end)
    except Exception:
        try:
            pass
        finally:
            raise


def with_and_raise(n, end):
    if n == 0:
        return end()
    try:
        with CM():
            return with_and_raise(n - 1, end)
    except Exception:
        raise


def raise_from(n, end):
    if n == 0:
        return end()
    try:
        return raise_from(n - 1, end)
    except Exception as e:
        raise ValueError(n) from e


def raise_new(n, end):
    if n == 0:
        return end()
    try:
        return raise_new(n - 1, end)
    except Exception:
        raise ValueError(n)


def raise_in_a_finally(n, end):
    if n == 0:
        return end()
    try:
        return raise_in_a_finally(n - 1, end)
    finally:
        raise ValueError(n)


def error_in_a_clause(n, end):
    if n == 0:
        return end()
    try:
        return error_in_a_clause(n - 1, end)
    except Exception:
        return 1 // 0


class Raises(CM):
    def __exit__(self, *exc):
        raise ValueError(exc[0].__name__)


def exit_raises(n, end):
    if n == 0:
        return end()
    with Raises(): return exit_raises(n - 1, end)


SAME = [a_with, two_managers, bare_raise, bare_clause, raise_name,
        second_clause, star_no_match, in_a_finally, with_and_raise]
OTHER = [raise_from, raise_new, raise_in_a_finally, error_in_a_clause,
         exit_raises]


def far(shape):
    """The object that arrives is the one raised, with no new context."""
    error = OSError('far')

    def end():
        raise error
    try:
        shape(FAR, end)
    except OSError as e:
        return (e is error, sys.exception() is error, e.__context__,
                e.__cause__)
    return 'nothing raised'


def far_other(shape):
    """Each level's exception has the one before it as its context."""
    error = OSError('far')

    def end():
        raise error
    try:
        shape(FAR, end)
    except Exception as e:
        kinds, count = set(), 0
        while e.__context__ is not None:
            kinds.add(type(e).__name__)
            e = e.__context__
            count += 1
        return e is error, sorted(kinds), count == FAR
    return 'nothing raised'


def runaway(shape):
    """RecursionError, or what a level makes of it."""
    try:
        shape(-1, None)
    except RecursionError as e:
        return str(e).startswith('maximum recursion depth exceeded')
    except (ValueError, ZeroDivisionError) as e:
        return type(e).__name__
    return 'nothing raised'


def down(n, check, args, levels):
    levels[0] += 1
    if n == 0:
        return check(*args)
    return down(n - 1, check, args, levels)


DEEPEST = []


def near_the_end(check, *args):
    """check(*args) with room for a few hundred calls.  A raise costs Grail time
    in proportion to the stack, so starting from the top would be slow."""
    levels = [0]
    if not DEEPEST:
        try:
            down(-1, None, None, levels)
        except RecursionError:
            pass
        DEEPEST.append(levels[0])
    return down(max(DEEPEST[0] - 300, 0), check, args, levels)


def twice(shape):
    """Catching one leaves the next one catchable."""
    return runaway(shape) == runaway(shape), sys.exception()


def fail():
    raise OSError('near')


def traceback_of(e):
    tb, frames = e.__traceback__, []
    while tb is not None:
        code = tb.tb_frame.f_code
        frames.append((code.co_name, tb.tb_lineno - code.co_firstlineno,
                       tb.tb_frame.f_locals.get('n', 'no n')))
        tb = tb.tb_next
    return frames


def near_traceback(shape):
    """The frames, their lines and their variables, from a short recursion."""
    try:
        shape(NEAR, fail)
    except Exception as e:
        return traceback_of(e)


def near_context_tracebacks(shape):
    try:
        shape(NEAR, fail)
    except Exception as e:
        found = []
        while e is not None:
            found.append(traceback_of(e))
            e = e.__context__
        return found


class Recorder:
    def __init__(self, n, log, stop):
        self.n, self.log, self.stop = n, log, stop

    def __enter__(self):
        return self

    def __exit__(self, kind, value, tb):
        self.log.append((self.n, kind and kind.__name__, str(value),
                         sys.exception() is value, tb is not None))
        return self.n == self.stop


def exits(depth, stop):
    """Each __exit__ runs once, from the inside out, until one is true."""
    log = []

    def f(n):
        if n == 0:
            raise OSError('deep')
        with Recorder(n, log, stop):
            f(n - 1)
        return 'after %d' % n
    try:
        result = f(depth)
    except OSError as e:
        result = 'raised'
    want = ([(n, 'OSError', 'deep', True, True)
             for n in range(1, min(stop, depth) + 1)]
            + [(n, None, 'None', True, False)
               for n in range(stop + 1, depth + 1)])
    return result, log == want


def clauses(depth):
    """Each clause runs once, and sees its own exception."""
    log = []

    def f(n):
        if n == 0:
            raise OSError('deep')
        try:
            f(n - 1)
        except OSError as e:
            log.append((n, str(e), sys.exception() is e))
            raise
        finally:
            log.append((n, 'finally'))
    try:
        f(depth)
    except OSError:
        pass
    want = []
    for n in range(1, depth + 1):
        want += [(n, 'deep', True), (n, 'finally')]
    return log == want, sys.exception()


def star_part(depth):
    """Every level takes its own part of a group."""
    seen = []

    def f(n):
        if n == 0:
            raise ExceptionGroup('g', [ValueError(i) for i in range(depth)]
                                 + [KeyError('left')])
        try:
            f(n - 1)
        except* TypeError:
            seen.append('wrong clause')
        except* ValueError as g:
            seen.append(len(g.exceptions))
    try:
        f(depth)
    except ExceptionGroup as g:
        return seen, repr(g)


def star_reraise(depth):
    def f(n):
        if n == 0:
            raise ExceptionGroup('g', [ValueError(1), KeyError('k')])
        try:
            f(n - 1)
        except* ValueError:
            raise
    try:
        f(depth)
    except ExceptionGroup as g:
        return repr(g)


def inside_handlers(depth):
    """The handlers that are running stay so: the stack is unwound to the try
    that takes the exception, and no further."""
    log = []

    def f(n):
        try:
            raise KeyError(n)
        except KeyError as e:
            if n:
                f(n - 1)
            else:
                try:
                    bare_raise(NEAR, fail)
                except OSError as deep:
                    log.append(str(deep.__context__))
            log.append(sys.exception() is e)
            try:
                raise
            except KeyError as again:
                log.append(again is e)
    f(depth)
    return log[0], len(log), all(log[1:]), sys.exception()


def caught_inside(depth):
    """An exception raised and caught in a clause does not end it."""
    count = []

    def f(n):
        if n == 0:
            raise OSError('deep')
        try:
            f(n - 1)
        except OSError:
            try:
                with CM():
                    raise KeyError(n)
            except KeyError as e:
                count.append(e.args[0])
            raise
    try:
        f(depth)
    except OSError as e:
        return count == list(range(1, depth + 1)), e.__context__


def returns_half_way(depth):
    def f(n):
        if n == 0:
            raise OSError('deep')
        try:
            with CM():
                return f(n - 1)
        except OSError as e:
            if n == depth // 2:
                return 'returned at %d' % n
            raise
        finally:
            log.append(n)
    log = []
    return f(depth), log == list(range(1, depth + 1))


def loop_leaves(depth):
    """break and continue leave a with and a finally as before."""
    out = []

    def f(n):
        for i in range(3):
            try:
                with CM():
                    if i == 0:
                        continue
                    if n:
                        f(n - 1)
                    break
            finally:
                out.append(i)
        else:
            out.append('else')
    f(depth)
    return len(out), set(out) == {0, 1}


def contextmanagers(depth):
    log = []

    @contextlib.contextmanager
    def cm(n):
        try:
            yield n
        except OSError:
            log.append(n)
            raise

    def f(n):
        if n == 0:
            raise OSError('deep')
        with cm(n):
            f(n - 1)
    try:
        f(depth)
    except OSError as e:
        return str(e), log == list(range(1, depth + 1)), e.__context__


def generators(depth):
    def g(n):
        if n == 0:
            raise OSError('deep')
        try:
            with CM():
                yield from g(n - 1)
        except OSError:
            raise
    try:
        list(g(depth))
    except OSError as e:
        return str(e), [f[2] for f in traceback_of(e)]


def coroutines(depth):
    class ACM:
        async def __aenter__(self):
            return self

        async def __aexit__(self, *exc):
            return False

    async def f(n):
        if n == 0:
            raise OSError('deep')
        try:
            async with ACM():
                await f(n - 1)
        except OSError:
            raise
    try:
        f(depth).send(None)
    except OSError as e:
        return str(e), [f[2] for f in traceback_of(e)]


STAR_LEAVES = """
def returns():
    try:
        return 'returned'
    except* KeyError:
        return_ = 1
    return 'fell through'

def loops():
    out = []
    for i in range(4):
        try:
            if i == 1:
                continue
            if i == 3:
                break
            out.append(i)
        except* KeyError:
            out.append('wrong clause')
        finally:
            out.append('finally')
    return out
result = returns(), loops()
"""


def star_leaves():
    """return, break and continue leave a try with except* as any other, in
    code compiled by exec too."""
    namespace = {}
    exec(STAR_LEAVES, namespace)
    return namespace['result']


def after_a_runaway():
    """The next exceptions are handled as if nothing had happened."""
    runaway(bare_raise)
    runaway(a_with)
    return far(bare_raise), exits(NEAR, NEAR + 1), sys.exception()


def lines(shape):
    """The lines of the recursive call and of the raise, from the def."""
    return {raise_name: (4, 6), with_and_raise: (5, None),
            exit_raises: (3, 3)}.get(shape, (4, 6 if shape in OTHER else None))


def want_traceback(shape):
    name, (call, again) = shape.__name__, lines(shape)
    want = [('near_traceback', 3, 'no n')]
    if shape in OTHER:
        want.append((name, again, NEAR))
        if shape is exit_raises:
            want.append(('__exit__', 1, 'no n'))
        return want
    for n in range(NEAR, 0, -1):
        if again:
            want.append((name, again, n))
        want.append((name, call, n))
    return want + [(name, 2, 0), ('fail', 1, 'no n')]


def want_context_tracebacks(shape):
    name, (call, again) = shape.__name__, lines(shape)
    want = []
    for n in range(NEAR, 0, -1):
        want.append([(name, call, n + 1) if n < NEAR
                     else ('near_context_tracebacks', 2, 'no n'),
                     (name, again, n)])
        if shape is exit_raises:
            want[-1].append(('__exit__', 1, 'no n'))
    return want + [[(name, call, 1), (name, 2, 0), ('fail', 1, 'no n')]]


def value(check, *args):
    try:
        return check(*args)
    except BaseException as e:
        return type(e).__name__ + ': ' + str(e)


NEAR_NS = ['no n'] + list(range(NEAR, -1, -1))
CHECKS = {}
for _f in SAME + OTHER:
    _n = _f.__name__
    _kind = 'ZeroDivisionError' if _f is error_in_a_clause else 'ValueError'
    if _f in SAME:
        CHECKS['far ' + _n] = (far, (_f,), (True, True, None, None))
    else:
        CHECKS['far ' + _n] = (far_other, (_f,), (True, [_kind], True))
        CHECKS['context tracebacks ' + _n] = (
            near_context_tracebacks, (_f,), want_context_tracebacks(_f))
    # The ones that raise anew on each level are too slow to start from the top.
    if _f in SAME and _f is not raise_name:
        CHECKS['runaway ' + _n] = (runaway, (_f,), True)
    else:
        CHECKS['runaway ' + _n] = (near_the_end, (runaway, _f),
                                   _kind if _f in OTHER else True)
    CHECKS['traceback ' + _n] = (near_traceback, (_f,), want_traceback(_f))
CHECKS.update({
    'twice a_with': (twice, (a_with,), (True, None)),
    'twice raise_from': (near_the_end, (twice, raise_from), (True, None)),
    'every exit, none true': (exits, (FAR, FAR + 1), ('raised', True)),
    'an exit half way is true': (exits, (FAR, FAR // 2), ('after %d' % FAR, True)),
    'every clause': (clauses, (FAR,), (True, None)),
    'parts of a group': (star_part, (NEAR,), (
        [NEAR], "ExceptionGroup('g', [KeyError('left')])")),
    'a group raised again': (star_reraise, (NEAR,),
        "ExceptionGroup('g', [ValueError(1), KeyError('k')])"),
    'inside running handlers': (inside_handlers, (NEAR,), ('0', 27, True, None)),
    'inside many running handlers': (inside_handlers, (40,), ('0', 83, True, None)),
    'caught inside a clause': (caught_inside, (FAR,), (True, None)),
    'a return half way': (returns_half_way, (FAR,), (
        'returned at %d' % (FAR // 2), True)),
    'break and continue': (loop_leaves, (NEAR,), (26, True)),
    'contextmanager': (contextmanagers, (NEAR,), ('deep', True, None)),
    'generators': (generators, (NEAR,), ('deep', NEAR_NS)),
    'coroutines': (coroutines, (NEAR,), ('deep', NEAR_NS)),
    'leaving an except* try': (star_leaves, (), (
        'returned', [0, 'finally', 'finally', 2, 'finally', 'finally'])),
    'after a runaway': (after_a_runaway, (), (
        (True, True, None, None), ('raised', True), None)),
})

RESULTS = {}
for _n, (_check, _args, _want) in CHECKS.items():
    _got = value(_check, *_args)
    RESULTS[_n] = (_got == _want) or ('got: ' + ascii(_got)[:300] + ' want: ' + ascii(_want)[:300])


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)

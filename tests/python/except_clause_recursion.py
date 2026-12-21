"""A try's later except clauses catch in every activation of the try (#2928).

An exception raised inside one except clause's handler is not caught by a
later clause of the same try: the clauses are alternatives for the try BODY.
Grail compiles the clauses to nested handlers, so it has to refuse that
explicitly, and it did so with a token naming the try statement.  A function
that ran the same try again from inside one of its own handlers -- retrying by
recursion, or CPython's pathlib.Path.mkdir(parents=True) -- then had the
OUTER call's running handler refuse the INNER call's later clauses, and an
exception only they matched escaped both calls.

The checks run the recursion in each place a function body can be (a plain
function, a method, a closure, a generator, a coroutine), and check that the
refusal still holds where Python wants it: an exception a clause's own
handler raises leaves the try, at any depth.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

EXPECTED = {
    'retry_by_recursion': '"gave up: ValueError(\'bad reply\')"',
    'depths': "['lookup', 'key>lookup', 'key>key>lookup', 'key>exception ValueError', 'key>key>key>none']",
    'own_handler_still_refused': "'left the try: from the handler'",
    'inner_handler_raise_leaves_both': "'escaped: inner handler'",
    'recursion_from_the_body': "'outer caught IndexError at 0'",
    'callee_handler_inside_my_handler': "'escaped: g handler'",
    'callee_handler_from_my_body': "'later clause: g handler'",
    'method': "'key>key>lookup'",
    'closure': "'key>key>lookup'",
    'generator': "['key 0', 'key 1', 'lookup 2']",
    'coroutine': "'key>key>lookup'",
    'with_else_and_finally': "['key 0', 'lookup 1', 'finally 1', 'finally 0']",
    'loop_reentry': "['key', 'lookup', 'none', 'lookup']",
    'module_level': "'lookup'",
}


class Timeout(Exception):
    pass


def _retry_by_recursion():
    attempts = []

    def get():
        attempts.append(1)
        if len(attempts) == 1:
            raise Timeout()
        raise ValueError('bad reply')

    def fetch(retries):
        try:
            return get()
        except Timeout:
            return fetch(retries - 1)
        except Exception as e:
            return 'gave up: %r' % e

    return fetch(3)


def _walk(depth, plan):
    kind = plan[depth]
    try:
        if kind == 'key':
            raise KeyError(depth)
        if kind == 'index':
            raise IndexError(depth)
        if kind == 'value':
            raise ValueError(depth)
        return 'none'
    except KeyError:
        return 'key>' + _walk(depth + 1, plan)
    except LookupError:
        return 'lookup'
    except Exception as e:
        return 'exception %s' % type(e).__name__


def _depths():
    return [_walk(0, plan) for plan in (
        ['index'], ['key', 'index'], ['key', 'key', 'index'],
        ['key', 'value'], ['key', 'key', 'key', 'none'])]


def _own_handler_still_refused():
    def f():
        try:
            raise KeyError('body')
        except KeyError:
            raise IndexError('from the handler')
        except LookupError:
            return 'caught by the later clause'
    try:
        return f()
    except IndexError as e:
        return 'left the try: %s' % e


def _inner_handler_raise_leaves_both():
    # The inner call's own handler raises: its later clause must not catch it,
    # and neither may the outer call's, whose handler the inner call runs in.
    def f(depth):
        try:
            raise KeyError(depth)
        except KeyError:
            if depth == 0:
                return f(1)
            raise IndexError('inner handler')
        except LookupError:
            return 'caught at %d' % depth
    try:
        return f(0)
    except IndexError as e:
        return 'escaped: %s' % e


def _recursion_from_the_body():
    # The inner call's handler raises, and the exception reaches the OUTER
    # call's try BODY, so the outer call's later clause catches it.
    def f(depth):
        try:
            if depth == 0:
                return f(1)
            raise KeyError(depth)
        except KeyError:
            raise IndexError('inner handler')
        except LookupError as e:
            return 'outer caught %s at %d' % (type(e).__name__, depth)
    return f(0)


def _callee_handler_inside_my_handler():
    # My first clause's handler calls g, whose own handler raises: that is
    # still inside my handler, so my later clause must not catch it.
    def g():
        try:
            raise ValueError('g body')
        except ValueError:
            raise IndexError('g handler')

    def f():
        try:
            raise KeyError('f body')
        except KeyError:
            g()
        except LookupError:
            return 'caught by my later clause'
    try:
        return f()
    except IndexError as e:
        return 'escaped: %s' % e


def _callee_handler_from_my_body():
    # g's handler raises and my BODY called g: my later clause catches it.
    def g():
        try:
            raise ValueError('g body')
        except ValueError:
            raise IndexError('g handler')

    def f():
        try:
            g()
        except KeyError:
            return 'first clause'
        except LookupError as e:
            return 'later clause: %s' % e
    return f()


class Walker:
    def walk(self, depth):
        try:
            if depth < 2:
                raise KeyError(depth)
            raise IndexError(depth)
        except KeyError:
            return 'key>' + self.walk(depth + 1)
        except LookupError:
            return 'lookup'


def _method():
    return Walker().walk(0)


def _closure():
    def outer():
        def walk(depth):
            try:
                if depth < 2:
                    raise KeyError(depth)
                raise IndexError(depth)
            except KeyError:
                return 'key>' + walk(depth + 1)
            except LookupError:
                return 'lookup'
        return walk(0)
    return outer()


def _gen(depth):
    try:
        if depth < 2:
            raise KeyError(depth)
        raise IndexError(depth)
    except KeyError:
        yield 'key %d' % depth
        yield from _gen(depth + 1)
    except LookupError:
        yield 'lookup %d' % depth


def _generator():
    return list(_gen(0))


async def _coro(depth):
    try:
        if depth < 2:
            raise KeyError(depth)
        raise IndexError(depth)
    except KeyError:
        return 'key>' + await _coro(depth + 1)
    except LookupError:
        return 'lookup'


def _coroutine():
    c = _coro(0)
    try:
        c.send(None)
    except StopIteration as stop:
        return stop.value
    return 'did not finish'


def _with_else_and_finally():
    log = []

    def f(depth):
        try:
            if depth == 0:
                raise KeyError(depth)
            if depth == 1:
                raise IndexError(depth)
        except KeyError:
            log.append('key %d' % depth)
            f(depth + 1)
        except LookupError:
            log.append('lookup %d' % depth)
        else:
            log.append('else %d' % depth)
        finally:
            log.append('finally %d' % depth)
    f(0)
    return log


def _loop_reentry():
    # The same try entered again on each iteration of one call.
    out = []
    for kind in ('key', 'index', 'none', 'index'):
        try:
            if kind == 'key':
                raise KeyError(kind)
            if kind == 'index':
                raise IndexError(kind)
            out.append('none')
        except KeyError:
            out.append('key')
        except LookupError:
            out.append('lookup')
    return out


try:
    raise IndexError('module')
except KeyError:
    _module_level = 'key'
except LookupError:
    _module_level = 'lookup'


CHECKS = [
    ('retry_by_recursion', _retry_by_recursion),
    ('depths', _depths),
    ('own_handler_still_refused', _own_handler_still_refused),
    ('inner_handler_raise_leaves_both', _inner_handler_raise_leaves_both),
    ('recursion_from_the_body', _recursion_from_the_body),
    ('callee_handler_inside_my_handler', _callee_handler_inside_my_handler),
    ('callee_handler_from_my_body', _callee_handler_from_my_body),
    ('method', _method),
    ('closure', _closure),
    ('generator', _generator),
    ('coroutine', _coroutine),
    ('with_else_and_finally', _with_else_and_finally),
    ('loop_reentry', _loop_reentry),
    ('module_level', lambda: _module_level),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = repr(check())
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

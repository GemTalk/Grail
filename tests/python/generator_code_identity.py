"""A generator's code object IS its function's ``__code__``.

CPython's ``gi_code`` / ``cr_code`` / ``ag_code`` is the very object the
function's ``__code__`` answers, and the body's frame runs on it, so
``g.gi_code is f.__code__`` and ``sys._getframe().f_code is g.gi_code``.

Grail had it right for a def it compiles to a BLOCK (a nested or exec'd
def), and wrong in two other shapes:

  * a def compiled to a METHOD -- at module level, in a class body, a
    classmethod or staticmethod, a dunder generator -- answered a second
    code object that agreed with ``__code__`` field by field (#3560);
  * a generator LAMBDA had no ``gi_code`` at all, its unstarted frame listed
    none of its parameters, and its running frame took the enclosing
    function's name (#3154).

Each case reads the identity, and where it matters the frame, before and
after the body runs.  A generator expression's ``gi_code`` is its own
``<genexpr>`` code and is here too, as a shape that must not change.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import inspect
import sys


def mod_gen():
    yield sys._getframe().f_code


async def mod_coro():
    return sys._getframe().f_code


async def mod_agen():
    yield sys._getframe().f_code


def run_coro(c):
    try:
        c.send(None)
    except StopIteration as e:
        return e.value


def first_from_agen(a):
    try:
        a.asend(None).send(None)
    except StopIteration as e:
        return e.value


class K:
    def meth(self):
        yield sys._getframe().f_code

    @classmethod
    def cmeth(cls):
        yield sys._getframe().f_code

    @staticmethod
    def smeth():
        yield sys._getframe().f_code

    async def acoro(self):
        return sys._getframe().f_code

    def __iter__(self):
        yield sys._getframe().f_code

    def __private(self):
        yield sys._getframe().f_code

    def private(self):
        return self.__private()


class Sub(K):
    pass


def outer_genexpr():
    return (i for i in range(3))


def with_param(a, b=2, *rest, k=3, **kw):
    yield a


gl = lambda: (yield sys._getframe().f_code)

gl_params = lambda a, b=2: (yield a + b)


def lambda_in_function():
    return lambda x: (yield sys._getframe().f_code)


def closure_lambda():
    y = 5
    return lambda: (yield y)


def _results():
    out = {}

    g = mod_gen()
    before = g.gi_code is mod_gen.__code__
    ran = next(g) is mod_gen.__code__
    out['module generator'] = (before, ran, g.gi_code is mod_gen.__code__)

    g = mod_gen()
    list(g)
    out['module generator, gi_code read after it finished'] = g.gi_code is mod_gen.__code__

    g = mod_gen()
    g.close()
    out['module generator, closed unstarted'] = g.gi_code is mod_gen.__code__

    c = mod_coro()
    out['module coroutine'] = (c.cr_code is mod_coro.__code__, run_coro(c) is mod_coro.__code__)

    a = mod_agen()
    out['module async generator'] = (a.ag_code is mod_agen.__code__,
                                     first_from_agen(a) is mod_agen.__code__)

    m = K().meth()
    out['generator method'] = (m.gi_code is K.meth.__code__, next(m) is m.gi_code)

    m = K.cmeth()
    out['classmethod generator'] = (m.gi_code is K.cmeth.__code__, next(m) is m.gi_code)

    m = K.smeth()
    out['staticmethod generator'] = (m.gi_code is K.smeth.__code__, next(m) is m.gi_code)

    c = K().acoro()
    out['coroutine method'] = (c.cr_code is K.acoro.__code__, run_coro(c) is c.cr_code)

    it = iter(K())
    out['__iter__ generator'] = (it.gi_code is K.__iter__.__code__, next(it) is it.gi_code)

    p = K().private()
    out['name-mangled generator method'] = (p.gi_code is K._K__private.__code__,
                                            next(p) is p.gi_code, p.gi_code.co_name)

    s = Sub().meth()
    out['inherited generator method'] = s.gi_code is K.meth.__code__

    g1, g2 = mod_gen(), mod_gen()
    out['two generators, one code'] = g1.gi_code is g2.gi_code

    w = with_param(1)
    out['generator with parameters'] = (w.gi_code is with_param.__code__,
                                        dict(inspect.getgeneratorlocals(w)))

    ge = outer_genexpr()
    out['generator expression in a function'] = (ge.gi_code.co_name,
                                                 ge.gi_code is outer_genexpr.__code__)

    def nested():
        yield sys._getframe().f_code
    n = nested()
    out['nested generator'] = (n.gi_code is nested.__code__, next(n) is n.gi_code)

    lg = gl()
    out['generator lambda at module level'] = (
        hasattr(lg, 'gi_code'), lg.gi_code is gl.__code__,
        lg.gi_code.co_name, next(lg) is gl.__code__)

    lp = gl_params(1)
    out['generator lambda, unstarted locals'] = (
        dict(inspect.getgeneratorlocals(lp)), next(lp),
        dict(inspect.getgeneratorlocals(lp)))

    lf = lambda_in_function()
    lg2 = lf(7)
    code = next(lg2)
    out['generator lambda in a function'] = (
        lg2.gi_code is lf.__code__, code is lf.__code__, code.co_qualname,
        lg2.__name__, lg2.__qualname__)

    cl = closure_lambda()
    out['generator lambda over a closure'] = (
        cl().gi_code is cl.__code__, cl().gi_code.co_freevars,
        dict(inspect.getgeneratorlocals(cl())))

    renamed = lambda: (yield 1)
    renamed.__name__ = 'renamed'
    renamed.__qualname__ = 'renamed_q'
    rg = renamed()
    out['renamed generator lambda'] = (rg.__name__, rg.__qualname__, rg.gi_code is renamed.__code__)

    def frame_names():
        inner = lambda: (yield (sys._getframe().f_code.co_name,
                                sys._getframe().f_code.co_qualname))
        return next(inner())
    out['generator lambda frame names'] = frame_names()

    out['generator lambda frame at module level'] = next(gl()).co_name

    return out


EXPECTED = {
    'module generator': (True, True, True),
    'module generator, gi_code read after it finished': True,
    'module generator, closed unstarted': True,
    'module coroutine': (True, True),
    'module async generator': (True, True),
    'generator method': (True, True),
    'classmethod generator': (True, True),
    'staticmethod generator': (True, True),
    'coroutine method': (True, True),
    '__iter__ generator': (True, True),
    'name-mangled generator method': (True, True, '__private'),
    'inherited generator method': True,
    'two generators, one code': True,
    'generator with parameters': (True, {'a': 1, 'b': 2, 'rest': (), 'k': 3, 'kw': {}}),
    'generator expression in a function': ('<genexpr>', False),
    'nested generator': (True, True),
    'generator lambda at module level': (True, True, '<lambda>', True),
    'generator lambda, unstarted locals': ({'a': 1, 'b': 2}, 3, {'a': 1, 'b': 2}),
    'generator lambda in a function': (True, True, 'lambda_in_function.<locals>.<lambda>', '<lambda>', 'lambda_in_function.<locals>.<lambda>'),
    'generator lambda over a closure': (True, ('y',), {'y': 5}),
    'renamed generator lambda': ('renamed', 'renamed_q', True),
    'generator lambda frame names': ('<lambda>', '_results.<locals>.frame_names.<locals>.<lambda>'),
    'generator lambda frame at module level': '<lambda>',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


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

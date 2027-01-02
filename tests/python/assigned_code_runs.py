"""What runs after ``f.__code__`` is replaced reports the new code.

A generator takes its code from the function object when it is made, and a
frame runs the code it was called with.  For a def Grail compiles to a method
-- at module level or in a class body -- both answered the code the def was
compiled with, whatever had been assigned (#3680).

Each new code here differs from the old in its flags or its name only: Grail
runs the def's own body still.
"""

import asyncio
import inspect
import sys
import traceback

r = {}
NEW = 0x100     # CO_ITERABLE_COROUTINE, which a generator's code can carry


def flagged(f):
    f.__code__ = f.__code__.replace(co_flags=f.__code__.co_flags | NEW)
    return f


def gen():
    yield sys._getframe().f_code


before = gen()
old = gen.__code__
flagged(gen)
g = gen()
r['module generator'] = (g.gi_code is gen.__code__, next(g) is gen.__code__,
                         bool(g.gi_code.co_flags & NEW))
r['its frame'] = (g.gi_frame.f_code is gen.__code__, gen.__code__ is old)
r['one made before'] = (before.gi_code is old, next(before) is old)
second = gen.__code__
made = gen()
flagged(gen)
r['one made between'] = (made.gi_code is second, next(made) is second,
                         gen().gi_code is gen.__code__, gen.__code__ is second)
gen.__code__ = old
r['put back'] = (gen().gi_code is old, next(gen()) is old, made.gi_code is second)


class K:
    def m(self):
        yield sys._getframe().f_code

    @staticmethod
    def s():
        yield sys._getframe().f_code

    async def co(self):
        return sys._getframe().f_code

    async def ag(self):
        yield sys._getframe().f_code

    def plain(self):
        return sys._getframe().f_code

    def untouched(self):
        yield sys._getframe().f_code


for name in ('m', 's', 'co', 'ag', 'plain'):
    flagged(getattr(K, name))
x = K().m()
r['method'] = (x.gi_code is K.m.__code__, next(x) is K.m.__code__)
x = K.s()
r['staticmethod'] = (x.gi_code is K.s.__code__, next(x) is K.s.__code__)
x = K().co()
r['coroutine'] = (x.cr_code is K.co.__code__, asyncio.run(x) is K.co.__code__)
x = K().ag()
r['async generator'] = x.ag_code is K.ag.__code__
r['method frame'] = K().plain() is K.plain.__code__
x = K().untouched()
r['another method'] = (x.gi_code is K.untouched.__code__, next(x) is K.untouched.__code__,
                       bool(x.gi_code.co_flags & NEW))


def outer():
    def nested():
        yield sys._getframe().f_code
    flagged(nested)
    y = nested()
    return y.gi_code is nested.__code__, next(y) is nested.__code__


r['nested'] = outer()


def plain():
    return sys._getframe().f_code


plain.__code__ = plain.__code__.replace(co_name='renamed')
r['plain'] = (plain() is plain.__code__, plain().co_name, plain.__name__)


def fails():
    raise ValueError('x')


fails.__code__ = fails.__code__.replace(co_name='other')
try:
    fails()
except ValueError as e:
    tb = e.__traceback__.tb_next
    r['traceback'] = (tb.tb_frame.f_code is fails.__code__,
                      [f.name for f in traceback.extract_tb(e.__traceback__)][1:])


def gen_fails():
    yield 1
    raise ValueError('x')


gen_fails.__code__ = gen_fails.__code__.replace(co_name='other_gen')
try:
    list(gen_fails())
except ValueError as e:
    tb = e.__traceback__.tb_next
    r['generator traceback'] = (tb.tb_frame.f_code is gen_fails.__code__,
                                [f.name for f in traceback.extract_tb(e.__traceback__)][1:])
r['names'] = (gen_fails().__name__, gen_fails().__qualname__, gen_fails().gi_code.co_name)
genexp = (i for i in (1,))
r['generator expression'] = genexp.gi_code.co_name
r['inspect'] = (inspect.isgeneratorfunction(gen), inspect.isawaitable(flagged(gen)()),
                inspect.isawaitable(K().untouched()))

EXPECTED = {
    'module generator': (True, True, True),
    'its frame': (True, False),
    'one made before': (True, True),
    'one made between': (True, True, True, False),
    'put back': (True, True, True),
    'method': (True, True),
    'staticmethod': (True, True),
    'coroutine': (True, True),
    'async generator': True,
    'method frame': True,
    'another method': (True, True, False),
    'nested': (True, True),
    'plain': (True, 'renamed', 'plain'),
    'traceback': (True, ['other']),
    'generator traceback': (True, ['other_gen']),
    'names': ('gen_fails', 'gen_fails', 'other_gen'),
    'generator expression': '<genexpr>',
    'inspect': (True, True, False),
}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k, v in r.items():
            print('    %r: %r,' % (k, v))
        sys.exit(0)
    for k in EXPECTED:
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))

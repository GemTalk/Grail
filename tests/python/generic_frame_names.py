"""A PEP 695 generic function's frame is named for the function.

``def f[T](...)`` runs in a frame whose code is ``f.__code__``: ``co_name`` is
the function's name and ``co_qualname`` its qualified name, so tracebacks and
``sys._getframe()`` show ``f``.  On the IR arm, the generic def's body is a
block inside the type-parameter scope, and none of the lookups that name a
nested block resolved it, so its frame read ``<nested>`` (#2850).

A generic GENERATOR or coroutine is not checked: its body runs in a block
of its own, not the function block, and that is #2914.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import traceback


def outcome(fn):
    try:
        return ('ok', fn())
    except Exception as e:
        return (type(e).__name__, str(e))


def here():
    f = sys._getframe(1)
    return f.f_code.co_name, f.f_code.co_qualname


def gen[T](x):
    return here()


def gen_bounded[T: int, *Ts, **P](x):
    return here()


class K:
    def meth[T](self):
        return here()

    @classmethod
    def cmeth[T](cls):
        return here()

    @staticmethod
    def smeth[T]():
        return here()


class G[T]:
    def meth[U](self):
        return here()

    def plain(self):
        return here()


def outer():
    def inner[T]():
        return here()
    return inner()


def boom[T]():
    raise KeyError('boom')


def calls_boom[T]():
    boom()


class Raiser:
    def go[T](self):
        raise ValueError('go')


def traceback_names(fn):
    try:
        fn()
    except Exception as e:
        return [f.name for f in traceback.extract_tb(e.__traceback__)][1:]


def code_is_frame_code():
    def probe[T]():
        return sys._getframe(0).f_code
    return probe() is probe.__code__


def _results():
    return {
        'function': outcome(lambda: gen(1)),
        'function_with_bounds': outcome(lambda: gen_bounded(1)),
        'method': outcome(lambda: K().meth()),
        'classmethod': outcome(K.cmeth),
        'staticmethod': outcome(K.smeth),
        'method_of_generic_class': outcome(lambda: G().meth()),
        'plain_method_of_generic_class': outcome(lambda: G().plain()),
        'nested_function': outcome(outer),
        'traceback': traceback_names(boom),
        'traceback_two_deep': traceback_names(calls_boom),
        'traceback_method': traceback_names(lambda: Raiser().go()),
        'function_code': (gen.__code__.co_name, gen.__code__.co_qualname),
        'frame_code_is_function_code': outcome(code_is_frame_code),
    }


EXPECTED = {
    'function': ('ok', ('gen', 'gen')),
    'function_with_bounds': ('ok', ('gen_bounded', 'gen_bounded')),
    'method': ('ok', ('meth', 'K.meth')),
    'classmethod': ('ok', ('cmeth', 'K.cmeth')),
    'staticmethod': ('ok', ('smeth', 'K.smeth')),
    'method_of_generic_class': ('ok', ('meth', 'G.meth')),
    'plain_method_of_generic_class': ('ok', ('plain', 'G.plain')),
    'nested_function': ('ok', ('inner', 'outer.<locals>.inner')),
    'traceback': ['boom'],
    'traceback_two_deep': ['calls_boom', 'boom'],
    'traceback_method': ['<lambda>', 'go'],
    'function_code': ('gen', 'gen'),
    'frame_code_is_function_code': ('ok', True),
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

"""A generator's frame runs on its function's code, whatever form the def has.

Inside a generator, coroutine or async generator body, ``sys._getframe()``
answers a frame whose ``f_code`` IS the function's ``__code__``, so its
co_name and co_qualname are the def's, and a traceback or stack entry for it
is named for the def.  Grail got that right for a def at module level or in a
class body, and wrong for every def it compiles to a block (#2914):

  * a NESTED generator's frame had a code built from its name alone, so its
    co_qualname dropped ``outer.<locals>.``, and a traceback through it named
    the ENCLOSING function;
  * a PEP 695 GENERIC generator's traceback entry was its type-parameter
    scope, ``<generic parameters of f>``;
  * a generic generator METHOD's frame, under the IR arm, was named for the
    class-body helper, an internal name;
  * none of their frames' ``f_code`` was the function's ``__code__``.

The cases cover each of those, read three ways: a live frame
(``sys._getframe``, ``inspect.stack``, ``traceback.extract_stack``), a
traceback raised out of the body, and a traceback caught inside it.  A plain
module-level generator and a plain generator method are here as well, as
the shapes that were already right.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import inspect
import sys
import traceback


def here():
    code = sys._getframe(1).f_code
    return code.co_name, code.co_qualname


def is_code_of(fn):
    return sys._getframe(1).f_code is fn.__code__


def tb_names(tb):
    return [f.name for f in traceback.extract_tb(tb)]


def raised_names(make):
    try:
        list(make())
    except KeyError as e:
        return tb_names(e.__traceback__)
    return None


def run_coroutine(coro):
    try:
        coro.send(None)
    except StopIteration as e:
        return e.value
    except KeyError as e:
        return tb_names(e.__traceback__)
    return None


def first_from_agen(agen):
    return run_coroutine(agen.__anext__())


def mod_gen():
    yield here(), is_code_of(mod_gen)


def generic_gen[T]():
    yield here(), is_code_of(generic_gen)


async def generic_coro[T]():
    return here(), is_code_of(generic_coro)


async def generic_agen[T]():
    yield here(), is_code_of(generic_agen)


def generic_raising[T]():
    yield 1
    raise KeyError


async def generic_coro_raising[T]():
    raise KeyError


class K:
    def plain_gen(self):
        yield here(), is_code_of(K.plain_gen)

    def generic_gen[T](self):
        yield here(), is_code_of(K.generic_gen)

    def generic_raising[T](self):
        yield 1
        raise KeyError

    def generic_stack[T](self):
        yield [s.function for s in inspect.stack()[:2]]


def boom():
    raise KeyError


def _results():
    out = {}

    out['module generator'] = next(mod_gen())
    out['plain generator method'] = next(K().plain_gen())

    def outer():
        def g():
            yield here(), is_code_of(g)
        return next(g())
    out['nested generator'] = outer()

    def outer_twice():
        def g():
            def h():
                yield here(), is_code_of(h)
            return next(h())
        return g()
    out['generator nested two deep'] = outer_twice()

    out['generic generator'] = next(generic_gen())
    out['generic generator method'] = next(K().generic_gen())
    out['generic coroutine'] = run_coroutine(generic_coro())
    out['generic async generator'] = first_from_agen(generic_agen())

    def outer_agen():
        async def ag():
            yield here(), is_code_of(ag)
        return first_from_agen(ag())
    out['nested async generator'] = outer_agen()

    def outer_coro():
        async def co():
            return here(), is_code_of(co)
        return run_coroutine(co())
    out['nested coroutine'] = outer_coro()

    def generic_outer[T]():
        def g():
            yield here(), is_code_of(g)
        return next(g())
    out['nested in a generic function'] = generic_outer()

    def local_class():
        class L:
            def gm(self):
                yield here(), is_code_of(L.gm)
        return next(L().gm())
    out['method of a function-local class'] = local_class()

    ns = {'here': here, 'is_code_of': is_code_of}
    exec('def eg():\n    yield here(), is_code_of(eg)\n', ns)
    out['exec defined generator'] = next(ns['eg']())

    def renamed():
        def g():
            yield here()
        g.__name__ = 'other'
        g.__qualname__ = 'Q.other'
        return next(g())
    out['renamed generator function'] = renamed()

    def frame_back():
        def g():
            f = sys._getframe()
            yield f.f_code.co_name, f.f_back.f_code.co_name
        return next(g())
    out['f_back of a nested generator frame'] = frame_back()

    def gi_frame_code():
        def g():
            yield 1
        gen = g()
        next(gen)
        return gen.gi_frame.f_code is g.__code__, gen.gi_frame.f_code.co_qualname
    out['gi_frame of a nested generator'] = gi_frame_code()

    def stack_in_nested():
        def g():
            yield [f.name for f in traceback.extract_stack()][-2:]
        return next(g())
    out['extract_stack in a nested generator'] = stack_in_nested()

    out['inspect.stack in a generic generator method'] = next(K().generic_stack())

    out['traceback, generic generator'] = raised_names(generic_raising)
    out['traceback, generic generator method'] = raised_names(K().generic_raising)
    out['traceback, generic coroutine'] = run_coroutine(generic_coro_raising())

    def nested_raising():
        def inner():
            yield 1
            raise KeyError
        return inner
    out['traceback, nested generator'] = raised_names(nested_raising())

    def nested_calls_boom():
        def inner():
            yield 1
            boom()
        return inner
    out['traceback, nested generator calling out'] = raised_names(nested_calls_boom())

    def caught_inside():
        def g():
            try:
                boom()
            except KeyError as e:
                yield tb_names(e.__traceback__)
        return next(g())
    out['traceback caught inside a nested generator'] = caught_inside()

    def caught_inside_generic[T]():
        try:
            boom()
        except KeyError as e:
            yield tb_names(e.__traceback__)
    out['traceback caught inside a generic generator'] = next(caught_inside_generic())

    return out


EXPECTED = {
    'module generator': (('mod_gen', 'mod_gen'), True),
    'plain generator method': (('plain_gen', 'K.plain_gen'), True),
    'nested generator': (('g', '_results.<locals>.outer.<locals>.g'), True),
    'generator nested two deep': (('h', '_results.<locals>.outer_twice.<locals>.g.<locals>.h'), True),
    'generic generator': (('generic_gen', 'generic_gen'), True),
    'generic generator method': (('generic_gen', 'K.generic_gen'), True),
    'generic coroutine': (('generic_coro', 'generic_coro'), True),
    'generic async generator': (('generic_agen', 'generic_agen'), True),
    'nested async generator': (('ag', '_results.<locals>.outer_agen.<locals>.ag'), True),
    'nested coroutine': (('co', '_results.<locals>.outer_coro.<locals>.co'), True),
    'nested in a generic function': (('g', '_results.<locals>.generic_outer.<locals>.g'), True),
    'method of a function-local class': (('gm', '_results.<locals>.local_class.<locals>.L.gm'), True),
    'exec defined generator': (('eg', 'eg'), True),
    'renamed generator function': ('g', '_results.<locals>.renamed.<locals>.g'),
    'f_back of a nested generator frame': ('g', 'frame_back'),
    'gi_frame of a nested generator': (True, '_results.<locals>.gi_frame_code.<locals>.g'),
    'extract_stack in a nested generator': ['stack_in_nested', 'g'],
    'inspect.stack in a generic generator method': ['generic_stack', '_results'],
    'traceback, generic generator': ['raised_names', 'generic_raising'],
    'traceback, generic generator method': ['raised_names', 'generic_raising'],
    'traceback, generic coroutine': ['run_coroutine', 'generic_coro_raising'],
    'traceback, nested generator': ['raised_names', 'inner'],
    'traceback, nested generator calling out': ['raised_names', 'inner', 'boom'],
    'traceback caught inside a nested generator': ['g', 'boom'],
    'traceback caught inside a generic generator': ['caught_inside_generic', 'boom'],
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

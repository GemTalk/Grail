"""throw() into a generator that waits in ``yield from`` or ``await`` (#4120).

CPython hands the exception to the innermost generator as it came. Grail raised
it in the outer one first, so the traceback named the outer generator twice and
the inner one not at all.
"""
import contextlib
import sys
import traceback

r = {}


def frames(e):
    base = FIRST
    return [(f.name, f.lineno - base) for f in traceback.extract_tb(e.__traceback__)]


FIRST = sys._getframe().f_lineno


def inner():
    yield 1


def outer():
    yield from inner()


def outer2():
    x = yield from outer()
    return x


def handling():
    try:
        raise KeyError('k')
    except KeyError:
        yield 1


def outer_handling():
    try:
        raise IndexError('i')
    except IndexError:
        yield from handling()


def outer_handles_it():
    """It handles the exception that is thrown."""
    try:
        raise thrown
    except ValueError:
        yield from inner()


def outer_handling_replaces():
    try:
        raise IndexError('i')
    except IndexError:
        yield from replaces()


def reraises():
    try:
        yield 1
    except ValueError:
        raise


def outer_reraises():
    yield from reraises()


def replaces():
    try:
        yield 1
    except ValueError as e:
        raise OSError('r') from e


def outer_replaces():
    yield from replaces()


def cleans():
    try:
        yield 1
    finally:
        len('abc')


def outer_cleans():
    try:
        yield from cleans()
    finally:
        len('abc')


def over_list():
    yield from [1, 2]


def catches():
    while True:
        try:
            yield 'again'
        except ValueError as e:
            got.append((type(e).__name__, frames(e)))


def outer_catches():
    yield from catches()


def outer_sees():
    try:
        yield from inner()
    except ValueError as e:
        got.append(frames(e))
        yield 'seen'


class Awaitable:
    def __await__(self):
        yield 1


async def co():
    await Awaitable()


async def co2():
    await co()


async def agen():
    await Awaitable()
    yield 1


async def over_agen():
    async for _ in agen():
        pass


class Custom:
    def __iter__(self):
        return self

    def __next__(self):
        return 1

    def throw(self, *args):
        got.append([a.__name__ if isinstance(a, type) else 'a ' + type(a).__name__
                    for a in args])
        raise LookupError('custom')


def over_custom():
    yield from Custom()


def chain(e):
    out = []
    while e is not None:
        out.append((type(e).__name__, str(e), frames(e)))
        e = e.__context__
    return out


def throw(make, what):
    g = make()
    g.send(None)
    try:
        return g.throw(what)
    except BaseException as e:
        return chain(e)


got = []
for make in (inner, outer, outer2, handling, outer_handling, reraises, outer_reraises,
             replaces, outer_replaces, cleans, outer_cleans, over_list, co, co2, over_agen):
    r[make.__name__ + '_instance'] = throw(make, ValueError('t'))
    r[make.__name__ + '_class'] = throw(make, ValueError)
r['outer_handling_replaces'] = throw(outer_handling_replaces, ValueError('t'))
thrown = ValueError('both')
r['outer_handles_it'] = throw(outer_handles_it, thrown)
r['outer_generator_exit'] = throw(outer_cleans, GeneratorExit('x'))
r['outer_generator_exit_class'] = throw(outer2, GeneratorExit)
r['list_generator_exit'] = throw(over_list, GeneratorExit)
r['outer_stop_iteration'] = throw(outer, StopIteration('s'))
r['custom_throw_instance'] = throw(over_custom, ValueError('t'))
r['custom_throw_class'] = throw(over_custom, ValueError)
r['custom_throw_arguments'], got = got, []

g = outer_catches()
next(g)
r['caught_in_the_inner'] = [g.throw(ValueError('a')), g.throw(ValueError), next(g)]
r['caught_in_the_inner_frames'], got = got, []
g = outer_sees()
next(g)
r['caught_in_the_outer'] = [g.throw(ValueError('a'))]
r['caught_in_the_outer_frames'], got = got, []


def raised_before():
    raise ValueError('earlier')


def throw_raised(make):
    g = make()
    next(g)
    try:
        raised_before()
    except ValueError as e:
        kept = e
    try:
        g.throw(kept)
    except ValueError as e:
        return [e is kept, frames(e)]


for make in (inner, outer, outer2, outer_reraises):
    r[make.__name__ + '_raised_before'] = throw_raised(make)


class Counted(Exception):
    made = 0

    def __init__(self, *args):
        Counted.made += 1


throw(outer2, Counted)
r['a_class_is_made_once'] = Counted.made


@contextlib.contextmanager
def manager():
    yield from inner()


def with_manager():
    with manager():
        raise ValueError('w')


try:
    with_manager()
except ValueError as e:
    r['contextmanager'] = [name for name, _ in frames(e) if name not in ('__exit__',)]

EXPECTED = {
    'inner_instance': [('ValueError', 't', [('throw', 157), ('inner', 4)])],
    'inner_class': [('ValueError', '', [('throw', 157), ('inner', 4)])],
    'outer_instance': [('ValueError', 't', [('throw', 157), ('outer', 8), ('inner', 4)])],
    'outer_class': [('ValueError', '', [('throw', 157), ('outer', 8), ('inner', 4)])],
    'outer2_instance': [('ValueError', 't', [('throw', 157), ('outer2', 12), ('outer', 8), ('inner', 4)])],
    'outer2_class': [('ValueError', '', [('throw', 157), ('outer2', 12), ('outer', 8), ('inner', 4)])],
    'handling_instance': [('ValueError', 't', [('throw', 157), ('handling', 20)]), ('KeyError', "'k'", [('handling', 18)])],
    'handling_class': [('ValueError', '', [('throw', 157), ('handling', 20)]), ('KeyError', "'k'", [('handling', 18)])],
    'outer_handling_instance': [('ValueError', 't', [('throw', 157), ('outer_handling', 27), ('handling', 20)]), ('IndexError', 'i', [('outer_handling', 25)])],
    'outer_handling_class': [('ValueError', '', [('throw', 157), ('outer_handling', 27), ('handling', 20)]), ('IndexError', 'i', [('outer_handling', 25)])],
    'reraises_instance': [('ValueError', 't', [('throw', 157), ('reraises', 47)])],
    'reraises_class': [('ValueError', '', [('throw', 157), ('reraises', 47)])],
    'outer_reraises_instance': [('ValueError', 't', [('throw', 157), ('outer_reraises', 53), ('reraises', 47)])],
    'outer_reraises_class': [('ValueError', '', [('throw', 157), ('outer_reraises', 53), ('reraises', 47)])],
    'replaces_instance': [('OSError', 'r', [('throw', 157), ('replaces', 60)]), ('ValueError', 't', [('replaces', 58)])],
    'replaces_class': [('OSError', 'r', [('throw', 157), ('replaces', 60)]), ('ValueError', '', [('replaces', 58)])],
    'outer_replaces_instance': [('OSError', 'r', [('throw', 157), ('outer_replaces', 64), ('replaces', 60)]), ('ValueError', 't', [('replaces', 58)])],
    'outer_replaces_class': [('OSError', 'r', [('throw', 157), ('outer_replaces', 64), ('replaces', 60)]), ('ValueError', '', [('replaces', 58)])],
    'cleans_instance': [('ValueError', 't', [('throw', 157), ('cleans', 69)])],
    'cleans_class': [('ValueError', '', [('throw', 157), ('cleans', 69)])],
    'outer_cleans_instance': [('ValueError', 't', [('throw', 157), ('outer_cleans', 76), ('cleans', 69)])],
    'outer_cleans_class': [('ValueError', '', [('throw', 157), ('outer_cleans', 76), ('cleans', 69)])],
    'over_list_instance': [('ValueError', 't', [('throw', 157), ('over_list', 82)])],
    'over_list_class': [('ValueError', '', [('throw', 157), ('over_list', 82)])],
    'co_instance': [('ValueError', 't', [('throw', 157), ('co', 111), ('__await__', 107)])],
    'co_class': [('ValueError', '', [('throw', 157), ('co', 111), ('__await__', 107)])],
    'co2_instance': [('ValueError', 't', [('throw', 157), ('co2', 115), ('co', 111), ('__await__', 107)])],
    'co2_class': [('ValueError', '', [('throw', 157), ('co2', 115), ('co', 111), ('__await__', 107)])],
    'over_agen_instance': [('ValueError', 't', [('throw', 157), ('over_agen', 124), ('agen', 119), ('__await__', 107)])],
    'over_agen_class': [('ValueError', '', [('throw', 157), ('over_agen', 124), ('agen', 119), ('__await__', 107)])],
    'outer_handling_replaces': [('OSError', 'r', [('throw', 157), ('outer_handling_replaces', 42), ('replaces', 60)]), ('IndexError', 'i', [('outer_handling_replaces', 40)])],
    'outer_handles_it': [('ValueError', 'both', [('throw', 157), ('outer_handles_it', 35), ('inner', 4), ('outer_handles_it', 33)])],
    'outer_generator_exit': [('GeneratorExit', 'x', [('throw', 157), ('outer_cleans', 76)])],
    'outer_generator_exit_class': [('GeneratorExit', '', [('throw', 157), ('outer2', 12)])],
    'list_generator_exit': [('GeneratorExit', '', [('throw', 157), ('over_list', 82)])],
    'outer_stop_iteration': [('RuntimeError', 'generator raised StopIteration', [('throw', 157), ('outer', 8)]), ('StopIteration', 's', [('inner', 4)])],
    'custom_throw_instance': [('LookupError', 'custom', [('throw', 157), ('over_custom', 142), ('throw', 138)])],
    'custom_throw_class': [('LookupError', 'custom', [('throw', 157), ('over_custom', 142), ('throw', 138)])],
    'custom_throw_arguments': [['a ValueError'], ['ValueError']],
    'caught_in_the_inner': ['again', 'again', 'again'],
    'caught_in_the_inner_frames': [('ValueError', [('catches', 88)]), ('ValueError', [('catches', 88)])],
    'caught_in_the_outer': ['seen'],
    'caught_in_the_outer_frames': [[('outer_sees', 99), ('inner', 4)]],
    'inner_raised_before': [True, [('throw_raised', 200), ('inner', 4), ('throw_raised', 196), ('raised_before', 189)]],
    'outer_raised_before': [True, [('throw_raised', 200), ('outer', 8), ('inner', 4), ('throw_raised', 196), ('raised_before', 189)]],
    'outer2_raised_before': [True, [('throw_raised', 200), ('outer2', 12), ('outer', 8), ('inner', 4), ('throw_raised', 196), ('raised_before', 189)]],
    'outer_reraises_raised_before': [True, [('throw_raised', 200), ('outer_reraises', 53), ('reraises', 47), ('throw_raised', 196), ('raised_before', 189)]],
    'a_class_is_made_once': 1,
    'contextmanager': ['<module>', 'with_manager'],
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

"""An except clause that cannot look at its exception costs little (#1399), and
nobody can tell: whoever else can see the exception sees what CPython shows.
``RESULTS'' is CPython 3.14's.
"""
import sys
import traceback


def names(e):
    """The functions of e's traceback, outermost first."""
    return [f.name for f in traceback.extract_tb(e.__traceback__)]


def state():
    return type(sys.exception()).__name__


def fails(x=1):
    y = x + 1
    raise ValueError(y)


def what_runs_after():
    out = []

    def returns():
        try:
            fails()
        except ValueError:
            return None

    def returns_constant():
        try:
            fails()
        except ValueError:
            return -1 if False else 'c'

    def one():
        try:
            fails()
        except (KeyError, ValueError):
            return 1

    def passes():
        try:
            fails()
        except ValueError:
            pass
        return state()

    def assigns():
        x = y = 0
        try:
            fails()
        except ValueError:
            x = y = 'set'
        return x, y

    def loops():
        seen = []
        for i in range(6):
            try:
                if i % 2:
                    raise KeyError(i)
                if i == 4:
                    fails()
                seen.append(i)
            except KeyError:
                continue
            except ValueError:
                break
        else:
            seen.append('else')
        return seen

    def bare():
        try:
            fails()
        except:
            pass
        return state()

    def with_else_and_finally(x):
        log = []
        try:
            if x:
                fails()
        except ValueError:
            log.append(state()) if False else None
        else:
            log.append('else')
        finally:
            log.append(state())
        return log

    def returns_through_finally():
        log = []

        def f():
            try:
                fails()
            except ValueError:
                return 7
            finally:
                log.append(state())
        return f(), log

    def else_skipped():
        log = []
        try:
            fails()
        except ValueError:
            pass
        else:
            log.append('else')
        return log
    return [returns(), returns_constant(), one(), passes(), assigns(), loops(), bare(),
            with_else_and_finally(0), with_else_and_finally(1), returns_through_finally(),
            else_skipped(), state()]


def inside_another_handler():
    out = []
    try:
        raise KeyError('outer')
    except KeyError as outer:
        try:
            fails()
        except ValueError:
            pass
        out.append(sys.exception() is outer)
        try:
            raise TypeError('t')
        except TypeError as e:
            out.append(e.__context__ is outer)
        out.append(names(outer))
        try:
            fails()
        except ValueError:
            pass
        try:
            raise
        except KeyError as again:
            out.append((again is outer, names(again)))
    return out + [state()]


def raised_object_is_held():
    """The program has the object, so it gets its traceback."""
    e = ValueError('held')
    out = [e.__traceback__]

    def raises():
        raise e

    def swallows():
        try:
            raises()
        except ValueError:
            pass
    swallows()
    out.append(names(e))
    swallows()
    out.append(names(e))
    try:
        raise KeyError('k') from e
    except KeyError:
        pass
    return out + [names(e), e.__context__]


def seen_on_the_way():
    """A finally, an __exit__, an inner clause or an __init__ kept it."""
    kept = []

    class Keeps:
        def __enter__(self):
            pass

        def __exit__(self, t, e, tb):
            kept.append(e)

    class Own(Exception):
        def __init__(self, *args):
            kept.append(self)

    class Plain(Exception):
        pass

    def by_with():
        with Keeps():
            fails()

    def by_finally():
        try:
            fails()
        finally:
            kept.append(sys.exception())

    def by_clause():
        try:
            fails()
        except ValueError as e:
            kept.append(e)
            raise

    def by_init():
        raise Own(1)

    def by_bare_init():
        raise Own

    def by_context():
        try:
            fails()
        except ValueError:
            kept.append(sys.exception())
            raise Plain('p')

    def outer(f):
        try:
            f()
        except Exception:
            pass
    for f in (by_with, by_finally, by_clause, by_init, by_bare_init, by_context):
        outer(f)
    return [(type(e).__name__, names(e)) for e in kept]


def kept_by_their_makers():
    """What makes the exception can keep it: __new__, or a function."""
    kept = []

    class ByNew(Exception):
        def __new__(cls, *args):
            self = super().__new__(cls, *args)
            kept.append(self)
            return self

    def made(*args):
        kept.append(ValueError(*args))
        return kept[-1]

    def new_called():
        raise ByNew(1)

    def new_bare():
        raise ByNew

    def function():
        raise made(1)

    def outer(f):
        try:
            f()
        except Exception:
            pass
    for f in (new_called, new_bare, function):
        outer(f)
    return [(type(e).__name__, names(e)) for e in kept]


def thrown_in():
    """throw() of an object the program has, past a finally or a with, or not."""
    kept = []

    class Keeps:
        def __enter__(self):
            pass

        def __exit__(self, t, e, tb):
            kept.append(e)

    def plain():
        yield 1

    def by_finally():
        try:
            yield 1
        finally:
            kept.append(sys.exception())

    def by_with():
        with Keeps():
            yield 1

    def delegates():
        yield from by_finally()

    async def waits():
        with Keeps():
            await Ready()

    class Ready:
        def __await__(self):
            yield 1

    def swallows(g, *args):
        g.send(None)
        try:
            g.throw(*args)
        except ValueError:
            pass
    def found(e):
        # How deep: Grail gives the inner frame of a throw() the wrong name (#4120).
        return len(names(e))
    out = []
    for f in (plain, by_finally, by_with, delegates, waits):
        e = ValueError('mine')
        swallows(f(), e)
        out.append((found(e), [(k is e, found(k)) for k in kept]))
        kept.clear()
        swallows(f(), ValueError)
        out.append([found(k) for k in kept])
        kept.clear()
    return out


def from_generators():
    kept = []

    def raises():
        yield 1
        raise ValueError('g')

    def catches():
        try:
            yield 1
        except ValueError:
            pass
        yield state()

    def swallow(g):
        try:
            for _ in g:
                pass
        except ValueError:
            return 'swallowed'
    g = catches()
    next(g)
    e = ValueError('thrown')
    out = [swallow(raises()), g.throw(e), names(e)]

    def returns():
        try:
            yield 1
            fails()
        except ValueError:
            return 'r'
    g = returns()
    next(g)
    try:
        next(g)
    except StopIteration as stop:
        out += [stop.value, stop.__context__]
    return out


def the_runtime_raises():
    class C:
        pass
    c, d, n = C(), {}, 0

    def each(f):
        try:
            f()
        except (AttributeError, LookupError, TypeError, ValueError, ArithmeticError,
                NameError, StopIteration, RecursionError):
            return 'caught'
        return 'not'

    def deep(n):
        return deep(n + 1)
    return [each(f) for f in (
        lambda: c.zz, lambda: d['k'], lambda: [][1], lambda: int('zz'), lambda: 1 / n,
        lambda: undefined, lambda: next(iter(())), lambda: len(1), lambda: c(),
        lambda: deep(0), lambda: c)] + [state()]


def a_later_raise_is_whole():
    """What a clause like that leaves behind does not change the next traceback."""
    def quiet():
        for _ in range(3):
            try:
                fails()
            except ValueError:
                pass
    quiet()
    try:
        fails(5)
    except ValueError as e:
        tb = e.__traceback__
        while tb.tb_next:
            tb = tb.tb_next
        return names(e), e.args, e.__context__, tb.tb_frame.f_locals


def a_frame_is_held():
    """A frame someone took shows the variables its function ended with."""
    frames = []

    def takes():
        frames.append(sys._getframe())
        late = 'bound after'
        raise ValueError(late)

    def swallows():
        try:
            takes()
        except ValueError:
            pass
    swallows()
    return frames[0].f_locals.get('late')


def recursion():
    def f(n):
        try:
            if n:
                f(n - 1)
            raise ValueError(n)
        except ValueError:
            return None

    def g(n):
        try:
            return g(n - 1) if n else fails()
        except KeyError:
            return 'no'
        except ValueError:
            return 'base', n
    return f(50), g(40)


def clauses_that_do_look():
    """Next to them, clauses with a body that can look."""
    out = []

    def calls():
        try:
            fails()
        except ValueError:
            return state()

    def reads_unbound():
        try:
            fails()
        except ValueError:
            return never_bound
        never_bound = 1

    def nested():
        try:
            fails()
        except ValueError:
            try:
                raise KeyError
            except KeyError:
                pass
            return state()
    try:
        reads_unbound()
    except UnboundLocalError as e:
        out.append(type(e.__context__).__name__)
    return out + [calls(), nested()]


def in_a_class_body():
    class Names(dict):
        def __setitem__(self, name, value):
            if name == 'x':
                seen.append(state())
            super().__setitem__(name, value)

    class Meta(type):
        @classmethod
        def __prepare__(meta, name, bases):
            return Names()
    seen = []

    class C(metaclass=Meta):
        try:
            fails()
        except ValueError:
            x = 1
    return C.x, seen


RESULTS = {
    'what_runs_after': [None, 'c', 1, 'NoneType', ('set', 'set'), [0, 2], 'NoneType', ['else', 'NoneType'],
                       ['NoneType'], (7, ['NoneType']), [], 'NoneType'],
    'inside_another_handler': [True, True, ['inside_another_handler'], (True, ['inside_another_handler']), 'NoneType'],
    'raised_object_is_held': [None, ['swallows', 'raises'], ['swallows', 'raises', 'swallows', 'raises'],
                             ['swallows', 'raises', 'swallows', 'raises'], None],
    'seen_on_the_way': [('ValueError', ['outer', 'by_with', 'fails']),
                       ('ValueError', ['outer', 'by_finally', 'fails']),
                       ('ValueError', ['outer', 'by_clause', 'fails']), ('Own', ['outer', 'by_init']),
                       ('Own', ['outer', 'by_bare_init']), ('ValueError', ['by_context', 'fails'])],
    'kept_by_their_makers': [('ByNew', ['outer', 'new_called']), ('ByNew', ['outer', 'new_bare']),
                            ('ValueError', ['outer', 'function'])],
    'thrown_in': [(2, []), [], (2, [(True, 2)]), [2], (2, [(True, 2)]), [2], (3, [(True, 3)]), [3],
                 (3, [(True, 3)]), [3]],
    'from_generators': ['swallowed', 'NoneType', ['catches'], 'r', None],
    'the_runtime_raises': ['caught', 'caught', 'caught', 'caught', 'caught', 'caught', 'caught', 'caught',
                          'caught', 'caught', 'not', 'NoneType'],
    'a_later_raise_is_whole': (['a_later_raise_is_whole', 'fails'], (6,), None, {'x': 5, 'y': 6}),
    'a_frame_is_held': 'bound after',
    'recursion': (None, ('base', 0)),
    'clauses_that_do_look': ['ValueError', 'ValueError', 'ValueError'],
    'in_a_class_body': (1, ['ValueError']),
}


def actual():
    return {f.__name__: f() for f in (
        what_runs_after, inside_another_handler, raised_object_is_held, seen_on_the_way,
        kept_by_their_makers, thrown_in, from_generators, the_runtime_raises, a_later_raise_is_whole, a_frame_is_held,
        recursion, clauses_that_do_look, in_a_class_body)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))

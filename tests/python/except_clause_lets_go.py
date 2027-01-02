import gc
import sys
import traceback
import weakref

r = {}


class Held:
    pass


def outer_freed(make):
    """make() answers a function while an exception is being handled here; is
    that exception freed though the function lives?"""
    def run():
        held = Held()
        ref = weakref.ref(held)
        try:
            raise LookupError(held)
        except LookupError:
            kept = make()
        return kept, ref
    kept, ref = run()
    gc.collect()
    return ref() is None, kept()


def own_freed(make):
    """make(box) raises the exception in box and answers a function."""
    def run():
        held = Held()
        return make([ValueError(held)]), weakref.ref(held)
    kept, ref = run()
    gc.collect()
    return ref() is None, kept()


def def_in_clause():
    x = 1
    try:
        int('q')
    except ValueError:
        def inner():
            return x
    return inner


def lambda_returned():
    x = 2
    try:
        int('q')
    except ValueError:
        return lambda: x


def nested_clauses():
    x = 3
    try:
        int('q')
    except (ValueError, TypeError):
        try:
            1 / 0
        except ZeroDivisionError as e:
            text = str(e)

            def inner():
                return x, text
            return inner


def bare_except():
    x = 4
    try:
        int('q')
    except:
        def inner():
            return x
        return inner


def star_clause():
    x = 5
    try:
        raise ExceptionGroup('g', [ValueError(1)])
    except* ValueError as group:
        n = len(group.exceptions)

        def inner():
            return x, n
    return inner


def finally_in_clause():
    x = 6
    try:
        int('q')
    except ValueError:
        try:
            pass
        finally:
            def inner():
                return x
    return inner


def method_in_clause():
    try:
        int('q')
    except ValueError:
        class C:
            def m(self):
                return 7
        return C().m


def in_a_loop():
    made = []
    for i in range(3):
        try:
            int('q')
        except ValueError:
            made.append(lambda i=i: i)
            continue
    return lambda: [f() for f in made]


r['outer'] = {f.__name__: outer_freed(f) for f in (
    def_in_clause, lambda_returned, nested_clauses, bare_except, star_clause,
    finally_in_clause, method_in_clause, in_a_loop)}


def own_plain(box):
    x = 1
    try:
        raise box.pop()
    except ValueError:
        def inner():
            return x
    return inner


def own_named(box):
    x = 2
    try:
        raise box.pop()
    except ValueError as e:
        n = len(e.args)

        def inner():
            return x, n
    return inner


def own_reraised(box):
    made = []
    x = 3

    def run():
        try:
            raise box.pop()
        except ValueError:
            made.append(lambda: x)
            raise
    try:
        run()
    except ValueError:
        pass
    return made[0]


def own_star(box):
    x = 4
    try:
        raise box.pop()
    except* ValueError as group:
        n = len(group.exceptions)

        def inner():
            return x, n
    return inner


r['own'] = {f.__name__: own_freed(f) for f in (
    own_plain, own_named, own_reraised, own_star)}


# What a handler does is the same.

def bare_raise_after_a_nested_handler():
    try:
        try:
            raise ValueError('first')
        except ValueError:
            try:
                raise KeyError('second')
            except KeyError:
                pass
            raise
    except ValueError as e:
        return repr(e), repr(e.__context__)


def bare_raise_in_both():
    log = []
    try:
        try:
            raise ValueError('first')
        except ValueError as e:
            try:
                try:
                    raise KeyError('second')
                except KeyError:
                    raise
            except KeyError as k:
                log.append((repr(k), repr(k.__context__)))
            log.append(repr(sys.exception()))
            raise
    except ValueError as again:
        log.append(repr(again))
    return log, sys.exception()


def name_is_deleted():
    try:
        raise ValueError(1)
    except ValueError as e:
        inside = repr(e)
    try:
        e
    except UnboundLocalError as u:
        return inside, str(u)


def handler_in_a_generator():
    def body():
        try:
            raise ValueError('mine')
        except ValueError as e:
            yield repr(sys.exception())
            yield repr(e)
            raise
    gen = body()
    got = [next(gen), next(gen)]
    try:
        next(gen)
    except ValueError as e:
        got.append(repr(e))
    return got


def raise_in_a_star_clause():
    try:
        try:
            raise ExceptionGroup('g', [ValueError(1), KeyError(2)])
        except* ValueError:
            raise
    except ExceptionGroup as e:
        return repr(e)


def left_by_break_and_return():
    def run(n):
        for i in range(3):
            try:
                raise ValueError(i)
            except ValueError as e:
                if i == n:
                    return repr(e), repr(sys.exception())
                if i == 1:
                    break
        return 'broke', sys.exception()
    return [run(n) for n in (0, 1, 2)]


def names_in_the_handlers_frame():
    a = 1
    frame = None
    try:
        raise ValueError(1)
    except ValueError as e:
        frame = sys._getframe()
        return sorted(locals()), sorted(frame.f_locals), sorted(
            e.__traceback__.tb_frame.f_locals)


def recursion():
    def down(n):
        try:
            raise ValueError(n)
        except ValueError as e:
            if n:
                below = down(n - 1)
            else:
                below = []
            return below + [(repr(e), repr(e.__context__), repr(sys.exception()))]
    return down(2)


r['same'] = {f.__name__: f() for f in (
    bare_raise_after_a_nested_handler, bare_raise_in_both, name_is_deleted,
    handler_in_a_generator, raise_in_a_star_clause, left_by_break_and_return,
    names_in_the_handlers_frame, recursion)}

EXPECTED = {
    'outer': {'def_in_clause': (True, 1), 'lambda_returned': (True, 2), 'nested_clauses': (True, (3, 'division by zero')), 'bare_except': (True, 4), 'star_clause': (True, (5, 1)), 'finally_in_clause': (True, 6), 'method_in_clause': (True, 7), 'in_a_loop': (True, [0, 1, 2])},
    'own': {'own_plain': (True, 1), 'own_named': (True, (2, 1)), 'own_reraised': (True, 3), 'own_star': (True, (4, 1))},
    'same': {'bare_raise_after_a_nested_handler': ("ValueError('first')", 'None'), 'bare_raise_in_both': ([("KeyError('second')", "ValueError('first')"), "ValueError('first')", "ValueError('first')"], None), 'name_is_deleted': ('ValueError(1)', "cannot access local variable 'e' where it is not associated with a value"), 'handler_in_a_generator': ["ValueError('mine')", "ValueError('mine')", "ValueError('mine')"], 'raise_in_a_star_clause': "ExceptionGroup('g', [ValueError(1), KeyError(2)])", 'left_by_break_and_return': [('ValueError(0)', 'ValueError(0)'), ('ValueError(1)', 'ValueError(1)'), ('broke', None)], 'names_in_the_handlers_frame': (['a', 'e', 'frame'], ['a', 'e', 'frame'], ['a', 'e', 'frame']), 'recursion': [('ValueError(0)', 'ValueError(1)', 'ValueError(0)'), ('ValueError(1)', 'ValueError(2)', 'ValueError(1)'), ('ValueError(2)', 'None', 'ValueError(2)')]},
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

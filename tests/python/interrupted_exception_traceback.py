"""The traceback of an exception a finally interrupted (#3698).

It goes from the raise out to the function with the finally, whether the clause
raises, or only looks at the exception.
"""
import sys


def names(e):
    out = []
    tb = e.__traceback__
    while tb is not None:
        frame = tb.tb_frame
        out.append((frame.f_code.co_name, frame.f_locals.get('n', '-'),
                    LINES[tb.tb_lineno - 1].strip()))
        tb = tb.tb_next
    return out


def run(f, *args):
    """What f raises, then each __context__."""
    try:
        f(*args)
    except Exception as e:
        out = [names(e)[1:]]
        while e.__context__ is not None:
            e = e.__context__
            out.append(names(e))
        return out


def leaf(n):
    raise KeyError(n)


def simple(n):
    try:
        leaf(n + 1)
    finally:
        raise ValueError


def outer(n):
    simple(n + 1)


def own_raise(n):
    try:
        raise KeyError
    finally:
        raise ValueError


def called(n):
    try:
        leaf(n + 1)
    finally:
        thrower(n + 5)


def thrower(n):
    raise ValueError


def recursive(n):
    try:
        if n:
            recursive(n - 1)
        else:
            raise KeyError
    finally:
        raise ValueError


SEEN = []


def looks(n):
    try:
        leaf(n + 1)
    finally:
        SEEN.append(names(sys.exception()))


def caught_inside(n):
    try:
        leaf(n + 1)
    finally:
        try:
            thrower(n + 5)
        except ValueError as e:
            SEEN.append(names(e.__context__))


def two(n):
    try:
        try:
            leaf(n + 1)
        finally:
            raise ValueError
    finally:
        raise TypeError


def reraised(n):
    try:
        try:
            leaf(n + 1)
        except KeyError:
            raise
    finally:
        raise ValueError


def passes(n):
    try:
        reraises_inside(n + 1)
    finally:
        raise ValueError


def reraises_inside(n):
    try:
        leaf(n + 1)
    except KeyError:
        raise


def through(n):
    try:
        middle(n + 1)
    finally:
        raise ValueError


def middle(n):
    try:
        leaf(n + 1)
    finally:
        pass


def closure(n):
    def inner(n):
        try:
            leaf(n + 1)
        finally:
            raise ValueError
    inner(n + 1)


class Tree:
    def walk(self, n):
        try:
            leaf(n + 1)
        finally:
            raise ValueError


def gen(n):
    try:
        yield n
        leaf(n + 1)
    finally:
        raise ValueError


def over_gen(n):
    try:
        for i in plain_gen(n + 1):
            pass
    finally:
        raise ValueError


def plain_gen(n):
    yield n
    leaf(n + 1)


def from_none(n):
    try:
        leaf(n + 1)
    finally:
        raise ValueError from None


def in_except(n):
    try:
        leaf(n + 1)
    except KeyError:
        try:
            thrower(n + 5)
        finally:
            raise TypeError


def looked(f, *args):
    SEEN.clear()
    after = run(f, *args)
    return SEEN[0], after


with open(__file__) as _f:
    LINES = _f.read().split('\n')

LEAF = 'raise KeyError(n)'
CALL = 'leaf(n + 1)'
VALUE = 'raise ValueError'

CHECKS = [
    ('simple', lambda: run(simple, 1),
     [[('simple', 1, VALUE)], [('simple', 1, CALL), ('leaf', 2, LEAF)]]),
    ('outer', lambda: run(outer, 1),
     [[('outer', 1, 'simple(n + 1)'), ('simple', 2, VALUE)],
      [('simple', 2, CALL), ('leaf', 3, LEAF)]]),
    ('own raise', lambda: run(own_raise, 1),
     [[('own_raise', 1, VALUE)], [('own_raise', 1, 'raise KeyError')]]),
    ('called', lambda: run(called, 1),
     [[('called', 1, 'thrower(n + 5)'), ('thrower', 6, VALUE)],
      [('called', 1, CALL), ('leaf', 2, LEAF)]]),
    ('recursive', lambda: run(recursive, 2),
     [[('recursive', 2, VALUE)],
      [('recursive', 2, 'recursive(n - 1)'), ('recursive', 1, VALUE)],
      [('recursive', 1, 'recursive(n - 1)'), ('recursive', 0, VALUE)],
      [('recursive', 0, 'raise KeyError')]]),
    ('looks', lambda: looked(looks, 1),
     ([('looks', 1, CALL), ('leaf', 2, LEAF)],
      [[('looks', 1, CALL), ('leaf', 2, LEAF)]])),
    ('caught inside', lambda: looked(caught_inside, 1),
     ([('caught_inside', 1, CALL), ('leaf', 2, LEAF)],
      [[('caught_inside', 1, CALL), ('leaf', 2, LEAF)]])),
    ('two', lambda: run(two, 1),
     [[('two', 1, 'raise TypeError')], [('two', 1, VALUE)],
      [('two', 1, CALL), ('leaf', 2, LEAF)]]),
    ('reraised', lambda: run(reraised, 1),
     [[('reraised', 1, VALUE)], [('reraised', 1, CALL), ('leaf', 2, LEAF)]]),
    ('passes', lambda: run(passes, 1),
     [[('passes', 1, VALUE)],
      [('passes', 1, 'reraises_inside(n + 1)'), ('reraises_inside', 2, CALL),
       ('leaf', 3, LEAF)]]),
    ('through', lambda: run(through, 1),
     [[('through', 1, VALUE)],
      [('through', 1, 'middle(n + 1)'), ('middle', 2, CALL),
       ('leaf', 3, LEAF)]]),
    ('closure', lambda: run(closure, 1),
     [[('closure', 1, 'inner(n + 1)'), ('inner', 2, VALUE)],
      [('inner', 2, CALL), ('leaf', 3, LEAF)]]),
    ('method', lambda: run(Tree().walk, 1),
     [[('walk', 1, VALUE)], [('walk', 1, CALL), ('leaf', 2, LEAF)]]),
    ('generator', lambda: run(list, gen(1)),
     [[('gen', 1, VALUE)], [('gen', 1, CALL), ('leaf', 2, LEAF)]]),
    ('over a generator', lambda: run(over_gen, 1),
     [[('over_gen', 1, VALUE)],
      [('over_gen', 1, 'for i in plain_gen(n + 1):'), ('plain_gen', 2, CALL),
       ('leaf', 3, LEAF)]]),
    ('from None', lambda: run(from_none, 1),
     [[('from_none', 1, 'raise ValueError from None')],
      [('from_none', 1, CALL), ('leaf', 2, LEAF)]]),
    ('in an except', lambda: run(in_except, 1),
     [[('in_except', 1, 'raise TypeError')],
      [('in_except', 1, 'thrower(n + 5)'), ('thrower', 6, VALUE)],
      [('in_except', 1, CALL), ('leaf', 2, LEAF)]]),
]


RESULTS = {}
for _label, _f, _want in CHECKS:
    try:
        _got = _f()
    except BaseException as _e:
        _got = type(_e).__name__, str(_e)
    RESULTS[_label] = _got == _want or 'got: %s want: %r' % (repr(_got)[:600], _want)


def mismatches():
    return [label + ' ' + got for label, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for label, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', label, '' if got is True else got)

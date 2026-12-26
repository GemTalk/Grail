"""A generator expression has a frame of its own, ``<genexpr>``, as in
CPython (#2394).

Its body runs as a block of the scope that holds it, so Grail's frame walks
found that block's home and named the frame after the enclosing def, or
after a module statement helper at module scope (``___irModStmt_1___``).
``sys._getframe()`` inside one answered the def's name, a traceback through
one listed the def twice, and ``inspect.getsource`` of the frame read the
whole def: test_inspect's TestBuggyCases.test_generator_expression.

The frame is now named ``<genexpr>`` and its code is the generator's
``gi_code``.  A generator FUNCTION is a control: its frame was already right.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import inspect
import sys
import traceback

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def tb_names(e):
    """The traceback's frames as (name, line)."""
    return [(f.name, f.lineno) for f in traceback.extract_tb(e.__traceback__)]


def raise_in_def():
    try:
        list(1 // p for p in [0])
    except ZeroDivisionError as e:
        return tb_names(e)


r['a traceback through one in a def'] = raise_in_def()

try:
    list(1 // p for p in [0])
except ZeroDivisionError as e:
    r['a traceback through one at module scope'] = tb_names(e)


class C:
    def method(self):
        try:
            list({}[k] for k in ['key'])
        except KeyError as e:
            return tb_names(e)


r['a traceback through one in a method'] = C().method()


def frame_in_def():
    g = (sys._getframe() for _ in [1])
    f = next(g)
    return [f.f_code.co_name, f.f_code is g.gi_code, f.f_code.co_qualname,
            f.f_lineno - f.f_code.co_firstlineno]


r['the frame inside, in a def'] = frame_in_def()

g_mod = (sys._getframe() for _ in [1])
f_mod = next(g_mod)
r['the frame inside, at module scope'] = [
    f_mod.f_code.co_name, f_mod.f_code is g_mod.gi_code, f_mod.f_code.co_qualname]


def nested():
    inner = list(list(sys._getframe() for q in [1]) for p in [1])[0][0]
    return [inner.f_code.co_name]


r['nested generator expressions'] = nested()


def consumer():
    return list((sys._getframe().f_back.f_code.co_name,
                 sys._getframe().f_code.co_name) for _ in [1])


r['while it runs, its caller is the consumer'] = consumer()


def nested_running():
    return list(list((sys._getframe().f_code.co_name,
                      sys._getframe().f_back.f_code.co_name,
                      sys._getframe().f_back.f_back.f_code.co_name) for q in [1])
                for p in [1])


r['a nested one runs inside the outer one'] = nested_running()


def source_of_frame():
    ge = (
        inspect.currentframe()
        for i in [1]
    )
    frame = next(ge)
    lines, start = inspect.getsourcelines(frame)
    return [start - source_of_frame.__code__.co_firstlineno, len(lines),
            lines[0].strip(), lines[-1].strip()]


r['inspect.getsourcelines of its frame'] = source_of_frame()

lam = lambda: list((sys._getframe().f_code.co_name,
                    sys._getframe().f_back.f_code.co_name) for _ in [1])
r['inside a lambda'] = lam()


def gen():
    yield sys._getframe()


def gen_raises():
    yield 1 // 0


def generator_function():
    g = gen()
    f = next(g)
    try:
        list(gen_raises())
    except ZeroDivisionError as e:
        names = [n for n, _ in tb_names(e)]
    return [f.f_code.co_name, f.f_code is gen.__code__, names]


r['control: a generator function'] = generator_function()


def list_comprehension():
    return [sys._getframe().f_code.co_name for _ in [1]]


r['control: a list comprehension is inlined'] = list_comprehension()


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a nested one runs inside the outer one': [[('<genexpr>', '<genexpr>', 'nested_running')]],
    'a traceback through one at module scope': [('<module>', 48), ('<genexpr>', 48)],
    'a traceback through one in a def': [('raise_in_def', 40), ('<genexpr>', 40)],
    'a traceback through one in a method': [('method', 56), ('<genexpr>', 56)],
    'control: a generator function': ['gen', True, ['generator_function', 'gen_raises']],
    'control: a list comprehension is inlined': ['list_comprehension'],
    'inside a lambda': [('<genexpr>', '<lambda>')],
    'inspect.getsourcelines of its frame': [1, 4, 'ge = (', ')'],
    'nested generator expressions': ['<genexpr>'],
    'the frame inside, at module scope': ['<genexpr>', True, '<genexpr>'],
    'the frame inside, in a def': ['<genexpr>', True, 'frame_in_def.<locals>.<genexpr>', 0],
    'while it runs, its caller is the consumer': [('consumer', '<genexpr>')],
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

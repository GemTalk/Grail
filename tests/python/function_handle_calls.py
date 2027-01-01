"""A function that came from another module, ``from m import f'', goes on meaning
what Python means by it after Grail has remembered what its calls came to
(#3999).

Verified by running this file with CPython.
"""
import gc
import importlib
import os
import shutil
import sys
import tempfile
from os.path import basename, join
from unittest import mock

RESULTS = {}

SOURCE = '''
def none(): return 'none'
def one(a): return 'one', a
def two(a, b): return 'two', a, b
def four(a, b, c, d): return a + b + c + d
def dflt(a, b=7): return 'dflt', a, b
def alld(a=1, b=2): return a, b
def star(*a): return a
def kw(**k): return k
def both(a, *b, c=3, **k): return a, b, c, k
def kwonly(a, *, c): return a, c
def count(n): return n if n <= 0 else other(n - 1) + 1
def other(n): return count(n)
def gen(n):
    for i in range(n):
        yield i
def rebind(name, value): globals()[name] = value
def call_one(x): return one(x)
def bad(x): return x.nope
def change(x):
    global one
    one = lambda a: ('changed', a)
    return x
'''

FOLDER = tempfile.mkdtemp()
NAMES = iter(range(1000))


def fresh(source=SOURCE):
    """A newly imported module, and the file it came from."""
    name = 'zz_handles_%d' % next(NAMES)
    path = os.path.join(FOLDER, name + '.py')
    with open(path, 'w') as f:
        f.write(source)
    sys.path.insert(0, FOLDER)
    try:
        importlib.invalidate_caches()
        return importlib.import_module(name), path
    finally:
        sys.path.remove(FOLDER)


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = (type(e).__name__, str(e))
    RESULTS[name] = (type(got) is type(expected) and got == expected) or ascii(got)


def shapes(m):
    none, one, two, four, dflt, alld, star, kw, both, kwonly = (
        m.none, m.one, m.two, m.four, m.dflt, m.alld, m.star, m.kw, m.both, m.kwonly)
    for _ in range(3):
        r = [none(), one(1), one(a=2), two(1, 2), two(1, b=3), four(1, 2, 3, 4), dflt(1), dflt(1, 2), dflt(1, b=5),
             alld(), alld(5), alld(5, 6), alld(b=9), star(), star(1), star(1, 2, 3), star(1, 2, 3, 4, 5),
             kw(), kw(x=1), both(1), both(1, 2, 3), both(1, c=4, z=5), kwonly(1, c=2)]
    return r


SHAPES = ['none', ('one', 1), ('one', 2), ('two', 1, 2), ('two', 1, 3), 10, ('dflt', 1, 7), ('dflt', 1, 2), ('dflt', 1, 5),
          (1, 2), (5, 2), (5, 6), (1, 9), (), (1,), (1, 2, 3), (1, 2, 3, 4, 5),
          {}, {'x': 1}, (1, (), 3, {}), (1, (2, 3), 3, {}), (1, (), 4, {'z': 5}), (1, 2)]
check('shapes', lambda: shapes(fresh()[0]), SHAPES)


def after_collect():
    m, _ = fresh()
    first = shapes(m)
    gc.collect()
    return first == shapes(m)


check('after_collect', after_collect, True)


def rebound_in_its_module():
    """The name this module holds keeps the old function; the module's own calls
    and a new read get the new one."""
    m, _ = fresh()
    one = m.one
    warm = [one(i) for i in range(3)][-1], [m.call_one(i) for i in range(3)][-1]
    m.one = lambda a: ('new', a)
    got = one(1), m.one(1), m.call_one(1)
    m.rebind('one', lambda a: ('newer', a))
    return warm, got, (one(1), m.one(1), m.call_one(1))


check('rebound_in_its_module', rebound_in_its_module, (
    (('one', 2), ('one', 2)), (('one', 1), ('new', 1), ('new', 1)), (('one', 1), ('newer', 1), ('newer', 1))))


def rebound_here():
    m, _ = fresh()
    f = m.one
    got = []
    for i in range(6):
        got.append(f(i))
        if i == 2:
            f = m.star
        if i == 4:
            f = len
            got.append(f('abc'))
            f = m.one
    return got


check('rebound_here', rebound_here, [('one', 0), ('one', 1), ('one', 2), (3,), (4,), 3, ('one', 5)])


def deleted():
    m, _ = fresh()
    one = m.one
    for i in range(3):
        one(i), m.one(i)
    del m.one
    got = [one(9)]
    try:
        m.one(1)
    except AttributeError as e:
        got.append(str(e).replace(m.__name__, 'M'))
    return got


check('deleted', deleted, [('one', 9), "module 'M' has no attribute 'one'"])


def reloaded():
    """The module's new function, for a new read."""
    m, path = fresh()
    for i in range(3):
        m.one(i)
    with open(path, 'w') as f:
        f.write(SOURCE.replace("'one', a", "'reloaded one', a, 0"))
    os.utime(path, (2e9, 2e9))
    sys.path.insert(0, FOLDER)
    try:
        m = importlib.reload(m)
    finally:
        sys.path.remove(FOLDER)
    one = m.one
    return [(one(i), m.one(i)) for i in range(3)][-1]


check('reloaded', reloaded, (('reloaded one', 2, 0), ('reloaded one', 2, 0)))


def patched():
    """mock.patch over a library function, and back."""
    warm = [basename('/a/b%d' % i) for i in range(3)]
    with mock.patch('os.path.basename', lambda p: 'patched'):
        got = os.path.basename('/a/b'), basename('/a/b')
    return warm, got, os.path.basename('/a/c'), basename('/a/c')


check('patched', patched, (['b0', 'b1', 'b2'], ('patched', 'b'), 'c', 'c'))


def changed_by_the_argument():
    m, _ = fresh()
    one = m.one
    for i in range(3):
        one(i), m.one(i)
    got = one(m.change(5)), one(6)
    one = m.one
    return got, one(7)


check('changed_by_the_argument', changed_by_the_argument, ((('one', 5), ('one', 6)), ('changed', 7)))


def wrong_count():
    m, _ = fresh()
    shapes(m)
    got = []
    none, one, two, dflt, kwonly = m.none, m.one, m.two, m.dflt, m.kwonly
    for call in (lambda: none(1), lambda: one(), lambda: one(1, 2), lambda: two(1), lambda: two(1, 2, 3),
                 lambda: dflt(), lambda: dflt(1, 2, 3), lambda: one(b=1), lambda: one(1, a=1), lambda: kwonly(1),
                 lambda: none(x=1)):
        for _ in range(2):
            try:
                got.append(call())
            except TypeError as e:
                got.append(str(e))
    return got


check('wrong_count', wrong_count, [m for m in (
    'none() takes 0 positional arguments but 1 was given',
    "one() missing 1 required positional argument: 'a'",
    'one() takes 1 positional argument but 2 were given',
    "two() missing 1 required positional argument: 'b'",
    'two() takes 2 positional arguments but 3 were given',
    "dflt() missing 1 required positional argument: 'a'",
    'dflt() takes from 1 to 2 positional arguments but 3 were given',
    "one() got an unexpected keyword argument 'b'",
    "one() got multiple values for argument 'a'",
    "kwonly() missing 1 required keyword-only argument: 'c'",
    "none() got an unexpected keyword argument 'x'") for _ in range(2)])


def errors_inside():
    m, _ = fresh()
    bad = m.bad
    got = []
    for _ in range(3):
        try:
            bad(1)
        except AttributeError as e:
            got.append((str(e), e.__traceback__.tb_next.tb_frame.f_code.co_name))
    return got


check('errors_inside', errors_inside, [("'int' object has no attribute 'nope'", 'bad')] * 3)


def recursion():
    m, _ = fresh()
    count = m.count
    m.other = count
    return [count(40) for _ in range(3)]


check('recursion', recursion, [40] * 3)


def argument_lists():
    """Splats, a tuple subclass, and the caller's list left alone."""
    m, _ = fresh()
    star, two = m.star, m.two
    got = []
    a = [1, 2]
    for _ in range(3):
        r = star(*a)
        a[0] += 1
        got.append((r, two(*a), two(*(5, 6)), star(*'ab', *a), two(**{'a': 1, 'b': 2})))
    return got


check('argument_lists', argument_lists, [
    ((i, 2), ('two', i + 1, 2), ('two', 5, 6), ('a', 'b', i + 1, 2), ('two', 1, 2)) for i in range(1, 4)])


def passed_on():
    m, _ = fresh()
    return [(list(map(m.one, [1, 2])), sorted([3, 1, 2], key=m.star), list(m.gen(2)), join('a', 'b'))
            for _ in range(3)][-1]


check('passed_on', passed_on, ([('one', 1), ('one', 2)], [1, 2, 3], [0, 1], os.path.join('a', 'b')))


def attributes():
    m, _ = fresh()
    one = m.one
    for i in range(3):
        one(i)
    one.tag = 5
    return one.tag, one(1), one.__name__, one is m.one, one == m.one, one.__module__ == m.__name__


check('attributes', attributes, (5, ('one', 1), 'one', True, True, True))


def new_defaults():
    m, _ = fresh()
    dflt = m.dflt
    warm = [dflt(i) for i in range(3)][-1]
    dflt.__defaults__ = (9,)
    got = dflt(1), m.dflt(1)
    dflt.__defaults__ = None
    try:
        return warm, got, dflt(1)
    except TypeError as e:
        return warm, got, str(e), dflt(1, 2)


check('new_defaults', new_defaults, (
    ('dflt', 2, 7), (('dflt', 1, 9), ('dflt', 1, 9)), "dflt() missing 1 required positional argument: 'b'", ('dflt', 1, 2)))


def two_modules():
    """Two modules with the same source have functions of their own."""
    a, b = fresh()[0], fresh(SOURCE.replace("'one', a", "'b one', a"))[0]
    fa, fb = a.one, b.one
    return [(fa(i), fb(i)) for i in range(3)][-1]


check('two_modules', two_modules, (('one', 2), ('b one', 2)))

shutil.rmtree(FOLDER, ignore_errors=True)


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK ' + name if got is True else 'FAIL %s %s' % (name, got))

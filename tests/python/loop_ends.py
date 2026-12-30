"""How a loop finds the end of its iterator (#3644, #3600).

A loop needs no traceback for the StopIteration that ends it.  Grail signalled
one all the same, and it captured the whole call stack, so a loop cost time in
proportion to the depth of the calls around it.  Native iterators now end a
loop without one.

The first group checks that the cost no longer grows.  The rest check what must
not change: a StopIteration that Python code can see keeps its traceback, one
that ends an iterator early still ends it, and one from anywhere else is not
taken for the end.
"""
import functools
import math
import sys
import time

# ---------------------------------------------------------------- cost


def at(depth, f):
    return at(depth - 1, f) if depth else f()


def best(f):
    low = None
    for _ in range(5):
        start = time.perf_counter()
        for _ in range(200):
            f()
        took = time.perf_counter() - start
        if low is None or took < low:
            low = took
    return low


def grows(f):
    """Does f cost much more under 1,000 calls than under 10?"""
    limit = sys.getrecursionlimit()
    try:
        sys.setrecursionlimit(10000)
    except NotImplementedError:     # Grail's limit is the size of its stack
        return growth(f)
    try:
        return growth(f)
    finally:
        sys.setrecursionlimit(limit)


def growth(f):
    for _ in range(3):      # a loaded machine can slow one round
        shallow = at(10, lambda: best(f))
        deep = at(1000, lambda: best(f))
        if deep < 3 * shallow + 0.0006:
            return False
    return 'from %.1f to %.1f us' % (shallow * 5000, deep * 5000)


L = ['a', 'b']
D = {'a': 1, 'b': 2}


class Sub(list):
    pass


def loop(x):
    def f():
        for _ in x:
            pass
    return f


def gen():
    yield 1


COST = {
    'for list': loop(L),
    'for list subclass': loop(Sub(L)),
    'for tuple': loop((1, 2)),
    'for str': loop('ab'),
    'for dict': loop(D),
    'for items': loop(D.items()),
    'for values': loop(D.values()),
    'for range': loop(range(2)),
    'for set': loop({1, 2}),
    'for enumerate': lambda: [None for _ in enumerate(L)],
    'for zip': lambda: [None for _ in zip(L, L)],
    'for reversed': lambda: [None for _ in reversed(L)],
    'for map': lambda: [None for _ in map(len, L)],
    'for filter': lambda: [None for _ in filter(None, L)],
    'comprehension': lambda: [x for x in L],
    'dict comprehension': lambda: {x: x for x in L},
    'join': lambda: ''.join(L),
    'list': lambda: list(iter(L)),
    'tuple': lambda: tuple(iter(L)),
    'set': lambda: set(iter(L)),
    'any': lambda: any(iter([0, 0])),
    'min': lambda: min(iter([2, 1])),
    'sorted': lambda: sorted(iter([2, 1])),
}

# ---------------------------------------------------------------- iterators


class Count:
    """An iterator in Python; stops with the given exception."""

    def __init__(self, n, error=StopIteration):
        self.n = n
        self.error = error

    def __iter__(self):
        return self

    def __next__(self):
        if self.n == 0:
            raise self.error('done')
        self.n -= 1
        return self.n


class Seq:
    """The old sequence protocol, ended by the given exception."""

    def __init__(self, error):
        self.error = error

    def __getitem__(self, i):
        if i == 2:
            raise self.error
        return i


class RevSeq(Seq):
    def __len__(self):
        return 5

    def __getitem__(self, i):
        if i == 2:
            raise self.error
        return i


def stop(*args):
    raise StopIteration('from a function')


def stop_at_two(x):
    if x == 2:
        raise StopIteration
    return True


def shape(tb):
    """The functions of a traceback, from the outside in."""
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    return names


def raised(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__, str(e), shape(e.__traceback__)


def spent(make):
    """next() on a spent iterator, before and after a loop spent it."""
    def f():
        it = make()
        for _ in it:
            pass
        out = [list(it), next(it, 'default')]
        try:
            next(it)
        except StopIteration as e:
            out.append((e.args, e.value, shape(e.__traceback__)))
        return out
    return f


def returns():
    yield 1
    return 'value'


def return_value_after_next():
    g = returns()
    next(g)
    try:
        next(g)
    except StopIteration as e:
        first = e.value
    try:
        next(g)
    except StopIteration as e:
        return first, e.value


def delegates():
    def outer():
        got = yield from returns()
        yield got
    return list(outer())


def stop_in_generator():
    def g():
        yield 1
        stop()
    try:
        for _ in g():
            pass
    except RuntimeError as e:
        return str(e), type(e.__cause__).__name__, str(e.__cause__)


def error_in_generator():
    def g():
        yield 1
        raise ValueError('mid')
    return [x for x in g()]


def closed():
    g = returns()
    g.close()
    return list(g), [x for x in g], next(g, 'default')


def after_loop(it):
    """A loop leaves off at a break, and the next one goes on from there."""
    for x in it:
        break
    return x, list(it), list(it)


def grown():
    data = [1, 2]
    it = iter(data)
    for _ in it:
        pass
    data.append(3)
    return list(it)


def body_raises():
    for _ in L:
        stop()


def target_raises():
    class T:
        def __setitem__(self, i, v):
            stop()
    for T()[0] in L:
        pass


def shrinking():
    d = dict(D)
    for k in d:
        del d[k]


def changing_set():
    s = {1, 2}
    for x in s:
        s.add(x + 10)


# A subclass's own __next__ is the one a loop runs.
class E(enumerate):
    def __next__(self):
        i, x = super().__next__()
        return i * 10, x


class Z(zip):
    def __next__(self):
        return super().__next__() + ('z',)


class M(map):
    def __next__(self):
        return [super().__next__()]


class F(filter):
    def __next__(self):
        return [super().__next__()]


class R(reversed):
    def __next__(self):
        return [super().__next__()]


class StopsAdding:
    def __add__(self, other):
        stop()
    __radd__ = __add__


class StopsComparing:
    def __lt__(self, other):
        stop()
    __gt__ = __lt__


class StopsTruth:
    def __bool__(self):
        stop()


class StopsKeys:
    def keys(self):
        return ['a']

    def __getitem__(self, k):
        stop()


class StopsHash:
    def __hash__(self):
        stop()


STOPPED = ('StopIteration', 'from a function')


def outside(f):
    """A StopIteration from outside the iterator is an error, not its end."""
    got = raised(f)
    return got[:2] if type(got) is tuple else got


def unpack(it):
    a, b = it
    return a, b


def unpack_star(it):
    a, *b = it
    return a, b


CHECKS = {
    'spent list': (spent(lambda: iter(L)), [[], 'default', ((), None, ['f'])]),
    'spent dict': (spent(lambda: iter(D)), [[], 'default', ((), None, ['f'])]),
    'spent range': (spent(lambda: iter(range(3))), [[], 'default', ((), None, ['f'])]),
    'spent zip': (spent(lambda: zip(L, L)), [[], 'default', ((), None, ['f'])]),
    'spent enumerate': (spent(lambda: enumerate(L)), [[], 'default', ((), None, ['f'])]),
    'spent reversed': (spent(lambda: reversed(RevSeq(IndexError))), [[], 'default', ((), None, ['f'])]),
    'spent generator': (spent(returns), [[], 'default', ((), None, ['f'])]),
    'spent class': (spent(lambda: Count(2)),
                    [[], 'default', (('done',), 'done', ['f', '__next__'])]),
    'return value': (return_value_after_next, ('value', None)),
    'yield from': (delegates, [1, 'value']),
    'stop in generator': (stop_in_generator,
                          ('generator raised StopIteration', 'StopIteration',
                           'from a function')),
    'error in generator': (lambda: raised(error_in_generator),
                           ('ValueError', 'mid', ['raised', 'error_in_generator', 'g'])),
    'closed generator': (closed, ([], [], 'default')),
    'break list': (lambda: after_loop(iter([1, 2, 3])), (1, [2, 3], [])),
    'break generator': (lambda: after_loop(x for x in (1, 2, 3)), (1, [2, 3], [])),
    'break zip': (lambda: after_loop(zip('abc', 'xyz')),
                  (('a', 'x'), [('b', 'y'), ('c', 'z')], [])),
    'grown list': (grown, []),
    'body': (lambda: outside(body_raises), STOPPED),
    'target': (lambda: outside(target_raises), STOPPED),
    'element': (lambda: outside(lambda: [stop() for _ in L]), STOPPED),
    'condition': (lambda: outside(lambda: [x for x in L if stop()]), STOPPED),
    'shrinking dict': (lambda: raised(shrinking),
                       ('RuntimeError', 'dictionary changed size during iteration',
                        ['raised', 'shrinking'])),
    'changing set': (lambda: raised(changing_set),
                     ('RuntimeError', 'Set changed size during iteration',
                      ['raised', 'changing_set'])),
    'class': (lambda: list(Count(3)) + [x for x in Count(2)], [2, 1, 0, 1, 0]),
    'class error': (lambda: raised(lambda: list(Count(2, KeyError)))[:2],
                    ('KeyError', "'done'")),
    'class error in for': (lambda: raised(loop(Count(2, KeyError))),
                           ('KeyError', "'done'", ['raised', 'f', '__next__'])),
    'sequence IndexError': (lambda: [x for x in Seq(IndexError)], [0, 1]),
    'sequence StopIteration': (lambda: [x for x in Seq(StopIteration)], [0, 1]),
    'sequence KeyError': (lambda: outside(lambda: [x for x in Seq(KeyError)]), ('KeyError', '')),
    'reversed StopIteration': (lambda: [x for x in reversed(RevSeq(StopIteration))], [4, 3]),
    'reversed KeyError': (lambda: outside(lambda: [x for x in reversed(RevSeq(KeyError))]),
                          ('KeyError', '')),
    'map function': (lambda: [x for x in map(stop, L)], []),
    'filter predicate': (lambda: [x for x in filter(stop_at_two, [1, 2, 3])], [1]),
    'callable': (lambda: [x for x in iter(Count(3).__next__, 0)], [2, 1]),
    'callable stops': (lambda: [x for x in iter(stop, 0)], []),
    'map two': (lambda: [x for x in map(max, [1, 5, 9], [4, 2])], [4, 5]),
    'zip short': (lambda: [x for x in zip([1, 2, 3], 'ab')], [(1, 'a'), (2, 'b')]),
    'zip none': (lambda: [x for x in zip()], []),
    'zip strict': (lambda: outside(lambda: [x for x in zip([1, 2], 'a', strict=True)]),
                   ('ValueError', 'zip() argument 2 is shorter than argument 1')),
    'zip strict long': (lambda: outside(lambda: [x for x in zip([1], 'ab', strict=True)]),
                        ('ValueError', 'zip() argument 2 is longer than argument 1')),
    'map strict': (lambda: outside(lambda: [x for x in map(max, [1, 2], [1], strict=True)]),
                   ('ValueError', 'map() argument 2 is shorter than argument 1')),
    'enumerate subclass': (lambda: [x for x in E(L)], [(0, 'a'), (10, 'b')]),
    'zip subclass': (lambda: [x for x in Z(L)], [('a', 'z'), ('b', 'z')]),
    'map subclass': (lambda: [x for x in M(len, L)], [[1], [1]]),
    'filter subclass': (lambda: [x for x in F(None, L)], [['a'], ['b']]),
    'reversed subclass': (lambda: [x for x in R(RevSeq(IndexError))], [[4], [3]]),
    'sum': (lambda: outside(lambda: sum([1, StopsAdding()])), STOPPED),
    'min': (lambda: outside(lambda: min([StopsComparing(), StopsComparing()])), STOPPED),
    'max': (lambda: outside(lambda: max(iter([StopsComparing(), StopsComparing()]))), STOPPED),
    'min key': (lambda: outside(lambda: min(L, key=stop)), STOPPED),
    'any': (lambda: outside(lambda: any([StopsTruth()])), STOPPED),
    'all': (lambda: outside(lambda: all([StopsTruth()])), STOPPED),
    'reduce': (lambda: outside(lambda: functools.reduce(stop, L)), STOPPED),
    'dict of mapping': (lambda: outside(lambda: dict(StopsKeys())), STOPPED),
    'dict update': (lambda: outside(lambda: {}.update(StopsKeys())), STOPPED),
    'set': (lambda: outside(lambda: set([StopsHash()])), STOPPED),
    'unpack': (lambda: (unpack(Count(2)), unpack_star(Count(3)), unpack(iter(L))),
               ((1, 0), (2, [1, 0]), ('a', 'b'))),
    'unpack short': (lambda: outside(lambda: unpack(Count(1))),
                     ('ValueError', 'not enough values to unpack (expected 2, got 1)')),
    'unpack long': (lambda: outside(lambda: unpack(Count(3)))[0], 'ValueError'),
    'in': (lambda: (0 in Count(3), 9 in Count(3), 1 in Seq(IndexError)), (True, False, True)),
    'prod': (lambda: math.prod(Count(3)), 0),
    'fromkeys': (lambda: dict.fromkeys(Count(2), 1), {1: 1, 0: 1}),
    'extend': (lambda: (lambda x: (x.extend(Count(2)), x))([])[1], [1, 0]),
    'else': (lambda: at_end(L), 'else'),
}


def at_end(x):
    for _ in x:
        pass
    else:
        return 'else'


def value(check):
    try:
        return check()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


RESULTS = {}
for _n, _f in COST.items():
    _got = value(lambda: grows(_f))
    RESULTS['cost ' + _n] = _got is False or str(_got)
for _n, (_check, _want) in CHECKS.items():
    _got = value(_check)
    RESULTS[_n] = (_got == _want) or ('got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)

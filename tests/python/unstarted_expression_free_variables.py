# Fixture for UnstartedExpressionFreeVariablesTestCase: the frame of a generator
# expression lists its free variables before its first next() (#3155), and after
# it those that only a nested expression reads (#4124).
#
# EXPECTED is CPython 3.14.8's.
import inspect
import sys

r = {}


def unstarted(g):
    got = inspect.getgeneratorlocals(g)
    return [(k, v) for k, v in got.items() if k != '.0'], list(got)[:1], g.gi_code.co_freevars


def one():
    y = 5
    return (i + y for i in range(3))


def several(z):
    a = 1
    b = 2
    unused = 3
    return (i + b + a + z for i in range(3))


def two_deep(q):
    w = 4

    def mid():
        v = 6
        return (i + v + w + q for i in range(3))
    return mid()


def not_in_between(q):
    w = 4

    def mid():
        return (i + w + q for i in range(3))
    return mid()


def three_deep(a):
    def f(b):
        def g(c):
            return (a + b + c + i for i in range(3))
        return g(3)
    return f(2)


def shadowed(x):
    def mid():
        x = 'inner'
        return (x for i in range(3))
    return mid()


def same_name(v):
    def mid(v):
        return (v for i in range(3))
    return mid('mine')


def nested(k):
    return (sum(j + k + i for j in range(2)) for i in range(2))


def in_a_list(k):
    return [(j + k + i for j in range(2)) for i in range(2)][1]


def in_a_lambda(k):
    return (lambda m: (k + m + i for i in range(2)))(7)


def in_a_loop(k):
    for n in range(3):
        try:
            with open(__file__) as f:
                g = (k + n + i for i in range(2))
        finally:
            k += 1
    return g


def nothing():
    return (i for i in range(2))


class C:
    def m(self, p):
        return (p + i for i in range(2))


for f, args in ((one, ()), (several, (9,)), (two_deep, (8,)), (not_in_between, (8,)), (three_deep, (1,)),
                (shadowed, ('outer',)), (same_name, ('outer',)), (nested, (3,)), (in_a_list, (3,)),
                (in_a_lambda, (3,)), (in_a_loop, (3,)), (nothing, ()), (C().m, (4,))):
    g = f(*args)
    r[f.__name__] = unstarted(g)
    first = next(g)
    r[f.__name__ + ': started'] = sorted(inspect.getgeneratorlocals(g))
    r[f.__name__ + ': values'] = [first] + list(g)


def unbound():
    g = (i + late for i in range(3))
    before = list(inspect.getgeneratorlocals(g))
    late = 2
    return before, unstarted(g), list(g)


r['bound later'] = unbound()


def written():
    y = 1
    g = (i + y for i in range(3))
    g.gi_frame.f_locals['y'] = 50
    return y, list(g)


r['written through f_locals'] = written()


def deeper(k, m):
    return ([(j + k for j in range(2)), lambda: m + i][1]() for i in range(2))


g = deeper(1, 2)
r['two nested'] = unstarted(g)
next(g)
r['two nested: started'] = sorted(inspect.getgeneratorlocals(g))

EXPECTED = {
    'one': ([('y', 5)], ['.0'], ('y',)),
    'one: started': ['.0', 'i', 'y'],
    'one: values': [5, 6, 7],
    'several': ([('a', 1), ('b', 2), ('z', 9)], ['.0'], ('a', 'b', 'z')),
    'several: started': ['.0', 'a', 'b', 'i', 'z'],
    'several: values': [12, 13, 14],
    'two_deep': ([('q', 8), ('v', 6), ('w', 4)], ['.0'], ('q', 'v', 'w')),
    'two_deep: started': ['.0', 'i', 'q', 'v', 'w'],
    'two_deep: values': [18, 19, 20],
    'not_in_between': ([('q', 8), ('w', 4)], ['.0'], ('q', 'w')),
    'not_in_between: started': ['.0', 'i', 'q', 'w'],
    'not_in_between: values': [12, 13, 14],
    'three_deep': ([('a', 1), ('b', 2), ('c', 3)], ['.0'], ('a', 'b', 'c')),
    'three_deep: started': ['.0', 'a', 'b', 'c', 'i'],
    'three_deep: values': [6, 7, 8],
    'shadowed': ([('x', 'inner')], ['.0'], ('x',)),
    'shadowed: started': ['.0', 'i', 'x'],
    'shadowed: values': ['inner', 'inner', 'inner'],
    'same_name': ([('v', 'mine')], ['.0'], ('v',)),
    'same_name: started': ['.0', 'i', 'v'],
    'same_name: values': ['mine', 'mine', 'mine'],
    'nested': ([('k', 3)], ['.0'], ('k',)),
    'nested: started': ['.0', 'i', 'k'],
    'nested: values': [7, 9],
    'in_a_list': ([('i', 1), ('k', 3)], ['.0'], ('i', 'k')),
    'in_a_list: started': ['.0', 'i', 'j', 'k'],
    'in_a_list: values': [4, 5],
    'in_a_lambda': ([('k', 3), ('m', 7)], ['.0'], ('k', 'm')),
    'in_a_lambda: started': ['.0', 'i', 'k', 'm'],
    'in_a_lambda: values': [10, 11],
    'in_a_loop': ([('k', 6), ('n', 2)], ['.0'], ('k', 'n')),
    'in_a_loop: started': ['.0', 'i', 'k', 'n'],
    'in_a_loop: values': [8, 9],
    'nothing': ([], ['.0'], ()),
    'nothing: started': ['.0', 'i'],
    'nothing: values': [0, 1],
    'm': ([('p', 4)], ['.0'], ('p',)),
    'm: started': ['.0', 'i', 'p'],
    'm: values': [4, 5],
    'bound later': (['.0'], ([('late', 2)], ['.0'], ('late',)), [2, 3, 4]),
    'written through f_locals': (50, [50, 51, 52]),
    'two nested': ([('k', 1), ('m', 2)], ['.0'], ('k', 'm')),
    'two nested: started': ['.0', 'i', 'k', 'm'],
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

import sys
import types

r = {}
A = 1


def f(): pass


B = 2


def g(): pass


for C in (1,):
    D = 3


class K: pass


def h(): pass


if A:
    def i(): pass
    E = 5
else:
    def never(): pass
try:
    import os as an_import
except ImportError:
    NEVER = 1
else:
    F = 1
finally:
    def in_finally(): pass


def f(): return 'the second f'


with open(__file__) as G:
    H = 1


def rebound(): pass


I = 1
rebound = 2
(J, [L, *M]) = 1, [2, 3]


def deleted(): pass


O = 1
del deleted


def deleted(): pass


match A:
    case 1:
        def in_case(): pass
        P = 1
while True:
    def in_while(): pass
    Q = 1
    break


def last(): pass


MINE = {'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', 'O', 'P', 'Q',
        'NEVER', 'f', 'g', 'h', 'i', 'never', 'an_import', 'in_finally', 'rebound',
        'deleted', 'in_case', 'in_while', 'last'}
G.close()
me = sys.modules[__name__]
r['globals()'] = [n for n in globals() if n in MINE]
r['vars(module)'] = [n for n in vars(me) if n in MINE]
r['items()'] = [n for n, v in vars(me).items() if n in MINE]
r['the same names, in dir()'] = sorted(n for n in dir(me) if n in MINE) == sorted(r['globals()'])
r['the names of the import system'] = [n for n in globals() if n in (
    '__name__', '__doc__', '__package__', '__loader__', '__spec__')]
f()
g()
r['a call moves nothing'] = [n for n in globals() if n in MINE] == r['globals()']
late = 1
r['a name bound later comes last'] = [n for n in globals() if n in MINE or n == 'late'][-2:]


# A module made by hand, and reading __annotate__ of one that has none.
def names(m):
    return list(vars(m))


m = types.ModuleType('fresh', 'doc')
r['a new module'] = names(m)
r['reading __annotate__'] = ('__annotate__' in vars(m), m.__annotate__,
                             '__annotate__' in vars(m), names(m)[-1])
m = types.ModuleType('fresh')
r['reading __annotations__ does not read it'] = m.__annotations__, names(m)[5:]
m = types.ModuleType('fresh')
r['getattr and hasattr'] = getattr(m, '__annotate__', 5), vars(m)['__annotate__']
m = types.ModuleType('fresh')
m.__annotations__ = {'a': 1}
r['after an assignment to __annotations__'] = names(m)[5:], m.__annotate__, names(m)[5:]
m.__annotations__ = {}
r['which takes it out again'] = names(m)[5:]


class Sub(types.ModuleType): pass


m = Sub('sub')
r['a subclass'] = m.__annotate__, names(m)

EXPECTED = {
    'globals()': ['A', 'f', 'B', 'g', 'C', 'D', 'K', 'h', 'i', 'E', 'an_import', 'F', 'in_finally', 'G', 'H', 'rebound', 'I', 'J', 'L', 'M', 'O', 'deleted', 'in_case', 'P', 'in_while', 'Q', 'last'],
    'vars(module)': ['A', 'f', 'B', 'g', 'C', 'D', 'K', 'h', 'i', 'E', 'an_import', 'F', 'in_finally', 'G', 'H', 'rebound', 'I', 'J', 'L', 'M', 'O', 'deleted', 'in_case', 'P', 'in_while', 'Q', 'last'],
    'items()': ['A', 'f', 'B', 'g', 'C', 'D', 'K', 'h', 'i', 'E', 'an_import', 'F', 'in_finally', 'G', 'H', 'rebound', 'I', 'J', 'L', 'M', 'O', 'deleted', 'in_case', 'P', 'in_while', 'Q', 'last'],
    'the same names, in dir()': True,
    'the names of the import system': ['__name__', '__doc__', '__package__', '__loader__', '__spec__'],
    'a call moves nothing': True,
    'a name bound later comes last': ['last', 'late'],
    'a new module': ['__name__', '__doc__', '__package__', '__loader__', '__spec__'],
    'reading __annotate__': (False, None, True, '__annotate__'),
    'reading __annotations__ does not read it': ({}, ['__annotations__']),
    'getattr and hasattr': (None, None),
    'after an assignment to __annotations__': (['__annotations__'], None, ['__annotations__', '__annotate__']),
    'which takes it out again': ['__annotations__'],
    'a subclass': (None, ['__name__', '__doc__', '__package__', '__loader__', '__spec__', '__annotate__']),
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

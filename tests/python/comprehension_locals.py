"""locals(), vars() and dir() in a comprehension at module level (#2396)."""
import sys

r = {}
x = 1

r['locals'] = [sorted(locals()) for p in [1]]
r['dir'] = [dir() for p in [1]]
r['vars'] = [sorted(vars()) for p in [1]]
r['is globals'] = [vars() is globals() for p in [1]]
r['two fors'] = [sorted(locals()) for p in [1] for q in [2]]
r['nested'] = [[sorted(locals()) for q in [2]] for p in [1]]
r['dict'] = {p: sorted(locals()) for p in [1]}
r['set'] = {tuple(sorted(locals())) for p in [1]}
r['unpacked'] = [sorted(locals()) for p, (q, *s) in [(1, (2, 3))]]
r['value'] = [locals()['p'] for p in [1, 2]]
r['condition'] = [p for p in [1, 2] if locals()['p'] > 1]
r['walrus'] = [(y := 3, sorted(locals())) for p in [1]]
r['lambda'] = [(lambda: sorted(locals()))() for p in [1]]
r['eval'] = [eval('p + x') for p in [1]]
r['eval locals'] = [eval('p + x', None, locals() | {'x': 5}) for p in [1]]
r['globals'] = ['p' in globals() for p in [1]]
r['source'] = ['p' in locals() and 'x' in locals() for p in [1]]
r['first iterable'] = [p in globals() for p in ['x'] if 'x' in globals()]


class C:
    a = 1
    z = [sorted(locals()) for j in [0]]
    d = [dir() for j in [0]]


r['class'] = (C.z, C.d)


def f(a):
    return [sorted(locals()) for p in [1]], [dir() for p in [1]]


r['def'] = f(1)

EXPECTED = {
    'locals': [['p']],
    'dir': [['p']],
    'vars': [['p']],
    'is globals': [False],
    'two fors': [['p', 'q']],
    'nested': [[['p', 'q']]],
    'dict': {1: ['p']},
    'set': {('p',)},
    'unpacked': [['p', 'q', 's']],
    'value': [1, 2],
    'condition': [2],
    'walrus': [(3, ['p'])],
    'lambda': [[]],
    'eval': [2],
    'eval locals': [6],
    'globals': [False],
    'source': [False],
    'first iterable': [True],
    'class': ([['j']], [['j']]),
    'def': ([['a', 'p']], [['a', 'p']]),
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

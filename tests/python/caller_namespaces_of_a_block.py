"""eval() and exec() with no namespaces, called where one call runs blocks (#3625).

With no globals, eval and exec use the caller's namespaces.  Grail rewrites the
bare call at compile time.  Any other spelling, such as eval(src, None) or
ev = eval; ev(src), looks for the caller when it runs.  There it read only the
innermost block of a loop, a try or a with, which lacks the names that block
does not mention itself.

Each source below runs in a function, a method and a generator, in this module's
own code and in source exec() runs, and is compared with CPython's answer.
"""
import types

G = 'module global'
ev = eval
ex = exec


def ind(text, n):
    return ''.join(' ' * n + line + '\n' for line in text.split('\n'))


# A body that returns once, and what it returns when p is 1.
BODIES = {
    'plain': ('return ev("p")', 1),
    'None': ('return eval("p", None)', 1),
    'for': ('for i in (1,):\n    return ev("(p, i)")', (1, 1)),
    'while': ('while p:\n    return ev("p")', 1),
    'try': ('try:\n    return ev("p")\nfinally:\n    pass', 1),
    'with': ('import io\nwith io.StringIO() as fh:\n    return ev("p")', 1),
    'local in for': ('q = 2\nfor i in (1,):\n    return ev("(p, q)")', (1, 2)),
    'nested loops': ('for i in (1,):\n    for j in (2,):\n        return ev("(p, i, j)")',
                     (1, 1, 2)),
    'comprehension': ('return [ev("(p, x)") for x in (3,)]', [(1, 3)]),
    'lambda': ('return (lambda z: ev("z"))(3)', 3),
    'nested def': ('def g(a):\n    for i in (1,):\n        return ev("(a, i)")\nreturn g(4)',
                   (4, 1)),
    'exec is a copy': ('q = 5\nfor i in (1,):\n    ex("q = 6")\nreturn q', 5),
    'exec reads': ('out = []\nfor i in (1,):\n    exec("out.append(p)", None)\nreturn out', [1]),
    'global': ('for i in (1,):\n    return ev("G")', 'module global'),
    # An except clause, whose exception a function called here raised.
    'except': ('def boom():\n    return 1 / 0\n'
               'try:\n    boom()\nexcept ZeroDivisionError:\n    return ev("p")', 1),
    'except None': ('def boom():\n    return 1 / 0\n'
                    'try:\n    boom()\nexcept ZeroDivisionError:\n    return eval("p", None)', 1),
    'except deep': ('def boom(n):\n    return boom(n - 1) if n else 1 / 0\n'
                    'try:\n    boom(100)\nexcept ZeroDivisionError:\n    return ev("p")', 1),
    'except twice': ('def boom():\n    return 1 / 0\n'
                     'try:\n    boom()\nexcept ZeroDivisionError:\n'
                     '    try:\n        boom()\n    except ZeroDivisionError:\n'
                     '        return ev("p")', 1),
    'finally': ('def boom():\n    return 1 / 0\n'
                'try:\n    try:\n        boom()\n    finally:\n        r = ev("p")\n'
                'except ZeroDivisionError:\n    return r', 1),
    'given locals': ('for i in (1,):\n    return eval("(p, G)", None, {"p": 7})',
                     (7, 'module global')),
}


def function(body):
    return 'def f(p):\n' + ind(body, 4) + 'R = f(1)\n'


def star(body):
    return 'def f(p=1, *a, **k):\n' + ind(body, 4) + 'R = f()\n'


def method(body):
    return 'class K:\n    def m(self, p):\n' + ind(body, 8) + 'R = K().m(1)\n'


def generator(body):
    body = 'yield '.join(body.rsplit('return ', 1))
    return 'def f(p):\n' + ind(body, 4) + 'R = next(f(1))\n'


# Source whose top level makes the call.
TOPS = {
    'for': 'for i in (1,):\n    R = ev("(t, i)")\n',
    'try': 'try:\n    R = ev("t")\nfinally:\n    pass\n',
    'exec binds': 'for i in (1,):\n    exec("c = t", None)\nR = c\n',
    'exec binds in try': 'try:\n    ex("c = t")\nfinally:\n    pass\nR = c\n',
    'lambda': 'R = (lambda z: ev("z"))(3)\n',
}
TOP_WANT = {'for': (9, 1), 'lambda': 3}


def run_one(src):
    ns = {'ev': eval, 'ex': exec, 'G': G, 't': 9}
    exec(src, ns)
    return ns['R']


def run_two(src):
    g, l = {'ev': eval, 'ex': exec, 'G': G}, {'t': 9}
    exec(src, g, l)
    return l['R']


def run_module(src):
    mod = types.ModuleType('caller_namespaces_probe')
    mod.__dict__.update(ev=eval, ex=exec, G=G, t=9)
    exec(src, mod.__dict__)
    return mod.R


def value(check, *args):
    try:
        return check(*args)
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def here_for(p):
    q = 2
    for i in (1,):
        return ev('(p, q, i, G)')


def here_try(p):
    try:
        return eval('(p, G)', None)
    finally:
        pass


def here_comprehension(p):
    return [ev('(p, x)') for x in (3,)]


def here_nested(p):
    def g(a):
        for i in (1,):
            return ev('(a, i, G)')
    return g(4)


def here_exec(p):
    out = []
    for i in (1,):
        exec('new = p; out.append(new)', None)
    return out, 'new' in locals()


def eval_of_its_own(p):
    """A program's own function named eval is a caller like any other."""
    def eval(src):
        for i in (1,):
            return ev(src)
    return eval('src')


def recursive(n):
    for i in (1,):
        if n:
            return recursive(n - 1) + [ev('n')]
    return []


class Here:
    def method(self, p):
        for i in (1,):
            return ev('(self is not None, p, i, G)')

    @classmethod
    def klass(cls, p):
        for i in (1,):
            return ev('(cls.__name__, p)')

    @staticmethod
    def static(p):
        for i in (1,):
            return ev('(p, i)')


def here_generator(p):
    for i in (1,):
        yield ev('(p, i, G)')


def boom(p='of boom', q='of boom'):
    return 1 / 0


def here_except(p):
    q = 2
    try:
        boom()
    except ZeroDivisionError as e:
        return (eval('(p, q, G, type(e).__name__)', None),
                ev('(p, q, G, type(e).__name__)'),
                sorted(ev('locals()')))


def here_except_for(p):
    try:
        boom()
    except ZeroDivisionError as e:
        for i in (1,):
            return [ev('(p, i, x, type(e).__name__)') for x in (3,)]


def here_except_recursive(n):
    """Each activation's clause runs over the frames of the ones inside it."""
    seen = []

    def f(n):
        mine = n * 10
        try:
            if n:
                f(n - 1)
            boom()
        except ZeroDivisionError as e:
            seen.append(ev('(n, mine)'))
            raise
    try:
        f(n)
    except ZeroDivisionError:
        return seen


def top_recursive(n, seen):
    mine = n * 10
    try:
        if n:
            top_recursive(n - 1, seen)
        boom()
    except ZeroDivisionError as e:
        seen.append(ev('(n, mine)'))
        raise


def here_top_recursive():
    seen = []
    try:
        top_recursive(2, seen)
    except ZeroDivisionError:
        return seen


def here_except_star(p):
    try:
        raise ExceptionGroup('g', [ValueError()])
    except* ValueError as e:
        r = ev('(p, type(e).__name__)')
    return r


def here_with_exit(p):
    class C:
        def __enter__(self):
            return self

        def __exit__(self, *info):
            for i in (1,):
                got.append(ev('(i, len(info), info[0].__name__)'))
            return True
    got = []
    with C():
        boom()
    return got, ev('p')


try:
    boom()
except ZeroDivisionError as _e:
    HERE_EXCEPT = ev('(G, type(_e).__name__)')

for _i in (1,):
    HERE_TOP = ev('(G, _i)')
    exec('HERE_BOUND = G', None)

CHECKS = {
    'here for': (here_for, (1,), (1, 2, 1, G)),
    'here try': (here_try, (1,), (1, G)),
    'here comprehension': (here_comprehension, (1,), [(1, 3)]),
    'here nested def': (here_nested, (1,), (4, 1, G)),
    'here except': (here_except, (1,), ((1, 2, G, 'ZeroDivisionError'),
                                        (1, 2, G, 'ZeroDivisionError'), ['e', 'p', 'q'])),
    'here except for': (here_except_for, (1,), [(1, 1, 3, 'ZeroDivisionError')]),
    'here except recursive': (here_except_recursive, (2,), [(0, 0), (1, 10), (2, 20)]),
    'here top recursive': (here_top_recursive, (), [(0, 0), (1, 10), (2, 20)]),
    'here except star': (here_except_star, (1,), (1, 'ExceptionGroup')),
    'here with exit': (here_with_exit, (1,), ([(1, 3, 'ZeroDivisionError')], 1)),
    'here except top': (lambda: HERE_EXCEPT, (), (G, 'ZeroDivisionError')),
    'here exec': (here_exec, (1,), ([1], False)),
    'here method': (Here().method, (1,), (True, 1, 1, G)),
    'here classmethod': (Here.klass, (1,), ('Here', 1)),
    'here staticmethod': (Here.static, (1,), (1, 1)),
    'here generator': (lambda: next(here_generator(1)), (), (1, 1, G)),
    'here top': (lambda: HERE_TOP, (), (G, 1)),
    'here top exec': (lambda: globals().get('HERE_BOUND'), (), G),
    'own eval': (eval_of_its_own, (1,), 'src'),
    'recursive': (recursive, (3,), [1, 2, 3]),
}
for _shape in (function, star, method, generator):
    for _n, (_body, _want) in BODIES.items():
        CHECKS[_shape.__name__ + ' ' + _n] = (run_one, (_shape(_body),), _want)
for _run in (run_one, run_two, run_module):
    for _n, _src in TOPS.items():
        CHECKS[_run.__name__ + ' top ' + _n] = (_run, (_src,), TOP_WANT.get(_n, 9))

RESULTS = {}
for _n, (_check, _args, _want) in CHECKS.items():
    _got = value(_check, *_args)
    RESULTS[_n] = (_got == _want) or ('got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)

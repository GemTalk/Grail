"""A nested scope in exec'd source does not see separate locals (#3617).

exec(src, g, l) and eval(src, g, l) look a name up in l, then g, then the
builtins, but only at the source's top level.  A def, a lambda, a generator
expression or a class body in the source looks a free name up in g and the
builtins.  l is what the caller passed and whatever the source's own top level
binds, so a function it defines cannot see its siblings either.

Each check runs with b in the locals only, c in the globals only and d in both.
"""


def run(src):
    g = {'c': 'gc', 'd': 'gd'}
    l = {'b': 'lb', 'd': 'ld', 'out': []}
    exec(src, g, l)
    return l['r']


def evaluate(src):
    return eval(src, {'c': 'gc', 'd': 'gd'}, {'b': 'lb', 'd': 'ld'})


def undefined(name):
    return "NameError: name '%s' is not defined" % name


EXEC = {
    # Free names of a function.
    'def local': ('def f(): return b\nr = f()', undefined('b')),
    'def global': ('def f(): return c\nr = f()', 'gc'),
    'def both': ('def f(): return d\nr = f(), d', ('gd', 'ld')),
    'def builtin': ('def f(): return len\nr = f() is len', True),
    'def builtin rebound': ('len = 3\ndef f(): return len("ab")\nr = f(), len', (2, 3)),
    'def default': ('def f(x=b): return x\nr = f()', 'lb'),
    'def decorator': ('def f(x): return x\n@f\ndef g(): return 1\nr = g()', 1),
    'def nested': ('def f():\n    def g(): return b\n    return g()\nr = f()', undefined('b')),
    'def own local': ('def f():\n    b = 1\n    return b\nr = f()', 1),
    'def parameter': ('def f(b): return b\nr = f(2)', 2),
    'def closure': ('def f(b):\n    def g(): return b, d\n    return g()\nr = f(2)', (2, 'gd')),
    'def comprehension': ('def f(): return [b for _ in "a"]\nr = f()', undefined('b')),
    'def comprehension target': ('def f(): return [b for b in "a"]\nr = f()', ['a']),
    'def except': ('def f():\n    try: return b\n    except NameError: return "none"\nr = f()',
                   'none'),
    'generator': ('def f(): yield b\nr = list(f())', undefined('b')),
    # What the source binds itself is a local too.
    'sibling value': ('x = 1\ndef f(): return x\nr = f()', undefined('x')),
    'sibling def': ('def f(): return 1\ndef g(): return f()\nr = g()', undefined('f')),
    'recursion': ('def f(n): return n and f(n - 1)\nr = f(1)', undefined('f')),
    'import': ('import math\ndef f(): return math.pi\nr = f()', undefined('math')),
    'loop target': ('for i in (1,):\n    def f(): return i\nr = f()', undefined('i')),
    'top level reads': ('x = 1\nr = x, b, c, d', (1, 'lb', 'gc', 'ld')),
    # A global declaration binds in the globals, where a function sees it.
    'global at top': ('global x\nx = 1\ndef f(): return x\nr = f()', 1),
    'global in def': ('def f():\n    global x\n    x = 1\ndef g(): return x\nf()\nr = g()', 1),
    'globals()': ('globals()["x"] = 1\ndef f(): return x\nr = f()', 1),
    # Lambdas and generator expressions.
    'lambda': ('r = (lambda: b)()', undefined('b')),
    'lambda global': ('r = (lambda: (c, d))()', ('gc', 'gd')),
    'lambda default': ('r = (lambda x=b: x)()', 'lb'),
    'genexpr': ('r = list(b for _ in "a")', undefined('b')),
    'genexpr first iterable': ('r = list(x for x in b)', ['l', 'b']),
    'genexpr second iterable': ('r = list(x for _ in "a" for x in b)', undefined('b')),
    'genexpr both': ('r = list(d for _ in "a")', ['gd']),
    # A comprehension at the top level is inlined, so it is no scope.
    'list comprehension': ('r = [b for _ in "a"]', ['lb']),
    'dict comprehension': ('r = {b: d for _ in "a"}', {'lb': 'ld'}),
    'set comprehension': ('r = {b for _ in "a"}', {'lb'}),
    # Class bodies.
    'class': ('class K:\n    x = b\nr = K.x', undefined('b')),
    'class both': ('class K:\n    x = c, d\nr = K.x', ('gc', 'gd')),
    'class own': ('class K:\n    b = 1\n    x = b\nr = K.x', 1),
    'class base': ('class A: pass\nclass K(A): pass\nr = K.__mro__[1].__name__', 'A'),
    'class sibling': ('class A: pass\nclass K:\n    x = A\nr = K.x', undefined('A')),
    'method': ('class K:\n    def m(self): return b\nr = K().m()', undefined('b')),
    'method both': ('class K:\n    def m(self): return d\nr = K().m()', 'gd'),
    'method class': ('class K:\n    def m(self): return K\nr = K().m()', undefined('K')),
    # A name the class body binds is looked up in the class, then the globals
    # and the builtins (#3636).
    'class own name': ('class K:\n    b = b\nr = K.b', undefined('b')),
    'class own name both': ('class K:\n    d = d\nr = K.d', 'gd'),
    'class own name global': ('class K:\n    c = c\nr = K.c', 'gc'),
    'class own name builtin': ('len = 3\nclass K:\n    len = len\nr = K.len("ab")', 2),
    'class own name sibling': ('x = 1\nclass K:\n    x = x\nr = K.x', undefined('x')),
    'class own name in def': ('def f():\n    class K:\n        d = d\n    return K.d\nr = f()',
                              'gd'),
    'class binds later': ('class K:\n    x = b\n    b = 1\nr = K.x', undefined('b')),
    'class binds later both': ('class K:\n    x = d.upper()\n    d = 1\nr = K.x', 'GD'),
    'class def later': ('class K:\n    x = d\n    def d(self): pass\nr = K.x', 'gd'),
    'class default later': ('class K:\n    def m(self, x=d): return x\n    d = 1\nr = K().m()',
                            'gd'),
    'class augmented': ('class K:\n    b += "x"\nr = K.b', undefined('b')),
    'class conditional': ('class K:\n    if d == "none": d = 1\n    x = d\nr = K.x', 'gd'),
    'class loop': ('class K:\n    for i in "xy": d = d + i\nr = K.d', 'gdxy'),
    'class try': ('class K:\n    try: b = b\n    except NameError: b = "none"\nr = K.b',
                  'none'),
    'class nested': ('class K:\n    d = 1\n    class J:\n        d = d\nr = K.J.d', 'gd'),
    'class swap': ('class K:\n    c, d = d, c\nr = K.c, K.d', ('gd', 'gc')),
    'method reads past class': ('class K:\n    d = 1\n    def m(self): return d\nr = K().m()',
                                'gd'),
}

EVAL = {
    'top': ('b, c, d', ('lb', 'gc', 'ld')),
    'lambda': ('(lambda: b)()', undefined('b')),
    'lambda both': ('(lambda: d)()', 'gd'),
    'genexpr': ('list(b for _ in "a")', undefined('b')),
    'list comprehension': ('[(b, d) for _ in "a"]', [('lb', 'ld')]),
    'walrus': ('[(w := 1), (lambda: w)()]', undefined('w')),
}


def later():
    """The function reads the globals as they are when it runs."""
    g, l = {}, {}
    exec('x = 1\ndef f(): return x', g, l)
    try:
        first = l['f']()
    except NameError as e:
        first = str(e)
    g['x'] = 2
    return first, l['f'](), l['x']


def one_mapping():
    """With one mapping for both, a function sees everything."""
    g = {'b': 1}
    exec('x = 2\ndef f(): return b, x\nr = f()', g)
    return g['r'], eval('(lambda: (b, x))()', g), eval('(lambda: b)()', g, g)


class Mapping:
    """A locals mapping that is no dict at all."""
    def __init__(self, **items):
        self.items = items

    def __getitem__(self, key):
        return self.items[key]

    def __setitem__(self, key, value):
        self.items[key] = value


class SubDict(dict):
    pass


def run_live(kind, src):
    l = kind(b='lb', d='ld')
    exec(src, {'c': 'gc', 'd': 'gd'}, l)
    return l['r']


def evaluate_live(kind, src):
    return eval(src, {'c': 'gc', 'd': 'gd'}, kind(b='lb', d='ld'))


def value(check, *args):
    try:
        return check(*args)
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


CHECKS = {
    'later': (later, (), ("name 'x' is not defined", 2, 1)),
    'one mapping': (one_mapping, (), ((1, 2), (1, 2), 1)),
}
for _kind in (Mapping, SubDict):
    for _n in ('def local', 'def global', 'def both', 'def builtin', 'sibling value',
               'sibling def', 'global in def', 'lambda', 'genexpr', 'class', 'method both',
               'top level reads', 'class own name', 'class own name both',
               'class binds later both'):
        _src, _want = EXEC[_n]
        CHECKS[_kind.__name__ + ' ' + _n] = (run_live, (_kind, _src), _want)
for _kind in (Mapping, SubDict):
    for _n, (_src, _want) in EVAL.items():
        CHECKS[_kind.__name__ + ' eval ' + _n] = (evaluate_live, (_kind, _src), _want)
for _n, (_src, _want) in EXEC.items():
    CHECKS['exec ' + _n] = (run, (_src,), _want)
for _n, (_src, _want) in EVAL.items():
    CHECKS['eval ' + _n] = (evaluate, (_src,), _want)

RESULTS = {}
for _n, (_check, _args, _want) in CHECKS.items():
    _got = value(_check, *_args)
    RESULTS[_n] = (_got == _want) or ('got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)

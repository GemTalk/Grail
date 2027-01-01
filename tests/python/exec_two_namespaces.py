"""exec() and eval() with two namespaces, and in one that is no plain dict.

exec(source, globals, locals) runs the top level of the source as CPython runs a class
body (#2401, #3023, #3800).  A store or a ``del`` there goes to the locals mapping, at
once and through its own methods; a read asks the locals, the globals and the builtins,
in that order, each time.  A def, a lambda, a generator expression and a class body
read the globals and never the locals.  The same holds for one namespace that is not a
plain dict: an imported module's globals(), or a dict subclass.  EXPECTED is CPython
3.14's answer.
"""

r = {}


class Log(dict):
    """A mapping that says what was asked of it."""

    def __init__(self, *args, **kw):
        super().__init__(*args, **kw)
        self.log = []

    def __getitem__(self, key):
        self.log.append('get ' + key)
        return super().__getitem__(key)

    def __setitem__(self, key, value):
        self.log.append('set ' + key)
        super().__setitem__(key, value)

    def __delitem__(self, key):
        self.log.append('del ' + key)
        super().__delitem__(key)


class Plain(dict):
    pass


class Filled(dict):
    def __missing__(self, key):
        if key.startswith('q'):
            return 'filled ' + key
        raise KeyError(key)


class Raising:
    """No dict at all, and no KeyError either."""

    def __getitem__(self, key):
        raise ValueError('get ' + key)

    def __setitem__(self, key, value):
        raise ValueError('set ' + key)

    def __delitem__(self, key):
        raise ValueError('del ' + key)


def shown(value):
    if isinstance(value, (tuple, list)):
        return type(value)(map(shown, value))
    if isinstance(value, dict):
        return {k: shown(v) for k, v in dict.items(value) if k != '__builtins__'}
    if value is None or isinstance(value, (int, str)):
        return value
    return type(value).__name__


def attempt(call):
    try:
        return shown(call())
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def two(source, g, l):
    """What the source did, then the globals and the locals."""
    what = attempt(lambda: exec(source, g, l))
    return [what, shown(g), shown(l)]


SOURCES = {
    # stores and deletes are the locals'
    'del global only': 'del a',
    'del local': 'del b',
    'del then global': 'del b\nc = b',
    'store then del': 'n = 2\ndel n\nr = "n" in locals()',
    'del twice': 'n = 2\ndel n\ndel n',
    'store hides global': 'a = 2\nr = a, globals()["a"]',
    'aug takes the global': 'a += 1\nr = a, globals()["a"]',
    'aug takes the local': 'b += "!"',
    'for': 'for i in 1, 2: pass\nr = i',
    'for unpacking': 'for i, (j, *k) in [(1, (2, 3, 4))]: pass',
    'with': 'class M:\n def __enter__(s): return 3\n def __exit__(s, *a): pass\nwith M() as m: r = m',
    'except': 'try: 1 / 0\nexcept ZeroDivisionError as e: r = str(e)\nr2 = "e" in locals()',
    'except deleted': 'try: 1 / 0\nexcept ZeroDivisionError as e: del e',
    'import': 'import os.path, sys as s\nr = "os" in locals(), "s" in globals()',
    'from import': 'from operator import add as plus, sub\nr = plus(1, sub(3, 1)), "plus" in globals()\ndel plus, sub',
    'star import': 'from operator import *\nr = "add" in locals(), "add" in globals()\nfor k in sorted(set(locals()) - {"b", "r"}): del locals()[k]',
    'match': 'match [1, {"k": 2}]:\n case [x, {"k": y, **z}]: r = x, y, z',
    'walrus': 'if (w := 3): r = w',
    'walrus in a comprehension': 'x = [w := i for i in (1, 2)]\nr = "w" in globals(), "w" in locals(), w',
    'walrus in a genexp': 'x = list(w := i for i in (1, 2))\nr = "w" in globals(), w',
    'swap': 'x, y = 1, 2\nx, y = y, x',
    'chained': 'x = y = z = 4',
    'annotated': 'v: int = 1\nr = v\ndel __annotate__, __conditional_annotations__',
    'class': 'class C: z = 1\nr = C.z, "C" in globals()',
    # reads
    'global changed': 'globals()["a"] = 9\nr = a',
    'global added': 'globals()["y"] = 5\ndef f(): return y\nr = f(), y',
    'global deleted': 'del globals()["a"]\nr = a',
    'global, not the local': 'global b\nr = b\nb += "!"',
    'global in a def': 'def f():\n global b\n b += "!"\n return b\nr = f()',
    'local through locals()': 'locals()["n"] = 7\nr = n',
    'local deleted through locals()': 'n = 1\ndel locals()["n"]\nr = n',
    'inner exec': 'exec("n = 1")\nr = n',
    'inner exec in the globals': 'exec("n = 1", globals())\nr = n, "n" in locals()',
    'views': 'r = locals() is vars(), globals() is locals(), sorted(dir())',
    # what a nested scope sees
    'def': 'n = 1\ndef f(): return b, a\nr = f()',
    'def, a local': 'n = 1\ndef f(): return n\nr = f()',
    'def, itself': 'def f(n): return n if n < 1 else f(n - 1)\nr = f(2)',
    'lambda': 'n = 1\nr = (lambda: b)(), (lambda x=n: x)()',
    'lambda, a local': 'n = 1\nr = (lambda: n)()',
    'genexp': 'r = list(b for _ in "x"), list(x for x in b)',
    'comprehension': 'r = [b for _ in "x"], {b for _ in "x"} == {"lb"}, {1: b for _ in "x"}',
    'nested comprehension': 'n = 1\nr = [[n + i for i in (1, 2)] for _ in "x"]',
    'lambda in a comprehension': 'r = [(lambda: b)() for _ in "x"]',
    'class body': 'n = 1\nclass C: z = b\nr = C.z',
    'class body, a local': 'n = 1\nclass C: z = n',
    'class base': 'B = int\nclass C(B): pass\nr = C.__mro__[1] is int',
    'default': 'n = 1\ndef f(x=n, *, y=b): return x, y\nr = f()',
    'type alias': 'type T = b\nr = T.__value__',
    # generic definitions bind where they are written
    'generic def': 'def f[T](x): return x, T.__name__\nr = f(1)',
    'generic def, bound': 'def f[T: b](x=b): return x\nr = f(), f.__type_params__[0].__bound__',
    'generic def, itself': 'def f[T](n): return n if n < 1 else f(n - 1)\nr = f(2)',
    'generic def, global': 'global f\ndef f[T](n): return n if n < 1 else f(n - 1)\nr = f(2)',
    'generic def, decorated': 'def d(f): return "d", f.__name__\n@d\ndef f[T](): pass',
    'generic class': 'class C[T]: z = 1\nr = C.z, C.__type_params__[0].__name__, "C" in globals()',
    'generic alias': 'type A[T] = b\nr = A.__value__, "A" in globals()',
    # a decorator named by its name alone
    'decorator, a local': 'def d(f): return "d", f.__name__\n@d\ndef f(): pass',
    'decorator, on a global': 'def d(f): return "d", f.__name__\nglobal f\n@d\ndef f(): pass\nr = "f" in locals()',
    'decorator, on a class': 'def d(f): return "d", f.__name__\n@d\nclass C: pass',
    'decorator, both': 'def d(f): return "d", f.__name__\nglobals()["d"] = lambda f: ("gd", f.__name__)\n@d\ndef f(): pass\nclass C:\n @d\n def m(self): pass\ndef o():\n @d\n def i(): pass\n return i\nr = C.m, o()\ndel globals()["d"]',
    'decorator, nested, a local': 'def d(f): return f\ndef o():\n @d\n def i(): pass\nr = o()',
    'decorator, method, a local': 'def d(f): return f\nclass C:\n @d\n def m(self): pass',
    'decorator, bound later': 'def o():\n @late\n def i(): pass\n return i\nglobals()["late"] = lambda f: "late"\nr = o()\ndel globals()["late"]',
    'decorator, missing': '@nothing\ndef f(): pass',
    # the caller's namespaces
    'eval in a def': 'def f():\n x = 1\n return eval("b, x"), [eval("b") for _ in "x"], (lambda: eval("b"))()\nr = f()',
    'eval in a method': 'class C:\n def m(self): return eval("b")\nr = C().m(), eval("b")',
    'eval in a def, a local': 'n = 1\ndef f(): return eval("n")\nr = f()',
    'exec in a def': 'def f(): exec("global q; q = b")\nf()\nr = q, "q" in locals()\ndel globals()["q"]',
    # builtins
    'builtin': 'r = len("xy"), (lambda: len("xy"))()',
    'builtin, local': 'len = lambda x: "mine"\nr = len("xy"), (lambda: len("xy"))()',
    'builtin, global': 'globals()["len"] = lambda x: "mine"\nr = len("xy"), (lambda: len("xy"))()\ndel globals()["len"]\nr += len("xy"), (lambda: len("xy"))()',
    'builtin, both': 'len = lambda x: "local"\nglobals()["len"] = lambda x: "global"\nr = len("xy"), (lambda: len("xy"))()\ndel len, globals()["len"]\nr += len("xy"),',
}

for _name, _source in SOURCES.items():
    r[_name] = two(_source, {'a': 1, 'b': 'gb'}, {'b': 'lb'})
    # it is the same whatever kind of dict each of them is, so this adds nothing
    for _g, _l in ((dict, Plain), (Plain, dict), (Plain, Log)):
        _other = two(_source, _g(a=1, b='gb'), _l(b='lb'))
        if _other != r[_name]:
            r[_name] = r[_name] + [_g.__name__, _l.__name__, _other]


# what a mapping is asked, in order
def asked(source, g, l):
    what = attempt(lambda: exec(source, g, l))
    return [what, getattr(g, 'log', None), getattr(l, 'log', None)]


r['asked, locals'] = asked('n = 1\nm = n\ndel n\nr = b\nn += 1', {'b': 1}, Log())
r['asked, globals'] = asked('def f(): return b, zz\nr = b\nf()', Log(b=1), {})
r['asked, one'] = (lambda m: asked('n = 1\nm = n\ndel n\nr = b', m, m))(Log(b=1))
r['asked, global'] = asked('def f():\n global n\n n = 1\n n += 1\n del n\nf()', Log(), {})

r['missing, locals'] = two('r = q1, (lambda: 5)()', {}, Filled())
r['missing, globals'] = two('def f(): return q2, len("x")\nr = f()', Filled(), {})
r['missing, globals, top'] = two('r = q3', Filled(), {})
r['missing, one'] = (lambda m: two('def f(): return q4\nr = f()', m, m)[0] or m['r'])(Filled())

for _source in 'n = 1', 'n', 'del n', 'for n in 1,: pass', 'def n(): pass':
    r['raising: ' + _source] = attempt(lambda: exec(_source, {}, Raising()))


# the mappings themselves
def identities(g, l):
    g['g'], g['l'] = g, l
    exec('r = globals() is g, locals() is l, vars() is l\n'
         'def f(): return globals() is g\nr += f(),\n'
         'r += [globals() is g for _ in "x"][0], (lambda: globals() is g)(),\n'
         'import sys\n_f = sys._getframe()\nr += _f.f_globals is g, _f.f_locals is l,\n'
         'r += f.__globals__ is g,\ndel _f', g, l)
    return l['r']


r['identities'] = identities({}, {})
r['identities, subclasses'] = identities(Plain(), Log())
r['identities, one'] = (lambda m: identities(m, m))(Plain())


# a function outlives its exec
def later(g, l):
    exec('def f(): return x\ndef g(): return len("ab")\ndef h():\n global x\n x += 1', g, l)
    out = [attempt(l['f'])]
    g['x'] = 1
    out.append(l['f']())
    l['h']()
    out += [l['f'](), g['x'], l['g']()]
    g['len'] = lambda x: 'mine'
    out.append(l['g']())
    del g['len'], g['x']
    return out + [l['g'](), attempt(l['f'])]


r['later'] = later({}, {})
r['later, subclass'] = later(Plain(), {})
r['later, locals subclass'] = later({}, Plain())
r['later, one subclass'] = (lambda m: later(m, m))(Plain())


# called back while the source runs
def called_back(g, l):
    def bump():
        g['x'] = 9
        l['y'] = 8
    g['x'], g['bump'] = 1, bump
    exec('y = 1\nbump()\nr = x, y', g, l)
    return l['r']


r['called back'] = called_back({}, {})
r['called back, one'] = (lambda m: called_back(m, m))({})
r['called back, subclass'] = (lambda m: called_back(m, m))(Plain())


# a module's own globals
moduleValue = 1


def moduleFunction():
    return 'moduleFunction'


def readModuleValue():
    return moduleValue, len('abc')


def in_this_module():
    l = {}
    exec('r = moduleValue, moduleFunction()\nmoduleValue = 2\nr += moduleValue, globals()["moduleValue"]\n'
         'def f():\n global moduleValue\n moduleValue += 10\n return moduleValue, moduleFunction()\nr += f()', globals(), l)
    out = [l['r'], sorted(set(l) - {'__builtins__'}), moduleValue, readModuleValue()]
    exec('moduleValue += 1\ndef moduleNew(): return moduleValue, readModuleValue()', globals())
    out += [moduleValue, moduleNew()]
    exec('def len(x): return "mine"', globals())
    out += [readModuleValue(), eval('len("abc")', globals()), l['f']()]
    exec('del len, moduleNew', globals())
    out += [readModuleValue(), 'moduleNew' in globals(), attempt(lambda: exec('__class__', globals(), {}))]
    exec('def g(): return len("abc")', globals(), l)
    out.append(l['g']())
    globals()['len'] = lambda x: 'later'
    out.append(l['g']())
    del globals()['len']
    return out + [l['g']()]


r['in this module'] = in_this_module()

# eval
r['eval'] = attempt(lambda: eval('a, b, [b for _ in "x"], (lambda: b)(), list(b for _ in "x")', {'a': 1, 'b': 'gb'}, {'b': 'lb'}))
r['eval, walrus'] = (lambda g, l: [eval('(w := 3), [v := i for i in (1, 2)]', g, l), shown(g), shown(l)])({}, {})
r['eval, subclass'] = attempt(lambda: eval('b, q5', {'b': 1}, Filled()))
r['eval, code'] = attempt(lambda: eval(compile('b, a', 'x', 'eval'), {'a': 1, 'b': 'gb'}, Plain(b='lb')))


# a relative import finds its package in the globals
def imports(source, g, l=None):
    try:
        exec(source, g) if l is None else exec(source, g, l)
    except Exception as e:
        return type(e).__name__, str(e).partition(' (')[0]
    return shown(g) if l is None else (shown(g), sorted(set(l) - {'__builtins__'}))


def in_package(kind=dict):
    return kind(__package__='email', __name__='email.zz')


r['relative import'] = [
    imports('from . import charset as c\nfrom .charset import Charset\nc = Charset = 1', in_package(), {}),
    imports('from . import charset as c\nc = 1', in_package(Plain)),
    imports('from . import charset as c\nc = 1', in_package(Plain), Plain()),
    imports('global c\nfrom . import charset as c\nc = 1', in_package(), {}),
    imports('def f():\n from .charset import Charset\n return Charset.__name__\nn = f()', in_package(Plain)),
    'Charset' in imports('from .charset import *', in_package(), {})[1],
    imports('from . import nosuch', in_package(), {}),
    imports('from ... import nosuch', in_package(), {}),
]


EXPECTED = {
    'del global only': ["NameError: name 'a' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb'}],
    'del local': [None, {'a': 1, 'b': 'gb'}, {}],
    'del then global': [None, {'a': 1, 'b': 'gb'}, {'c': 'gb'}],
    'store then del': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': False}],
    'del twice': ["NameError: name 'n' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb'}],
    'store hides global': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'a': 2, 'r': (2, 1)}],
    'aug takes the global': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'a': 2, 'r': (2, 1)}],
    'aug takes the local': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb!'}],
    'for': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'i': 2, 'r': 2}],
    'for unpacking': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'i': 1, 'j': 2, 'k': [3, 4]}],
    'with': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'M': 'type', 'm': 3, 'r': 3}],
    'except': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': 'division by zero', 'r2': False}],
    'except deleted': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb'}],
    'import': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'os': 'module', 's': 'module', 'r': (True, False)}],
    'from import': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': (3, False)}],
    'star import': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': (True, False), 'k': 'xor'}],
    'match': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'x': 1, 'y': 2, 'z': {}, 'r': (1, 2, {})}],
    'walrus': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'w': 3, 'r': 3}],
    'walrus in a comprehension': [None, {'a': 1, 'b': 'gb', 'w': 2}, {'b': 'lb', 'x': [1, 2], 'r': (True, False, 2)}],
    'walrus in a genexp': [None, {'a': 1, 'b': 'gb', 'w': 2}, {'b': 'lb', 'x': [1, 2], 'r': (True, 2)}],
    'swap': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'x': 2, 'y': 1}],
    'chained': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'x': 4, 'y': 4, 'z': 4}],
    'annotated': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'v': 1, 'r': 1}],
    'class': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'C': 'type', 'r': (1, False)}],
    'global changed': [None, {'a': 9, 'b': 'gb'}, {'b': 'lb', 'r': 9}],
    'global added': [None, {'a': 1, 'b': 'gb', 'y': 5}, {'b': 'lb', 'f': 'function', 'r': (5, 5)}],
    'global deleted': ["NameError: name 'a' is not defined", {'b': 'gb'}, {'b': 'lb'}],
    'global, not the local': [None, {'a': 1, 'b': 'gb!'}, {'b': 'lb', 'r': 'gb'}],
    'global in a def': [None, {'a': 1, 'b': 'gb!'}, {'b': 'lb', 'f': 'function', 'r': 'gb!'}],
    'local through locals()': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 7, 'r': 7}],
    'local deleted through locals()': ["NameError: name 'n' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb'}],
    'inner exec': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 1, 'r': 1}],
    'inner exec in the globals': [None, {'a': 1, 'b': 'gb', 'n': 1}, {'b': 'lb', 'r': (1, False)}],
    'views': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': (True, False, ['b'])}],
    'def': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 1, 'f': 'function', 'r': ('gb', 1)}],
    'def, a local': ["NameError: name 'n' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 1, 'f': 'function'}],
    'def, itself': ["NameError: name 'f' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb', 'f': 'function'}],
    'lambda': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 1, 'r': ('gb', 1)}],
    'lambda, a local': ["NameError: name 'n' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 1}],
    'genexp': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': (['gb'], ['l', 'b'])}],
    'comprehension': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': (['lb'], True, {1: 'lb'})}],
    'nested comprehension': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 1, 'r': [[2, 3]]}],
    'lambda in a comprehension': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': ['gb']}],
    'class body': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 1, 'C': 'type', 'r': 'gb'}],
    'class body, a local': ["NameError: name 'n' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 1}],
    'class base': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'B': 'type', 'C': 'type', 'r': True}],
    'default': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 1, 'f': 'function', 'r': (1, 'lb')}],
    'type alias': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'T': 'TypeAliasType', 'r': 'gb'}],
    'generic def': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'f': 'function', 'r': (1, 'T')}],
    'generic def, bound': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'f': 'function', 'r': ('lb', 'gb')}],
    'generic def, itself': ["NameError: name 'f' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb', 'f': 'function'}],
    'generic def, global': [None, {'a': 1, 'b': 'gb', 'f': 'function'}, {'b': 'lb', 'r': 0}],
    'generic def, decorated': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'd': 'function', 'f': ('d', 'f')}],
    'generic class': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'C': 'type', 'r': (1, 'T', False)}],
    'generic alias': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'A': 'TypeAliasType', 'r': ('gb', False)}],
    'decorator, a local': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'd': 'function', 'f': ('d', 'f')}],
    'decorator, on a global': [None, {'a': 1, 'b': 'gb', 'f': ('d', 'f')}, {'b': 'lb', 'd': 'function', 'r': False}],
    'decorator, on a class': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'd': 'function', 'C': ('d', 'C')}],
    'decorator, both': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'd': 'function', 'f': ('d', 'f'), 'C': 'type', 'o': 'function', 'r': (('gd', 'm'), ('gd', 'i'))}],
    'decorator, nested, a local': ["NameError: name 'd' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb', 'd': 'function', 'o': 'function'}],
    'decorator, method, a local': ["NameError: name 'd' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb', 'd': 'function'}],
    'decorator, bound later': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'o': 'function', 'r': 'late'}],
    'decorator, missing': ["NameError: name 'nothing' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb'}],
    'eval in a def': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'f': 'function', 'r': (('gb', 1), ['gb'], 'gb')}],
    'eval in a method': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'C': 'type', 'r': ('gb', 'lb')}],
    'eval in a def, a local': ["NameError: name 'n' is not defined", {'a': 1, 'b': 'gb'}, {'b': 'lb', 'n': 1, 'f': 'function'}],
    'exec in a def': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'f': 'function', 'r': ('gb', False)}],
    'builtin': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': (2, 2)}],
    'builtin, local': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'len': 'function', 'r': ('mine', 2)}],
    'builtin, global': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': ('mine', 'mine', 2, 2)}],
    'builtin, both': [None, {'a': 1, 'b': 'gb'}, {'b': 'lb', 'r': ('local', 'global', 2)}],
    'asked, locals': ["NameError: name 'n' is not defined", None, ['set n', 'get n', 'set m', 'del n', 'get b', 'set r', 'get n']],
    'asked, globals': ["NameError: name 'zz' is not defined", ['get b', 'get zz'], None],
    'asked, one': [None, ['set n', 'get n', 'set m', 'del n', 'get b', 'set r'], ['set n', 'get n', 'set m', 'del n', 'get b', 'set r']],
    'asked, global': [None, ['get n'], None],
    'missing, locals': [None, {}, {'r': ('filled q1', 5)}],
    'missing, globals': [None, {}, {'f': 'function', 'r': ('filled q2', 1)}],
    'missing, globals, top': ["NameError: name 'q3' is not defined", {}, {}],
    'missing, one': 'filled q4',
    'raising: n = 1': 'ValueError: set n',
    'raising: n': 'ValueError: get n',
    'raising: del n': "NameError: name 'n' is not defined",
    'raising: for n in 1,: pass': 'ValueError: set n',
    'raising: def n(): pass': 'ValueError: set n',
    'identities': (True, True, True, True, True, True, True, True, True),
    'identities, subclasses': (True, True, True, True, True, True, True, True, True),
    'identities, one': (True, True, True, True, True, True, True, True, True),
    'later': ["NameError: name 'x' is not defined", 1, 2, 2, 2, 'mine', 2, "NameError: name 'x' is not defined"],
    'later, subclass': ["NameError: name 'x' is not defined", 1, 2, 2, 2, 'mine', 2, "NameError: name 'x' is not defined"],
    'later, locals subclass': ["NameError: name 'x' is not defined", 1, 2, 2, 2, 'mine', 2, "NameError: name 'x' is not defined"],
    'later, one subclass': ["NameError: name 'x' is not defined", 1, 2, 2, 2, 'mine', 2, "NameError: name 'x' is not defined"],
    'called back': (9, 8),
    'called back, one': (9, 8),
    'called back, subclass': (9, 8),
    'in this module': [(1, 'moduleFunction', 2, 2, 12, 'moduleFunction'), ['f', 'r'], 12, (12, 3), 13, (13, (13, 3)), (13, 'mine'), 'mine', (23, 'moduleFunction'), (23, 3), False, "NameError: name '__class__' is not defined", 3, 'later', 3],
    'eval': (1, 'lb', ['lb'], 'gb', ['gb']),
    'eval, walrus': [(3, [1, 2]), {'v': 2}, {'w': 3}],
    'eval, subclass': (1, 'filled q5'),
    'eval, code': ('lb', 1),
    'relative import': [({'__package__': 'email', '__name__': 'email.zz'}, ['Charset', 'c']), {'__package__': 'email', '__name__': 'email.zz', 'c': 1}, ({'__package__': 'email', '__name__': 'email.zz'}, ['c']), ({'__package__': 'email', '__name__': 'email.zz', 'c': 1}, []), {'__package__': 'email', '__name__': 'email.zz', 'f': 'function', 'n': 'Charset'}, True, ('ImportError', "cannot import name 'nosuch' from 'email'"), ('ImportError', 'attempted relative import beyond top-level package')],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

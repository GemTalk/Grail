"""A global stored later hides a builtin from code exec() ran before (#3794).

CPython looks a builtin's name up in the globals first, each time.  So a function
that exec() put in a namespace calls whatever that namespace holds as ``len`` when it
runs.  EXPECTED is CPython 3.14's answer.
"""
import types

r = {}


SRC = '''
def call(): return len('abc')
def varargs(*a): return len(*a)
def kw(): return sorted([2, 1], reverse=True)
def value(): return len
def arg(): return list(map(len, ['ab']))
def cls_call(): return int('3')
def cls_value(): return int
def typ_call(): return type(3)
def typ_value(): return type
def exc_value(): return ValueError
def exc_call(): return ValueError('x')
def handler():
    try: raise KeyError('k')
    except ValueError: return 'handled'
    except KeyError: return 'not'
def scope(): return dir()
def glb(): return globals()
def lam(): return (lambda: len('abc'))()
def comp(): return [len(x) for x in ['ab']]
def gen(): return list(len(x) for x in ['ab'])
def default(f=len): return f
class C:
    def m(self): return len('abc')
def body():
    class D:
        x = len('abc')
    return D.x
def base():
    class D(int): pass
    return D.__mro__[1].__name__
def nested():
    def g(): return len('abc')
    return g()
def const(): return isinstance(3, int)
'''


def mine(*a, **k):
    return ('mine', a, k)


class Mine:
    pass


def ran(f, *a):
    try:
        return f(*a)
    except BaseException as e:
        return '%s: %s' % (type(e).__name__, e)


def ns(src, **k):
    exec(src, k)
    return k


ROWS = [('call', 'len', mine), ('varargs', 'len', mine), ('kw', 'sorted', mine), ('value', 'len', mine),
 ('arg', 'len', mine), ('cls_call', 'int', mine), ('cls_value', 'int', mine), ('typ_call', 'type', mine),
 ('typ_value', 'type', mine), ('exc_value', 'ValueError', mine), ('exc_call', 'ValueError', mine),
 ('handler', 'ValueError', KeyError), ('scope', 'dir', mine), ('glb', 'globals', mine), ('lam', 'len', mine),
 ('comp', 'len', mine), ('gen', 'len', mine), ('body', 'len', mine), ('base', 'int', Mine), ('nested', 'len', mine),
('const', 'isinstance', mine)]


def shown(v):
    if v is mine:
        return 'mine itself'
    if isinstance(v, dict):
        return 'a dict'
    return repr(v) if '<' in repr(v) else v


def forms(space):
    exec(SRC, space)
    out = {}
    for function, name, new in ROWS:
        args = ('abc',) if function == 'varargs' else ()
        before = shown(ran(space[function], *args))
        space[name] = new
        hidden = shown(ran(space[function], *args))
        del space[name]
        out[function] = hidden, shown(ran(space[function], *args)) == before
    return out


for _kind, _space in ('dict', {}), ('module', vars(types.ModuleType('m'))):
    for _name, _value in forms(_space).items():
        r['%s, in a %s' % (_name, _kind)] = _value


def seeded():
    g = ns("def f(): return len('abc')", len=mine)
    a = g['f']()
    del g['len']
    b = g['f']()
    g['len'] = lambda x: 9
    return a, b, g['f']()


r['seeded'] = ran(seeded)


def later_exec():
    g = ns("def f(): return len('abc'), int('3'), len")
    exec("len = int = lambda x: 'x'\nseen = f()", g)
    a = g['f']()
    exec("del len, int", g)
    b = g['f']()
    return g['seen'][:2], a[:2], a[2] is not len, b[0], b[1], b[2] is len


r['later exec'] = ran(later_exec)


def by_global():
    g = ns("def f(): return len('abc')\ndef s():\n    global len\n    len = lambda x: 's'\ndef u():\n    global len\n    del len")
    a = g['f']()
    g['s']()
    b = g['f']()
    g['u']()
    return a, b, g['f']()


r['global statement'] = ran(by_global)


def upd():
    g = ns("def f(): return len('abc')")
    g.update(len=mine)
    a = g['f']()
    g.pop('len')
    b = g['f']()
    g.setdefault('len', mine)
    c = g['f']()
    g |= {'len': lambda x: 0}
    d = g['f']()
    g.clear()
    return a, b, c, d


r['update'] = ran(upd)


r['nested'] = ran(lambda: (lambda g: (g['f'](), g.update(str=lambda x: '<%s>' % x), g['f']()))(ns("def f(): return str(int(str(int(str(int(str(int(str(int(str(int(str(int('7'))))))))))))))")))


def order():
    g = ns("log = []\ndef a(): log.append('a'); len_ = 1; globals()['len'] = lambda x: 'new'; return 'abc'\ndef f(): return len(a())")
    a = g['f']()
    return a, g['f'](), g['log']


r['callee before arguments'] = ran(order)


def kwargs():
    g = ns("def f(*a, **k): return sorted(*a, **k), print(1, 2, sep='-') , len(*a), max(1, 2, key=None), dict(a=1), str(), open('x', mode='r')")
    for n in 'sorted print len max dict str open'.split():
        g[n] = mine
    return g['f']([1], reverse=True)


r['arguments'] = ran(kwargs)


def arity():
    g = ns("def f(): return len(1, 2, 3)\ndef h(): return abs()\ndef i(): return len()")
    out = []
    for n in 'fhi':
        try: g[n]()
        except TypeError as e: out.append('TypeError')
    g['len'] = g['abs'] = mine
    return out, g['f'](), g['h'](), g['i']()


r['arity'] = ran(arity)


def scopes():
    g = ns("def f(): return dir(), vars(), locals(), globals(), eval('1'), exec('2'), input, id(3)")
    
    for n in 'dir vars locals globals eval exec input id'.split(): g[n] = mine
    return [x if isinstance(x, tuple) else x is mine for x in g['f']()]


r['scope calls'] = ran(scopes)


def cls():
    g = ns("class C:\n    def m(self): return len('abc'), isinstance(self, C), type(self)\n    def n(self):\n        class D: v = len('ab')\n        return D.v\n    len = 5\n    def o(self): return self.len\n    x = len")
    c = g['C']()
    a = c.m()[:2], c.n(), c.o(), c.x
    g['len'] = g['isinstance'] = g['type'] = mine
    return a, c.m()[0][0], c.m()[1][0], c.m()[2][0], c.n()[0], c.o(), c.x


r['class'] = ran(cls)


def local():
    g = ns("def f(len): return len('abc')\ndef h():\n    len = lambda x: 'local'\n    return len(1), [len(1) for _ in 'a']\ndef c(): return [len for len in 'ab']")
    g['len'] = mine
    return g['f'](lambda x: 'param'), g['h'](), g['c']()


r['locals win'] = ran(local)


def exc():
    g = ns("def f():\n    try: raise KeyError('k')\n    except (ValueError, OSError): return 'handled'\n    except LookupError: return 'lookup'\ndef r(): raise ValueError('v')\ndef a(): assert isinstance(ValueError(), Exception)")
    a = g['f']()
    g['LookupError'] = ZeroDivisionError
    try: b = g['f']()
    except KeyError: b = 'through'
    g['OSError'] = KeyError
    g['ValueError'] = TypeError
    try: g['r']()
    except TypeError as e: c = str(e)
    return a, b, g['f'](), c


r['exceptions'] = ran(exc)


def ev():
    g = {'x': [1, 2]}
    f = eval("lambda: len(x)", g)
    a = f()
    g['len'] = mine
    return a, f()


r['eval lambda'] = ran(ev)


def mod():
    m = types.ModuleType('m')
    exec("def f(): return len('abc')", vars(m))
    a = m.f()
    m.len = mine
    b = m.f()
    del m.len
    c = m.f()
    setattr(m, 'len', lambda x: 1)
    return a, b, c, m.f()


r['module'] = ran(mod)


def keys():
    g = ns("def f(): return len('abc')")
    g['f']()
    g['len'] = mine
    g['f']()
    return [k for k in g if k != '__builtins__'], len(g)


r['no name leaks'] = ran(keys)


def bt():
    import builtins
    g = ns("def f(): return len('abc')")
    old = builtins.len
    try:
        builtins.len = lambda x: 'b'
        a = g['f']()
    finally: builtins.len = old
    return a, g['f']()


r['builtins.len'] = ran(bt)


r['gen'] = ran(lambda: (lambda g: (list(g['f']()), g.update(len=mine), list(g['f']())))(ns("def f():\n    yield len('ab')\n    yield from map(len, ['a'])")))
r['fstring'] = ran(lambda: (lambda g: (g['f'](), g.update(str=mine, len=lambda x: 'L'), g['f']()))(ns("def f(): return f'{len(\"ab\")} {str(1)!r:.20}'")))
r['default'] = ran(lambda: (lambda g: (g.update(len=mine), g['f']()))(ns("def f(a=len('ab'), b=len): return a, b is len")))


EXPECTED = {
    'call, in a dict': (('mine', ('abc',), {}), True),
    'varargs, in a dict': (('mine', ('abc',), {}), True),
    'kw, in a dict': (('mine', ([2, 1],), {'reverse': True}), True),
    'value, in a dict': ('mine itself', True),
    'arg, in a dict': ([('mine', ('ab',), {})], True),
    'cls_call, in a dict': (('mine', ('3',), {}), True),
    'cls_value, in a dict': ('mine itself', True),
    'typ_call, in a dict': (('mine', (3,), {}), True),
    'typ_value, in a dict': ('mine itself', True),
    'exc_value, in a dict': ('mine itself', True),
    'exc_call, in a dict': (('mine', ('x',), {}), False),
    'handler, in a dict': ('handled', True),
    'scope, in a dict': (('mine', (), {}), True),
    'glb, in a dict': (('mine', (), {}), True),
    'lam, in a dict': (('mine', ('abc',), {}), True),
    'comp, in a dict': ([('mine', ('ab',), {})], True),
    'gen, in a dict': ([('mine', ('ab',), {})], True),
    'body, in a dict': (('mine', ('abc',), {}), True),
    'base, in a dict': ('Mine', True),
    'nested, in a dict': (('mine', ('abc',), {}), True),
    'const, in a dict': ("('mine', (3, <class 'int'>), {})", True),
    'call, in a module': (('mine', ('abc',), {}), True),
    'varargs, in a module': (('mine', ('abc',), {}), True),
    'kw, in a module': (('mine', ([2, 1],), {'reverse': True}), True),
    'value, in a module': ('mine itself', True),
    'arg, in a module': ([('mine', ('ab',), {})], True),
    'cls_call, in a module': (('mine', ('3',), {}), True),
    'cls_value, in a module': ('mine itself', True),
    'typ_call, in a module': (('mine', (3,), {}), True),
    'typ_value, in a module': ('mine itself', True),
    'exc_value, in a module': ('mine itself', True),
    'exc_call, in a module': (('mine', ('x',), {}), False),
    'handler, in a module': ('handled', True),
    'scope, in a module': (('mine', (), {}), True),
    'glb, in a module': (('mine', (), {}), True),
    'lam, in a module': (('mine', ('abc',), {}), True),
    'comp, in a module': ([('mine', ('ab',), {})], True),
    'gen, in a module': ([('mine', ('ab',), {})], True),
    'body, in a module': (('mine', ('abc',), {}), True),
    'base, in a module': ('Mine', True),
    'nested, in a module': (('mine', ('abc',), {}), True),
    'const, in a module': ("('mine', (3, <class 'int'>), {})", True),
    'seeded': (('mine', ('abc',), {}), 3, 9),
    'later exec': (('x', 'x'), ('x', 'x'), True, 3, 3, True),
    'global statement': (3, 's', 3),
    'update': (('mine', ('abc',), {}), 3, ('mine', ('abc',), {}), 0),
    'nested': "ValueError: invalid literal for int() with base 10: '<7>'",
    'callee before arguments': (3, 'new', ['a', 'a']),
    'arguments': (('mine', ([1],), {'reverse': True}), ('mine', (1, 2), {'sep': '-'}), ('mine', ([1],), {}), ('mine', (1, 2), {'key': None}), ('mine', (), {'a': 1}), ('mine', (), {}), ('mine', ('x',), {'mode': 'r'})),
    'arity': (['TypeError', 'TypeError', 'TypeError'], ('mine', (1, 2, 3), {}), ('mine', (), {}), ('mine', (), {})),
    'scope calls': [('mine', (), {}), ('mine', (), {}), ('mine', (), {}), ('mine', (), {}), ('mine', ('1',), {}), ('mine', ('2',), {}), True, ('mine', (3,), {})],
    'class': (((3, True), 2, 5, 5), 'mine', 'mine', 'mine', 'mine', 5, 5),
    'locals win': ('param', ('local', ['local']), ['a', 'b']),
    'exceptions': ('lookup', 'through', 'handled', 'v'),
    'eval lambda': (2, ('mine', ([1, 2],), {})),
    'module': (3, ('mine', ('abc',), {}), 3, 1),
    'no name leaks': (['f', 'len'], 3),
    'builtins.len': ('b', 3),
    'gen': ([2, 1], None, [('mine', ('ab',), {}), ('mine', ('a',), {})]),
    'fstring': ("2 '1'", None, "L ('mine', (1,), {})"),
    'default': (None, (2, False)),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

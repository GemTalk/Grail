import enum
import sys
import types

r = {}


class Recorder(type):
    def __new__(meta, name, bases, ns, **kwargs):
        got[name] = [k for k in ns if k not in (
            '__module__', '__qualname__', '__firstlineno__')]
        return super().__new__(meta, name, bases, ns)


got = {}
bodies = {
 'x1': 'x = 1', 'def': 'def f(self): pass', 'ann': 'x: int', 'annval': 'x: int = 1', 'lam': 'f = lambda: 1',
 'inner': 'class E: pass', 'inner_def': 'class E:\n  def f(self): pass', 'inner_gen': 'class E[T]: pass',
 'inner_ann': 'class E:\n  x: int', 'gen_base': 'class E[T](list[T]): pass',
 'alias': 'type X = int', 'alias_gen': 'type X[T] = T',
 'gen_def': 'def f[T](self): pass', 'gen_def_bound': 'def f[T: int](self): pass',
 'two_defs': 'def f(self): pass\ndef g(self): pass',
 'if_def': 'if 0:\n  def f(self): pass', 'try_def': 'try:\n  def f(self): pass\nfinally: pass',
 'for_def': 'for i in ():\n  def f(self): pass', 'with_ann': 'if 1:\n  x: int', 'deco': '@staticmethod\ndef f(): pass',
 'adef': 'async def f(self): pass', 'lam_cd': 'f = lambda: __classdict__', 'gen_cd': 'f = (__classdict__ for i in ())',
 'read_cd': 'try: x = __classdict__\nexcept NameError: x = 0', 'listcomp_cd': 'try: f = [__classdict__ for i in (1,)]\nexcept NameError: pass',
 'def_super': 'def f(self): super()', 'lam_class': 'f = lambda: __class__', 'attr_ann': 'x = type("Q", (), {})\nx.y: int = 1',
 'sub_ann': 'x = {}\nx[0]: int = 1', 'doc': '"doc"', 'paren_ann': '(x): int', 'match': 'match 1:\n  case 1:\n    def f(self): pass',
 'lam_in_def_default': 'def f(self, a=lambda: 1): pass', 'global_def': 'global zz\ndef zz(): pass',
}

# What the body's namespace holds when the metaclass gets it.
for key, body in bodies.items():
    src = 'class C(metaclass=Recorder):\n' + '\n'.join('  ' + l for l in body.split('\n'))
    exec(src, {'Recorder': Recorder, '__name__': 'm'})
    r['names ' + key] = got['C']


class Looks(type):
    def __new__(meta, name, bases, ns):
        cell = ns['__classdictcell__']
        before = type(cell).__name__, cell.cell_contents is ns
        cls = super().__new__(meta, name, bases, ns)
        cls.cell = cell
        cls.info = (before, '__classdictcell__' in ns, type(cell.cell_contents).__name__,
                    cell.cell_contents is ns, '__classdictcell__' in vars(cls))
        return cls


class C(metaclass=Looks):
    def f(self): pass


r['the cell a metaclass sees'] = C.info
C.later = 1
r['it follows the class'] = 'later' in C.cell.cell_contents


def made(make, value):
    ns = {'__classdictcell__': value, 'a': 1}
    try:
        t = make(ns)
    except TypeError as e:
        return str(e).split(' ', 1)[1].replace('type.__new__', 'type')
    return ('__classdictcell__' in vars(t), '__classdictcell__' in ns,
            type(value.cell_contents).__name__)


for label, value in (('int', 1), ('None', None), ('empty cell', types.CellType()),
                     ('full cell', types.CellType(5))):
    r['type() given ' + label] = made(lambda ns: type('T', (), ns), value)
    r['type.__new__ given ' + label] = made(lambda ns: type.__new__(type, 'T', (), ns), value)
r['named in __slots__'] = type('T', (), {
    '__slots__': ('__classdictcell__',), '__classdictcell__': types.CellType()}).__name__


class Drops(type):
    def __new__(meta, name, bases, ns):
        del ns['__classdictcell__']
        return super().__new__(meta, name, bases, ns)


class D(metaclass=Drops):
    def f(self): return 1


r['a metaclass may drop it'] = D().f()


class E(enum.Enum):
    A = 1

    def f(self): return self.value


r['an enum'] = [m.name for m in E], '__classdictcell__' in vars(E), E.A.f()


# The names a generic def adds for itself are not the body's.
class Log(dict):
    def __setitem__(self, k, v):
        log.append(k)
        super().__setitem__(k, v)

    def __delitem__(self, k):
        log.append('del ' + k)
        super().__delitem__(k)


class Logs(type):
    @classmethod
    def __prepare__(meta, *args, **kwargs): return Log()

    def __new__(meta, name, bases, ns):
        return super().__new__(meta, name, bases, dict(ns))


log = []


class G(metaclass=Logs):
    def f[T](self, x: T) -> T: return x

    class In[U]:
        def m(self): return U.__name__

    def g[*Ts, **P](self): return Ts.__name__, P.__name__
    gone = 1
    del gone


r['generic defs write only their own names'] = log[:]
r['and work'] = G().f(3), G.In().m(), G().g(), [k for k in vars(G) if 'generic' in k]

EXPECTED = {
    'names x1': ['x', '__static_attributes__'],
    'names def': ['f', '__static_attributes__', '__classdictcell__'],
    'names ann': ['__annotate_func__', '__static_attributes__', '__classdictcell__'],
    'names annval': ['x', '__annotate_func__', '__static_attributes__', '__classdictcell__'],
    'names lam': ['f', '__static_attributes__'],
    'names inner': ['E', '__static_attributes__'],
    'names inner_def': ['E', '__static_attributes__'],
    'names inner_gen': ['E', '__static_attributes__', '__classdictcell__'],
    'names inner_ann': ['E', '__static_attributes__'],
    'names gen_base': ['E', '__static_attributes__', '__classdictcell__'],
    'names alias': ['X', '__static_attributes__', '__classdictcell__'],
    'names alias_gen': ['X', '__static_attributes__', '__classdictcell__'],
    'names gen_def': ['f', '__static_attributes__', '__classdictcell__'],
    'names gen_def_bound': ['f', '__static_attributes__', '__classdictcell__'],
    'names two_defs': ['f', 'g', '__static_attributes__', '__classdictcell__'],
    'names if_def': ['__static_attributes__', '__classdictcell__'],
    'names try_def': ['f', '__static_attributes__', '__classdictcell__'],
    'names for_def': ['__static_attributes__', '__classdictcell__'],
    'names with_ann': ['__annotate_func__', '__static_attributes__', '__classdictcell__'],
    'names deco': ['f', '__static_attributes__', '__classdictcell__'],
    'names adef': ['f', '__static_attributes__', '__classdictcell__'],
    'names lam_cd': ['f', '__static_attributes__', '__classdictcell__'],
    'names gen_cd': ['f', '__static_attributes__', '__classdictcell__'],
    'names read_cd': ['x', '__static_attributes__'],
    'names listcomp_cd': ['__static_attributes__'],
    'names def_super': ['f', '__static_attributes__', '__classdictcell__', '__classcell__'],
    'names lam_class': ['f', '__static_attributes__', '__classcell__'],
    'names attr_ann': ['x', '__static_attributes__', '__classdictcell__'],
    'names sub_ann': ['x', '__static_attributes__', '__classdictcell__'],
    'names doc': ['__doc__', '__static_attributes__'],
    'names paren_ann': ['__static_attributes__', '__classdictcell__'],
    'names match': ['f', '__static_attributes__', '__classdictcell__'],
    'names lam_in_def_default': ['f', '__static_attributes__', '__classdictcell__'],
    'names global_def': ['__static_attributes__', '__classdictcell__'],
    'the cell a metaclass sees': (('cell', True), True, 'dict', False, False),
    'it follows the class': True,
    'type() given int': "must be a nonlocal cell, not <class 'int'>",
    'type.__new__ given int': "must be a nonlocal cell, not <class 'int'>",
    'type() given None': "must be a nonlocal cell, not <class 'NoneType'>",
    'type.__new__ given None': "must be a nonlocal cell, not <class 'NoneType'>",
    'type() given empty cell': (False, True, 'dict'),
    'type.__new__ given empty cell': (False, True, 'dict'),
    'type() given full cell': (False, True, 'dict'),
    'type.__new__ given full cell': (False, True, 'dict'),
    'named in __slots__': 'T',
    'a metaclass may drop it': 1,
    'an enum': (['A'], False, 1),
    'generic defs write only their own names': ['__module__', '__qualname__', '__firstlineno__', 'f', 'In', 'g', 'gone', 'del gone', '__static_attributes__', '__classdictcell__'],
    'and work': (3, 'U', ('Ts', 'P'), []),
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

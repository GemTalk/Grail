"""A global of an imported module hides a builtin, whenever it is stored (#3802).

CPython's functions look a builtin's name up in their module's globals first, each
time.  So ``m.len = f'' changes what m's functions call, and ``m.int = C'' what they
pass to isinstance(), subclass or catch.  Grail compiled every use but the call of a
builtin function as the builtin itself.  mock.patch.object(m, 'int', create=True)
is the usual way to meet this.

Each row patches a fresh copy of one module and lists the uses that changed.
EXPECTED is CPython 3.14's answers.  Run this file to compare.
"""

import importlib
import os
import shutil
import statistics
import sys
import tempfile
import textwrap
from unittest import mock

SRC = '''
def value(): return len
def fcall(x): return len(x)
def nested(x): return len(str(len(x)))
def class_call(): return int('3')
def class_kw(): return dict(a=1)
def class_value(): return int
def inst(x): return isinstance(x, int)
def attr(): return dict.fromkeys('a')
def comp(): return [len(x) for x in ('a', 'bc')], [str(i) for i in range(2)]
def lam(): return (lambda s: len(s))('abc')
def default(f=len): return f('abc')
def splat(a): return len(*a), max(*[1, 2], **{})
def scoped(): return sorted(locals())
def raises():
    try: raise ValueError('v')
    except Exception as e: return type(e).__name__, str(e)
def base():
    class D(int): pass
    return D.__mro__[1]
def handler():
    try: raise KeyError('k')
    except ValueError: return 'handled'
    except KeyError: return 'not'
def gen(): return list(len(s) for s in 'ab')
def local(len): return len('abc')
class Base:
    def hi(self, *a): return ('base',) + a
class Bare(Base):
    def hi(self): return super().hi(len('ab'))
class Named(Base):
    def hi(self): return super(Named, self).hi(1)
def supers():
    class Inner(Base):
        def hi(self): return super(Inner, self).hi(2)
        def bare(self): return super().hi(3)
    return Bare().hi(), Named().hi(), Inner().hi(), Inner().bare()
class A:
    def m(self, x): return isinstance(x, int), len('abc'), int('4')
    @staticmethod
    def s(): return len('ab')
    @classmethod
    def c(cls): return int('5')
    @property
    def p(self): return len
def inner():
    class B:
        def m(self): return len('abc')
    return B().m()
'''


class Copies:
    """Modules made of SRC, each under a name of its own."""

    def __enter__(self):
        self.where, self.made = tempfile.mkdtemp(), []
        sys.path.insert(0, self.where)
        return self

    def __call__(self):
        name = 'hidden_builtin_%d' % len(self.made)
        with open(os.path.join(self.where, name + '.py'), 'w') as f:
            f.write(SRC)
        importlib.invalidate_caches()
        self.made.append(name)
        return importlib.import_module(name)

    def __exit__(self, *exc):
        sys.path.remove(self.where)
        for name in self.made:
            sys.modules.pop(name, None)
        shutil.rmtree(self.where)


def mine(*a, **k):
    return 'mine'


class Mine:
    def __init__(self, *a, **k):
        pass


def show(v):
    if v is mine:
        return 'MINE'
    if v is Mine:
        return 'Mine'
    if isinstance(v, Mine):
        return 'a Mine'
    if isinstance(v, (tuple, list)):
        return type(v)(show(x) for x in v)
    return getattr(v, '__name__', '?') if callable(v) else v


def go(f):
    try:
        return show(f())
    except Exception as e:
        return type(e).__name__, str(e)


def uses(m):
    a = m.A()
    calls = {
        'value': m.value, 'fcall': lambda: m.fcall('abc'), 'nested': lambda: m.nested('abc'),
        'class_call': m.class_call, 'class_kw': m.class_kw, 'class_value': m.class_value,
        'inst': lambda: m.inst(1), 'attr': m.attr, 'comp': m.comp, 'lam': m.lam,
        'default': m.default, 'splat': lambda: m.splat(['ab']), 'scoped': m.scoped,
        'raises': m.raises, 'base': m.base, 'handler': m.handler, 'gen': m.gen,
        'local': lambda: m.local(mine), 'method': lambda: a.m(1), 'static': a.s,
        'class': a.c, 'property': lambda: a.p, 'inner': m.inner}
    return {name: go(f) for name, f in calls.items()}


PATCHES = [
    ('len', mine), ('int', mine), ('int', Mine), ('ValueError', KeyError), ('Exception', ValueError),
    ('KeyError', OSError), ('dict', Mine), ('str', mine), ('isinstance', mine), ('locals', mine),
    ('max', mine), ('range', lambda n: 'xy'), ('list', mine), ('None', 5), ('True', 0)]


class Super:
    def __init__(self, *a):
        self.given = len(a)

    def hi(self, *a):
        return ('hidden', self.given) + a


def results():
    r = {}
    with Copies() as fresh:
        r['unpatched'] = plain = uses(fresh())

        def changed(m):
            return {name: v for name, v in uses(m).items() if v != plain[name]}

        for name, value in PATCHES:
            m = fresh()
            setattr(m, name, value)
            label = '%s = %s' % (name, getattr(value, '__name__', value))
            r[label] = changed(m)
            delattr(m, name)
            r['del, ' + label] = changed(m)
        m = fresh()
        vars(m)['len'] = mine
        r['vars(m)[...]'] = changed(m)
        del vars(m)['len']
        r['del vars(m)[...]'] = changed(m)
        m = fresh()
        vars(m).update(int=mine)
        r['vars(m).update'] = changed(m)
        m = fresh()
        exec('def len(x): return "exec"', vars(m))
        r['exec in the module'] = changed(m)
        m = fresh()
        with mock.patch.object(m, 'int', mine, create=True):
            r['mock.patch'] = changed(m)
        r['after mock.patch'] = changed(m)
        m.len = mine
        r['another module'] = changed(fresh())

    # super(), in the module and in what exec() runs
    executed = {'__name__': 'executed'}
    exec(SRC, executed)
    with Copies() as fresh:
        m = fresh()
        for label, supers, names in (('a module', m.supers, vars(m)),
                                     ('an exec', executed['supers'], executed)):
            before = supers()
            names['super'] = Super
            hidden = supers()
            del names['super']
            r['super in ' + label] = before, hidden, supers()

    # the library's own modules
    def wrapped():
        return textwrap.wrap('aa bb', 50)
    with mock.patch.object(textwrap, 'len', lambda s: 100, create=True):
        r['textwrap.len'] = wrapped()
    r['after textwrap.len'] = wrapped()
    statistics.sorted = lambda data: [7, 7, 7]
    r['statistics.sorted'] = statistics.median([1, 2, 3])
    del statistics.sorted
    r['after statistics.sorted'] = statistics.median([1, 2, 3])
    return r


r = results()


EXPECTED = {
    'unpatched': {'value': 'len', 'fcall': 3, 'nested': 1, 'class_call': 3, 'class_kw': {'a': 1}, 'class_value': 'int', 'inst': True, 'attr': {'a': None}, 'comp': ([1, 2], ['0', '1']), 'lam': 3, 'default': 3, 'splat': (2, 2), 'scoped': [], 'raises': ('ValueError', 'v'), 'base': 'int', 'handler': 'not', 'gen': [1, 1], 'local': 'mine', 'method': (True, 3, 4), 'static': 2, 'class': 5, 'property': 'len', 'inner': 3},
    'len = mine': {'value': 'MINE', 'fcall': 'mine', 'nested': 'mine', 'comp': (['mine', 'mine'], ['0', '1']), 'lam': 'mine', 'splat': ('mine', 2), 'gen': ['mine', 'mine'], 'method': (True, 'mine', 4), 'static': 'mine', 'property': 'MINE', 'inner': 'mine'},
    'del, len = mine': {},
    'int = mine': {'class_call': 'mine', 'class_value': 'MINE', 'inst': ('TypeError', 'isinstance() arg 2 must be a type, a tuple of types, or a union'), 'base': ('TypeError', "function() argument 'code' must be code, not str"), 'method': ('TypeError', 'isinstance() arg 2 must be a type, a tuple of types, or a union'), 'class': 'mine'},
    'del, int = mine': {},
    'int = Mine': {'class_call': 'a Mine', 'class_value': 'Mine', 'inst': False, 'base': 'Mine', 'method': (False, 3, 'a Mine'), 'class': 'a Mine'},
    'del, int = Mine': {},
    'ValueError = KeyError': {'raises': ('KeyError', "'v'"), 'handler': 'handled'},
    'del, ValueError = KeyError': {},
    'Exception = ValueError': {},
    'del, Exception = ValueError': {},
    'KeyError = OSError': {},
    'del, KeyError = OSError': {},
    'dict = Mine': {'class_kw': 'a Mine', 'attr': ('AttributeError', "type object 'Mine' has no attribute 'fromkeys'")},
    'del, dict = Mine': {},
    'str = mine': {'nested': 4, 'comp': ([1, 2], ['mine', 'mine']), 'raises': ('ValueError', 'mine')},
    'del, str = mine': {},
    'isinstance = mine': {'inst': 'mine', 'method': ('mine', 3, 4)},
    'del, isinstance = mine': {},
    'locals = mine': {'scoped': ['e', 'i', 'm', 'n']},
    'del, locals = mine': {},
    'max = mine': {'splat': (2, 'mine')},
    'del, max = mine': {},
    'range = <lambda>': {'comp': ([1, 2], ['x', 'y'])},
    'del, range = <lambda>': {},
    'list = mine': {'gen': 'mine'},
    'del, list = mine': {},
    'None = 5': {},
    'del, None = 5': {},
    'True = 0': {},
    'del, True = 0': {},
    'vars(m)[...]': {'value': 'MINE', 'fcall': 'mine', 'nested': 'mine', 'comp': (['mine', 'mine'], ['0', '1']), 'lam': 'mine', 'splat': ('mine', 2), 'gen': ['mine', 'mine'], 'method': (True, 'mine', 4), 'static': 'mine', 'property': 'MINE', 'inner': 'mine'},
    'del vars(m)[...]': {},
    'vars(m).update': {'class_call': 'mine', 'class_value': 'MINE', 'inst': ('TypeError', 'isinstance() arg 2 must be a type, a tuple of types, or a union'), 'base': ('TypeError', "function() argument 'code' must be code, not str"), 'method': ('TypeError', 'isinstance() arg 2 must be a type, a tuple of types, or a union'), 'class': 'mine'},
    'exec in the module': {'fcall': 'exec', 'nested': 'exec', 'comp': (['exec', 'exec'], ['0', '1']), 'lam': 'exec', 'splat': ('exec', 2), 'gen': ['exec', 'exec'], 'method': (True, 'exec', 4), 'static': 'exec', 'inner': 'exec'},
    'mock.patch': {'class_call': 'mine', 'class_value': 'MINE', 'inst': ('TypeError', 'isinstance() arg 2 must be a type, a tuple of types, or a union'), 'base': ('TypeError', "function() argument 'code' must be code, not str"), 'method': ('TypeError', 'isinstance() arg 2 must be a type, a tuple of types, or a union'), 'class': 'mine'},
    'after mock.patch': {},
    'another module': {},
    'super in a module': ((('base', 2), ('base', 1), ('base', 2), ('base', 3)), (('hidden', 0, 2), ('hidden', 2, 1), ('hidden', 2, 2), ('hidden', 0, 3)), (('base', 2), ('base', 1), ('base', 2), ('base', 3))),
    'super in an exec': ((('base', 2), ('base', 1), ('base', 2), ('base', 3)), (('hidden', 0, 2), ('hidden', 2, 1), ('hidden', 2, 2), ('hidden', 0, 3)), (('base', 2), ('base', 1), ('base', 2), ('base', 3))),
    'textwrap.len': ['a', 'a', 'b', 'b'],
    'after textwrap.len': ['aa bb'],
    'statistics.sorted': 7,
    'after statistics.sorted': 2,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

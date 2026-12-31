"""A module made by hand holds any number of names, as an imported one does (#3711).

GemStone gives an object 255 attributes at most.  An imported module keeps the rest
elsewhere, and one from types.ModuleType or importlib.util.module_from_spec did
not: a setattr past the limit raised MemoryError, and a store through its __dict__
ended the program.
"""
import importlib.util
import os
import shutil
import sys
import tempfile
import types

N = 400
r = {}


def attempt(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__, str(e)


def plain(names):
    return [n for n in names if not n.startswith('__')]


def check(label, m, prefix='a'):
    """Every way to read the names of a module that holds N of them."""
    names = [prefix + str(i) for i in range(N)]
    d = m.__dict__
    r[label] = [
        [getattr(m, n) for n in names] == list(range(N)),
        [d[n] for n in names] == list(range(N)),
        plain(d) == names, plain(vars(m)) == names, sorted(names) == plain(dir(m)),
        names[-1] in d, 'nothing' in d, hasattr(m, 'nothing'), len(plain(d.keys()))]


# setattr, and the type stays the module type.
m = types.ModuleType('by_setattr', 'its docstring')
for i in range(N):
    setattr(m, 'a%d' % i, i)
check('setattr', m)
r['type'] = [type(m) is types.ModuleType, m.__class__ is types.ModuleType,
             isinstance(m, types.ModuleType), type(m).__name__, repr(m),
             m.__name__, m.__doc__, m.__spec__, m.__loader__]
r['no new class shows'] = [c.__name__ for c in types.ModuleType.__subclasses__()
                           if 'pill' in c.__name__]
r['nor can it be imported'] = [attempt(__import__, n)[0] for n in (
    'PyManyNamesModule', 'NativeModule')]
r['a missing name'] = attempt(getattr, m, 'nothing')

# Rebinding and deleting on both sides of the limit.
m.a3 = 'three'
m.a300 = 'three hundred'
del m.a4, m.a301
r['rebound and deleted'] = [
    m.a3, m.a300, hasattr(m, 'a4'), hasattr(m, 'a301'), 'a301' in vars(m),
    attempt(delattr, m, 'a301')[0], len(plain(vars(m)))]
m.a301 = 'again'
m.a4 = 'again too'
r['stored again'] = m.a301, m.a4, plain(vars(m))[-2:]

# Through __dict__.
m = types.ModuleType('by_dict')
for i in range(N):
    m.__dict__['a%d' % i] = i
check('__dict__', m)
d = vars(m)
r['dict methods'] = [
    d.pop('a399'), d.pop('a399', 'gone'), d.get('a398'), d.setdefault('a397', 0),
    d.setdefault('a500', 5), m.a500, len(plain(d.copy())), len(plain(dict(d)))]
del d['a398']
r['deleted through __dict__'] = hasattr(m, 'a398'), attempt(d.__delitem__, 'a398')
m = types.ModuleType('by_update')
vars(m).update({'a%d' % i: i for i in range(N)})
check('update', m)

# Code run in it: functions read, store and delete globals past the limit.
m = types.ModuleType('by_exec')
exec('\n'.join('a%d = %d' % (i, i) for i in range(N)) + '''
def read():
    return a0, a399, late
def store(v):
    global a399, fresh
    a399 = v
    fresh = v + 1
def delete():
    global a350
    del a350
class C:
    def f(self):
        return a380
late = 'late'
''', m.__dict__)
r['exec'] = m.read(), m.C().f()
m.store(7)
m.delete()
r['exec after a store'] = m.read(), m.a399, m.fresh, hasattr(m, 'a350'), m.C.__module__

directory = tempfile.mkdtemp()
try:
    path = os.path.join(directory, 'many_names.py')
    with open(path, 'w') as f:
        f.write('\n'.join('a%d = %d' % (i, i) for i in range(N)))
        f.write('\ndef last():\n    return a399\n')
    spec = importlib.util.spec_from_file_location('many_names', path)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    r['module_from_spec'] = [m.a0, m.a399, m.last(), type(m) is types.ModuleType,
                             m.__file__ == path, m.__spec__ is spec,
                             repr(m) == '<module %r from %r>' % ('many_names', path)]

    # A star import into a module made by hand.
    sys.path.insert(0, directory)
    sys.modules.pop('many_names', None)
    m = types.ModuleType('takes_all')
    exec('from many_names import *\nz = a0 + a399 + last()', m.__dict__)
    r['star import'] = m.z, m.a399
finally:
    sys.path[:] = [p for p in sys.path if p != directory]
    sys.modules.pop('many_names', None)
    shutil.rmtree(directory)


# A subclass, and a module that changes its class while it holds many names.
class Counting(types.ModuleType):
    reads = 0

    def total(self):
        return sum(v for k, v in vars(self).items() if k.startswith('a'))


m = Counting('of_a_subclass')
for i in range(N):
    setattr(m, 'a%d' % i, i)
check('subclass', m)
r['subclass method'] = m.total(), type(m) is Counting
m = types.ModuleType('changes_class')
for i in range(N):
    setattr(m, 'a%d' % i, i)
m.__class__ = Counting
check('class changed', m)
r['class changed: method'] = m.total(), type(m) is Counting, repr(m)
m.__class__ = types.ModuleType
check('class changed back', m)
r['class changed back: type'] = type(m) is types.ModuleType, hasattr(m, 'total')


class Growing(types.ModuleType):
    """Stores past the limit from its own method, so that the module is in use."""

    def grow(self):
        for i in range(N):
            setattr(self, 'a%d' % i, i)
        return self.a399, len(plain(vars(self)))


r['grows in its own method'] = Growing('growing').grow()

# Two such modules do not share names.
one, two = types.ModuleType('one'), types.ModuleType('two')
for i in range(N):
    setattr(one, 'a%d' % i, i)
    setattr(two, 'a%d' % i, -i)
del one.a390
r['two modules'] = one.a399, two.a399, hasattr(one, 'a390'), two.a390

EXPECTED = {
    'setattr': [True, True, True, True, True, True, False, False, 400],
    'type': [True, True, True, 'module', "<module 'by_setattr'>", 'by_setattr', 'its docstring', None, None],
    'no new class shows': [],
    'nor can it be imported': ['ModuleNotFoundError', 'ModuleNotFoundError'],
    'a missing name': ('AttributeError', "module 'by_setattr' has no attribute 'nothing'"),
    'rebound and deleted': ['three', 'three hundred', False, False, False, 'AttributeError', 398],
    'stored again': ('again', 'again too', ['a301', 'a4']),
    '__dict__': [True, True, True, True, True, True, False, False, 400],
    'dict methods': [399, 'gone', 398, 397, 5, 5, 400, 400],
    'deleted through __dict__': (False, ('KeyError', "'a398'")),
    'update': [True, True, True, True, True, True, False, False, 400],
    'exec': ((0, 399, 'late'), 380),
    'exec after a store': ((0, 7, 'late'), 7, 8, False, 'by_exec'),
    'module_from_spec': [0, 399, 399, True, True, True, True],
    'star import': (798, 399),
    'subclass': [True, True, True, True, True, True, False, False, 400],
    'subclass method': (79800, True),
    'class changed': [True, True, True, True, True, True, False, False, 400],
    'class changed: method': (79800, True, "<module 'changes_class'>"),
    'class changed back': [True, True, True, True, True, True, False, False, 400],
    'class changed back: type': (True, False),
    'grows in its own method': (399, 400),
    'two modules': (399, -399, False, -390),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

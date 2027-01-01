"""``o.d(1)'' and ``m.g(1)'', where the def has more parameters than that, go on
meaning what the name means now (#3999).

No method takes just the arguments given, so such a call misses, and Grail goes
straight from the miss to what the last one came to.  Each check calls first,
changes something, and calls again.
"""

import importlib
import os
import shutil
import sys
import tempfile

RESULTS = {}
FOLDER = tempfile.mkdtemp()
COUNT = [0]


def load(source):
    name = 'zz_defaults_%d' % COUNT[0]
    COUNT[0] += 1
    with open(os.path.join(FOLDER, name + '.py'), 'w') as f:
        f.write(source)
    sys.path.insert(0, FOLDER)
    try:
        importlib.invalidate_caches()
        return importlib.import_module(name)
    finally:
        sys.path.remove(FOLDER)


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = type(e).__name__, str(e)
    RESULTS[name] = True if got == expected else got


def tell(op):
    try:
        return op()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def one(o): return tell(lambda: o.d(1))
def none(o): return tell(lambda: o.e())
def many(o): return tell(lambda: o.s(1, 2, 3, 4, 5))


def calls(o):
    return [(one(o), none(o), many(o)) for _ in range(3)][-1]


def fresh():
    class A:
        def d(self, a, b='-'): return 'A.d', a, b
        def e(self, a='-'): return 'A.e', a
        def s(self, *a): return 'A.s', a

    class B(A):
        pass
    return A, B


WAS = ('A.d', 1, '-'), ('A.e', '-'), ('A.s', (1, 2, 3, 4, 5))


def after(change):
    """What the calls come to on an A, a B and the B changed, before and after."""
    A, B = fresh()
    o = B()
    before = [calls(x) for x in (A(), B(), o, A(), B(), o)]
    if before != [WAS] * 6:
        return before
    change(A, B, o)
    return [calls(x) for x in (A(), B(), o)]


def NEW(*a): return ('new',) + a[-1:]


ALL = ('new', 1), ('new',), ('new', 5)


def put(K):
    K.d = K.s = NEW
    K.e = lambda *a: ('new',)


check('nothing', lambda: after(lambda A, B, o: None), [WAS] * 3)
check('store_on_the_class', lambda: after(lambda A, B, o: put(A)), [ALL] * 3)
check('store_on_the_subclass', lambda: after(lambda A, B, o: put(B)), [WAS, ALL, ALL])
check('store_on_the_instance', lambda: after(lambda A, B, o: put(o)), [WAS, WAS, ALL])


def deleted(A, B, o): del A.d, A.e, A.s


check('deleted', lambda: after(deleted), [tuple(
    "AttributeError: '%s' object has no attribute '%s'" % (c, n) for n in 'des') for c in 'ABB'])


def with_exact_arity(A, B, o):
    B.d = lambda self, a: ('B.d', a)
    B.e = lambda self: 'B.e'
    B.s = lambda self, a, b, c, d, e: ('B.s', e)


check('with_exact_arity', lambda: after(with_exact_arity),
      [WAS] + [(('B.d', 1), 'B.e', ('B.s', 5))] * 2)


def other_class(A, B, o):
    class C:
        def d(self, a, b=7): return 'C.d', a, b
        def e(self, *a): return 'C.e', a
        def s(self, a, *b, c=8): return 'C.s', b, c
    o.__class__ = C
    B.__bases__ = (C,)


C_CALLS = ('C.d', 1, 7), ('C.e', ()), ('C.s', (2, 3, 4, 5), 8)
check('other_class', lambda: after(other_class), [WAS, C_CALLS, C_CALLS])


def other_defaults(A, B, o):
    A.d.__defaults__ = ('other',)


check('other_defaults', lambda: after(other_defaults), [(('A.d', 1, 'other'),) + WAS[1:]] * 3)


def errors():
    class A:
        def d(self, a, b, c=1): return a, b, c
        def n(self, a=1): return a
    o = A()
    return [tell(lambda: o.d(1, 2)), tell(lambda: o.d(1)), tell(lambda: o.d()),
            tell(lambda: o.d(1, 2, 3, 4)), tell(lambda: o.n(1, 2)), tell(lambda: o.d(1, 2))]


check('errors', errors, [
    (1, 2, 1),
    "TypeError: errors.<locals>.A.d() missing 1 required positional argument: 'b'",
    "TypeError: errors.<locals>.A.d() missing 2 required positional arguments: 'a' and 'b'",
    "TypeError: errors.<locals>.A.d() takes from 3 to 4 positional arguments but 5 were given",
    "TypeError: errors.<locals>.A.n() takes from 1 to 2 positional arguments but 3 were given",
    (1, 2, 1)])


def argument_changes_it():
    """The method is found before the arguments are evaluated."""
    class A:
        def d(self, a, b='-'): return 'A.d', a, b

    def swap(o):
        A.d = lambda self, a: ('new', a)
        return 1
    o = A()
    o.d(1), o.d(1)
    return [o.d(swap(o)), o.d(swap(o)), o.d(1)]


check('argument_changes_it', argument_changes_it, [('A.d', 1, '-'), ('new', 1), ('new', 1)])


def recursion():
    class A:
        def down(self, n, seen=()):
            return self.down(n - 1, seen + (n,)) if n else seen

        def count(self, n, step=1):
            return 1 + self.count(n - step) if n > 0 else 0
    return A().down(5), A().count(100)


check('recursion', recursion, ((5, 4, 3, 2, 1), 100))


def special():
    """A __getattr__, a property, a slot and a class attribute under the names."""
    class G:
        def __getattr__(self, n): return lambda *a: (n, a)

    class P(G):
        @property
        def d(self): return lambda a: ('prop', a)

    class S(G):
        __slots__ = 'd', 'e', 's'

        def __init__(self): self.d = self.e = self.s = lambda *a: a

    class N(G):
        d = len
        e = dict
        s = staticmethod(lambda *a: a)
    g = ('d', (1,)), ('e', ()), ('s', (1, 2, 3, 4, 5))
    return [calls(K()) for K in (G, P, S, N)] == [
        g, (('prop', 1),) + g[1:], ((1,), (), (1, 2, 3, 4, 5)),
        ("TypeError: object of type 'int' has no len()", {}, (1, 2, 3, 4, 5))]


check('special', special, True)

SOURCE = '''
def d(a, b='-'): return 'm.d', a, b
def e(a='-'): return 'm.e', a
def s(*a): return 'm.s', a
def own(): return d(1), e(), s(1, 2, 3, 4, 5)
def bind():
    global d, e, s
    d = s = lambda *a: ('bound', a[-1])
    e = lambda: 'bound'
'''
M_WAS = ('m.d', 1, '-'), ('m.e', '-'), ('m.s', (1, 2, 3, 4, 5))
M_NEW = ('new', 1), ('new',), ('new', 5)


def module_after(change):
    m = load(SOURCE)
    before = [calls(m), calls(m), m.own()]
    if before != [M_WAS] * 3:
        return before
    try:
        change(m)
        return [calls(m), calls(m), tell(m.own)]
    finally:
        sys.modules.pop(m.__name__, None)


check('module', lambda: module_after(lambda m: None), [M_WAS] * 3)
check('module_store', lambda: module_after(put), [M_NEW] * 3)
check('module_store_from_import', lambda: module_after(
    lambda m: (setattr(m, 'd', NEW), m.d)), [(M_NEW[0],) + M_WAS[1:]] * 3)


def module_deleted(m): del m.d, m.e, m.s


check('module_deleted', lambda: [[x.partition(' has ')[2] for x in r]
                                 for r in module_after(module_deleted)[:2]],
      [["no attribute '%s'" % n for n in 'des']] * 2)


def module_put_back(m):
    was = m.d, m.e, m.s
    put(m)
    calls(m)
    m.d, m.e, m.s = was


check('module_put_back', lambda: module_after(module_put_back), [M_WAS] * 3)


def module_reloaded(m):
    with open(m.__file__, 'w') as f:
        f.write(SOURCE.replace("'m.", "'again.").replace("b='-'", "b='longer'"))
    sys.path.insert(0, FOLDER)
    try:
        importlib.reload(m)
    finally:
        sys.path.remove(FOLDER)


check('module_reloaded', lambda: module_after(module_reloaded), [
    (('again.d', 1, 'longer'), ('again.e', '-'), ('again.s', (1, 2, 3, 4, 5)))] * 3)


def module_getattr():
    m = load("def __getattr__(n): return lambda *a: (n, a)\ndef d(a, b=2): return a, b")
    got = [calls(m), calls(m)]
    del m.d
    return got + [calls(m)]


check('module_getattr', module_getattr,
      [((1, 2), ('e', ()), ('s', (1, 2, 3, 4, 5)))] * 2
      + [(('d', (1,)), ('e', ()), ('s', (1, 2, 3, 4, 5)))])


def module_getattr_reads():
    """The module's __getattr__ answers for a def deleted from it, and may miss."""
    m = load('''
x = 1
def __getattr__(n):
    if n == 'gone': raise AttributeError('no ' + n)
    return 'asked for ' + n
def d(a): return a
def gone(a, b=2): return a
''')
    m.d(1), m.gone(1)
    del m.x, m.d, m.gone
    return [m.x, m.d, getattr(m, 'd'), getattr(m, 'gone', 'default'), hasattr(m, 'gone'),
            tell(lambda: m.gone), tell(lambda: m.gone(1)), 'd' in vars(m)]


check('module_getattr_reads', module_getattr_reads, [
    'asked for x', 'asked for d', 'asked for d', 'default', False,
    'AttributeError: no gone', 'AttributeError: no gone', False])


def module_getattr_comes_and_goes():
    """A module of a circular import reads the first one's, and then it is deleted."""
    name = 'zz_defaults_importer'
    with open(os.path.join(FOLDER, name + '.py'), 'w') as f:
        f.write('import sys\nfirst = sys.modules[FIRST]\n'
                'got = first.later, first.nope'.replace('FIRST', repr('zz_defaults_%d' % COUNT[0])))
    m = load('def __getattr__(n): return "asked for " + n\n'
             'import %s as other\ndef later(): pass' % name)
    got = [m.other.got, m.later.__name__, m.nope]
    del m.__getattr__
    return got + [tell(lambda: m.nope).replace(m.__name__, 'M')]


check('module_getattr_comes_and_goes', module_getattr_comes_and_goes, [
    ('asked for later', 'asked for nope'), 'later', 'asked for nope',
    "AttributeError: module 'M' has no attribute 'nope'"])


def module_errors():
    m = load('def d(a, b, c=1): return a, b, c')
    return [tell(lambda: m.d(1, 2)), tell(lambda: m.d(1)), tell(lambda: m.d(1, 2, 3, 4)),
            tell(lambda: m.d(1, 2))]


check('module_errors', module_errors, [
    (1, 2, 1), "TypeError: d() missing 1 required positional argument: 'b'",
    'TypeError: d() takes from 2 to 3 positional arguments but 4 were given', (1, 2, 1)])

shutil.rmtree(FOLDER)


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK ' + name if got is True else 'FAIL %s %s' % (name, got))

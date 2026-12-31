"""``Sub.f`` is ``Base.f`` again after ``Sub.f = x; del Sub.f`` (#3765).

A store on a class, or on an instance of it, compiles a dispatcher for the name
on that class, which stays after the delete. A read off the class took it for a
def of the class's own and answered another object than Base's function. And the
store dropped every class's kept handle of the name, so Base.f itself read as a
new object.
"""
import functools
import pickle


class Base:
    def f(self):
        return 'b'

    def g(self, x, y=2):
        return ('b', x, y)

    @classmethod
    def c(cls):
        return ('c', cls.__name__)

    @staticmethod
    def s(x):
        return ('s', x)

    def __len__(self):
        return 5


def sub():
    class Sub(Base):
        pass
    return Sub


r = {}

base_f = Base.f
base_g = Base.g
S = sub()
S.f = lambda self: 's'
r['stored'] = [S.f is Base.f, S.f(1), S().f(), Base.f is base_f, Base().f()]
del S.f
r['deleted'] = [S.f is Base.f, Base.f is base_f, S.f(1), S().f(), S.f.__qualname__]
r['deleted_twice'] = []
for value in (1, None, lambda self: 't'):
    S.f = value
    del S.f
    r['deleted_twice'].append((S.f is base_f, S().f()))

S = sub()
S.f
S.g = lambda self, *a: 'patched'
del S.g
r['with_arguments'] = [S.g is base_g, S.g(S(), 1), S().g(1, y=3), S().g(x=4)]

# a store on an instance leaves the class's method what it was
S = sub()
o = S()
o.f = lambda: 'o'
r['instance_store'] = [S.f is Base.f, S.f(o), o.f(), S().f(), Base.f is base_f]
del o.f
r['instance_delete'] = [S.f is Base.f, o.f(), o.f.__func__ is base_f]


# made in a function: ``del Own.f`` leaves the def of an IMPORTED class, which
# other sessions share, where it is
def own():
    class Own(Base):
        def f(self):
            return 'own'

        def g(self, x):
            return ('own', x)
    return Own


Own = own()
own_g = Own.g
i = Own()
i.g = lambda x: 'i'
r['own_def'] = [Own.g is Base.g, Own.g(i, 1), own_g(i, 1), i.g(1), Own().g(1),
                Own.g.__qualname__.split('.')[-1]]
own_f = Own.f
Own.f = lambda self: 'patched'
r['own_patched'] = [Own().f(), own_f(Own()), Own.f is Base.f, Base.f is base_f]
del Own.f
r['own_deleted'] = [Own.f is Base.f, Own().f(), own_f(Own()), Base.f is base_f]


class Leaf(Own):
    pass


Leaf.g = 1
del Leaf.g
r['grandchild'] = [Leaf.g is Own.g, Leaf.g is Base.g, Leaf().g(7)]


class D(dict):
    pass


class T(tuple):
    pass


get = dict.get
D.get = lambda self, k: 'x'
seen = D().get(1)
del D.get
T.count = 3
del T.count
r['builtin'] = [seen, D.get is dict.get, dict.get is get, D.get.__qualname__,
                D(a=1).get('a'), T.count is tuple.count, T((1, 1)).count(1)]
r['pickled'] = [pickle.loads(pickle.dumps(D.get)) is dict.get]


# several bases: the first in the MRO to have the name
class A:
    pass


class B:
    def f(self):
        return 'B'

    def h(self):
        return 'Bh'


class M(A, B):
    pass


b_f = B.f
M.f = 1
del M.f
r['second_base'] = [B.f is b_f, M().f(), M.f(M()), M().h()]


class Top:
    def f(self):
        return 'Top'


class Left(Top):
    pass


class Right(Top):
    def f(self):
        return 'Right'


class Diamond(Left, Right):
    pass


class Below(Diamond):
    pass


for cls in (Diamond, Below):
    x = cls()
    x.f = 1
    cls.f = 2
    del cls.f
r['diamond'] = [Diamond.f(Diamond()), Diamond().f(), Below.f(Below()), Below().f(),
                Diamond.f is Top.f]

S = sub()
S.c = 1
S.s = 2
del S.c, S.s
r['class_and_static'] = [S.c(), S.s(3), S.c.__func__ is Base.c.__func__,
                         Base.c(), Base.s(4)]

S = sub()
S.__len__ = lambda self: 9
n = len(S())
del S.__len__
r['dunder'] = [n, len(S()), S.__len__ is Base.__len__]

# a handle taken before a patch runs what it was taken from
S = sub()
bound = S().f
handle = S.f
S.f = lambda self: 'new'
r['held'] = [bound(), handle(S()), S().f()]
Base.f = lambda self: 'new base'
r['base_patched'] = [handle(S()), base_f(S()), Base.f is base_f, Base().f()]
del S.f
r['base_patched_and_deleted'] = [S().f(), S.f is Base.f]
Base.f = base_f
r['base_restored'] = [S().f(), Base.f is base_f, S.f is base_f]


class Override(Base):
    pass


def overrides(cls):
    return cls.g is not Base.g


before = overrides(Override)
Override.g = functools.partialmethod(Base.g, 1)
during = overrides(Override)
del Override.g
r['override_test'] = [before, during, overrides(Override)]


EXPECTED = {
    'stored':
        [False, 's', 's', True, 'b'],
    'deleted':
        [True, True, 'b', 'b', 'Base.f'],
    'deleted_twice':
        [(True, 'b'), (True, 'b'), (True, 'b')],
    'with_arguments':
        [True, ('b', 1, 2), ('b', 1, 3), ('b', 4, 2)],
    'instance_store':
        [True, 'b', 'o', 'b', True],
    'instance_delete':
        [True, 'b', True],
    'own_def':
        [False, ('own', 1), ('own', 1), 'i', ('own', 1), 'g'],
    'own_patched':
        ['patched', 'own', False, True],
    'own_deleted':
        [True, 'b', 'own', True],
    'grandchild':
        [True, False, ('own', 7)],
    'builtin':
        ['x', True, True, 'dict.get', 1, True, 2],
    'pickled':
        [True],
    'second_base':
        [True, 'B', 'B', 'Bh'],
    'diamond':
        ['Right', 'Right', 'Right', 'Right', False],
    'class_and_static':
        [('c', 'Sub'), ('s', 3), True, ('c', 'Base'), ('s', 4)],
    'dunder':
        [9, 5, True],
    'held':
        ['b', 'b', 'new'],
    'base_patched':
        ['b', 'b', False, 'new base'],
    'base_patched_and_deleted':
        ['new base', True],
    'base_restored':
        ['b', True, True],
    'override_test':
        [False, True, False],
}


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')

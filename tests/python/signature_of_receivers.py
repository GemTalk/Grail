# Fixture for SignatureOfReceiversTestCase: inspect.signature() of a method
# whose receiver is positional-only (#2640) and of EnumType (#2631).
#
# EXPECTED is CPython 3.14.8's.
import enum
import inspect
import sys

r = {}


class C:
    def m(self, x, /):
        pass

    def only(self, /):
        pass

    def first(self, /, y, *, z=1):
        pass

    def plain(self):
        pass

    def two(self, x):
        pass

    def star(self, *a):
        pass

    def kw(self, /, **k):
        pass

    @classmethod
    def c(cls, /, x):
        pass

    @staticmethod
    def s(x, /):
        pass


class D(C):
    pass


for name in 'm', 'only', 'first', 'plain', 'two', 'star', 'kw', 'c', 's':
    for where, owner in ('C', C), ('C()', C()), ('D', D):
        f = getattr(owner, name)
        r['%s.%s' % (where, name)] = str(inspect.signature(f))
    r['kinds of ' + name] = [int(p.kind) for p in inspect.signature(getattr(C, name)).parameters.values()]
    f = C.__dict__[name]
    f = getattr(f, '__func__', f)
    r['function ' + name] = (str(inspect.signature(f)), f.__code__.co_posonlyargcount)


class WithNew(enum.EnumMeta):
    def __new__(metacls, name, bases, ns, extra=1):
        return super().__new__(metacls, name, bases, ns)


r['EnumMeta'] = str(inspect.signature(enum.EnumMeta))
r['EnumType'] = str(inspect.signature(enum.EnumType))
r['EnumType parameters'] = [(p.name, int(p.kind), p.default is p.empty)
                            for p in inspect.signature(enum.EnumType).parameters.values()]
r['own __new__'] = str(inspect.signature(WithNew))
r['Enum'] = str(inspect.signature(enum.Enum))

EXPECTED = {
    'C.m': '(self, x, /)',
    'C().m': '(x, /)',
    'D.m': '(self, x, /)',
    'kinds of m': [0, 0],
    'function m': ('(self, x, /)', 2),
    'C.only': '(self, /)',
    'C().only': '()',
    'D.only': '(self, /)',
    'kinds of only': [0],
    'function only': ('(self, /)', 1),
    'C.first': '(self, /, y, *, z=1)',
    'C().first': '(y, *, z=1)',
    'D.first': '(self, /, y, *, z=1)',
    'kinds of first': [0, 1, 3],
    'function first': ('(self, /, y, *, z=1)', 1),
    'C.plain': '(self)',
    'C().plain': '()',
    'D.plain': '(self)',
    'kinds of plain': [1],
    'function plain': ('(self)', 0),
    'C.two': '(self, x)',
    'C().two': '(x)',
    'D.two': '(self, x)',
    'kinds of two': [1, 1],
    'function two': ('(self, x)', 0),
    'C.star': '(self, *a)',
    'C().star': '(*a)',
    'D.star': '(self, *a)',
    'kinds of star': [1, 2],
    'function star': ('(self, *a)', 0),
    'C.kw': '(self, /, **k)',
    'C().kw': '(**k)',
    'D.kw': '(self, /, **k)',
    'kinds of kw': [0, 4],
    'function kw': ('(self, /, **k)', 1),
    'C.c': '(x)',
    'C().c': '(x)',
    'D.c': '(x)',
    'kinds of c': [1],
    'function c': ('(cls, /, x)', 1),
    'C.s': '(x, /)',
    'C().s': '(x, /)',
    'D.s': '(x, /)',
    'kinds of s': [0],
    'function s': ('(x, /)', 1),
    'EnumMeta': '(cls, bases, classdict, *, boundary=None, _simple=False, **kwds)',
    'EnumType': '(cls, bases, classdict, *, boundary=None, _simple=False, **kwds)',
    'EnumType parameters': [('cls', 1, True), ('bases', 1, True), ('classdict', 1, True), ('boundary', 3, False), ('_simple', 3, False), ('kwds', 4, True)],
    'own __new__': '(name, bases, ns, extra=1)',
    'Enum': '(new_class_name, /, names, *, module=None, qualname=None, type=None, start=1, boundary=None)',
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

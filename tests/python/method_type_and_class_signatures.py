"""``types.MethodType(f, obj)`` and the signatures of classes Grail implements.

``types.MethodType(f, obj)`` made an object that let ``__func__`` and
``__self__`` be replaced, had none of the function's attributes, and was made
from anything (#4125).  ``inspect.signature`` of a class that is native in
Grail, or whose constructor reads ``*args``, answered ``()`` (#4123).

Every EXPECTED value is CPython 3.14.8's own answer (``--emit``).
"""

import copy
import enum
import functools
import inspect
import sys
import types

r = {}


def t(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__, str(e)


class A:
    def n(self, x=1):
        "n's doc"
        return self, x
    n.attr = 5

    @classmethod
    def c(cls):
        return cls


def f(s, *a, k=1, **w):
    return s, a, k, w


class Callable:
    def __call__(self, *a):
        return a


a = A()
b = A()
part = functools.partial(f, 1)
kinds = {'method': A.n, 'def': f, 'lambda': lambda *a: a, 'builtin': len,
         'bound': a.n, 'callable': Callable(), 'partial': part, 'class': A}

for label, func in kinds.items():
    m = types.MethodType(func, a)
    r[label] = (type(m) is types.MethodType, isinstance(m, types.MethodType),
                inspect.ismethod(m), callable(m), m.__func__ is func, m.__self__ is a,
                m == types.MethodType(func, a), m == types.MethodType(func, b),
                hash(m) == hash(types.MethodType(func, a)), m.__get__(b) is m)
    for name in '__func__', '__self__', '__doc__', 'zz':
        r['%s, %s' % (label, name)] = t(setattr, m, name, 1), t(delattr, m, name)
    r['%s, del __class__' % label] = t(delattr, m, '__class__')
    r['%s, still whole' % label] = m.__func__ is func, m.__self__ is a

for label in 'method', 'def', 'lambda', 'builtin':
    m = types.MethodType(kinds[label], 5)
    r['%s of 5' % label] = repr(m), m.__name__, m.__qualname__, t(lambda: m.attr)
m = types.MethodType(A.n, 5)
r['the attributes'] = m.__doc__, m.__dict__, m.__code__ is A.n.__code__, m.__defaults__
r['calls'] = m(), m(3), m(x=4), types.MethodType(f, 'x')(1, k=3, z=4), types.MethodType(part, 2)(3)
r['signature'] = str(inspect.signature(m)), str(inspect.signature(types.MethodType(f, 1)))
r['copy'] = copy.copy(types.MethodType(A.n, a))()[0] is a
r['a builtin, reduced'] = types.MethodType(len, 'ab').__reduce__() == (getattr, ('ab', 'len'))

A.on_class = types.MethodType(f, 7)
r['on a class'] = a.on_class(1), A.on_class()
a.on_instance = types.MethodType(f, a)
r['on an instance'] = a.on_instance(2)[1:], a.on_instance.__self__ is a

r['not callable'] = t(types.MethodType, 1, 2)
r['None'] = t(types.MethodType, len, None)
r['too few'] = t(types.MethodType), t(types.MethodType, len)
r['too many'] = t(types.MethodType, len, 1, 2)
r['keywords'] = t(lambda: types.MethodType(func=len, obj=1))


class Derived(types.ModuleType):
    pass


class WithInit(types.ModuleType):
    def __init__(self, q):
        pass


class DerivedDict(enum.EnumDict):
    pass


for cls in (enum.EnumDict, DerivedDict, enum.EnumType, enum.property,
            types.DynamicClassAttribute, types.MethodType, types.FunctionType,
            types.GenericAlias, types.SimpleNamespace, types.ModuleType, Derived,
            WithInit, types.MappingProxyType, types.CodeType):
    r['signature %d' % len(r)] = t(lambda: str(inspect.signature(cls)))

EXPECTED = {
    'method': (True, True, True, True, True, True, True, False, True, True),
    'method, __func__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'method, __self__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'method, __doc__': (('AttributeError', "attribute '__doc__' of 'method' objects is not writable"), ('AttributeError', "attribute '__doc__' of 'method' objects is not writable")),
    'method, zz': (('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes"), ('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes")),
    'method, del __class__': ('TypeError', "can't delete __class__ attribute"),
    'method, still whole': (True, True),
    'def': (True, True, True, True, True, True, True, False, True, True),
    'def, __func__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'def, __self__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'def, __doc__': (('AttributeError', "attribute '__doc__' of 'method' objects is not writable"), ('AttributeError', "attribute '__doc__' of 'method' objects is not writable")),
    'def, zz': (('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes"), ('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes")),
    'def, del __class__': ('TypeError', "can't delete __class__ attribute"),
    'def, still whole': (True, True),
    'lambda': (True, True, True, True, True, True, True, False, True, True),
    'lambda, __func__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'lambda, __self__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'lambda, __doc__': (('AttributeError', "attribute '__doc__' of 'method' objects is not writable"), ('AttributeError', "attribute '__doc__' of 'method' objects is not writable")),
    'lambda, zz': (('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes"), ('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes")),
    'lambda, del __class__': ('TypeError', "can't delete __class__ attribute"),
    'lambda, still whole': (True, True),
    'builtin': (True, True, True, True, True, True, True, False, True, True),
    'builtin, __func__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'builtin, __self__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'builtin, __doc__': (('AttributeError', "attribute '__doc__' of 'method' objects is not writable"), ('AttributeError', "attribute '__doc__' of 'method' objects is not writable")),
    'builtin, zz': (('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes"), ('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes")),
    'builtin, del __class__': ('TypeError', "can't delete __class__ attribute"),
    'builtin, still whole': (True, True),
    'bound': (True, True, True, True, True, True, True, False, True, True),
    'bound, __func__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'bound, __self__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'bound, __doc__': (('AttributeError', "attribute '__doc__' of 'method' objects is not writable"), ('AttributeError', "attribute '__doc__' of 'method' objects is not writable")),
    'bound, zz': (('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes"), ('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes")),
    'bound, del __class__': ('TypeError', "can't delete __class__ attribute"),
    'bound, still whole': (True, True),
    'callable': (True, True, True, True, True, True, True, False, True, True),
    'callable, __func__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'callable, __self__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'callable, __doc__': (('AttributeError', "attribute '__doc__' of 'method' objects is not writable"), ('AttributeError', "attribute '__doc__' of 'method' objects is not writable")),
    'callable, zz': (('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes"), ('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes")),
    'callable, del __class__': ('TypeError', "can't delete __class__ attribute"),
    'callable, still whole': (True, True),
    'partial': (True, True, True, True, True, True, True, False, True, True),
    'partial, __func__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'partial, __self__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'partial, __doc__': (('AttributeError', "attribute '__doc__' of 'method' objects is not writable"), ('AttributeError', "attribute '__doc__' of 'method' objects is not writable")),
    'partial, zz': (('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes"), ('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes")),
    'partial, del __class__': ('TypeError', "can't delete __class__ attribute"),
    'partial, still whole': (True, True),
    'class': (True, True, True, True, True, True, True, False, True, True),
    'class, __func__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'class, __self__': (('AttributeError', 'readonly attribute'), ('AttributeError', 'readonly attribute')),
    'class, __doc__': (('AttributeError', "attribute '__doc__' of 'method' objects is not writable"), ('AttributeError', "attribute '__doc__' of 'method' objects is not writable")),
    'class, zz': (('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes"), ('AttributeError', "'method' object has no attribute 'zz' and no __dict__ for setting new attributes")),
    'class, del __class__': ('TypeError', "can't delete __class__ attribute"),
    'class, still whole': (True, True),
    'method of 5': ('<bound method A.n of 5>', 'n', 'A.n', 5),
    'def of 5': ('<bound method f of 5>', 'f', 'f', ('AttributeError', "'function' object has no attribute 'attr'")),
    'lambda of 5': ('<bound method <lambda> of 5>', '<lambda>', '<lambda>', ('AttributeError', "'function' object has no attribute 'attr'")),
    'builtin of 5': ('<bound method len of 5>', 'len', 'len', ('AttributeError', "'builtin_function_or_method' object has no attribute 'attr'")),
    'the attributes': ("n's doc", {'attr': 5}, True, (1,)),
    'calls': ((5, 1), (5, 3), (5, 4), ('x', (1,), 3, {'z': 4}), (1, (2, 3), 1, {})),
    'signature': ('(x=1)', '(*a, k=1, **w)'),
    'copy': True,
    'a builtin, reduced': True,
    'on a class': ((7, (1,), 1, {}), (7, (), 1, {})),
    'on an instance': (((2,), 1, {}), True),
    'not callable': ('TypeError', 'first argument must be callable'),
    'None': ('TypeError', 'instance must not be None'),
    'too few': (('TypeError', 'method expected 2 arguments, got 0'), ('TypeError', 'method expected 2 arguments, got 1')),
    'too many': ('TypeError', 'method expected 2 arguments, got 3'),
    'keywords': ('TypeError', 'method() takes no keyword arguments'),
    'signature 72': '(cls_name=None)',
    'signature 73': '(cls_name=None)',
    'signature 74': '(cls, bases, classdict, *, boundary=None, _simple=False, **kwds)',
    'signature 75': '(fget=None, fset=None, fdel=None, doc=None)',
    'signature 76': '(fget=None, fset=None, fdel=None, doc=None)',
    'signature 77': '(function, instance, /)',
    'signature 78': '(code, globals, name=None, argdefs=None, closure=None, kwdefaults=None)',
    'signature 79': '(origin, args, /)',
    'signature 80': '(mapping_or_iterable=(), /, **kwargs)',
    'signature 81': '(name, doc=None)',
    'signature 82': '(name, doc=None)',
    'signature 83': '(q)',
    'signature 84': '(mapping)',
    'signature 85': '(argcount, posonlyargcount, kwonlyargcount, nlocals, stacksize, flags, codestring, constants, names, varnames, filename, name, qualname, firstlineno, linetable, exceptiontable, freevars=(), cellvars=(), /)',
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

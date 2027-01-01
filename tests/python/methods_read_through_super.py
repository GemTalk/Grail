# Fixture for MethodsReadThroughSuperTestCase: ``super().m'' without a call is
# the parent's ordinary bound method, with a method's attributes, type and
# equality (#2617), and what a method bound by ``__get__'' refuses.
#
# EXPECTED is CPython 3.14.8's.
import functools
import inspect
import sys
import types

r = {}


def note(key, thunk):
    try:
        r[key] = thunk()
    except BaseException as e:
        r[key] = '%s: %s' % (type(e).__name__, e)


def deco(f):
    @functools.wraps(f)
    def w(*a, **k):
        return f(*a, **k)
    w.extra = 5
    return w


class A:
    def m(self, x: int = 3, *, k=4) -> str:
        "doc"
        return 'a'
    m.tag = 'T'

    def n(self):
        return __class__

    @classmethod
    def c(cls, y=1):
        "cdoc"
        return cls

    @staticmethod
    def s(z=2):
        "sdoc"
        return 's'

    @deco
    def d(self, q=7):
        "ddoc"

    @property
    def p(self):
        return 7


class L(list):
    def read(self):
        return super().append


class B(A):
    def sm(self):
        return super().m

    def sn(self):
        return super().n

    def sc(self):
        return super().c

    def ss(self):
        return super().s

    def sd(self):
        return super().d

    def si(self):
        return super().__init__

    def sr(self):
        return super().__repr__

    def sp(self):
        return super().p

    @classmethod
    def kc(cls):
        return super().c

    @classmethod
    def km(cls):
        return super().m

    @classmethod
    def kp(cls):
        return super().p

    def m(self):
        return 'b'


b = B()
o = B()
READS = [('m', b.sm), ('n', b.sn), ('c', b.sc), ('s', b.ss), ('d', b.sd),
         ('class c', B.kc), ('class m', B.km), ('append', L().read),
         ('init', b.si), ('repr', b.sr)]
NAMES = ['__annotations__', '__defaults__', '__kwdefaults__', '__doc__', '__name__',
         '__qualname__', '__module__', '__type_params__', 'tag', 'extra', 'missing',
         '__closure__']
BUILTIN = ['__name__', '__qualname__', '__annotations__', 'missing', '__code__', '__func__']


def text(v):
    if type(v) is tuple and v and type(v[0]) is types.CellType:
        return len(v)
    return v if v is None or isinstance(v, (str, int, tuple)) else repr(v)


for name, read in READS:
    h = read()
    native = name in ('append', 'init', 'repr')
    for a in BUILTIN if native else NAMES:
        if a == '__closure__' and name == 'n':
            a = '__code__'
            note(name + ' freevars', lambda: h.__code__.co_freevars)
            continue
        note(name + ' ' + a, lambda: text(getattr(h, a)) if a != '__module__' else h.__module__ == __name__)
    if not native:
        note(name + ' code', lambda: (h.__code__.co_name, h.__code__ is getattr(h, '__func__', h).__code__))
    note(name + ' kinds', lambda: (type(h).__name__, isinstance(h, types.MethodType), inspect.ismethod(h),
                                   inspect.isfunction(h), inspect.isroutine(h), callable(h)))
    note(name + ' signature', lambda: str(inspect.signature(h)))
    note(name + ' hasattr', lambda: [a for a in ('__func__', '__self__', '__get__', '__wrapped__', '__globals__',
                                                 '__call__', '__code__') if hasattr(h, a)])

# --- its function, its receiver and equality
m = b.sm()
n = b.sn()
note('function', lambda: (m.__func__ is A.m, m.__func__ is A.__dict__['m'], m.__self__ is b))
note('calls', lambda: (m(), n() is A, b.sc()() is B, b.ss()(), B.km()(b)))
note('overridden', lambda: (m == b.m, b.m == m, m != b.m, m == b.sm(), m == o.sm()))
note('inherited', lambda: (n == b.n, b.n == n, n != b.n, hash(n) == hash(b.n), {n: 1}[b.n]))
note('MethodType', lambda: (n == types.MethodType(A.n, b), types.MethodType(A.n, b) == n, m == types.MethodType(A.m, b)))
note('__get__', lambda: (n == A.n.__get__(b), A.n.__get__(b) == n, n.__get__(o).__self__ is b))
note('other', lambda: (m == 3, m != 3, m == None))
note('builtin', lambda: (b.sr() == b.__repr__, b.__repr__ == b.sr()))
note('classmethod', lambda: (b.sc() == B.c, B.c == b.sc(), b.sc().__self__ is B))
note('property', lambda: (b.sp(), type(B.kp()).__name__, B.kp().fget.__name__, B.kp().__get__(b, B)))
note('function __get__', lambda: (B.km().__get__(b).__self__ is b, B.km().__get__(None, B) is A.m, m.__get__(None, B) == m))
note('tools', lambda: (inspect.getdoc(m), str(inspect.signature(functools.partial(m, 1))),
                       functools.wraps(m)(lambda: 0).__qualname__))
note('dir', lambda: [a for a in ('__func__', '__self__', 'tag', '__get__', '__code__') if a in dir(m)])


# --- a metaclass's method is bound to the class
class Meta(type):
    def q(cls):
        pass


class Meta2(Meta):
    def q(cls):
        return super().q


class K(metaclass=Meta2):
    pass


note('metaclass', lambda: (type(K.q()).__name__, K.q().__self__ is K, K.q().__func__ is Meta.q))

# --- what a method refuses, and how a miss names its type
for name, h in ('super', m), ('__get__', A.m.__get__(b)), ('builtin', list.append.__get__([])):
    for a in 'x', '__doc__', '__func__', '__self__', '__name__':
        note('%s: store %s' % (name, a), lambda: setattr(h, a, 1))
        note('%s: del %s' % (name, a), lambda: delattr(h, a))
    note(name + ': del __class__', lambda: delattr(h, '__class__'))
for name, h in ('[].append', [].append), ('list.append.__get__', list.append.__get__([])), ('list.append', list.append):
    for a in '__code__', 'missing', '__func__':
        note('%s.%s' % (name, a), lambda: getattr(h, a))

EXPECTED = {
    'm __annotations__': "{'x': <class 'int'>, 'return': <class 'str'>}",
    'm __defaults__': (3,),
    'm __kwdefaults__': "{'k': 4}",
    'm __doc__': 'doc',
    'm __name__': 'm',
    'm __qualname__': 'A.m',
    'm __module__': True,
    'm __type_params__': (),
    'm tag': 'T',
    'm extra': "AttributeError: 'function' object has no attribute 'extra'",
    'm missing': "AttributeError: 'function' object has no attribute 'missing'",
    'm __closure__': None,
    'm code': ('m', True),
    'm kinds': ('method', True, True, False, True, True),
    'm signature': '(x: int = 3, *, k=4) -> str',
    'm hasattr': ['__func__', '__self__', '__get__', '__globals__', '__call__', '__code__'],
    'n __annotations__': '{}',
    'n __defaults__': None,
    'n __kwdefaults__': None,
    'n __doc__': None,
    'n __name__': 'n',
    'n __qualname__': 'A.n',
    'n __module__': True,
    'n __type_params__': (),
    'n tag': "AttributeError: 'function' object has no attribute 'tag'",
    'n extra': "AttributeError: 'function' object has no attribute 'extra'",
    'n missing': "AttributeError: 'function' object has no attribute 'missing'",
    'n freevars': ('__class__',),
    'n code': ('n', True),
    'n kinds': ('method', True, True, False, True, True),
    'n signature': '()',
    'n hasattr': ['__func__', '__self__', '__get__', '__globals__', '__call__', '__code__'],
    'c __annotations__': '{}',
    'c __defaults__': (1,),
    'c __kwdefaults__': None,
    'c __doc__': 'cdoc',
    'c __name__': 'c',
    'c __qualname__': 'A.c',
    'c __module__': True,
    'c __type_params__': (),
    'c tag': "AttributeError: 'function' object has no attribute 'tag'",
    'c extra': "AttributeError: 'function' object has no attribute 'extra'",
    'c missing': "AttributeError: 'function' object has no attribute 'missing'",
    'c __closure__': None,
    'c code': ('c', True),
    'c kinds': ('method', True, True, False, True, True),
    'c signature': '(y=1)',
    'c hasattr': ['__func__', '__self__', '__get__', '__globals__', '__call__', '__code__'],
    's __annotations__': '{}',
    's __defaults__': (2,),
    's __kwdefaults__': None,
    's __doc__': 'sdoc',
    's __name__': 's',
    's __qualname__': 'A.s',
    's __module__': True,
    's __type_params__': (),
    's tag': "AttributeError: 'function' object has no attribute 'tag'",
    's extra': "AttributeError: 'function' object has no attribute 'extra'",
    's missing': "AttributeError: 'function' object has no attribute 'missing'",
    's __closure__': None,
    's code': ('s', True),
    's kinds': ('function', False, False, True, True, True),
    's signature': '(z=2)',
    's hasattr': ['__get__', '__globals__', '__call__', '__code__'],
    'd __annotations__': '{}',
    'd __defaults__': None,
    'd __kwdefaults__': None,
    'd __doc__': 'ddoc',
    'd __name__': 'd',
    'd __qualname__': 'A.d',
    'd __module__': True,
    'd __type_params__': (),
    'd tag': "AttributeError: 'function' object has no attribute 'tag'",
    'd extra': 5,
    'd missing': "AttributeError: 'function' object has no attribute 'missing'",
    'd __closure__': 1,
    'd code': ('w', True),
    'd kinds': ('method', True, True, False, True, True),
    'd signature': '(q=7)',
    'd hasattr': ['__func__', '__self__', '__get__', '__wrapped__', '__globals__', '__call__', '__code__'],
    'class c __annotations__': '{}',
    'class c __defaults__': (1,),
    'class c __kwdefaults__': None,
    'class c __doc__': 'cdoc',
    'class c __name__': 'c',
    'class c __qualname__': 'A.c',
    'class c __module__': True,
    'class c __type_params__': (),
    'class c tag': "AttributeError: 'function' object has no attribute 'tag'",
    'class c extra': "AttributeError: 'function' object has no attribute 'extra'",
    'class c missing': "AttributeError: 'function' object has no attribute 'missing'",
    'class c __closure__': None,
    'class c code': ('c', True),
    'class c kinds': ('method', True, True, False, True, True),
    'class c signature': '(y=1)',
    'class c hasattr': ['__func__', '__self__', '__get__', '__globals__', '__call__', '__code__'],
    'class m __annotations__': "{'x': <class 'int'>, 'return': <class 'str'>}",
    'class m __defaults__': (3,),
    'class m __kwdefaults__': "{'k': 4}",
    'class m __doc__': 'doc',
    'class m __name__': 'm',
    'class m __qualname__': 'A.m',
    'class m __module__': True,
    'class m __type_params__': (),
    'class m tag': 'T',
    'class m extra': "AttributeError: 'function' object has no attribute 'extra'",
    'class m missing': "AttributeError: 'function' object has no attribute 'missing'",
    'class m __closure__': None,
    'class m code': ('m', True),
    'class m kinds': ('function', False, False, True, True, True),
    'class m signature': '(self, x: int = 3, *, k=4) -> str',
    'class m hasattr': ['__get__', '__globals__', '__call__', '__code__'],
    'append __name__': 'append',
    'append __qualname__': 'L.append',
    'append __annotations__': "AttributeError: 'builtin_function_or_method' object has no attribute '__annotations__'",
    'append missing': "AttributeError: 'builtin_function_or_method' object has no attribute 'missing'",
    'append __code__': "AttributeError: 'builtin_function_or_method' object has no attribute '__code__'",
    'append __func__': "AttributeError: 'builtin_function_or_method' object has no attribute '__func__'",
    'append kinds': ('builtin_function_or_method', False, False, False, True, True),
    'append signature': '(object, /)',
    'append hasattr': ['__self__', '__call__'],
    'init __name__': '__init__',
    'init __qualname__': 'object.__init__',
    'init __annotations__': "AttributeError: 'method-wrapper' object has no attribute '__annotations__'",
    'init missing': "AttributeError: 'method-wrapper' object has no attribute 'missing'",
    'init __code__': "AttributeError: 'method-wrapper' object has no attribute '__code__'",
    'init __func__': "AttributeError: 'method-wrapper' object has no attribute '__func__'",
    'init kinds': ('method-wrapper', False, False, False, True, True),
    'init signature': '(*args, **kwargs)',
    'init hasattr': ['__self__', '__call__'],
    'repr __name__': '__repr__',
    'repr __qualname__': 'object.__repr__',
    'repr __annotations__': "AttributeError: 'method-wrapper' object has no attribute '__annotations__'",
    'repr missing': "AttributeError: 'method-wrapper' object has no attribute 'missing'",
    'repr __code__': "AttributeError: 'method-wrapper' object has no attribute '__code__'",
    'repr __func__': "AttributeError: 'method-wrapper' object has no attribute '__func__'",
    'repr kinds': ('method-wrapper', False, False, False, True, True),
    'repr signature': '()',
    'repr hasattr': ['__self__', '__call__'],
    'function': (True, True, True),
    'calls': ('a', True, True, 's', 'a'),
    'overridden': (False, False, True, True, False),
    'inherited': (True, True, False, True, 1),
    'MethodType': (True, True, True),
    '__get__': (True, True, True),
    'other': (False, True, False),
    'builtin': (True, True),
    'classmethod': (True, True, True),
    'property': (7, 'property', 'p', 7),
    'function __get__': (True, True, True),
    'tools': ('doc', '(*, k=4) -> str', 'A.m'),
    'dir': ['__func__', '__self__', 'tag', '__get__'],
    'metaclass': ('method', True, True),
    'super: store x': "AttributeError: 'method' object has no attribute 'x' and no __dict__ for setting new attributes",
    'super: del x': "AttributeError: 'method' object has no attribute 'x' and no __dict__ for setting new attributes",
    'super: store __doc__': "AttributeError: attribute '__doc__' of 'method' objects is not writable",
    'super: del __doc__': "AttributeError: attribute '__doc__' of 'method' objects is not writable",
    'super: store __func__': 'AttributeError: readonly attribute',
    'super: del __func__': 'AttributeError: readonly attribute',
    'super: store __self__': 'AttributeError: readonly attribute',
    'super: del __self__': 'AttributeError: readonly attribute',
    'super: store __name__': "AttributeError: 'method' object has no attribute '__name__' and no __dict__ for setting new attributes",
    'super: del __name__': "AttributeError: 'method' object has no attribute '__name__' and no __dict__ for setting new attributes",
    'super: del __class__': "TypeError: can't delete __class__ attribute",
    '__get__: store x': "AttributeError: 'method' object has no attribute 'x' and no __dict__ for setting new attributes",
    '__get__: del x': "AttributeError: 'method' object has no attribute 'x' and no __dict__ for setting new attributes",
    '__get__: store __doc__': "AttributeError: attribute '__doc__' of 'method' objects is not writable",
    '__get__: del __doc__': "AttributeError: attribute '__doc__' of 'method' objects is not writable",
    '__get__: store __func__': 'AttributeError: readonly attribute',
    '__get__: del __func__': 'AttributeError: readonly attribute',
    '__get__: store __self__': 'AttributeError: readonly attribute',
    '__get__: del __self__': 'AttributeError: readonly attribute',
    '__get__: store __name__': "AttributeError: 'method' object has no attribute '__name__' and no __dict__ for setting new attributes",
    '__get__: del __name__': "AttributeError: 'method' object has no attribute '__name__' and no __dict__ for setting new attributes",
    '__get__: del __class__': "TypeError: can't delete __class__ attribute",
    'builtin: store x': "AttributeError: 'builtin_function_or_method' object has no attribute 'x' and no __dict__ for setting new attributes",
    'builtin: del x': "AttributeError: 'builtin_function_or_method' object has no attribute 'x' and no __dict__ for setting new attributes",
    'builtin: store __doc__': "AttributeError: attribute '__doc__' of 'builtin_function_or_method' objects is not writable",
    'builtin: del __doc__': "AttributeError: attribute '__doc__' of 'builtin_function_or_method' objects is not writable",
    'builtin: store __func__': "AttributeError: 'builtin_function_or_method' object has no attribute '__func__' and no __dict__ for setting new attributes",
    'builtin: del __func__': "AttributeError: 'builtin_function_or_method' object has no attribute '__func__' and no __dict__ for setting new attributes",
    'builtin: store __self__': "AttributeError: attribute '__self__' of 'builtin_function_or_method' objects is not writable",
    'builtin: del __self__': "AttributeError: attribute '__self__' of 'builtin_function_or_method' objects is not writable",
    'builtin: store __name__': "AttributeError: attribute '__name__' of 'builtin_function_or_method' objects is not writable",
    'builtin: del __name__': "AttributeError: attribute '__name__' of 'builtin_function_or_method' objects is not writable",
    'builtin: del __class__': "TypeError: can't delete __class__ attribute",
    '[].append.__code__': "AttributeError: 'builtin_function_or_method' object has no attribute '__code__'",
    '[].append.missing': "AttributeError: 'builtin_function_or_method' object has no attribute 'missing'",
    '[].append.__func__': "AttributeError: 'builtin_function_or_method' object has no attribute '__func__'",
    'list.append.__get__.__code__': "AttributeError: 'builtin_function_or_method' object has no attribute '__code__'",
    'list.append.__get__.missing': "AttributeError: 'builtin_function_or_method' object has no attribute 'missing'",
    'list.append.__get__.__func__': "AttributeError: 'builtin_function_or_method' object has no attribute '__func__'",
    'list.append.__code__': "AttributeError: 'method_descriptor' object has no attribute '__code__'",
    'list.append.missing': "AttributeError: 'method_descriptor' object has no attribute 'missing'",
    'list.append.__func__': "AttributeError: 'method_descriptor' object has no attribute '__func__'",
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

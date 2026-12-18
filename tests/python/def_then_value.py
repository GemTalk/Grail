"""A value replaces a def the class body gave the name earlier, for calls too.

CPython's class dict has one entry for a name, and the last binding wins:

    class Reader:
        def size(self, scale): return 10 * scale
        def total(self): return self.size(2)
        size = 3

    Reader().size              # 3
    Reader().total()           # TypeError: 'int' object is not callable

Grail compiles ``self.size(2)`` in Reader's own methods to a direct send of the
def's method, and the value is stored where reads look first.  So a read found
3 and every call whose arity matched the def ran the def: ``self.size(2)``,
``Reader().size(2)``, a subclass's call.  The same held for ``Reader.size = 3``
after the class statement, for a value in a subclass over a base's def, and for
None, a class, a module, or anything else that is not a function or descriptor.
A function or descriptor stored there was already called, and still is.

Every expectation was measured against CPython 3.14.  The crossed grid computes
its own: a plain value is called as it is, so what ``o.m(1)`` answers is what
the value answers when called with 1 on its own.
"""

import functools
import re

RESULTS = {}


def describe(value):
    if isinstance(value, (int, str, tuple, list, dict, type(None))):
        return value
    if isinstance(value, type):
        return 'class ' + value.__name__.rstrip('0123456789')
    if type(value).__name__ == 'module':
        return 'module ' + value.__name__
    return type(value).__name__.rstrip('0123456789')


def outcome(fn):
    try:
        return describe(fn())
    except Exception as e:
        return type(e).__name__


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


class Manager:
    def __enter__(self): return 'entered'
    def __exit__(self, *a): return False


def outer(self, *args):
    return ('outer', args)


# ---------------------------------------------------------------- the two, crossed

# Each binds m to a value that is not a function or a descriptor.
VALUES = {
    'number': 'm = 3',
    'none': 'm = None',
    'string': 'm = "text"',
    'list': 'm = [1]',
    'a class': 'm = list',
    'annotated': 'm: int = 3',
    'chain': 'm = n = 3',
    'chain, second': 'n = m = 3',
    'unpack': 'm, n = 1, 2',
    'twice': 'm = 1\nm = 2',
    'if': 'if YES:\n    m = 3',
    'for': 'for m in (1, 2):\n    pass',
    'with': 'with Manager() as m:\n    pass',
    'import': 'import functools as m',
    'nested class': 'class m:\n    x = 1',
    'walrus': 'n = (m := 8)',
}

DEFS = {
    'no argument': 'def m(self): return "def"',
    'one argument': 'def m(self, p): return ("def", p)',
    'two arguments': 'def m(self, p, q): return ("def", p, q)',
    'default': 'def m(self, p=5): return ("def", p)',
    'star': 'def m(self, *a, k=2, **kw): return ("def", a, k, kw)',
    'keyword only': 'def m(self, *, k): return ("def", k)',
    'classmethod': '@classmethod\ndef m(cls, p): return ("classmethod", p)',
    'classmethod, no argument': '@classmethod\ndef m(cls): return "classmethod"',
    'staticmethod': '@staticmethod\ndef m(p): return ("staticmethod", p)',
    'property, then def': '@property\ndef m(self): return "property"\ndef m(self, p): return ("def", p)',
}

# (name, how the instance's own method calls it, the same call from outside)
CALLS = [
    ('m()', 'self.m{n}()', lambda f: f()),
    ('m(1)', 'self.m{n}(1)', lambda f: f(1)),
    ('m(1, 2)', 'self.m{n}(1, 2)', lambda f: f(1, 2)),
    ('m(k=1)', 'self.m{n}(k=1)', lambda f: f(k=1)),
    ('m(*[1])', 'self.m{n}(*[1])', lambda f: f(*[1])),
]

SPACE = {'Manager': Manager, 'outer': outer, 'YES': True, 'NO': False, 'functools': functools}


def numbered(source, number):
    """source with the names m and n numbered, so that one class can hold every
    def."""
    return re.sub(r'\b(m|n)\b', lambda match: match[0] + str(number), source)


def indented(source):
    return ''.join('    ' + line + '\n' for line in source.split('\n'))


def value_of(binder):
    """What binder leaves in m when it runs on its own, outside a class."""
    space = dict(SPACE)
    exec(binder, space)
    return space['m']


def callers(number):
    return ''.join('    def call%d_%d(self): return %s\n' % (number, i, how.format(n=number))
                   for i, (_, how, _) in enumerate(CALLS))


def crossed():
    for value_name, binder in VALUES.items():
        value = value_of(binder)
        for where in ('', ' in a subclass'):
            parent = 'class B:\n    pass\n'
            child = 'class C(B):\n    pass\n'
            for number, source in enumerate(DEFS.values()):
                if where:
                    parent += indented(numbered(source, number)) + callers(number)
                    child += indented(numbered(binder, number))
                else:
                    child += (indented(numbered(source, number)) + indented(numbered(binder, number))
                              + callers(number))
            space = dict(SPACE, __name__='crossed')
            exec(parent + child, space)
            C = space['C']
            S = type('S', (C,), {})
            for number, def_name in enumerate(DEFS):
                tag = '%s then %s%s: ' % (def_name, value_name, where)
                m = 'm%d' % number
                check(tag + 'read', lambda: getattr(C(), m), describe(value))
                check(tag + 'from the class', lambda: getattr(C, m), describe(value))
                for i, (call_name, _, call) in enumerate(CALLS):
                    want = outcome(lambda: call(value))
                    check(tag + 'self.' + call_name,
                          lambda: getattr(C(), 'call%d_%d' % (number, i))(), want)
                    check(tag + 'o.' + call_name, lambda: call(getattr(C(), m)), want)
                check(tag + 'C.m(1)', lambda: getattr(C, m)(1), outcome(lambda: value(1)))
                check(tag + 'a subclass, self.m(1)',
                      lambda: getattr(S(), 'call%d_1' % number)(), outcome(lambda: value(1)))


crossed()


# ---------------------------------------------------------------- after the class statement

RUNTIME = {
    'number': 3,
    'none': None,
    'string': 'text',
    'a class': list,
    'a module': functools,
}


def runtime():
    source = 'class C:\n    pass\n'
    for number, def_source in enumerate(DEFS.values()):
        source += indented(numbered(def_source, number)) + callers(number)
    for value_name, value in RUNTIME.items():
        space = dict(SPACE, __name__='runtime')
        exec(source, space)
        C = space['C']
        for number, def_name in enumerate(DEFS):
            setattr(C, 'm%d' % number, value)
        for number, def_name in enumerate(DEFS):
            tag = '%s, then C.m = %s: ' % (def_name, value_name)
            check(tag + 'read', lambda: getattr(C(), 'm%d' % number), describe(value))
            for i, (call_name, _, call) in enumerate(CALLS):
                want = outcome(lambda: call(value))
                check(tag + 'self.' + call_name,
                      lambda: getattr(C(), 'call%d_%d' % (number, i))(), want)
                check(tag + 'o.' + call_name, lambda: call(getattr(C(), 'm%d' % number)), want)


runtime()


# ---------------------------------------------------------------- written out

class Reader:
    def size(self, scale): return 10 * scale
    def total(self): return self.size(2)
    size = 3


check('the example', lambda: (Reader().size, outcome(Reader().total)), (3, 'TypeError'))
check('the message', lambda: Reader().total(), 'TypeError')


def message(fn):
    try:
        fn()
    except TypeError as e:
        return str(e)


check('the message names the value', lambda: message(Reader().total),
      "'int' object is not callable")


class Twice:
    def m(self, p): return 'def'
    m = 3
    def m(self, p): return 'second def'
    def call(self): return self.m(1)


check('def, value, def: the second def', lambda: (Twice().m(1), Twice().call()),
      ('second def', 'second def'))


class ValueDefValue:
    m = 1
    def m(self, p): return 'def'
    def call(self): return self.m(1)
    m = 2


check('value, def, value: the last value', lambda: (ValueDefValue().m, outcome(ValueDefValue().call)),
      (2, 'TypeError'))


class Base:
    def m(self, p): return ('base', p)
    def call(self): return self.m(1)


class Middle(Base):
    m = None


class Leaf(Middle):
    def m(self, p): return ('leaf', p)


check('a value between two defs: the base', lambda: Base().call(), ('base', 1))
check('a value between two defs: the middle', lambda: Middle().call(), 'TypeError')
check('a value between two defs: the leaf', lambda: Leaf().call(), ('leaf', 1))


class Values:
    m = 3


class First(Values, Base):
    def call_here(self): return self.m(1)


class Second(Base, Values):
    def call_here(self): return self.m(1)


check('two bases, the value first', lambda: (First().m, outcome(First().call), outcome(First().call_here)),
      (3, 'TypeError', 'TypeError'))
check('two bases, the def first', lambda: (Second().call(), Second().call_here()),
      (('base', 1), ('base', 1)))


class Super(Base):
    m = 3
    def up(self): return super().m(1)


check('super() finds the base def', lambda: Super().up(), ('base', 1))
check('and self finds the value', lambda: Super().call(), 'TypeError')


class Own:
    def m(self, p): return 'def'
    def call(self): return self.m(1)
    m = 3


own = Own()
own.m = outer
check('an instance attribute over the value', lambda: own.call(), ('outer', ()))
check('and another instance', lambda: Own().call(), 'TypeError')


class Restored:
    def m(self, p): return ('def', p)
    def call(self): return self.m(1)


original = Restored.__dict__['m']
check('C.m = 3', lambda: setattr(Restored, 'm', 3) or Restored().call(), 'TypeError')
check('then C.m = a function', lambda: setattr(Restored, 'm', outer) or Restored().call(),
      ('outer', (1,)))
check('then the def again', lambda: setattr(Restored, 'm', original) or Restored().call(), ('def', 1))
check('then None', lambda: setattr(Restored, 'm', None) or Restored().call(), 'TypeError')
# Not ``del Restored.m``: a change to an imported class after its class statement
# is the session's own (D3 in docs/Persistent_Modules_and_Classes.md), so the
# def is still there for the class itself.


class Callables:
    def a(self, p): return 'def'
    def b(self, p): return 'def'
    def c(self, p): return 'def'
    def d(self, p): return 'def'
    def call(self):
        return self.a(1), self.b(1), self.c(1), self.d(1)
    a = outer
    b = staticmethod(lambda p: ('static', p))
    c = classmethod(lambda cls, p: ('class', cls.__name__, p))
    d = lambda self, p: ('lambda', p)


check('callables, as before', lambda: Callables().call(),
      (('outer', (1,)), ('static', 1), ('class', 'Callables', 1), ('lambda', 1)))


def first(*a): return ('first', len(a))
def second(*a): return ('second', len(a))


class ClassmethodBase:
    @classmethod
    def m(cls, p): return ('classmethod', p)


class TwoFunctions(ClassmethodBase):
    m = first
    m = second


class FunctionThenValue(ClassmethodBase):
    m = first
    m = 3


# The class body's own m holds its stores; a dispatcher in front of it took the
# second for a call of the first.
check('over a base classmethod, two functions: the second', lambda: (TwoFunctions.m.__name__, TwoFunctions.m(1), TwoFunctions().m(1)),
      ('second', ('second', 1), ('second', 2)))
check('over a base classmethod, a function then a value', lambda: (FunctionThenValue.m, outcome(lambda: FunctionThenValue.m(1))),
      (3, 'TypeError'))
check('and the base is untouched', lambda: ClassmethodBase.m(1), ('classmethod', 1))


class Data:
    LIMIT = 10
    names = ['a']
    def size(self): return self.LIMIT


check('a constant with no def is untouched', lambda: (Data().size(), Data.names), (10, ['a']))


def mismatches():
    return [name + ': ' + str(got) for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, result in RESULTS.items():
        print('OK' if result is True else 'FAIL', name, '' if result is True else result)

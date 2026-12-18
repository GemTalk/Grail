"""A value stored on an instance over a def is what that instance's calls reach.

CPython looks in the instance's own ``__dict__`` before the class's methods,
and calls what it finds:

    class Sensor:
        def reading(self, scale): return 10 * scale
        def report(self): return self.reading(2)

    s = Sensor()
    s.reading = None
    s.reading              # None
    s.report()             # TypeError: 'NoneType' object is not callable
    s.reading(2)           # the same TypeError
    Sensor().report()      # 20: another instance still has the def

Grail compiles ``self.reading(2)`` in Sensor's own methods, and ``s.reading(2)``
where the def's arity matches, to a direct send of the def's method.  A
function, a class or anything else callable stored on the instance was
already found by those sends; a value that is not callable was not, and the
def ran.  That held for every way a value reaches an instance: ``s.m = v``,
``self.m = v`` in a method or in ``__init__``, setattr, ``__dict__`` and
``vars()``, ``object.__setattr__``, and a ``__setattr__`` of the class's own.

Every expectation was measured against CPython 3.14.  The grids compute their
own: a value is called as it is, so what ``o.m(1)`` answers is what the value
answers when called with 1 on its own, and what an untouched instance answers
is what the same class, built again and never stored on, answers.
"""

import copy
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


def outer(self, *args):
    return ('outer', args)


class Manager:
    def __enter__(self): return 'entered'


class Callable:
    def __call__(self, *a): return ('called', a)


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


def numbered(source, number):
    """source with the name m numbered, so that one class can hold every def."""
    return re.sub(r'\bm\b', lambda match: match[0] + str(number), source)


def indented(source):
    return ''.join('    ' + line + '\n' for line in source.split('\n'))


def callers(number):
    return ''.join('    def call%d_%d(self): return %s\n' % (number, i, how.format(n=number))
                   for i, (_, how, _) in enumerate(CALLS))


def class_source(where, stores_in_class, own_setattr=False):
    """Classes B and C(B), every def numbered.  The defs and their callers are
    in C, or in B when where says the instance is a subclass's.  With
    stores_in_class the class also stores each name itself, in ``put<n>`` and
    in ``__init__``, which makes it a slot of the instance."""
    body = ''
    for number, source in enumerate(DEFS.values()):
        body += indented(numbered(source, number)) + callers(number)
        if stores_in_class:
            body += '    def put%d(self, v): self.m%d = v\n' % (number, number)
    if stores_in_class:
        body += '    def __init__(self, v=None, n=-1):\n'
        for number in range(len(DEFS)):
            body += '        if n == %d: self.m%d = v\n' % (number, number)
    if own_setattr:
        body += '    def __setattr__(self, name, value): object.__setattr__(self, name, value)\n'
    if where:
        source = 'class B:\n' + body + 'class C(B):\n    pass\n'
    else:
        source = 'class B:\n    pass\nclass C(B):\n' + body
    for number in range(len(DEFS)):
        source += 'def outside%d(o, v): o.m%d = v\n' % (number, number)
    return source


def build(source):
    space = {'__name__': 'instance_value_over_def'}
    exec(source, space)
    return space


def grid(tag_of, value, where, source, store):
    """Store value over each def on a fresh instance of a fresh class, and
    check what every call reaches."""
    space = build(source)
    pristine = build(source)['C']
    C = space['C']
    for number, def_name in enumerate(DEFS):
        tag = tag_of(def_name)
        m = 'm%d' % number
        o = store(space, number, value)
        check(tag + 'read', lambda: getattr(o, m), describe(value))
        for i, (call_name, _, call) in enumerate(CALLS):
            want = outcome(lambda: call(value))
            check(tag + 'self.' + call_name, lambda: getattr(o, 'call%d_%d' % (number, i))(), want)
            check(tag + 'o.' + call_name, lambda: call(getattr(o, m)), want)
        untouched = outcome(lambda: getattr(pristine(), 'call%d_1' % number)())
        check(tag + 'another instance, self.m(1)',
              lambda: getattr(C(), 'call%d_1' % number)(), untouched)
        check(tag + 'another instance, o.m(1)', lambda: getattr(C(), m)(1),
              outcome(lambda: getattr(pristine(), m)(1)))
        check(tag + 'C.m(1)', lambda: getattr(C, m)(1), outcome(lambda: getattr(pristine, m)(1)))
        if where:
            check(tag + 'an instance of the base', lambda: getattr(space['B'](), 'call%d_1' % number)(),
                  untouched)
        check(tag + 'a copy', lambda: getattr(copy.copy(o), 'call%d_1' % number)(),
              outcome(lambda: value(1)))
        delattr(o, m)
        check(tag + 'after del, self.m(1)', lambda: getattr(o, 'call%d_1' % number)(), untouched)
        check(tag + 'after del, o.m(1)', lambda: getattr(o, m)(1),
              outcome(lambda: getattr(pristine(), m)(1)))


# ---------------------------------------------------------------- the values

def plain_store(space, number, value):
    o = space['C']()
    space['outside%d' % number](o, value)
    return o


VALUES = {
    'number': 3,
    'none': None,
    'string': 'text',
    'tuple': (1,),
    'list': [1],
    'dict': {},
    'a module': functools,
    'an object': object(),
    'a classmethod': classmethod(outer),
    'a property': property(outer),
    # Callables: these reached the instance's calls already, and still do.
    'a class': list,
    'a staticmethod': staticmethod(outer),
    'a partial': functools.partial(outer, 'partial'),
    'a function': outer,
    'a lambda': lambda *a: ('lambda', a),
    'a bound method': Manager().__enter__,
    'a callable object': Callable(),
}

for value_name, value in VALUES.items():
    grid(lambda def_name: '%s, o.m = %s: ' % (def_name, value_name), value, '',
         class_source('', False), plain_store)


# ---------------------------------------------------------------- the routes

def via(how):
    def store(space, number, value):
        name = 'm%d' % number
        if how == 'in __init__':
            return space['C'](value, number)
        o = space['C']()
        if how in ('o.m = v', 'o.m = v, the class stores it too', 'a __setattr__ of its own'):
            space['outside%d' % number](o, value)
        elif how == 'self.m = v':
            getattr(o, 'put%d' % number)(value)
        elif how == 'setattr':
            setattr(o, name, value)
        elif how in ('__dict__', '__dict__, the class stores it too'):
            o.__dict__[name] = value
        elif how == 'vars()':
            vars(o)[name] = value
        elif how == 'object.__setattr__':
            object.__setattr__(o, name, value)
        return o
    return store


# (route, whether the class stores the name itself, whether it has a __setattr__)
ROUTES = [
    ('o.m = v', False, False),
    ('setattr', False, False),
    ('__dict__', False, False),
    ('vars()', False, False),
    ('object.__setattr__', False, False),
    ('self.m = v', True, False),
    ('in __init__', True, False),
    ('o.m = v, the class stores it too', True, False),
    ('__dict__, the class stores it too', True, False),
    ('a __setattr__ of its own', False, True),
]

for route, stores_in_class, own_setattr in ROUTES:
    for where in ('', ', the def in a base'):
        grid(lambda def_name: '%s, %s%s: ' % (def_name, route, where), None, where,
             class_source(where, stores_in_class, own_setattr), via(route))


# ---------------------------------------------------------------- written out

class Sensor:
    def reading(self, scale): return 10 * scale
    def report(self): return self.reading(2)


s = Sensor()
s.reading = None
check('the example', lambda: (s.reading, outcome(s.report), outcome(lambda: s.reading(2)), Sensor().report()),
      (None, 'TypeError', 'TypeError', 20))


def message(fn):
    try:
        fn()
    except TypeError as e:
        return str(e)


check('the message names the value', lambda: message(s.report), "'NoneType' object is not callable")


class Switch:
    def m(self, p): return ('def', p)
    def call(self): return self.m(1)
    def nested(self): return (lambda: self.m(1))()


w = Switch()
check('a value', lambda: (setattr(w, 'm', 3), outcome(w.call))[1], 'TypeError')
check('then a lambda', lambda: (setattr(w, 'm', lambda p: ('lambda', p)), w.call())[1], ('lambda', 1))
check('then a value again', lambda: (setattr(w, 'm', None), outcome(w.call))[1], 'TypeError')
check('then del', lambda: (delattr(w, 'm'), w.call())[1], ('def', 1))
check('from a nested function', lambda: (setattr(w, 'm', 3), outcome(w.nested))[1], 'TypeError')
check('another instance, all along', lambda: Switch().call(), ('def', 1))


class Over:
    def m(self, p): return ('over', p)
    def call(self): return self.m(1)


class Under(Over):
    def m(self, p): return ('under', p)
    def up(self): return super().m(1)


u = Under()
u.m = 3
check('an override, self.m(1)', lambda: u.call(), 'TypeError')
check('super() skips the instance', lambda: u.up(), ('over', 1))
check('Over.m(u, 1)', lambda: Over.m(u, 1), ('over', 1))
check('Under.m(u, 1)', lambda: Under.m(u, 1), ('under', 1))


class Late:
    def m(self, p): return ('late', p)
    def call(self): return self.m(1)


late = Late()
late.m = lambda p: ('lambda', p)


class LateChild(Late):
    pass


child = LateChild()
child.m = 3
check('a subclass made after a callable was stored', lambda: (late.call(), outcome(child.call)),
      (('lambda', 1), 'TypeError'))


class Guarded:
    def __init__(self): self.__dict__['m'] = 5
    @property
    def m(self): return 'property'
    def call(self): return self.m


check('a property still wins over __dict__', lambda: (Guarded().m, Guarded().call()), ('property', 'property'))


class Sized:
    def __len__(self): return 2


sized = Sized()
sized.__len__ = 5
check('len() asks the type', lambda: len(sized), 2)


class Hooked:
    def _hook_(self, p): return ('def', p)
    def call(self): return self._hook_(1)


hooked = Hooked()
hooked._hook_ = 3
check('a sunder name, self._hook_(1)', lambda: hooked.call(), 'TypeError')
check('a sunder name, o._hook_(1)', lambda: hooked._hook_(1), 'TypeError')
check('a sunder name, another instance', lambda: Hooked().call(), ('def', 1))


class Counter:
    def __init__(self): self.count = 0
    def bump(self):
        self.count = self.count + 1
        return self.count


check('a name with no def is untouched', lambda: (Counter().bump(), Counter().count), (1, 0))


def mismatches():
    return [name + ': ' + str(got) for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, result in RESULTS.items():
        print('OK' if result is True else 'FAIL', name, '' if result is True else result)

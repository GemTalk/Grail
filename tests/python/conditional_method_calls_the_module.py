"""A call in a method written under a class-body ``if`` is the module's (#3564).

A class's names are not visible from a function inside it, wherever in the
class body the function stands.  Grail emits a def under a class-body ``if``,
``try``, ``for``, ``while`` or ``with`` inline, while the class body is being
built, and a call ``helper()`` in one ran the class's own method ``helper``.
The same goes for a lambda and a comprehension written in the class body.  A
call in the class body itself does see the class's names, and is checked too.

EXPECTED is CPython 3.14's output (--emit prints it).
"""

import contextlib
import sys


def outcome(fn, *args, **kwargs):
    try:
        return fn(*args, **kwargs)
    except Exception as exc:
        return type(exc).__name__, str(exc)


def helper(*args, **kwargs):
    return ('module', args, sorted(kwargs.items()))


def one(x):
    return ('module one', x)


class C:
    def helper(self, *args, **kwargs):
        return ('method', args)

    def one(self):
        return 'method one'

    def only_here(self):
        return 'only in the class'

    def plain(self):
        return helper()

    if True:
        def under_if(self):
            return helper()

        def with_arguments(self):
            return helper(1, *(2, 3), k=4)

        def one_argument(self):
            return one('arg')

        def through_a_local(self):
            f = helper
            return f()

        def class_only_name(self):
            return only_here(self)

        def through_self(self):
            return self.helper(5), self.one()

        def nested_def(self):
            def inner():
                return helper('inner')
            return inner()

        def in_a_lambda(self):
            return (lambda: helper('lambda'))()

        def in_a_comprehension(self):
            return [one(i) for i in range(2)]

        def a_generator(self):
            yield helper('generator')

        @property
        def a_property(self):
            return helper('property')

        @staticmethod
        def a_staticmethod():
            return one('static')

        @classmethod
        def a_classmethod(cls):
            return one(cls.__name__)

        if True:
            def under_two_ifs(self):
                return helper()
    else:
        pass

    if False:
        pass
    else:
        def under_else(self):
            return helper()

    try:
        def under_try(self):
            return helper()
    finally:
        def under_finally(self):
            return helper()

    for _i in range(1):
        def under_for(self):
            return helper()

    while True:
        def under_while(self):
            return helper()
        break

    with contextlib.nullcontext():
        def under_with(self):
            return helper()

    a_lambda = lambda self: helper('class lambda')
    a_list = [one(i) for i in range(2)]
    a_generator_value = list(one(i) for i in range(2))


class InTheBody:
    def make(n):
        return ('class function', n)

    def items():
        return [1, 2]

    called = make(1)
    if True:
        called_under_if = make(2)

        def default(self, value=make(3)):
            return value
    first_iterable = [i for i in items()]


def in_a_function():
    class Local:
        def helper(self):
            return 'local method'

        if True:
            def under_if(self):
                return helper('from a local class')

            def one_argument(self):
                return one('local')
    x = Local()
    return x.under_if(), x.one_argument()


def enclosing_function():
    def helper():
        return 'enclosing'

    class Local:
        def helper(self):
            return 'local method'

        if True:
            def under_if(self):
                return helper()
    return Local().under_if()


def rebound_later():
    global one
    saved = one
    one = lambda x: ('rebound', x)
    try:
        return C().one_argument()
    finally:
        one = saved


def checks():
    c = C()
    for name in ('plain', 'under_if', 'with_arguments', 'one_argument',
                 'through_a_local', 'class_only_name', 'through_self',
                 'nested_def', 'in_a_lambda', 'in_a_comprehension',
                 'a_staticmethod', 'a_classmethod', 'under_two_ifs',
                 'under_else', 'under_try', 'under_finally', 'under_for',
                 'under_while', 'under_with', 'a_lambda'):
        yield name, outcome(lambda: getattr(c, name)())
    yield 'a_generator', outcome(lambda: list(c.a_generator()))
    yield 'a_property', outcome(lambda: c.a_property)
    yield 'a_list', C.a_list
    yield 'a_generator_value', C.a_generator_value
    yield 'called', InTheBody.called
    yield 'called_under_if', InTheBody.called_under_if
    yield 'default', InTheBody().default()
    yield 'first_iterable', InTheBody.first_iterable
    yield 'in_a_function', outcome(in_a_function)
    yield 'enclosing_function', outcome(enclosing_function)
    yield 'rebound_later', outcome(rebound_later)


EXPECTED = {
    'plain': ('module', (), []),
    'under_if': ('module', (), []),
    'with_arguments': ('module', (1, 2, 3), [('k', 4)]),
    'one_argument': ('module one', 'arg'),
    'through_a_local': ('module', (), []),
    'class_only_name': ('NameError', "name 'only_here' is not defined"),
    'through_self': (('method', (5,)), 'method one'),
    'nested_def': ('module', ('inner',), []),
    'in_a_lambda': ('module', ('lambda',), []),
    'in_a_comprehension': [('module one', 0), ('module one', 1)],
    'a_staticmethod': ('module one', 'static'),
    'a_classmethod': ('module one', 'C'),
    'under_two_ifs': ('module', (), []),
    'under_else': ('module', (), []),
    'under_try': ('module', (), []),
    'under_finally': ('module', (), []),
    'under_for': ('module', (), []),
    'under_while': ('module', (), []),
    'under_with': ('module', (), []),
    'a_lambda': ('module', ('class lambda',), []),
    'a_generator': [('module', ('generator',), [])],
    'a_property': ('module', ('property',), []),
    'a_list': [('module one', 0), ('module one', 1)],
    'a_generator_value': [('module one', 0), ('module one', 1)],
    'called': ('class function', 1),
    'called_under_if': ('class function', 2),
    'default': ('class function', 3),
    'first_iterable': [1, 2],
    'in_a_function': (('module', ('from a local class',), []), ('module one', 'local')),
    'enclosing_function': 'enclosing',
    'rebound_later': ('rebound', 'arg'),
}


RESULTS = {}
for _name, _value in checks():
    RESULTS[_name] = (_value == EXPECTED.get(_name)) or 'got: %r' % (_value,)


def mismatches():
    return ['%s %s' % (name, got) for name, got in RESULTS.items()
            if got is not True]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for _name, _value in checks():
            print('    %r: %r,' % (_name, _value))
    else:
        for _name in RESULTS:
            _v = RESULTS[_name]
            print('%-4s %s' % ('OK' if _v is True else 'FAIL', _name),
                  '' if _v is True else _v)

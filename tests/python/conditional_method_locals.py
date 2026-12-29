"""locals() in a method written under a class-body ``if`` (#3576).

The method is a function like any other: locals(), vars() and dir() answer
its own names.  Grail emits such a def inline, while the class body is being
built, and the three answered for the class body, whose names the method
cannot see, so they raised NameError.  In the class body itself they still
answer the class's names, and that is checked too.

EXPECTED is CPython 3.14's output (--emit prints it).
"""

import contextlib
import sys


def outcome(fn, *args, **kwargs):
    try:
        return fn(*args, **kwargs)
    except Exception as exc:
        return type(exc).__name__, str(exc)


def names(mapping):
    return sorted((k, v) for k, v in mapping.items() if k not in ('self', 'cls'))


class C:
    k = 1

    def plain(self, a=2):
        b = 3
        return names(locals())

    if True:
        def with_locals(self, a=2):
            b = 3
            return names(locals())

        def with_vars(self, a=2):
            b = 3
            return names(vars())

        def with_dir(self, a=2):
            b = 3
            return dir()

        def nothing_bound(self):
            return list(locals()) == ['self'] and locals()['self'] is self

        def unbound_so_far(self):
            before = names(locals())
            later = 1
            return before, names(locals())

        def star_arguments(self, *args, **kwargs):
            return names(locals())

        def in_a_format(self, value=7):
            return '%(value)s' % locals()

        def one_argument_forms(self):
            return vars(self), 'k' in dir(self)

        def in_a_comprehension(self):
            y = 10
            return [names(locals()) for i in range(2)]

        def in_a_lambda(self):
            return (lambda z=4: names(locals()))()

        def nested_def(self):
            outer = 5

            def inner(p=6):
                return outer, names(locals())
            return inner()

        def evaluated(self):
            b = 3
            return eval('b + 1'), eval('locals()["b"]')

        def executed(self):
            b = 3
            out = []
            exec('out.append(b)')
            return out

        def the_modules_globals(self):
            return globals() is sys.modules[__name__].__dict__ or 'C' in globals()

        def a_generator(self, g=8):
            yield names(locals())

        @staticmethod
        def a_staticmethod(s=9):
            return names(locals())

        @classmethod
        def a_classmethod(cls, c=9):
            return names(locals())

        @property
        def a_property(self):
            t = 1
            return names(locals())

    for _i in range(1):
        def under_for(self, a=2):
            return names(locals())

    try:
        def under_try(self, a=2):
            return names(locals())
    finally:
        pass

    with contextlib.nullcontext():
        def under_with(self, a=2):
            return names(vars())


class Body:
    k = 1
    if True:
        j = 2
        seen = sorted(n for n in locals() if not n.startswith('__'))
        seen_by_vars = 'k' in vars() and 'later' not in vars()
        seen_by_dir = [n for n in dir() if not n.startswith('__')]
    later = 3


def local_class():
    enclosing = 1

    class Local:
        k = 1
        if True:
            def loc(self, a=2):
                return names(locals())

            def closes_over(self):
                return enclosing, names(locals())
    return Local().loc(), Local().closes_over()


def checks():
    c = C()
    for name in ('plain', 'with_locals', 'with_vars', 'with_dir',
                 'nothing_bound', 'unbound_so_far', 'in_a_format',
                 'one_argument_forms', 'in_a_comprehension', 'in_a_lambda',
                 'nested_def', 'evaluated', 'executed', 'the_modules_globals',
                 'a_staticmethod', 'a_classmethod', 'under_for', 'under_try',
                 'under_with'):
        yield name, outcome(lambda: getattr(c, name)())
    yield 'star_arguments', outcome(c.star_arguments, 1, 2, z=3)
    yield 'a_generator', outcome(lambda: list(c.a_generator()))
    yield 'a_property', outcome(lambda: c.a_property)
    yield 'body_locals', Body.seen
    yield 'body_vars', Body.seen_by_vars
    yield 'body_dir', Body.seen_by_dir
    yield 'local_class', outcome(local_class)


EXPECTED = {
    'plain': [('a', 2), ('b', 3)],
    'with_locals': [('a', 2), ('b', 3)],
    'with_vars': [('a', 2), ('b', 3)],
    'with_dir': ['a', 'b', 'self'],
    'nothing_bound': True,
    'unbound_so_far': ([], [('before', []), ('later', 1)]),
    'in_a_format': '7',
    'one_argument_forms': ({}, True),
    'in_a_comprehension': [[('i', 0), ('y', 10)], [('i', 1), ('y', 10)]],
    'in_a_lambda': [('z', 4)],
    'nested_def': (5, [('outer', 5), ('p', 6)]),
    'evaluated': (4, 3),
    'executed': [3],
    'the_modules_globals': True,
    'a_staticmethod': [('s', 9)],
    'a_classmethod': [('c', 9)],
    'under_for': [('a', 2)],
    'under_try': [('a', 2)],
    'under_with': [('a', 2)],
    'star_arguments': [('args', (1, 2)), ('kwargs', {'z': 3})],
    'a_generator': [[('g', 8)]],
    'a_property': [('t', 1)],
    'body_locals': ['j', 'k'],
    'body_vars': True,
    'body_dir': ['j', 'k', 'seen', 'seen_by_vars'],
    'local_class': ([('a', 2)], (1, [('enclosing', 1)])),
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

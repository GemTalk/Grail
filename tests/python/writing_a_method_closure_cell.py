"""Writing a method's closure cell writes the enclosing function's variable.

A method of a class defined in a function closes over the function's locals,
and ``m.__closure__`` holds a cell for each (#2665).  ``cell_contents = x``
on such a cell has to write the binding the function and every method read,
whether or not any method assigns the variable.  Grail could write it only
when some method of the class did (``nonlocal v; v = ...``): the class
statement kept a writer for those names alone, so for a variable the methods
only read the write raised ``AttributeError: readonly attribute`` (#2919).

The cases cover a plain local, a parameter (of a nested def and of a
module-level one, whose parameter Grail's text path otherwise passes as a
read-only method argument), ``*args``, parameters spelled like Smalltalk
reserved words, the class's own name,
a variable read through a class nested in a method of a function-local class,
a class built in a nested def and in a generator, and two activations of one
function, each of which must keep its own binding.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def cell_of(func, name):
    return func.__closure__[func.__code__.co_freevars.index(name)]


def a_module_level_def(p):
    class K:
        def m(self):
            return p
    cell_of(K.m, 'p').cell_contents = 'written'
    return p, K().m()


def a_reserved_parameter_name(self, nil):
    class K:
        def m(s):
            return self, nil
    cell_of(K.m, 'self').cell_contents = 'S'
    cell_of(K.m, 'nil').cell_contents = 'N'
    return self, nil, K().m()


def _results():
    out = {}

    def read_only_local():
        v = 1

        class K:
            def m(self):
                return v
        cell_of(K.m, 'v').cell_contents = 42
        return v, K().m()
    out['a local the methods only read'] = read_only_local()

    def two_methods_read_it():
        v = 'a'

        class K:
            def m(self):
                return v

            def n(self):
                return v * 2
        cell_of(K.m, 'v').cell_contents = 'b'
        return v, K().m(), K().n(), cell_of(K.n, 'v').cell_contents
    out['a sibling method sees the write'] = two_methods_read_it()

    def a_parameter(p, *rest):
        class K:
            def m(self):
                return p, rest
        cell_of(K.m, 'p').cell_contents = 'P'
        cell_of(K.m, 'rest').cell_contents = ('R',)
        return p, rest, K().m()
    out['a parameter and *args'] = a_parameter(1, 2, 3)

    def the_class_name():
        class K:
            def m(self):
                return K
        k = K()
        cell_of(K.m, 'K').cell_contents = 'renamed'
        return K, k.m()
    out['the class reads its own name'] = the_class_name()

    def through_a_method_of_a_local_class():
        v = 'outer'

        class O:
            def make(self):
                class I:
                    def m(self):
                        return v
                return I
        inner = O().make()
        cell_of(inner.m, 'v').cell_contents = 'via inner'
        first = (v, inner().m())
        cell_of(O.make, 'v').cell_contents = 'via make'
        return first, (v, inner().m())
    out['a class in a method of a local class'] = \
        through_a_method_of_a_local_class()

    def in_a_nested_def():
        v = 0

        def build():
            class K:
                def m(self):
                    return v
            return K
        k = build()
        cell_of(k.m, 'v').cell_contents = 9
        return v, k().m()
    out['a class built in a nested def'] = in_a_nested_def()

    def in_a_generator():
        v = 'g'

        class K:
            def m(self):
                return v
        cell_of(K.m, 'v').cell_contents = 'G'
        yield v
        yield K().m()
    out['a class built in a generator'] = list(in_a_generator())

    def maker(v):
        class K:
            def m(self):
                return v
        return K
    a, b = maker('a'), maker('b')
    cell_of(a.m, 'v').cell_contents = 'A'
    out['each activation keeps its own binding'] = (a().m(), b().m())

    def a_static_and_a_class_method():
        v = 1

        class K:
            @staticmethod
            def s():
                return v

            @classmethod
            def c(cls):
                return v
        cell_of(K.s, 'v').cell_contents = 2
        first = (v, K.s(), K.c())
        cell_of(K.c.__func__, 'v').cell_contents = 3
        return first, (v, K.s(), K.c())
    out['a staticmethod and a classmethod'] = a_static_and_a_class_method()

    out['a parameter of a module-level def'] = a_module_level_def('p')
    out['parameters spelled like Smalltalk reserved words'] = \
        a_reserved_parameter_name('s', 'n')

    return out


EXPECTED = {
    'a local the methods only read': (42, 42),
    'a sibling method sees the write': ('b', 'b', 'bb', 'b'),
    'a parameter and *args': ('P', ('R',), ('P', ('R',))),
    'the class reads its own name': ('renamed', 'renamed'),
    'a class in a method of a local class': (('via inner', 'via inner'), ('via make', 'via make')),
    'a class built in a nested def': (9, 9),
    'a class built in a generator': ['G', 'G'],
    'each activation keeps its own binding': ('A', 'b'),
    'a staticmethod and a classmethod': ((2, 2, 2), (3, 3, 3)),
    'a parameter of a module-level def': ('written', 'written'),
    'parameters spelled like Smalltalk reserved words': ('S', 'N', ('S', 'N')),
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

"""An lru_cache wrapper is a method descriptor, as in CPython.

CPython's ``functools._lru_cache_wrapper`` has a ``__get__`` (and no
``__set__``): read off the class it answers itself, read off an instance it
answers a method binding that instance.  So ``inspect.isroutine`` and
``inspect.ismethoddescriptor`` are true of it, help() lists a cached method
as a method, and doctest's ``DocTestFinder`` -- which reads ``__code__``
only for a routine -- gives a cached function's doctest a line number.

Grail's wrapper bound a cached method through an internal marker, so the
binding was already right, but the type had no ``__get__``: every check of
the descriptor surface answered False, and a ``@functools.cache`` doctest
had no line number (test_doctest's test_DocTestFinder.basics; #2615).  The
binding checks are here to show the descriptor changed nothing about
calling a cached method.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import doctest
import functools
import inspect
import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


class A:
    tag = 'A'

    @functools.lru_cache(maxsize=None)
    def f(self, x):
        "doc of f"
        return (self.tag, x)

    @staticmethod
    @functools.cache
    def s(x):
        return ('s', x)

    @classmethod
    @functools.cache
    def c(cls, x):
        return (cls.__name__, x)


@functools.cache
def g(v):
    """
    >>> g(1)
    -1
    """
    return -v


class B:
    h = g


W = A.__dict__['f']


def the_wrapper_type_is_a_non_data_descriptor():
    return [hasattr(type(W), '__get__'), hasattr(type(W), '__set__'),
            hasattr(type(W), '__delete__')]


def read_off_the_class_answers_itself():
    return [W.__get__(None, A) is W, A.f is W]


def get_with_neither_instance_nor_owner_is_refused():
    # The generic check every C __get__ makes (wrap_descr_get).
    return [observe(lambda: W.__get__(None)),
            observe(lambda: W.__get__(None, None))]


def read_off_an_instance_binds_it():
    a = A()
    m = W.__get__(a, A)
    return [m(5), m.__self__ is a, m.__func__ is W]


def one_argument_get_binds_too():
    return W.__get__(A())(6)


def inspect_sees_a_routine():
    return [inspect.isroutine(W), inspect.ismethoddescriptor(W),
            inspect.isroutine(g), inspect.ismethoddescriptor(g),
            inspect.isfunction(W)]


def getmembers_lists_the_cached_methods():
    return sorted(n for n, _ in inspect.getmembers(A, inspect.isroutine)
                  if n in ('f', 's', 'c'))


def doctest_gives_the_doctest_a_line():
    tests = doctest.DocTestFinder().find(g, 'g', module=False, globs={})
    return [(t.name, t.lineno is not None) for t in tests]


def a_cached_method_still_binds():
    a = A()
    return [a.f(1), A.f(a, 2), type(a.f).__name__,
            a.f.__self__ is a, a.f.__func__ is W]


def cache_info_through_the_instance():
    W.cache_clear()
    a = A()
    a.f(1)
    a.f(1)
    a.f(2)
    return tuple(a.f.cache_info())


def static_and_class_wrappers_are_unchanged():
    a = A()
    return [a.s(3), A.s(3), a.c(4), A.c(4)]


def a_cached_function_on_a_class_binds_like_a_method():
    return [observe(lambda: B().h()), B.h(7)]


CASES = [
    the_wrapper_type_is_a_non_data_descriptor,
    read_off_the_class_answers_itself,
    get_with_neither_instance_nor_owner_is_refused,
    read_off_an_instance_binds_it,
    one_argument_get_binds_too,
    inspect_sees_a_routine,
    getmembers_lists_the_cached_methods,
    doctest_gives_the_doctest_a_line,
    a_cached_method_still_binds,
    cache_info_through_the_instance,
    static_and_class_wrappers_are_unchanged,
    a_cached_function_on_a_class_binds_like_a_method,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'the_wrapper_type_is_a_non_data_descriptor': [True, False, False],
    'read_off_the_class_answers_itself': [True, True],
    'get_with_neither_instance_nor_owner_is_refused': ['raised TypeError: __get__(None, None) is invalid', 'raised TypeError: __get__(None, None) is invalid'],
    'read_off_an_instance_binds_it': [('A', 5), True, True],
    'one_argument_get_binds_too': ('A', 6),
    'inspect_sees_a_routine': [True, True, True, True, False],
    'getmembers_lists_the_cached_methods': ['c', 'f', 's'],
    'doctest_gives_the_doctest_a_line': [('g', True)],
    'a_cached_method_still_binds': [('A', 1), ('A', 2), 'method', True, True],
    'cache_info_through_the_instance': (1, 2, None, 2),
    'static_and_class_wrappers_are_unchanged': [('s', 3), ('s', 3), ('A', 4), ('A', 4)],
    'a_cached_function_on_a_class_binds_like_a_method': ["raised TypeError: bad operand type for unary -: 'B'", -7],
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

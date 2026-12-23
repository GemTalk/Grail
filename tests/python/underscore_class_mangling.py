"""A class named ``_`` mangles no private name, as CPython's doesn't.

CPython strips a class name's leading underscores before it mangles ``__x``
to ``_Name__x``, and a name that is all underscores mangles nothing
(``_Py_Mangle``).  ``_`` is no Smalltalk identifier, so Grail's parser names a
``class _`` ``___unused___`` or a numbered ``___unusedN___``, and the mangling
read that spelling: ``__a`` in class _ became ``_unused_____a`` (#3054,
test_pyclbr test_cases).  A __slots__ entry was mangled by a copy of the rule
with the same fault, and the run-time copy __getstate__ uses for a computed
__slots__ forgot that an all-underscore name mangles nothing, in ``class __``
as well.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def own(cls):
    return sorted(k for k in vars(cls) if not (k.startswith('__') and k.endswith('__')))


__g = 'module global'


def a_method():
    class _:
        def __a(self):
            return 'a'
    return own(_)


def a_class_attribute():
    class _:
        __x = 1
    return own(_)


def an_instance_attribute():
    class _:
        def __init__(self):
            self.__y = 2
    return sorted(vars(_()))


def the_body_and_a_method_read_it():
    class _:
        __z = 3
        doubled = __z * 2

        def get(self):
            return self.__z
    return _.doubled, _().get()


def a_second_class_underscore():
    class _:
        pass

    class _:
        def __a(self):
            pass
    return own(_)


def a_class_nested_in_it():
    class _:
        class Inner:
            def __b(self):
                pass
    return own(_.Inner)


def a_module_global_read_in_it():
    class _:
        def get(self):
            return __g
    return _().get()


def getattr_by_the_written_name():
    class _:
        def __init__(self):
            self.__w = 4
    return getattr(_(), '__w')


def slots():
    class _:
        __slots__ = ('__s',)

        def __init__(self):
            self.__s = 5

        def get(self):
            return self.__s
    return own(_), _().get()


def getstate_with_computed_slots():
    # __getstate__ finds a computed __slots__'s values by their mangled names,
    # and an all-underscore class mangles nothing; ``__'' was wrong too.
    class __:
        __slots__ = tuple(['__s'])

        def __init__(self):
            self.__s = 1

    class _:
        __slots__ = tuple(['__s'])

        def __init__(self):
            self.__s = 2
    return __().__getstate__(), _().__getstate__()


def other_underscore_names_unchanged():
    class __:
        def __a(self):
            pass

    class ___:
        def __a(self):
            pass

    class _a:
        def __a(self):
            pass

    class __a:
        def __a(self):
            pass
    return own(__), own(___), own(_a), own(__a)


CASES = [
    a_method,
    a_class_attribute,
    an_instance_attribute,
    the_body_and_a_method_read_it,
    a_second_class_underscore,
    a_class_nested_in_it,
    a_module_global_read_in_it,
    getattr_by_the_written_name,
    slots,
    getstate_with_computed_slots,
    other_underscore_names_unchanged,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'a_method': ['__a'],
    'a_class_attribute': ['__x'],
    'an_instance_attribute': ['__y'],
    'the_body_and_a_method_read_it': (6, 3),
    'a_second_class_underscore': ['__a'],
    'a_class_nested_in_it': ['_Inner__b'],
    'a_module_global_read_in_it': 'module global',
    'getattr_by_the_written_name': 4,
    'slots': (['__s', 'get'], 5),
    'getstate_with_computed_slots': ((None, {'__s': 1}), (None, {'__s': 2})),
    'other_underscore_names_unchanged': (['__a'], ['__a'], ['_a__a'], ['_a__a']),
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

"""__dir__() called directly answers a new list.

CPython's object.__dir__, type.__dir__ and module.__dir__ each answer a list,
and only dir() went through a conversion on Grail: a direct __dir__() call
answered a Smalltalk Array, so ``(3).__dir__().sort()`` raised
AttributeError, and so did a __dir__ override that extends
``super().__dir__()`` with append (#3293).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import builtins
import enum
import math
import string
import sys
import types


def _type_name(v):
    return type(v).__name__


class C:
    attr = 1

    def meth(self):
        pass


class Extends:
    def __dir__(self):
        names = super().__dir__()
        names.append('extra')
        names.sort()
        return names


class Color(enum.Enum):
    RED = 1


def _gen():
    yield 1


def _func():
    pass


def _traceback():
    try:
        1 / 0
    except ZeroDivisionError as e:
        return e.__traceback__


def check_object_dir_of_an_int():
    return _type_name(object.__dir__(3))


def check_an_int_s_own_dir():
    return _type_name((3).__dir__())


def check_type_dir_of_a_class():
    return [_type_name(type.__dir__(int)), _type_name(type.__dir__(C))]


def check_an_instance_s_dir():
    return _type_name(C().__dir__())


def check_the_list_sorts_in_place():
    names = (3).__dir__()
    names.sort()
    return names == sorted(dir(3))


def check_the_list_takes_an_append():
    names = C().__dir__()
    names.append('zz')
    return [names[-1], 'meth' in names, 'attr' in names]


def check_each_call_is_a_new_list():
    a = (3).__dir__()
    b = (3).__dir__()
    a.append('zz')
    return [a is not b, 'zz' in b]


def check_an_override_extends_super():
    e = Extends()
    return [_type_name(e.__dir__()), 'extra' in dir(e), 'extra' in e.__dir__()]


# A module's __dir__ is reached through its type: Grail's read of m.__dir__
# runs the method and answers its list, which the call then fails on (#1233).
_module_dir = types.ModuleType.__dir__


def check_a_new_module():
    m = types.ModuleType('m')
    return [_type_name(_module_dir(m)), sorted(_module_dir(m))]


def check_built_in_and_python_modules():
    return [_type_name(_module_dir(math)), _type_name(_module_dir(string)),
            _type_name(_module_dir(builtins)), 'len' in _module_dir(builtins)]


def check_a_traceback():
    tb = _traceback()
    return [_type_name(tb.__dir__()), sorted(tb.__dir__())]


def check_functions_and_methods():
    return [_type_name(_func.__dir__()), _type_name((3).__add__.__dir__()),
            _type_name(C().meth.__dir__())]


def check_a_generator():
    return _type_name(_gen().__dir__())


def check_a_mappingproxy():
    return _type_name(int.__dict__.__dir__())


def check_an_enum():
    return [_type_name(type(Color).__dir__(Color)), _type_name(Color.RED.__dir__())]


def check_a_generic_alias():
    # list[int].__dir__ is list's own, unbound: the alias forwards the read
    # to its origin.  GenericAlias's __dir__ is reached through the type.
    return _type_name(types.GenericAlias.__dir__(list[int]))


def check_dir_is_still_a_sorted_list():
    d = dir(3)
    return [_type_name(d), d == sorted(d)]


def _results():
    checks = {
        'object_dir_of_an_int': check_object_dir_of_an_int,
        'an_int_s_own_dir': check_an_int_s_own_dir,
        'type_dir_of_a_class': check_type_dir_of_a_class,
        'an_instance_s_dir': check_an_instance_s_dir,
        'the_list_sorts_in_place': check_the_list_sorts_in_place,
        'the_list_takes_an_append': check_the_list_takes_an_append,
        'each_call_is_a_new_list': check_each_call_is_a_new_list,
        'an_override_extends_super': check_an_override_extends_super,
        'a_new_module': check_a_new_module,
        'built_in_and_python_modules': check_built_in_and_python_modules,
        'a_traceback': check_a_traceback,
        'functions_and_methods': check_functions_and_methods,
        'a_generator': check_a_generator,
        'a_mappingproxy': check_a_mappingproxy,
        'an_enum': check_an_enum,
        'a_generic_alias': check_a_generic_alias,
        'dir_is_still_a_sorted_list': check_dir_is_still_a_sorted_list,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'object_dir_of_an_int': 'list',
    'an_int_s_own_dir': 'list',
    'type_dir_of_a_class': ['list', 'list'],
    'an_instance_s_dir': 'list',
    'the_list_sorts_in_place': True,
    'the_list_takes_an_append': ['zz', True, True],
    'each_call_is_a_new_list': [True, False],
    'an_override_extends_super': ['list', True, True],
    'a_new_module': ['list', ['__doc__', '__loader__', '__name__', '__package__', '__spec__']],
    'built_in_and_python_modules': ['list', 'list', 'list', True],
    'a_traceback': ['list', ['tb_frame', 'tb_lasti', 'tb_lineno', 'tb_next']],
    'functions_and_methods': ['list', 'list', 'list'],
    'a_generator': 'list',
    'a_mappingproxy': 'list',
    'an_enum': ['list', 'list'],
    'a_generic_alias': 'list',
    'dir_is_still_a_sorted_list': ['list', True],
}

_OUT = _results()

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _OUT.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _OUT.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

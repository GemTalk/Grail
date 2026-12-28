"""inspect.getsource(abc.ABCMeta) answers as CPython's pure-Python arm does.

CPython's abc.py, without the _abc accelerator, imports ABCMeta from _py_abc
and then stores ``ABCMeta.__module__ = 'abc'``.  A __module__ store drops a
class's __firstlineno__, so inspect.findsource has no line to start from and
getsource raises OSError.  Grail has no _abc, and defines the pure-Python
class in abc.py itself; without the store, getsource answered the class's
lines where CPython raises (test_inspect test_getsource_stdlib_abc).

These checks hold under CPython with _abc or without it: the pure-Python arm
is loaded with _abc blocked, as the test does, and the imported abc either
raises or answers the C arm's indented class line.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import inspect
import sys

from test.support import import_helper, swap_item


def _pure_abc():
    return import_helper.import_fresh_module('abc', blocked=['_abc'])


def check_pure_arm_getsource_raises_oserror():
    abc = _pure_abc()
    out = []
    with swap_item(sys.modules, 'abc', abc):
        for f in (inspect.getsource, inspect.getsourcelines):
            try:
                f(abc.ABCMeta)
                out.append('answered')
            except OSError:
                out.append('OSError')
    return out


def check_pure_arm_class_has_no_firstlineno():
    abc = _pure_abc()
    return [abc.ABCMeta.__module__, '__firstlineno__' in vars(abc.ABCMeta)]


def check_imported_abc_raises_or_answers_the_class():
    import abc
    try:
        lines, lnum = inspect.getsourcelines(abc.ABCMeta)
    except OSError:
        return True
    return lines[0] == '    class ABCMeta(type):\n'


def check_abc_classes_keep_their_lines():
    import collections.abc
    lines, lnum = inspect.getsourcelines(collections.abc.Sequence)
    return lines[0]


def check_classes_made_with_abcmeta_keep_their_own_lines():
    import abc

    class Meta(abc.ABCMeta):
        pass

    class C(abc.ABC):
        pass

    return ['__firstlineno__' in vars(Meta), '__firstlineno__' in vars(C)]


def check_a_module_store_drops_firstlineno():
    class C:
        pass

    before = '__firstlineno__' in vars(C)
    C.__module__ = C.__module__
    return [before, '__firstlineno__' in vars(C)]


def check_setattr_drops_it_too():
    class C:
        pass

    setattr(C, '__module__', 'elsewhere')
    return '__firstlineno__' in vars(C)


def check_a_class_of_a_python_metaclass_keeps_its_line():
    # The metaclass's own __module__ string stands before type's setter on
    # its MRO, so the store goes into the class's dict and drops nothing.
    class M(type):
        pass

    class H(metaclass=M):
        pass

    H.__module__ = 'elsewhere'
    return ['__firstlineno__' in vars(H), H.__module__]


def _results():
    checks = {
        'pure_arm_getsource_raises_oserror': check_pure_arm_getsource_raises_oserror,
        'pure_arm_class_has_no_firstlineno': check_pure_arm_class_has_no_firstlineno,
        'imported_abc_raises_or_answers_the_class': check_imported_abc_raises_or_answers_the_class,
        'abc_classes_keep_their_lines': check_abc_classes_keep_their_lines,
        'classes_made_with_abcmeta_keep_their_own_lines': check_classes_made_with_abcmeta_keep_their_own_lines,
        'a_module_store_drops_firstlineno': check_a_module_store_drops_firstlineno,
        'setattr_drops_it_too': check_setattr_drops_it_too,
        'a_class_of_a_python_metaclass_keeps_its_line': check_a_class_of_a_python_metaclass_keeps_its_line,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'pure_arm_getsource_raises_oserror': ['OSError', 'OSError'],
    'pure_arm_class_has_no_firstlineno': ['abc', False],
    'imported_abc_raises_or_answers_the_class': True,
    'abc_classes_keep_their_lines': 'class Sequence(Reversible, Collection):\n',
    'classes_made_with_abcmeta_keep_their_own_lines': [True, True],
    'a_module_store_drops_firstlineno': [True, False],
    'setattr_drops_it_too': False,
    'a_class_of_a_python_metaclass_keeps_its_line': [True, 'elsewhere'],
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

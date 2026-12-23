"""A frame that exec() or eval() runs names the module of its globals.

``sys._getframemodulename(depth)`` answers the ``__name__`` of the frame's
globals, and for code exec() runs those are the mapping it was handed.  Grail
answered None there: the frame's namespace was stored on it, and Python's
``frame.f_globals`` found it, but the f_globals METHOD that Smalltalk callers
send derived globals from the code's file, and exec'd code has none.  So
doctest's testfile() and DocFileSuite(), which find their caller's module
that way, found none and read their files from the wrong directory
(test_doctest test_testfile, test_DocFileSuite).  typing names the module a
TypeVar is made in the same way, and ``globals()`` called through a variable
read the frame's globals by the same send.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
from typing import TypeVar


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def caller_module():
    # The module of whoever called this function.
    return sys._getframemodulename(1)


def exec_single_mode():
    g = {'__name__': 'fake.module', 'caller_module': caller_module}
    exec(compile('r = caller_module()', '<doctest x[0]>', 'single'), g)
    return g['r']


def exec_exec_mode():
    g = {'__name__': 'fake.module', 'caller_module': caller_module}
    exec('r = caller_module()', g)
    return g['r']


def exec_three_arguments():
    g = {'__name__': 'fake.module', 'caller_module': caller_module}
    loc = {}
    exec('r = caller_module()', g, loc)
    return loc['r']


def eval_expression():
    g = {'__name__': 'fake.module', 'caller_module': caller_module}
    return eval('caller_module()', g)


def globals_without_a_name():
    g = {'caller_module': caller_module}
    exec('r = caller_module()', g)
    return g['r']


def globals_through_a_variable():
    g = {'__name__': 'fake.module'}
    exec("_g = globals\nr = _g()['__name__']", g)
    return g['r']


def the_caller_is_found_in_sys_modules():
    # What doctest's _normalize_module does with the name.
    def normalize():
        return sys.modules[sys._getframemodulename(1)].__name__
    g = {'__name__': 'json', 'normalize': normalize}
    import json  # noqa: F401 -- make sure it is in sys.modules
    exec('r = normalize()', g)
    return g['r']


def typevar_made_in_exec():
    g = {'__name__': 'fake.module', 'TypeVar': TypeVar}
    exec("T = TypeVar('T')", g)
    return g['T'].__module__


def an_ordinary_frame_is_unchanged():
    def inner():
        return sys._getframemodulename(1)
    return inner() == __name__


CASES = [
    exec_single_mode,
    exec_exec_mode,
    exec_three_arguments,
    eval_expression,
    globals_without_a_name,
    globals_through_a_variable,
    the_caller_is_found_in_sys_modules,
    typevar_made_in_exec,
    an_ordinary_frame_is_unchanged,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'exec_single_mode': 'fake.module',
    'exec_exec_mode': 'fake.module',
    'exec_three_arguments': 'fake.module',
    'eval_expression': 'fake.module',
    'globals_without_a_name': None,
    'globals_through_a_variable': 'fake.module',
    'the_caller_is_found_in_sys_modules': 'json',
    'typevar_made_in_exec': 'fake.module',
    'an_ordinary_frame_is_unchanged': True,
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

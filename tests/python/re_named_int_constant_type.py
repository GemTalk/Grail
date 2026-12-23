"""The type of ``re``'s opcode constants reads as CPython's
``re._constants._NamedIntConstant``, and only that name is bound.

CPython's opcodes (``LITERAL``, ``MAXREPEAT``, ...) are instances of a
pure-Python int subclass, ``_NamedIntConstant``.  Grail's are instances of a
native class, which reported ``__name__`` ``'NamedIntConstant'`` and had no
``__module__`` at all, so reading it raised AttributeError.  re/_constants.py
also bound the class as ``NamedIntConstant``, which ``from re._constants
import *`` carried into re._parser, re._compiler and the sre_* shims.
test_pyclbr's check of sre_parse reads ``__module__`` on every class there, so
it raised.

The checks of what a module binds run its source afresh (``fresh``): a
database upgraded from an earlier Grail keeps the name in the deployed
re._parser and re._compiler, because a rebuild drops a leftover only from a
module's dynamic instVars, and a star import stores into its SymbolDictionary
(#3028).  A fresh install has no leftover.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib.util
import re
import re._compiler
import re._constants
import re._parser
import sys
import warnings

with warnings.catch_warnings():
    warnings.simplefilter('ignore', DeprecationWarning)
    import sre_constants
    import sre_parse


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def fresh(name):
    """Run re submodule ``name``'s source as a new module, and answer it."""
    spec = importlib.util.spec_from_file_location(
        name + '_fresh', sys.modules[name].__file__)
    m = importlib.util.module_from_spec(spec)
    m.__package__ = 're'
    spec.loader.exec_module(m)
    return m


T = type(re._constants.LITERAL)

RESULTS = {}

RESULTS['__name__'] = observe(lambda: T.__name__)
RESULTS['__qualname__'] = observe(lambda: T.__qualname__)
RESULTS['__module__'] = observe(lambda: T.__module__)
RESULTS['repr of the type'] = observe(lambda: repr(T))
RESULTS['MAXREPEAT has the same type'] = observe(
    lambda: type(re._constants.MAXREPEAT) is T)
RESULTS['bound as _NamedIntConstant'] = observe(
    lambda: re._constants._NamedIntConstant is T)
RESULTS['NamedIntConstant bound in re._constants'] = observe(
    lambda: 'NamedIntConstant' in vars(fresh('re._constants')))
RESULTS['NamedIntConstant star-imported into re._parser'] = observe(
    lambda: 'NamedIntConstant' in vars(fresh('re._parser')))
RESULTS['NamedIntConstant star-imported into re._compiler'] = observe(
    lambda: 'NamedIntConstant' in vars(fresh('re._compiler')))
RESULTS['_NamedIntConstant star-imported into re._parser'] = observe(
    lambda: '_NamedIntConstant' in vars(fresh('re._parser')))
RESULTS['sre_constants keeps _NamedIntConstant'] = observe(
    lambda: sre_constants._NamedIntConstant is T)
RESULTS['every class in sre_parse has a __module__'] = observe(
    lambda: [n for n in dir(sre_parse)
             if isinstance(getattr(sre_parse, n), type)
             and not hasattr(getattr(sre_parse, n), '__module__')])
RESULTS['classes sre_parse defines'] = observe(
    lambda: sorted(n for n in dir(sre_parse)
                   if isinstance(getattr(sre_parse, n), type)
                   and getattr(sre_parse, n).__module__ == 'sre_parse'))
RESULTS['an opcode is still an int named for itself'] = observe(
    lambda: (repr(re._constants.LITERAL), re._constants.LITERAL.name,
             isinstance(re._constants.LITERAL, int),
             re._constants.LITERAL == int(re._constants.LITERAL)))
RESULTS['re still matches'] = observe(
    lambda: re.compile(r'(a+)b{2,}').match('aabbb').groups())

EXPECTED = {
    '__name__': '_NamedIntConstant',
    '__qualname__': '_NamedIntConstant',
    '__module__': 're._constants',
    'repr of the type': "<class 're._constants._NamedIntConstant'>",
    'MAXREPEAT has the same type': True,
    'bound as _NamedIntConstant': True,
    'NamedIntConstant bound in re._constants': False,
    'NamedIntConstant star-imported into re._parser': False,
    'NamedIntConstant star-imported into re._compiler': False,
    '_NamedIntConstant star-imported into re._parser': False,
    'sre_constants keeps _NamedIntConstant': True,
    'every class in sre_parse has a __module__': [],
    'classes sre_parse defines': [],
    'an opcode is still an int named for itself': ('LITERAL', 'LITERAL', True, True),
    're still matches': ('aa',),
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

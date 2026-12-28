"""dir(m) and vars(m) list what reads, for the modules written in Smalltalk.

A module's dir() and its vars() are lists of its attributes: every name in
them reads, as ``getattr(m, n)`` and as ``vars(m)[n]``, and every name that
reads as an ordinary global is in them.  Grail's modules written in Smalltalk
broke both halves (#3435):

* their private Smalltalk helpers were listed.  A helper is a keyword method
  such as ``struct >> _kwAt: name in: kwargs``, and dir() listed it up to its
  first colon, ``_kwAt``.  No read resolves that, so ``struct._kwAt`` raised
  AttributeError and ``vars(struct)['_kwAt']`` KeyError -- 39 names in json,
  struct and zlib;
* names that read were not listed: ``warnings.catch_warnings``,
  ``cmath.acos`` and the rest that a module serves from its __getattr__, and
  the module dunders ``__name__``, ``__doc__``, ``__package__`` and
  ``__loader__`` of every such module.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import cmath
import importlib
import json
import os
import shutil
import struct
import sys
import tempfile
import warnings
import zlib


EXPECTED = {
    'no listed name refuses a read, either way': [['binascii', 0, 0], ['cmath', 0, 0], ['itertools', 0, 0], ['json', 0, 0], ['math', 0, 0], ['operator', 0, 0], ['struct', 0, 0], ['sys', 0, 0], ['warnings', 0, 0], ['zlib', 0, 0]],
    'their functions and values are listed': [['binascii', []], ['cmath', []], ['itertools', []], ['json', []], ['math', []], ['operator', []], ['struct', []], ['sys', []], ['warnings', []], ['zlib', []]],
    'the helpers the issue names are not listed': [False, False, False, False, True, True],
    'dir and vars list the same names': [True, True, True, True],
    'names served on first use are listed, and read both ways': [['catch_warnings', True, True, True], ['acos', True, True, True], ['isclose', True, True, True], ['_ZlibDecompressor', True, True, True]],
    'the module dunders are listed': [True, True, True],
    'a module compiled from source lists its defs': [True, True, True, True, True, True, True, 0],
    'a deleted name is listed nowhere': [False, False, True],
}


_MODULES = ('binascii', 'cmath', 'itertools', 'json', 'math', 'operator', 'struct',
            'sys', 'warnings', 'zlib')
_DUNDERS = ('__name__', '__doc__', '__package__', '__loader__', '__spec__')


def _refusals(m):
    """How many names dir(m) lists that getattr refuses, and how many names
    vars(m) lists that its own lookup refuses."""
    by_attr = 0
    for n in dir(m):
        try:
            getattr(m, n)
        except AttributeError:
            by_attr += 1
    ns = vars(m)
    by_key = 0
    for n in list(ns):
        try:
            ns[n]
        except KeyError:
            by_key += 1
    return by_attr, by_key


def check_no_refusals():
    out = []
    for name in _MODULES:
        m = importlib.import_module(name)
        out.append([name] + list(_refusals(m)))
    return out


_PUBLIC = {
    'binascii': ('hexlify', 'crc32', 'Error'),
    'cmath': ('sqrt', 'exp', 'pi', 'acos', 'isclose'),
    'itertools': ('chain', 'count', 'islice'),
    'json': ('dumps', 'loads', 'JSONDecodeError'),
    'math': ('sqrt', 'floor', 'pi'),
    'operator': ('add', 'itemgetter', 'attrgetter'),
    'struct': ('pack', 'unpack', 'calcsize', 'Struct', 'error'),
    'sys': ('exit', 'intern', 'getrecursionlimit', 'path'),
    'warnings': ('warn', 'filterwarnings', 'simplefilter'),
    'zlib': ('compress', 'decompress', 'crc32', 'adler32'),
}


def check_public_names():
    # The other side of not listing a helper: every function and value the
    # module exports is still listed, in both lists.  These names are each
    # module's functions in every shape Grail compiles them to -- fixed
    # arity, varargs, no arguments -- and a class and a value.
    out = []
    for name, names in sorted(_PUBLIC.items()):
        m = importlib.import_module(name)
        listed, ns = dir(m), vars(m)
        out.append([name, [n for n in names if n not in listed or n not in ns]])
    return out


def check_issue_names():
    return ['_kwAt' in dir(struct),
            '_kwAt' in vars(struct),
            '_alignOf' in dir(struct),
            '_argumentAt' in dir(zlib),
            # A helper that takes no arguments reads, so it stays listed.
            '_clearcache' in dir(struct),
            callable(struct._clearcache)]


def check_dir_matches_vars():
    return [set(dir(m)) == set(vars(m)) for m in (struct, zlib, warnings, sys)]


def check_served_on_first_use():
    # Each of these a Grail module written in Smalltalk imports from Python
    # the first time it is read.  CPython holds them as ordinary globals.
    out = []
    for m, n in ((warnings, 'catch_warnings'), (cmath, 'acos'),
                 (cmath, 'isclose'), (zlib, '_ZlibDecompressor')):
        ns = vars(m)
        out.append([n, n in dir(m), n in ns, ns.get(n) is getattr(m, n)])
    return out


def check_dunders():
    return [all(n in dir(m) and n in vars(m) for n in _DUNDERS)
            for m in (sys, struct, zlib)]


_SOURCE = '''\
"""A module of each kind of def."""
def f(a, b):
    return a + b
def g(*args, **kwargs):
    return args
def _h():
    return 1
def k(a, b=2, *, c=3):
    return a
class C:
    pass
VALUE = 7
'''


def check_source_module():
    root = tempfile.mkdtemp(prefix='module_dir_')
    name = 'module_dir_probe_%d' % os.getpid()
    try:
        with open(os.path.join(root, name + '.py'), 'w') as f:
            f.write(_SOURCE)
        sys.path.insert(0, root)
        try:
            m = importlib.import_module(name)
        finally:
            sys.path.remove(root)
        listed = dir(m)
        return ['f' in listed, 'g' in listed, '_h' in listed, 'k' in listed,
                'C' in listed, 'VALUE' in listed,
                all(n in vars(m) for n in ('f', 'g', '_h', 'k', 'C', 'VALUE')),
                sum(_refusals(m))]
    finally:
        sys.modules.pop(name, None)
        shutil.rmtree(root, ignore_errors=True)


def check_deleted_name():
    # A name deleted from a module is in neither list, and assigning it again
    # brings it back.  binascii's crc32 stands in for any function.
    import binascii
    saved = binascii.crc32
    try:
        del binascii.crc32
        gone = ['crc32' in dir(binascii), 'crc32' in vars(binascii)]
    finally:
        binascii.crc32 = saved
    return gone + ['crc32' in dir(binascii)]


CHECKS = {
    'no listed name refuses a read, either way': check_no_refusals,
    'their functions and values are listed': check_public_names,
    'the helpers the issue names are not listed': check_issue_names,
    'dir and vars list the same names': check_dir_matches_vars,
    'names served on first use are listed, and read both ways': check_served_on_first_use,
    'the module dunders are listed': check_dunders,
    'a module compiled from source lists its defs': check_source_module,
    'a deleted name is listed nowhere': check_deleted_name,
}


def _results():
    out = {}
    for name, check in CHECKS.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


_EMIT = __name__ == '__main__' and sys.argv[1:] == ['--emit']
RESULTS = None if _EMIT else _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if _EMIT:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

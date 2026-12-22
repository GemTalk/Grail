"""A module's ``__cached__`` is the bytecode path CPython names for it.

CPython's import machinery sets ``module.__cached__ = spec.cached`` for a
module with a location, and ``spec.cached`` is what
``importlib.util.cache_from_source`` gives for its source file:
``<dir>/__pycache__/<name>.<cache_tag>.pyc``.  The path is a name, not a
promise: CPython writes no file under -B or in a read-only directory, and
Grail, which compiles to methods, writes none at all.  Grail used to leave
``__cached__`` out; it now reports the path, and leaves it out exactly where
CPython does -- a built-in module, a namespace package, a bare
``types.ModuleType``.  A spec ``importlib.util.find_spec`` or
``PathFinder.find_spec`` answers for a source file has the same ``cached``
as one ``spec_from_file_location`` builds for it (#2955).

Paths are compared relative to the directory the modules were written to,
with the cache tag (``cpython-314`` there, ``grail-314`` here) shown as TAG.
Each case runs in its own function, and an exception is recorded as its type
and message.  Every expectation was measured against CPython 3.14.8 with
``--emit``.
"""

import importlib.machinery
import importlib.util
import os
import sys
import tempfile
import types

RESULTS = {}

ROOT = os.path.realpath(tempfile.mkdtemp())


def write(rel, text=''):
    path = os.path.join(ROOT, *rel.split('/'))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)


write('modc_plain.py', 'x = 1\n')
write('modc_pkg/__init__.py')
write('modc_pkg/sub.py')
write('modc_reads.py', 'seen = __cached__\n')
write('modc_assigns.py', "__cached__ = 'mine'\n")
write('modc_spec.py', 'y = 2\n')
os.makedirs(os.path.join(ROOT, 'modc_ns'))
write('modc_ns/inner.py')
write('modc_found.py')
write('modc_foundpkg/__init__.py')
write('modc_pathfound.py')
sys.path.insert(0, ROOT)


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def shown(path):
    if not isinstance(path, str):
        return path
    return os.path.relpath(path, ROOT).replace(sys.implementation.cache_tag, 'TAG')


def module_named(name):
    __import__(name)
    return sys.modules[name]


def cached_of(name):
    m = module_named(name)
    return shown(m.__cached__)


def in_namespace(name):
    m = module_named(name)
    return '__cached__' in vars(m), '__cached__' in dir(m)


def agrees(name):
    m = module_named(name)
    return (m.__cached__ == m.__spec__.cached,
            m.__cached__ == importlib.util.cache_from_source(m.__file__))


def body_reads_it():
    return shown(module_named('modc_reads').seen)


def module_from_spec():
    spec = importlib.util.spec_from_file_location('modc_spec_made', os.path.join(ROOT, 'modc_spec.py'))
    m = importlib.util.module_from_spec(spec)
    return shown(getattr(m, '__cached__', 'absent')), shown(spec.cached)


def located(spec):
    return shown(spec.cached), spec.has_location


def found_agrees():
    found = importlib.util.find_spec('modc_found')
    made = importlib.util.spec_from_file_location('modc_found', os.path.join(ROOT, 'modc_found.py'))
    return found.cached == made.cached, found.origin == made.origin


CASES = {
    'module': lambda: cached_of('modc_plain'),
    'module, in its namespace': lambda: in_namespace('modc_plain'),
    'module, agrees with spec and cache_from_source': lambda: agrees('modc_plain'),
    'package': lambda: cached_of('modc_pkg'),
    'submodule': lambda: cached_of('modc_pkg.sub'),
    'submodule, agrees with spec and cache_from_source': lambda: agrees('modc_pkg.sub'),
    'the body reads it': body_reads_it,
    'the body assigns it': lambda: module_named('modc_assigns').__cached__,
    'module_from_spec': module_from_spec,
    'namespace package': lambda: hasattr(module_named('modc_ns'), '__cached__'),
    'module in a namespace package': lambda: cached_of('modc_ns.inner'),
    'sys': lambda: hasattr(sys, '__cached__'),
    'types.ModuleType': lambda: hasattr(types.ModuleType('modc_made'), '__cached__'),
    'find_spec of a module': lambda: located(importlib.util.find_spec('modc_found')),
    'find_spec of a package': lambda: located(importlib.util.find_spec('modc_foundpkg')),
    'find_spec agrees with spec_from_file_location': found_agrees,
    'PathFinder.find_spec': lambda: located(importlib.machinery.PathFinder.find_spec('modc_pathfound', [ROOT])),
}

ACTUAL = {name: outcome(fn) for name, fn in CASES.items()}

EXPECTED = {'module': '__pycache__/modc_plain.TAG.pyc',
            'module, in its namespace': (True, True),
            'module, agrees with spec and cache_from_source': (True, True),
            'package': 'modc_pkg/__pycache__/__init__.TAG.pyc',
            'submodule': 'modc_pkg/__pycache__/sub.TAG.pyc',
            'submodule, agrees with spec and cache_from_source': (True, True),
            'the body reads it': '__pycache__/modc_reads.TAG.pyc',
            'the body assigns it': 'mine',
            'module_from_spec': ('__pycache__/modc_spec.TAG.pyc', '__pycache__/modc_spec.TAG.pyc'),
            'namespace package': False,
            'module in a namespace package': 'modc_ns/__pycache__/inner.TAG.pyc',
            'sys': False,
            'types.ModuleType': False,
            'find_spec of a module': ('__pycache__/modc_found.TAG.pyc', True),
            'find_spec of a package': ('modc_foundpkg/__pycache__/__init__.TAG.pyc', True),
            'find_spec agrees with spec_from_file_location': (True, True),
            'PathFinder.find_spec': ('__pycache__/modc_pathfound.TAG.pyc', True)}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            if got is True:
                print('OK', name)
            else:
                print('FAIL', name, got)

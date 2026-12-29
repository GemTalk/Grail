"""modulefinder finds a module's imports through dis, from its source.

modulefinder asks two private helpers of dis, _find_imports and
_find_store_names, what a module imports and which global names it binds.
CPython's read one code object's bytecode, and modulefinder takes their union
over the module's code object and every code object nested in it.  Grail
keeps no bytecode, and its dis had neither helper, so modulefinder could not
scan a module at all.  Grail's now answer that union from the source a
compile() result keeps (_grail_source_scan).

Each check takes that union, as modulefinder does, for one source, and the
last runs modulefinder over a small package.  The sources are about the
places where the answer depends on CPython's compiler: imports in functions
and class bodies, private-name mangling, the names a class or module body
stores without a statement saying so, and the code the compiler drops as
unreachable.  Every EXPECTED value was produced by running this file under
CPython 3.14 (``--emit``), not written by hand.

The mangling check imports no private name with ``from``: Grail's ast.parse
returns a class body's private names already mangled, so the fromlist of
``from m import __y`` there reads ``('_C__y',)`` where CPython's is
``('__y',)`` (#3467).
"""

import dis
import modulefinder
import os
import shutil
import sys
import tempfile
import types

EXPECTED = {
    'imports of every form': [[('', 2, ('x',)), ('a.b', 3, ('c', 'e')), ('a.b.c', 0, None), ('e.f', 0, None), ('m', 0, ('*',))], ['__doc__', 'd', 'dd', 'e', 'x']],
    'imports and global stores inside defs and classes': [[('in_class', 0, None), ('in_def', 0, None), ('in_method', 0, None)], ['C', '__classdictcell__', '__firstlineno__', '__module__', '__qualname__', '__static_attributes__', 'f', 'g', 'in_class', 'method', 'set_in_def']],
    'private names in a class body are mangled': [[('_C__private_mod', 0, None), ('_C__x', 0, ('y',)), ('__dotted.mod', 0, None)], ['_C', '_C__D', '_C__dotted', '_C__m', '_C__private_mod', '_C__set_in_method', '_C__value', '__classdictcell__', '__dunder__', '__firstlineno__', '__module__', '__qualname__', '__static_attributes__', 'y']],
    'a class body stores its implicit names': [[], ['A', 'B', '__annotate_func__', '__classcell__', '__classdictcell__', '__doc__', '__firstlineno__', '__module__', '__qualname__', '__static_attributes__', '__type_params__', 'method', 'seen', 'x']],
    'code the compiler drops is not scanned': [[('ever', 0, None), ('kept', 0, None)], ['ever', 'f', 'kept', 'live']],
    'module annotations, lazy and stringized': [[('__future__', 0, ('annotations',))], ['C', '__conditional_annotations__', '__firstlineno__', '__module__', '__qualname__', '__static_attributes__', 'annotations', 'y']],
    'a module named __init__ is not a package': [True, False, False, False, False, True],
    'modulefinder runs over a package': [['__main__', 'zz_mf_pkg', 'zz_mf_pkg.inner', 'zz_mf_pkg.other', 'zz_mf_pkg.sub'], ['missing_one', 'zz_mf_pkg.nothere', 'zz_mf_pkg.x'], []],
}

SOURCES = {
    'imports of every form': '''\
"""A docstring."""
import a.b.c as d, e.f
from .. import x
from ...a.b import c as dd, e
from m import *
''',
    'imports and global stores inside defs and classes': '''\
def f(arg=lambda v=__import__('in_lambda_default'): v):
    import in_def
    global set_in_def
    set_in_def = in_def
    local = 1
    def g():
        pass
class C:
    import in_class
    def method(self):
        import in_method
        global g
        g = 2
''',
    'private names in a class body are mangled': '''\
class _C:
    __value = 1
    __dunder__ = 2
    def __m(self):
        global __set_in_method
        __set_in_method = 3
    import __private_mod, __dotted.mod
    from __x import y
    class __D:
        pass
''',
    'a class body stores its implicit names': '''\
class A[T]:
    "A class docstring."
    x: int = 1
    def method(self):
        return super().method()
class B:
    def method(self):
        class Inner:
            seen = __class__
''',
    'code the compiler drops is not scanned': '''\
if 0:
    import never
else:
    import ever
if not __debug__:
    import never_debug
while 0:
    import never_loop
live = False and (dead_walrus := 1)
def f():
    return
    import after_return
import kept
''',
    'module annotations, lazy and stringized': '''\
from __future__ import annotations
y: int = 1
class C:
    z: int
''',
}


def union(co):
    """What modulefinder scans: the helpers' answers, over nested code too."""
    imports, stores = [], []
    def walk(code):
        imports.extend(dis._find_imports(code))
        stores.extend(dis._find_store_names(code))
        for const in code.co_consts:
            if isinstance(const, types.CodeType):
                walk(const)
    walk(co)
    return [sorted(set(imports), key=repr), sorted(set(stores))]


def check_source(name):
    return union(compile(SOURCES[name], '<%s>' % name, 'exec'))


PACKAGE = {
    'main.py': 'import zz_mf_pkg\nfrom zz_mf_pkg import x, nothere\n',
    'zz_mf_pkg/__init__.py': 'from .sub import *\nimport missing_one\n',
    'zz_mf_pkg/sub.py': (
        'def f():\n    import zz_mf_pkg.inner\n'
        'class C:\n    from zz_mf_pkg import other\n'
        'x = 1\n'),
    'zz_mf_pkg/inner.py': '',
    'zz_mf_pkg/other.py': '',
}


def check_modulefinder_runs_over_a_package():
    root = tempfile.mkdtemp(prefix='modulefinder_src_')
    try:
        for rel, text in PACKAGE.items():
            path = os.path.join(root, *rel.split('/'))
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w', encoding='utf-8') as f:
                f.write(text)
        finder = modulefinder.ModuleFinder(path=[root])
        finder.run_script(os.path.join(root, 'main.py'))
        missing, maybe = finder.any_missing_maybe()
        return [sorted(finder.modules), missing, maybe]
    finally:
        shutil.rmtree(root, ignore_errors=True)


def check_a_module_named_init_is_not_a_package():
    # modulefinder loads a package's __init__.py as the module __init__ of the
    # package's directory, and needs a plain module back: Grail's loader
    # answered from the file name alone, and modulefinder recursed for ever.
    from importlib.machinery import SourceFileLoader
    init = os.path.join('pkgdir', '__init__.py')
    return [SourceFileLoader('pkg', init).is_package('pkg'),
            SourceFileLoader('__init__', init).is_package('__init__'),
            SourceFileLoader('pkg.__init__', init).is_package('pkg.__init__'),
            SourceFileLoader('mod', os.path.join('pkgdir', 'mod.py')).is_package('mod'),
            SourceFileLoader('x', os.path.join('pkgdir', 'x__init__.py')).is_package('x'),
            SourceFileLoader('pkg', os.path.join('pkgdir', '__init__')).is_package('pkg')]


def _results():
    checks = {name: (lambda name=name: check_source(name)) for name in SOURCES}
    checks['a module named __init__ is not a package'] = (
        check_a_module_named_init_is_not_a_package)
    checks['modulefinder runs over a package'] = (
        check_modulefinder_runs_over_a_package)
    out = {}
    for name, check in checks.items():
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

"""importlib.reload of a namespace package that has gained an __init__.py
reloads it as that regular package, on the same module object.

CPython's reload finds the spec again, and the search now finds the package's
__init__.py, so the reload runs it into the module, which takes its
__file__, loader, __cached__ and one-directory __path__.  Grail found the
portions again and left the module a namespace package (#3237): no
__file__, a loader with no ``path``, and none of the __init__.py's names.
test_importlib.test_api's test_reload_namespace_changed is that shape.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import importlib.util
import os
import shutil
import sys
import tempfile


def _rel(path, root):
    return None if path is None else os.path.relpath(path, root)


class TempRoot:
    """A directory on sys.path, and the names imported from it, undone after."""

    def __init__(self, *names):
        self.names = names

    def __enter__(self):
        self.root = os.path.realpath(tempfile.mkdtemp())
        sys.path.insert(0, self.root)
        importlib.invalidate_caches()
        return self.root

    def __exit__(self, *exc):
        sys.path.remove(self.root)
        for name in list(sys.modules):
            if name.split('.')[0] in self.names:
                del sys.modules[name]
        shutil.rmtree(self.root, ignore_errors=True)
        importlib.invalidate_caches()
        return False


def _write(path, text):
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)


def check_gains_init():
    with TempRoot('grail_nsg_a') as root:
        pkg = os.path.join(root, 'grail_nsg_a')
        os.mkdir(pkg)
        m = importlib.import_module('grail_nsg_a')
        before = [m.__file__, hasattr(m.__loader__, 'path')]
        init = os.path.join(pkg, '__init__.py')
        _write(init, 'eggs = None\n')
        importlib.invalidate_caches()
        r = importlib.reload(m)
        return before + [
            r is m,
            _rel(r.__file__, root),
            _rel(r.__loader__.path, root),
            r.__spec__.loader is r.__loader__,
            _rel(r.__spec__.origin, root),
            [_rel(p, root) for p in r.__path__],
            r.__package__,
            r.__cached__ == importlib.util.cache_from_source(init),
            'eggs' in vars(r),
            r.eggs,
        ]


def check_names_from_init_work():
    with TempRoot('grail_nsg_b') as root:
        pkg = os.path.join(root, 'grail_nsg_b')
        os.mkdir(pkg)
        _write(os.path.join(pkg, 'sub.py'), 'VALUE = "sub"\n')
        m = importlib.import_module('grail_nsg_b')
        _write(os.path.join(pkg, '__init__.py'),
               'def twice(x):\n    return 2 * x\n\n'
               'class K:\n    def k(self):\n        return "k"\n')
        importlib.invalidate_caches()
        importlib.reload(m)
        import grail_nsg_b.sub
        from grail_nsg_b import sub
        return [m.twice(4), m.K().k(), grail_nsg_b.sub.VALUE, sub is m.sub]


def check_reload_again_after_gaining():
    with TempRoot('grail_nsg_c') as root:
        pkg = os.path.join(root, 'grail_nsg_c')
        os.mkdir(pkg)
        m = importlib.import_module('grail_nsg_c')
        init = os.path.join(pkg, '__init__.py')
        _write(init, 'N = 1\n')
        importlib.invalidate_caches()
        importlib.reload(m)
        first = m.N
        _write(init, 'N = 2\nM = 3\n')
        importlib.invalidate_caches()
        r = importlib.reload(m)
        return [first, r is m, r.N, r.M]


def check_still_namespace_without_init():
    with TempRoot('grail_nsg_d') as root:
        pkg = os.path.join(root, 'grail_nsg_d')
        os.mkdir(pkg)
        m = importlib.import_module('grail_nsg_d')
        _write(os.path.join(pkg, 'other.py'), 'X = 1\n')
        importlib.invalidate_caches()
        r = importlib.reload(m)
        return [r is m, r.__file__, hasattr(r.__loader__, 'path'),
                [_rel(p, root) for p in r.__path__], r.__spec__.origin]


def check_gone_namespace_raises():
    with TempRoot('grail_nsg_e') as root:
        pkg = os.path.join(root, 'grail_nsg_e')
        os.mkdir(pkg)
        m = importlib.import_module('grail_nsg_e')
        os.rmdir(pkg)
        importlib.invalidate_caches()
        try:
            importlib.reload(m)
        except ModuleNotFoundError as e:
            return ['ModuleNotFoundError', str(e), e.name]
        return 'no error'


def _results():
    checks = {
        'gains_init': check_gains_init,
        'names_from_init_work': check_names_from_init_work,
        'reload_again_after_gaining': check_reload_again_after_gaining,
        'still_namespace_without_init': check_still_namespace_without_init,
        'gone_namespace_raises': check_gone_namespace_raises,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'gains_init': [None, False, True, 'grail_nsg_a/__init__.py', 'grail_nsg_a/__init__.py', True, 'grail_nsg_a/__init__.py', ['grail_nsg_a'], 'grail_nsg_a', True, True, None],
    'names_from_init_work': [8, 'k', 'sub', True],
    'reload_again_after_gaining': [1, True, 2, 3],
    'still_namespace_without_init': [True, None, False, ['grail_nsg_d'], None],
    'gone_namespace_raises': ['ModuleNotFoundError', "spec not found for the module 'grail_nsg_e'", 'grail_nsg_e'],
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

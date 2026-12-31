"""A failed import of a dotted name names the first package that is missing (#3809).

CPython imports ``a'' before it looks for ``a.b'', so ``import a.b'' with no
``a'' says ``No module named 'a'', and ``e.name'' is 'a'.  Grail named the whole
path.  Code that tells a package that is not installed from one that is broken
compares ``e.name'' with the package's name.

EXPECTED is CPython 3.14's answers.  Run this file to compare.
"""

import importlib
import importlib.util
import os
import shutil
import sys
import tempfile


def error(action):
    try:
        action()
    except Exception as e:
        return type(e).__name__, str(e), getattr(e, 'name', None)
    return 'no error'


def statement(source):
    return error(lambda: exec(source, {'__name__': 'mpi', '__package__': 'mpi_nosuch'}))


SOURCES = [
    'import mpi_nosuch',
    'import mpi_nosuch.y',
    'import mpi_nosuch.y as m',
    'import mpi_nosuch.y.z',
    'from mpi_nosuch.y import x',
    'from mpi_nosuch.y import *',
    'from . import x',
    'from .y import x',
    'import email.nosuch',
    'import email.nosuch.z',
    'import email.nosuch.z.w',
    'import email.charset.z',
    'import email.charset.z.w',
    'import mpi_space.nosuch',
    'import mpi_space.nosuch.z',
    'import mpi_package.inner.nosuch.z',
    'import mpi_package.broken',
    'import mpi_package.broken.z',
]


def results():
    r = {}
    where = tempfile.mkdtemp()
    try:
        os.mkdir(os.path.join(where, 'mpi_space'))
        os.makedirs(os.path.join(where, 'mpi_package', 'inner'))
        for name, text in {'__init__.py': '', 'inner/__init__.py': '',
                           'broken.py': 'import mpi_absent.part\n'}.items():
            with open(os.path.join(where, 'mpi_package', name), 'w') as f:
                f.write(text)
        sys.path.insert(0, where)
        importlib.invalidate_caches()
        try:
            for source in SOURCES:
                r[source] = statement(source)
            r['__import__'] = error(lambda: __import__('mpi_nosuch.y'))
            r['import_module'] = error(lambda: importlib.import_module('mpi_nosuch.y'))
            r['import_module, relative'] = error(lambda: importlib.import_module('.y', 'mpi_nosuch'))
            r['find_spec'] = error(lambda: importlib.util.find_spec('mpi_nosuch.y'))
            r['a long name'] = [len(part) if isinstance(part, str) and len(part) > 99 else part
                                for part in error(lambda: __import__('mpi_nosuch.' + 'y' * 2000))]
            sys.modules['mpi_blocked'] = None
            r['a blocked package'] = error(lambda: __import__('mpi_blocked.y'))
            r['left in sys.modules'] = sorted(n for n in sys.modules if n.startswith('mpi_n'))
        finally:
            sys.path.remove(where)
            for name in [n for n in sys.modules if n.startswith('mpi_')]:
                del sys.modules[name]
    finally:
        shutil.rmtree(where)
    return r


r = results()


EXPECTED = {
    'import mpi_nosuch': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'import mpi_nosuch.y': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'import mpi_nosuch.y as m': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'import mpi_nosuch.y.z': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'from mpi_nosuch.y import x': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'from mpi_nosuch.y import *': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'from . import x': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'from .y import x': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'import email.nosuch': ('ModuleNotFoundError', "No module named 'email.nosuch'", 'email.nosuch'),
    'import email.nosuch.z': ('ModuleNotFoundError', "No module named 'email.nosuch'", 'email.nosuch'),
    'import email.nosuch.z.w': ('ModuleNotFoundError', "No module named 'email.nosuch'", 'email.nosuch'),
    'import email.charset.z': ('ModuleNotFoundError', "No module named 'email.charset.z'; 'email.charset' is not a package", 'email.charset.z'),
    'import email.charset.z.w': ('ModuleNotFoundError', "No module named 'email.charset.z'; 'email.charset' is not a package", 'email.charset.z'),
    'import mpi_space.nosuch': ('ModuleNotFoundError', "No module named 'mpi_space.nosuch'", 'mpi_space.nosuch'),
    'import mpi_space.nosuch.z': ('ModuleNotFoundError', "No module named 'mpi_space.nosuch'", 'mpi_space.nosuch'),
    'import mpi_package.inner.nosuch.z': ('ModuleNotFoundError', "No module named 'mpi_package.inner.nosuch'", 'mpi_package.inner.nosuch'),
    'import mpi_package.broken': ('ModuleNotFoundError', "No module named 'mpi_absent'", 'mpi_absent'),
    'import mpi_package.broken.z': ('ModuleNotFoundError', "No module named 'mpi_absent'", 'mpi_absent'),
    '__import__': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'import_module': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'import_module, relative': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'find_spec': ('ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'),
    'a long name': ['ModuleNotFoundError', "No module named 'mpi_nosuch'", 'mpi_nosuch'],
    'a blocked package': ('ModuleNotFoundError', "No module named 'mpi_blocked.y'; 'mpi_blocked' is not a package", 'mpi_blocked.y'),
    'left in sys.modules': [],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

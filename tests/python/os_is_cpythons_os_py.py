"""os is CPython's os.py, over a native posix (#3615).

Grail's os was one native module, without what os.py defines in Python: environb,
get_exec_path, popen, removedirs, renames and the rest.
"""

import collections.abc
import os
import pathlib
import posix
import shutil
import sys
import tempfile


def raises(f, *args):
    try:
        f(*args)
    except Exception as e:
        return type(e).__name__, str(e)
    return 'nothing'


def with_environ(new, f):
    saved, os.environ = os.environ, new
    try:
        return f()
    finally:
        os.environ = saved


def environment():
    """os.environ, os.environb and the process's own, kept in step."""
    out = []
    os.environ['GRAIL_OS_PY'] = 'v\xe9'
    out.append(os.environb[b'GRAIL_OS_PY'])
    out.append(os.popen('echo "$GRAIL_OS_PY"').read())
    os.environb[b'GRAIL_OS_PY'] = b'\xff'
    out.append(os.getenv('GRAIL_OS_PY'))
    out.append(os.getenvb(b'GRAIL_OS_PY'))
    out.append(b'GRAIL_OS_PY' in os.environb and b'GRAIL_OS_PY' in list(os.environb))
    del os.environb[b'GRAIL_OS_PY']
    out.append(('GRAIL_OS_PY' in os.environ, os.getenvb(b'GRAIL_OS_PY', b'none')))
    out.append(raises(lambda: os.environb[b'GRAIL_OS_PY']))
    out.append(raises(lambda: os.environb['GRAIL_OS_PY']))
    out.append(raises(os.environb.__setitem__, b'GRAIL_OS_PY', 'v'))
    return out


def directories():
    """makedirs, renames and removedirs, which prunes the empty parents."""
    with tempfile.TemporaryDirectory() as d:
        open(d + '/keep', 'w').close()
        os.makedirs(d + '/a/b/c')
        os.renames(d + '/a/b/c', d + '/x/y')
        made = sorted(os.listdir(d))
        os.removedirs(d + '/x/y')
        walked = [(top[len(d):], sorted(dirs), files) for top, dirs, files in os.walk(d)]
        return made, sorted(os.listdir(d)), walked


def path_like():
    """os.PathLike is an abstract base class, and asks a class for __fspath__."""
    class Has:
        def __fspath__(self):
            return 'x'

    class Refuses:
        __fspath__ = None

    class Bare(os.PathLike):
        pass

    return [issubclass(Has, os.PathLike), isinstance(Has(), os.PathLike),
            issubclass(Refuses, os.PathLike), isinstance(Refuses(), os.PathLike),
            issubclass(pathlib.Path, os.PathLike), issubclass(str, os.PathLike),
            isinstance(pathlib.Path('x'), os.PathLike), type(os.PathLike).__name__,
            raises(Bare)]


def new_getcwd():
    """os.path's functions after a program replaced os.getcwd."""
    real = os.getcwd
    os.getcwd = lambda: '/home/user/bar'
    try:
        replaced = os.path.abspath('a'), os.path.relpath('../a')
    finally:
        os.getcwd = real
    return replaced + (os.path.abspath('a') == real() + '/a',)


def posix_again():
    """import posix, after a program took it out of sys.modules."""
    saved = sys.modules.pop('posix')
    try:
        import posix as again
        return again.__name__, callable(again.getpid)
    finally:
        sys.modules['posix'] = saved


def links_as_files():
    """os.walk as Path.walk asks for it: a link to a directory is a file."""
    top = tempfile.mkdtemp()
    try:
        os.mkdir(top + '/d')
        os.symlink('d', top + '/link')
        return [(root[len(top):], dirs, files) for root, dirs, files
                in os.walk(top, followlinks=os._walk_symlinks_as_files)]
    finally:
        shutil.rmtree(top)


def star():
    ns = {}
    exec('from os import *', ns)
    return ('environ' in ns, 'getcwd' in ns, 'sys' in ns, 'PathLike' in ns)


r = {
    'the file': os.path.basename(os.__file__),
    'the modules': (os.__name__, posix.__name__, os.name),
    'posix is built in': ('posix' in sys.builtin_module_names,
                          'os' in sys.builtin_module_names, hasattr(posix, '__file__')),
    'os takes from posix': (os.getcwd == posix.getcwd, os.stat_result is posix.stat_result,
                            os.stat in os.supports_fd),
    'a function with no arguments is called': (os.getcwd() == posix.getcwd(),
                                               type(os.getpid()).__name__),
    'posix again': posix_again(),
    'the sentinel of walk': links_as_files(),
    'error': os.error is OSError,
    'os.path': (os.path is sys.modules['os.path'], os.path.__name__),
    'the environment': environment(),
    'getenv reads the environ in place': with_environ({'A': '1'}, lambda: os.getenv('A')),
    'environ is a MutableMapping': (isinstance(os.environ, collections.abc.MutableMapping),
                                    isinstance(os.environb, collections.abc.MutableMapping),
                                    isinstance(os.environ, os._Environ)),
    'get_exec_path': (os.get_exec_path({'PATH': '/a:/b'}), os.get_exec_path({})),
    'directories': directories(),
    'popen': (os.popen('exit 3').close(), os.popen('echo a; echo b').readlines()),
    'popen refuses': raises(os.popen, 'true', 'x'),
    'fdopen refuses': raises(os.fdopen, 'x'),
    'PathLike': path_like(),
    'a star import': star(),
    '__all__ is all there': [n for n in os.__all__ if not hasattr(os, n)],
    '__all__ names each once': len(os.__all__) - len(set(os.__all__)),
    'abspath calls a new os.getcwd': new_getcwd(),
    'no names of its own': [n for n in ('exists', 'getmtime', 'isdir', 'isfile')
                            if hasattr(os, n)],
}
EXPECTED = {
    'the file': 'os.py',
    'the modules': ('os', 'posix', 'posix'),
    'posix is built in': (True, False, False),
    'os takes from posix': (True, True, True),
    'a function with no arguments is called': (True, 'int'),
    'posix again': ('posix', True),
    'the sentinel of walk': [('', ['d'], ['link']), ('/d', [], [])],
    'error': True,
    'os.path': (True, 'posixpath'),
    'the environment': [
        b'v\xc3\xa9', 'v\xe9\n', '\udcff', b'\xff', True, (False, b'none'),
        ('KeyError', "b'GRAIL_OS_PY'"), ('TypeError', 'bytes expected, not str'),
        ('TypeError', 'bytes expected, not str')],
    'getenv reads the environ in place': '1',
    'environ is a MutableMapping': (True, True, True),
    'get_exec_path': (['/a', '/b'], ['/bin', '/usr/bin']),
    'directories': (['keep', 'x'], ['keep'], [('', [], ['keep'])]),
    'popen': (768, ['a\n', 'b\n']),
    'popen refuses': ('ValueError', "invalid mode 'x'"),
    'fdopen refuses': ('TypeError', "invalid fd type (<class 'str'>, expected integer)"),
    'PathLike': [True, True, False, False, True, False, True, 'ABCMeta', ('TypeError',
        "Can't instantiate abstract class Bare without an implementation for "
        "abstract method '__fspath__'")],
    'a star import': (True, True, False, False),
    '__all__ is all there': [],
    '__all__ names each once': 0,
    'abspath calls a new os.getcwd': ('/home/user/bar/a', '../a', True),
    'no names of its own': [],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

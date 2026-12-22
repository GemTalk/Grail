"""os.path is the posixpath module (#2749).

In CPython os.py does ``import posixpath as path`` and puts it in
sys.modules as 'os.path' too, so there is one module under both names.  In
Grail os.path was a module of its own, os_path, so ``os.path is posixpath``
was False: a patch of one did not reach the other, ``from os.path import
join`` and ``posixpath.join`` were different functions, and test_pathlib's
Windows-flavour tests, which skip when ``cls.parser is posixpath``, ran on
POSIX paths and failed.  Grail's Smalltalk ports of posixpath's functions
now take the places of posixpath's own, as CPython's C accelerators do, and
answer bytes and lone surrogates through the originals.

Ports given a non-path are checked too: isabs, abspath, splitroot and join
given None or an int ended the program with an error no ``except`` catches,
splitdrive handed the argument back, and join joined the elements of a list.
commonprefix is left to genericpath's: its port took only a flat list of strs.  normpath and splitroot are checked by
the exception's type alone: CPython's messages there are its C
accelerators', ``_path_normpath: path should be ...``.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit''), not written by hand.
"""

import sys
from unittest import mock

EXPECTED = {
    'identity': 'True',
    'import_os_path': 'True',
    'from_os_path': '(True, True, True)',
    'same_functions': '[True, True, True, True, True, True, True, True, True]',
    'names': "('posixpath', 'posixpath', 'join', 'isabs')",
    'patch_posixpath_reaches_os_path': "('patched ~', True)",
    'patch_os_path_reaches_posixpath': "('patched', True)",
    'pathlib_parser': '(True, True, True)',
    'ports_take_bytes': "(b'/a/b', b'a/c', (b'/a', b'b'), (b'a.tar', b'.gz'), b'b', b'/a', True, (b'', b'//', b'a'), (b'', b'/a'), b'/a')",
    'ports_take_a_lone_surrogate': '"(\'a/\\\\udc80\', \'\\\\udc80x\', (\'\\\\udc80\', \'.py\'), \'\\\\udc80\')"',
    'ports_take_strs': "('/c/d', '/a/c', ('a/b', ''), ('.bashrc', ''), '', '//', ('', '//', 'a/b'), ('', '/', '//a'), 'A/B', '/usr/l')",
    'ports_take_a_pathlike': "(True, ('', '/', 'a/b.py'), ('', '/a/b.py'), 'b.py', ('/a/b', '.py'), '/a/b.py')",
    'isabs_refuses_none': "'TypeError: expected str, bytes or os.PathLike object, not NoneType'",
    'isabs_refuses_an_int': "'TypeError: expected str, bytes or os.PathLike object, not int'",
    'abspath_refuses_none': "'TypeError: expected str, bytes or os.PathLike object, not NoneType'",
    'abspath_refuses_an_int': "'TypeError: expected str, bytes or os.PathLike object, not int'",
    'splitdrive_refuses_none': "'TypeError: expected str, bytes or os.PathLike object, not NoneType'",
    'splitdrive_refuses_an_int': "'TypeError: expected str, bytes or os.PathLike object, not int'",
    'splitroot_refuses_none': "'TypeError'",
    'normpath_refuses_none': "'TypeError'",
    'join_refuses_none': "'TypeError: expected str, bytes or os.PathLike object, not NoneType'",
    'join_refuses_a_list': "'TypeError: expected str, bytes or os.PathLike object, not list'",
    'join_refuses_a_later_none': '"join() argument must be str, bytes, or os.PathLike object, not \'NoneType\'"',
    'join_needs_an_argument': '"join() missing 1 required positional argument: \'a\'"',
    'commonprefix': "raised TypeError: 'list_iterator' object is not subscriptable",
    'basename_refuses_none': "'TypeError: expected str, bytes or os.PathLike object, not NoneType'",
}


def _identity():
    import os
    import posixpath
    return os.path is posixpath


def _import_os_path():
    import os.path
    import posixpath
    return sys.modules['os.path'] is posixpath and os.path is posixpath


def _from_os_path():
    from os.path import join, abspath, expandvars
    import posixpath
    return (join is posixpath.join, abspath is posixpath.abspath,
            expandvars is posixpath.expandvars)


def _same_functions():
    import os
    import posixpath
    return [getattr(os.path, n) is getattr(posixpath, n)
            for n in ('join', 'normpath', 'split', 'basename', 'isdir',
                      'realpath', 'relpath', 'expanduser', 'getsize')]


def _names():
    import os
    import posixpath
    return (os.path.__name__, posixpath.join.__module__,
            posixpath.join.__name__, posixpath.isabs.__name__)


def _patch_posixpath_reaches_os_path():
    import os
    with mock.patch('posixpath.expanduser', lambda p: 'patched ' + p):
        inside = os.path.expanduser('~')
    return inside, os.path.expanduser('~') != inside


def _patch_os_path_reaches_posixpath():
    import os
    import posixpath
    with mock.patch.object(os.path, 'isdir', lambda p: 'patched'):
        inside = posixpath.isdir('/')
    return inside, posixpath.isdir('/')


def _pathlib_parser():
    import os
    import pathlib
    import posixpath
    return (pathlib.PurePath.parser is posixpath,
            pathlib.PurePosixPath.parser is posixpath,
            pathlib.Path('a').parser is os.path)


def _ports_take_bytes():
    import posixpath
    return (posixpath.join(b'/a', b'b'), posixpath.normpath(b'a//b/../c'),
            posixpath.split(b'/a/b'), posixpath.splitext(b'a.tar.gz'),
            posixpath.basename(b'/a/b'), posixpath.dirname(b'/a/b'),
            posixpath.isabs(b'/a'), posixpath.splitroot(b'//a'),
            posixpath.splitdrive(b'/a'), posixpath.commonprefix([b'/ab', b'/ac']))


def _ports_take_a_lone_surrogate():
    import posixpath
    return ascii((posixpath.join('a', '\udc80'), posixpath.basename('a/\udc80x'),
                  posixpath.splitext('\udc80.py'), posixpath.normpath('\udc80//b/..')))


def _ports_take_strs():
    import posixpath
    return (posixpath.join('/a', 'b', '/c', 'd'), posixpath.normpath('/a//b/./../c/'),
            posixpath.split('a/b/'), posixpath.splitext('.bashrc'),
            posixpath.basename('a/'), posixpath.dirname('//a'),
            posixpath.splitroot('//a/b'), posixpath.splitroot('///a'),
            posixpath.normcase('A/B'), posixpath.commonprefix(['/usr/lib', '/usr/local']))


class _PathLike:
    def __fspath__(self):
        return '/a/b.py'


def _ports_take_a_pathlike():
    import posixpath
    p = _PathLike()
    return (posixpath.isabs(p), posixpath.splitroot(p), posixpath.splitdrive(p),
            posixpath.basename(p), posixpath.splitext(p), posixpath.abspath(p))


def _join_refuses_a_later_none():
    import posixpath
    try:
        posixpath.join('a', None)
    except TypeError as exc:
        return str(exc)
    return 'no error'


def _no_argument(name):
    import posixpath
    try:
        getattr(posixpath, name)()
    except TypeError as exc:
        return str(exc)
    return 'no error'


def _commonprefix():
    import posixpath
    return (posixpath.commonprefix(None), posixpath.commonprefix([]),
            posixpath.commonprefix([['a', 'b', 'c'], ['a', 'b', 'd']]),
            posixpath.commonprefix(iter(['/usr/lib', '/usr/local'])))


def _refusal(name, value, message=True):
    import posixpath
    try:
        getattr(posixpath, name)(value)
    except BaseException as exc:
        return type(exc).__name__ + (': ' + str(exc) if message else '')
    return 'no error'


CHECKS = [
    ('identity', _identity),
    ('import_os_path', _import_os_path),
    ('from_os_path', _from_os_path),
    ('same_functions', _same_functions),
    ('names', _names),
    ('patch_posixpath_reaches_os_path', _patch_posixpath_reaches_os_path),
    ('patch_os_path_reaches_posixpath', _patch_os_path_reaches_posixpath),
    ('pathlib_parser', _pathlib_parser),
    ('ports_take_bytes', _ports_take_bytes),
    ('ports_take_a_lone_surrogate', _ports_take_a_lone_surrogate),
    ('ports_take_strs', _ports_take_strs),
    ('ports_take_a_pathlike', _ports_take_a_pathlike),
    ('isabs_refuses_none', lambda: _refusal('isabs', None)),
    ('isabs_refuses_an_int', lambda: _refusal('isabs', 3)),
    ('abspath_refuses_none', lambda: _refusal('abspath', None)),
    ('abspath_refuses_an_int', lambda: _refusal('abspath', 3)),
    ('splitdrive_refuses_none', lambda: _refusal('splitdrive', None)),
    ('splitdrive_refuses_an_int', lambda: _refusal('splitdrive', 3)),
    ('splitroot_refuses_none', lambda: _refusal('splitroot', None, False)),
    ('normpath_refuses_none', lambda: _refusal('normpath', None, False)),
    ('join_refuses_none', lambda: _refusal('join', None)),
    ('join_refuses_a_list', lambda: _refusal('join', ['a', 'b'])),
    ('join_refuses_a_later_none', _join_refuses_a_later_none),
    ('join_needs_an_argument', lambda: _no_argument('join')),
    ('commonprefix', _commonprefix),
    ('basename_refuses_none', lambda: _refusal('basename', None)),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = repr(check())
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

"""importlib.util's bytecode-path and name helpers, as CPython 3.14.8 has them.

cache_from_source and source_from_cache are pure path arithmetic -- neither
reads nor writes a file, and Grail writes no bytecode -- so they answer what
CPython would: under sys.pycache_prefix when it is set (a relative source made
absolute first), with the deprecated debug_override warning, and with
CPython's ValueErrors for a path not in PEP 3147/488 form.  decode_source
decodes by the coding cookie with universal newlines; resolve_name makes a
relative module name absolute.  Grail had cache_from_source without the
prefix or the warning, and none of the other three.

The cache tag differs between implementations, so every path here has it
replaced by '<tag>'.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import os
import pathlib
import sys
import warnings
from importlib import util

TAG = sys.implementation.cache_tag

EXPECTED = {
    'cfs_nested': 'foo/bar/baz/__pycache__/qux.<tag>.pyc',
    'cfs_cwd': '__pycache__/foo.<tag>.pyc',
    'cfs_default_optimization': '__pycache__/foo.<tag>.pyc',
    'cfs_root_file': '__pycache__/foo.<tag>.pyc',
    'cfs_dotted_dir_no_dot_file': 'foo.bar/__pycache__/file<tag>.pyc',
    'cfs_leading_dot_file': 'a/__pycache__/hidden.<tag>.pyc',
    'cfs_two_dots': 'a/__pycache__/b.c.<tag>.pyc',
    'cfs_trailing_slash': 'a/b/__pycache__/<tag>.pyc',
    'cfs_double_slash': 'a/__pycache__/b.<tag>.pyc',
    'cfs_optimization_int': '__pycache__/foo.<tag>.opt-42.pyc',
    'cfs_optimization_alnum': '__pycache__/foo.<tag>.opt-aZ9.pyc',
    'cfs_optimization_bad': "ValueError: 'path/is/bad' is not alphanumeric",
    'cfs_optimization_negative': "ValueError: '-1' is not alphanumeric",
    'cfs_path_like': 'foo/bar/__pycache__/qux.<tag>.pyc',
    'cfs_not_a_path': 'TypeError: expected str, bytes or os.PathLike object, not int',
    'cfs_debug_override_paths': ('a/__pycache__/b.<tag>.opt-1.pyc', 'a/__pycache__/b.<tag>.pyc', 'a/__pycache__/b.<tag>.opt-1.pyc', 'a/__pycache__/b.<tag>.pyc'),
    'cfs_debug_override_warns': [('DeprecationWarning', "the debug_override parameter is deprecated; use 'optimization' instead")],
    'cfs_debug_override_as_error': "DeprecationWarning: the debug_override parameter is deprecated; use 'optimization' instead",
    'cfs_debug_override_and_optimization': 'TypeError: debug_override or optimization must be set to None',
    'cfs_debug_override_truth_raises': 'RuntimeError: no truth',
    'cfs_no_cache_tag': 'NotImplementedError: sys.implementation.cache_tag is None',
    'cfs_prefix': '/pycache-root/bytecode/foo/bar/baz/qux.<tag>.pyc',
    'cfs_prefix_non_ascii': True,
    'cfs_prefix_trailing_slash': '/pycache-root/trailing/foo/qux.<tag>.pyc',
    'cfs_prefix_relative_source': '/pycache-root/bytecode<cwd>/foo/bar/qux.<tag>.pyc',
    'cfs_prefix_dot_slash_source': '/pycache-root/bytecode<cwd>/./qux.<tag>.pyc',
    'cfs_prefix_cwd_source': '/pycache-root/bytecode<cwd>/qux.<tag>.pyc',
    'cfs_prefix_root_cwd': '/pycache-root/bytecode/qux.<tag>.pyc',
    'cfs_prefix_optimized': '/pycache-root/bytecode/foo/qux.<tag>.opt-2.pyc',
    'sfc_nested': 'foo/bar/baz/qux.py',
    'sfc_cwd': 'foo.py',
    'sfc_optimized': 'foo.py',
    'sfc_absolute': '/a/foo.py',
    'sfc_other_tag': 'foo.py',
    'sfc_path_like': 'foo/qux.py',
    'sfc_bad_path': "ValueError: __pycache__ not bottom-level directory in '/foo/bar/bazqux.pyc'",
    'sfc_no_slash': "ValueError: __pycache__ not bottom-level directory in 'foo.cpython-32.pyc'",
    'sfc_too_few_dots': "ValueError: expected only 2 or 3 dots in 'foo.pyc'",
    'sfc_too_many_dots': "ValueError: expected only 2 or 3 dots in 'foo.cpython-32.opt-1.foo.pyc'",
    'sfc_not_opt': "ValueError: optimization portion of filename does not start with 'opt-'",
    'sfc_no_pycache': "ValueError: __pycache__ not bottom-level directory in '/foo/bar/foo.cpython-32.foo.pyc'",
    'sfc_missing_optimization': "ValueError: optimization level 'opt-' is not an alphanumeric value",
    'sfc_no_cache_tag': 'NotImplementedError: sys.implementation.cache_tag is None',
    'sfc_inside_prefix': '/foo/bar/qux.py',
    'sfc_inside_prefix_trailing_slash': '/foo/qux.py',
    'sfc_outside_prefix': 'foo/bar/qux.py',
    'sfc_prefix_is_not_a_dir_prefix': "ValueError: __pycache__ not bottom-level directory in '/pycache-root/bytecode/foo/qux.<tag>.pyc'",
    'round_trip': (True, True, True, True),
    'decode_utf8': 's = "\xfc"',
    'decode_cookie': '# coding=latin-1\ns = "\xfc"',
    'decode_universal_newlines': 'a = 1\nb = 2\nc = 3\n',
    'decode_trailing_cr': 'a = 1',
    'decode_bom': 'a = 1\n',
    'decode_bad_cookie': 'SyntaxError: unknown encoding: no-such-codec',
    'decode_invalid_utf8': 'SyntaxError: invalid or missing encoding declaration',
    'resolve_absolute': 'bacon',
    'resolve_absolute_in_package': 'bacon',
    'resolve_no_package': "ImportError: no package specified for '.bacon' (required for relative module names)",
    'resolve_none_package': "ImportError: no package specified for '.bacon' (required for relative module names)",
    'resolve_in_package': 'spam.eggs.bacon',
    'resolve_parent': 'spam.bacon',
    'resolve_dots_only': 'spam.eggs',
    'resolve_two_dots_only': 'spam',
    'resolve_escape': 'ImportError: attempted relative import beyond top-level package',
    'prefix_restored': None,
    'cache_tag_restored': True,
}


def _untag(value):
    if isinstance(value, str):
        return value.replace(TAG, '<tag>')
    if isinstance(value, tuple):
        return tuple(_untag(v) for v in value)
    return value


def _tagged(text):
    return text.replace('<tag>', TAG)


def _raised(fn, *args, **kwargs):
    try:
        fn(*args, **kwargs)
    except Exception as exc:
        return _untag('%s: %s' % (type(exc).__name__, exc))
    return 'no exception'


class _Prefix:
    """sys.pycache_prefix set for the duration, as test.support's helper."""

    def __init__(self, prefix):
        self.prefix = prefix

    def __enter__(self):
        self.saved = sys.pycache_prefix
        sys.pycache_prefix = self.prefix

    def __exit__(self, *exc):
        sys.pycache_prefix = self.saved


class _NoCacheTag:
    def __enter__(self):
        sys.implementation.cache_tag = None

    def __exit__(self, *exc):
        sys.implementation.cache_tag = TAG


def _cfs(path, *args, **kwargs):
    with _Prefix(None):
        return _untag(util.cache_from_source(path, *args, **kwargs))


def _sfc(path):
    with _Prefix(None):
        return util.source_from_cache(_tagged(path))


def _debug_override_paths():
    with warnings.catch_warnings():
        warnings.simplefilter('ignore')
        return (_cfs('a/b.py', False), _cfs('a/b.py', True),
                _cfs('a/b.py', []), _cfs('a/b.py', [17]))


def _debug_override_warns():
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        _cfs('a/b.py', True)
    return [(w.category.__name__, str(w.message)) for w in caught]


def _debug_override_as_error():
    with warnings.catch_warnings():
        warnings.simplefilter('error')
        return _raised(_cfs, 'a/b.py', False)


def _debug_override_and_optimization():
    with warnings.catch_warnings():
        warnings.simplefilter('ignore')
        return _raised(_cfs, 'foo.py', False, optimization='')


def _debug_override_truth_raises():
    class Bearish:
        def __bool__(self):
            raise RuntimeError('no truth')
    with warnings.catch_warnings():
        warnings.simplefilter('ignore')
        return _raised(_cfs, '/foo/bar/baz.py', Bearish())


def _no_cache_tag(fn, path):
    with _NoCacheTag():
        return _raised(fn, path)


def _with_prefix(prefix, path, **kwargs):
    with _Prefix(prefix):
        return _untag(util.cache_from_source(path, **kwargs))


def _relative_source_with_prefix(path):
    with _Prefix('/pycache-root/bytecode'):
        got = util.cache_from_source(path, optimization='')
    return _untag(got).replace(os.getcwd(), '<cwd>')


def _root_cwd_with_prefix():
    saved = os.getcwd()
    os.chdir('/')
    try:
        return _with_prefix('/pycache-root/bytecode', 'qux.py')
    finally:
        os.chdir(saved)


def _source_with_prefix(prefix, path):
    with _Prefix(prefix):
        return util.source_from_cache(_tagged(path))


def _round_trip():
    out = []
    for path in ('qux.py', 'a/qux.py', '/a/b/qux.py', 'a.b/qux.py'):
        out.append(util.source_from_cache(
            util.cache_from_source(path, optimization='')) == path)
    return tuple(out)


SNOWMAN = chr(0x2603)

CHECKS = [
    ('cfs_nested', lambda: _cfs('foo/bar/baz/qux.py', optimization='')),
    ('cfs_cwd', lambda: _cfs('foo.py', optimization='')),
    ('cfs_default_optimization', lambda: _cfs('foo.py')),
    ('cfs_root_file', lambda: _cfs('/foo.py', optimization='')),
    ('cfs_dotted_dir_no_dot_file',
     lambda: _cfs('foo.bar/file', optimization='')),
    ('cfs_leading_dot_file', lambda: _cfs('a/.hidden', optimization='')),
    ('cfs_two_dots', lambda: _cfs('a/b.c.py', optimization='')),
    ('cfs_trailing_slash', lambda: _cfs('a/b/', optimization='')),
    ('cfs_double_slash', lambda: _cfs('a//b.py', optimization='')),
    ('cfs_optimization_int', lambda: _cfs('foo.py', optimization=42)),
    ('cfs_optimization_alnum', lambda: _cfs('foo.py', optimization='aZ9')),
    ('cfs_optimization_bad',
     lambda: _raised(_cfs, 'foo.py', optimization='path/is/bad')),
    ('cfs_optimization_negative',
     lambda: _raised(_cfs, 'foo.py', optimization=-1)),
    ('cfs_path_like',
     lambda: _cfs(pathlib.PurePath('foo', 'bar', 'qux.py'), optimization='')),
    ('cfs_not_a_path', lambda: _raised(_cfs, 42)),
    ('cfs_debug_override_paths', _debug_override_paths),
    ('cfs_debug_override_warns', _debug_override_warns),
    ('cfs_debug_override_as_error', _debug_override_as_error),
    ('cfs_debug_override_and_optimization', _debug_override_and_optimization),
    ('cfs_debug_override_truth_raises', _debug_override_truth_raises),
    ('cfs_no_cache_tag', lambda: _no_cache_tag(util.cache_from_source, 'x.py')),
    ('cfs_prefix',
     lambda: _with_prefix('/pycache-root/bytecode', '/foo/bar/baz/qux.py',
                          optimization='')),
    ('cfs_prefix_non_ascii',
     lambda: _with_prefix('/pycache-root/' + SNOWMAN, '/foo/qux.py', optimization='')
     == '/pycache-root/' + SNOWMAN + '/foo/qux.<tag>.pyc'),
    ('cfs_prefix_trailing_slash',
     lambda: _with_prefix('/pycache-root/trailing/', '/foo/qux.py', optimization='')),
    ('cfs_prefix_relative_source',
     lambda: _relative_source_with_prefix('foo/bar/qux.py')),
    ('cfs_prefix_dot_slash_source',
     lambda: _relative_source_with_prefix('./qux.py')),
    ('cfs_prefix_cwd_source', lambda: _relative_source_with_prefix('qux.py')),
    ('cfs_prefix_root_cwd', _root_cwd_with_prefix),
    ('cfs_prefix_optimized',
     lambda: _with_prefix('/pycache-root/bytecode', '/foo/qux.py', optimization=2)),
    ('sfc_nested', lambda: _sfc('foo/bar/baz/__pycache__/qux.<tag>.pyc')),
    ('sfc_cwd', lambda: _sfc('__pycache__/foo.<tag>.pyc')),
    ('sfc_optimized', lambda: _sfc('__pycache__/foo.<tag>.opt-1.pyc')),
    ('sfc_absolute', lambda: _sfc('/a/__pycache__/foo.<tag>.pyc')),
    ('sfc_other_tag', lambda: _sfc('__pycache__/foo.cpython-32.pyc')),
    ('sfc_path_like',
     lambda: util.source_from_cache(
         pathlib.PurePath('foo', '__pycache__', 'qux.' + TAG + '.pyc'))),
    ('sfc_bad_path', lambda: _raised(_sfc, '/foo/bar/bazqux.pyc')),
    ('sfc_no_slash', lambda: _raised(_sfc, 'foo.cpython-32.pyc')),
    ('sfc_too_few_dots', lambda: _raised(_sfc, '__pycache__/foo.pyc')),
    ('sfc_too_many_dots',
     lambda: _raised(_sfc, '__pycache__/foo.cpython-32.opt-1.foo.pyc')),
    ('sfc_not_opt', lambda: _raised(_sfc, '__pycache__/foo.cpython-32.foo.pyc')),
    ('sfc_no_pycache',
     lambda: _raised(_sfc, '/foo/bar/foo.cpython-32.foo.pyc')),
    ('sfc_missing_optimization',
     lambda: _raised(_sfc, '__pycache__/foo.<tag>.opt-.pyc')),
    ('sfc_no_cache_tag',
     lambda: _no_cache_tag(util.source_from_cache, 'a/__pycache__/w.pyc')),
    ('sfc_inside_prefix',
     lambda: _source_with_prefix('/pycache-root/bytecode',
                                 '/pycache-root/bytecode/foo/bar/qux.<tag>.pyc')),
    ('sfc_inside_prefix_trailing_slash',
     lambda: _source_with_prefix('/pycache-root/bytecode/',
                                 '/pycache-root/bytecode/foo/qux.<tag>.pyc')),
    ('sfc_outside_prefix',
     lambda: _source_with_prefix('/pycache-root/bytecode',
                                 'foo/bar/__pycache__/qux.<tag>.pyc')),
    ('sfc_prefix_is_not_a_dir_prefix',
     lambda: _raised(_source_with_prefix, '/pycache-root/byte',
                     '/pycache-root/bytecode/foo/qux.<tag>.pyc')),
    ('round_trip', _round_trip),
    ('decode_utf8', lambda: util.decode_source('s = "\xfc"'.encode('utf-8'))),
    ('decode_cookie',
     lambda: util.decode_source('# coding=latin-1\ns = "\xfc"'.encode('latin-1'))),
    ('decode_universal_newlines',
     lambda: util.decode_source(b'a = 1\r\nb = 2\rc = 3\n')),
    ('decode_trailing_cr', lambda: util.decode_source(b'a = 1\r')),
    ('decode_bom', lambda: util.decode_source(b'\xef\xbb\xbfa = 1\n')),
    ('decode_bad_cookie',
     lambda: _raised(util.decode_source, b'# coding=no-such-codec\n')),
    ('decode_invalid_utf8', lambda: _raised(util.decode_source, b'a = "\xff"\n')),
    ('resolve_absolute', lambda: util.resolve_name('bacon', None)),
    ('resolve_absolute_in_package', lambda: util.resolve_name('bacon', 'spam')),
    ('resolve_no_package', lambda: _raised(util.resolve_name, '.bacon', '')),
    ('resolve_none_package', lambda: _raised(util.resolve_name, '.bacon', None)),
    ('resolve_in_package', lambda: util.resolve_name('.bacon', 'spam.eggs')),
    ('resolve_parent', lambda: util.resolve_name('..bacon', 'spam.eggs')),
    ('resolve_dots_only', lambda: util.resolve_name('.', 'spam.eggs')),
    ('resolve_two_dots_only', lambda: util.resolve_name('..', 'spam.eggs')),
    ('resolve_escape', lambda: _raised(util.resolve_name, '..bacon', 'spam')),
    ('prefix_restored', lambda: sys.pycache_prefix),
    ('cache_tag_restored', lambda: sys.implementation.cache_tag == TAG),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = check()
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

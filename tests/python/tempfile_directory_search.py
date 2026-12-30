# Regression fixture: tempfile is CPython's module, so it looks for its
# directory (#3596).
#
# Grail had a small replacement whose gettempdir() answered '/tmp' whatever
# $TMPDIR said, so mkdtemp(), mkstemp() and TemporaryDirectory() ignored it,
# and tempfile.tempdir did nothing.
#
# Every check runs in a directory of its own, and puts the environment and
# tempfile.tempdir back.
#
#     python3.14 tests/python/tempfile_directory_search.py

import os
import sys
import tempfile

_ENV = ('TMPDIR', 'TEMP', 'TMP')


def _searching(work, **env):
    """Run work() with only these of the three variables set, and with the
    directory not yet chosen."""
    saved = {k: os.environ.pop(k, None) for k in _ENV}
    had = getattr(tempfile, 'tempdir', None)
    os.environ.update(env)
    tempfile.tempdir = None
    try:
        return work()
    finally:
        tempfile.tempdir = had
        for k, v in saved.items():
            os.environ.pop(k, None)
            if v is not None:
                os.environ[k] = v


def _in_scratch(check):
    """check(root), where root is a new directory that is removed after."""
    root = os.path.realpath(tempfile.mkdtemp())
    try:
        return check(root)
    finally:
        for base, dirs, files in os.walk(root, topdown=False):
            for name in files:
                os.unlink(os.path.join(base, name))
            for name in dirs:
                os.rmdir(os.path.join(base, name))
        os.rmdir(root)


def _sub(root, name):
    path = os.path.join(root, name)
    os.mkdir(path)
    return path


def _env_order(root):
    a, b, c = _sub(root, 'a'), _sub(root, 'b'), _sub(root, 'c')
    get = lambda: os.path.basename(tempfile.gettempdir())
    return (_searching(get, TMPDIR=a, TEMP=b, TMP=c),
            _searching(get, TEMP=b, TMP=c),
            _searching(get, TMP=c))


def _unusable_is_skipped(root):
    b = _sub(root, 'b')
    missing = os.path.join(root, 'missing')
    return os.path.basename(_searching(tempfile.gettempdir, TMPDIR=missing, TEMP=b))


def _search_leaves_nothing(root):
    _searching(tempfile.gettempdir, TMPDIR=root)
    return os.listdir(root)


def _chosen_once(root):
    a, b = _sub(root, 'a'), _sub(root, 'b')

    def work():
        first = tempfile.gettempdir()
        os.environ['TMPDIR'] = b
        return tempfile.gettempdir() == first == a
    return _searching(work, TMPDIR=a)


def _made_in(root, make):
    def work():
        path = make()
        try:
            return os.path.dirname(path) == root
        finally:
            os.rmdir(path) if os.path.isdir(path) else os.unlink(path)
    return _searching(work, TMPDIR=root)


def _mkstemp():
    fd, path = tempfile.mkstemp()
    os.close(fd)
    return path


def _named():
    with tempfile.NamedTemporaryFile(delete=False) as f:
        return f.name


def _temporary_directory(root):
    def work():
        with tempfile.TemporaryDirectory() as d:
            os.mkdir(os.path.join(d, 'x'))
            inside = os.path.dirname(d) == root
        return inside, os.path.exists(d)
    return _searching(work, TMPDIR=root)


def _tempdir_wins(root):
    a, b = _sub(root, 'a'), _sub(root, 'b')

    def work():
        tempfile.tempdir = b
        path = tempfile.mkdtemp()
        os.rmdir(path)
        return tempfile.gettempdir() == b, os.path.dirname(path) == b
    return _searching(work, TMPDIR=a)


def _bytes_names(root):
    path = tempfile.mkdtemp(suffix=b'.d', prefix=b'p', dir=os.fsencode(root))
    os.rmdir(path)
    return type(path).__name__, os.path.basename(path)[:1], path[-2:]


def _name_shape(root):
    path = tempfile.mkdtemp(dir=root)
    os.rmdir(path)
    name = os.path.basename(path)
    return name.startswith('tmp'), len(name)


def _file_mode(root):
    fd, path = tempfile.mkstemp(dir=root)
    os.close(fd)
    return oct(os.stat(path).st_mode & 0o777)


def _no_directory(root):
    missing = os.path.join(root, 'missing')
    return tempfile.mkdtemp(dir=missing)


def _delete_on_close(root):
    with tempfile.NamedTemporaryFile(dir=root, delete_on_close=False) as f:
        f.write(b'x')
        f.close()
        kept = os.path.exists(f.name)
    return kept, os.path.exists(f.name)


def _spooled(root):
    with tempfile.SpooledTemporaryFile(max_size=4, dir=root) as f:
        f.write(b'abc')
        before = f._rolled
        f.write(b'def')
        f.seek(0)
        return before, f._rolled, f.read()


CHECKS = {
    'TMPDIR, then TEMP, then TMP': lambda: _in_scratch(_env_order),
    'an unusable TMPDIR is skipped': lambda: _in_scratch(_unusable_is_skipped),
    'the search leaves no file': lambda: _in_scratch(_search_leaves_nothing),
    'the directory is chosen once': lambda: _in_scratch(_chosen_once),
    'mkdtemp': lambda: _in_scratch(lambda r: _made_in(r, tempfile.mkdtemp)),
    'mkstemp': lambda: _in_scratch(lambda r: _made_in(r, _mkstemp)),
    'NamedTemporaryFile': lambda: _in_scratch(lambda r: _made_in(r, _named)),
    'TemporaryDirectory': lambda: _in_scratch(_temporary_directory),
    'tempdir wins over TMPDIR': lambda: _in_scratch(_tempdir_wins),
    'gettempdirb': lambda: tempfile.gettempdirb() == os.fsencode(tempfile.gettempdir()),
    'gettempprefixb': lambda: tempfile.gettempprefixb(),
    'bytes names': lambda: _in_scratch(_bytes_names),
    'str and bytes mixed': lambda: tempfile.mkdtemp(suffix=b'x', prefix='y'),
    'shape of a name': lambda: _in_scratch(_name_shape),
    'mode of a file': lambda: _in_scratch(_file_mode),
    'a missing dir': lambda: _in_scratch(_no_directory),
    'delete_on_close=False': lambda: _in_scratch(_delete_on_close),
    'SpooledTemporaryFile': lambda: _in_scratch(_spooled),
    '__all__': lambda: [n for n in tempfile.__all__ if not hasattr(tempfile, n)],
    'TMP_MAX': lambda: tempfile.TMP_MAX,
}


def _value(check):
    try:
        return check()
    except Exception as e:
        return type(e).__name__


ACTUAL = {name: _value(check) for name, check in CHECKS.items()}

EXPECTED = {'TMPDIR, then TEMP, then TMP': ('a', 'b', 'c'),
            'an unusable TMPDIR is skipped': 'b',
            'the search leaves no file': [],
            'the directory is chosen once': True,
            'mkdtemp': True,
            'mkstemp': True,
            'NamedTemporaryFile': True,
            'TemporaryDirectory': (True, False),
            'tempdir wins over TMPDIR': (True, True),
            'gettempdirb': True,
            'gettempprefixb': b'tmp',
            'bytes names': ('bytes', b'p', b'.d'),
            'str and bytes mixed': 'TypeError',
            'shape of a name': (True, 11),
            'mode of a file': '0o600',
            'a missing dir': 'FileNotFoundError',
            'delete_on_close=False': (True, False),
            'SpooledTemporaryFile': (False, True, b'abcdef'),
            '__all__': [],
            'TMP_MAX': 20}

RESULTS = {}
for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + ascii(_got) + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            print('OK' if got is True else 'FAIL', name, '' if got is True else got)

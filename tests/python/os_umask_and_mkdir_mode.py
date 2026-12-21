"""os.umask exists (#2903), and os.mkdir's default mode is 0o777 (#2913).

os.umask(mask) sets the process's file-mode creation mask and answers the
previous one; Grail had none, so CPython's test_pathlib could not run the
tests it brackets with ``old_mask = os.umask(0)''.  os.mkdir(path) made its
directory with GemStone's default mode, 0o770, where CPython's is 0o777, so
under the usual umask of 022 a directory was 0o750 rather than 0o755, and
os.makedirs, which makes each component that way, did the same.  And
pathlib.Path.touch(mode) was a Grail adaptation from before os.open: it made
the file with open() and then chmod'ed it, which dropped execute bits.

Each check sets a mask, makes files and directories every way the standard
library does, and reads their modes back; the mask the run started with is
restored afterwards.  Only masks within 0o777 are used: what the kernel
keeps of a wider one differs between Darwin (0o7777) and Linux (0o777).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit''), not written by hand.
"""

import os
import pathlib
import shutil
import stat
import sys
import tempfile

EXPECTED = {
    'set_and_restore': '[18, 63, 23, 0]',
    'accepts_bool': '18',
    'accepts_index': '18',
    'refuses_str': "raised TypeError: 'str' object cannot be interpreted as an integer",
    'refuses_float': "raised TypeError: 'float' object cannot be interpreted as an integer",
    'refuses_2_40': 'raised OverflowError: Python int too large to convert to C int',
    'refuses_2_31': 'raised OverflowError: Python int too large to convert to C int',
    'refuses_below_int_min': 'raised OverflowError: Python int too large to convert to C int',
    'modes_under_022': "{'open_w': '0o644', 'os_open_0640': '0o640', 'mkdir': '0o755', 'mkdir_0751': '0o751', 'makedirs': ['0o755', '0o755'], 'path_mkdir': '0o755', 'path_touch': '0o644', 'path_touch_0751': '0o751', 'path_touch_existing': '0o600', 'path_touch_exclusive': 'FileExistsError'}",
    'modes_under_077': "{'open_w': '0o600', 'os_open_0640': '0o600', 'mkdir': '0o700', 'mkdir_0751': '0o700', 'makedirs': ['0o700', '0o700'], 'path_mkdir': '0o700', 'path_touch': '0o600', 'path_touch_0751': '0o700', 'path_touch_existing': '0o600', 'path_touch_exclusive': 'FileExistsError'}",
    'modes_under_027': "{'open_w': '0o640', 'os_open_0640': '0o640', 'mkdir': '0o750', 'mkdir_0751': '0o750', 'makedirs': ['0o750', '0o750'], 'path_mkdir': '0o750', 'path_touch': '0o640', 'path_touch_0751': '0o750', 'path_touch_existing': '0o600', 'path_touch_exclusive': 'FileExistsError'}",
    'modes_under_0': "{'open_w': '0o666', 'os_open_0640': '0o640', 'mkdir': '0o777', 'mkdir_0751': '0o751', 'makedirs': ['0o777', '0o777'], 'path_mkdir': '0o777', 'path_touch': '0o666', 'path_touch_0751': '0o751', 'path_touch_existing': '0o600', 'path_touch_exclusive': 'FileExistsError'}",
}


def _mode(path):
    return oct(stat.S_IMODE(os.stat(path).st_mode))


def _with_mask(mask, func):
    old = os.umask(mask)
    root = tempfile.mkdtemp()
    try:
        return func(root)
    finally:
        os.umask(old)
        for dirpath, dirnames, filenames in os.walk(root):
            for name in dirnames:
                os.chmod(os.path.join(dirpath, name), 0o700)
        shutil.rmtree(root)


def _made(root):
    out = {}
    p = os.path.join(root, 'open_w')
    with open(p, 'w'):
        pass
    out['open_w'] = _mode(p)
    p = os.path.join(root, 'os_open')
    os.close(os.open(p, os.O_WRONLY | os.O_CREAT, 0o640))
    out['os_open_0640'] = _mode(p)
    p = os.path.join(root, 'mkdir')
    os.mkdir(p)
    out['mkdir'] = _mode(p)
    p = os.path.join(root, 'mkdir_0751')
    os.mkdir(p, 0o751)
    out['mkdir_0751'] = _mode(p)
    p = os.path.join(root, 'a', 'b', 'c')
    os.makedirs(p)
    out['makedirs'] = [_mode(os.path.join(root, 'a')), _mode(p)]
    p = pathlib.Path(root, 'path_mkdir')
    p.mkdir()
    out['path_mkdir'] = _mode(p)
    p = pathlib.Path(root, 'path_touch')
    p.touch()
    out['path_touch'] = _mode(p)
    p = pathlib.Path(root, 'path_touch_0751')
    p.touch(mode=0o751)
    out['path_touch_0751'] = _mode(p)
    p.chmod(0o600)
    p.touch(mode=0o777)
    out['path_touch_existing'] = _mode(p)
    try:
        p.touch(exist_ok=False)
        out['path_touch_exclusive'] = 'created'
    except FileExistsError:
        out['path_touch_exclusive'] = 'FileExistsError'
    return out


def _set_and_restore():
    old = os.umask(0o22)
    try:
        return [os.umask(0o77), os.umask(0o27), os.umask(0), os.umask(0o22)]
    finally:
        os.umask(old)


def _argument(value):
    old = os.umask(0o22)
    try:
        return os.umask(value)
    finally:
        os.umask(old)


CHECKS = [
    ('set_and_restore', _set_and_restore),
    ('accepts_bool', lambda: _argument(True)),
    ('accepts_index', lambda: _argument(type('I', (), {'__index__': lambda self: 0o77})())),
    ('refuses_str', lambda: _argument('x')),
    ('refuses_float', lambda: _argument(2.5)),
    ('refuses_2_40', lambda: _argument(2 ** 40)),
    ('refuses_2_31', lambda: _argument(2 ** 31)),
    ('refuses_below_int_min', lambda: _argument(-2 ** 31 - 1)),
    ('modes_under_022', lambda: _with_mask(0o22, _made)),
    ('modes_under_077', lambda: _with_mask(0o77, _made)),
    ('modes_under_027', lambda: _with_mask(0o27, _made)),
    ('modes_under_0', lambda: _with_mask(0, _made)),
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

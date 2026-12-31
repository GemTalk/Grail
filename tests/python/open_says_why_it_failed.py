"""open() names the reason a file that exists cannot be opened (#3749).

It raised an OSError with no errno, strerror or filename, so ``except
PermissionError`` did not catch it.  A superuser may open any of these.
"""

import os
import shutil
import stat
import sys
import tempfile

MAC = sys.platform == 'darwin'
ROOT = os.geteuid() == 0
HERE = os.getcwd()
TOP = os.path.realpath(tempfile.mkdtemp())
os.chdir(TOP)


def attempt(name, mode):
    try:
        with open(name, mode):
            return 'opened'
    except OSError as e:
        return type(e).__name__, e.errno, e.strerror, e.filename


def make(name, mode):
    with open(name, 'w') as f:
        f.write('text')
    os.chmod(name, mode)


r = {}
make('readonly', 0o444)
make('closed', 0)
os.mkdir('dir')
for mode in ('w', 'wb', 'w+', 'wb+', 'a', 'a+b', 'r+', 'rb+', 'r', 'rb', 'x'):
    r['readonly ' + mode] = attempt('readonly', mode)
    r['closed ' + mode] = attempt('closed', mode)
r['bytes'] = attempt(b'readonly', 'w')
r['absent'] = attempt('none', 'r')
r['a directory'] = attempt('dir', 'w')
r['the file is as it was'] = ROOT or open('readonly').read() == 'text'
if MAC:
    make('immutable', 0o644)
    os.chflags('immutable', stat.UF_IMMUTABLE)
    r['immutable'] = [attempt('immutable', mode) for mode in ('w', 'a', 'r+', 'r')]
    os.chflags('immutable', 0)
else:
    r['immutable'] = 'macOS only'
os.chdir(HERE)
shutil.rmtree(TOP)


def denied(name, number=13, text='Permission denied'):
    return 'opened' if ROOT and number == 13 else ('PermissionError', number, text, name)


EXPECTED = {
    'bytes': denied(b'readonly'),
    'absent': ('FileNotFoundError', 2, 'No such file or directory', 'none'),
    'a directory': ('IsADirectoryError', 21, 'Is a directory', 'dir'),
    'the file is as it was': True,
}
for mode in ('w', 'wb', 'w+', 'wb+', 'a', 'a+b', 'r+', 'rb+'):
    EXPECTED['readonly ' + mode] = denied('readonly')
    EXPECTED['closed ' + mode] = denied('closed')
for mode in ('r', 'rb'):
    EXPECTED['readonly ' + mode] = 'opened'
    EXPECTED['closed ' + mode] = denied('closed')
for name in ('readonly', 'closed'):
    EXPECTED[name + ' x'] = 'FileExistsError', 17, 'File exists', name
if MAC:
    EXPECTED['immutable'] = [denied('immutable', 1, 'Operation not permitted')] * 3 + ['opened']
else:
    EXPECTED['immutable'] = 'macOS only'


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

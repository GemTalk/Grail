"""Differences CPython's test_os and test_posix found in os (#3615)."""

import os
import pickle
import shutil
import tempfile
import warnings

HERE = os.getcwd()
TOP = os.path.realpath(tempfile.mkdtemp())
os.chdir(TOP)


def t(f, *args, **kwargs):
    """What a call answers, or how it fails."""
    with warnings.catch_warnings():
        warnings.simplefilter('error', RuntimeWarning)
        try:
            return f(*args, **kwargs)
        except Exception as e:
            return '%s: %s' % (type(e).__name__, e)


with open('f', 'w') as f:
    f.write('x')
os.mkdir('sub')
os.symlink('f', 'link')
os.symlink('sub', 'dirlink')
os.symlink('none', 'dangling')

r = {}
r['walk by keyword'] = [(a, sorted(b), sorted(c)) for a, b, c in os.walk(top='.', topdown=True)]
r['walk nothing'] = t(lambda: list(os.walk()))
r['an empty path'] = [t(f, p) for f in (os.scandir, os.listdir) for p in ('', b'')]
r['a file'] = [t(f, 'f') for f in (os.scandir, os.listdir)]
r['no entry of your own'] = t(os.DirEntry), t(type(os.scandir('.')))
r['no pickling'] = t(pickle.dumps, next(os.scandir('.'))), t(pickle.dumps, os.scandir('.'))


class Path:
    def __fspath__(self):
        return 'f'


class NoLonger(Path):
    __fspath__ = None


class Never:
    __fspath__ = None


class Again(NoLonger):
    def __fspath__(self):
        return 'f'


class Number:
    def __fspath__(self):
        return 5


class Assigned(NoLonger):
    pass


Assigned.__fspath__ = lambda self: 'f'
for c in Path, NoLonger, Never, Again, Number, Assigned:
    r['fspath of ' + c.__name__] = (
        t(os.fspath, c()), isinstance(c(), os.PathLike), t(lambda: open(c()).read()),
        t(lambda: os.stat(c()).st_size), t(os.path.join, c(), 'a'),
        t(lambda: os.close(os.open(c(), os.O_RDONLY))))
r['open a bool'] = t(open, True), t(open, False), t(os.fdopen, True)
r['open a number that is none'] = t(open, -5), t(open, 2 ** 40)

for name in ('no such name',):
    for f in (os.environ.__getitem__, os.environ.__delitem__, os.environ.pop):
        try:
            f(name)
        except KeyError as e:
            r['environ ' + f.__name__] = e.args[0] is name, e.__suppress_context__, e.__cause__

entries = {e.name: e for e in os.scandir('.')}
inodes = {name: os.lstat(name).st_ino for name in entries}
r['inode'] = {name: e.inode() == inodes[name] for name, e in entries.items()}


def kinds(entry):
    return (t(entry.is_dir), t(entry.is_file), t(entry.is_symlink),
            t(entry.is_dir, follow_symlinks=False), t(entry.is_file, follow_symlinks=False))


for name in sorted(entries):
    r['kind of ' + name] = kinds(entries[name])
r['bytes'] = sorted((e.name, e.path) for e in os.scandir(b'.'))
os.unlink('f')
os.unlink('link')
os.rmdir('sub')
# The listing said what each was, so only a link that is followed is asked about.
for name in ('f', 'link', 'sub', 'dirlink'):
    r['gone ' + name] = kinds(entries[name]), t(entries[name].inode) == inodes[name]
r['stat of one gone'] = t(entries['f'].stat)
os.chdir(HERE)
shutil.rmtree(TOP)

EXPECTED = {
    'walk by keyword': [('.', ['dirlink', 'sub'], ['dangling', 'f', 'link']), ('./sub', [], [])],
    'walk nothing': "TypeError: walk() missing 1 required positional argument: 'top'",
    'an empty path': ["FileNotFoundError: [Errno 2] No such file or directory: ''", "FileNotFoundError: [Errno 2] No such file or directory: b''", "FileNotFoundError: [Errno 2] No such file or directory: ''", "FileNotFoundError: [Errno 2] No such file or directory: b''"],
    'a file': ["NotADirectoryError: [Errno 20] Not a directory: 'f'", "NotADirectoryError: [Errno 20] Not a directory: 'f'"],
    'no entry of your own': ("TypeError: cannot create 'posix.DirEntry' instances", "TypeError: cannot create 'posix.ScandirIterator' instances"),
    'no pickling': ("TypeError: cannot pickle 'posix.DirEntry' object", "TypeError: cannot pickle 'posix.ScandirIterator' object"),
    'fspath of Path': ('f', True, 'x', 1, 'f/a', None),
    'fspath of NoLonger': ('TypeError: expected str, bytes or os.PathLike object, not NoLonger', False, 'TypeError: expected str, bytes or os.PathLike object, not NoLonger', 'TypeError: stat: path should be string, bytes, os.PathLike or integer, not NoLonger', 'TypeError: expected str, bytes or os.PathLike object, not NoLonger', 'TypeError: open: path should be string, bytes or os.PathLike, not NoLonger'),
    'fspath of Never': ('TypeError: expected str, bytes or os.PathLike object, not Never', False, 'TypeError: expected str, bytes or os.PathLike object, not Never', 'TypeError: stat: path should be string, bytes, os.PathLike or integer, not Never', 'TypeError: expected str, bytes or os.PathLike object, not Never', 'TypeError: open: path should be string, bytes or os.PathLike, not Never'),
    'fspath of Again': ('f', True, 'x', 1, 'f/a', None),
    'fspath of Number': ('TypeError: expected Number.__fspath__() to return str or bytes, not int', True, 'TypeError: expected Number.__fspath__() to return str or bytes, not int', 'TypeError: expected Number.__fspath__() to return str or bytes, not int', 'TypeError: expected Number.__fspath__() to return str or bytes, not int', 'TypeError: expected Number.__fspath__() to return str or bytes, not int'),
    'fspath of Assigned': ('f', True, 'x', 1, 'f/a', None),
    'open a bool': ('RuntimeWarning: bool is used as a file descriptor', 'RuntimeWarning: bool is used as a file descriptor', 'RuntimeWarning: bool is used as a file descriptor'),
    'open a number that is none': ('ValueError: negative file descriptor', 'TypeError: expected str, bytes or os.PathLike object, not int'),
    'environ __getitem__': (True, True, None),
    'environ __delitem__': (True, True, None),
    'environ pop': (True, True, None),
    'kind of dangling': (False, False, True, False, False),
    'kind of dirlink': (True, False, True, False, False),
    'kind of f': (False, True, False, False, True),
    'kind of link': (False, True, True, False, False),
    'kind of sub': (True, False, False, True, False),
    'bytes': [(b'dangling', b'./dangling'), (b'dirlink', b'./dirlink'), (b'f', b'./f'), (b'link', b'./link'), (b'sub', b'./sub')],
    'gone f': ((False, True, False, False, True), True),
    'gone link': ((False, True, True, False, False), True),
    'gone sub': ((True, False, False, True, False), True),
    'gone dirlink': ((True, False, True, False, False), True),
    'stat of one gone': "FileNotFoundError: [Errno 2] No such file or directory: './f'",
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

"""os.mkdir, os.makedirs, os.remove, os.rmdir and os.rename act on the path
they are given, even one with a ``$`` or a double quote in it (#2781).

GemStone's server-file primitives run every path through HostExpandFileName,
which replaces ``$NAME`` and ``${NAME}`` with that environment variable (with
nothing when it is unset) and drops every double quote.  So ``a$b`` reached
``a``, and ``"dq".txt`` reached ``dq.txt``.  Grail refused a ``$`` path for
remove, rename and rmdir, but nothing checked for a double quote:
``os.remove('"dq".txt')`` deleted ``dq.txt`` and answered normally, and
``os.rmdir`` did the same to a directory.  ``os.mkdir`` and ``os.makedirs``
made the expanded name.

Each check plants DECOYS at the names the expansion reaches, so a row says
which file was touched.  The files themselves are made with os.open, which
was already open(2) and took the path as written.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import errno
import os
import pathlib
import shutil
import stat
import sys
import tempfile

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def touch(path, content=b''):
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o644)
    try:
        os.write(fd, content)
    finally:
        os.close(fd)


def read(path):
    fd = os.open(path, os.O_RDONLY)
    try:
        return os.read(fd, 100)
    finally:
        os.close(fd)


class Scratch:
    """A fresh directory holding the decoys: the files dq.txt and a, and the
    directories dq.dir and e, which is what "dq".txt, a$b, "dq".dir and e$x
    expand to."""

    def __enter__(self):
        self.root = tempfile.mkdtemp(prefix='grail_expand_')
        touch(self.j('dq.txt'), b'decoy')
        touch(self.j('a'), b'decoy')
        os.mkdir(self.j('dq.dir'))
        os.mkdir(self.j('e'))
        return self

    def __exit__(self, *exc):
        shutil.rmtree(self.root, ignore_errors=True)

    def j(self, *names):
        return os.path.join(self.root, *names)

    def names(self, *sub):
        return sorted(os.listdir(self.j(*sub)))

    def decoys(self):
        """Whether all four decoys are still there, with their contents."""
        return (read(self.j('dq.txt')) == b'decoy' and read(self.j('a')) == b'decoy'
                and os.path.isdir(self.j('dq.dir')) and os.path.isdir(self.j('e')))


def error_of(f):
    """(exception type, errno name, filename is the path, filename2) for a
    call expected to fail."""
    try:
        f()
    except OSError as e:
        return (type(e).__name__, errno.errorcode.get(e.errno),
                os.path.basename(e.filename or ''),
                e.filename2 and os.path.basename(e.filename2))
    return 'no error'


def remove_quoted():
    with Scratch() as s:
        touch(s.j('"dq".txt'), b'mine')
        os.remove(s.j('"dq".txt'))
        return s.names(), s.decoys()


def remove_dollar():
    with Scratch() as s:
        touch(s.j('a$b'), b'mine')
        os.remove(s.j('a$b'))
        return s.names(), s.decoys()


def unlink_quoted_bytes():
    with Scratch() as s:
        touch(s.j('"dq".txt'))
        os.unlink(os.fsencode(s.j('"dq".txt')))
        return s.names(), s.decoys()


def remove_dangling_symlink():
    with Scratch() as s:
        os.symlink(s.j('nowhere'), s.j('"ln"'))
        os.remove(s.j('"ln"'))
        return s.names(), s.decoys()


def remove_missing():
    with Scratch() as s:
        return error_of(lambda: os.remove(s.j('"gone".txt'))), s.decoys()


def rmdir_quoted():
    with Scratch() as s:
        os.mkdir(s.j('"dq".dir'))
        os.rmdir(s.j('"dq".dir'))
        return s.names(), s.decoys()


def rmdir_dollar():
    with Scratch() as s:
        os.mkdir(s.j('e$x'))
        os.rmdir(s.j('e$x'))
        return s.names(), s.decoys()


def rmdir_not_empty():
    with Scratch() as s:
        os.mkdir(s.j('"dq".dir'))
        touch(s.j('"dq".dir', 'inner'))
        return error_of(lambda: os.rmdir(s.j('"dq".dir'))), s.names(), s.decoys()


def mkdir_names():
    with Scratch() as s:
        for name in ('"n".dir', 'n$y', 'x${HOME}y', "'sq'"):
            os.mkdir(s.j(name))
        return s.names(), [os.path.isdir(s.j(n)) for n in ('"n".dir', 'n$y', 'x${HOME}y')]


def mkdir_mode():
    with Scratch() as s:
        os.mkdir(s.j('"m"'), 0o700)
        return oct(stat.S_IMODE(os.stat(s.j('"m"')).st_mode))


def mkdir_existing():
    with Scratch() as s:
        os.mkdir(s.j('"dq".dir'))
        return error_of(lambda: os.mkdir(s.j('"dq".dir'))), s.decoys()


def mkdir_bytes():
    with Scratch() as s:
        os.mkdir(os.fsencode(s.j('"b".dir')))
        found = s.names()
        os.rmdir(os.fsencode(s.j('"b".dir')))
        return found, s.names()


def makedirs_quoted():
    with Scratch() as s:
        os.makedirs(s.j('"m"', 'p$q', 'leaf'))
        return s.names(), s.names('"m"'), s.names('"m"', 'p$q')


def makedirs_exist_ok():
    with Scratch() as s:
        os.makedirs(s.j('"dq".dir', 'sub'))
        os.makedirs(s.j('"dq".dir', 'sub'), exist_ok=True)
        return s.names('"dq".dir'), s.decoys()


def rename_quoted():
    with Scratch() as s:
        touch(s.j('"dq".txt'), b'mine')
        os.rename(s.j('"dq".txt'), s.j('plain.txt'))
        after = s.names()
        os.rename(s.j('plain.txt'), s.j('"dq".txt'))
        return after, s.names(), read(s.j('"dq".txt')), s.decoys()


def replace_onto_dollar():
    with Scratch() as s:
        touch(s.j('a$b'), b'old')
        touch(s.j('src'), b'new')
        os.replace(s.j('src'), s.j('a$b'))
        return s.names(), read(s.j('a$b')), s.decoys()


def rename_missing():
    with Scratch() as s:
        return error_of(lambda: os.rename(s.j('m$x'), s.j('"t"'))), s.decoys()


def rmtree_tree():
    with Scratch() as s:
        os.makedirs(s.j('top', '"dq".dir', 'e$x'))
        touch(s.j('top', '"dq".txt'))
        touch(s.j('top', 'a$b'))
        touch(s.j('top', '"dq".dir', 'e$x', '"f"'))
        touch(s.j('top', 'dq.txt'), b'decoy')
        shutil.rmtree(s.j('top'))
        return s.names(), s.decoys()


def pathlib_ops():
    with Scratch() as s:
        p = pathlib.Path(s.j('"pl".dir'))
        p.mkdir()
        f = p / 'a$b'
        touch(str(f))
        f.rename(p / '"g"')
        inner = sorted(os.listdir(str(p)))
        (p / '"g"').unlink()
        p.rmdir()
        return inner, s.names(), s.decoys()


def plain_names():
    with Scratch() as s:
        os.mkdir(s.j('d1'))
        touch(s.j('d1', 'f'))
        os.rename(s.j('d1', 'f'), s.j('d1', 'g'))
        os.remove(s.j('d1', 'g'))
        os.rmdir(s.j('d1'))
        os.makedirs(s.j('d2', 'd3'))
        return s.names(), s.names('d2'), s.decoys()


r['remove: a quoted name'] = outcome(remove_quoted)
r['remove: a $ name'] = outcome(remove_dollar)
r['unlink: a quoted bytes path'] = outcome(unlink_quoted_bytes)
r['remove: a dangling quoted symlink'] = outcome(remove_dangling_symlink)
r['remove: a missing quoted name'] = outcome(remove_missing)
r['rmdir: a quoted name'] = outcome(rmdir_quoted)
r['rmdir: a $ name'] = outcome(rmdir_dollar)
r['rmdir: a quoted directory that is not empty'] = outcome(rmdir_not_empty)
r['mkdir: quoted, $ and ${HOME} names'] = outcome(mkdir_names)
r['mkdir: the mode is applied'] = outcome(mkdir_mode)
r['mkdir: an existing quoted name'] = outcome(mkdir_existing)
r['mkdir and rmdir: a quoted bytes path'] = outcome(mkdir_bytes)
r['makedirs: through quoted and $ components'] = outcome(makedirs_quoted)
r['makedirs: exist_ok on a quoted directory'] = outcome(makedirs_exist_ok)
r['rename: a quoted name and back'] = outcome(rename_quoted)
r['replace: onto a $ name'] = outcome(replace_onto_dollar)
r['rename: a missing $ source'] = outcome(rename_missing)
r['shutil.rmtree: a tree of quoted and $ names'] = outcome(rmtree_tree)
r['pathlib: mkdir, rename, unlink and rmdir'] = outcome(pathlib_ops)
r['control: plain names'] = outcome(plain_names)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'control: plain names': (['a', 'd2', 'dq.dir', 'dq.txt', 'e'], ['d3'], True),
    'makedirs: exist_ok on a quoted directory': (['sub'], True),
    'makedirs: through quoted and $ components': (['"m"', 'a', 'dq.dir', 'dq.txt', 'e'], ['p$q'], ['leaf']),
    'mkdir and rmdir: a quoted bytes path': (['"b".dir', 'a', 'dq.dir', 'dq.txt', 'e'], ['a', 'dq.dir', 'dq.txt', 'e']),
    'mkdir: an existing quoted name': (('FileExistsError', 'EEXIST', '"dq".dir', None), True),
    'mkdir: quoted, $ and ${HOME} names': (['"n".dir', "'sq'", 'a', 'dq.dir', 'dq.txt', 'e', 'n$y', 'x${HOME}y'], [True, True, True]),
    'mkdir: the mode is applied': '0o700',
    'pathlib: mkdir, rename, unlink and rmdir': (['"g"'], ['a', 'dq.dir', 'dq.txt', 'e'], True),
    'remove: a $ name': (['a', 'dq.dir', 'dq.txt', 'e'], True),
    'remove: a dangling quoted symlink': (['a', 'dq.dir', 'dq.txt', 'e'], True),
    'remove: a missing quoted name': (('FileNotFoundError', 'ENOENT', '"gone".txt', None), True),
    'remove: a quoted name': (['a', 'dq.dir', 'dq.txt', 'e'], True),
    'rename: a missing $ source': (('FileNotFoundError', 'ENOENT', 'm$x', '"t"'), True),
    'rename: a quoted name and back': (['a', 'dq.dir', 'dq.txt', 'e', 'plain.txt'], ['"dq".txt', 'a', 'dq.dir', 'dq.txt', 'e'], b'mine', True),
    'replace: onto a $ name': (['a', 'a$b', 'dq.dir', 'dq.txt', 'e'], b'new', True),
    'rmdir: a $ name': (['a', 'dq.dir', 'dq.txt', 'e'], True),
    'rmdir: a quoted directory that is not empty': (('OSError', 'ENOTEMPTY', '"dq".dir', None), ['"dq".dir', 'a', 'dq.dir', 'dq.txt', 'e'], True),
    'rmdir: a quoted name': (['a', 'dq.dir', 'dq.txt', 'e'], True),
    'shutil.rmtree: a tree of quoted and $ names': (['a', 'dq.dir', 'dq.txt', 'e'], True),
    'unlink: a quoted bytes path': (['a', 'dq.dir', 'dq.txt', 'e'], True),
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

"""The file and descriptor functions of os that Grail did not have (#3615):
link, chown and its kin, fchmod, truncate, mkfifo, mknod, statvfs, closerange,
fchdir, lockf, ttyname, device_encoding, major, minor, makedev and the size of
the terminal.  os.chdir and os.chmod take a descriptor too.
"""

import inspect
import os
import shutil
import stat
import sys
import tempfile

MAC = sys.platform == 'darwin'
HOME = os.getcwd()
UID, GID = os.getuid(), os.getgid()


def t(f, *args, **kwargs):
    """What a call answers, or how it fails."""
    try:
        return f(*args, **kwargs)
    except OSError as e:
        named = [n for n in (e.filename, e.filename2) if n is not None]
        return ' '.join([type(e).__name__, e.strerror] + [str(n) for n in named])
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def links(fd):
    return {
        'link': (t(os.link, 'f', 'g'), os.path.samefile('f', 'g'), os.stat('f').st_nlink),
        'exists': t(os.link, 'f', 'g'),
        'missing': t(os.link, 'nope', 'h'),
        'of a symlink': (t(os.link, 'l', 'to file'), os.path.islink('to file')),
        'the symlink': (t(os.link, 'l', 'to link', follow_symlinks=False),
                        os.path.islink('to link')),
        'keywords': (t(os.link, src=b'f', dst=b'k'), os.path.exists('k')),
        'one argument': t(os.link, 'f'),
        'three': t(os.link, 'f', 'g', 1),
        'twice': t(os.link, 'f', 'g', src='x'),
        'unknown': t(os.link, 'f', 'g', x=1),
        'kind': t(os.link, 1, 'x'),
    }


def owners(fd):
    before = os.stat('f')
    r = {
        'chown': t(os.chown, 'f', UID, GID),
        'as it is': t(os.chown, 'f', -1, -1),
        'fd': t(os.chown, fd, -1, -1),
        'fchown': t(os.fchown, fd, UID, -1),
        'lchown': t(os.lchown, 'dangling', -1, -1),
        'chown nofollow': t(os.chown, 'dangling', -1, -1, follow_symlinks=False),
        'chown follow': t(os.chown, 'dangling', -1, -1),
        'missing': t(os.chown, 'nope', -1, -1),
        'bad fd': t(os.chown, 9999, -1, -1),
        'bad fchown': t(os.fchown, 9999, -1, -1),
        'both': t(os.chown, fd, -1, -1, follow_symlinks=False),
        'low': t(os.chown, 'f', -2, -1),
        'high': t(os.chown, 'f', -1, 2 ** 32),
        'str': t(os.chown, 'f', 'root', -1),
        'two': t(os.chown, 'f', 1),
        'kind': t(os.chown, None, -1, -1),
        'lchown kind': t(os.lchown, fd, -1, -1),
    }
    after = os.stat('f')
    r['same owner'] = (before.st_uid, before.st_gid) == (after.st_uid, after.st_gid)
    return r


def modes(fd):
    mode = lambda name: oct(os.lstat(name).st_mode & 0o777)
    r = {
        'fchmod': (t(os.fchmod, fd, 0o640), mode('f')),
        'chmod fd': (t(os.chmod, fd, 0o604), mode('f')),
        'chmod nofollow': (t(os.chmod, 'f', 0o644, follow_symlinks=False), mode('f')),
        'chmod nofollow missing': t(os.chmod, 'nope', 0o644, follow_symlinks=False),
        'chmod fd nofollow': (t(os.chmod, fd, 0o600, follow_symlinks=False), mode('f')),
        'bad fchmod': t(os.fchmod, 9999, 0o600),
        'bad chmod': t(os.chmod, 9999, 0o600),
        'a file object': t(os.fchmod, 'f', 0),
        'nofollow': t(os.chmod, 'l', 0o700, follow_symlinks=False),
        'the file kept': mode('f'),
        'names': [hasattr(os, n) for n in ('lchmod', 'chflags', 'lchflags')],
    }
    if MAC:
        r['lchmod'] = (t(os.lchmod, 'l', 0o711), mode('l'), mode('f'))
        r['lchmod missing'] = t(os.lchmod, 'nope', 0o600)
        r['chflags'] = (t(os.chflags, 'f', stat.UF_NODUMP), t(os.chflags, 'f', 0),
                        t(os.chflags, 'l', 0, follow_symlinks=False),
                        t(os.lchflags, 'l', 0))
        r['chflags missing'] = t(os.chflags, 'nope', 0)
    else:
        for name in ('lchmod', 'lchmod missing', 'chflags', 'chflags missing'):
            r[name] = 'macOS only'
    return r


def sizes(fd):
    size = lambda: os.stat('f').st_size
    return {
        'truncate': (t(os.truncate, 'f', 4), size()),
        'longer': (t(os.truncate, 'f', 100), size()),
        'fd': (t(os.truncate, fd, 2), size()),
        'keywords': (t(os.truncate, path='f', length=3), size()),
        'missing': t(os.truncate, 'nope', 1),
        'negative': t(os.truncate, 'f', -1),
        'str': t(os.truncate, 'f', 'a'),
        'float': t(os.truncate, 'f', 1.0),
        'big': t(os.truncate, 'f', 2 ** 70),
        'kind': t(os.truncate, None, 1),
        'bad fd': t(os.truncate, 9999, 1),
    }


def fifos(fd):
    kind = lambda name: stat.filemode(os.stat(name).st_mode)
    umask = os.umask(0o022)
    try:
        return {
            'mkfifo': (t(os.mkfifo, 'p'), kind('p')),
            'mode': (t(os.mkfifo, 'q', mode=0o600, dir_fd=None), kind('q')),
            'again': t(os.mkfifo, 'p'),
            'kind': t(os.mkfifo, None),
            'mknod': (t(os.mknod, 'n', stat.S_IFIFO | 0o600), kind('n')),
            'mknod again': t(os.mknod, 'n', stat.S_IFIFO | 0o600),
        }
    finally:
        os.umask(umask)


def filesystems(fd):
    a, b, c = os.statvfs('f'), os.statvfs(fd), os.fstatvfs(fd)
    fixed = lambda s: (s.f_bsize, s.f_frsize, s.f_blocks, s.f_flag, s.f_namemax, s.f_fsid)
    return {
        'one filesystem': fixed(a) == fixed(b) == fixed(c),
        'type': (type(a).__name__, type(a).__module__, len(a), a[0] == a.f_bsize),
        'sane': (a.f_bavail <= a.f_bfree <= a.f_blocks, a.f_ffree <= a.f_files,
                 a.f_frsize >= 512, a.f_namemax),
        'missing': t(os.statvfs, 'nope'),
        'bad fd': t(os.statvfs, 9999),
        'bad fstatvfs': t(os.fstatvfs, 9999),
        'kind': t(os.statvfs, None),
        'made': repr(os.statvfs_result(range(11))),
        'short': t(os.statvfs_result, range(9)),
    }


def directories(fd):
    os.mkdir('d')
    d = os.open('d', os.O_RDONLY)
    try:
        r = {'fchdir': (t(os.fchdir, d), os.path.basename(os.getcwd()))}
        os.chdir('..')
        r['chdir'] = (t(os.chdir, d), os.path.basename(os.getcwd()))
        os.chdir('..')
    finally:
        os.close(d)
    r['a file'] = t(os.fchdir, fd)
    r['closed'] = t(os.fchdir, 9999)
    r['chdir closed'] = t(os.chdir, 9999)
    r['a name'] = t(os.fchdir, 'd')
    r['kind'] = t(os.chdir, None)
    return r


def descriptors(fd):
    copy = os.dup(fd)
    r = {
        'closerange': (t(os.closerange, copy, copy + 1), t(os.fstat, copy)),
        'none open': t(os.closerange, 9000, 9010),
        'empty': (t(os.closerange, fd, fd), os.fstat(fd).st_size == os.stat('f').st_size),
        'str': t(os.closerange, 'a', 1),
        'lock': [t(os.lockf, fd, c, 0) for c in (os.F_LOCK, os.F_TEST, os.F_ULOCK, os.F_TLOCK)],
        'lock closed': t(os.lockf, 9999, os.F_LOCK, 0),
        'lock command': t(os.lockf, fd, 99, 0),
        'sync': t(os.sync),
        'encoding': (t(os.device_encoding, fd), t(os.device_encoding, 9999)),
        'encoding str': t(os.device_encoding, 'a'),
    }
    return r


def terminals(fd):
    r = {
        'ctermid': os.ctermid(),
        'ttyname': t(os.ttyname, fd),
        'ttyname closed': t(os.ttyname, 9999),
        'size': t(os.get_terminal_size, fd),
        'size closed': t(os.get_terminal_size, 9999),
        'made': repr(os.terminal_size((80, 24))),
        'short': t(os.terminal_size, (80,)),
    }
    kept = {n: os.environ.pop(n, None) for n in ('COLUMNS', 'LINES')}
    try:
        os.environ['COLUMNS'] = '77'
        os.environ['LINES'] = '11'
        size = shutil.get_terminal_size()
        r['shutil'] = (repr(size), type(size) is os.terminal_size)
    finally:
        for n, v in kept.items():
            if v is None:
                os.environ.pop(n, None)
            else:
                os.environ[n] = v
    return r


def devices(fd):
    return {
        'major': [os.major(n) for n in (0, 0x1234567, 0x7fffffff, -1)],
        'minor': [os.minor(n) for n in (0, 0x1234567, 0x7fffffff, -1)],
        'makedev': [os.makedev(*n) for n in ((1, 2), (300, 70000), (-1, -1), (255, 7))],
        'back': [(os.major(n), os.minor(n)) for n in [os.makedev(3, 4)]],
        'negative': t(os.major, -2).split(':')[0],
        'big': t(os.major, 2 ** 64),
        'str': t(os.minor, 'a'),
    }


def tables(fd):
    follow = ('chflags', 'chmod') if MAC else ()
    return {
        'fd': [getattr(os, n) in os.supports_fd
               for n in ('chdir', 'chmod', 'chown', 'statvfs', 'truncate')],
        'follow': [getattr(os, n) in os.supports_follow_symlinks
                   for n in ('chown', 'link') + follow],
        'signatures': [str(inspect.signature(getattr(os, n)))
                       for n in ('chown', 'truncate', 'mknod', 'statvfs', 'lockf')],
        'listed': [n for n in ('link', 'chown', 'statvfs', 'terminal_size', 'mknod', 'lockf')
                   if n not in os.__all__],
    }


GROUPS = (links, owners, modes, sizes, fifos, filesystems, directories,
          descriptors, terminals, devices, tables)


def results():
    top = os.path.realpath(tempfile.mkdtemp())
    r = {}
    try:
        for group in GROUPS:
            here = os.path.join(top, group.__name__)
            os.mkdir(here)
            os.chdir(here)
            with open('f', 'w') as f:
                f.write('some text')
            os.symlink('f', 'l')
            os.symlink('nowhere', 'dangling')
            fd = os.open('f', os.O_RDWR)
            try:
                for name, value in group(fd).items():
                    r['%s: %s' % (group.__name__, name)] = value
            finally:
                os.close(fd)
                os.chdir(top)
    finally:
        os.chdir(HOME)
        shutil.rmtree(top)
    return r


r = results()

EXPECTED = {
    'links: link': (None, True, 2),
    'links: exists': 'FileExistsError File exists f g',
    'links: missing': 'FileNotFoundError No such file or directory nope h',
    'links: of a symlink': (None, False),
    'links: the symlink': (None, True),
    'links: keywords': (None, True),
    'links: one argument': "TypeError: link() missing required argument 'dst' (pos 2)",
    'links: three': 'TypeError: link() takes exactly 2 positional arguments (3 given)',
    'links: twice': "TypeError: argument for link() given by name ('src') and position (1)",
    'links: unknown': "TypeError: link() got an unexpected keyword argument 'x'",
    'links: kind': 'TypeError: link: src should be string, bytes or os.PathLike, not int',
    'owners: chown': None,
    'owners: as it is': None,
    'owners: fd': None,
    'owners: fchown': None,
    'owners: lchown': None,
    'owners: chown nofollow': None,
    'owners: chown follow': 'FileNotFoundError No such file or directory dangling',
    'owners: missing': 'FileNotFoundError No such file or directory nope',
    'owners: bad fd': 'OSError Bad file descriptor 9999',
    'owners: bad fchown': 'OSError Bad file descriptor',
    'owners: both': 'ValueError: chown: cannot use fd and follow_symlinks together',
    'owners: low': 'OverflowError: uid is less than minimum',
    'owners: high': 'OverflowError: gid is less than minimum',
    'owners: str': 'TypeError: uid should be integer, not str',
    'owners: two': "TypeError: chown() missing required argument 'gid' (pos 3)",
    'owners: kind': 'TypeError: chown: path should be string, bytes, os.PathLike or integer, not NoneType',
    'owners: lchown kind': 'TypeError: lchown: path should be string, bytes or os.PathLike, not int',
    'owners: same owner': True,
    'modes: fchmod': (None, '0o640'),
    'modes: chmod fd': (None, '0o604'),
    'modes: chmod nofollow': (None, '0o644'),
    'modes: chmod nofollow missing': 'FileNotFoundError No such file or directory nope',
    'modes: chmod fd nofollow': (None, '0o600'),
    'modes: bad fchmod': 'OSError Bad file descriptor',
    'modes: bad chmod': 'OSError Bad file descriptor 9999',
    'modes: a file object': "TypeError: 'str' object cannot be interpreted as an integer",
    'modes: the file kept': '0o600',
    'sizes: truncate': (None, 4),
    'sizes: longer': (None, 100),
    'sizes: fd': (None, 2),
    'sizes: keywords': (None, 3),
    'sizes: missing': 'FileNotFoundError No such file or directory nope',
    'sizes: negative': 'OSError Invalid argument f',
    'sizes: str': "TypeError: 'str' object cannot be interpreted as an integer",
    'sizes: float': "TypeError: 'float' object cannot be interpreted as an integer",
    'sizes: big': 'OverflowError: Python int too large to convert to C long',
    'sizes: kind': 'TypeError: truncate: path should be string, bytes, os.PathLike or integer, not NoneType',
    'sizes: bad fd': 'OSError Bad file descriptor',
    'fifos: mkfifo': (None, 'prw-r--r--'),
    'fifos: mode': (None, 'prw-------'),
    'fifos: again': 'FileExistsError File exists',
    'fifos: kind': 'TypeError: mkfifo: path should be string, bytes or os.PathLike, not NoneType',
    'fifos: mknod': (None, 'prw-------'),
    'fifos: mknod again': 'FileExistsError File exists',
    'filesystems: one filesystem': True,
    'filesystems: type': ('statvfs_result', 'os', 10, True),
    'filesystems: sane': (True, True, True, 255),
    'filesystems: missing': 'FileNotFoundError No such file or directory nope',
    'filesystems: bad fd': 'OSError Bad file descriptor 9999',
    'filesystems: bad fstatvfs': 'OSError Bad file descriptor',
    'filesystems: kind': 'TypeError: statvfs: path should be string, bytes, os.PathLike or integer, not NoneType',
    'filesystems: made': 'os.statvfs_result(f_bsize=0, f_frsize=1, f_blocks=2, f_bfree=3, f_bavail=4, f_files=5, f_ffree=6, f_favail=7, f_flag=8, f_namemax=9)',
    'filesystems: short': 'TypeError: os.statvfs_result() takes an at least 10-sequence (9-sequence given)',
    'directories: fchdir': (None, 'd'),
    'directories: chdir': (None, 'd'),
    'directories: a file': 'NotADirectoryError Not a directory',
    'directories: closed': 'OSError Bad file descriptor',
    'directories: chdir closed': 'OSError Bad file descriptor 9999',
    'directories: a name': 'TypeError: argument must be an int, or have a fileno() method.',
    'directories: kind': 'TypeError: chdir: path should be string, bytes, os.PathLike or integer, not NoneType',
    'descriptors: closerange': (None, 'OSError Bad file descriptor'),
    'descriptors: none open': None,
    'descriptors: empty': (None, True),
    'descriptors: str': "TypeError: 'str' object cannot be interpreted as an integer",
    'descriptors: lock': [None, None, None, None],
    'descriptors: lock closed': 'OSError Bad file descriptor',
    'descriptors: lock command': 'OSError Invalid argument',
    'descriptors: sync': None,
    'descriptors: encoding': (None, None),
    'descriptors: encoding str': "TypeError: 'str' object cannot be interpreted as an integer",
    'terminals: ctermid': '/dev/tty',
    'terminals: ttyname': 'OSError Inappropriate ioctl for device',
    'terminals: ttyname closed': 'OSError Bad file descriptor',
    'terminals: size': 'OSError Inappropriate ioctl for device',
    'terminals: size closed': 'OSError Bad file descriptor',
    'terminals: made': 'os.terminal_size(columns=80, lines=24)',
    'terminals: short': 'TypeError: os.terminal_size() takes a 2-sequence (1-sequence given)',
    'terminals: shutil': ('os.terminal_size(columns=77, lines=11)', True),
    'devices: back': [(3, 4)],
    'devices: negative': 'OverflowError',
    'devices: big': 'OverflowError: int too big to convert',
    'devices: str': "TypeError: 'str' object cannot be interpreted as an integer",
    'tables: fd': [True, True, True, True, True],
    'tables: signatures': ['(path, uid, gid, *, dir_fd=None, follow_symlinks=True)', '(path, length)', '(path, mode=384, device=0, *, dir_fd=None)', '(path)', '(fd, command, length, /)'],
    'tables: listed': [],
}
EXPECTED.update({
    'modes: nofollow': None,
    'modes: names': [True, True, True],
    'modes: lchmod': (None, '0o711', '0o600'),
    'modes: lchmod missing': 'FileNotFoundError No such file or directory nope',
    'modes: chflags': (None, None, None, None),
    'modes: chflags missing': 'FileNotFoundError No such file or directory nope',
    'devices: major': [0, 1, 127, 255],
    'devices: minor': [0, 2311527, 16777215, 16777215],
    'devices: makedev': [16777218, 738267504, -1, 18446744073692774407],
    'tables: follow': [True, True, True, True],
} if MAC else {
    'modes: nofollow': 'NotImplementedError: chmod: follow_symlinks unavailable on this platform',
    'modes: names': [False, False, False],
    'modes: lchmod': 'macOS only',
    'modes: lchmod missing': 'macOS only',
    'modes: chflags': 'macOS only',
    'modes: chflags missing': 'macOS only',
    'devices: major': [0, 837, 4095, -1],
    'devices: minor': [0, 4711, 524287, -1],
    'devices: makedev': [258, 286338160, -1, 65287],
    'tables: follow': [True, True],
})


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

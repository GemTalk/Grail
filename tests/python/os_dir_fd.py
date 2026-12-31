"""os functions take dir_fd, a directory's descriptor that relative paths start
from, and os.listdir and os.scandir take one to list (#3615).
"""

import os
import stat
import sys
import tempfile

MAC = sys.platform == 'darwin'
TOP = os.path.realpath(tempfile.mkdtemp())
SUB = os.path.join(TOP, 'sub')
os.mkdir(SUB)
# The current directory is not the one the descriptor names, and has a file of
# the same name.
os.chdir(TOP)
for path, text in (('f', 'outside'), ('sub/f', 'within')):
    with open(path, 'w') as f:
        f.write(text)
D = os.open(SUB, os.O_RDONLY)
FILE = os.open('sub/f', os.O_RDONLY)


def t(f, *args, **kwargs):
    """What a call answers, or how it fails."""
    try:
        return f(*args, **kwargs)
    except OSError as e:
        names = [os.path.basename(str(n)) for n in (e.filename, e.filename2) if n is not None]
        return ' '.join([type(e).__name__, str(e.strerror)] + names)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def ls():
    return sorted(os.listdir(SUB))


def mode(path):
    return oct(os.lstat(path).st_mode & 0o7777)


r = {}

# Reading.
r['stat'] = [t(os.stat, *a, **k).st_size for a, k in (
    (('f',), {}), (('f',), {'dir_fd': D}), ((b'f',), {'dir_fd': D}),
    ((os.path.join(TOP, 'f'),), {'dir_fd': D}), (('f',), {'dir_fd': None}))]
r['lstat'] = t(os.lstat, 'f', dir_fd=D).st_size
r['access'] = [os.access('f', os.R_OK, dir_fd=D), os.access('nope', os.F_OK, dir_fd=D),
               os.access('sub', os.F_OK, dir_fd=D)]
fd = os.open('f', os.O_RDONLY, dir_fd=D)
r['open'] = os.read(fd, 20), os.get_inheritable(fd)
os.close(fd)

# Making.
r['mkdir'] = t(os.mkdir, 'd', dir_fd=D), t(os.mkdir, 'd2', 0o700, dir_fd=D), mode('sub/d2'), ls()
r['symlink'] = t(os.symlink, 'f', 'l', dir_fd=D), t(os.symlink, 'd', 'ld', True, dir_fd=D)
r['readlink'] = t(os.readlink, 'l', dir_fd=D), t(os.readlink, b'ld', dir_fd=D)
r['link sizes'] = (os.stat('l', dir_fd=D).st_size,
                   os.stat('l', dir_fd=D, follow_symlinks=False).st_size,
                   os.lstat('l', dir_fd=D).st_size)
r['link'] = (t(os.link, 'f', 'h', src_dir_fd=D, dst_dir_fd=D), t(os.link, 'f', 'h2', dst_dir_fd=D),
             os.stat('sub/h').st_size, os.stat('sub/h2').st_size)
fd = os.open('new', os.O_WRONLY | os.O_CREAT, 0o600, dir_fd=D)
os.close(fd)
r['open makes'] = mode('sub/new')
r['mkfifo'] = t(os.mkfifo, 'p', 0o600, dir_fd=D), stat.S_ISFIFO(os.stat('sub/p').st_mode)
r['mknod'] = t(os.mknod, 'p2', stat.S_IFIFO | 0o600, dir_fd=D), stat.S_ISFIFO(os.stat('sub/p2').st_mode)

# Changing.
r['chmod'] = t(os.chmod, 'f', 0o604, dir_fd=D), mode('sub/f'), mode('f') == mode('sub/f')
r['chown'] = (t(os.chown, 'f', -1, -1, dir_fd=D),
              t(os.chown, 'l', os.getuid(), os.getgid(), dir_fd=D, follow_symlinks=False))
r['utime'] = t(os.utime, 'f', (5, 6), dir_fd=D), os.stat('sub/f').st_mtime, os.stat('f').st_mtime > 6
r['utime a link'] = (t(os.utime, 'l', (7, 8), dir_fd=D, follow_symlinks=False),
                     os.lstat('sub/l').st_mtime, os.stat('sub/l').st_mtime)
r['rename'] = (t(os.rename, 'h2', 'moved', src_dir_fd=D), os.path.exists('moved'),
               t(os.replace, 'moved', 'h', dst_dir_fd=D), os.stat('sub/h').st_size)

# Listing a descriptor.
r['listdir'] = sorted(os.listdir(D)) == ls(), sorted(os.listdir(D)) == ls()
with os.scandir(D) as entries:
    entries = sorted(entries, key=lambda e: e.name)
r['scandir'] = [(e.name, e.path, e.is_dir(), e.is_file(), e.is_symlink()) for e in entries]
r['scandir, links'] = [(e.name, e.is_dir(follow_symlinks=False), e.is_file(follow_symlinks=False))
                       for e in entries if e.is_symlink()]
r['scandir, stat'] = [(e.name, e.stat().st_size, e.stat(follow_symlinks=False).st_size,
                       e.inode() == os.lstat(e.name, dir_fd=D).st_ino)
                      for e in entries if e.name in ('f', 'l')]
os.symlink('nothing', 'sub/dangling')
r['scandir, dangling'] = [(e.is_dir(), e.is_file(), e.is_symlink(), t(e.stat))
                          for e in os.scandir(D) if e.name == 'dangling']
r['fwalk'] = sorted((top, sorted(dirs), len(files), rootfd != D)
                    for top, dirs, files, rootfd in os.fwalk('.', dir_fd=D))
name = os.fsdecode(b'\xc3\xa9')
os.close(os.open(name, os.O_CREAT | os.O_WRONLY, dir_fd=D))
r['other names'] = name in os.listdir(D), t(os.unlink, name, dir_fd=D)

# Removing.
r['rmdir'] = t(os.rmdir, 'd2', dir_fd=D), t(os.rmdir, 'f', dir_fd=D)
r['unlink'] = t(os.unlink, 'h', dir_fd=D), t(os.remove, 'new', dir_fd=D), 'h' in ls(), 'new' in ls()

# What is refused.
r['missing'] = [t(os.stat, 'nope', dir_fd=D), t(os.open, 'nope', os.O_RDONLY, dir_fd=D),
                t(os.unlink, 'nope', dir_fd=D), t(os.readlink, 'f', dir_fd=D),
                t(os.chmod, 'nope', 0, dir_fd=D), t(os.mkdir, 'f', dir_fd=D),
                t(os.rename, 'nope', 'x', src_dir_fd=D), t(os.link, 'nope', 'x', src_dir_fd=D),
                t(os.symlink, 'x', 'f', dir_fd=D), t(os.mkfifo, 'f', dir_fd=D),
                t(os.utime, 'nope', dir_fd=D), t(os.chown, 'nope', -1, -1, dir_fd=D)]
r['not a directory'] = t(os.stat, 'f', dir_fd=FILE), t(os.listdir, FILE) == 'NotADirectoryError Not a directory %d' % FILE
r['closed'] = (t(os.stat, 'f', dir_fd=9999), t(os.stat, TOP, dir_fd=9999) == os.stat(TOP),
               t(os.listdir, 9999), t(os.scandir, 9999), os.access('f', os.F_OK, dir_fd=9999))
r['wrong type'] = [t(os.stat, 'f', dir_fd='x'), t(os.unlink, 'f', dir_fd=1.5), t(os.listdir, 1.5),
                   t(os.scandir, 1.5)]
r['too big'] = t(os.stat, 'f', dir_fd=1 << 40)
r['two descriptors'] = [t(os.stat, D, dir_fd=D), t(os.utime, D, dir_fd=D), t(os.chown, D, -1, -1, dir_fd=D)]
r['no links'] = [t(os.stat, D, follow_symlinks=False)]
r['positional'] = [t(os.unlink, 'f', D), t(os.mkdir, 'f', 0o777, D), t(os.rename, 'f', 'g', D)]
r['too few'] = [t(os.mkdir), t(os.rename, 'f'), t(os.unlink), t(os.symlink, 'f')]
r['by name'] = (t(os.mkdir, path='sub/n', mode=0o700), mode('sub/n'), t(os.rename, src='sub/n', dst='sub/n2'),
                t(os.rmdir, path='sub/n2'), t(os.symlink, src='f', dst='sub/n'), t(os.readlink, path='sub/n'),
                t(os.lstat, path='sub/n').st_size, t(os.unlink, path='sub/n'))

# What code asks before it uses these.
r['supports_dir_fd'] = sorted(f.__name__ for f in os.supports_dir_fd)
r['supports_fd'] = sorted(f.__name__ for f in os.supports_fd if f.__name__ != 'execve')
r['supports_follow_symlinks'] = sorted(f.__name__ for f in os.supports_follow_symlinks)
r['supports_effective_ids'] = sorted(f.__name__ for f in os.supports_effective_ids)

# os.access, about a link itself or the effective user.
r['access a link'] = [os.access('sub/dangling', os.F_OK), os.access('sub/dangling', os.F_OK, follow_symlinks=False),
                      os.access('dangling', os.F_OK, dir_fd=D, follow_symlinks=False)]
r['access, effective user'] = [os.access('f', os.R_OK | os.W_OK, effective_ids=True),
                               os.access('nope', os.F_OK, effective_ids=True)]

os.close(FILE)
for name in os.listdir(D):
    (os.rmdir if os.path.isdir(os.path.join(SUB, name)) and not os.path.islink(os.path.join(SUB, name))
     else os.unlink)(name, dir_fd=D)
os.close(D)
os.rmdir(SUB)
os.unlink('f')
os.chdir('/')
os.rmdir(TOP)

EXPECTED = {
    'stat': [7, 6, 6, 7, 7],
    'lstat': 6,
    'access': [True, False, False],
    'open': (b'within', False),
    'mkdir': (None, None, '0o700', ['d', 'd2', 'f']),
    'symlink': (None, None),
    'readlink': ('f', b'd'),
    'link sizes': (6, 1, 1),
    'link': (None, None, 6, 7),
    'open makes': '0o600',
    'mkfifo': (None, True),
    'mknod': (None, True),
    'chmod': (None, '0o604', False),
    'chown': (None, None),
    'utime': (None, 6.0, True),
    'utime a link': (None, 8.0, 6.0),
    'rename': (None, True, None, 7),
    'listdir': (True, True),
    'scandir': [('d', 'd', True, False, False), ('d2', 'd2', True, False, False), ('f', 'f', False, True, False), ('h', 'h', False, True, False), ('l', 'l', False, True, True), ('ld', 'ld', True, False, True), ('new', 'new', False, True, False), ('p', 'p', False, False, False), ('p2', 'p2', False, False, False)],
    'scandir, links': [('l', False, False), ('ld', False, False)],
    'scandir, stat': [('f', 6, 6, True), ('l', 6, 1, True)],
    'scandir, dangling': [(False, False, True, 'FileNotFoundError No such file or directory dangling')],
    'fwalk': [('.', ['d', 'd2', 'ld'], 7, True), ('./d', [], 0, True), ('./d2', [], 0, True)],
    'other names': (True, None),
    'rmdir': (None, 'NotADirectoryError Not a directory f'),
    'unlink': (None, None, False, False),
    'missing': ['FileNotFoundError No such file or directory nope', 'FileNotFoundError No such file or directory nope', 'FileNotFoundError No such file or directory nope', 'OSError Invalid argument f', 'FileNotFoundError No such file or directory nope', 'FileExistsError File exists f', 'FileNotFoundError No such file or directory nope x', 'FileNotFoundError No such file or directory nope x', 'FileExistsError File exists x f', 'FileExistsError File exists', 'FileNotFoundError No such file or directory nope', 'FileNotFoundError No such file or directory nope'],
    'not a directory': ('NotADirectoryError Not a directory f', True),
    'closed': ('OSError Bad file descriptor f', True, 'OSError Bad file descriptor', 'OSError Bad file descriptor', False),
    'wrong type': ['TypeError: argument should be integer or None, not str', 'TypeError: argument should be integer or None, not float', 'TypeError: listdir: path should be string, bytes, os.PathLike, integer or None, not float', 'TypeError: scandir: path should be string, bytes, os.PathLike, integer or None, not float'],
    'too big': 'OverflowError: fd is greater than maximum',
    'two descriptors': ["ValueError: stat: can't specify dir_fd without matching path", "ValueError: utime: can't specify dir_fd without matching path", "ValueError: chown: can't specify both dir_fd and fd"],
    'no links': ['ValueError: stat: cannot use fd and follow_symlinks together'],
    'positional': ['TypeError: unlink() takes exactly 1 positional argument (2 given)', 'TypeError: mkdir() takes at most 2 positional arguments (3 given)', 'TypeError: rename() takes exactly 2 positional arguments (3 given)'],
    'too few': ["TypeError: mkdir() missing required argument 'path' (pos 1)", "TypeError: rename() missing required argument 'dst' (pos 2)", "TypeError: unlink() missing required argument 'path' (pos 1)", "TypeError: symlink() missing required argument 'dst' (pos 2)"],
    'by name': (None, '0o700', None, None, None, 'f', 1, None),
    'supports_dir_fd': ['access', 'chmod', 'chown', 'link', 'lstat', 'mkdir', 'mkfifo', 'mknod', 'open', 'readlink', 'rename', 'rmdir', 'stat', 'symlink', 'unlink', 'utime'],
    'supports_fd': ['chdir', 'chmod', 'chown', 'listdir', 'pathconf', 'scandir', 'stat', 'statvfs', 'truncate', 'utime'],
    'supports_effective_ids': ['access'],
    'access a link': [False, True, True],
    'access, effective user': [True, False],
}
EXPECTED.update({
    'supports_follow_symlinks': ['access', 'chflags', 'chmod', 'chown', 'link', 'stat', 'utime'],
} if MAC else {
    'supports_follow_symlinks': ['access', 'chown', 'link', 'stat', 'utime'],
})


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

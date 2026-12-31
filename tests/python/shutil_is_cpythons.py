"""shutil is CPython's shutil.py (#3721): the names and arguments Grail's own
lacked, and links copied as links.
"""

import os
import shutil
import sys
import tempfile

MAC = sys.platform == 'darwin'
TOP = os.path.realpath(tempfile.mkdtemp())
os.chdir(TOP)


def t(f, *args, **kwargs):
    """What a call answers, or how it fails."""
    try:
        return f(*args, **kwargs)
    except OSError as e:
        if e.errno is None:
            return '%s: %s' % (type(e).__name__, e)
        name = '' if e.filename is None else ' ' + os.path.basename(str(e.filename))
        return '%s %s%s' % (type(e).__name__, e.strerror, name)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def make(path, text='text', mode=0o644):
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)
    os.chmod(path, mode)
    return path


def read(path):
    with open(path) as f:
        return f.read()


def mode(path):
    return oct(os.lstat(path).st_mode & 0o777)


def tree(top):
    """The paths under top, a link shown with what it names."""
    found = []
    for root, dirs, files in os.walk(top):
        for name in dirs + files:
            path = os.path.join(root, name)
            shown = os.path.relpath(path, top)
            if os.path.islink(path):
                shown += ' -> ' + os.readlink(path)
            found.append(shown)
    return sorted(found)


r = {}

# The names.
r['all'] = sorted(shutil.__all__)
r['errors'] = [[c.__name__ for c in e.__mro__[:3]]
               for e in (shutil.Error, shutil.SameFileError, shutil.SpecialFileError,
                         shutil.ReadError, shutil.RegistryError)]

# copyfile
make('a')
os.symlink('a', 'link')
os.link('a', 'hard')
r['copyfile'] = shutil.copyfile('a', 'b'), read('b')
r['copyfile a link'] = (shutil.copyfile('link', 'c'), os.path.islink('c'))
r['copyfile the link'] = (t(shutil.copyfile, 'link', 'd', follow_symlinks=False),
                          os.readlink('d'))
r['copyfile positional'] = t(shutil.copyfile, 'a', 'b', False)
r['copyfile same'] = [t(shutil.copyfile, 'a', x) for x in ('a', 'hard', 'link')]
r['copyfile missing'] = t(shutil.copyfile, 'nope', 'b')
r['copyfile no directory'] = t(shutil.copyfile, 'a', 'nodir/')
os.mkfifo('fifo')
r['copyfile a pipe'] = [t(shutil.copyfile, *p) for p in (('fifo', 'e'), ('a', 'fifo'))]

# copymode, copystat, on links: the link, never the file it names.
make('m1', mode=0o600)
make('m2', mode=0o644)
os.symlink('m1', 'l1')
os.symlink('m2', 'l2')
os.utime('l1', ns=(5000000005, 6000000006), follow_symlinks=False)
r['copymode links'] = (t(shutil.copymode, 'l1', 'l2', follow_symlinks=False), mode('m2'))
r['copystat links'] = (t(shutil.copystat, 'l1', 'l2', follow_symlinks=False),
                       os.lstat('l2').st_mtime_ns, mode('m2'), os.stat('m2').st_mtime_ns > 10**18)
r['copystat'] = t(shutil.copystat, 'm1', 'm2'), mode('m2')
r['copy2 the link'] = (t(shutil.copy2, 'l1', 'l3', follow_symlinks=False),
                       os.readlink('l3'), os.lstat('l3').st_mtime_ns)
r['copy the link'] = t(shutil.copy, 'l1', 'l4', follow_symlinks=False), os.readlink('l4')
os.mkdir('into')
r['copy into'] = shutil.copy('a', 'into'), shutil.copy2('b', 'into')

# os.access, about a link itself or the effective user
os.symlink('nothing', 'dangling')
r['access'] = [os.access('dangling', os.F_OK), os.access('dangling', os.F_OK, follow_symlinks=False),
               os.access('nope', os.F_OK, follow_symlinks=False),
               os.access('a', os.R_OK | os.W_OK, effective_ids=True),
               os.access('dangling', os.F_OK, effective_ids=True, follow_symlinks=False)]
r['supports'] = (os.access in os.supports_follow_symlinks, os.stat in os.supports_follow_symlinks,
                 os.access in os.supports_effective_ids)

# copytree
make('src/one.txt')
make('src/sub/two.pyc')
make('src/sub/three.txt', mode=0o755)
os.symlink('one.txt', 'src/filelink')
os.symlink('sub', 'src/dirlink')
r['copytree'] = shutil.copytree('src', 't1'), tree('t1'), mode('t1/sub/three.txt')
r['copytree symlinks'] = shutil.copytree('src', 't2', symlinks=True), tree('t2')
r['copytree positional'] = shutil.copytree('src', 't3', True), tree('t3') == tree('t2')
r['copytree ignore'] = (shutil.copytree('src', 't4', ignore=shutil.ignore_patterns('*.pyc', 'dir*')),
                        tree('t4'))
seen = []
r['copytree copy_function'] = (
    shutil.copytree('src', 't5', symlinks=True,
                    copy_function=lambda s, d: seen.append(os.path.basename(s))),
    sorted(seen), tree('t5'))
r['copytree exists'] = t(shutil.copytree, 'src', 't1')
r['copytree exist ok'] = t(shutil.copytree, 'src', 't1', dirs_exist_ok=True)
os.symlink('nothing', 'src/dangling')
r['copytree dangling'] = t(shutil.copytree, 'src', 't6').replace(TOP, '')
r['copytree ignores dangling'] = (
    t(shutil.copytree, 'src', 't7', ignore_dangling_symlinks=True), 'dangling' in os.listdir('t7'))

# move
make('mv/f')
r['move'] = shutil.move('mv/f', 'moved'), os.path.exists('mv/f'), read('moved')
r['move into'] = shutil.move('moved', 'into')
make('moved')
r['move exists'] = t(shutil.move, 'moved', 'into')
r['move inside itself'] = t(shutil.move, 'into', 'into/deeper')
r['move a directory'] = shutil.move('t4', 'into'), tree('into/t4')
real, os.rename = os.rename, lambda *a, **k: (_ for _ in ()).throw(OSError(18, 'Cross-device link'))
try:
    r['move across devices'] = (shutil.move('t5', 't8', copy_function=shutil.copy),
                                os.path.exists('t5'), tree('t8'))
    r['move a link across'] = shutil.move('l4', 'l5'), os.path.lexists('l4'), os.readlink('l5')
finally:
    os.rename = real

# chown and disk_usage
r['chown nothing'] = t(shutil.chown, 'a')
r['chown'] = t(shutil.chown, 'a', os.getuid(), os.getgid())
r['chown unknown'] = t(shutil.chown, 'a', 'no such user')
usage = shutil.disk_usage('.')
r['disk_usage'] = (type(usage).__name__, usage._fields,
                   usage.total >= usage.used > 0, usage.free > 0)

# archives, zip here; tarfile's are tarfile's to test
r['formats'] = 'zip' in dict(shutil.get_archive_formats()), 'tar' in dict(shutil.get_archive_formats())
r['unpack formats'] = [f[:2] for f in shutil.get_unpack_formats() if f[0] in ('zip', 'tar')]
made = t(shutil.make_archive, 'arch', 'zip', 't2')
r['make_archive'] = os.path.basename(made)
r['unpack_archive'] = t(shutil.unpack_archive, 'arch.zip', 'un'), tree('un')
r['bad format'] = [t(shutil.make_archive, 'x', 'nope'), t(shutil.unpack_archive, 'a'),
                   t(shutil.unpack_archive, 'a', format='nope')]
shutil.register_archive_format('mine', lambda base, root, **kw: 'made ' + os.path.basename(base), [('x', 1)], 'my files')
r['register'] = (('mine', 'my files') in shutil.get_archive_formats(), shutil.make_archive('q', 'mine'))
shutil.unregister_archive_format('mine')
r['unregister'] = 'mine' in dict(shutil.get_archive_formats())
shutil.register_unpack_format('mine', ['.mine'], lambda name, where, **kw: None)
r['register unpack'] = [t(shutil.register_unpack_format, 'other', ['.mine'], len),
                        t(shutil.unpack_archive, 'a.mine')]
shutil.unregister_unpack_format('mine')

# macOS copies a file's contents with one system call
if MAC:
    import posix
    with open('src/three-copy.txt', 'wb') as out, open('src/sub/three.txt', 'rb') as data:
        r['fcopyfile'] = posix._fcopyfile(data.fileno(), out.fileno(), posix._COPYFILE_DATA)
    r['fcopyfile'] = shutil._HAS_FCOPYFILE, r['fcopyfile'], read('src/three-copy.txt') == read('src/sub/three.txt')
    r['fcopyfile refuses'] = t(posix._fcopyfile, -1, -1, posix._COPYFILE_DATA)
else:
    r['fcopyfile'] = shutil._HAS_FCOPYFILE
    r['fcopyfile refuses'] = hasattr(os, '_COPYFILE_DATA')
# rmtree and which
r['rmtree'] = shutil.rmtree('t1'), os.path.exists('t1')
r['rmtree a link'] = t(shutil.rmtree, 'src/dirlink'), os.path.exists('src/sub/three.txt')
os.mkdir('bin')
make('bin/tool', mode=0o755)
make('bin/data')
r['which'] = [w and os.path.relpath(w) for w in
              (shutil.which('tool', path='bin'), shutil.which('data', path='bin'),
               shutil.which('data', mode=os.F_OK, path='bin'))]
os.chdir('/')
shutil.rmtree(TOP)
r['gone'] = os.path.exists(TOP)

EXPECTED = {
    'all': ['Error', 'SameFileError', 'SpecialFileError', 'chown', 'copy', 'copy2', 'copyfile', 'copyfileobj', 'copymode', 'copystat', 'copytree', 'disk_usage', 'get_archive_formats', 'get_terminal_size', 'get_unpack_formats', 'ignore_patterns', 'make_archive', 'move', 'register_archive_format', 'register_unpack_format', 'rmtree', 'unpack_archive', 'unregister_archive_format', 'unregister_unpack_format', 'which'],
    'errors': [['Error', 'OSError', 'Exception'], ['SameFileError', 'Error', 'OSError'], ['SpecialFileError', 'OSError', 'Exception'], ['ReadError', 'OSError', 'Exception'], ['RegistryError', 'Exception', 'BaseException']],
    'copyfile': ('b', 'text'),
    'copyfile a link': ('c', False),
    'copyfile the link': ('d', 'a'),
    'copyfile positional': 'TypeError: copyfile() takes 2 positional arguments but 3 were given',
    'copyfile same': ["SameFileError: 'a' and 'a' are the same file", "SameFileError: 'a' and 'hard' are the same file", "SameFileError: 'a' and 'link' are the same file"],
    'copyfile missing': 'FileNotFoundError No such file or directory nope',
    'copyfile a pipe': ['SpecialFileError: `fifo` is a named pipe', 'SpecialFileError: `fifo` is a named pipe'],
    'copymode links': (None, '0o644'),
    'copystat links': (None, 6000000006, '0o644', True),
    'copystat': (None, '0o600'),
    'copy2 the link': ('l3', 'm1', 6000000006),
    'copy the link': ('l4', 'm1'),
    'copy into': ('into/a', 'into/b'),
    'access': [False, True, False, True, True],
    'supports': (True, True, True),
    'copytree': ('t1', ['dirlink', 'dirlink/three.txt', 'dirlink/two.pyc', 'filelink', 'one.txt', 'sub', 'sub/three.txt', 'sub/two.pyc'], '0o755'),
    'copytree symlinks': ('t2', ['dirlink -> sub', 'filelink -> one.txt', 'one.txt', 'sub', 'sub/three.txt', 'sub/two.pyc']),
    'copytree positional': ('t3', True),
    'copytree ignore': ('t4', ['filelink', 'one.txt', 'sub', 'sub/three.txt']),
    'copytree copy_function': ('t5', ['one.txt', 'three.txt', 'two.pyc'], ['dirlink -> sub', 'filelink -> one.txt', 'sub']),
    'copytree exists': 'FileExistsError File exists t1',
    'copytree exist ok': 't1',
    'copytree dangling': 'Error: [(\'src/dangling\', \'t6/dangling\', "[Errno 2] No such file or directory: \'src/dangling\'")]',
    'copytree ignores dangling': ('t7', False),
    'move': ('moved', False, 'text'),
    'move into': 'into/moved',
    'move exists': "Error: Destination path 'into/moved' already exists",
    'move inside itself': "Error: Cannot move a directory 'into' into itself 'into/deeper'.",
    'move a directory': ('into/t4', ['filelink', 'one.txt', 'sub', 'sub/three.txt']),
    'move across devices': ('t8', False, ['dirlink -> sub', 'filelink -> one.txt', 'sub']),
    'move a link across': ('l5', False, 'm1'),
    'chown nothing': 'ValueError: user and/or group must be set',
    'chown': None,
    'chown unknown': "LookupError: no such user: 'no such user'",
    'disk_usage': ('usage', ('total', 'used', 'free'), True, True),
    'formats': (True, True),
    'unpack formats': [('tar', ['.tar']), ('zip', ['.zip'])],
    'make_archive': 'arch.zip',
    'unpack_archive': (None, ['dirlink', 'filelink', 'one.txt', 'sub', 'sub/three.txt', 'sub/two.pyc']),
    'bad format': ["ValueError: unknown archive format 'nope'", "ReadError: Unknown archive format 'a'", "ValueError: Unknown unpack format 'nope'"],
    'register': (True, 'made q'),
    'unregister': False,
    'register unpack': ['RegistryError: .mine is already registered for "mine"', None],
    'rmtree': (None, False),
    'rmtree a link': ("OSError: [Errno None] None: 'src/dirlink'", True),
    'which': ['bin/tool', None, 'bin/data'],
    'gone': False,
}
EXPECTED.update({
    'copyfile no directory': 'FileNotFoundError No such file or directory ',
    'fcopyfile': (True, None, True),
    'fcopyfile refuses': 'OSError Invalid argument',
} if MAC else {
    'copyfile no directory': 'FileNotFoundError: Directory does not exist: nodir/',
    'fcopyfile': False,
    'fcopyfile refuses': False,
})


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

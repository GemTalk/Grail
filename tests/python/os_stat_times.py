"""os.stat and os.utime keep a time's fraction of a second (#3719), and on macOS
os.stat has the fields only it has.
"""

import os
import shutil
import sys
import tempfile
import time

MAC = sys.platform == 'darwin'
A, M = 1700000000123456789, 1700000001987654321
TOP = tempfile.mkdtemp()
PATH, LINK = os.path.join(TOP, 'f'), os.path.join(TOP, 'l')
with open(PATH, 'w') as f:
    f.write('text')
os.symlink('f', LINK)
FD = os.open(PATH, os.O_RDONLY)


def t(f, *args, **kwargs):
    """What a call answers, or how it fails."""
    try:
        return f(*args, **kwargs)
    except OSError as e:
        name = '' if e.filename is None else ' ' + os.path.basename(str(e.filename))
        return '%s %s%s' % (type(e).__name__, e.strerror, name)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def times(s):
    return s.st_atime_ns, s.st_mtime_ns


def after(*args, **kwargs):
    """The file's times after an os.utime, or how that fails."""
    return t(os.utime, *args, **kwargs) or times(os.stat(PATH))


def now(*args):
    before = time.time()
    os.utime(*args)
    s = os.stat(PATH)
    return abs(s.st_mtime - before) < 5 and s.st_atime_ns == s.st_mtime_ns


r = {'ns': after(PATH, ns=(A, M))}
s = os.stat(PATH)
r['floats'] = s.st_atime, s.st_mtime
r['ints'] = s[7:9]
r['float is the ns'] = [abs(x * 10**9 - n) < 1000 for x, n in (
    (s.st_atime, s.st_atime_ns), (s.st_mtime, s.st_mtime_ns), (s.st_ctime, s.st_ctime_ns))]
r['everywhere'] = [times(x) == (A, M) for x in (
    os.fstat(FD), os.stat(FD), os.lstat(PATH), os.stat(LINK), os.stat(os.fsencode(PATH)),
    [e for e in os.scandir(TOP) if e.name == 'f'][0].stat())]
r['same fields'] = s == os.fstat(FD) == os.stat(LINK) and s != os.lstat(LINK)
r['fields'] = s.st_size, s.st_nlink, s.st_uid == os.getuid(), s.st_blocks > 0, s.st_blksize >= 512
r['device'] = s.st_dev == os.stat(TOP).st_dev, os.makedev(os.major(s.st_dev), os.minor(s.st_dev)) == s.st_dev
r['null device'] = os.stat('/dev/null').st_rdev == os.makedev(*((3, 2) if MAC else (1, 3)))
r['kinds'] = [oct(os.lstat(p).st_mode & 0o170000) for p in (PATH, LINK, TOP, '/dev/null')]
r['number of fields'] = os.stat_result.n_fields
r['macOS'] = [hasattr(s, n) for n in ('st_flags', 'st_gen', 'st_birthtime')]
if MAC:
    os.chflags(PATH, 1)
    r['flags'] = os.stat(PATH).st_flags
    os.chflags(PATH, 0)
    r['birthtime'] = type(s.st_birthtime).__name__, s.st_birthtime <= time.time()
else:
    r['flags'] = r['birthtime'] = 'macOS only'
r['missing'] = t(os.stat, os.path.join(TOP, 'nope')), t(os.lstat, os.path.join(TOP, 'nope'))
r['not a directory'] = t(os.stat, os.path.join(PATH, 'x'))
r['closed'] = t(os.stat, 9999), t(os.fstat, 9999)
r['a nul'] = t(os.stat, 'a\0b'), t(os.lstat, b'a\0b')

shutil.copy2(PATH, os.path.join(TOP, 'copy'))
r['copy2'] = os.stat(os.path.join(TOP, 'copy')).st_mtime_ns

r['before 1970'] = after(PATH, ns=(-1, -1500000000)), os.stat(PATH).st_mtime
r['seconds'] = after(PATH, (1.5, 1700000000.987654321)), after(PATH, (-1.25, -0.5))
r['mixed'] = after(PATH, times=(True, 7))
r['keywords'] = after(path=PATH, times=(3, 4))
r['descriptor'] = after(FD, ns=(1, 2))
r['a link'] = after(LINK, ns=(7, 8), follow_symlinks=False), os.lstat(LINK).st_mtime_ns
r['now'] = [now(PATH), now(PATH, None), now(FD), now(LINK)]
r['both'] = after(PATH, (1, 2), ns=(1, 2)), after(PATH, None, ns=(5, 6))
r['wrong numbers'] = [after(PATH, x) for x in (
    (float('nan'), 1), (float('inf'), 1), (2**70, 1), (1e30, 1), ('a', 1), [1, 2])]
r['wrong ns'] = [after(PATH, ns=x) for x in ((1.5, 1), (1, 2, 3), None, (2**100, 1))]
r['wrong files'] = [after(os.path.join(TOP, 'nope')), after(9999), after(None),
                    after(FD, follow_symlinks=False)]
r['listed'] = os.utime in os.supports_fd, os.utime in os.supports_follow_symlinks

os.close(FD)
shutil.rmtree(TOP)

EXPECTED = {
    'ns': (1700000000123456789, 1700000001987654321),
    'floats': (1700000000.1234567, 1700000001.9876542),
    'ints': (1700000000, 1700000001),
    'float is the ns': [True, True, True],
    'everywhere': [True, True, True, True, True, True],
    'same fields': True,
    'fields': (4, 1, True, True, True),
    'device': (True, True),
    'null device': True,
    'kinds': ['0o100000', '0o120000', '0o40000', '0o20000'],
    'missing': ('FileNotFoundError No such file or directory nope', 'FileNotFoundError No such file or directory nope'),
    'not a directory': 'NotADirectoryError Not a directory x',
    'closed': ('OSError Bad file descriptor 9999', 'OSError Bad file descriptor'),
    'a nul': ('ValueError: stat: embedded null character in path', 'ValueError: lstat: embedded null character in path'),
    'copy2': 1700000001987654321,
    'before 1970': ((-1, -1500000000), -1.5),
    'seconds': ((1500000000, 1700000000987654209), (-1250000000, -500000000)),
    'mixed': (1000000000, 7000000000),
    'keywords': (3000000000, 4000000000),
    'descriptor': (1, 2),
    'a link': ((1, 2), 8),
    'now': [True, True, True, True],
    'both': ("ValueError: utime: you may specify either 'times' or 'ns' but not both", (5, 6)),
    'wrong numbers': ['ValueError: Invalid value NaN (not a number)', 'OverflowError: timestamp out of range for platform time_t', 'OverflowError: timestamp out of range for platform time_t', 'OverflowError: timestamp out of range for platform time_t', 'TypeError: argument must be int or float, not str', "TypeError: utime: 'times' must be either a tuple of two ints or None"],
    'wrong ns': ["TypeError: 'float' object cannot be interpreted as an integer", "TypeError: utime: 'ns' must be a tuple of two ints", "TypeError: utime: 'ns' must be a tuple of two ints", 'OverflowError: timestamp out of range for platform time_t'],
    'wrong files': ['FileNotFoundError No such file or directory nope', 'OSError Bad file descriptor 9999', 'TypeError: utime: path should be string, bytes, os.PathLike or integer, not NoneType', 'ValueError: utime: cannot use fd and follow_symlinks together'],
    'listed': (True, True),
}
EXPECTED.update({
    'number of fields': 22,
    'macOS': [True, True, True],
    'flags': 1,
    'birthtime': ('float', True),
} if MAC else {
    'number of fields': 19,
    'macOS': [False, False, False],
    'flags': 'macOS only',
    'birthtime': 'macOS only',
})


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

"""tarfile is CPython's tarfile.py (#3746): it writes archives, makes the links
and pipes it extracts, and applies extraction filters.
"""

import io
import os
import shutil
import sys
import tarfile
import tempfile

HERE = os.getcwd()
TOP = os.path.realpath(tempfile.mkdtemp())
os.chdir(TOP)


def t(f, *args, **kwargs):
    """What a call answers, or how it fails."""
    try:
        return f(*args, **kwargs)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, str(e).replace(TOP, 'TOP'))


def write(path, data, mode=0o644):
    with open(path, 'wb') as f:
        f.write(data)
    os.chmod(path, mode)
    os.utime(path, ns=(1, 1_700_000_000_250_000_000))


os.makedirs('src/sub')
os.chmod('src', 0o755)
os.chmod('src/sub', 0o755)
write('src/a.txt', b'hello')
write('src/sub/b.bin', bytes(range(256)) * 50, 0o755)
os.symlink('a.txt', 'src/link')
os.mkfifo('src/pipe', 0o644)
os.chmod('src/pipe', 0o644)


def make(name, mode, format=tarfile.PAX_FORMAT):
    with tarfile.open(name, mode, format=format) as tar:
        tar.add('src')
    with tarfile.open(name) as tar:
        return sorted((m.name, m.type, m.size, oct(m.mode), m.linkname) for m in tar
                      if not m.issym()), [m.linkname for m in tar if m.issym()]


def tree(top):
    found = []
    for base, dirs, files in os.walk(top):
        for name in dirs + files:
            path = os.path.join(base, name)
            found.append((os.path.relpath(path, top),
                          'link' if os.path.islink(path) else oct(os.lstat(path).st_mode)))
    return sorted(found)


def extract(archive, **kwargs):
    top = tempfile.mkdtemp(dir=TOP)
    with tarfile.open(archive) as tar:
        tar.extractall(top, **kwargs)
    return tree(top)


r = {}
r['write'] = make('p.tar', 'w')
r['write gz'] = make('p.tgz', 'w:gz') == r['write']
r['write a gz stream'] = make('s.tgz', 'w|gz') == r['write']
r['ustar and gnu'] = [make('f.tar', 'w', f) == r['write'] for f in (tarfile.USTAR_FORMAT, tarfile.GNU_FORMAT)]
r['write exclusively'] = t(tarfile.open, 'p.tar', 'x')
r['stream read'] = [m.name for m in tarfile.open('s.tgz', 'r|gz')] == [m.name for m in tarfile.open('p.tar')]
r['filter tar'] = extract('p.tar', filter='tar')
r['filter data refuses a pipe'] = t(extract, 'p.tar')
r['a filter of your own'] = extract('p.tar', filter=lambda m, path: m.replace(mode=0o600) if m.isreg() else None)
r['no such filter'] = t(extract, 'p.tar', filter='none')


def added(name, data=b'', **fields):
    info = tarfile.TarInfo(name)
    info.size = len(data)
    for field, value in fields.items():
        setattr(info, field, value)
    return info, io.BytesIO(data)


LONG = 'mem/\u00e9' + 'x' * 150
with tarfile.open('p.tar', 'a') as tar:
    tar.addfile(*added(LONG, b'abc', mtime=1.5, uname='\u00fc'))
with tarfile.open('p.tar') as tar:
    last = tar.getmembers()[-1]
    r['append'] = last.name == LONG, tar.extractfile(last).read(), last.mtime, last.uname, sorted(last.pax_headers)
    r['a time kept in full'] = tar.getmember('src/a.txt').mtime
with tarfile.open('l.tar', 'w') as tar:
    tar.addfile(*added('one', b'data', mode=0o640))
    tar.addfile(*added('two', type=tarfile.LNKTYPE, linkname='one'))
top = tempfile.mkdtemp(dir=TOP)
with tarfile.open('l.tar') as tar:
    tar.extractall(top)
r['a hard link'] = os.path.samefile(top + '/one', top + '/two'), oct(os.stat(top + '/two').st_mode)


def refused(name, **fields):
    with tarfile.open('e.tar', 'w') as tar:
        tar.addfile(*added(name, **fields))
    got = t(extract, 'e.tar')
    return got.split(':')[0] if isinstance(got, str) else got


r['outside'] = refused('../out'), refused('a/../../out'), refused('/abs')
r['a link outside'] = refused('l', type=tarfile.SYMTYPE, linkname='../../x'), refused('l', type=tarfile.SYMTYPE, linkname='/etc')
r['a device'] = refused('d', type=tarfile.CHRTYPE)
r['no dirs made outside'] = os.path.exists('out')
r['is_tarfile'] = [tarfile.is_tarfile(n) for n in ('p.tar', 'p.tgz', 'src/a.txt')]
r['not an archive'] = t(tarfile.open, 'src/a.txt').split('\n')[0]
r['make_archive'] = [os.path.basename(shutil.make_archive('made', f, 'src', 'sub')) for f in ('tar', 'gztar')]
os.mkdir('un')
shutil.unpack_archive('made.tar.gz', 'un')
r['unpack_archive'] = tree('un'), open('un/sub/b.bin', 'rb').read() == bytes(range(256)) * 50
out, sys.stdout = sys.stdout, io.StringIO()
try:
    with tarfile.open('made.tar') as tar:
        tar.list(verbose=False)
    r['list'] = sys.stdout.getvalue()
finally:
    sys.stdout = out
os.chdir(HERE)
shutil.rmtree(TOP)
r['gone'] = os.path.exists(TOP)

EXPECTED = {
    'write': ([('src', b'5', 0, '0o755', ''), ('src/a.txt', b'0', 5, '0o644', ''), ('src/pipe', b'6', 0, '0o644', ''), ('src/sub', b'5', 0, '0o755', ''), ('src/sub/b.bin', b'0', 12800, '0o755', '')], ['a.txt']),
    'write gz': True,
    'write a gz stream': True,
    'ustar and gnu': [True, True],
    'write exclusively': "FileExistsError: [Errno 17] File exists: 'p.tar'",
    'stream read': True,
    'filter tar': [('src', '0o40755'), ('src/a.txt', '0o100644'), ('src/link', 'link'), ('src/pipe', '0o10644'), ('src/sub', '0o40755'), ('src/sub/b.bin', '0o100755')],
    'filter data refuses a pipe': "SpecialFileError: 'src/pipe' is a special file",
    'a filter of your own': [('src', '0o40755'), ('src/a.txt', '0o100600'), ('src/sub', '0o40755'), ('src/sub/b.bin', '0o100600')],
    'no such filter': "ValueError: filter 'none' not found",
    'append': (True, b'abc', 1.5, '\xfc', ['mtime', 'path', 'uname']),
    'a time kept in full': 1700000000.25,
    'a hard link': (True, '0o100644'),
    'outside': ('OutsideDestinationError', 'OutsideDestinationError', [('abs', '0o100644')]),
    'a link outside': ('LinkOutsideDestinationError', 'AbsoluteLinkError'),
    'a device': 'SpecialFileError',
    'no dirs made outside': False,
    'is_tarfile': [True, True, False],
    'not an archive': 'ReadError: file could not be opened successfully:',
    'make_archive': ['made.tar', 'made.tar.gz'],
    'unpack_archive': ([('sub', '0o40755'), ('sub/b.bin', '0o100755')], True),
    'list': 'sub/ \nsub/b.bin \n',
    'gone': False,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

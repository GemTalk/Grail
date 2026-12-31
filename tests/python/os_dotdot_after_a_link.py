"""A path with ``..`` after a link: the system follows the link, then goes to the
parent of where it led.  GemStone's own file calls take ``link/..`` out of the text
of the path first, so open() and os.mkdir made ``link/../name`` beside the link
instead of beside what it points to.  CPython's test_tarfile found it: the check
that keeps an archive inside its destination depends on the difference (#3771).

Each call goes through ``here/link``, a link to ``far/away``, so that the parent
is ``far``.  A file of the same name in ``here`` must stay as it is.
"""
import os
import pathlib
import shutil
import tempfile


def tree(top):
    found = []
    for folder, names, files in os.walk(top):
        for name in names + files:
            found.append(os.path.relpath(os.path.join(folder, name), top))
    return sorted(found)


def read(path):
    with open(path) as f:
        return f.read()


r = {}
start = os.getcwd()
top = os.path.realpath(tempfile.mkdtemp())
try:
    os.chdir(top)
    os.makedirs('here')
    os.makedirs('far/away')
    os.symlink(os.path.join(top, 'far', 'away'), 'here/link')
    for where in ('here', 'far'):
        with open(where + '/same', 'w') as f:
            f.write(where)
        with open(where + '/gone', 'w') as f:
            f.write(where)
        os.mkdir(where + '/empty')

    up = 'here/link/..'
    r['read'] = read(up + '/same')
    r['read absolute'] = read(os.path.join(top, up, 'same'))
    r['read bytes path'] = read(os.fsencode(up + '/same'))
    r['read pathlib'] = pathlib.Path(up, 'same').read_text()
    with open(up + '/same', 'a') as f:
        f.write('+')
    r['append'] = read('here/same'), read('far/same')
    with open(up + '/new', 'w') as f:
        f.write('new')
    with open(up + '/new2', 'xb') as f:
        r['the name is as given'] = f.name
    fd = os.open(up + '/new3', os.O_CREAT | os.O_WRONLY)
    os.close(fd)
    r['created'] = tree('.')
    os.mkdir(up + '/folder')
    os.makedirs(up + '/deep/er')
    r['folders'] = tree('.')
    os.rename(up + '/new', up + '/renamed')
    os.replace(up + '/new2', 'here/moved')
    os.remove(up + '/gone')
    os.rmdir(up + '/empty')
    r['moved and removed'] = tree('.')
    shutil.copyfile(up + '/same', up + '/copy')
    r['copied'] = os.path.exists('far/copy'), os.path.exists('here/copy')
    r['listdir'] = sorted(os.listdir(up)) == sorted(os.listdir('far'))
    r['stat'] = os.path.samefile(up, 'far'), os.path.samefile(up, 'here')

    # Without a link the parent is the one the text names.
    r['plain'] = read('here/../far/same'), read('./here/../here/same')
    os.chdir('here')
    r['from the parent'] = read('../far/same')
    with open('../at_top', 'w') as f:
        f.write('t')
    os.mkdir('..names')
    with open('..names/a..b', 'w') as f:
        f.write('dots in a name')
    r['dots in a name'] = read('..names/a..b'), os.path.exists(os.path.join(top, 'at_top'))

    def attempt(f, *args):
        try:
            return f(*args)
        except OSError as e:
            return type(e).__name__, e.filename

    r['refused'] = [
        attempt(open, 'none/../same'), attempt(os.mkdir, 'none/../x'),
        attempt(os.remove, 'same/../same'), attempt(os.rmdir, 'none/../..names')]
    r['still there'] = read('same')
finally:
    os.chdir(start)
    shutil.rmtree(top)

EXPECTED = {
    'read': 'far',
    'read absolute': 'far',
    'read bytes path': 'far',
    'read pathlib': 'far',
    'append': ('here', 'far+'),
    'the name is as given': 'here/link/../new2',
    'created': ['far', 'far/away', 'far/empty', 'far/gone', 'far/new', 'far/new2', 'far/new3', 'far/same', 'here', 'here/empty', 'here/gone', 'here/link', 'here/same'],
    'folders': ['far', 'far/away', 'far/deep', 'far/deep/er', 'far/empty', 'far/folder', 'far/gone', 'far/new', 'far/new2', 'far/new3', 'far/same', 'here', 'here/empty', 'here/gone', 'here/link', 'here/same'],
    'moved and removed': ['far', 'far/away', 'far/deep', 'far/deep/er', 'far/folder', 'far/new3', 'far/renamed', 'far/same', 'here', 'here/empty', 'here/gone', 'here/link', 'here/moved', 'here/same'],
    'copied': (True, False),
    'listdir': True,
    'stat': (True, False),
    'plain': ('far+', 'here'),
    'from the parent': 'far+',
    'dots in a name': ('dots in a name', True),
    'refused': [('FileNotFoundError', 'none/../same'), ('FileNotFoundError', 'none/../x'), ('NotADirectoryError', 'same/../same'), ('FileNotFoundError', 'none/../..names')],
    'still there': 'here',
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

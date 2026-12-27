"""open() and io.FileIO act on a path with $ or a double quote as written,
as CPython's do (#2781).

GemStone's server-file primitives pass a path through HostExpandFileName,
which replaces $NAME and ${NAME} with an environment variable (nothing when
it is unset) and drops double quotes.  So open('"dq".txt', 'w') wrote
dq.txt, open('a$b', 'w') wrote a, and a read opened whichever of those was
there.  os.mkdir, remove, rmdir and rename take such a path to the C library
since #2781's first part (os_shell_expanded_paths.py); this is open()'s half.

Each row runs in a fresh directory that holds a decoy at every name the
expansion reaches -- dq.txt, a, e -- and shows what is left there, so a row
that wrote or read the wrong file shows it.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
OpenShellExpandedPathsTestCase asserts is empty.
"""

import io
import os
import pathlib
import shutil
import sys
import tempfile

r = {}

DECOYS = ('dq.txt', 'a', 'e')


class Scratch:
    """A fresh directory with a decoy file at each name an expansion
    reaches; listing() is what is in it, with each decoy's text."""

    def __enter__(self):
        self.dir = tempfile.mkdtemp()
        for name in DECOYS:
            fd = os.open(os.path.join(self.dir, name), os.O_CREAT | os.O_WRONLY, 0o644)
            os.write(fd, b'decoy')
            os.close(fd)
        return self

    def path(self, name):
        return os.path.join(self.dir, name)

    def listing(self):
        found = []
        for name in sorted(os.listdir(self.dir)):
            full = os.path.join(self.dir, name)
            if os.path.isdir(full):
                found.append(name + '/')
            else:
                fd = os.open(full, os.O_RDONLY)
                try:
                    found.append('%s=%r' % (name, os.read(fd, 100)))
                finally:
                    os.close(fd)
        return found

    def __exit__(self, *exc):
        shutil.rmtree(self.dir)
        return False


def outcome(thunk):
    # The answer, or the exception by class and errno (with the file's
    # base name, which a fresh directory makes differ from run to run).
    try:
        return thunk()
    except OSError as e:
        name = e.filename
        if isinstance(name, bytes):
            name = os.path.basename(name)
        elif isinstance(name, str):
            name = os.path.basename(name)
        return '%s errno=%s filename=%r' % (type(e).__name__, e.errno, name)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def row(label, body):
    """Run body(scratch) in a fresh scratch directory: its answer, then the
    directory's listing."""
    try:
        with Scratch() as s:
            got = outcome(lambda: body(s))
            r[label] = repr([got, s.listing()])
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def make(s, name, data=b'mine'):
    fd = os.open(s.path(name), os.O_CREAT | os.O_WRONLY, 0o644)
    os.write(fd, data)
    os.close(fd)


def write_text(name, mode='w'):
    def body(s):
        with open(s.path(name), mode) as f:
            f.write('new')
        return None
    return body


def read_text(name, mode='r'):
    def body(s):
        make(s, name)
        with open(s.path(name), mode) as f:
            return f.read()
    return body


row('open w a quoted name', write_text('"dq".txt'))
row('open w a $ name', write_text('a$b'))
row('open w a ${HOME} name', write_text('e${HOME}'))


def write_binary(s):
    with open(s.path('"dq".txt'), 'wb') as f:
        f.write(b'new')


row('open wb a quoted name', write_binary)
row('open r a quoted name', read_text('"dq".txt'))
row('open rb a $ name', read_text('a$b', 'rb'))


def append(s):
    make(s, 'a$b', b'one')
    with open(s.path('a$b'), 'a') as f:
        f.write('two')
    return None


row('open a appends to the $ name', append)


def read_plus(s):
    make(s, '"dq".txt', b'abc')
    with open(s.path('"dq".txt'), 'r+') as f:
        f.seek(1)
        f.write('X')
        f.seek(0)
        return f.read()


row('open r+ seeks and writes the quoted name', read_plus)


def exclusive_existing(s):
    make(s, 'a$b')
    open(s.path('a$b'), 'x').close()


row('open x of an existing $ name', exclusive_existing)


def exclusive_new(s):
    with open(s.path('"dq".txt'), 'x') as f:
        f.write('x')


row('open x of a new quoted name', exclusive_new)
row('open r of a missing $ name', lambda s: open(s.path('a$missing')).read())
row('open r of a missing quoted name', lambda s: open(s.path('"dq"')).read())


def directory(s):
    os.mkdir(s.path('d$e'))
    open(s.path('d$e')).read()


row('open of a $ directory', directory)


def names(s):
    with open(s.path('"dq".txt'), 'w') as f:
        text = (os.path.basename(f.name), f.mode)
    with open(s.path('"dq".txt'), 'rb') as f:
        binary = (os.path.basename(f.name), f.mode)
    with open(s.path('"dq".txt'), 'rb', buffering=0) as f:
        raw = (os.path.basename(f.name), f.mode, f.read())
    return [text, binary, raw]


row('the file name and mode are as given', names)


def bytes_path(s):
    with open(os.fsencode(s.path('a$b')), 'wb') as f:
        f.write(b'bytes')
        name = os.path.basename(f.name)
    return name


row('open of a bytes $ path', bytes_path)


def fileio(s):
    with io.FileIO(s.path('"dq".txt'), 'w') as f:
        f.write(b'raw')
        made = (os.path.basename(f.name), f.mode, f.closefd)
    with io.FileIO(s.path('"dq".txt')) as f:
        return [made, f.read(), f.readable(), f.writable()]


row('io.FileIO of a quoted name', fileio)
row('io.FileIO of a missing $ name',
    lambda s: io.FileIO(s.path('a$missing')))


def fileio_directory(s):
    os.mkdir(s.path('d"q"'))
    io.FileIO(s.path('d"q"'))


row('io.FileIO of a quoted directory', fileio_directory)


def with_opener(s):
    seen = []

    def opener(path, flags):
        seen.append(os.path.basename(path))
        return os.open(path, flags, 0o644)
    with open(s.path('a$b'), 'w', opener=opener) as f:
        f.write('opened')
    return seen


row('an opener gets the $ path as given', with_opener)


def pathlib_text(s):
    p = pathlib.Path(s.path('"dq".txt'))
    p.write_text('via pathlib')
    return p.read_text()


row('pathlib write_text and read_text', pathlib_text)


def copy(s):
    make(s, 'src', b'copied')
    shutil.copyfile(s.path('src'), s.path('a$b'))
    shutil.copy(s.path('a$b'), s.path('"dq".txt'))
    return None


row('shutil.copyfile and copy onto such names', copy)


def plain(s):
    with open(s.path('plain.txt'), 'w') as f:
        f.write('plain')
    with open(s.path('plain.txt')) as f:
        return f.read()


row('a plain name (control)', plain)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a plain name (control)': '[\'plain\', ["a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'", "plain.txt=b\'plain\'"]]',
    'an opener gets the $ path as given': '[[\'a$b\'], ["a=b\'decoy\'", "a$b=b\'opened\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'io.FileIO of a missing $ name': '["FileNotFoundError errno=2 filename=\'a$missing\'", ["a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'io.FileIO of a quoted directory': '[\'IsADirectoryError errno=21 filename=\\\'d"q"\\\'\', ["a=b\'decoy\'", \'d"q"/\', "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'io.FileIO of a quoted name': '[[(\'"dq".txt\', \'wb\', True), b\'raw\', True, False], [\'"dq".txt=b\\\'raw\\\'\', "a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open a appends to the $ name': '[None, ["a=b\'decoy\'", "a$b=b\'onetwo\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open of a $ directory': '["IsADirectoryError errno=21 filename=\'d$e\'", ["a=b\'decoy\'", \'d$e/\', "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open of a bytes $ path': '[b\'a$b\', ["a=b\'decoy\'", "a$b=b\'bytes\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open r a quoted name': '[\'mine\', [\'"dq".txt=b\\\'mine\\\'\', "a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open r of a missing $ name': '["FileNotFoundError errno=2 filename=\'a$missing\'", ["a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open r of a missing quoted name': '[\'FileNotFoundError errno=2 filename=\\\'"dq"\\\'\', ["a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open r+ seeks and writes the quoted name': '[\'aXc\', [\'"dq".txt=b\\\'aXc\\\'\', "a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open rb a $ name': '[b\'mine\', ["a=b\'decoy\'", "a$b=b\'mine\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open w a $ name': '[None, ["a=b\'decoy\'", "a$b=b\'new\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open w a ${HOME} name': '[None, ["a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'", "e${HOME}=b\'new\'"]]',
    'open w a quoted name': '[None, [\'"dq".txt=b\\\'new\\\'\', "a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open wb a quoted name': '[None, [\'"dq".txt=b\\\'new\\\'\', "a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open x of a new quoted name': '[None, [\'"dq".txt=b\\\'x\\\'\', "a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'open x of an existing $ name': '["FileExistsError errno=17 filename=\'a$b\'", ["a=b\'decoy\'", "a$b=b\'mine\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'pathlib write_text and read_text': '[\'via pathlib\', [\'"dq".txt=b\\\'via pathlib\\\'\', "a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
    'shutil.copyfile and copy onto such names': '[None, [\'"dq".txt=b\\\'copied\\\'\', "a=b\'decoy\'", "a$b=b\'copied\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'", "src=b\'copied\'"]]',
    'the file name and mode are as given': '[[(\'"dq".txt\', \'w\'), (\'"dq".txt\', \'rb\'), (\'"dq".txt\', \'rb\', b\'\')], [\'"dq".txt=b\\\'\\\'\', "a=b\'decoy\'", "dq.txt=b\'decoy\'", "e=b\'decoy\'"]]',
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

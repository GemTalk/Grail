"""open() and io.FileIO() call their ``opener`` to get the descriptor.

An opener stands in for open(2): CPython calls it with the path as given and
the open(2) flags the mode asks for, and makes the file over the descriptor
it answers.  The path is only what the opener is told -- it need not name a
file at all, which is how CPython's tempfile.NamedTemporaryFile opens a
directory's name with an opener that makes the temporary file.  The answer
must be an int (TypeError otherwise) and not negative (ValueError, #27066),
and a descriptor that is not open is EBADF, a directory's EISDIR.

Grail ignored the argument: open() and io.FileIO() never called the opener
and opened the path themselves, so a path the opener would have replaced
raised FileNotFoundError (#3246).  CPython's test_io found it:
CIOTest.test_opener, test_bad_opener_negative_1,
test_bad_opener_other_negative and test_opener_invalid_fd.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import errno
import io
import os
import pathlib
import shutil
import sys
import tempfile

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def message(f):
    """f's exception, as its type name and text."""
    try:
        f()
    except Exception as e:
        return (type(e).__name__, str(e))
    return 'no error'


def os_error(f):
    """f's OSError, as its type name, errno name and whether it names a file."""
    try:
        f()
    except OSError as e:
        return (type(e).__name__, errno.errorcode.get(e.errno), e.filename is not None)
    except Exception as e:
        return type(e).__name__
    return 'no error'


d = tempfile.mkdtemp()
fn = os.path.join(d, 'f')
with open(fn, 'w') as f:
    f.write('egg\n')
missing = os.path.join(d, 'non-existent')


class Recorder:
    """An opener that opens TARGET read-only, whatever it is asked for, and
    records the path and flags of each call."""

    def __init__(self, target=fn):
        self.target = target
        self.calls = []

    def __call__(self, path, flags):
        self.calls.append((path, flags))
        return os.open(self.target, os.O_RDONLY)


def reads_the_opener_descriptor():
    fd = os.open(fn, os.O_RDONLY)
    with open(missing, 'r', encoding='utf-8', opener=lambda p, fl: fd) as f:
        return f.read()


r['open reads the opener descriptor'] = outcome(reads_the_opener_descriptor)


def fileio_reads_the_opener_descriptor():
    fd = os.open(fn, os.O_RDONLY)
    with io.FileIO(missing, opener=lambda p, fl: fd) as f:
        return f.read()


r['FileIO reads the opener descriptor'] = outcome(fileio_reads_the_opener_descriptor)

for label, make in [('open', lambda o: open(missing, 'r', opener=o)),
                    ('FileIO', lambda o: io.FileIO(missing, opener=o))]:
    r[label + ' opener returns a negative'] = [
        message(lambda: make(lambda p, fl: -1)),
        message(lambda: make(lambda p, fl: -2))]
    r[label + ' opener returns a non-int'] = [
        message(lambda: make(lambda p, fl: '3')),
        message(lambda: make(lambda p, fl: 3.0))]
    r[label + ' opener returns a huge int'] = outcome(lambda: make(lambda p, fl: 2 ** 40))


def boom(path, flags):
    raise KeyError('boom')


r['opener raises'] = [message(lambda: open(missing, opener=boom)),
                      message(lambda: io.FileIO(missing, opener=boom))]


def bad_descriptor():
    """A descriptor that was open and is not now, as os_helper.make_bad_fd."""
    f = open(os.path.join(d, 'bad'), 'wb')
    try:
        return f.fileno()
    finally:
        f.close()


r['opener returns a closed descriptor'] = [
    os_error(lambda: open(os.path.join(d, 'foo'), opener=lambda p, fl: bad_descriptor())),
    os_error(lambda: io.FileIO(os.path.join(d, 'foo'), opener=lambda p, fl: bad_descriptor()))]


def directory_descriptor(make):
    """A directory's descriptor is EISDIR, naming the file, and is closed."""
    fds = []

    def opener(path, flags):
        fds.append(os.open(d, os.O_RDONLY))
        return fds[0]
    error = os_error(lambda: make(opener))
    return [error, outcome(lambda: os.close(fds[0]))]


r['opener returns a directory descriptor'] = [
    directory_descriptor(lambda o: open(os.path.join(d, 'foo'), opener=o)),
    directory_descriptor(lambda o: io.FileIO(os.path.join(d, 'foo'), opener=o))]

ACCESS = getattr(os, 'O_ACCMODE', 3)


def flag_parts(flags):
    """open(2) flags as the parts a mode asks for, the same on every POSIX."""
    return (flags & ACCESS, bool(flags & os.O_CREAT), bool(flags & os.O_TRUNC),
            bool(flags & os.O_APPEND), bool(flags & os.O_EXCL),
            bool(flags & getattr(os, 'O_CLOEXEC', 0)))


def flags_for(make, mode):
    rec = Recorder()
    make(mode, rec).close()
    return [os.O_RDONLY, os.O_WRONLY, os.O_RDWR].index(rec.calls[0][1] & ACCESS), flag_parts(rec.calls[0][1])[1:]


MODES = ['r', 'rb', 'r+', 'w', 'wb', 'w+', 'a', 'a+', 'x', 'x+']
r['open flags'] = outcome(lambda: [
    flags_for(lambda m, o: open(os.path.join(d, 'flags'), m, opener=o), m) for m in MODES])
r['FileIO flags'] = outcome(lambda: [
    flags_for(lambda m, o: io.FileIO(os.path.join(d, 'flags'), m.replace('b', ''), opener=o), m)
    for m in MODES])


def path_given(make, path):
    rec = Recorder()
    make(path, rec).close()
    given = rec.calls[0][0]
    return (type(given).__name__, os.fspath(given) == os.fspath(path))


r['open path given'] = [outcome(lambda: path_given(lambda p, o: open(p, opener=o), path))
                        for path in (fn, os.fsencode(fn), pathlib.Path(fn))]
r['FileIO path given'] = [outcome(lambda: path_given(lambda p, o: io.FileIO(p, opener=o), path))
                          for path in (fn, os.fsencode(fn), pathlib.Path(fn))]


def made(make):
    rec = Recorder()
    with make(rec) as f:
        return (type(f).__name__, f.name == missing, f.mode, f.read(), len(rec.calls))


r['open text'] = outcome(lambda: made(lambda o: open(missing, 'r', encoding='utf-8', opener=o)))
r['open binary'] = outcome(lambda: made(lambda o: open(missing, 'rb', opener=o)))
r['open unbuffered'] = outcome(lambda: made(lambda o: open(missing, 'rb', buffering=0, opener=o)))
r['FileIO'] = outcome(lambda: made(lambda o: io.FileIO(missing, opener=o)))


def writes_through(make):
    """The opener replaces a directory's name with a file of its own, as
    tempfile.NamedTemporaryFile's does."""
    target = os.path.join(d, 'written')

    def opener(path, flags):
        return os.open(target, flags, 0o600)
    with make(opener) as f:
        f.write(b'xyz' if 'b' in f.mode else 'xyz')
        named = f.name == d
    with open(target, 'rb') as g:
        return (named, g.read())


r['open writes through the opener'] = outcome(lambda: writes_through(lambda o: open(d, 'w', opener=o)))
r['FileIO writes through the opener'] = outcome(lambda: writes_through(lambda o: io.FileIO(d, 'w', opener=o)))


def refused_before_calling(make):
    rec = Recorder()
    return (message(lambda: make(rec)), len(rec.calls))


r['open closefd=False'] = refused_before_calling(lambda o: open(fn, closefd=False, opener=o))
r['FileIO closefd=False'] = refused_before_calling(lambda o: io.FileIO(fn, closefd=False, opener=o))


def descriptor_ignores_opener(make):
    rec = Recorder()
    fd = os.open(fn, os.O_RDONLY)
    with make(fd, rec) as f:
        return (f.read(), len(rec.calls))


r['open descriptor ignores the opener'] = outcome(lambda: descriptor_ignores_opener(
    lambda fd, o: open(fd, 'rb', opener=o)))
r['FileIO descriptor ignores the opener'] = outcome(lambda: descriptor_ignores_opener(
    lambda fd, o: io.FileIO(fd, opener=o)))


def unbuffered_text():
    rec = Recorder()
    error = message(lambda: open(fn, 'r', buffering=0, opener=rec))
    return (error, len(rec.calls))


r['open unbuffered text'] = outcome(unbuffered_text)

shutil.rmtree(d)

EXPECTED = {
    'FileIO': ('FileIO', True, 'rb', b'egg\n', 1),
    'FileIO closefd=False': (('ValueError', 'Cannot use closefd=False with file name'), 0),
    'FileIO descriptor ignores the opener': (b'egg\n', 0),
    'FileIO flags': [(0, (False, False, False, False, True)), (0, (False, False, False, False, True)), (2, (False, False, False, False, True)), (1, (True, True, False, False, True)), (1, (True, True, False, False, True)), (2, (True, True, False, False, True)), (1, (True, False, True, False, True)), (2, (True, False, True, False, True)), (1, (True, False, False, True, True)), (2, (True, False, False, True, True))],
    'FileIO opener returns a huge int': 'OverflowError',
    'FileIO opener returns a negative': [('ValueError', 'opener returned -1'), ('ValueError', 'opener returned -2')],
    'FileIO opener returns a non-int': [('TypeError', 'expected integer from opener'), ('TypeError', 'expected integer from opener')],
    'FileIO path given': [('str', True), ('bytes', True), ('PosixPath', True)],
    'FileIO reads the opener descriptor': b'egg\n',
    'FileIO writes through the opener': (True, b'xyz'),
    'open binary': ('BufferedReader', True, 'rb', b'egg\n', 1),
    'open closefd=False': (('ValueError', 'Cannot use closefd=False with file name'), 0),
    'open descriptor ignores the opener': (b'egg\n', 0),
    'open flags': [(0, (False, False, False, False, True)), (0, (False, False, False, False, True)), (2, (False, False, False, False, True)), (1, (True, True, False, False, True)), (1, (True, True, False, False, True)), (2, (True, True, False, False, True)), (1, (True, False, True, False, True)), (2, (True, False, True, False, True)), (1, (True, False, False, True, True)), (2, (True, False, False, True, True))],
    'open opener returns a huge int': 'OverflowError',
    'open opener returns a negative': [('ValueError', 'opener returned -1'), ('ValueError', 'opener returned -2')],
    'open opener returns a non-int': [('TypeError', 'expected integer from opener'), ('TypeError', 'expected integer from opener')],
    'open path given': [('str', True), ('bytes', True), ('str', True)],
    'open reads the opener descriptor': 'egg\n',
    'open text': ('TextIOWrapper', True, 'r', 'egg\n', 1),
    'open unbuffered': ('FileIO', True, 'rb', b'egg\n', 1),
    'open unbuffered text': (('ValueError', "can't have unbuffered text I/O"), 1),
    'open writes through the opener': (True, b'xyz'),
    'opener raises': [('KeyError', "'boom'"), ('KeyError', "'boom'")],
    'opener returns a closed descriptor': [('OSError', 'EBADF', False), ('OSError', 'EBADF', False)],
    'opener returns a directory descriptor': [[('IsADirectoryError', 'EISDIR', True), 'OSError'], [('IsADirectoryError', 'EISDIR', True), 'OSError']],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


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

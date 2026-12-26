"""A file's seek(), read() and their kin take an integer, or an object with
``__index__``, and refuse anything else with TypeError.

CPython converts each size and offset argument as an index: a float, a str
or a list is a TypeError, True is 1, and an object whose ``__index__``
answers an int is that int.  A text file's seek() is the exception: its
cookie is compared with 0 and goes through int(), so seek(1.5) goes to 1.

Grail handed the argument of a file that open() returned straight to the
GsFile under it, so ``f.seek(0.0)`` or ``f.read(2.0)`` ended the program
with a Smalltalk OutOfRange that no ``except`` can catch, and a str argument
with an ArgumentTypeError (#3245).  CPython's test_io found it:
test_raw_file_io and test_buffered_file_io both check
``assertRaises(TypeError, f.seek, 0.0)``.  The seek rows beside it (a
negative position or whence, a relative seek on a text file, a seek from the
end just after a write) are lseek's and the buffered and text files' own
refusals, which Grail answered with one ValueError or not at all.

Each row is one method on one kind of file, called with each argument in
ARGS; an outcome is what the call answered, or its exception's type name.
io.BytesIO and io.StringIO already refused as CPython does, and are checked
as CONTROLS.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import io
import os
import shutil
import sys
import tempfile

r = {}


class Idx:
    def __index__(self):
        return 1


ARGS = [('float', 0.0), ('fraction', 1.5), ('str', '1'), ('list', []),
        ('__index__', Idx()), ('True', True)]


def outcome(f):
    """f's answer, or its exception's type name.  truncate() answers the
    very object it was given, so an Idx answer is recorded by its name."""
    try:
        got = f()
    except Exception as e:
        return type(e).__name__
    return 'Idx' if isinstance(got, Idx) else got


d = tempfile.mkdtemp()
fn = os.path.join(d, 'f')


def fresh(mode, buffering=-1):
    with open(fn, 'wb') as f:
        f.write(b'hello\nworld\n')
    return open(fn, mode, buffering=buffering)


KINDS = [
    ('raw', lambda: fresh('r+b', 0)),
    ('buffered reader', lambda: fresh('rb')),
    ('buffered random', lambda: fresh('r+b')),
    ('buffered writer', lambda: fresh('wb')),
    ('text', lambda: fresh('r+')),
    ('BytesIO', lambda: io.BytesIO(b'hello\nworld\n')),
    ('StringIO', lambda: io.StringIO('hello\nworld\n')),
]

CALLS = [
    ('seek', lambda f, a: f.seek(a)),
    ('seek whence', lambda f, a: f.seek(0, a)),
    ('read', lambda f, a: f.read(a)),
    ('readline', lambda f, a: f.readline(a)),
    ('readlines', lambda f, a: f.readlines(a)),
    ('truncate', lambda f, a: f.truncate(a)),
    ('read1', lambda f, a: f.read1(a)),
    ('peek', lambda f, a: f.peek(a)),
]

for kind, make in KINDS:
    for name, call in CALLS:
        row = []
        for _, a in ARGS:
            f = make()
            try:
                row.append(outcome(lambda: call(f, a)))
            finally:
                f.close()
        r['%s %s' % (kind, name)] = row


def message(f):
    """The message of the exception f raises, or what it answered instead."""
    try:
        return f()
    except Exception as e:
        return str(e)


def seek_messages():
    f = fresh('rb', 0)
    try:
        return [message(lambda: f.seek(0.0)), message(lambda: f.seek('1')),
                message(lambda: f.seek(0, 0.0))]
    finally:
        f.close()


r['raw seek messages'] = seek_messages()


def text_seek_lands():
    """A text file's seek() takes its cookie through int(), as CPython's
    does: seek(1.5) goes to 1 and answers 1.5; a cookie that cannot be
    compared with 0 is a TypeError."""
    f = fresh('r')
    try:
        return [f.seek(1.5), f.tell(), f.read(3), outcome(lambda: f.seek(Idx())),
                f.seek(True), f.tell()]
    finally:
        f.close()


r['text seek lands'] = text_seek_lands()


def seek_edges(make):
    """seek() with a negative whence, a negative position, and nonzero
    relative offsets: a text file refuses those, as its cookie is opaque."""
    out = []
    for args in ((0, -1), (-1,), (1, 1), (-1, 1), (1, 2), (0, 1), (0, 2)):
        f = make()
        try:
            out.append(outcome(lambda: f.seek(*args)))
        finally:
            f.close()
    return out


for kind, make in KINDS:
    r['%s seek edges' % kind] = seek_edges(make)


def end_relative_after_write():
    """A seek from the end counts what was just written, buffered or not."""
    out = []
    for mode, buffering in (('wb', 0), ('wb', -1), ('w+b', -1), ('w+', -1)):
        with open(fn, mode, buffering=buffering) as f:
            f.write(b'abcdef' if 'b' in mode else 'abcdef')
            out.append((outcome(lambda: f.seek(-2, 2)), f.seek(0, 2), f.tell()))
    return out


r['end-relative after a write'] = end_relative_after_write()

shutil.rmtree(d)

EXPECTED = {
    'BytesIO peek': ['AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError'],
    'BytesIO read': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'BytesIO read1': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'BytesIO readline': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'BytesIO readlines': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'TypeError', [b'hello\n']],
    'BytesIO seek': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 1, 1],
    'BytesIO seek edges': ['ValueError', 'ValueError', 1, 0, 13, 0, 12],
    'BytesIO seek whence': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 0, 0],
    'BytesIO truncate': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 1, 1],
    'StringIO peek': ['AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError'],
    'StringIO read': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'h', 'h'],
    'StringIO read1': ['AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError'],
    'StringIO readline': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'h', 'h'],
    'StringIO readlines': ['TypeError', 'TypeError', 'TypeError', 'TypeError', ['hello\n'], ['hello\n']],
    'StringIO seek': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 1, 1],
    'StringIO seek edges': ['ValueError', 'ValueError', 'OSError', 'OSError', 'OSError', 0, 12],
    'StringIO seek whence': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 0, 0],
    'StringIO truncate': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 1, 1],
    'buffered random peek': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'hello\nworld\n', b'hello\nworld\n'],
    'buffered random read': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'buffered random read1': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'buffered random readline': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'buffered random readlines': ['TypeError', 'TypeError', 'TypeError', 'TypeError', [b'hello\n'], [b'hello\n']],
    'buffered random seek': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 1, 1],
    'buffered random seek edges': ['ValueError', 'OSError', 1, 'OSError', 13, 0, 12],
    'buffered random seek whence': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 0, 0],
    'buffered random truncate': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'Idx', True],
    'buffered reader peek': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'hello\nworld\n', b'hello\nworld\n'],
    'buffered reader read': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'buffered reader read1': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'buffered reader readline': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'buffered reader readlines': ['TypeError', 'TypeError', 'TypeError', 'TypeError', [b'hello\n'], [b'hello\n']],
    'buffered reader seek': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 1, 1],
    'buffered reader seek edges': ['ValueError', 'OSError', 1, 'OSError', 13, 0, 12],
    'buffered reader seek whence': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 0, 0],
    'buffered reader truncate': ['UnsupportedOperation', 'UnsupportedOperation', 'UnsupportedOperation', 'UnsupportedOperation', 'UnsupportedOperation', 'UnsupportedOperation'],
    'buffered writer peek': ['AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError'],
    'buffered writer read': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'UnsupportedOperation', 'UnsupportedOperation'],
    'buffered writer read1': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'UnsupportedOperation', 'UnsupportedOperation'],
    'buffered writer readline': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'UnsupportedOperation', 'UnsupportedOperation'],
    'buffered writer readlines': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'UnsupportedOperation', 'UnsupportedOperation'],
    'buffered writer seek': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 1, 1],
    'buffered writer seek edges': ['ValueError', 'OSError', 1, 'OSError', 1, 0, 0],
    'buffered writer seek whence': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 0, 0],
    'buffered writer truncate': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'Idx', True],
    'end-relative after a write': [(4, 6, 6), (4, 6, 6), (4, 6, 6), ('UnsupportedOperation', 6, 6)],
    'raw peek': ['AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError'],
    'raw read': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'raw read1': ['AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError'],
    'raw readline': ['TypeError', 'TypeError', 'TypeError', 'TypeError', b'h', b'h'],
    'raw readlines': ['TypeError', 'TypeError', 'TypeError', 'TypeError', [b'hello\n'], [b'hello\n']],
    'raw seek': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 1, 1],
    'raw seek edges': ['OSError', 'OSError', 1, 'OSError', 13, 0, 12],
    'raw seek messages': ["'float' object cannot be interpreted as an integer", "'str' object cannot be interpreted as an integer", "'float' object cannot be interpreted as an integer"],
    'raw seek whence': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 0, 0],
    'raw truncate': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'Idx', True],
    'text peek': ['AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError'],
    'text read': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'h', 'h'],
    'text read1': ['AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError', 'AttributeError'],
    'text readline': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'h', 'h'],
    'text readlines': ['TypeError', 'TypeError', 'TypeError', 'TypeError', ['hello\n'], ['hello\n']],
    'text seek': [0.0, 1.5, 'TypeError', 'TypeError', 'TypeError', True],
    'text seek edges': ['ValueError', 'ValueError', 'UnsupportedOperation', 'UnsupportedOperation', 'UnsupportedOperation', 0, 12],
    'text seek lands': [1.5, 1, 'ell', 'TypeError', True, 1],
    'text seek whence': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 0, 0],
    'text truncate': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'Idx', True],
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

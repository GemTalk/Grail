"""io's refusals over a buffer that cannot write.

EXPECTED is CPython 3.14's output: run this file with --emit to print it.
IoUnwritableBufferTestCase compares every row.
"""

import io
import sys

r = {}


def check(label, fn):
    r[label] = outcome(fn)


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__


class ReadOnly(io.BytesIO):
    writable = io.BufferedIOBase.writable
    write = io.BufferedIOBase.write


class Counts(io.BytesIO):
    writes = 0

    def write(self, b):
        self.writes += 1
        return super().write(b)


def own_write():
    b = Counts(b'abc')
    b.seek(0, 2)
    b.writelines([b'd', b'e'])
    n = b.writes
    b.write(b'f')
    return [n, b.writes, b.getvalue()]


class Borrows(io.BytesIO):
    detach = io.BufferedIOBase.detach
    read1 = io.BufferedIOBase.read1


def text_over(buffer):
    t = io.TextIOWrapper(buffer, 'ascii')
    return [t.writable(), t.read(1), outcome(lambda: t.write('x')),
            outcome(lambda: t.write('')), t.read(), outcome(t.close)]


def raw_read_only():
    import tempfile
    with tempfile.NamedTemporaryFile() as f:
        with open(f.name, 'rb') as b:
            t = io.TextIOWrapper(b, 'ascii')
            return [t.writable(), outcome(lambda: t.write('x'))]


check('text over an unwritable buffer', lambda: text_over(ReadOnly(b'abc')))
check('text over a file open for reading', raw_read_only)
check('text over a writable buffer', lambda: text_over(io.BytesIO(b'abc'))[:3])
check('BytesIO does not call its write', own_write)
check('a borrowed write', lambda: ReadOnly().write(b'x'))
check('a borrowed detach and read1', lambda: [
    outcome(lambda: Borrows().detach()), outcome(lambda: Borrows().read1())])


EXPECTED = {
    'text over an unwritable buffer': [False, 'a', 'UnsupportedOperation', 'UnsupportedOperation', 'bc', None],
    'text over a file open for reading': [False, 'UnsupportedOperation'],
    'text over a writable buffer': [True, 'a', 1],
    'BytesIO does not call its write': [0, 1, b'abcdef'],
    'a borrowed write': 'UnsupportedOperation',
    'a borrowed detach and read1': ['UnsupportedOperation', 'UnsupportedOperation'],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)

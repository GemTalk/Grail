"""os.write takes any buffer, and BytesIO.read1 does not call a subclass's read.

Two things CPython's test_io found:

* ``os.write(fd, data)`` reads data as any buffer (``y*''): an array.array or
  a ctypes value as well as bytes, bytearray and memoryview.  Grail's took
  only the last three, so _pyio's FileIO, which hands its argument straight
  to os.write, refused an array (PyIOTest.test_array_writes).

* ``BytesIO.read1(n)`` is BytesIO's own read.  Grail's sent ``self.read(n)``,
  so a subclass's read ran inside it: test_io's MemviewBytesIO wraps both
  read and read1 around super() and got its own read's answer back from
  ``super().read1`` (CTextIOWrapperTest and PyTextIOWrapperTest
  test_read_byteslike).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import _pyio
import array
import ctypes
import io
import os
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


d = tempfile.mkdtemp()


def written(data):
    """What os.write answers for data, and the bytes the file then holds."""
    def f():
        p = os.path.join(d, 'w')
        fd = os.open(p, os.O_WRONLY | os.O_CREAT | os.O_TRUNC)
        try:
            n = os.write(fd, data)
        finally:
            os.close(fd)
        with open(p, 'rb') as g:
            return (n, g.read())
    return outcome(f)


r['os.write of bytes, bytearray and a memoryview'] = [
    written(b'ab'), written(bytearray(b'cd')), written(memoryview(b'ef'))]
r['os.write of an array'] = [
    written(array.array('b', b'xy')), written(array.array('B', [1, 2, 3]))]
r['os.write of an array of ints'] = written(array.array('i', [0x01020304]))
r['os.write of a memoryview of an array'] = written(
    memoryview(array.array('h', [1, 2])))
r['os.write of a ctypes value'] = written(ctypes.c_uint16(0x0102))


def refused(data):
    """os.write's error for data, on a descriptor this program opened."""
    fd = os.open(os.path.join(d, 'n'), os.O_WRONLY | os.O_CREAT | os.O_TRUNC)
    try:
        return message(lambda: os.write(fd, data))
    finally:
        os.close(fd)


r['os.write of no buffer'] = [refused(v) for v in ('text', 5, None, [1])]


def pyio_writes():
    p = os.path.join(d, 'p')
    with _pyio.FileIO(p, 'w') as f:
        n = f.write(array.array('i', [7, 8]))
    with open(p, 'rb') as g:
        return (n, len(g.read()))


r["_pyio's FileIO writes an array"] = outcome(pyio_writes)


class Logged(io.BytesIO):
    """A BytesIO whose read records each call."""

    def __init__(self, data):
        super().__init__(data)
        self.calls = []

    def read(self, n=-1):
        self.calls.append(n)
        return super().read(n)


def read1_alone():
    b = Logged(b'abcdef')
    return (b.read1(2), b.read1(), b.read1(-1), b.calls)


r["read1 does not call a subclass's read"] = outcome(read1_alone)


def read1_args():
    b = io.BytesIO(b'abcdef')
    return (b.read1(None), b.seek(0), b.read1(-5), b.seek(0), b.read1(0),
            message(lambda: b.read1('2')))


r['read1 sizes'] = outcome(read1_args)


def _to_memoryview(buf):
    arr = array.array('i')
    idx = len(buf) - len(buf) % arr.itemsize
    arr.frombytes(buf[:idx])
    return memoryview(arr)


class MemviewBytesIO(io.BytesIO):
    """test_io's: read and read1 answer memoryviews over an array of ints."""

    def read1(self, len_):
        return _to_memoryview(super().read1(len_))

    def read(self, len_):
        return _to_memoryview(super().read(len_))


def byteslike_text():
    t = io.TextIOWrapper(MemviewBytesIO(b'Just some random string\n'), 'utf-8')
    return t.read(200)


r["test_io's test_read_byteslike"] = outcome(byteslike_text)

shutil.rmtree(d)


EXPECTED = {
    "_pyio's FileIO writes an array": (8, 8),
    'os.write of a ctypes value': (2, b'\x02\x01'),
    'os.write of a memoryview of an array': (4, b'\x01\x00\x02\x00'),
    'os.write of an array': [(2, b'xy'), (3, b'\x01\x02\x03')],
    'os.write of an array of ints': (4, b'\x04\x03\x02\x01'),
    'os.write of bytes, bytearray and a memoryview': [(2, b'ab'), (2, b'cd'), (2, b'ef')],
    'os.write of no buffer': [('TypeError', "a bytes-like object is required, not 'str'"), ('TypeError', "a bytes-like object is required, not 'int'"), ('TypeError', "a bytes-like object is required, not 'NoneType'"), ('TypeError', "a bytes-like object is required, not 'list'")],
    "read1 does not call a subclass's read": (b'ab', b'cdef', b'', []),
    'read1 sizes': (b'abcdef', 0, b'abcdef', 0, b'', ('TypeError', "argument should be integer or None, not 'str'")),
    "test_io's test_read_byteslike": 'Just some random string\n',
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

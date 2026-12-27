"""ctypes.resize grows a value's own buffer, and memoryview() of a value is it.

CPython's test_io builds every "bytes-like object with no sequence methods"
it reads into and writes from this way:

    obj = EmptyStruct()              # a Structure with no fields
    ctypes.resize(obj, len(data))
    memoryview(obj).cast("B")[:] = data

Grail's ctypes raised NotImplementedError for resize, and memoryview(obj)
was a read-only copy, so a write through it could not reach obj.  Ten
test_io tests stopped at the first byteslike() they made.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import ctypes
import io
import sys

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


class EmptyStruct(ctypes.Structure):
    pass


class Point(ctypes.Structure):
    _fields_ = [('x', ctypes.c_int), ('y', ctypes.c_int)]


class Pair(ctypes.Structure):
    _fields_ = [('a', ctypes.c_int * 2)]


def byteslike(data):
    obj = EmptyStruct()
    ctypes.resize(obj, len(data))
    memoryview(obj).cast("B")[:] = data
    return obj


def made():
    obj = byteslike(b'hello')
    return (bytes(obj), ctypes.sizeof(obj), ctypes.sizeof(EmptyStruct),
            len(memoryview(obj).cast('B')))


r["test_io's byteslike"] = outcome(made)


def read_into():
    obj = byteslike(b'.....')
    n = io.BytesIO(b'abcdefg').readinto(obj)
    return (n, bytes(obj))


r['readinto fills it'] = outcome(read_into)


def written():
    out = io.BytesIO()
    return (out.write(byteslike(b'xyz')), out.getvalue())


r['write reads it'] = outcome(written)


def keeps():
    v = ctypes.c_int(7)
    ctypes.resize(v, 8)
    return (ctypes.sizeof(v), ctypes.sizeof(ctypes.c_int), v.value,
            bytes(v)[4:])


r['growing keeps the value and zero-fills'] = outcome(keeps)


def shrinks():
    obj = byteslike(b'abcdefgh')
    ctypes.resize(obj, 3)
    first = (ctypes.sizeof(obj), bytes(obj))
    ctypes.resize(obj, 0)
    return first + (ctypes.sizeof(obj), bytes(obj))


r['shrinking back toward the type size'] = outcome(shrinks)


def fields():
    p = Point(1, 2)
    ctypes.resize(p, 16)
    p.y = 5
    return (p.x, p.y, ctypes.sizeof(p), ctypes.sizeof(Point))


r['a structure keeps its fields'] = outcome(fields)

r['below the type size'] = message(lambda: ctypes.resize(ctypes.c_int(), 2))

r['a from_buffer view is not its own memory'] = message(
    lambda: ctypes.resize(ctypes.c_int.from_buffer(bytearray(4)), 8))

r["a field is not its own memory"] = message(
    lambda: ctypes.resize(Pair().a, 16))

r['no ctypes value'] = [message(lambda a=a: ctypes.resize(a, 8))
                        for a in (5, b'x', None)]

r['a size that is no integer'] = message(
    lambda: ctypes.resize(ctypes.c_int(), 8.0))


def shared():
    v = ctypes.c_int(0)
    m = memoryview(v)
    m.cast('B')[0] = 9
    return (m.readonly, m.nbytes, v.value)


r['memoryview of a value writes through'] = outcome(shared)

r['sizeof of an instance and of other things'] = outcome(lambda: (
    ctypes.sizeof(ctypes.c_int()), ctypes.sizeof(Point()),
    message(lambda: ctypes.sizeof(5)), message(lambda: ctypes.sizeof(int))))


EXPECTED = {
    'a field is not its own memory': ('ValueError', "Memory cannot be resized because this object doesn't own it"),
    'a from_buffer view is not its own memory': ('ValueError', "Memory cannot be resized because this object doesn't own it"),
    'a size that is no integer': ('TypeError', "'float' object cannot be interpreted as an integer"),
    'a structure keeps its fields': (1, 5, 16, 8),
    'below the type size': ('ValueError', 'minimum size is 4'),
    'growing keeps the value and zero-fills': (8, 4, 7, b'\x00\x00\x00\x00'),
    'memoryview of a value writes through': (False, 4, 9),
    'no ctypes value': [('TypeError', 'resize() argument 1 must be _ctypes._CData, not int'), ('TypeError', 'resize() argument 1 must be _ctypes._CData, not bytes'), ('TypeError', 'resize() argument 1 must be _ctypes._CData, not None')],
    'readinto fills it': (5, b'abcde'),
    'shrinking back toward the type size': (3, b'abc', 0, b''),
    'sizeof of an instance and of other things': (4, 8, ('TypeError', 'this type has no size'), ('TypeError', 'this type has no size')),
    "test_io's byteslike": (b'hello', 5, 0, 5),
    'write reads it': (3, b'xyz'),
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

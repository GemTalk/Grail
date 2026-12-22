"""array.array behaves as CPython's, and a buffer consumer releases what it
takes (#2815).

Grail's array is a port of Modules/arraymodule.c: its items live in a
bytearray, and memoryview(a) is the view of that bytearray its __buffer__
exports.  test_array runs it in the conformance nightly; this checks, in CI,
what the port answers -- conversions and their messages, slices, comparison,
pickling, the iterator, _array_reconstructor -- and CPython's export rules:
an array refuses to resize while a view of it is held, and resizes again once
the view is released.

That second rule is what makes the consumers matter.  bytes(x), bytearray(x),
b''.join, BytesIO.write, a bytes search, int(x) and the rest used to take an
exporter's view and drop it, so a Python class's __release_buffer__ never ran
and an array refused to resize until a collection found the view unreachable.
Each consumer is checked here twice: with a Python exporter that counts its
releases, and with an array.  struct.pack_into, readinto and unpack_from used
to refuse a __buffer__ exporter altogether, and pack_into packed a cast view
item by item.

A view of an 'f' or 'd' array has the array's format, as CPython's does, so
it reads, writes, compares and refuses as floats: it used to be a 'B' view,
because Grail's memoryview had no float formats (#2816).

Left out: the 'u' typecode (deprecated, it warns), the format of a 'w'
array's view (CPython's is 'w', a format a memoryview exports but cannot
cast to; Grail's is 'I'), and refcount timing (test_array's
test_free_after_iterating).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import array
import io
import os
import pickle
import struct
import sys
import tempfile
from array import array as A
from collections.abc import MutableSequence

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


# ------------------------------------------------------------- the type

t('typecodes', lambda: array.typecodes)
t('itemsizes', lambda: [(tc, A(tc).itemsize) for tc in array.typecodes if tc != 'u'])
t('names', lambda: (A.__name__, A.__qualname__, A.__module__, array.ArrayType is A,
                    type(iter(A('b'))).__name__, type(iter(A('b'))).__module__))
t('class_getitem', lambda: A[int])
t('mutable sequence', lambda: (isinstance(A('b'), MutableSequence), issubclass(A, MutableSequence)))
t('unhashable', lambda: hash(A('b')))
t('iterator not creatable', lambda: type(iter(A('b')))())

t('repr i', lambda: A('i', [1, -2, 3]))
t('repr d', lambda: A('d', [1.5, -0.0]))
t('repr w', lambda: A('w', 'h\xe9llo'))
t('repr B from bytes', lambda: A('B', b'\x00\xff'))
t('repr empty', lambda: A('q'))


class Sub(A):
    pass


t('subclass repr and slice type', lambda: (repr(Sub('i', [1, 2])),
                                           type(Sub('i', [1, 2])[:1]).__name__,
                                           type(Sub('i', [1]) + Sub('i', [2])).__name__,
                                           type(Sub('i', [1]) * 2).__name__))

# ------------------------------------------------------------- the constructor

t('no args', lambda: A())
t('keywords', lambda: A(typecode='i'))
t('two-char typecode', lambda: A('ii'))
t('bad typecode', lambda: A('x'))
t('non-str typecode', lambda: A(1))
t('three args', lambda: A('i', [], 1))
t('str for b', lambda: A('b', 'ab'))
t('unicode array for i', lambda: A('i', A('w', 'ab')))
t('int for w', lambda: A('w', [1]))
t('long str for w', lambda: A('w', ['ab']))
t('from iterator', lambda: A('h', iter(range(3))))
t('from array', lambda: A('d', A('i', [1, 2])))
t('from bytearray', lambda: A('H', bytearray(b'\x01\x00\x02\x00')))
t('odd bytes', lambda: A('H', b'\x01\x00\x02'))
t('non-iterable', lambda: A('i', 5))

# ------------------------------------------------------------- conversions


def conv(tc, v):
    try:
        return A(tc, [v])[0]
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


t('b', lambda: [conv('b', v) for v in (127, -128, 128, -129, 2**15, 2**63)])
t('B', lambda: [conv('B', v) for v in (255, 256, -1)])
t('h', lambda: [conv('h', v) for v in (2**15 - 1, 2**15, -2**15 - 1)])
t('H', lambda: [conv('H', v) for v in (2**16 - 1, 2**16, -1)])
t('i', lambda: [conv('i', v) for v in (2**31 - 1, 2**31, -2**31 - 1)])
t('I', lambda: [conv('I', v) for v in (2**32 - 1, 2**32, -1, 2**64)])
t('q', lambda: [conv('q', v) for v in (2**63 - 1, 2**63, -2**63 - 1)])
t('Q', lambda: [conv('Q', v) for v in (2**64 - 1, 2**64, -1)])
t('non-int', lambda: [conv('i', v) for v in (1.5, '1', None)])


class Idx:
    def __index__(self):
        return 7


t('__index__', lambda: conv('i', Idx()))
t('f', lambda: [conv('f', v) for v in (0.1, 1e300, -1e300, 3, 'x', 10**400)])
t('d', lambda: [conv('d', v) for v in (0.1, 3, 'x', 10**400)])
t('w', lambda: [conv('w', v) for v in ('a', '', 'ab', 1)])

# ------------------------------------------------------------- the sequence

a10 = lambda: A('i', range(10))
t('getitem', lambda: (a10()[0], a10()[-1], a10()[2:5], a10()[::3], a10()[::-4], a10()[8:2:-2]))
t('getitem out of range', lambda: a10()[10])
t('getitem bad index', lambda: a10()['x'])
t('setitem out of range', lambda: a10().__setitem__(-11, 0))


def setitem_cleared():
    v = A('i', range(4))

    class Clear:
        def __index__(self):
            v.clear()
            return 0

    try:
        v[1] = Clear()
    except IndexError as e:
        return 'IndexError: %s' % e, len(v)


t('setitem clears in __index__', setitem_cleared)


def slices():
    a = a10()
    a[1:3] = A('i', [7, 8, 9])
    b = a10()
    b[::2] = A('i', [0] * 5)
    c = a10()
    del c[1::3]
    d = a10()
    del d[::-2]
    e = a10()
    e[2:2] = A('i', [5])
    f = a10()
    f[8:2:-3] = A('i', [-1, -2])
    return a, b, c, d, e, f


t('slice assign and delete', slices)
t('slice assign list', lambda: a10().__setitem__(slice(0, 1), [1]))
t('slice assign other typecode', lambda: a10().__setitem__(slice(0, 1), A('d', [1.0])))
t('extended slice size', lambda: a10().__setitem__(slice(0, 10, 2), A('i', [1])))


def methods():
    a = A('i', [3, 1, 2])
    a.append(4)
    a.extend([5, 6])
    a.extend(A('i', [7]))
    a.insert(0, 0)
    a.insert(-100, -1)
    a.insert(100, 100)
    p = a.pop(), a.pop(0), a.pop(-2)
    a.remove(2)
    a.reverse()
    return a, p, a.index(1), a.count(1), 3 in a, 99 in a


t('methods', methods)
t('index range', lambda: (A('i', [1, 2, 1, 2]).index(1, 1), A('i', [1, 2, 1, 2]).index(2, -1)))
t('index missing', lambda: A('i', [1]).index(2))
t('remove missing', lambda: A('i', [1]).remove(2))
t('pop empty', lambda: A('i').pop())
t('pop out of range', lambda: A('i', [1]).pop(5))
t('extend list into w', lambda: A('w', 'a').extend(A('i', [1])))
t('byteswap', lambda: [(lambda x: (x.byteswap(), x.tolist())[1])(A(tc, [1, 2])) for tc in 'bhiq'])
t('byteswap d', lambda: (lambda x: (x.byteswap(), x.tobytes())[1])(A('d', [1.0])))
t('tobytes frombytes', lambda: (A('h', [1, -1]).tobytes(),
                                (lambda x: (x.frombytes(b'\x02\x00'), x)[1])(A('h', [1]))))
t('frombytes odd', lambda: A('h').frombytes(b'\x01'))
t('frombytes str', lambda: A('h').frombytes('ab'))
t('tolist fromlist', lambda: (A('d', [1.0]).tolist(), (lambda x: (x.fromlist([2, 3]), x)[1])(A('d'))))


def fromlist_bad():
    a = A('i', [9])
    try:
        a.fromlist([1, 'a'])
    except TypeError as e:
        return str(e), a


t('fromlist bad', fromlist_bad)
t('tounicode', lambda: A('w', 'ab').tounicode())
t('tounicode i', lambda: A('i').tounicode())
t('fromunicode', lambda: (lambda x: (x.fromunicode('cd'), x)[1])(A('w', 'ab')))
t('fromunicode i', lambda: A('i').fromunicode('a'))
t('buffer_info length', lambda: A('i', [1, 2, 3]).buffer_info()[1])
t('sizeof grows', lambda: A('i', range(100)).__sizeof__() > A('i').__sizeof__())

t('concat', lambda: A('i', [1]) + A('i', [2]))
t('concat other typecode', lambda: A('i', [1]) + A('d', [2.0]))
t('concat list', lambda: A('i', [1]) + [2])
t('iadd other', lambda: A('i', [1]).__iadd__(A('d', [2.0])))
t('repeat', lambda: (A('i', [1, 2]) * 2, 2 * A('i', [1]), A('i', [1]) * 0, A('i', [1]) * -1))
t('imul', lambda: (lambda x: (x.__imul__(3), x)[1])(A('b', [1])))

nan = float('nan')
t('compare', lambda: (A('i', [1, 2]) < A('i', [1, 3]), A('i', [1, 2]) <= A('i', [1]),
                      A('b', [1]) == A('B', [1]), A('i', [1]) == A('d', [1.0]),
                      A('d', [nan]) == A('d', [nan]), A('i', [1]) == [1], A('i') == A('d'),
                      A('w', 'ab') > A('w', 'aa'), A('i', [2]) > A('d', [1.5])))
t('compare list', lambda: A('i', [1]) < [2])

# ------------------------------------------------------------- pickling


def pickles():
    out = []
    for a in (A('i', [1, -2]), A('d', [0.5]), A('w', 'h\xe9'), Sub('h', [3])):
        if isinstance(a, Sub):
            a.x = 1
        for proto in range(pickle.HIGHEST_PROTOCOL + 1):
            b = pickle.loads(pickle.dumps(a, proto))
            out.append((proto, b == a, type(b).__name__, getattr(b, 'x', 'none')))
    return out


t('pickle round trips', pickles)


def reduce_shapes():
    a = A('i', [1, 2])
    two = a.__reduce_ex__(2)
    three = a.__reduce_ex__(3)
    return (two[0] is A, two[1], two[2], three[0].__name__, three[1][0] is A, three[1][1:], three[2])


t('reduce_ex shapes', reduce_shapes)

R = array._array_reconstructor
t('reconstructor int', lambda: (R(A, 'l', 13, b'\x00' * 7 + b'\x05'), R(A, 'B', 1, b'\xff'),
                                R(A, 'i', 5, b'\x00\x00\x00\x01'), R(A, 'H', 3, b'\x01\x00')))
t('reconstructor float', lambda: (R(A, 'd', 17, b'?\xf0\x00\x00\x00\x00\x00\x00'),
                                  R(A, 'f', 15, b'?\x80\x00\x00')))
t('reconstructor unicode', lambda: (R(A, 'w', 18, 'ab'.encode('utf-16-le')),
                                    R(A, 'w', 21, 'ab'.encode('utf-32-be'))))
t('reconstructor subclass', lambda: type(R(Sub, 'i', 8, b'\x01\x00\x00\x00')).__name__)


def reconstructor_errors():
    out = []
    for args in (('', 'b', 0, b''), (str, 'b', 0, b''), (A, 'b', '', b''), (A, 'b', 0, ''),
                 (A, '?', 0, b''), (A, 'b', -1, b''), (A, 'b', 22, b''), (A, 'd', 16, b'a'),
                 (A, 'd', 17, b'a'), (A, 'bb', 0, b'')):
        try:
            R(*args)
            out.append('no error')
        except Exception as e:
            out.append('%s: %s' % (type(e).__name__, e))
    return out


t('reconstructor errors', reconstructor_errors)


def iterator():
    a = A('i', [1, 2, 3])
    it = iter(a)
    next(it)
    mid = it.__reduce__()
    b = pickle.loads(pickle.dumps(it))
    rest = list(it)
    done = it.__reduce__()
    a.append(4)
    after = list(it)
    j = iter(A('i', [5, 6, 7]))
    j.__setstate__(-5)
    k = iter(A('i', [5, 6, 7]))
    k.__setstate__(9)
    return (mid[0] is iter, mid[1][0] is a, mid[2], list(b), rest, done[0] is iter, done[1:], after,
            list(j), list(k))


t('iterator', iterator)


def live_iterator():
    a = A('i', [1, 2])
    it = iter(a)
    out = [next(it)]
    a.append(3)
    out.extend(it)
    return out


t('iterator sees appends', live_iterator)

# ------------------------------------------------------------- files


def files():
    a = A('i', [1, 2, 3])
    f = io.BytesIO()
    a.tofile(f)
    f.seek(0)
    b = A('i')
    b.fromfile(f, 2)
    try:
        b.fromfile(f, 2)
    except EOFError as e:
        short = str(e)
    return f.getvalue(), b, short


t('tofile fromfile', files)
t('fromfile not a file', lambda: A('i').fromfile(b'', 1))
t('fromfile negative', lambda: A('i').fromfile(io.BytesIO(), -1))

# ------------------------------------------------------------- exports


def export_refuses_resize():
    a = A('i', [1, 2])
    m = memoryview(a)
    out = [m.format, m.itemsize, m.nbytes, len(m), m.tolist()]
    for name, op in (('append', lambda: a.append(3)), ('extend', lambda: a.extend([3])),
                     ('pop', lambda: a.pop()), ('remove', lambda: a.remove(1)),
                     ('insert', lambda: a.insert(0, 1)), ('frombytes', lambda: a.frombytes(b'\0' * 4)),
                     ('clear', lambda: a.clear()), ('del item', lambda: a.__delitem__(0)),
                     ('del slice', lambda: a.__delitem__(slice(0, 1))),
                     ('grow slice', lambda: a.__setitem__(slice(0, 1), A('i', [7, 8]))),
                     ('empty slice', lambda: a.__setitem__(slice(0, 0), A('i'))),
                     ('iadd', lambda: a.__iadd__(A('i', [3]))), ('imul 2', lambda: a.__imul__(2)),
                     ('imul 1', lambda: a.__imul__(1)),
                     ('same-size slice', lambda: a.__setitem__(slice(0, 1), A('i', [9]))),
                     ('setitem', lambda: a.__setitem__(1, 5))):
        try:
            op()
            out.append((name, 'ok'))
        except BufferError as e:
            out.append((name, 'BufferError: %s' % e))
    out.append(a.tolist())
    m.release()
    a.append(3)
    out.append(a.tolist())
    return out


t('a held view refuses a resize', export_refuses_resize)


def with_view():
    a = A('h', [1, 2])
    with memoryview(a) as m:
        try:
            a.append(3)
        except BufferError as e:
            held = str(e)
        a[0] = 9
        seen = m[0]
    a.append(3)
    return held, seen, a


t('a with view is released at exit', with_view)


def byte_view_writes_through():
    a = A('b', [1, 2])
    m = memoryview(a)
    m[0] = -5
    v = m.cast('B')
    v[1] = 255
    out = a.tolist()
    v.release()
    m.release()
    return out


t('a byte view writes through', byte_view_writes_through)
t('views of the integer typecodes', lambda: [(tc, (lambda m: (m.format, m.itemsize, m.release())[:2])(memoryview(A(tc))))
                                             for tc in 'bBhHiIlLqQ'])


def float_view(tc):
    m = memoryview(A(tc, [1.5, -0.0, 0.1]))
    return m.format, m.itemsize, m.nbytes, len(m), m.tolist(), m[2], m[-2]


t('a view of an f array', lambda: float_view('f'))
t('a view of a d array', lambda: float_view('d'))


def float_view_writes_through(tc):
    a = A(tc, [1.0, 2.0, 3.0])
    m = memoryview(a)
    m[0] = 0.25
    m[1:3] = A(tc, [3.5, -4.0])
    out = [a.tolist()]
    a[2] = 1e300 if tc == 'f' else 5.0
    out.append(m[2])
    for label, op in (('int item', lambda: m.__setitem__(0, 1)),
                      ('str item', lambda: m.__setitem__(0, 'x')),
                      ('too large', lambda: m.__setitem__(0, 1e300)),
                      ('slice of other format', lambda: m.__setitem__(slice(0, 1), A('d' if tc == 'f' else 'f', [1.0]))),
                      ('slice of bytes', lambda: m.__setitem__(slice(0, 1), bytes(m.itemsize)))):
        try:
            op()
            out.append((label, 'ok', a.tolist()))
        except Exception as e:
            out.append((label, '%s: %s' % (type(e).__name__, e)))
    m.release()
    return out


t('an f view writes through', lambda: float_view_writes_through('f'))
t('a d view writes through', lambda: float_view_writes_through('d'))


def float_view_compares():
    nan = float('nan')
    m = memoryview(A('d', [nan]))
    f = memoryview(A('f', [0.5, 0.25]))
    return [m == A('d', [nan]), m == m, m == bytes(m),
            memoryview(A('d', [1.0])) == A('d', [1.0]),
            f == A('d', [0.5, 0.25]), f == [0.5, 0.25], f == bytes(f),
            memoryview(A('d', [0.0])) == memoryview(A('d', [-0.0])),
            memoryview(A('d', [1.0])) == memoryview(A('q', [1]))]


t('float views compare as floats', float_view_compares)


def float_view_refuses():
    out = []
    for label, op in (('cast to q', lambda: memoryview(A('d', [1.0])).cast('q')),
                      ('cast to B', lambda: memoryview(A('d', [1.0])).cast('B').tolist()),
                      ('cast to f', lambda: memoryview(A('d', [1.0])).cast('f')),
                      ('hash', lambda: hash(memoryview(A('d', [1.0])).toreadonly())),
                      ('hash writable', lambda: hash(memoryview(A('f', [1.0])))),
                      ('bytes', lambda: bytes(memoryview(A('d', [1.0])))),
                      ('unpack_from', lambda: struct.unpack_from('d', A('d', [2.5]))),
                      ('pack_into', lambda: (lambda a: (struct.pack_into('f', a, 0, 6.5), a)[1])(A('f', [0.0])))):
        try:
            out.append((label, op()))
        except Exception as e:
            out.append((label, '%s: %s' % (type(e).__name__, e)))
    return out


t('float views cast and hash as floats', float_view_refuses)


def float_items(tc):
    a = A(tc, [0.1, -0.0, float('inf')])
    first = [a[0], a[1], a[2], a[-1]]
    a.append(1e300 if tc == 'f' else 2.5)
    return first, [a[0], a[3], a[1:3]], a.tolist(), list(a)


t('f items read back', lambda: float_items('f'))
t('d items read back', lambda: float_items('d'))

# ------------------------------------------------------------- consumers


class Exporter:
    """A Python exporter that counts its releases."""

    def __init__(self, data=b'abc'):
        self.b = bytearray(data)
        self.released = 0

    def __buffer__(self, flags):
        return memoryview(self.b)

    def __release_buffer__(self, view):
        self.released += 1
        view.release()


class ReadOnly(Exporter):
    def __buffer__(self, flags):
        return memoryview(bytes(self.b))


def consumed(use, cls=Exporter, data=b'abc'):
    e = cls(data)
    try:
        got = use(e)
    except Exception as ex:
        got = '%s: %s' % (type(ex).__name__, ex)
    return got, e.released, bytes(e.b)


def fileio_readinto(e):
    fd, path = tempfile.mkstemp()
    try:
        os.write(fd, b'XY')
        os.close(fd)
        with io.FileIO(path) as f:
            return f.readinto(e)
    finally:
        os.remove(path)


def os_readinto(e):
    # From a file: Grail has no os.pipe (#2818).
    fd, path = tempfile.mkstemp()
    try:
        os.write(fd, b'Z')
        os.lseek(fd, 0, os.SEEK_SET)
        return os.readinto(fd, e)
    finally:
        os.close(fd)
        os.remove(path)


CONSUMERS = [
    ('bytes()', bytes),
    ('bytearray()', bytearray),
    ('join', lambda e: b'-'.join([e, e])),
    ('bytes find', lambda e: b'xabcx'.find(e)),
    ('bytes in', lambda e: e in b'xabc'),
    ('bytes concat', lambda e: b'x' + e),
    ('bytearray iadd', lambda e: (lambda ba: (ba.__iadd__(e), ba)[1])(bytearray(b'x'))),
    ('bytearray extend', lambda e: (lambda ba: (ba.extend(e), ba)[1])(bytearray(b'x'))),
    ('BytesIO write', lambda e: io.BytesIO().write(e)),
    ('BytesIO readinto', lambda e: io.BytesIO(b'xy').readinto(e)),
    ('FileIO readinto', fileio_readinto),
    ('os.readinto', os_readinto),
    ('pack_into', lambda e: struct.pack_into('>H', e, 1, 0x4142)),
    ('unpack_from', lambda e: struct.unpack_from('>H', e, 1)),
    ('unpack', lambda e: struct.unpack('3s', e)),
    ('int.from_bytes', lambda e: int.from_bytes(e, 'big')),
    ('str decode', lambda e: str(e, 'ascii')),
    ('memoryview release', lambda e: (lambda m: (m.tobytes(), m.release())[0])(memoryview(e))),
]

for label, use in CONSUMERS:
    t('exporter ' + label, lambda use=use: consumed(use))

for label in ('BytesIO readinto', 'FileIO readinto', 'os.readinto', 'pack_into'):
    use = dict(CONSUMERS)[label]
    t('read-only exporter ' + label, lambda use=use: consumed(use, ReadOnly))


def array_consumers():
    out = []
    for label, use in CONSUMERS:
        if label in ('str decode',):
            continue
        a = A('h', [0x6261, 0x63])
        try:
            got = use(a)
        except Exception as ex:
            got = '%s: %s' % (type(ex).__name__, ex)
        a.append(1)
        out.append((label, got, a.tolist()))
    return out


t('array consumers', array_consumers)
t('exporter int()', lambda: consumed(int, data=b' 12 '))
t('exporter float()', lambda: consumed(float, data=b'1.5'))
t('array int() and float()', lambda: (int(A('B', b'100')), float(A('B', b'2.5'))))
t('array str decode', lambda: str(A('B', b'hi'), 'ascii'))

# ------------------------------------------------------------- cast views


def pack_into_cast_view():
    b = bytearray(8)
    m = memoryview(b).cast('i')
    struct.pack_into('<i', m, 4, 5)
    try:
        struct.pack_into('<i', m, 6, 5)
    except struct.error as e:
        short = str(e)
    w = memoryview(b)[2:6]
    struct.pack_into('<H', w, 2, 0xffff)
    return bytes(b), short


t('pack_into a cast view', pack_into_cast_view)
t('pack_into a read-only view', lambda: struct.pack_into('B', memoryview(b'ab'), 0, 1))
t('pack_into a list', lambda: struct.pack_into('B', [0], 0, 1))


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'B': "[255, 'OverflowError: unsigned byte integer is greater than maximum', 'OverflowError: unsigned byte integer is less than minimum']",
    'H': "[65535, 'OverflowError: unsigned short is greater than maximum', 'OverflowError: unsigned short is less than minimum']",
    'I': '[4294967295, \'OverflowError: unsigned int is greater than maximum\', "OverflowError: can\'t convert negative value to unsigned int", \'OverflowError: Python int too large to convert to C unsigned long\']',
    'Q': '[18446744073709551615, \'OverflowError: int too big to convert\', "OverflowError: can\'t convert negative int to unsigned"]',
    '__index__': '7',
    'a byte view writes through': '[-5, -1]',
    'a d view writes through': '[[0.25, 3.5, -4.0], 5.0, (\'int item\', \'ok\', [1.0, 3.5, 5.0]), (\'str item\', "TypeError: memoryview: invalid type for format \'d\'"), (\'too large\', \'ok\', [1e+300, 3.5, 5.0]), (\'slice of other format\', \'ValueError: memoryview assignment: lvalue and rvalue have different structures\'), (\'slice of bytes\', \'ValueError: memoryview assignment: lvalue and rvalue have different structures\')]',
    'a held view refuses a resize': "['i', 4, 8, 2, [1, 2], ('append', 'BufferError: cannot resize an array that is exporting buffers'), ('extend', 'BufferError: cannot resize an array that is exporting buffers'), ('pop', 'BufferError: cannot resize an array that is exporting buffers'), ('remove', 'BufferError: cannot resize an array that is exporting buffers'), ('insert', 'BufferError: cannot resize an array that is exporting buffers'), ('frombytes', 'BufferError: cannot resize an array that is exporting buffers'), ('clear', 'BufferError: cannot resize an array that is exporting buffers'), ('del item', 'BufferError: cannot resize an array that is exporting buffers'), ('del slice', 'BufferError: cannot resize an array that is exporting buffers'), ('grow slice', 'BufferError: cannot resize an array that is exporting buffers'), ('empty slice', 'BufferError: cannot resize an array that is exporting buffers'), ('iadd', 'BufferError: cannot resize an array that is exporting buffers'), ('imul 2', 'BufferError: cannot resize an array that is exporting buffers'), ('imul 1', 'ok'), ('same-size slice', 'ok'), ('setitem', 'ok'), [9, 5], [9, 5, 3]]",
    'a view of a d array': "('d', 8, 24, 3, [1.5, -0.0, 0.1], 0.1, -0.0)",
    'a view of an f array': "('f', 4, 12, 3, [1.5, -0.0, 0.10000000149011612], 0.10000000149011612, -0.0)",
    'a with view is released at exit': "('cannot resize an array that is exporting buffers', 9, array('h', [9, 2, 3]))",
    'an f view writes through': '[[0.25, 3.5, -4.0], inf, (\'int item\', \'ok\', [1.0, 3.5, inf]), (\'str item\', "TypeError: memoryview: invalid type for format \'f\'"), (\'too large\', \'ok\', [inf, 3.5, inf]), (\'slice of other format\', \'ValueError: memoryview assignment: lvalue and rvalue have different structures\'), (\'slice of bytes\', \'ValueError: memoryview assignment: lvalue and rvalue have different structures\')]',
    'array consumers': "[('bytes()', b'abc\\x00', [25185, 99, 1]), ('bytearray()', bytearray(b'abc\\x00'), [25185, 99, 1]), ('join', b'abc\\x00-abc\\x00', [25185, 99, 1]), ('bytes find', -1, [25185, 99, 1]), ('bytes in', False, [25185, 99, 1]), ('bytes concat', b'xabc\\x00', [25185, 99, 1]), ('bytearray iadd', bytearray(b'xabc\\x00'), [25185, 99, 1]), ('bytearray extend', bytearray(b'xabc\\x00'), [25185, 99, 1]), ('BytesIO write', 4, [25185, 99, 1]), ('BytesIO readinto', 2, [31096, 99, 1]), ('FileIO readinto', 2, [22872, 99, 1]), ('os.readinto', 1, [25178, 99, 1]), ('pack_into', None, [16737, 66, 1]), ('unpack_from', (25187,), [25185, 99, 1]), ('unpack', 'error: unpack requires a buffer of 3 bytes', [25185, 99, 1]), ('int.from_bytes', 1633837824, [25185, 99, 1]), ('memoryview release', b'abc\\x00', [25185, 99, 1])]",
    'array int() and float()': '(100, 2.5)',
    'array str decode': "'hi'",
    'b': "[127, -128, 'OverflowError: signed char is greater than maximum', 'OverflowError: signed char is less than minimum', 'OverflowError: signed short integer is greater than maximum', 'OverflowError: Python int too large to convert to C long']",
    'bad typecode': 'ValueError: bad typecode (must be b, B, u, w, h, H, i, I, l, L, q, Q, f or d)',
    'buffer_info length': '3',
    'byteswap': '[[1, 2], [256, 512], [16777216, 33554432], [72057594037927936, 144115188075855872]]',
    'byteswap d': "b'?\\xf0\\x00\\x00\\x00\\x00\\x00\\x00'",
    'class_getitem': 'array.array[int]',
    'compare': '(True, False, True, True, False, False, True, True, True)',
    'compare list': "TypeError: '<' not supported between instances of 'array.array' and 'list'",
    'concat': "array('i', [1, 2])",
    'concat list': 'TypeError: can only append array (not "list") to array',
    'concat other typecode': 'TypeError: bad argument type for built-in operation',
    'd': "[0.1, 3.0, 'TypeError: must be real number, not str', 'OverflowError: int too large to convert to float']",
    'd items read back': "([0.1, -0.0, inf, inf], [0.1, 2.5, array('d', [-0.0, inf])], [0.1, -0.0, inf, 2.5], [0.1, -0.0, inf, 2.5])",
    'exporter BytesIO readinto': "(2, 1, b'xyc')",
    'exporter BytesIO write': "(3, 1, b'abc')",
    'exporter FileIO readinto': "(2, 1, b'XYc')",
    'exporter bytearray extend': "(bytearray(b'xabc'), 1, b'abc')",
    'exporter bytearray iadd': "(bytearray(b'xabc'), 1, b'abc')",
    'exporter bytearray()': "(bytearray(b'abc'), 1, b'abc')",
    'exporter bytes concat': "(b'xabc', 1, b'abc')",
    'exporter bytes find': "(1, 1, b'abc')",
    'exporter bytes in': "(True, 1, b'abc')",
    'exporter bytes()': "(b'abc', 1, b'abc')",
    'exporter float()': "(1.5, 1, b'1.5')",
    'exporter int()': "(12, 1, b' 12 ')",
    'exporter int.from_bytes': "(6382179, 1, b'abc')",
    'exporter join': "(b'abc-abc', 2, b'abc')",
    'exporter memoryview release': "(b'abc', 1, b'abc')",
    'exporter os.readinto': "(1, 1, b'Zbc')",
    'exporter pack_into': "(None, 1, b'aAB')",
    'exporter str decode': "('abc', 1, b'abc')",
    'exporter unpack': "((b'abc',), 1, b'abc')",
    'exporter unpack_from': "((25187,), 1, b'abc')",
    'extend list into w': 'TypeError: can only extend with array of same kind',
    'extended slice size': 'ValueError: attempt to assign array of size 1 to extended slice of size 5',
    'f': "[0.10000000149011612, inf, -inf, 3.0, 'TypeError: must be real number, not str', 'OverflowError: int too large to convert to float']",
    'f items read back': "([0.10000000149011612, -0.0, inf, inf], [0.10000000149011612, inf, array('f', [-0.0, inf])], [0.10000000149011612, -0.0, inf, inf], [0.10000000149011612, -0.0, inf, inf])",
    'float views cast and hash as floats': '[(\'cast to q\', \'TypeError: memoryview: cannot cast between two non-byte formats\'), (\'cast to B\', [0, 0, 0, 0, 0, 0, 240, 63]), (\'cast to f\', \'TypeError: memoryview: cannot cast between two non-byte formats\'), (\'hash\', "ValueError: memoryview: hashing is restricted to formats \'B\', \'b\' or \'c\'"), (\'hash writable\', \'ValueError: cannot hash writable memoryview object\'), (\'bytes\', b\'\\x00\\x00\\x00\\x00\\x00\\x00\\xf0?\'), (\'unpack_from\', (2.5,)), (\'pack_into\', array(\'f\', [6.5]))]',
    'float views compare as floats': '[False, False, False, True, True, False, False, True, True]',
    'from array': "array('d', [1.0, 2.0])",
    'from bytearray': "array('H', [1, 2])",
    'from iterator': "array('h', [0, 1, 2])",
    'frombytes odd': 'ValueError: bytes length not a multiple of item size',
    'frombytes str': "TypeError: a bytes-like object is required, not 'str'",
    'fromfile negative': 'ValueError: negative count',
    'fromfile not a file': "AttributeError: 'bytes' object has no attribute 'read'",
    'fromlist bad': '("\'str\' object cannot be interpreted as an integer", array(\'i\', [9]))',
    'fromunicode': "array('w', 'abcd')",
    'fromunicode i': "ValueError: fromunicode() may only be called on unicode type arrays ('u' or 'w')",
    'getitem': "(0, 9, array('i', [2, 3, 4]), array('i', [0, 3, 6, 9]), array('i', [9, 5, 1]), array('i', [8, 6, 4]))",
    'getitem bad index': 'TypeError: array indices must be integers',
    'getitem out of range': 'IndexError: array index out of range',
    'h': "[32767, 'OverflowError: signed short integer is greater than maximum', 'OverflowError: signed short integer is less than minimum']",
    'i': "[2147483647, 'OverflowError: signed integer is greater than maximum', 'OverflowError: signed integer is less than minimum']",
    'iadd other': 'TypeError: can only extend with array of same kind',
    'imul': "array('b', [1, 1, 1])",
    'index missing': 'ValueError: array.index(x): x not in array',
    'index range': '(2, 3)',
    'int for w': 'TypeError: array item must be a unicode character, not int',
    'itemsizes': "[('b', 1), ('B', 1), ('w', 4), ('h', 2), ('H', 2), ('i', 4), ('I', 4), ('l', 8), ('L', 8), ('q', 8), ('Q', 8), ('f', 4), ('d', 8)]",
    'iterator': '(True, True, 1, [2, 3], [2, 3], True, (((),),), [], [5, 6, 7], [])',
    'iterator not creatable': "TypeError: cannot create 'array.arrayiterator' instances",
    'iterator sees appends': '[1, 2, 3]',
    'keywords': 'TypeError: array.array() takes no keyword arguments',
    'long str for w': 'TypeError: array item must be a unicode character, not a string of length 2',
    'methods': "(array('i', [7, 5, 4, 1, 3, 0]), (100, -1, 6), 3, 1, True, False)",
    'mutable sequence': '(True, True)',
    'names': "('array', 'array', 'array', True, 'arrayiterator', 'array')",
    'no args': 'TypeError: array() takes at least 1 argument (0 given)',
    'non-int': '["TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer"]',
    'non-iterable': "TypeError: 'int' object is not iterable",
    'non-str typecode': 'TypeError: array() argument 1 must be a unicode character, not int',
    'odd bytes': 'ValueError: bytes length not a multiple of item size',
    'pack_into a cast view': "(b'\\x00\\x00\\x00\\x00\\xff\\xff\\x00\\x00', 'pack_into requires a buffer of at least 10 bytes for packing 4 bytes at offset 6 (actual buffer size is 8)')",
    'pack_into a list': 'TypeError: argument must be read-write bytes-like object, not list',
    'pack_into a read-only view': 'TypeError: argument must be read-write bytes-like object, not memoryview',
    'pickle round trips': "[(0, True, 'array', 'none'), (1, True, 'array', 'none'), (2, True, 'array', 'none'), (3, True, 'array', 'none'), (4, True, 'array', 'none'), (5, True, 'array', 'none'), (0, True, 'array', 'none'), (1, True, 'array', 'none'), (2, True, 'array', 'none'), (3, True, 'array', 'none'), (4, True, 'array', 'none'), (5, True, 'array', 'none'), (0, True, 'array', 'none'), (1, True, 'array', 'none'), (2, True, 'array', 'none'), (3, True, 'array', 'none'), (4, True, 'array', 'none'), (5, True, 'array', 'none'), (0, True, 'Sub', 1), (1, True, 'Sub', 1), (2, True, 'Sub', 1), (3, True, 'Sub', 1), (4, True, 'Sub', 1), (5, True, 'Sub', 1)]",
    'pop empty': 'IndexError: pop from empty array',
    'pop out of range': 'IndexError: pop index out of range',
    'q': "[9223372036854775807, 'OverflowError: int too big to convert', 'OverflowError: int too big to convert']",
    'read-only exporter BytesIO readinto': "('TypeError: readinto() argument must be read-write bytes-like object, not ReadOnly', 0, b'abc')",
    'read-only exporter FileIO readinto': "('TypeError: readinto() argument 1 must be read-write bytes-like object, not ReadOnly', 0, b'abc')",
    'read-only exporter os.readinto': "('TypeError: readinto() argument 2 must be read-write bytes-like object, not ReadOnly', 0, b'abc')",
    'read-only exporter pack_into': "('TypeError: argument must be read-write bytes-like object, not ReadOnly', 0, b'abc')",
    'reconstructor errors': '[\'TypeError: first argument must be a type object, not str\', \'TypeError: str is not a subtype of array.array\', "TypeError: \'str\' object cannot be interpreted as an integer", \'TypeError: fourth argument should be bytes, not str\', \'ValueError: second argument must be a valid type code\', \'ValueError: third argument must be a valid machine format code.\', \'ValueError: third argument must be a valid machine format code.\', \'ValueError: bytes length not a multiple of item size\', \'ValueError: string length not a multiple of item size\', \'TypeError: _array_reconstructor(): argument 2 must be a unicode character, not a string of length 2\']',
    'reconstructor float': "(array('d', [1.0]), array('f', [1.0]))",
    'reconstructor int': "(array('q', [5]), array('b', [-1]), array('h', [0, 1]), array('H', [256]))",
    'reconstructor subclass': "'Sub'",
    'reconstructor unicode': "(array('w', 'ab'), array('w', 'ab'))",
    'reduce_ex shapes': "(True, ('i', [1, 2]), None, '_array_reconstructor', True, ('i', 8, b'\\x01\\x00\\x00\\x00\\x02\\x00\\x00\\x00'), None)",
    'remove missing': 'ValueError: array.remove(x): x not in array',
    'repeat': "(array('i', [1, 2, 1, 2]), array('i', [1, 1]), array('i'), array('i'))",
    'repr B from bytes': "array('B', [0, 255])",
    'repr d': "array('d', [1.5, -0.0])",
    'repr empty': "array('q')",
    'repr i': "array('i', [1, -2, 3])",
    'repr w': "array('w', 'héllo')",
    'setitem clears in __index__': "('IndexError: array assignment index out of range', 0)",
    'setitem out of range': 'IndexError: array assignment index out of range',
    'sizeof grows': 'True',
    'slice assign and delete': "(array('i', [0, 7, 8, 9, 3, 4, 5, 6, 7, 8, 9]), array('i', [0, 1, 0, 3, 0, 5, 0, 7, 0, 9]), array('i', [0, 2, 3, 5, 6, 8, 9]), array('i', [0, 2, 4, 6, 8]), array('i', [0, 1, 5, 2, 3, 4, 5, 6, 7, 8, 9]), array('i', [0, 1, 2, 3, 4, -2, 6, 7, -1, 9]))",
    'slice assign list': 'TypeError: can only assign array (not "list") to array slice',
    'slice assign other typecode': 'TypeError: bad argument type for built-in operation',
    'str for b': "TypeError: cannot use a str to initialize an array with typecode 'b'",
    'subclass repr and slice type': '("Sub(\'i\', [1, 2])", \'array\', \'array\', \'array\')',
    'three args': 'TypeError: array() takes at most 2 arguments (3 given)',
    'tobytes frombytes': "(b'\\x01\\x00\\xff\\xff', array('h', [1, 2]))",
    'tofile fromfile': '(b\'\\x01\\x00\\x00\\x00\\x02\\x00\\x00\\x00\\x03\\x00\\x00\\x00\', array(\'i\', [1, 2, 3]), "read() didn\'t return enough bytes")',
    'tolist fromlist': "([1.0], array('d', [2.0, 3.0]))",
    'tounicode': "'ab'",
    'tounicode i': "ValueError: tounicode() may only be called on unicode type arrays ('u' or 'w')",
    'two-char typecode': 'TypeError: array() argument 1 must be a unicode character, not a string of length 2',
    'typecodes': "'bBuwhHiIlLqQfd'",
    'unhashable': "TypeError: unhashable type: 'array.array'",
    'unicode array for i': "TypeError: cannot use a unicode array to initialize an array with typecode 'i'",
    'views of the integer typecodes': "[('b', ('b', 1)), ('B', ('B', 1)), ('h', ('h', 2)), ('H', ('H', 2)), ('i', ('i', 4)), ('I', ('I', 4)), ('l', ('l', 8)), ('L', ('L', 8)), ('q', ('q', 8)), ('Q', ('Q', 8))]",
    'w': "['a', 'TypeError: array item must be a unicode character, not a string of length 0', 'TypeError: array item must be a unicode character, not a string of length 2', 'TypeError: array item must be a unicode character, not int']",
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

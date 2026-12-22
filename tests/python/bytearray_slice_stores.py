"""A bytearray slice store or delete moves only what it must (#2954).

A step-1 slice store copied the whole bytearray, prefix, new bytes and
suffix, through an OrderedCollection and back, so ``b[100:101] = b'x'`` on a
1 MB bytearray took 85 ms, and ``del b[:n]`` -- how a buffer read from the
front is consumed -- the same.  Now the new bytes go in with one primitive
copy and the suffix moves once, when the length changes.

What must not change is every answer: stores that grow, shrink and keep
the length, at each end and in the middle, with negative and backward
bounds, from bytes, bytearray, memoryview, array, list, range and an
iterator; the bytearray assigned into itself; extended slices; a store
refused for a bad value, leaving the bytearray as it was; a resize refused
while a buffer is exported, but a same-length store allowed; and a value
whose conversion resizes the bytearray.  The last rows time a one-byte
store and delete on a 1 MB bytearray against a 1 KB one: about the same in
CPython, and no longer a thousand times slower here.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import array
import sys
import time

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


BASE = bytes(range(16))
SLICES = ((0, 0), (0, 3), (3, 7), (5, 5), (7, 3), (12, 16), (16, 16), (-4, None), (None, -12),
          (-20, 2), (3, 100))
VALUES = (b'', b'x', b'xyz', b'vwxyz12')


def stores():
    out = []
    for lo, hi in SLICES:
        for value in VALUES:
            b = bytearray(BASE)
            b[lo:hi] = value
            out.append(bytes(b).hex())
    return out


def deletes():
    out = []
    for lo, hi in SLICES:
        b = bytearray(BASE)
        del b[lo:hi]
        out.append(bytes(b).hex())
    return out


t('step-1 stores of 0, 1, 3 and 7 bytes over each slice', stores)
t('step-1 deletes of each slice', deletes)


def store_from(value):
    b = bytearray(b'abcdefgh')
    b[2:5] = value
    return bytes(b)


def gen():
    yield 0x41
    yield 0x42


SOURCES = (('bytes', b'XY'), ('bytearray', bytearray(b'XY')), ('memoryview', memoryview(b'XYZW')[1:3]),
           ('array of B', array.array('B', b'XY')), ('array of H', array.array('H', [0x5958])),
           ('list', [88, 89]), ('tuple', (88, 89)), ('range', range(88, 90)), ('iterator', gen()),
           ('empty list', []))
for name, value in SOURCES:
    t('a store from a %s' % name, lambda value=value: store_from(value))


def into_itself():
    b = bytearray(range(256))
    b[8:] = b
    c = bytearray(b'abcdef')
    c[:3] = c
    d = bytearray(b'abcdef')
    d[2:4] = d[3:]
    return bytes(b).hex(), bytes(c), bytes(d)


t('a bytearray stored into itself', into_itself)


def extended():
    b = bytearray(range(20))
    b[::3] = bytes(range(100, 107))
    c = bytearray(range(20))
    c[15:2:-4] = b'wxyz'
    d = bytearray(range(20))
    del d[1::4]
    e = bytearray(range(20))
    del e[::-3]
    return bytes(b).hex(), bytes(c).hex(), bytes(d).hex(), bytes(e).hex()


t('extended-slice stores and deletes', extended)


def refused(value):
    b = bytearray(b'abcdefgh')
    try:
        b[2:4] = value
    except (TypeError, ValueError) as e:
        return '%s: %s; still %r' % (type(e).__name__, e, bytes(b))
    return bytes(b)


for name, value in (('a str', 'xy'), ('an int', 5), ('a float', 2.5), ('a list holding 256', [1, 256]),
                    ('a list holding -1', [-1]), ('a list holding a str', ['a'])):
    t('a store of %s is refused' % name, lambda value=value: refused(value))


def refused_extended():
    b = bytearray(b'abcdefgh')
    try:
        b[::2] = b'xyz'
    except ValueError as e:
        return '%s; still %r' % (e, bytes(b))


t('an extended store of the wrong length is refused', refused_extended)


def under_export():
    out = []
    b = bytearray(b'abcdefgh')
    with memoryview(b) as view:
        for label, act in (('grow', lambda: b.__setitem__(slice(2, 4), b'xyz')),
                           ('shrink', lambda: b.__setitem__(slice(2, 4), b'x')),
                           ('delete', lambda: b.__delitem__(slice(2, 4))),
                           ('same length', lambda: b.__setitem__(slice(2, 4), b'XY')),
                           ('delete nothing', lambda: b.__delitem__(slice(4, 4)))):
            try:
                act()
                out.append('%s: %r' % (label, bytes(b)))
            except BufferError as e:
                out.append('%s: BufferError %s; still %r' % (label, e, bytes(b)))
        out.append(view.tobytes())
    return out


t('under a live export only a resize is refused', under_export)


class Shrinks:
    """An element whose __index__ empties the bytearray being stored into."""

    def __init__(self, target, keep):
        self.target, self.keep = target, keep

    def __index__(self):
        del self.target[self.keep:]
        return 0x2A


def reentrant(keep, lo, hi):
    b = bytearray(b'0123456789')
    b[lo:hi] = [0x41, Shrinks(b, keep), 0x42]
    return bytes(b)


t('a value that shrinks the bytearray while it is read',
  lambda: [reentrant(keep, lo, hi) for keep, lo, hi in ((0, 2, 4), (5, 2, 4), (5, -3, None), (8, 7, 9))])


def one_byte_cost(size, act):
    """The best of five timings of 200 calls of act on a bytearray of size."""
    best = None
    for _ in range(5):
        b = bytearray(size)
        start = time.perf_counter()
        for i in range(200):
            act(b, i)
        took = time.perf_counter() - start
        best = took if best is None else min(best, took)
    return best


def about_the_same(act):
    # A thousand times as long while every store copied the array; a few
    # times at most once it does not.  The machine's speed cancels out.
    return one_byte_cost(1 << 20, act) < 20 * one_byte_cost(1 << 10, act)


def store_one(b, i):
    b[100:101] = b'x'


t('a one-byte store costs about the same on 1 MB as on 1 KB', lambda: about_the_same(store_one))
t('a store that grows by one costs about the same at the end of 1 MB',
  lambda: one_byte_cost(1 << 20, lambda b, i: b.__setitem__(slice(len(b) - 1, None), b'xy'))
  < 20 * one_byte_cost(1 << 10, lambda b, i: b.__setitem__(slice(len(b) - 1, None), b'xy')))
t('deleting the last byte costs about the same on 1 MB as on 1 KB',
  lambda: one_byte_cost(1 << 20, lambda b, i: b.__delitem__(slice(-1, None)))
  < 20 * one_byte_cost(1 << 10, lambda b, i: b.__delitem__(slice(-1, None))))


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a bytearray stored into itself': "('0001020304050607000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff', b'abcdefdef', b'abdefef')",
    'a one-byte store costs about the same on 1 MB as on 1 KB': 'True',
    'a store from a array of B': "b'abXYfgh'",
    'a store from a array of H': "b'abXYfgh'",
    'a store from a bytearray': "b'abXYfgh'",
    'a store from a bytes': "b'abXYfgh'",
    'a store from a empty list': "b'abfgh'",
    'a store from a iterator': "b'abABfgh'",
    'a store from a list': "b'abXYfgh'",
    'a store from a memoryview': "b'abYZfgh'",
    'a store from a range': "b'abXYfgh'",
    'a store from a tuple': "b'abXYfgh'",
    'a store of a float is refused': '"TypeError: can assign only bytes, buffers, or iterables of ints in range(0, 256); still b\'abcdefgh\'"',
    'a store of a list holding -1 is refused': '"ValueError: byte must be in range(0, 256); still b\'abcdefgh\'"',
    'a store of a list holding 256 is refused': '"ValueError: byte must be in range(0, 256); still b\'abcdefgh\'"',
    'a store of a list holding a str is refused': '"TypeError: \'str\' object cannot be interpreted as an integer; still b\'abcdefgh\'"',
    'a store of a str is refused': '"TypeError: can assign only bytes, buffers, or iterables of ints in range(0, 256); still b\'abcdefgh\'"',
    'a store of an int is refused': '"TypeError: can assign only bytes, buffers, or iterables of ints in range(0, 256); still b\'abcdefgh\'"',
    'a store that grows by one costs about the same at the end of 1 MB': 'True',
    'a value that shrinks the bytearray while it is read': "[b'A*B', b'01A*B4', b'01A*B', b'0123456A*B']",
    'an extended store of the wrong length is refused': '"attempt to assign bytes of size 3 to extended slice of size 4; still b\'abcdefgh\'"',
    'deleting the last byte costs about the same on 1 MB as on 1 KB': 'True',
    'extended-slice stores and deletes': "('640102650405660708670a0b680d0e6910116a13', '0001027a0405067908090a780c0d0e7710111213', '000203040607080a0b0c0e0f101213', '000203050608090b0c0e0f1112')",
    'step-1 deletes of each slice': "['000102030405060708090a0b0c0d0e0f', '030405060708090a0b0c0d0e0f', '0001020708090a0b0c0d0e0f', '000102030405060708090a0b0c0d0e0f', '000102030405060708090a0b0c0d0e0f', '000102030405060708090a0b', '000102030405060708090a0b0c0d0e0f', '000102030405060708090a0b', '0405060708090a0b0c0d0e0f', '02030405060708090a0b0c0d0e0f', '000102']",
    'step-1 stores of 0, 1, 3 and 7 bytes over each slice': "['000102030405060708090a0b0c0d0e0f', '78000102030405060708090a0b0c0d0e0f', '78797a000102030405060708090a0b0c0d0e0f', '767778797a3132000102030405060708090a0b0c0d0e0f', '030405060708090a0b0c0d0e0f', '78030405060708090a0b0c0d0e0f', '78797a030405060708090a0b0c0d0e0f', '767778797a3132030405060708090a0b0c0d0e0f', '0001020708090a0b0c0d0e0f', '000102780708090a0b0c0d0e0f', '00010278797a0708090a0b0c0d0e0f', '000102767778797a31320708090a0b0c0d0e0f', '000102030405060708090a0b0c0d0e0f', '00010203047805060708090a0b0c0d0e0f', '000102030478797a05060708090a0b0c0d0e0f', '0001020304767778797a313205060708090a0b0c0d0e0f', '000102030405060708090a0b0c0d0e0f', '00010203040506780708090a0b0c0d0e0f', '0001020304050678797a0708090a0b0c0d0e0f', '00010203040506767778797a31320708090a0b0c0d0e0f', '000102030405060708090a0b', '000102030405060708090a0b78', '000102030405060708090a0b78797a', '000102030405060708090a0b767778797a3132', '000102030405060708090a0b0c0d0e0f', '000102030405060708090a0b0c0d0e0f78', '000102030405060708090a0b0c0d0e0f78797a', '000102030405060708090a0b0c0d0e0f767778797a3132', '000102030405060708090a0b', '000102030405060708090a0b78', '000102030405060708090a0b78797a', '000102030405060708090a0b767778797a3132', '0405060708090a0b0c0d0e0f', '780405060708090a0b0c0d0e0f', '78797a0405060708090a0b0c0d0e0f', '767778797a31320405060708090a0b0c0d0e0f', '02030405060708090a0b0c0d0e0f', '7802030405060708090a0b0c0d0e0f', '78797a02030405060708090a0b0c0d0e0f', '767778797a313202030405060708090a0b0c0d0e0f', '000102', '00010278', '00010278797a', '000102767778797a3132']",
    'under a live export only a resize is refused': '["grow: BufferError Existing exports of data: object cannot be re-sized; still b\'abcdefgh\'", "shrink: BufferError Existing exports of data: object cannot be re-sized; still b\'abcdefgh\'", "delete: BufferError Existing exports of data: object cannot be re-sized; still b\'abcdefgh\'", "same length: b\'abXYefgh\'", "delete nothing: b\'abXYefgh\'", b\'abXYefgh\']',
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

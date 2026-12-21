"""memoryview reads and writes items in every native single-character format,
as CPython's does (#2816).

Grail's memoryview knew only the integer formats.  A cast to 'f', 'd', 'e',
'?', 'n', 'N' or 'P' was ``unsupported format'', a 'c' item read back as an
int rather than a one-byte bytes, and item assignment was refused for any
format wider than a byte.  So a byte buffer could not be viewed as doubles,
and ``memoryview(b).cast('i')[0] = 5'' raised NotImplementedError.

CPython's rules (Objects/memoryobject.c) are checked with them: cast() takes
only a native single-character format, optionally prefixed with '@', and
not from one non-byte format to another; an assigned item is converted as
pack_single does, a wrong type being ``invalid type for format'' and a value
out of range ``invalid value for format''; a slice is assigned only from a
buffer of the same format; and only the byte formats hash.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is
what MemoryviewItemFormatsTestCase asserts is empty.
"""

import struct
import sys

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def shape(view):
    return view.format, view.itemsize, len(view), view.nbytes


def assigned(view, index, value):
    """Assign view[index], then answer the item read back and the bytes of
    the whole buffer, which is where the write must have landed."""
    view[index] = value
    return view[index], bytes(view.obj)


# --- cast() to each native format, and the casts CPython refuses ---------

for fmt in ['c', 'b', 'B', '?', 'h', 'H', 'e', 'i', 'I', 'f',
            'l', 'L', 'q', 'Q', 'n', 'N', 'd', 'P', '@d', '@B']:
    t('cast %s' % fmt, lambda: shape(memoryview(bytearray(16)).cast(fmt)))
for fmt in ['<d', '=i', '!h', 'dd', '2i', 'w', 'x', 's', 'Z', '']:
    t('cast %r is refused' % fmt, lambda: memoryview(bytearray(16)).cast(fmt))
t('cast i to d is refused', lambda: memoryview(bytearray(16)).cast('i').cast('d'))
t('cast d to i is refused', lambda: memoryview(bytearray(16)).cast('d').cast('i'))
t('cast c to d', lambda: shape(memoryview(bytearray(16)).cast('c').cast('d')))
t('cast b to d', lambda: shape(memoryview(bytearray(16)).cast('b').cast('d')))
t('cast d to B', lambda: shape(memoryview(bytearray(16)).cast('d').cast('B')))
t('cast d to c', lambda: shape(memoryview(bytearray(16)).cast('d').cast('c')))
t('cast 6 bytes to i', lambda: memoryview(bytearray(6)).cast('i'))
t('cast 6 bytes to d, shape (1, 1)', lambda: memoryview(bytearray(6)).cast('d', (1, 1)))

# --- reading items --------------------------------------------------------

raw = struct.pack('<dd', 1.5, -0.25)
t('d items', lambda: memoryview(raw).cast('d').tolist())
t('d item -1', lambda: memoryview(raw).cast('d')[-1])
t('f items', lambda: memoryview(struct.pack('<ff', 0.1, -2.0)).cast('f').tolist())
t('e items', lambda: memoryview(struct.pack('<eee', 1.0, -65504.0, 0.5)).cast('e').tolist())
t('d inf and nan', lambda: [repr(x) for x in memoryview(struct.pack('<dd', float('inf'), float('nan'))).cast('d')])
t('d -0.0', lambda: repr(memoryview(struct.pack('<d', -0.0)).cast('d')[0]))
t('? items', lambda: memoryview(bytes([0, 1, 7, 255])).cast('?').tolist())
t('c items', lambda: memoryview(b'ab\x00').cast('c').tolist())
t('c item', lambda: memoryview(b'xyz').cast('c')[1])
t('c iterated', lambda: list(memoryview(b'xy').cast('c')))
t('n items', lambda: memoryview(struct.pack('<qq', -5, 7)).cast('n').tolist())
t('N items', lambda: memoryview(struct.pack('<QQ', 2**64 - 1, 7)).cast('N').tolist())
t('P items', lambda: memoryview(struct.pack('<QQ', 2**64 - 1, 7)).cast('P').tolist())
t('@d items', lambda: memoryview(raw).cast('@d').tolist())
t('d of a stepped slice', lambda: memoryview(struct.pack('<4d', 1, 2, 3, 4)).cast('d')[::2].tolist())
t('d reversed', lambda: memoryview(struct.pack('<3d', 1, 2, 3)).cast('d')[::-1].tolist())
t('d shaped (2, 2)', lambda: memoryview(struct.pack('<4d', 1, 2, 3, 4)).cast('d', (2, 2)).tolist())
t('d shaped item [1, 0]', lambda: memoryview(struct.pack('<4d', 1, 2, 3, 4)).cast('d', (2, 2))[1, 0])

# --- writing items: each format, then CPython's refusals ------------------

t('i[0] = 5', lambda: assigned(memoryview(bytearray(8)).cast('i'), 0, 5))
t('i[1] = -2', lambda: assigned(memoryview(bytearray(8)).cast('i'), 1, -2))
t('i[0] = True', lambda: assigned(memoryview(bytearray(4)).cast('i'), 0, True))
t('i[0] = 2**31', lambda: assigned(memoryview(bytearray(4)).cast('i'), 0, 2**31))
t('i[0] = -2**31', lambda: assigned(memoryview(bytearray(4)).cast('i'), 0, -2**31))
t('i[0] = 1.0', lambda: assigned(memoryview(bytearray(4)).cast('i'), 0, 1.0))
t("i[0] = '1'", lambda: assigned(memoryview(bytearray(4)).cast('i'), 0, '1'))
t('h[0] = -32769', lambda: assigned(memoryview(bytearray(2)).cast('h'), 0, -32769))
t('H[0] = 65535', lambda: assigned(memoryview(bytearray(2)).cast('H'), 0, 65535))
t('I[0] = -1', lambda: assigned(memoryview(bytearray(4)).cast('I'), 0, -1))
t('q[0] = -2**63', lambda: assigned(memoryview(bytearray(8)).cast('q'), 0, -2**63))
t('q[0] = 2**63', lambda: assigned(memoryview(bytearray(8)).cast('q'), 0, 2**63))
t('Q[0] = 2**64 - 1', lambda: assigned(memoryview(bytearray(8)).cast('Q'), 0, 2**64 - 1))
t('Q[0] = -1', lambda: assigned(memoryview(bytearray(8)).cast('Q'), 0, -1))
t('Q[0] = 2**64', lambda: assigned(memoryview(bytearray(8)).cast('Q'), 0, 2**64))
t('n[0] = -3', lambda: assigned(memoryview(bytearray(8)).cast('n'), 0, -3))
t('N[0] = -3', lambda: assigned(memoryview(bytearray(8)).cast('N'), 0, -3))
t('b[0] = -128', lambda: assigned(memoryview(bytearray(1)).cast('b'), 0, -128))
t('b[0] = 128', lambda: assigned(memoryview(bytearray(1)).cast('b'), 0, 128))
t('B[0] = 1.0', lambda: assigned(memoryview(bytearray(1)), 0, 1.0))
t('B[0] = 256', lambda: assigned(memoryview(bytearray(1)), 0, 256))
t('B[0] = -1', lambda: assigned(memoryview(bytearray(1)), 0, -1))
t('B[0] = None', lambda: assigned(memoryview(bytearray(1)), 0, None))


class Index:
    def __index__(self):
        return 9


class Real:
    def __float__(self):
        return 2.5


t('B[0] = an __index__ object', lambda: assigned(memoryview(bytearray(1)), 0, Index()))
t('i[0] = an __index__ object', lambda: assigned(memoryview(bytearray(4)).cast('i'), 0, Index()))
t('i[0] = a __float__ object', lambda: assigned(memoryview(bytearray(4)).cast('i'), 0, Real()))
t('d[0] = 1.5', lambda: assigned(memoryview(bytearray(8)).cast('d'), 0, 1.5))
t('d[1] = 3', lambda: assigned(memoryview(bytearray(16)).cast('d'), 1, 3))
t('d[0] = True', lambda: assigned(memoryview(bytearray(8)).cast('d'), 0, True))
t('d[0] = -0.0', lambda: assigned(memoryview(bytearray(8)).cast('d'), 0, -0.0))
t('d[0] = a __float__ object', lambda: assigned(memoryview(bytearray(8)).cast('d'), 0, Real()))
t('d[0] = an __index__ object', lambda: assigned(memoryview(bytearray(8)).cast('d'), 0, Index()))
t("d[0] = 'x'", lambda: assigned(memoryview(bytearray(8)).cast('d'), 0, 'x'))
t('d[0] = None', lambda: assigned(memoryview(bytearray(8)).cast('d'), 0, None))
t('d[0] = 10**400', lambda: assigned(memoryview(bytearray(8)).cast('d'), 0, 10**400))
t('f[0] = 0.1', lambda: assigned(memoryview(bytearray(4)).cast('f'), 0, 0.1))
t('f[0] = 1e300', lambda: assigned(memoryview(bytearray(4)).cast('f'), 0, 1e300))
t('f[0] = -1e300', lambda: assigned(memoryview(bytearray(4)).cast('f'), 0, -1e300))
t('f[0] = inf', lambda: assigned(memoryview(bytearray(4)).cast('f'), 0, float('inf')))
t('e[0] = 65504.0', lambda: assigned(memoryview(bytearray(2)).cast('e'), 0, 65504.0))
t('e[0] = 1e-8', lambda: assigned(memoryview(bytearray(2)).cast('e'), 0, 1e-8))
t('e[0] = 70000.0', lambda: assigned(memoryview(bytearray(2)).cast('e'), 0, 70000.0))
t('e[0] = 1e300', lambda: assigned(memoryview(bytearray(2)).cast('e'), 0, 1e300))
t('?[0] = 5', lambda: assigned(memoryview(bytearray(1)).cast('?'), 0, 5))
t('?[0] = []', lambda: assigned(memoryview(bytearray(b'\x01')).cast('?'), 0, []))
t("?[0] = 'a'", lambda: assigned(memoryview(bytearray(1)).cast('?'), 0, 'a'))
t("c[0] = b'z'", lambda: assigned(memoryview(bytearray(2)).cast('c'), 0, b'z'))
t("c[0] = b'zz'", lambda: assigned(memoryview(bytearray(2)).cast('c'), 0, b'zz'))
t('c[0] = 1', lambda: assigned(memoryview(bytearray(2)).cast('c'), 0, 1))
t("c[0] = bytearray(b'q')", lambda: assigned(memoryview(bytearray(2)).cast('c'), 0, bytearray(b'q')))
t('P[0] = 2**64 - 1', lambda: assigned(memoryview(bytearray(8)).cast('P'), 0, 2**64 - 1))
t('d[2] = 1.0, out of range', lambda: assigned(memoryview(bytearray(16)).cast('d'), 2, 1.0))
t('d[0] = 1.0, read-only', lambda: assigned(memoryview(bytes(8)).cast('d'), 0, 1.0))


def stepped():
    b = bytearray(32)
    v = memoryview(b).cast('d')[::2]
    v[1] = 2.0
    return v.tolist(), memoryview(b).cast('d').tolist()


def reversed_write():
    b = bytearray(12)
    v = memoryview(b).cast('i')[::-1]
    v[0] = 7
    return v.tolist(), bytes(b)


def shaped_write():
    b = bytearray(16)
    v = memoryview(b).cast('i', (2, 2))
    v[1, 0] = 3
    return v.tolist(), bytes(b)


t('d[1] = 2.0 through a stepped slice', stepped)
t('i[0] = 7 through a reversed view', reversed_write)
t('i[1, 0] = 3 on a 2-D view', shaped_write)

# --- slice assignment: same structure only --------------------------------


def slice_from(target_fmt, source):
    b = bytearray(16)
    v = memoryview(b).cast(target_fmt)
    v[0:2] = source
    return v.tolist()


t('d[0:2] = a d view', lambda: slice_from('d', memoryview(struct.pack('<dd', 1.0, 2.0)).cast('d')))
t('d[0:2] = bytes', lambda: slice_from('d', bytes(16)))
t('d[0:2] = a q view', lambda: slice_from('d', memoryview(bytearray(16)).cast('q')))
t('d[0:2] = an @d view', lambda: slice_from('d', memoryview(struct.pack('<dd', 3.0, 4.0)).cast('@d')))
t('i[0:2] = an i view', lambda: slice_from('i', memoryview(struct.pack('<ii', 5, -6)).cast('i')))
t('i[0:2] = an I view', lambda: slice_from('i', memoryview(struct.pack('<II', 5, 6)).cast('I')))
t('B[0:2] = bytes', lambda: slice_from('B', b'\x01\x02'))
t('B[0:2] = a c view', lambda: slice_from('B', memoryview(b'\x01\x02').cast('c')))
t('c[0:2] = bytes', lambda: slice_from('c', b'xy'))
t('d[0:2] = 5', lambda: slice_from('d', 5))


def short_slice():
    v = memoryview(bytearray(16)).cast('d')
    v[0:1] = memoryview(bytearray(16)).cast('d')


t('d[0:1] = a d view of two', short_slice)

# --- comparison and hashing -----------------------------------------------

t('d == the same d values', lambda: memoryview(raw).cast('d') == memoryview(bytearray(raw)).cast('d'))
t('d == a list', lambda: memoryview(raw).cast('d') == [1.5, -0.25])
t('d == B over the same bytes', lambda: memoryview(raw).cast('d') == memoryview(raw))
t('d nan == itself', lambda: (lambda v: v == v)(memoryview(struct.pack('<d', float('nan'))).cast('d')))
t('c == B over the same bytes', lambda: memoryview(b'ab').cast('c') == memoryview(b'ab'))
t('d count', lambda: memoryview(struct.pack('<3d', 1, 0, 1)).cast('d').count(1.0))
t('d index', lambda: memoryview(struct.pack('<3d', 1, 0, 1)).cast('d').index(0))
t('hash of a read-only d view', lambda: hash(memoryview(bytes(16)).cast('d')))
t('hash of a read-only i view', lambda: hash(memoryview(bytes(16)).cast('i')))
t('hash of a read-only c view', lambda: hash(memoryview(b'ab').cast('c')) == hash(b'ab'))
t('hash of a read-only b view', lambda: hash(memoryview(b'ab').cast('b')) == hash(b'ab'))
t('hash of a writable d view', lambda: hash(memoryview(bytearray(16)).cast('d')))
t('d tobytes', lambda: memoryview(raw).cast('d').tobytes())
t('d hex', lambda: memoryview(raw).cast('d').hex())


def mismatches():
    return ['%s: expected %r, got %r' % (k, v, r.get(k))
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    '? items': '[False, True, True, True]',
    "?[0] = 'a'": "(True, b'\\x01')",
    '?[0] = 5': "(True, b'\\x01')",
    '?[0] = []': "(False, b'\\x00')",
    '@d items': '[1.5, -0.25]',
    'B[0:2] = a c view': 'ValueError: memoryview assignment: lvalue and rvalue have different structures',
    'B[0:2] = bytes': '[1, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]',
    'B[0] = -1': "ValueError: memoryview: invalid value for format 'B'",
    'B[0] = 1.0': "TypeError: memoryview: invalid type for format 'B'",
    'B[0] = 256': "ValueError: memoryview: invalid value for format 'B'",
    'B[0] = None': "TypeError: memoryview: invalid type for format 'B'",
    'B[0] = an __index__ object': "(9, b'\\t')",
    'H[0] = 65535': "(65535, b'\\xff\\xff')",
    'I[0] = -1': "ValueError: memoryview: invalid value for format 'I'",
    'N items': '[18446744073709551615, 7]',
    'N[0] = -3': "ValueError: memoryview: invalid value for format 'N'",
    'P items': '[18446744073709551615, 7]',
    'P[0] = 2**64 - 1': "(18446744073709551615, b'\\xff\\xff\\xff\\xff\\xff\\xff\\xff\\xff')",
    'Q[0] = -1': "ValueError: memoryview: invalid value for format 'Q'",
    'Q[0] = 2**64': "ValueError: memoryview: invalid value for format 'Q'",
    'Q[0] = 2**64 - 1': "(18446744073709551615, b'\\xff\\xff\\xff\\xff\\xff\\xff\\xff\\xff')",
    'b[0] = -128': "(-128, b'\\x80')",
    'b[0] = 128': "ValueError: memoryview: invalid value for format 'b'",
    'c == B over the same bytes': 'False',
    'c item': "b'y'",
    'c items': "[b'a', b'b', b'\\x00']",
    'c iterated': "[b'x', b'y']",
    'c[0:2] = bytes': 'ValueError: memoryview assignment: lvalue and rvalue have different structures',
    'c[0] = 1': "TypeError: memoryview: invalid type for format 'c'",
    "c[0] = b'z'": "(b'z', b'z\\x00')",
    "c[0] = b'zz'": "ValueError: memoryview: invalid value for format 'c'",
    "c[0] = bytearray(b'q')": "TypeError: memoryview: invalid type for format 'c'",
    "cast '!h' is refused": "ValueError: memoryview: destination format must be a native single character format prefixed with an optional '@'",
    "cast '' is refused": "ValueError: memoryview: destination format must be a native single character format prefixed with an optional '@'",
    "cast '2i' is refused": "ValueError: memoryview: destination format must be a native single character format prefixed with an optional '@'",
    "cast '<d' is refused": "ValueError: memoryview: destination format must be a native single character format prefixed with an optional '@'",
    "cast '=i' is refused": "ValueError: memoryview: destination format must be a native single character format prefixed with an optional '@'",
    "cast 'Z' is refused": "ValueError: memoryview: destination format must be a native single character format prefixed with an optional '@'",
    "cast 'dd' is refused": "ValueError: memoryview: destination format must be a native single character format prefixed with an optional '@'",
    "cast 's' is refused": "ValueError: memoryview: destination format must be a native single character format prefixed with an optional '@'",
    "cast 'w' is refused": "ValueError: memoryview: destination format must be a native single character format prefixed with an optional '@'",
    "cast 'x' is refused": "ValueError: memoryview: destination format must be a native single character format prefixed with an optional '@'",
    'cast 6 bytes to d, shape (1, 1)': 'TypeError: memoryview: length is not a multiple of itemsize',
    'cast 6 bytes to i': 'TypeError: memoryview: length is not a multiple of itemsize',
    'cast ?': "('?', 1, 16, 16)",
    'cast @B': "('@B', 1, 16, 16)",
    'cast @d': "('@d', 8, 2, 16)",
    'cast B': "('B', 1, 16, 16)",
    'cast H': "('H', 2, 8, 16)",
    'cast I': "('I', 4, 4, 16)",
    'cast L': "('L', 8, 2, 16)",
    'cast N': "('N', 8, 2, 16)",
    'cast P': "('P', 8, 2, 16)",
    'cast Q': "('Q', 8, 2, 16)",
    'cast b': "('b', 1, 16, 16)",
    'cast b to d': "('d', 8, 2, 16)",
    'cast c': "('c', 1, 16, 16)",
    'cast c to d': "('d', 8, 2, 16)",
    'cast d': "('d', 8, 2, 16)",
    'cast d to B': "('B', 1, 16, 16)",
    'cast d to c': "('c', 1, 16, 16)",
    'cast d to i is refused': 'TypeError: memoryview: cannot cast between two non-byte formats',
    'cast e': "('e', 2, 8, 16)",
    'cast f': "('f', 4, 4, 16)",
    'cast h': "('h', 2, 8, 16)",
    'cast i': "('i', 4, 4, 16)",
    'cast i to d is refused': 'TypeError: memoryview: cannot cast between two non-byte formats',
    'cast l': "('l', 8, 2, 16)",
    'cast n': "('n', 8, 2, 16)",
    'cast q': "('q', 8, 2, 16)",
    'd -0.0': "'-0.0'",
    'd == B over the same bytes': 'False',
    'd == a list': 'False',
    'd == the same d values': 'True',
    'd count': '2',
    'd hex': "'000000000000f83f000000000000d0bf'",
    'd index': '1',
    'd inf and nan': "['inf', 'nan']",
    'd item -1': '-0.25',
    'd items': '[1.5, -0.25]',
    'd nan == itself': 'False',
    'd of a stepped slice': '[1.0, 3.0]',
    'd reversed': '[3.0, 2.0, 1.0]',
    'd shaped (2, 2)': '[[1.0, 2.0], [3.0, 4.0]]',
    'd shaped item [1, 0]': '3.0',
    'd tobytes': "b'\\x00\\x00\\x00\\x00\\x00\\x00\\xf8?\\x00\\x00\\x00\\x00\\x00\\x00\\xd0\\xbf'",
    'd[0:1] = a d view of two': 'ValueError: memoryview assignment: lvalue and rvalue have different structures',
    'd[0:2] = 5': "TypeError: a bytes-like object is required, not 'int'",
    'd[0:2] = a d view': '[1.0, 2.0]',
    'd[0:2] = a q view': 'ValueError: memoryview assignment: lvalue and rvalue have different structures',
    'd[0:2] = an @d view': '[3.0, 4.0]',
    'd[0:2] = bytes': 'ValueError: memoryview assignment: lvalue and rvalue have different structures',
    "d[0] = 'x'": "TypeError: memoryview: invalid type for format 'd'",
    'd[0] = -0.0': "(-0.0, b'\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x80')",
    'd[0] = 1.0, read-only': 'TypeError: cannot modify read-only memory',
    'd[0] = 1.5': "(1.5, b'\\x00\\x00\\x00\\x00\\x00\\x00\\xf8?')",
    'd[0] = 10**400': "ValueError: memoryview: invalid value for format 'd'",
    'd[0] = None': "TypeError: memoryview: invalid type for format 'd'",
    'd[0] = True': "(1.0, b'\\x00\\x00\\x00\\x00\\x00\\x00\\xf0?')",
    'd[0] = a __float__ object': "(2.5, b'\\x00\\x00\\x00\\x00\\x00\\x00\\x04@')",
    'd[0] = an __index__ object': '(9.0, b\'\\x00\\x00\\x00\\x00\\x00\\x00"@\')',
    'd[1] = 2.0 through a stepped slice': '([0.0, 2.0], [0.0, 0.0, 2.0, 0.0])',
    'd[1] = 3': "(3.0, b'\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x08@')",
    'd[2] = 1.0, out of range': 'IndexError: index out of bounds on dimension 1',
    'e items': '[1.0, -65504.0, 0.5]',
    'e[0] = 1e-8': "(0.0, b'\\x00\\x00')",
    'e[0] = 1e300': "ValueError: memoryview: invalid value for format 'e'",
    'e[0] = 65504.0': "(65504.0, b'\\xff{')",
    'e[0] = 70000.0': "ValueError: memoryview: invalid value for format 'e'",
    'f items': '[0.10000000149011612, -2.0]',
    'f[0] = -1e300': "(-inf, b'\\x00\\x00\\x80\\xff')",
    'f[0] = 0.1': "(0.10000000149011612, b'\\xcd\\xcc\\xcc=')",
    'f[0] = 1e300': "(inf, b'\\x00\\x00\\x80\\x7f')",
    'f[0] = inf': "(inf, b'\\x00\\x00\\x80\\x7f')",
    'h[0] = -32769': "ValueError: memoryview: invalid value for format 'h'",
    'hash of a read-only b view': 'True',
    'hash of a read-only c view': 'True',
    'hash of a read-only d view': "ValueError: memoryview: hashing is restricted to formats 'B', 'b' or 'c'",
    'hash of a read-only i view': "ValueError: memoryview: hashing is restricted to formats 'B', 'b' or 'c'",
    'hash of a writable d view': 'ValueError: cannot hash writable memoryview object',
    'i[0:2] = an I view': 'ValueError: memoryview assignment: lvalue and rvalue have different structures',
    'i[0:2] = an i view': '[5, -6, 0, 0]',
    "i[0] = '1'": "TypeError: memoryview: invalid type for format 'i'",
    'i[0] = -2**31': "(-2147483648, b'\\x00\\x00\\x00\\x80')",
    'i[0] = 1.0': "TypeError: memoryview: invalid type for format 'i'",
    'i[0] = 2**31': "ValueError: memoryview: invalid value for format 'i'",
    'i[0] = 5': "(5, b'\\x05\\x00\\x00\\x00\\x00\\x00\\x00\\x00')",
    'i[0] = 7 through a reversed view': "([7, 0, 0], b'\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x07\\x00\\x00\\x00')",
    'i[0] = True': "(1, b'\\x01\\x00\\x00\\x00')",
    'i[0] = a __float__ object': "TypeError: memoryview: invalid type for format 'i'",
    'i[0] = an __index__ object': "(9, b'\\t\\x00\\x00\\x00')",
    'i[1, 0] = 3 on a 2-D view': "([[0, 0], [3, 0]], b'\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x03\\x00\\x00\\x00\\x00\\x00\\x00\\x00')",
    'i[1] = -2': "(-2, b'\\x00\\x00\\x00\\x00\\xfe\\xff\\xff\\xff')",
    'n items': '[-5, 7]',
    'n[0] = -3': "(-3, b'\\xfd\\xff\\xff\\xff\\xff\\xff\\xff\\xff')",
    'q[0] = -2**63': "(-9223372036854775808, b'\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x80')",
    'q[0] = 2**63': "ValueError: memoryview: invalid value for format 'q'",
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

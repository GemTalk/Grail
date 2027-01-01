"""What a memoryview answers once it is released, and while it is being read.

EXPECTED is CPython 3.14's: run this file under it to check.
"""
import array
import copy
import io
import pickle
import struct

ATTRIBUTES = ('obj', 'nbytes', 'readonly', 'itemsize', 'format', 'ndim', 'shape',
              'strides', 'suboffsets', 'c_contiguous', 'f_contiguous', 'contiguous')
r = {}


def says(call, *args):
    try:
        return call(*args)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def released(source=b'abc'):
    m = memoryview(source)
    m.release()
    return m


m = memoryview(b'abcdef')
r['a live view'] = [getattr(m, a) for a in ATTRIBUTES]
m = released()
for a in ATTRIBUTES:
    r['released ' + a] = says(getattr, m, a)
r['released, read in the source'] = says(lambda: m.format)
with memoryview(bytearray(b'abc')) as m:
    inside = m.nbytes
r['released by with'] = (inside, says(lambda: m.nbytes))
r['released twice'] = (released().release(), says(lambda: released().shape))
r['hasattr'] = says(hasattr, released(), 'obj')
r['released is equal to itself only'] = (m == m, m == memoryview(b'abc'), m == b'abc')
r['released repr'] = repr(m).startswith('<released memory at 0x')
whole = memoryview(b'abcdef')
part = whole[1:3]
whole.release()
r['a slice outlives its view'] = (part.tobytes(), part.readonly, part.obj)
b = bytearray(b'abc')
r['a cast of a released view'] = says(released(b).cast, 'b')
r['a file read into a released view'] = says(io.BytesIO(b'zz').readinto, released(b))
r['struct into a released view'] = says(struct.pack_into, 'b', released(b), 0, 1)
r['bytes of a released view'] = says(bytes, released())
r['join a released view'] = says(b'-'.join, [released()])

# hash() is kept, and hashes what the view is over too.
m = memoryview(b'abc')
kept = hash(m)
m.release()
r['a hash outlives the release'] = kept == hash(m) == hash(b'abc')
r['a released view hashed first'] = says(hash, released())
r['hash over a bytearray'] = says(hash, memoryview(bytearray(b'abc')).toreadonly())
r['hash over a writable view'] = says(hash, memoryview(bytearray(b'abc')))
r['hash of a slice'] = hash(memoryview(b'xabcx')[1:4]) == hash(b'abc')
r['hash of a stepped slice'] = hash(memoryview(b'axbxc')[::2]) == hash(b'abc')


class Hashed(array.array):
    def __hash__(self):
        view.release()
        return 123


view = memoryview(Hashed('B', b'AAAA')).toreadonly()
r['released by what it hashes'] = says(hash, view)
r['and not released'] = view.tobytes()


class Quiet(array.array):
    def __hash__(self):
        return 123


r['hash over a hashable array'] = hash(memoryview(Quiet('B', b'abc')).toreadonly()) == hash(b'abc')


class Sep(bytes):
    def __len__(self):
        view.release()
        return 1


view = memoryview(b'abc')
r['released by its separator'] = says(view.hex, Sep(b':'))
r['and by name'] = says(lambda: view.hex(sep=Sep(b':'), bytes_per_sep=2))
r['and still a view'] = view.hex(':')
view = memoryview(b'abc')[::-1]
r['a stepped view released by its separator'] = says(view.hex, Sep(b':'))
r['and that is released'] = says(view.hex)


# What a view is of, where an array keeps its items somewhere else in Grail.
a = array.array('h', [1, 2])
view = memoryview(a)
r['a view of an array'] = [v.obj is a for v in (
    view, view[1:], view[::-1], view.toreadonly(), view.cast('B'),
    view.cast('B', (2, 2)), memoryview(view), view.toreadonly()[1:])]
r['and its hash'] = says(hash, memoryview(array.array('B', b'a')).toreadonly())


class Exports:
    def __buffer__(self, flags):
        return memoryview(bytearray(b'xyz')).toreadonly()


r['hash over what __buffer__ hands out'] = hash(memoryview(Exports())) == hash(b'xyz')


# An index or a value that releases the view it is used on.
class Index:
    def __init__(self, value):
        self.value = value

    def __index__(self):
        view.release()
        return self.value


class Float:
    def __float__(self):
        view.release()
        return 4.25


class Bool:
    def __bool__(self):
        view.release()
        return True


def over(fmt=None, shape=None, key=None, store=None):
    global view
    source = bytearray(b'\xff' * 16)
    view = memoryview(source)
    if shape:
        view = view.cast('B', shape)
    elif fmt:
        view = view.cast(fmt)
    if store is None:
        answer = says(lambda: view[key])
        if isinstance(answer, memoryview):
            answer = (answer.tolist(), answer.readonly, answer.format)
    else:
        def put():
            view[key] = store
        answer = says(put)
    return answer, source == b'\xff' * 16


r['item by an index'] = over(key=Index(4))
r['slice to an index'] = over(key=slice(None, Index(4)))
r['slice from an index'] = over(key=slice(Index(12), None))
r['slice by a step'] = over(key=slice(None, None, Index(8)))
r['item by two indices, first'] = over(shape=(8, 2), key=(Index(4), 0))
r['item by two indices, last'] = over(shape=(2, 8), key=(0, Index(4)))
r['store at an index'] = over(key=Index(4), store=42)
r['store to a slice'] = over(key=slice(None, Index(4)), store=b'spam')
r['store from a slice'] = over(key=slice(Index(12), None), store=b'spam')
r['store at two indices'] = over(shape=(8, 2), key=(Index(4), 0), store=42)
for fmt in 'bBhHiIlLqQnN':
    r['store an index, ' + fmt] = over(fmt, key=0, store=Index(4))
for fmt in 'efd':
    r['store a float, ' + fmt] = over(fmt, key=0, store=Float())
r['store a bool'] = over('?', key=0, store=Bool())
r['a store that releases nothing'] = over('h', key=0, store=-1)
r['a wrong value'] = over('h', key=0, store='x')

# A view is neither copied nor pickled, and takes one argument.
m = memoryview(b'abc')
for protocol in range(6):
    r['pickle %d' % protocol] = says(pickle.dumps, m, protocol)
r['copy'] = says(copy.copy, m)
r['deepcopy'] = says(copy.deepcopy, m)
r['__reduce__'] = says(m.__reduce__)
r['__reduce_ex__'] = [says(m.__reduce_ex__, n) for n in (0, 1, 2, 4)]
r['no argument'] = says(memoryview)
r['two arguments'] = says(memoryview, b'a', b'b')
r['another name'] = says(lambda: memoryview(argument=b'a'))
r['one too many by name'] = says(lambda: memoryview(b'a', argument=True))
r['by name'] = memoryview(object=b'a').tobytes()

EXPECTED = {
    'a live view':
        [b'abcdef', 6, True, 1, 'B', 1, (6,), (1,), (), True, True, True],
    'released obj':
        'ValueError: operation forbidden on released memoryview object',
    'released nbytes':
        'ValueError: operation forbidden on released memoryview object',
    'released readonly':
        'ValueError: operation forbidden on released memoryview object',
    'released itemsize':
        'ValueError: operation forbidden on released memoryview object',
    'released format':
        'ValueError: operation forbidden on released memoryview object',
    'released ndim':
        'ValueError: operation forbidden on released memoryview object',
    'released shape':
        'ValueError: operation forbidden on released memoryview object',
    'released strides':
        'ValueError: operation forbidden on released memoryview object',
    'released suboffsets':
        'ValueError: operation forbidden on released memoryview object',
    'released c_contiguous':
        'ValueError: operation forbidden on released memoryview object',
    'released f_contiguous':
        'ValueError: operation forbidden on released memoryview object',
    'released contiguous':
        'ValueError: operation forbidden on released memoryview object',
    'released, read in the source':
        'ValueError: operation forbidden on released memoryview object',
    'released by with':
        (3, 'ValueError: operation forbidden on released memoryview object'),
    'released twice':
        (None, 'ValueError: operation forbidden on released memoryview object'),
    'hasattr':
        'ValueError: operation forbidden on released memoryview object',
    'released is equal to itself only':
        (True, False, False),
    'released repr':
        True,
    'a slice outlives its view':
        (b'bc', True, b'abcdef'),
    'a cast of a released view':
        'ValueError: operation forbidden on released memoryview object',
    'a file read into a released view':
        'TypeError: readinto() argument must be read-write bytes-like object, not memoryview',
    'struct into a released view':
        'TypeError: argument must be read-write bytes-like object, not memoryview',
    'bytes of a released view':
        'ValueError: operation forbidden on released memoryview object',
    'join a released view':
        'TypeError: sequence item 0: expected a bytes-like object, memoryview found',
    'a hash outlives the release':
        True,
    'a released view hashed first':
        'ValueError: operation forbidden on released memoryview object',
    'hash over a bytearray':
        "TypeError: unhashable type: 'bytearray'",
    'hash over a writable view':
        'ValueError: cannot hash writable memoryview object',
    'hash of a slice':
        True,
    'hash of a stepped slice':
        True,
    'released by what it hashes':
        'BufferError: memoryview has 1 exported buffer',
    'and not released':
        b'AAAA',
    'hash over a hashable array':
        True,
    'released by its separator':
        'BufferError: memoryview has 1 exported buffer',
    'and by name':
        'BufferError: memoryview has 1 exported buffer',
    'and still a view':
        '61:62:63',
    'a stepped view released by its separator':
        '63:62:61',
    'and that is released':
        'ValueError: operation forbidden on released memoryview object',
    'a view of an array':
        [True, True, True, True, True, True, True, True],
    'and its hash':
        "TypeError: unhashable type: 'array.array'",
    'hash over what __buffer__ hands out':
        True,
    'item by an index':
        ('ValueError: operation forbidden on released memoryview object', True),
    'slice to an index':
        (([255, 255, 255, 255], False, 'B'), True),
    'slice from an index':
        (([255, 255, 255, 255], False, 'B'), True),
    'slice by a step':
        (([255, 255], False, 'B'), True),
    'item by two indices, first':
        ('ValueError: operation forbidden on released memoryview object', True),
    'item by two indices, last':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store at an index':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store to a slice':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store from a slice':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store at two indices':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, b':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, B':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, h':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, H':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, i':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, I':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, l':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, L':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, q':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, Q':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, n':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store an index, N':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store a float, e':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store a float, f':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store a float, d':
        ('ValueError: operation forbidden on released memoryview object', True),
    'store a bool':
        ('ValueError: operation forbidden on released memoryview object', True),
    'a store that releases nothing':
        (None, True),
    'a wrong value':
        ("TypeError: memoryview: invalid type for format 'h'", True),
    'pickle 0':
        "TypeError: cannot pickle 'memoryview' object",
    'pickle 1':
        "TypeError: cannot pickle 'memoryview' object",
    'pickle 2':
        'TypeError: cannot pickle memoryview objects',
    'pickle 3':
        'TypeError: cannot pickle memoryview objects',
    'pickle 4':
        'TypeError: cannot pickle memoryview objects',
    'pickle 5':
        'TypeError: cannot pickle memoryview objects',
    'copy':
        'TypeError: cannot pickle memoryview objects',
    'deepcopy':
        'TypeError: cannot pickle memoryview objects',
    '__reduce__':
        "TypeError: cannot pickle 'memoryview' object",
    '__reduce_ex__':
        ["TypeError: cannot pickle 'memoryview' object", "TypeError: cannot pickle 'memoryview' object", 'TypeError: cannot pickle memoryview objects', 'TypeError: cannot pickle memoryview objects'],
    'no argument':
        "TypeError: memoryview() missing required argument 'object' (pos 1)",
    'two arguments':
        'TypeError: memoryview() takes at most 1 argument (2 given)',
    'another name':
        "TypeError: memoryview() missing required argument 'object' (pos 1)",
    'one too many by name':
        'TypeError: memoryview() takes at most 1 argument (2 given)',
    'by name':
        b'a',
}


def mismatches():
    return [(k, r.get(k, 'missing'), EXPECTED.get(k, 'unexpected'))
            for k in {**EXPECTED, **r} if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]]


if __name__ == '__main__':
    bad = {k: (got, want) for k, got, want in mismatches()}
    for name in EXPECTED:
        if name in bad:
            print('FAIL', name, 'got %r, want %r' % bad[name])
        else:
            print('OK  ', name)

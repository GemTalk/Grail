"""bytearray.hex(sep) while the separator's own __len__ runs Python code.

EXPECTED is CPython 3.14's: run this file under it to check.
"""
r = {}


def says(call, *args, **kw):
    try:
        return call(*args, **kw)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def separator(base, text, action, length=1):
    class Separator(base):
        def __len__(self):
            action()
            return length
    return Separator(text)


ACTIONS = {
    'clear': lambda b: b.clear(),
    'append': lambda b: b.append(1),
    'pop': lambda b: b.pop(),
    'extend': lambda b: b.extend(b'abcdefgh'),
    'delitem': lambda b: b.__delitem__(0),
    'setitem': lambda b: b.__setitem__(0, 7),
}

for name, action in ACTIONS.items():
    for base, text in ((bytes, b':'), (str, ':')):
        for args in ((), (2,), (-2,)):
            b = bytearray(b'\xaa\xbb\xcc')
            sep = separator(base, text, lambda: action(b))
            answer = says(b.hex, sep, *args)
            after = bytes(b)
            # Nothing is left held: the bytearray can be resized again.
            r['%s %s %s' % (name, base.__name__, args)] = (answer, after, says(b.append, 1), len(b))

b = bytearray()
r['an empty one'] = (says(b.hex, separator(bytes, b':', lambda: b.append(5))), bytes(b))


def fail():
    raise KeyError('x')


b = bytearray(b'abc')
r['a __len__ that raises'] = (says(b.hex, separator(bytes, b':', fail)), says(b.append, 1), bytes(b))
b = bytearray(b'abc')
r['a length of two'] = (says(b.hex, separator(bytes, b':', fail.__name__.upper, 2)), says(b.append, 1))
b = bytearray(b'abcd')
r['keywords'] = (says(b.hex, sep=separator(bytes, b':', b.clear), bytes_per_sep=2), bytes(b))
b = bytearray(b'abcd')
r['an inner hex'] = (says(b.hex, separator(bytes, b':', lambda: b.hex(':'))), says(b.append, 1))
b = bytearray(b'abcd')
r['released after an inner hex'] = says(b.hex, separator(bytes, b':', lambda: (b.hex(':'), b.clear())))
r['bytes'] = says(b'abcd'.hex, separator(bytes, b':', lambda: None))


class Index:
    def __init__(self, answer, action=lambda: None):
        self.answer, self.action = answer, action

    def __index__(self):
        self.action()
        return self.answer


b = bytearray(b'abcd')
r['__index__ may resize'] = (says(b.hex, ':', Index(2, b.clear)), bytes(b))
for data in (b'abcd', bytearray(b'abcd')):
    kind = type(data).__name__
    r[kind + ' __index__'] = says(data.hex, ':', Index(3))
    r[kind + ' True'] = says(data.hex, ':', True)
    r[kind + ' a float'] = says(data.hex, ':', 2.0)
    r[kind + ' None'] = says(data.hex, ':', None)
    r[kind + ' too large'] = says(data.hex, ':', 2 ** 31)
    r[kind + ' too small'] = says(data.hex, ':', -2 ** 31 - 1)
    r[kind + ' largest'] = says(data.hex, ':', 2 ** 31 - 1)
    r[kind + ' smallest'] = says(data.hex, ':', -2 ** 31)
    r[kind + ' too large comes first'] = says(data.hex, 'ab', 2 ** 31)

EXPECTED = {
    'clear bytes ()':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'clear bytes (2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'clear bytes (-2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'clear str ()':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'clear str (2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'clear str (-2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'append bytes ()':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'append bytes (2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'append bytes (-2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'append str ()':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'append str (2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'append str (-2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'pop bytes ()':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'pop bytes (2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'pop bytes (-2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'pop str ()':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'pop str (2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'pop str (-2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'extend bytes ()':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'extend bytes (2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'extend bytes (-2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'extend str ()':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'extend str (2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'extend str (-2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'delitem bytes ()':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'delitem bytes (2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'delitem bytes (-2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'delitem str ()':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'delitem str (2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'delitem str (-2,)':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'\xaa\xbb\xcc', None, 4),
    'setitem bytes ()':
        ('07:bb:cc', b'\x07\xbb\xcc', None, 4),
    'setitem bytes (2,)':
        ('07:bbcc', b'\x07\xbb\xcc', None, 4),
    'setitem bytes (-2,)':
        ('07bb:cc', b'\x07\xbb\xcc', None, 4),
    'setitem str ()':
        ('07:bb:cc', b'\x07\xbb\xcc', None, 4),
    'setitem str (2,)':
        ('07:bbcc', b'\x07\xbb\xcc', None, 4),
    'setitem str (-2,)':
        ('07bb:cc', b'\x07\xbb\xcc', None, 4),
    'an empty one':
        ('BufferError: Existing exports of data: object cannot be re-sized', b''),
    'a __len__ that raises':
        ("KeyError: 'x'", None, b'abc\x01'),
    'a length of two':
        ('ValueError: sep must be length 1.', None),
    'keywords':
        ('BufferError: Existing exports of data: object cannot be re-sized', b'abcd'),
    'an inner hex':
        ('61:62:63:64', None),
    'released after an inner hex':
        'BufferError: Existing exports of data: object cannot be re-sized',
    'bytes':
        '61:62:63:64',
    '__index__ may resize':
        ('', b''),
    'bytes __index__':
        '61:626364',
    'bytes True':
        '61:62:63:64',
    'bytes a float':
        "TypeError: 'float' object cannot be interpreted as an integer",
    'bytes None':
        "TypeError: 'NoneType' object cannot be interpreted as an integer",
    'bytes too large':
        'OverflowError: Python int too large to convert to C int',
    'bytes too small':
        'OverflowError: Python int too large to convert to C int',
    'bytes largest':
        '61626364',
    'bytes smallest':
        '61626364',
    'bytes too large comes first':
        'OverflowError: Python int too large to convert to C int',
    'bytearray __index__':
        '61:626364',
    'bytearray True':
        '61:62:63:64',
    'bytearray a float':
        "TypeError: 'float' object cannot be interpreted as an integer",
    'bytearray None':
        "TypeError: 'NoneType' object cannot be interpreted as an integer",
    'bytearray too large':
        'OverflowError: Python int too large to convert to C int',
    'bytearray too small':
        'OverflowError: Python int too large to convert to C int',
    'bytearray largest':
        '61626364',
    'bytearray smallest':
        '61626364',
    'bytearray too large comes first':
        'OverflowError: Python int too large to convert to C int',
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

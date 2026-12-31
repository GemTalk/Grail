"""A bytes pattern searches anything with a buffer, as CPython's does: an
array, a memoryview, an object with __buffer__ -- through a compiled pattern's
methods as through the module's functions.

EXPECTED is CPython 3.14's output; mismatches() is what the Smalltalk test case
asserts is empty.
"""

import array
import re


def t(f):
    try:
        return f()
    except Exception as e:
        # Grail names a Python class in a C message with its module.
        return '%s: %s' % (type(e).__name__, str(e).replace(__name__ + '.', ''))


class Exporter:
    def __init__(self, data):
        self.data = data

    def __buffer__(self, flags):
        return memoryview(self.data)


class Refuses:
    def __buffer__(self, flags):
        raise ValueError('no')


P = re.compile(b'(b+)(c)?')
SUBJECTS = {
    'array b': lambda: array.array('b', b'abbcb'),
    'array B': lambda: array.array('B', b'abbcb'),
    'array H': lambda: array.array('H', b'xbbcb.'),
    'memoryview': lambda: memoryview(b'abbcb'),
    'memoryview of a bytearray': lambda: memoryview(bytearray(b'abbcb')),
    'memoryview slice': lambda: memoryview(b'xxabbcbxx')[2:-2],
    'every other item': lambda: memoryview(b'a_b_b_c_b_')[::2],
    'an exporter': lambda: Exporter(b'abbcb'),
    'an exporter of nothing': lambda: Exporter(b''),
    'one that refuses': lambda: Refuses(),
    'empty array': lambda: array.array('d'),
    'str': lambda: 'abbcb',
    'int': lambda: 5,
    'list': lambda: [98],
    'type': lambda: memoryview,
}

r = {}
for name, make in SUBJECTS.items():
    r[name + ': search'] = t(lambda: P.search(make()).groups())
    r[name + ': findall'] = t(lambda: P.findall(make()))
    r[name + ': finditer'] = t(lambda: [m.span() for m in P.finditer(make())])
    r[name + ': split'] = t(lambda: re.split(b'b', make()))
    r[name + ': sub'] = t(lambda: P.sub(b'<\\1>', make()))
    r[name + ': subn'] = t(lambda: re.subn(b'b', lambda m: m[0] * 2, make()))
    r[name + ': fullmatch'] = t(lambda: re.fullmatch(b'.*', make())[0])


def the_subject_itself():
    s = memoryview(b'abbcb')
    m = P.search(s)
    return m.string is s, m.start(1), m.end(1), m[1], type(m[1]).__name__, m.expand(b'\\1!')


r['the match keeps the subject'] = t(the_subject_itself)
r['pos and endpos'] = t(lambda: P.search(memoryview(b'abbcb'), 3, 5).span())
r['str pattern'] = t(lambda: re.search('b', memoryview(b'abb')))
r['a scanner'] = t(lambda: [m[0] for m in iter(P.scanner(memoryview(b'abcbb')).search, None)])
r['the view can be released'] = t(lambda: (lambda v: (P.search(v)[0], v.release()))(memoryview(b'abb')))


def released():
    v = memoryview(b'abb')
    v.release()
    return P.search(v)


r['a released view'] = t(released)
r['template of a view'] = t(lambda: P.sub(memoryview(b'z'), b'abb'))


def sub_and_the_subject():
    s = array.array('B', b'abbcb')
    seen = []
    out = P.sub(lambda m: seen.append(m.string is s) or b'-', s, 1)
    return out, seen


class Bytes(bytes):
    pass


class Str(str):
    pass


r['a scanner that matches'] = t(lambda: [m.span() for m in iter(
    re.compile(b'b*').scanner(memoryview(b'bba')).match, None)][:9])
r['a callable sees the subject itself'] = t(sub_and_the_subject)
r['sub over a bytes subclass'] = t(lambda: P.sub(b'<\\1>', Bytes(b'abbcb')))
r['sub over a bytearray'] = t(lambda: P.sub(b'<\\1>', bytearray(b'abbcb')))
r['sub over a str subclass'] = t(lambda: re.sub('(b+)', '<\\1>', Str('abbcb')))
r['sub over a lone surrogate'] = t(lambda: ascii(re.sub('(b+)', '<\\1>', 'a\ud800bb')))
r['str pattern: sub over an array'] = t(lambda: re.sub('(b+)', '<\\1>', array.array('B', b'abb')))
r['str pattern: sub over an int'] = t(lambda: re.sub('(b+)', '<\\1>', 5))

EXPECTED = {
    'array b: search':
        (b'bb', b'c'),
    'array b: findall':
        [(b'bb', b'c'), (b'b', b'')],
    'array b: finditer':
        [(1, 4), (4, 5)],
    'array b: split':
        [b'a', b'', b'c', b''],
    'array b: sub':
        b'a<bb><b>',
    'array b: subn':
        (b'abbbbcbb', 3),
    'array b: fullmatch':
        b'abbcb',
    'array B: search':
        (b'bb', b'c'),
    'array B: findall':
        [(b'bb', b'c'), (b'b', b'')],
    'array B: finditer':
        [(1, 4), (4, 5)],
    'array B: split':
        [b'a', b'', b'c', b''],
    'array B: sub':
        b'a<bb><b>',
    'array B: subn':
        (b'abbbbcbb', 3),
    'array B: fullmatch':
        b'abbcb',
    'array H: search':
        (b'bb', b'c'),
    'array H: findall':
        [(b'bb', b'c'), (b'b', b'')],
    'array H: finditer':
        [(1, 4), (4, 5)],
    'array H: split':
        [b'x', b'', b'c', b'.'],
    'array H: sub':
        b'x<bb><b>.',
    'array H: subn':
        (b'xbbbbcbb.', 3),
    'array H: fullmatch':
        b'xbbcb.',
    'memoryview: search':
        (b'bb', b'c'),
    'memoryview: findall':
        [(b'bb', b'c'), (b'b', b'')],
    'memoryview: finditer':
        [(1, 4), (4, 5)],
    'memoryview: split':
        [b'a', b'', b'c', b''],
    'memoryview: sub':
        b'a<bb><b>',
    'memoryview: subn':
        (b'abbbbcbb', 3),
    'memoryview: fullmatch':
        b'abbcb',
    'memoryview of a bytearray: search':
        (b'bb', b'c'),
    'memoryview of a bytearray: findall':
        [(b'bb', b'c'), (b'b', b'')],
    'memoryview of a bytearray: finditer':
        [(1, 4), (4, 5)],
    'memoryview of a bytearray: split':
        [b'a', b'', b'c', b''],
    'memoryview of a bytearray: sub':
        b'a<bb><b>',
    'memoryview of a bytearray: subn':
        (b'abbbbcbb', 3),
    'memoryview of a bytearray: fullmatch':
        b'abbcb',
    'memoryview slice: search':
        (b'bb', b'c'),
    'memoryview slice: findall':
        [(b'bb', b'c'), (b'b', b'')],
    'memoryview slice: finditer':
        [(1, 4), (4, 5)],
    'memoryview slice: split':
        [b'a', b'', b'c', b''],
    'memoryview slice: sub':
        b'a<bb><b>',
    'memoryview slice: subn':
        (b'abbbbcbb', 3),
    'memoryview slice: fullmatch':
        b'abbcb',
    'every other item: search':
        "TypeError: expected string or bytes-like object, got 'memoryview'",
    'every other item: findall':
        "TypeError: expected string or bytes-like object, got 'memoryview'",
    'every other item: finditer':
        "TypeError: expected string or bytes-like object, got 'memoryview'",
    'every other item: split':
        "TypeError: expected string or bytes-like object, got 'memoryview'",
    'every other item: sub':
        "TypeError: expected string or bytes-like object, got 'memoryview'",
    'every other item: subn':
        "TypeError: expected string or bytes-like object, got 'memoryview'",
    'every other item: fullmatch':
        "TypeError: expected string or bytes-like object, got 'memoryview'",
    'an exporter: search':
        (b'bb', b'c'),
    'an exporter: findall':
        [(b'bb', b'c'), (b'b', b'')],
    'an exporter: finditer':
        [(1, 4), (4, 5)],
    'an exporter: split':
        [b'a', b'', b'c', b''],
    'an exporter: sub':
        b'a<bb><b>',
    'an exporter: subn':
        (b'abbbbcbb', 3),
    'an exporter: fullmatch':
        b'abbcb',
    'an exporter of nothing: search':
        "AttributeError: 'NoneType' object has no attribute 'groups'",
    'an exporter of nothing: findall':
        [],
    'an exporter of nothing: finditer':
        [],
    'an exporter of nothing: split':
        [b''],
    'an exporter of nothing: sub':
        b'',
    'an exporter of nothing: subn':
        (b'', 0),
    'an exporter of nothing: fullmatch':
        b'',
    'one that refuses: search':
        "TypeError: expected string or bytes-like object, got 'Refuses'",
    'one that refuses: findall':
        "TypeError: expected string or bytes-like object, got 'Refuses'",
    'one that refuses: finditer':
        "TypeError: expected string or bytes-like object, got 'Refuses'",
    'one that refuses: split':
        "TypeError: expected string or bytes-like object, got 'Refuses'",
    'one that refuses: sub':
        "TypeError: expected string or bytes-like object, got 'Refuses'",
    'one that refuses: subn':
        "TypeError: expected string or bytes-like object, got 'Refuses'",
    'one that refuses: fullmatch':
        "TypeError: expected string or bytes-like object, got 'Refuses'",
    'empty array: search':
        "AttributeError: 'NoneType' object has no attribute 'groups'",
    'empty array: findall':
        [],
    'empty array: finditer':
        [],
    'empty array: split':
        [b''],
    'empty array: sub':
        b'',
    'empty array: subn':
        (b'', 0),
    'empty array: fullmatch':
        b'',
    'str: search':
        'TypeError: cannot use a bytes pattern on a string-like object',
    'str: findall':
        'TypeError: cannot use a bytes pattern on a string-like object',
    'str: finditer':
        'TypeError: cannot use a bytes pattern on a string-like object',
    'str: split':
        'TypeError: cannot use a bytes pattern on a string-like object',
    'str: sub':
        'TypeError: cannot use a bytes pattern on a string-like object',
    'str: subn':
        'TypeError: cannot use a bytes pattern on a string-like object',
    'str: fullmatch':
        'TypeError: cannot use a bytes pattern on a string-like object',
    'int: search':
        "TypeError: expected string or bytes-like object, got 'int'",
    'int: findall':
        "TypeError: expected string or bytes-like object, got 'int'",
    'int: finditer':
        "TypeError: expected string or bytes-like object, got 'int'",
    'int: split':
        "TypeError: expected string or bytes-like object, got 'int'",
    'int: sub':
        "TypeError: expected string or bytes-like object, got 'int'",
    'int: subn':
        "TypeError: expected string or bytes-like object, got 'int'",
    'int: fullmatch':
        "TypeError: expected string or bytes-like object, got 'int'",
    'list: search':
        "TypeError: expected string or bytes-like object, got 'list'",
    'list: findall':
        "TypeError: expected string or bytes-like object, got 'list'",
    'list: finditer':
        "TypeError: expected string or bytes-like object, got 'list'",
    'list: split':
        "TypeError: expected string or bytes-like object, got 'list'",
    'list: sub':
        "TypeError: expected string or bytes-like object, got 'list'",
    'list: subn':
        "TypeError: expected string or bytes-like object, got 'list'",
    'list: fullmatch':
        "TypeError: expected string or bytes-like object, got 'list'",
    'type: search':
        "TypeError: expected string or bytes-like object, got 'type'",
    'type: findall':
        "TypeError: expected string or bytes-like object, got 'type'",
    'type: finditer':
        "TypeError: expected string or bytes-like object, got 'type'",
    'type: split':
        "TypeError: expected string or bytes-like object, got 'type'",
    'type: sub':
        "TypeError: expected string or bytes-like object, got 'type'",
    'type: subn':
        "TypeError: expected string or bytes-like object, got 'type'",
    'type: fullmatch':
        "TypeError: expected string or bytes-like object, got 'type'",
    'the match keeps the subject':
        (True, 1, 3, b'bb', 'bytes', b'bb!'),
    'pos and endpos':
        (4, 5),
    'str pattern':
        'TypeError: cannot use a string pattern on a bytes-like object',
    'a scanner':
        [b'bc', b'bb'],
    'the view can be released':
        (b'bb', None),
    'a released view':
        "TypeError: expected string or bytes-like object, got 'memoryview'",
    'template of a view':
        b'az',
    'a scanner that matches':
        [(0, 2), (2, 2)],
    'a callable sees the subject itself':
        (b'a-b', [True]),
    'sub over a bytes subclass':
        b'a<bb><b>',
    'sub over a bytearray':
        b'a<bb><b>',
    'sub over a str subclass':
        'a<bb>c<b>',
    'sub over a lone surrogate':
        "'a\\ud800<bb>'",
    'str pattern: sub over an array':
        'TypeError: cannot use a string pattern on a bytes-like object',
    'str pattern: sub over an int':
        "TypeError: expected string or bytes-like object, got 'int'",
}


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')

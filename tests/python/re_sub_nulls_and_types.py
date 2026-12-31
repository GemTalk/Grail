"""re.sub and re.subn with a plain replacement keep null characters (#3737) and
raise TypeError for a replacement of the wrong type (#3736).

A str lost everything after a null, even when nothing matched, and a str
replacement on bytes ended the session.  CPython 3.14's answers.
"""

import re


def _error(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


S = 'a\0b,c\0d'
B = b'a\0b,c\0d'


class Str(str):
    pass


class Bytes(bytes):
    pass


RESULTS = [
    ('no match', re.sub('zz', 'Q', S), S),
    ('one match', re.sub('b', 'Q', S), 'a\0Q,c\0d'),
    ('subn', re.subn('b', 'Q', S), ('a\0Q,c\0d', 1)),
    ('subn, no match', re.subn('zz', 'Q', S), (S, 0)),
    ('null in the replacement', re.sub(',', '\0', S), 'a\0b\0c\0d'),
    ('null matched', re.sub('\0', '-', S), 'a-b,c-d'),
    ('null first and last', re.sub('x', 'y', '\0x\0'), '\0y\0'),
    ('only nulls', re.sub('x', 'y', '\0\0\0'), '\0\0\0'),
    ('empty replacement', re.sub('[a-d]', '', S), '\0,\0'),
    ('empty matches', re.sub('', '-', 'a\0'), '-a-\0-'),
    ('count', re.sub('\0', '-', S, count=1), 'a-b,c\0d'),
    ('wide characters', re.sub('b', '\xe9\u20ac\U0001f600', 'xb\0\xff\u0800'),
     'x\xe9\u20ac\U0001f600\0\xff\u0800'),
    ('long', re.sub('b', 'BB', 'a\0b' * 1000), 'a\0BB' * 1000),
    ('str subclass', re.sub('b', Str('\0Q'), Str(S)), 'a\0\0Q,c\0d'),
    ('group reference', re.sub('(b)', '\\1\0\\1', S), 'a\0b\0b,c\0d'),
    ('function', re.sub('b', lambda m: '\0' + m[0], S), 'a\0\0b,c\0d'),

    ('bytes', re.sub(b'b', b'\0Q', B), b'a\0\0Q,c\0d'),
    ('bytes, no match', re.subn(b'zz', b'Q', B), (B, 0)),
    ('bytes, long', re.sub(b'b', b'BB', b'a\0b' * 1000), b'a\0BB' * 1000),
    ('bytes subclass', re.sub(b'b', Bytes(b'Q'), Bytes(B)), b'a\0Q,c\0d'),
    ('bytearray replacement', re.sub(b'b', bytearray(b'Q'), B),
     b'a\0Q,c\0d'),
    ('bytearray subject', re.sub(b'b', b'Q', bytearray(B)), b'a\0Q,c\0d'),
    ('function answers a memoryview',
     re.sub(b'b', lambda m: memoryview(b'Q'), B), b'a\0Q,c\0d'),

    ('str into bytes', _error(lambda: re.sub(b'x', 'y', b'axb')),
     'TypeError: sequence item 1: expected a bytes-like object, str found'),
    ('str into bytes, first', _error(lambda: re.sub(b'.', 'b', b'c')),
     'TypeError: sequence item 0: expected a bytes-like object, str found'),
    ('str into bytes, subn', _error(lambda: re.subn(b'.', 'b', b'c')),
     'TypeError: sequence item 0: expected a bytes-like object, str found'),
    ('str into bytes, no match', re.sub(b'x', 'y', b'ab'), b'ab'),
    ('function answers a str',
     _error(lambda: re.sub(b'.', lambda m: 'b', b'c')),
     'TypeError: sequence item 0: expected a bytes-like object, str found'),
    ('bytes into str', _error(lambda: re.sub('.', b'b', 'c')),
     'TypeError: sequence item 0: expected str instance, bytes found'),
    ('function answers an int', _error(lambda: re.sub('.', lambda m: 5, 'c')),
     'TypeError: sequence item 0: expected str instance, int found'),
    ('the session goes on', re.sub('b', 'Q', 'abc'), 'aQc'),
]


def mismatches():
    return ['%s: got %r, want %r' % (n, got, want)
            for n, got, want in RESULTS if got != want]


if __name__ == '__main__':
    for name, got, want in RESULTS:
        ok = got == want
        print('OK  ' if ok else 'FAIL', name, '' if ok else (got, want))

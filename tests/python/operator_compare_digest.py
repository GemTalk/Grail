"""``_operator._compare_digest`` answers and refuses as CPython's C function does.

Grail had no ``_operator``, so ``hmac.compare_digest`` could not be imported
once hmac.py became CPython's (it takes the function from ``_operator`` when
there is no ``_hashlib``), and test_operator's "C" variant skipped.  The
function is now Python, after Modules/_operator.c, and these are the cases
where a straightforward port goes wrong: which error a mixed or bufferless
pair raises, non-ASCII strings, and a memoryview of more than one dimension,
which the C code reads as its flat bytes.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import array
import sys
from _operator import _compare_digest

r = {}


def t(label, a, b):
    try:
        r[label] = repr(_compare_digest(a, b))
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


class B(bytes):
    pass


class S(str):
    pass


class AlwaysEqual(bytes):
    def __eq__(self, other):
        return True

    __hash__ = bytes.__hash__


t('bytes empty', b'', b'')
t('bytes equal', b'abc', b'abc')
t('bytes differ', b'abc', b'abd')
t('bytes longer left', b'ab', b'a')
t('bytes longer right', b'a', b'ab')
t('bytearray and bytes', bytearray(b'xy'), b'xy')
t('bytes and bytearray differ', b'xy', bytearray(b'xz'))
t('memoryview and bytes', memoryview(b'abc'), b'abc')
t('str equal', 'abc', 'abc')
t('str differ', 'abc', 'abd')
t('str empty', '', '')
t('str non-ascii', '\xe9', '\xe9')
t('str one non-ascii', 'a', '\xe9')
t('bytes subclass', B(b'q'), b'q')
t('str subclass', S('q'), 'q')
t('__eq__ is not asked', AlwaysEqual(b'1'), b'2')
t('str and bytes', 'a', b'a')
t('bytes and str', b'a', 'a')
t('int and int', 1, 1)
t('None and bytes', None, b'')
t('bytes and float', b'a', 1.0)
t('array of bytes', array.array('b', [1, 2]), b'\x01\x02')
t('array of ints', array.array('i', [1]), bytes(array.array('i', [1])))
t('2-D memoryview', memoryview(bytes(6)).cast('B', (2, 3)), bytes(6))


EXPECTED = {
    '2-D memoryview': 'True',
    'None and bytes': "TypeError: a bytes-like object is required, not 'NoneType'",
    '__eq__ is not asked': 'False',
    'array of bytes': 'True',
    'array of ints': 'True',
    'bytearray and bytes': 'True',
    'bytes and bytearray differ': 'False',
    'bytes and float': "TypeError: a bytes-like object is required, not 'float'",
    'bytes and str': "TypeError: a bytes-like object is required, not 'str'",
    'bytes differ': 'False',
    'bytes empty': 'True',
    'bytes equal': 'True',
    'bytes longer left': 'False',
    'bytes longer right': 'False',
    'bytes subclass': 'True',
    'int and int': "TypeError: unsupported operand types(s) or combination of types: 'int' and 'int'",
    'memoryview and bytes': 'True',
    'str and bytes': "TypeError: a bytes-like object is required, not 'str'",
    'str differ': 'False',
    'str empty': 'True',
    'str equal': 'True',
    'str non-ascii': 'TypeError: comparing strings with non-ASCII characters is not supported',
    'str one non-ascii': 'TypeError: comparing strings with non-ASCII characters is not supported',
    'str subclass': 'True',
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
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

"""``==`` and ``!=`` give the other operand's ``__eq__``/``__ne__`` its turn.

CPython's built-in comparisons answer NotImplemented to an operand of a type
they do not know, and the operator then tries the reflected method on that
operand.  Grail's str, list, tuple, dict, int and float did; bytes, bytearray,
set, frozenset and range answered False (or True for ``!=``) outright, so
``b'x' == xmlrpc.client.Binary(b'x')`` was False and test_xmlrpc's
test_dump_bytes, test_dump_load and test_dump_none failed.

The rows also pin what must NOT change: a foreign operand without its own
``__eq__`` still compares unequal, and same-kind comparisons still work.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import sys

r = {}


def t(label, f):
    try:
        r[label] = repr(f())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


class Eq:
    """Answers its own markers, so a row shows which method ran."""

    def __eq__(self, other):
        return 'EQ'

    def __ne__(self, other):
        return 'NE'


class Wrap:
    """xmlrpc.client.Binary's shape: equal to a bytes holding its data."""

    def __init__(self, data):
        self.data = data

    def __eq__(self, other):
        if isinstance(other, Wrap):
            other = other.data
        return self.data == other


class Plain:
    pass


class BS(bytes):
    pass


e = Eq()
values = [
    ('bytes', b'x'),
    ('bytearray', bytearray(b'x')),
    ('set', {1}),
    ('frozenset', frozenset({1})),
    ('range', range(2)),
    ('str', 'x'),
    ('list', [1]),
    ('tuple', (1,)),
    ('dict', {1: 2}),
    ('int', 1),
]
for name, v in values:
    t('%s == Eq' % name, lambda v=v: v == e)
    t('%s != Eq' % name, lambda v=v: v != e)
    t('%s == Plain' % name, lambda v=v: v == Plain())
    t('%s != Plain' % name, lambda v=v: v != Plain())

# The method itself answers NotImplemented, as CPython's does.
t('bytes.__eq__ int', lambda: bytes.__eq__(b'x', 1))
t('bytes.__ne__ int', lambda: bytes.__ne__(b'x', 1))
t('bytearray.__eq__ int', lambda: bytearray.__eq__(bytearray(b'x'), 1))
t('set.__eq__ list', lambda: set.__eq__({1}, [1]))
t('set.__ne__ list', lambda: set.__ne__({1}, [1]))
t('frozenset.__eq__ list', lambda: frozenset.__eq__(frozenset({1}), [1]))
t('range.__eq__ list', lambda: range.__eq__(range(2), [0, 1]))
t('range.__ne__ list', lambda: range.__ne__(range(2), [0, 1]))

# A Binary-style wrapper, either side, and inside containers.
t('bytes == Wrap', lambda: b'data' == Wrap(b'data'))
t('Wrap == bytes', lambda: Wrap(b'data') == b'data')
t('bytes != Wrap', lambda: b'data' != Wrap(b'data'))
t('bytes == Wrap differ', lambda: b'data' == Wrap(b'other'))
t('list of bytes == list of Wrap', lambda: [b'data'] == [Wrap(b'data')])
t('dict value bytes == Wrap', lambda: {'k': b'data'} == {'k': Wrap(b'data')})

# Unchanged: mixed kinds that are not equal, and kinds that are.
t('bytes == str', lambda: b'x' == 'x')
t('bytes == int', lambda: b'x' == 1)
t('bytes != int', lambda: b'x' != 1)
t('bytes == bytearray', lambda: b'x' == bytearray(b'x'))
t('bytes == memoryview', lambda: b'x' == memoryview(b'x'))
t('bytes == subclass', lambda: b'x' == BS(b'x'))
t('set == frozenset', lambda: {1} == frozenset({1}))
t('set == list', lambda: {1} == [1])
t('set == keys view', lambda: {1} == {1: 2}.keys())
t('set != list', lambda: {1} != [1])
t('range == range', lambda: range(0, 4, 2) == range(0, 3, 2))
t('range == empty range', lambda: range(0) == range(5, 5))
t('range == list', lambda: range(2) == [0, 1])
t('range != list', lambda: range(2) != [0, 1])
t('bytes in list of Wrap', lambda: b'data' in [Wrap(b'data')])

EXPECTED = {
    'Wrap == bytes': 'True',
    'bytearray != Eq': "'NE'",
    'bytearray != Plain': 'True',
    'bytearray == Eq': "'EQ'",
    'bytearray == Plain': 'False',
    'bytearray.__eq__ int': 'NotImplemented',
    'bytes != Eq': "'NE'",
    'bytes != Plain': 'True',
    'bytes != Wrap': 'False',
    'bytes != int': 'True',
    'bytes == Eq': "'EQ'",
    'bytes == Plain': 'False',
    'bytes == Wrap': 'True',
    'bytes == Wrap differ': 'False',
    'bytes == bytearray': 'True',
    'bytes == int': 'False',
    'bytes == memoryview': 'True',
    'bytes == str': 'False',
    'bytes == subclass': 'True',
    'bytes in list of Wrap': 'True',
    'bytes.__eq__ int': 'NotImplemented',
    'bytes.__ne__ int': 'NotImplemented',
    'dict != Eq': "'NE'",
    'dict != Plain': 'True',
    'dict == Eq': "'EQ'",
    'dict == Plain': 'False',
    'dict value bytes == Wrap': 'True',
    'frozenset != Eq': "'NE'",
    'frozenset != Plain': 'True',
    'frozenset == Eq': "'EQ'",
    'frozenset == Plain': 'False',
    'frozenset.__eq__ list': 'NotImplemented',
    'int != Eq': "'NE'",
    'int != Plain': 'True',
    'int == Eq': "'EQ'",
    'int == Plain': 'False',
    'list != Eq': "'NE'",
    'list != Plain': 'True',
    'list == Eq': "'EQ'",
    'list == Plain': 'False',
    'list of bytes == list of Wrap': 'True',
    'range != Eq': "'NE'",
    'range != Plain': 'True',
    'range != list': 'True',
    'range == Eq': "'EQ'",
    'range == Plain': 'False',
    'range == empty range': 'True',
    'range == list': 'False',
    'range == range': 'True',
    'range.__eq__ list': 'NotImplemented',
    'range.__ne__ list': 'NotImplemented',
    'set != Eq': "'NE'",
    'set != Plain': 'True',
    'set != list': 'True',
    'set == Eq': "'EQ'",
    'set == Plain': 'False',
    'set == frozenset': 'True',
    'set == keys view': 'True',
    'set == list': 'False',
    'set.__eq__ list': 'NotImplemented',
    'set.__ne__ list': 'NotImplemented',
    'str != Eq': "'NE'",
    'str != Plain': 'True',
    'str == Eq': "'EQ'",
    'str == Plain': 'False',
    'tuple != Eq': "'NE'",
    'tuple != Plain': 'True',
    'tuple == Eq': "'EQ'",
    'tuple == Plain': 'False',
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

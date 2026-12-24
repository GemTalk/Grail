"""A @classmethod or @staticmethod hides a built-in base's method of its name.

In CPython the nearest class dict in the MRO wins, whatever put the name
there, so a decorated def in a subclass of bytes, str, list, dict or int is
what both the class and its instances read.  Grail compiles a decorated def
onto the metaclass, and gave the subclass the instance-side forwarders and
class-side marker that make it win only over a PYTHON base's def (#1215).
Over a built-in's method every read answered the built-in's: zipfile's
``class _Extra(bytes)`` has ``@classmethod def strip(cls, data, xids)``, and
``_Extra.strip(data, (1,))`` ran bytes.strip, which refused the tuple (nine
test_zipfile errors).

Rows cover a classmethod whose argument count differs from the built-in's
(strip), one whose count matches it (lower), a staticmethod, reads as well as
calls, from the class and from an instance, and a subclass of the subclass.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import struct
import sys
import zipfile

r = {}


def outcome(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__


class B(bytes):
    @classmethod
    def strip(cls, data, xids):
        return ('B.strip', cls.__name__, data, xids)

    @classmethod
    def lower(cls):
        return ('B.lower', cls.__name__)

    @staticmethod
    def upper(a):
        return ('B.upper', a)


class BB(B):
    pass


class S(str):
    @classmethod
    def strip(cls, a, b):
        return ('S.strip', cls.__name__, a, b)

    @staticmethod
    def title():
        return 'S.title'


class L(list):
    @classmethod
    def append(cls, a, b):
        return ('L.append', cls.__name__, a, b)


class D(dict):
    @staticmethod
    def get(key):
        return ('D.get', key)

    @classmethod
    def keys(cls):
        return ('D.keys', cls.__name__)


class I(int):
    @classmethod
    def bit_length(cls, extra):
        return ('I.bit_length', cls.__name__, extra)


b = B(b'  z  ')
r['bytes: class call, other arity'] = outcome(lambda: B.strip(b'x', (1,)))
r['bytes: instance call, other arity'] = outcome(lambda: b.strip(b'x', (1,)))
r['bytes: class read is bound to the class'] = outcome(
    lambda: (B.strip.__self__ is B, B.strip.__func__.__name__))
r['bytes: instance read is bound to the class'] = outcome(lambda: b.strip.__self__ is B)
r['bytes: a call in the builtin arity is refused'] = outcome(lambda: b.strip())
r['bytes: class call, same arity'] = outcome(lambda: B.lower())
r['bytes: instance call, same arity'] = outcome(lambda: b.lower())
r['bytes: staticmethod, class and instance'] = outcome(lambda: (B.upper(1), b.upper(2)))
r['bytes: a subclass of the subclass'] = outcome(
    lambda: (BB.strip(b'x', ()), BB(b'q').lower()))
r['bytes: getattr'] = outcome(lambda: getattr(b, 'strip')(b'x', ()))
r['bytes: the instance is still bytes'] = outcome(lambda: (bytes(b), b + b'!', b.split()))
r['str: classmethod and staticmethod'] = outcome(
    lambda: (S.strip('a', 'b'), S('q').strip('c', 'd'), S.title(), S('q').title()))
r['str: other methods are str'] = outcome(lambda: (S(' q ').lstrip(), S('ab').upper()))
r['list: classmethod'] = outcome(lambda: (L.append(1, 2), L([0]).append(3, 4)))
r['list: the instance is still a list'] = outcome(lambda: (L([1, 2]) + [3], len(L([1]))))
r['dict: staticmethod get and classmethod keys'] = outcome(
    lambda: (D.get(1), D({1: 2}).get(5), D.keys(), D({1: 2}).keys()))
r['dict: item access is still dict'] = outcome(lambda: (D({1: 2})[1], list(D({1: 2}).items())))
r['int: classmethod'] = outcome(lambda: (I.bit_length(9), I(5).bit_length(7)))
r['zipfile._Extra.strip'] = outcome(lambda: zipfile._Extra.strip(
    struct.pack('<HH', 1, 1) + b'a' + struct.pack('<HH', 2, 0), (1,)))


EXPECTED = {
    'bytes: a call in the builtin arity is refused': 'TypeError',
    'bytes: a subclass of the subclass': (('B.strip', 'BB', b'x', ()), ('B.lower', 'BB')),
    'bytes: class call, other arity': ('B.strip', 'B', b'x', (1,)),
    'bytes: class call, same arity': ('B.lower', 'B'),
    'bytes: class read is bound to the class': (True, 'strip'),
    'bytes: getattr': ('B.strip', 'B', b'x', ()),
    'bytes: instance call, other arity': ('B.strip', 'B', b'x', (1,)),
    'bytes: instance call, same arity': ('B.lower', 'B'),
    'bytes: instance read is bound to the class': True,
    'bytes: staticmethod, class and instance': (('B.upper', 1), ('B.upper', 2)),
    'bytes: the instance is still bytes': (b'  z  ', b'  z  !', [b'z']),
    'dict: item access is still dict': (2, [(1, 2)]),
    'dict: staticmethod get and classmethod keys': (('D.get', 1), ('D.get', 5), ('D.keys', 'D'), ('D.keys', 'D')),
    'int: classmethod': (('I.bit_length', 'I', 9), ('I.bit_length', 'I', 7)),
    'list: classmethod': (('L.append', 'L', 1, 2), ('L.append', 'L', 3, 4)),
    'list: the instance is still a list': ([1, 2, 3], 1),
    'str: classmethod and staticmethod': (('S.strip', 'S', 'a', 'b'), ('S.strip', 'S', 'c', 'd'), 'S.title', 'S.title'),
    'str: other methods are str': ('q ', 'AB'),
    'zipfile._Extra.strip': b'\x02\x00\x00\x00',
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

"""A method of bytes, called through the type, refuses a bytearray (#3490).

bytearray is no subclass of bytes, so bytes' descriptors do not apply to
one: ``bytes.decode(bytearray(b'a'))`` is CPython's TypeError.  Grail's
bytearray is a Smalltalk subclass of the class that is Python's bytes, so a
bytes method called through the type took a bytearray as one of its own and
ran on it, though ``issubclass(bytearray, bytes)`` answered False.

The other direction, ``bytearray.decode(b'a')``, is #3544: bytearray's
inherited methods name bytes as their owner, so they cannot refuse one yet.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type and message."""
    try:
        return f()
    except Exception as e:
        return [type(e).__name__, str(e)]


def check(label, f):
    r[label] = outcome(f)


class B(bytes):
    pass


class BA(bytearray):
    pass


METHODS = [
    ('decode', ()), ('upper', ()), ('hex', ()), ('startswith', (b'a',)),
    ('split', ()), ('count', (b'a',)), ('find', (b'a',)),
    ('replace', (b'a', b'b')), ('join', ([b'x', b'y'],)), ('isalpha', ()),
]
SLOTS = [
    ('__str__', ()), ('__repr__', ()), ('__len__', ()), ('__getitem__', (0,)),
    ('__add__', (b'b',)), ('__eq__', (b'a',)), ('__hash__', ()),
    ('__contains__', (97,)), ('__mul__', (2,)), ('__mod__', ((),)),
    ('__iter__', ()),
]


def call_each(owner, receiver, table):
    """owner.name(receiver, *args) for each row of table."""
    out = []
    for name, args in table:
        def call(name=name, args=args):
            v = getattr(owner, name)(receiver, *args)
            if name == '__hash__':
                return type(v).__name__
            if name == '__iter__':
                return list(v)
            return v
        out.append(outcome(call))
    return out


check('bytes methods refuse a bytearray', lambda:
      call_each(bytes, bytearray(b'a'), METHODS))
check('bytes slot wrappers refuse a bytearray', lambda:
      call_each(bytes, bytearray(b'a'), SLOTS))
check('bytes methods refuse a bytearray subclass', lambda:
      call_each(bytes, BA(b'a'), METHODS[:3] + SLOTS[:3]))
check('bytes methods take a bytes subclass', lambda:
      call_each(bytes, B(b'a'), METHODS[:3] + SLOTS[:3]))
check('bytes methods take bytes', lambda:
      call_each(bytes, b'a', METHODS + SLOTS[1:]))
check('bytearray methods take a bytearray', lambda:
      call_each(bytearray, bytearray(b'a'), METHODS[:4] + SLOTS[1:4]))
check('issubclass and isinstance', lambda:
      [issubclass(bytearray, bytes), isinstance(bytearray(), bytes),
       issubclass(BA, bytes), issubclass(B, bytes)])


EXPECTED = {
    'bytes methods refuse a bytearray': [['TypeError', "descriptor 'decode' for 'bytes' objects doesn't apply to a 'bytearray' object"], ['TypeError', "descriptor 'upper' for 'bytes' objects doesn't apply to a 'bytearray' object"], ['TypeError', "descriptor 'hex' for 'bytes' objects doesn't apply to a 'bytearray' object"], ['TypeError', "descriptor 'startswith' for 'bytes' objects doesn't apply to a 'bytearray' object"], ['TypeError', "descriptor 'split' for 'bytes' objects doesn't apply to a 'bytearray' object"], ['TypeError', "descriptor 'count' for 'bytes' objects doesn't apply to a 'bytearray' object"], ['TypeError', "descriptor 'find' for 'bytes' objects doesn't apply to a 'bytearray' object"], ['TypeError', "descriptor 'replace' for 'bytes' objects doesn't apply to a 'bytearray' object"], ['TypeError', "descriptor 'join' for 'bytes' objects doesn't apply to a 'bytearray' object"], ['TypeError', "descriptor 'isalpha' for 'bytes' objects doesn't apply to a 'bytearray' object"]],
    'bytes slot wrappers refuse a bytearray': [['TypeError', "descriptor '__str__' requires a 'bytes' object but received a 'bytearray'"], ['TypeError', "descriptor '__repr__' requires a 'bytes' object but received a 'bytearray'"], ['TypeError', "descriptor '__len__' requires a 'bytes' object but received a 'bytearray'"], ['TypeError', "descriptor '__getitem__' requires a 'bytes' object but received a 'bytearray'"], ['TypeError', "descriptor '__add__' requires a 'bytes' object but received a 'bytearray'"], ['TypeError', "descriptor '__eq__' requires a 'bytes' object but received a 'bytearray'"], ['TypeError', "descriptor '__hash__' requires a 'bytes' object but received a 'bytearray'"], ['TypeError', "descriptor '__contains__' requires a 'bytes' object but received a 'bytearray'"], ['TypeError', "descriptor '__mul__' requires a 'bytes' object but received a 'bytearray'"], ['TypeError', "descriptor '__mod__' requires a 'bytes' object but received a 'bytearray'"], ['TypeError', "descriptor '__iter__' requires a 'bytes' object but received a 'bytearray'"]],
    'bytes methods refuse a bytearray subclass': [['TypeError', "descriptor 'decode' for 'bytes' objects doesn't apply to a 'BA' object"], ['TypeError', "descriptor 'upper' for 'bytes' objects doesn't apply to a 'BA' object"], ['TypeError', "descriptor 'hex' for 'bytes' objects doesn't apply to a 'BA' object"], ['TypeError', "descriptor '__str__' requires a 'bytes' object but received a 'BA'"], ['TypeError', "descriptor '__repr__' requires a 'bytes' object but received a 'BA'"], ['TypeError', "descriptor '__len__' requires a 'bytes' object but received a 'BA'"]],
    'bytes methods take a bytes subclass': ['a', b'A', '61', "b'a'", "b'a'", 1],
    'bytes methods take bytes': ['a', b'A', '61', True, [b'a'], 1, 0, b'b', b'xay', True, "b'a'", 1, 97, b'ab', True, 'int', True, b'aa', b'a', [97]],
    'bytearray methods take a bytearray': ['a', bytearray(b'A'), '61', True, "bytearray(b'a')", 1, 97],
    'issubclass and isinstance': [False, False, False, True],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)

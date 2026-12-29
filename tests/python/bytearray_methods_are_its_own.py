"""bytearray's methods are bytearray's own, and refuse a bytes (#3544).

CPython's bytearray is no subclass of bytes: it defines every method the two
share itself, so ``bytearray.decode`` is ``<method 'decode' of 'bytearray'
objects>``, is not ``bytes.decode``, and raises TypeError for a bytes.
Grail's bytearray inherits most of those methods from the class that is
Python's bytes, so their handles named bytes as the owner, were equal to
bytes' and answered for a bytes: ``bytearray.decode(b'a')`` was 'a'.

The other direction, ``bytes.decode(bytearray(b'a'))``, is #3490.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import inspect
import pickle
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
    ('__len__', ()), ('__getitem__', (0,)), ('__add__', (b'b',)),
    ('__eq__', (b'a',)), ('__contains__', (97,)), ('__mul__', (2,)),
    ('__mod__', ((),)), ('__lt__', (b'b',)), ('__ge__', (b'b',)),
    ('__rmul__', (2,)),
]
# bytearray's own in Grail too: these must stay as they were.
OWN = [('__repr__', ()), ('copy', ()), ('pop', ()), ('append', (98,))]
SHARED = [name for name, args in METHODS + SLOTS]


def call_each(owner, make, table):
    """owner.name(make(), *args) for each row of table."""
    return [outcome(lambda: getattr(owner, name)(make(), *args))
            for name, args in table]


check('bytearray methods refuse a bytes', lambda:
      call_each(bytearray, lambda: b'a', METHODS))
check('bytearray slot wrappers refuse a bytes', lambda:
      call_each(bytearray, lambda: b'a', SLOTS))
check('bytearray methods refuse a bytes subclass', lambda:
      call_each(bytearray, lambda: B(b'a'), METHODS[:3] + SLOTS[:3]))
check('a bytearray subclass reads the same, and refuses a bytes', lambda:
      call_each(BA, lambda: b'a', METHODS[:3] + SLOTS[:3]))
check('bytearray methods take a bytearray', lambda:
      call_each(bytearray, lambda: bytearray(b'a'), METHODS + SLOTS + OWN))
check('bytearray methods take a bytearray subclass', lambda:
      call_each(bytearray, lambda: BA(b'a'), METHODS[:3] + SLOTS[:3] + OWN[1:]))
check('the reprs name bytearray', lambda:
      [repr(getattr(bytearray, n)) for n in SHARED])
check('the qualified names and owners', lambda:
      [(getattr(bytearray, n).__qualname__,
        getattr(bytearray, n).__objclass__ is bytearray) for n in SHARED])
check('through a subclass', lambda:
      [(getattr(BA, n) is getattr(bytearray, n), getattr(BA, n).__qualname__)
       for n in SHARED])
check('bytes keeps its own names', lambda:
      [(getattr(bytes, n).__qualname__,
        getattr(bytes, n).__objclass__ is bytes) for n in SHARED])
check('neither equal nor the same key', lambda:
      [(getattr(bytearray, n) == getattr(bytes, n),
        len({getattr(bytearray, n), getattr(bytes, n)})) for n in SHARED])
check('equal to itself', lambda:
      [bytearray.decode == bytearray.decode, bytearray.decode is bytearray.decode])
check('reduces to bytearray', lambda:
      [bytearray.decode.__reduce__() == (getattr, (bytearray, 'decode')),
       pickle.loads(pickle.dumps(bytearray.decode)) == bytearray.decode,
       pickle.loads(pickle.dumps(bytes.decode)) == bytes.decode])
check('binding', lambda:
      [outcome(lambda: bytearray.decode.__get__(b'a')),
       bytearray.decode.__get__(bytearray(b'a'))(),
       outcome(lambda: bytearray.decode())])
check('inspect finds the class', lambda:
      [(a.name, a.kind, a.defining_class.__name__)
       for a in inspect.classify_class_attrs(bytearray)
       if a.name in ('decode', '__len__', 'append', '__setattr__')])
check('super() from a subclass still reaches them', lambda:
      [super(BA, BA(b'ab')).decode(), super(BA, BA(b'ab')).__len__(),
       super(BA, BA(b'ab')).upper()])


EXPECTED = {
    'bytearray methods refuse a bytes': [['TypeError', "descriptor 'decode' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'upper' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'hex' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'startswith' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'split' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'count' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'find' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'replace' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'join' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'isalpha' for 'bytearray' objects doesn't apply to a 'bytes' object"]],
    'bytearray slot wrappers refuse a bytes': [['TypeError', "descriptor '__len__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__getitem__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__add__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__eq__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__contains__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__mul__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__mod__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__lt__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__ge__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__rmul__' requires a 'bytearray' object but received a 'bytes'"]],
    'bytearray methods refuse a bytes subclass': [['TypeError', "descriptor 'decode' for 'bytearray' objects doesn't apply to a 'B' object"], ['TypeError', "descriptor 'upper' for 'bytearray' objects doesn't apply to a 'B' object"], ['TypeError', "descriptor 'hex' for 'bytearray' objects doesn't apply to a 'B' object"], ['TypeError', "descriptor '__len__' requires a 'bytearray' object but received a 'B'"], ['TypeError', "descriptor '__getitem__' requires a 'bytearray' object but received a 'B'"], ['TypeError', "descriptor '__add__' requires a 'bytearray' object but received a 'B'"]],
    'a bytearray subclass reads the same, and refuses a bytes': [['TypeError', "descriptor 'decode' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'upper' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor 'hex' for 'bytearray' objects doesn't apply to a 'bytes' object"], ['TypeError', "descriptor '__len__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__getitem__' requires a 'bytearray' object but received a 'bytes'"], ['TypeError', "descriptor '__add__' requires a 'bytearray' object but received a 'bytes'"]],
    'bytearray methods take a bytearray': ['a', bytearray(b'A'), '61', True, [bytearray(b'a')], 1, 0, bytearray(b'b'), bytearray(b'xay'), True, 1, 97, bytearray(b'ab'), True, True, bytearray(b'aa'), bytearray(b'a'), True, False, bytearray(b'aa'), "bytearray(b'a')", bytearray(b'a'), 97, None],
    'bytearray methods take a bytearray subclass': ['a', bytearray(b'A'), '61', 1, 97, bytearray(b'ab'), bytearray(b'a'), 97, None],
    'the reprs name bytearray': ["<method 'decode' of 'bytearray' objects>", "<method 'upper' of 'bytearray' objects>", "<method 'hex' of 'bytearray' objects>", "<method 'startswith' of 'bytearray' objects>", "<method 'split' of 'bytearray' objects>", "<method 'count' of 'bytearray' objects>", "<method 'find' of 'bytearray' objects>", "<method 'replace' of 'bytearray' objects>", "<method 'join' of 'bytearray' objects>", "<method 'isalpha' of 'bytearray' objects>", "<slot wrapper '__len__' of 'bytearray' objects>", "<slot wrapper '__getitem__' of 'bytearray' objects>", "<slot wrapper '__add__' of 'bytearray' objects>", "<slot wrapper '__eq__' of 'bytearray' objects>", "<slot wrapper '__contains__' of 'bytearray' objects>", "<slot wrapper '__mul__' of 'bytearray' objects>", "<slot wrapper '__mod__' of 'bytearray' objects>", "<slot wrapper '__lt__' of 'bytearray' objects>", "<slot wrapper '__ge__' of 'bytearray' objects>", "<slot wrapper '__rmul__' of 'bytearray' objects>"],
    'the qualified names and owners': [('bytearray.decode', True), ('bytearray.upper', True), ('bytearray.hex', True), ('bytearray.startswith', True), ('bytearray.split', True), ('bytearray.count', True), ('bytearray.find', True), ('bytearray.replace', True), ('bytearray.join', True), ('bytearray.isalpha', True), ('bytearray.__len__', True), ('bytearray.__getitem__', True), ('bytearray.__add__', True), ('bytearray.__eq__', True), ('bytearray.__contains__', True), ('bytearray.__mul__', True), ('bytearray.__mod__', True), ('bytearray.__lt__', True), ('bytearray.__ge__', True), ('bytearray.__rmul__', True)],
    'through a subclass': [(True, 'bytearray.decode'), (True, 'bytearray.upper'), (True, 'bytearray.hex'), (True, 'bytearray.startswith'), (True, 'bytearray.split'), (True, 'bytearray.count'), (True, 'bytearray.find'), (True, 'bytearray.replace'), (True, 'bytearray.join'), (True, 'bytearray.isalpha'), (True, 'bytearray.__len__'), (True, 'bytearray.__getitem__'), (True, 'bytearray.__add__'), (True, 'bytearray.__eq__'), (True, 'bytearray.__contains__'), (True, 'bytearray.__mul__'), (True, 'bytearray.__mod__'), (True, 'bytearray.__lt__'), (True, 'bytearray.__ge__'), (True, 'bytearray.__rmul__')],
    'bytes keeps its own names': [('bytes.decode', True), ('bytes.upper', True), ('bytes.hex', True), ('bytes.startswith', True), ('bytes.split', True), ('bytes.count', True), ('bytes.find', True), ('bytes.replace', True), ('bytes.join', True), ('bytes.isalpha', True), ('bytes.__len__', True), ('bytes.__getitem__', True), ('bytes.__add__', True), ('bytes.__eq__', True), ('bytes.__contains__', True), ('bytes.__mul__', True), ('bytes.__mod__', True), ('bytes.__lt__', True), ('bytes.__ge__', True), ('bytes.__rmul__', True)],
    'neither equal nor the same key': [(False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2), (False, 2)],
    'equal to itself': [True, True],
    'reduces to bytearray': [True, True, True],
    'binding': [['TypeError', "descriptor 'decode' for 'bytearray' objects doesn't apply to a 'bytes' object"], 'a', ['TypeError', 'unbound method bytearray.decode() needs an argument']],
    'inspect finds the class': [('__len__', 'method', 'bytearray'), ('__setattr__', 'method', 'object'), ('append', 'method', 'bytearray'), ('decode', 'method', 'bytearray')],
    'super() from a subclass still reaches them': ['ab', 2, bytearray(b'AB')],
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

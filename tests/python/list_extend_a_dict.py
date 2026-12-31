"""list.extend, += and list.__init__ take a dict's keys, as iterating it does.

They took its values: ``[].extend({'a': 1})`` was [1]. And the errors of a
bytearray's items: CPython says "byte must be" for all but bytes(), and names
the Python type.
"""
import collections
import sys


def outcome(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


class MyList(list):
    pass


class MyDict(dict):
    pass


class Backwards(dict):
    def __iter__(self):
        return reversed(list(super().__iter__()))


class Index:
    def __init__(self, value):
        self.value = value

    def __index__(self):
        if isinstance(self.value, Exception):
            raise self.value
        return self.value


def extended(iterable):
    a = [0]
    a.extend(iterable)
    return a


def added(iterable):
    a = [0]
    a += iterable
    return a


def initialized(iterable):
    a = [0]
    a.__init__(iterable)
    return a


r = {}
DICTS = {
    'dict': {'a': 1, 'b': 2},
    'subclass': MyDict(a=1, b=2),
    'backwards': Backwards(a=1, b=2),
    'defaultdict': collections.defaultdict(int, a=1, b=2),
    'Counter': collections.Counter('abb'),
    'OrderedDict': collections.OrderedDict(a=1, b=2),
    'ChainMap': collections.ChainMap({'a': 1}, {'b': 2}),
    'empty': {},
}
for name, d in DICTS.items():
    r[name] = extended(d), added(d), initialized(d), list(MyList(d)), extended(d.values())

r['module'] = outcome(extended, sys)
r['self'] = (lambda a: (a.extend(a), a)[1])([1, 2])

OPERATIONS = {
    'extend': lambda v: bytearray().extend([v]),
    'bytearray': lambda v: bytearray([v]),
    'bytes': lambda v: bytes([v]),
    'append': lambda v: bytearray().append(v),
    'insert': lambda v: bytearray(b'a').insert(0, v),
    'store': lambda v: bytearray(b'a').__setitem__(0, v),
    'remove': lambda v: bytearray(b'\x05').remove(v),
}
VALUES = [300, -1, 2 ** 70, 1.5, 'a', '\xe9', b'x', None, (1,), Index(5), Index(256),
          Index('no'), Index(KeyError('mine'))]
for name, operation in OPERATIONS.items():
    r['byte_' + name] = [outcome(operation, v) for v in VALUES]


EXPECTED = {
    'dict':
        ([0, 'a', 'b'], [0, 'a', 'b'], ['a', 'b'], ['a', 'b'], [0, 1, 2]),
    'subclass':
        ([0, 'a', 'b'], [0, 'a', 'b'], ['a', 'b'], ['a', 'b'], [0, 1, 2]),
    'backwards':
        ([0, 'b', 'a'], [0, 'b', 'a'], ['b', 'a'], ['b', 'a'], [0, 1, 2]),
    'defaultdict':
        ([0, 'a', 'b'], [0, 'a', 'b'], ['a', 'b'], ['a', 'b'], [0, 1, 2]),
    'Counter':
        ([0, 'a', 'b'], [0, 'a', 'b'], ['a', 'b'], ['a', 'b'], [0, 1, 2]),
    'OrderedDict':
        ([0, 'a', 'b'], [0, 'a', 'b'], ['a', 'b'], ['a', 'b'], [0, 1, 2]),
    'ChainMap':
        ([0, 'b', 'a'], [0, 'b', 'a'], ['b', 'a'], ['b', 'a'], [0, 2, 1]),
    'empty':
        ([0], [0], [], [], [0]),
    'module':
        "TypeError: 'module' object is not iterable",
    'self':
        [1, 2, 1, 2],
    'byte_extend':
        ['ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'bytes' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "TypeError: 'tuple' object cannot be interpreted as an integer", None, 'ValueError: byte must be in range(0, 256)', 'TypeError: __index__ returned non-int (type str)', "KeyError: 'mine'"],
    'byte_bytearray':
        ['ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'bytes' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "TypeError: 'tuple' object cannot be interpreted as an integer", bytearray(b'\x05'), 'ValueError: byte must be in range(0, 256)', 'TypeError: __index__ returned non-int (type str)', "KeyError: 'mine'"],
    'byte_bytes':
        ['ValueError: bytes must be in range(0, 256)', 'ValueError: bytes must be in range(0, 256)', 'ValueError: bytes must be in range(0, 256)', "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'bytes' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "TypeError: 'tuple' object cannot be interpreted as an integer", b'\x05', 'ValueError: bytes must be in range(0, 256)', 'TypeError: __index__ returned non-int (type str)', "KeyError: 'mine'"],
    'byte_append':
        ['ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'bytes' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "TypeError: 'tuple' object cannot be interpreted as an integer", None, 'ValueError: byte must be in range(0, 256)', 'TypeError: __index__ returned non-int (type str)', "KeyError: 'mine'"],
    'byte_insert':
        ['ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'bytes' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "TypeError: 'tuple' object cannot be interpreted as an integer", None, 'ValueError: byte must be in range(0, 256)', 'TypeError: __index__ returned non-int (type str)', "KeyError: 'mine'"],
    'byte_store':
        ['ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'bytes' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "TypeError: 'tuple' object cannot be interpreted as an integer", None, 'ValueError: byte must be in range(0, 256)', 'TypeError: __index__ returned non-int (type str)', "KeyError: 'mine'"],
    'byte_remove':
        ['ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', 'ValueError: byte must be in range(0, 256)', "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'bytes' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "TypeError: 'tuple' object cannot be interpreted as an integer", None, 'ValueError: byte must be in range(0, 256)', 'TypeError: __index__ returned non-int (type str)', "KeyError: 'mine'"],
}


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')

"""Operations on built-in types that ended the process answer, or raise an
error an except clause sees.

* A container whose elements' own methods change it while it is being walked: a
  value's __repr__ that clears the dict (#2834), an __index__ that empties the
  list it is an index into.
* A str, a float, None or an int too large for a C integer as the count, width or
  position a method takes (#3009).
* More attributes stored through an instance's __dict__ than the object can
  hold (#2630).  CPython has no such limit, so the check asks only that the
  store works or raises a MemoryError.
* A class body that reads or rebinds a name after deleting it (#2392).

Compared with CPython 3.14: run this file with either.
"""

import collections
import copy

r = {}


def outcome(f, *args):
    try:
        return repr(f(*args))
    except (Exception, MemoryError) as e:
        return '%s: %s' % (type(e).__name__, e)


# -- containers changed while they are walked -------------------------------

armed = None


class Element:
    """All hash alike; each method that runs changes the armed container, once."""

    def __init__(self, n):
        self.n = n

    def hit(self):
        global armed
        if armed:
            change, armed = armed, None
            change()

    def __repr__(self):
        self.hit()
        return 'v%d' % self.n

    def __eq__(self, other):
        self.hit()
        return isinstance(other, Element) and self.n == other.n

    def __lt__(self, other):
        self.hit()
        return self.n < other.n

    def __hash__(self):
        return 1

    def __index__(self):
        self.hit()
        return 1

    def __deepcopy__(self, memo):
        self.hit()
        return self


def filled(kind):
    d = kind(int) if kind is collections.defaultdict else kind()
    for i in range(5):
        d[Element(i)] = Element(i + 10)
    return d


WALKS = {
    'repr': repr,
    'format': lambda c: '%s' % c,
    'repr of items': lambda c: repr(c.items()),
    'repr of keys': lambda c: repr(c.keys()),
    'in values': lambda c: Element(99) in c.values(),
    'in': lambda c: Element(99) in c,
    '==': lambda c: c == filled(type(c)),
    'dict()': lambda c: len(dict(c)),
    '|': lambda c: len(dict(c) | filled(dict)),
    'update': lambda c: filled(dict).update(c),
    'copy': lambda c: len(c.copy()),
    'deepcopy': lambda c: len(copy.deepcopy(c)),
    'sorted': lambda c: len(sorted(c)),
}


# CPython copies a dict without comparing its keys, and notices a change while it
# looks for a value; Grail compares and does not notice.  These are only asked to
# return to the program.
RETURNS = {(kind, 'in values') for kind in ('dict', 'defaultdict', 'Counter')} | {
    (kind, name) for kind in ('defaultdict', 'Counter')
    for name in ('dict()', '|', 'copy', 'deepcopy')}


def walked(kind, how):
    global armed
    answers = {}
    for name, walk in WALKS.items():
        c = filled(kind)
        armed = getattr(c, how)
        answer = outcome(walk, c)
        armed = None
        answers[name] = 'returned' if (kind.__name__, name) in RETURNS else (answer, len(c))
    return answers


for kind in (dict, collections.defaultdict, collections.Counter):
    for how in ('clear', 'popitem'):
        r['%s changed by %s' % (kind.__name__, how)] = walked(kind, how)


def indexed(kind, how, f):
    global armed
    c = kind([7, 8, 9])
    armed = getattr(c, how)
    answer = outcome(f, c)
    armed = None
    return answer, list(c)


for kind in (list, bytearray):
    for how in ('clear', 'pop'):
        r['%s: __index__ calls %s' % (kind.__name__, how)] = [
            indexed(kind, how, lambda c: c.insert(Element(0), 1)),
            indexed(kind, how, lambda c: c.pop(Element(0)))]


# -- integer arguments ------------------------------------------------------

class Index:
    def __index__(self):
        return 3


ARGUMENTS = ('x', 1.5, None, True, Index(), -1, -2 ** 70, 2 ** 70)
CALLS = {
    'bytes split': lambda a: b'a,b'.split(b',', a),
    'bytes split at spaces': lambda a: b'a b'.split(None, a),
    'bytes rsplit': lambda a: b'a,b'.rsplit(b',', a),
    'bytes rsplit at spaces': lambda a: b'a b'.rsplit(None, a),
    'bytes replace': lambda a: b'a,b'.replace(b',', b'-', a),
    'bytes expandtabs': lambda a: b'a\tb'.expandtabs(a),
    'bytes center': lambda a: b'ab'.center(a),
    'bytes ljust': lambda a: b'ab'.ljust(a),
    'bytes rjust': lambda a: b'ab'.rjust(a),
    'bytes zfill': lambda a: b'ab'.zfill(a),
    'bytearray split': lambda a: bytearray(b'a,b').split(b',', a),
    'bytearray center': lambda a: bytearray(b'ab').center(a),
    'bytearray zfill': lambda a: bytearray(b'ab').zfill(a),
    'bytearray insert': lambda a: bytearray(b'ab').insert(a, 1),
    'bytearray pop': lambda a: bytearray(b'ab').pop(a),
    'str split': lambda a: 'a,b'.split(',', a),
    'str split at spaces': lambda a: 'a b'.split(None, a),
    'str rsplit': lambda a: 'a,b'.rsplit(',', a),
    'str replace': lambda a: 'a,b'.replace(',', '-', a),
    'str expandtabs': lambda a: 'a\tb'.expandtabs(a),
    'str center': lambda a: 'ab'.center(a),
    'str ljust': lambda a: 'ab'.ljust(a),
    'str rjust': lambda a: 'ab'.rjust(a),
    'str zfill': lambda a: 'ab'.zfill(a),
    'list insert': lambda a: [1].insert(a, 2),
    'list pop': lambda a: [1, 2].pop(a),
    'int to_bytes': lambda a: (5).to_bytes(a),
    'int base': lambda a: int('11', a),
    'bytes()': lambda a: bytes(a),
}
for name, call in CALLS.items():
    r[name] = [outcome(call, a) for a in ARGUMENTS]


# -- a full instance dictionary ---------------------------------------------

class Plain:
    pass


def fill(store):
    o = Plain()
    try:
        store(o)
    except MemoryError:
        return o.a5 == 5
    return len(vars(o)) == 300 and o.a299 == 299


def store_items(o):
    for i in range(300):
        o.__dict__['a%d' % i] = i


r['300 items stored in __dict__'] = fill(store_items)
r['__dict__ updated with 300 items'] = fill(
    lambda o: o.__dict__.update({'a%d' % i: i for i in range(300)}))


# -- a class body that deletes a name ---------------------------------------

shared = 'module'


class ReadsTheGlobal:
    shared = 'class'
    before = shared
    del shared
    after = shared


r['a read after del finds the global'] = (
    ReadsTheGlobal.before, ReadsTheGlobal.after, 'shared' in vars(ReadsTheGlobal))


def read_of_nothing():
    class C:
        gone = 1
        del gone
        y = gone


r['a read after del with no global'] = outcome(read_of_nothing)


class BindsAgain:
    b = 1
    del b
    b = 5
    c = b


r['a name bound again after del'] = BindsAgain.b, BindsAgain.c


class DeletesThroughLocals:
    b = 1
    del locals()['b']
    b = 5


r["a name bound again after del locals()['b']"] = DeletesThroughLocals.b


class DeletesInABranch:
    shared = 'class'
    if shared == 'never':
        del shared
    kept = shared


r['a del that does not run'] = DeletesInABranch.kept


EXPECTED = {
    'dict changed by clear':
        {'repr': ("'{v0: v10}'", 0), 'format': ("'{v0: v10}'", 0), 'repr of items': ("'dict_items([(v0, v10), (v1, v11), (v2, v12), (v3, v13), (v4, v14)])'", 0), 'repr of keys': ("'dict_keys([v0, v1, v2, v3, v4])'", 0), 'in values': 'returned', 'in': ('False', 0), '==': ('False', 0), 'dict()': ('5', 5), '|': ('5', 0), 'update': ('None', 0), 'copy': ('5', 5), 'deepcopy': ('RuntimeError: dictionary changed size during iteration', 0), 'sorted': ('5', 0)},
    'dict changed by popitem':
        {'repr': ("'{v0: v10, v1: v11, v2: v12, v3: v13}'", 4), 'format': ("'{v0: v10, v1: v11, v2: v12, v3: v13}'", 4), 'repr of items': ("'dict_items([(v0, v10), (v1, v11), (v2, v12), (v3, v13), (v4, v14)])'", 4), 'repr of keys': ("'dict_keys([v0, v1, v2, v3, v4])'", 4), 'in values': 'returned', 'in': ('False', 4), '==': ('False', 4), 'dict()': ('5', 5), '|': ('5', 4), 'update': ('None', 4), 'copy': ('5', 5), 'deepcopy': ('RuntimeError: dictionary changed size during iteration', 4), 'sorted': ('5', 4)},
    'defaultdict changed by clear':
        {'repr': ('"defaultdict(<class \'int\'>, {v0: v10})"', 0), 'format': ('"defaultdict(<class \'int\'>, {v0: v10})"', 0), 'repr of items': ("'dict_items([(v0, v10), (v1, v11), (v2, v12), (v3, v13), (v4, v14)])'", 0), 'repr of keys': ("'dict_keys([v0, v1, v2, v3, v4])'", 0), 'in values': 'returned', 'in': ('False', 0), '==': ('False', 0), 'dict()': 'returned', '|': 'returned', 'update': ('None', 0), 'copy': 'returned', 'deepcopy': 'returned', 'sorted': ('5', 0)},
    'defaultdict changed by popitem':
        {'repr': ('"defaultdict(<class \'int\'>, {v0: v10, v1: v11, v2: v12, v3: v13})"', 4), 'format': ('"defaultdict(<class \'int\'>, {v0: v10, v1: v11, v2: v12, v3: v13})"', 4), 'repr of items': ("'dict_items([(v0, v10), (v1, v11), (v2, v12), (v3, v13), (v4, v14)])'", 4), 'repr of keys': ("'dict_keys([v0, v1, v2, v3, v4])'", 4), 'in values': 'returned', 'in': ('False', 4), '==': ('False', 4), 'dict()': 'returned', '|': 'returned', 'update': ('None', 4), 'copy': 'returned', 'deepcopy': 'returned', 'sorted': ('5', 4)},
    'Counter changed by clear':
        {'repr': ("'Counter({v4: v14, v3: v13, v2: v12, v1: v11, v0: v10})'", 0), 'format': ("'Counter({v4: v14, v3: v13, v2: v12, v1: v11, v0: v10})'", 0), 'repr of items': ("'dict_items([(v0, v10), (v1, v11), (v2, v12), (v3, v13), (v4, v14)])'", 0), 'repr of keys': ("'dict_keys([v0, v1, v2, v3, v4])'", 0), 'in values': 'returned', 'in': ('False', 0), '==': ('False', 0), 'dict()': 'returned', '|': 'returned', 'update': ('None', 0), 'copy': 'returned', 'deepcopy': 'returned', 'sorted': ('5', 0)},
    'Counter changed by popitem':
        {'repr': ("'Counter({v4: v14, v3: v13, v2: v12, v1: v11, v0: v10})'", 4), 'format': ("'Counter({v4: v14, v3: v13, v2: v12, v1: v11, v0: v10})'", 4), 'repr of items': ("'dict_items([(v0, v10), (v1, v11), (v2, v12), (v3, v13), (v4, v14)])'", 4), 'repr of keys': ("'dict_keys([v0, v1, v2, v3, v4])'", 4), 'in values': 'returned', 'in': ('False', 4), '==': ('False', 4), 'dict()': 'returned', '|': 'returned', 'update': ('None', 4), 'copy': 'returned', 'deepcopy': 'returned', 'sorted': ('5', 4)},
    'list: __index__ calls clear':
        [('None', [1]), ('IndexError: pop from empty list', [])],
    'list: __index__ calls pop':
        [('None', [7, 1, 8]), ('8', [7])],
    'bytearray: __index__ calls clear':
        [('None', [1]), ('IndexError: pop from empty bytearray', [])],
    'bytearray: __index__ calls pop':
        [('None', [7, 1, 8]), ('8', [7])],
    'bytes split':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "[b'a', b'b']", "[b'a', b'b']", "[b'a', b'b']", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytes split at spaces':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "[b'a', b'b']", "[b'a', b'b']", "[b'a', b'b']", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytes rsplit':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "[b'a', b'b']", "[b'a', b'b']", "[b'a', b'b']", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytes rsplit at spaces':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "[b'a', b'b']", "[b'a', b'b']", "[b'a', b'b']", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytes replace':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "b'a-b'", "b'a-b'", "b'a-b'", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytes expandtabs':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "b'a b'", "b'a  b'", "b'ab'", 'OverflowError: Python int too large to convert to C int', 'OverflowError: Python int too large to convert to C int'],
    'bytes center':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "b'ab'", "b' ab'", "b'ab'", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytes ljust':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "b'ab'", "b'ab '", "b'ab'", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytes rjust':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "b'ab'", "b' ab'", "b'ab'", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytes zfill':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "b'ab'", "b'0ab'", "b'ab'", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytearray split':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "[bytearray(b'a'), bytearray(b'b')]", "[bytearray(b'a'), bytearray(b'b')]", "[bytearray(b'a'), bytearray(b'b')]", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytearray center':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "bytearray(b'ab')", "bytearray(b' ab')", "bytearray(b'ab')", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytearray zfill':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "bytearray(b'ab')", "bytearray(b'0ab')", "bytearray(b'ab')", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytearray insert':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", 'None', 'None', 'None', 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'bytearray pop':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", '98', 'IndexError: pop index out of range', '98', 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'str split':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "['a', 'b']", "['a', 'b']", "['a', 'b']", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'str split at spaces':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "['a', 'b']", "['a', 'b']", "['a', 'b']", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'str rsplit':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "['a', 'b']", "['a', 'b']", "['a', 'b']", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'str replace':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "'a-b'", "'a-b'", "'a-b'", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'str expandtabs':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "'a b'", "'a  b'", "'ab'", 'OverflowError: Python int too large to convert to C int', 'OverflowError: Python int too large to convert to C int'],
    'str center':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "'ab'", "' ab'", "'ab'", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'str ljust':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "'ab'", "'ab '", "'ab'", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'str rjust':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "'ab'", "' ab'", "'ab'", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'str zfill':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "'ab'", "'0ab'", "'ab'", 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'list insert':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", 'None', 'None', 'None', 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'list pop':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", '2', 'IndexError: pop index out of range', '2', 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'int to_bytes':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", "b'\\x05'", "b'\\x00\\x00\\x05'", 'ValueError: length argument must be non-negative', 'OverflowError: Python int too large to convert to C ssize_t', 'OverflowError: Python int too large to convert to C ssize_t'],
    'int base':
        ["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", 'ValueError: int() base must be >= 2 and <= 36, or 0', '4', 'ValueError: int() base must be >= 2 and <= 36, or 0', 'ValueError: int() base must be >= 2 and <= 36, or 0', 'ValueError: int() base must be >= 2 and <= 36, or 0'],
    'bytes()':
        ['TypeError: string argument without an encoding', "TypeError: cannot convert 'float' object to bytes", "TypeError: cannot convert 'NoneType' object to bytes", "b'\\x00'", "b'\\x00\\x00\\x00'", 'ValueError: negative count', "OverflowError: cannot fit 'int' into an index-sized integer", "OverflowError: cannot fit 'int' into an index-sized integer"],
    '300 items stored in __dict__':
        True,
    '__dict__ updated with 300 items':
        True,
    'a read after del finds the global':
        ('class', 'module', False),
    'a read after del with no global':
        "NameError: name 'gone' is not defined",
    'a name bound again after del':
        (5, 5),
    "a name bound again after del locals()['b']":
        5,
    'a del that does not run':
        'class',
}


def mismatches():
    return [(k, r.get(k), v) for k, v in EXPECTED.items() if r.get(k) != v] + [k for k in r if k not in EXPECTED]


if __name__ == '__main__':
    import sys
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

"""An instance of a list, dict or bytearray subclass grows past a page (#4084).

Grail keeps the attributes of such an instance on the same object as its
elements.  An object with two or more of them could not pass one page in size
(2,034 elements, or 16,272 bytes): append() and a dict store ended the program
with an error no except clause sees, and insert(), extend(), += and a slice
assignment damaged the object, so that a later garbage collection crashed.
OrderedDict is such a class, and failed at about 1,007 entries.

Each row grows a value over the limit in small steps, makes garbage in
between, and then checks the elements and the attributes.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import collections
import copy
import sys

r = {}


class L(list):
    def note(self, value):
        self.late = value


class D(dict):
    pass


class B(bytearray):
    pass


class DD(collections.defaultdict):
    pass


class T(tuple):
    pass


class S(str):
    pass


class Y(bytes):
    pass


class Slots(list):
    __slots__ = ('one', 'two', '__dict__')


def named(value):
    value.a = [1]
    value.b = 'two'
    value.c = 3
    return value


def names(value):
    return (value.a, value.b, value.c, list(value.__dict__))


def churn():
    for i in range(60):
        [None] * 20000


def same(value, model):
    churn()
    return (len(value), type(model)(value) == model, names(value))


def row(name, function):
    try:
        r[name] = repr(function())
    except Exception as e:
        r[name] = type(e).__name__ + ': ' + str(e)


def grow(value, model, step, times):
    """step(x, i) on the value with attributes and on a plain one."""
    named(value)
    for i in range(times):
        step(value, i)
        step(model, i)
        if i % 40 == 0:
            churn()
    return same(value, model)


def iadd(x, i):
    x += [i, i]


def extend_iterator(x, i):
    x.extend(iter((i, i)))


def insert_slice(x, i):
    x[5:5] = [i, i + 1]


def replace_slice(x, i):
    x[-3:] = [i, i, i, i]


START = 1950


def lists(name, step, times=120):
    row('list ' + name,
        lambda: grow(L(range(START)), list(range(START)), step, times))


lists('append', lambda x, i: x.append(i))
lists('insert first', lambda x, i: x.insert(0, i))
lists('insert', lambda x, i: x.insert(7, i))
lists('insert last', lambda x, i: x.insert(len(x), i))
lists('extend a list', lambda x, i: x.extend([i, i]))
lists('extend a tuple', lambda x, i: x.extend((i,)))
lists('extend a range', lambda x, i: x.extend(range(i, i + 2)))
lists('extend a set', lambda x, i: x.extend({i}))
lists('extend an iterator', extend_iterator)
lists('extend itself', lambda x, i: x.extend(x), 2)
lists('+=', iadd)
lists('insert a slice', insert_slice)
lists('replace a slice', replace_slice)
lists('*=', lambda x, i: x.__imul__(3), 1)
lists('__init__', lambda x, i: x.__init__(range(2020 + i)), 30)
lists('one long extend', lambda x, i: x.extend(range(9000)), 1)
lists('from empty', lambda x, i: (x.clear(), x.extend(range(3000))), 2)
lists('reverse', lambda x, i: (x.append(i), x.reverse()))
lists('sort', lambda x, i: (x.append(-i), x.sort()))


def there_and_back():
    x, y = named(L(range(1990))), list(range(1990))
    for i in range(6):
        for k in range(100):
            x.append(k)
            y.append(k)
        churn()
        del x[1000:1100]
        del y[1000:1100]
        x.pop()
        y.pop()
    return same(x, y)


row('list up and down', there_and_back)


def attributes_late(make, sizes):
    answer = []
    for size in sizes:
        x = make(size)
        y = make(size)
        named(x)
        x.d = 4
        del x.a
        x.a = 'again'
        churn()
        answer.append((len(x), x == y, x[0] == y[0], x[-1] == y[-1], names(x)))
    return answer


NEAR = (1990, 2020, 2026, 2028, 2030, 2032, 2033, 2034, 2035, 3000)
BYTES = (16200, 16240, 16256, 16264, 16271, 16272, 16273, 20000)
row('late on a list', lambda: attributes_late(lambda n: L(range(n)), NEAR))
row('late on a tuple', lambda: attributes_late(lambda n: T(range(n)), NEAR))
row('late on a str', lambda: attributes_late(lambda n: S('x' * n), BYTES))
row('late on a wide str', lambda: attributes_late(
    lambda n: S('\u1234' * n), (8100, 8120, 8130, 8136, 8137, 9000)))
row('late on a wider str', lambda: attributes_late(
    lambda n: S('\U0001f600' * n), (4050, 4060, 4066, 4068, 4069, 5000)))
row('late on bytes', lambda: attributes_late(lambda n: Y(b'x' * n), BYTES))
row('late on a bytearray',
    lambda: attributes_late(lambda n: B(b'x' * n), BYTES))


def late_on_a_dict():
    answer = []
    for size in (900, 1000, 1005, 1010, 1100):
        x = named(D.fromkeys(range(size)))
        x.d = 4
        answer.append((x == dict.fromkeys(range(size)), list(x) ==
                       list(range(size)), names(x)))
    return answer


row('late on a dict', late_on_a_dict)


def late_in_a_method():
    x = L(range(2031))
    x.a = 1
    x.b = 2
    x.note(3)
    x.__dict__['d'] = 4
    setattr(x, 'e', 5)
    vars(x).update(f=6)
    return len(x), x == list(range(2031)), vars(x)


row('late in a method', late_in_a_method)


def hashed_late():
    key = S('x' * 16270)
    d = {key: 1}
    named(key)
    return d['x' * 16270], d[key], hash(key) == hash('x' * 16270)


row('a key keeps its hash', hashed_late)


def slots():
    x = Slots(range(1990))
    x.one, x.two = 1, 2
    for name in 'pqrstu':
        setattr(x, name, name)
    for i in range(60):
        x.append(i)
        churn()
    return len(x), x[-1], x.one, x.two, x.p, x.u


row('list with slots', slots)


def dicts(name, x, times=2500):
    def check():
        named(x)
        for i in range(times):
            x[i] = -i
            if i % 200 == 0:
                churn()
        for i in range(0, times, 2):
            del x[i]
        churn()
        for i in range(times, times + 300):
            x[i] = -i
        model = list(range(1, times, 2)) + list(range(times, times + 300))
        return (len(x), list(x) == model, all(x[i] == -i for i in model),
                x.a, x.b, x.c)
    row('dict ' + name, check)


dicts('subclass', D())
dicts('OrderedDict', collections.OrderedDict())
dicts('Counter', collections.Counter())
dicts('defaultdict', DD(int))


def ordered():
    d = collections.OrderedDict((i, str(i)) for i in range(1500))
    d.move_to_end(0)
    d.move_to_end(1499, last=False)
    e = d.copy()
    return (len(d), next(iter(d)), next(reversed(d)), d == e,
            d.popitem(), len(e))


row('OrderedDict', ordered)


def byte_arrays(name, step, times=60):
    data = b'x' * 16100
    row('bytearray ' + name,
        lambda: grow(B(data), bytearray(data), step, times))


byte_arrays('append', lambda x, i: x.append(i), 200)
byte_arrays('insert', lambda x, i: x.insert(5, i), 200)
byte_arrays('extend', lambda x, i: x.extend(b'abcd'))
byte_arrays('+=', lambda x, i: x.__iadd__(b'abcd'))
byte_arrays('*=', lambda x, i: x.__imul__(2), 1)
byte_arrays('insert a slice',
            lambda x, i: x.__setitem__(slice(5, 5), b'abcd'))
byte_arrays('resize', lambda x, i: x.resize(len(x) + 4))


def copies():
    answer = []
    for size in (2020, 2030, 2034, 2100):
        x = L(range(size - 5))
        named(x)
        for i in range(5):
            x.append(i)
        y = copy.copy(x)
        z = copy.deepcopy(x)
        for i in range(60):
            y.append(i)
            z.append(i)
        churn()
        answer.append((len(x), len(y), y == z, x == y[:size], names(x),
                       names(y), names(z), type(y).__name__))
    return answer


row('copies', copies)


EXPECTED = {
    'list append':
        "(2070, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list insert first':
        "(2070, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list insert':
        "(2070, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list insert last':
        "(2070, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list extend a list':
        "(2190, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list extend a tuple':
        "(2070, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list extend a range':
        "(2190, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list extend a set':
        "(2070, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list extend an iterator':
        "(2190, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list extend itself':
        "(7800, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list +=':
        "(2190, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list insert a slice':
        "(2190, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list replace a slice':
        "(2070, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list *=':
        "(5850, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list __init__':
        "(2049, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list one long extend':
        "(10950, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list from empty':
        "(3000, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list reverse':
        "(2070, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list sort':
        "(2070, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'list up and down':
        "(1984, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'late on a list':
        "[(1990, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2020, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2026, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2028, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2030, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2032, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2033, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2034, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2035, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (3000, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a']))]",
    'late on a tuple':
        "[(1990, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2020, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2026, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2028, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2030, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2032, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2033, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2034, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (2035, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (3000, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a']))]",
    'late on a str':
        "[(16200, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16240, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16256, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16264, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16271, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16272, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16273, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (20000, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a']))]",
    'late on a wide str':
        "[(8100, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (8120, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (8130, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (8136, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (8137, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (9000, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a']))]",
    'late on a wider str':
        "[(4050, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (4060, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (4066, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (4068, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (4069, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (5000, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a']))]",
    'late on bytes':
        "[(16200, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16240, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16256, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16264, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16271, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16272, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16273, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (20000, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a']))]",
    'late on a bytearray':
        "[(16200, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16240, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16256, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16264, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16271, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16272, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (16273, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a'])), (20000, True, True, True, ('again', 'two', 3, ['b', 'c', 'd', 'a']))]",
    'late on a dict':
        "[(True, True, ([1], 'two', 3, ['a', 'b', 'c', 'd'])), (True, True, ([1], 'two', 3, ['a', 'b', 'c', 'd'])), (True, True, ([1], 'two', 3, ['a', 'b', 'c', 'd'])), (True, True, ([1], 'two', 3, ['a', 'b', 'c', 'd'])), (True, True, ([1], 'two', 3, ['a', 'b', 'c', 'd']))]",
    'late in a method':
        "(2031, True, {'a': 1, 'b': 2, 'late': 3, 'd': 4, 'e': 5, 'f': 6})",
    'a key keeps its hash':
        '(1, 1, True)',
    'list with slots':
        "(2050, 59, 1, 2, 'p', 'u')",
    'dict subclass':
        "(1550, True, True, [1], 'two', 3)",
    'dict OrderedDict':
        "(1550, True, True, [1], 'two', 3)",
    'dict Counter':
        "(1550, True, True, [1], 'two', 3)",
    'dict defaultdict':
        "(1550, True, True, [1], 'two', 3)",
    'OrderedDict':
        "(1500, 1499, 0, True, (0, '0'), 1500)",
    'bytearray append':
        "(16300, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'bytearray insert':
        "(16300, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'bytearray extend':
        "(16340, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'bytearray +=':
        "(16340, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'bytearray *=':
        "(32200, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'bytearray insert a slice':
        "(16340, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'bytearray resize':
        "(16340, True, ([1], 'two', 3, ['a', 'b', 'c']))",
    'copies':
        "[(2020, 2080, True, True, ([1], 'two', 3, ['a', 'b', 'c']), ([1], 'two', 3, ['a', 'b', 'c']), ([1], 'two', 3, ['a', 'b', 'c']), 'L'), (2030, 2090, True, True, ([1], 'two', 3, ['a', 'b', 'c']), ([1], 'two', 3, ['a', 'b', 'c']), ([1], 'two', 3, ['a', 'b', 'c']), 'L'), (2034, 2094, True, True, ([1], 'two', 3, ['a', 'b', 'c']), ([1], 'two', 3, ['a', 'b', 'c']), ([1], 'two', 3, ['a', 'b', 'c']), 'L'), (2100, 2160, True, True, ([1], 'two', 3, ['a', 'b', 'c']), ([1], 'two', 3, ['a', 'b', 'c']), ([1], 'two', 3, ['a', 'b', 'c']), 'L')]",
}


def mismatches():
    return [(k, EXPECTED.get(k), r.get(k)) for k in sorted({*EXPECTED, *r})
            if EXPECTED.get(k) != r.get(k)]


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

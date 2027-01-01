"""A list sorted by Python code, and ``x in d.values()``, while that code
changes the container.

list.sort() empties the list for as long as a key function or an __lt__ can
look at it, and restores it after.  ``in`` on a dict's values asks an iterator
for each value, which raises once the dict has another size.

Every check is compared with CPython's answer (EXPECTED, printed by
``python3 -I containers_change_in_use.py --emit``).
"""
from collections import OrderedDict, defaultdict
from functools import cmp_to_key

r = {}


def check(name, f):
    try:
        r[name] = repr(f())
    except Exception as e:
        r[name] = '%s: %s' % (type(e).__name__, e)


def sorting(during, values=(3, 1, 2), cls=list, **kw):
    """The list after a sort whose key runs during(the list), and the error."""
    def f():
        l = cls(values)
        seen = []

        def key(x):
            seen.append(len(l))
            during(l)
            return x
        try:
            result = l.sort(key=key, **kw)
        except Exception as e:
            result = '%s: %s' % (type(e).__name__, e)
        return result, list(l), seen, type(l).__name__
    return f


class L(list):
    pass


for name, during in {
    'nothing': lambda l: None,
    'append': lambda l: l.append(0),
    'append and pop': lambda l: (l.append(0), l.pop()),
    'append and pop(0)': lambda l: (l.append(0), l.pop(0)),
    'append and clear': lambda l: (l.append(0), l.clear()),
    'append and del': lambda l: (l.append(0), l.__delitem__(0)),
    'append and del slice': lambda l: (l.append(0), l.__delitem__(slice(None))),
    'append and remove': lambda l: (l.append(0), l.remove(0)),
    'append and empty slice': lambda l: (l.append(0), l.__setitem__(slice(None), [])),
    'insert': lambda l: l.insert(0, 5),
    'extend': lambda l: l.extend([7, 8]),
    'extend nothing': lambda l: l.extend([]),
    '+=': lambda l: l.__iadd__([7]),
    '*=': lambda l: l.__imul__(3),
    'slice': lambda l: l.__setitem__(slice(0, 0), [1]),
    'empty slice': lambda l: l.__setitem__(slice(None), []),
    'clear': lambda l: l.clear(),
    'reverse': lambda l: l.reverse(),
    'sort': lambda l: l.sort(),
    'sort with a key': lambda l: l.sort(key=lambda x: 1 / 0),
    'append and sort': lambda l: (l.append(0), l.sort(key=lambda x: -x)),
    'append, sort, clear': lambda l: (l.append(0), l.sort(key=lambda x: -x), l.clear()),
    'pop': lambda l: l.pop(),
    'index': lambda l: l[0],
    'copy': lambda l: l.copy() == [] or 1 / 0,
}.items():
    check('sort, key does ' + name, sorting(during))
check('sort reverse, key appends', sorting(lambda l: l.append(9), reverse=True))
check('sort of a subclass', sorting(lambda l: l.append(9), cls=L))
check('sort of one', sorting(lambda l: None, values=[1]))
check('sort of one, key appends', sorting(lambda l: l.append(2), values=[1]))
check('sort of none', sorting(lambda l: l.append(2), values=[]))


def raising(at):
    def f():
        l = [3, 1, 2]
        try:
            l.sort(key=lambda x: (l.append(x), 1 / (x - at))[1])
        except ZeroDivisionError as e:
            return str(e), l
    return f


check('a key that raises', raising(2))
check('a key that raises first', raising(3))


class C:
    def __init__(self, value, act):
        self.value, self.act = value, act

    def __lt__(self, other):
        self.act()
        return self.value < other.value


def comparing(act):
    def f():
        l = []
        seen = set()
        l += [C(v, lambda: (seen.add(len(l)), act(l))) for v in (3, 1, 2)]
        try:
            result = l.sort()
        except Exception as e:
            result = '%s: %s' % (type(e).__name__, e)
        return result, [x.value for x in l], sorted(seen)
    return f


check('sort, __lt__ does nothing', comparing(lambda l: None))
check('sort, __lt__ clears', comparing(lambda l: l.clear()))
check('sort, __lt__ appends and pops', comparing(lambda l: (l.append(1), l.pop())))


def compare_function():
    l = [3, 1, 2]
    l.sort(key=cmp_to_key(lambda a, b: a - b + len(l)))
    return l


check('sort, a comparison function', compare_function)


def raising_comparison():
    l = [3, 1, 2]
    l.append(C(1, lambda: None))
    try:
        l.sort()
    except TypeError as e:
        return str(e), len(l)


check('elements that do not compare', raising_comparison)


def handler_sees(during=lambda l: None):
    """What an except clause finds in the list."""
    l = [3, 1, 2]

    def failing(x):
        during(l)
        return 1 / (x - 1)
    try:
        l.sort(key=failing)
    except ZeroDivisionError:
        l.append(l[:])
        return l


check('the handler of a key that raises', handler_sees)
check('the handler of a key that appends and raises',
      lambda: handler_sees(during=lambda l: l.append(0)))


def questions(values, **kw):
    """What the sort of two elements asks."""
    asked = []

    class P:
        def __init__(self, place, value):
            self.place, self.value = place, value

        def __lt__(self, other):
            asked.append((self.place, other.place))
            return self.value < other.value
    l = [P(i, v) for i, v in enumerate(values)]
    l.sort(**kw)
    return [p.place for p in l], asked


for values in (1, 2), (2, 1), (1, 1):
    check('a sort of %s asks' % (values,), lambda: questions(values))
    check('a reversed sort of %s asks' % (values,), lambda: questions(values, reverse=True))


def sorts_twice():
    l = [[3], [1], [2]]
    l.sort()
    l.append([0])
    l.sort(reverse=True)
    l.sort(key=len)
    return l


check('sorts of one list', sorts_twice)
check('sort of ints', lambda: (lambda l: (l.sort(), l))([3, 1, 2]))
check('sort of mixed numbers', lambda: (lambda l: (l.sort(), l))([3, 1.5, True, 2]))
check('sort of str', lambda: (lambda l: (l.sort(reverse=True), l))(['b', 'a', '\xe9', '']))


def with_attributes():
    l = L(range(3000, 0, -1))
    l.a, l.b, l.c = 1, 'two', [3]
    l.sort(key=lambda x: x)
    return len(l), l[0], l[-1], l == sorted(l), l.a, l.b, l.c


check('a long subclass with attributes', with_attributes)


class Eq:
    """Equal to nothing, and runs something when compared."""
    def __init__(self, act):
        self.act, self.asked = act, 0

    def __eq__(self, other):
        self.asked += 1
        self.act(self.asked)
        return False

    __hash__ = object.__hash__


def contains(act, cls=dict):
    def f():
        d = cls()
        for i in range(1, 4):
            d[i] = i
        probe = Eq(lambda n: act(d, n))
        try:
            result = probe in d.values()
        except Exception as e:
            result = '%s: %s' % (type(e).__name__, e)
        return result, probe.asked, len(d)
    return f


for name, act in {
    'nothing': lambda d, n: None,
    'adds': lambda d, n: n < 30 and d.__setitem__(n + 10, 0),
    'adds at the last': lambda d, n: n == 3 and d.__setitem__(n + 10, 0),
    'deletes': lambda d, n: d.pop(n),
    'clears': lambda d, n: d.clear(),
    'stores the same key': lambda d, n: d.__setitem__(1, n),
}.items():
    check('in values, __eq__ ' + name, contains(act))
check('in values of a defaultdict', contains(lambda d, n: d[n + 20], lambda: defaultdict(int)))
check('in values, found', lambda: (2 in {1: 1, 2: 2}.values(), None in {1: None}.values(), 5 in {}.values()))
nan = float('nan')
check('in values, the same nan', lambda: (nan in {1: nan}.values(), float('nan') in {1: nan}.values()))

EXPECTED = {
    'sort, key does nothing':
        "(None, [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does append':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 1, 2], 'list')",
    'sort, key does append and pop':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does append and pop(0)':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does append and clear':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does append and del':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does append and del slice':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does append and remove':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does append and empty slice':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does insert':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 1, 2], 'list')",
    'sort, key does extend':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 2, 4], 'list')",
    'sort, key does extend nothing':
        "(None, [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does +=':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 1, 2], 'list')",
    'sort, key does *=':
        "(None, [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does slice':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 1, 2], 'list')",
    'sort, key does empty slice':
        "(None, [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does clear':
        "(None, [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does reverse':
        "(None, [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does sort':
        "(None, [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does sort with a key':
        "(None, [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does append and sort':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 1, 2], 'list')",
    'sort, key does append, sort, clear':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 0, 0], 'list')",
    'sort, key does pop':
        "('IndexError: pop from empty list', [3, 1, 2], [0], 'list')",
    'sort, key does index':
        "('IndexError: list index out of range', [3, 1, 2], [0], 'list')",
    'sort, key does copy':
        "(None, [1, 2, 3], [0, 0, 0], 'list')",
    'sort reverse, key appends':
        "('ValueError: list modified during sort', [3, 2, 1], [0, 1, 2], 'list')",
    'sort of a subclass':
        "('ValueError: list modified during sort', [1, 2, 3], [0, 1, 2], 'L')",
    'sort of one':
        "(None, [1], [0], 'list')",
    'sort of one, key appends':
        "('ValueError: list modified during sort', [1], [0], 'list')",
    'sort of none':
        "(None, [], [], 'list')",
    'a key that raises':
        "('division by zero', [3, 1, 2])",
    'a key that raises first':
        "('division by zero', [3, 1, 2])",
    'sort, __lt__ does nothing':
        '(None, [1, 2, 3], [0])',
    'sort, __lt__ clears':
        '(None, [1, 2, 3], [0])',
    'sort, __lt__ appends and pops':
        "('ValueError: list modified during sort', [1, 2, 3], [0])",
    'sort, a comparison function':
        '[1, 2, 3]',
    'elements that do not compare':
        "AttributeError: 'int' object has no attribute 'value'",
    'the handler of a key that raises':
        '[3, 1, 2, [3, 1, 2]]',
    'the handler of a key that appends and raises':
        '[3, 1, 2, [3, 1, 2]]',
    'a sort of (1, 2) asks':
        '([0, 1], [(1, 0)])',
    'a reversed sort of (1, 2) asks':
        '([1, 0], [(0, 1)])',
    'a sort of (2, 1) asks':
        '([1, 0], [(1, 0)])',
    'a reversed sort of (2, 1) asks':
        '([0, 1], [(0, 1)])',
    'a sort of (1, 1) asks':
        '([0, 1], [(1, 0)])',
    'a reversed sort of (1, 1) asks':
        '([0, 1], [(0, 1)])',
    'sorts of one list':
        '[[3], [2], [1], [0]]',
    'sort of ints':
        '(None, [1, 2, 3])',
    'sort of mixed numbers':
        '(None, [True, 1.5, 2, 3])',
    'sort of str':
        "(None, ['é', 'b', 'a', ''])",
    'a long subclass with attributes':
        "(3000, 1, 3000, True, 1, 'two', [3])",
    'in values, __eq__ nothing':
        '(False, 3, 3)',
    'in values, __eq__ adds':
        "('RuntimeError: dictionary changed size during iteration', 1, 4)",
    'in values, __eq__ adds at the last':
        "('RuntimeError: dictionary changed size during iteration', 3, 4)",
    'in values, __eq__ deletes':
        "('RuntimeError: dictionary changed size during iteration', 1, 2)",
    'in values, __eq__ clears':
        "('RuntimeError: dictionary changed size during iteration', 1, 0)",
    'in values, __eq__ stores the same key':
        '(False, 3, 3)',
    'in values of a defaultdict':
        "('RuntimeError: dictionary changed size during iteration', 1, 4)",
    'in values, found':
        '(True, True, False)',
    'in values, the same nan':
        '(True, False)',
}


def mismatches():
    return [(k, EXPECTED.get(k), r.get(k)) for k in sorted({*EXPECTED, *r})
            if EXPECTED.get(k) != r.get(k)]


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

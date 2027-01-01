"""sys.setrecursionlimit accepts a limit of 1000 or more, and
sys.getrecursionlimit answers it.

A lower one is refused (GemStone #52046), which differs from CPython on purpose:
lower() checks that refusal on Grail, and only that CPython accepts it there.

EXPECTED is CPython 3.14's output; mismatches() is what the Smalltalk test case
asserts is empty.
"""

import sys


def t(f, *a):
    try:
        return f(*a)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def set_and_read(limit):
    before = sys.getrecursionlimit()
    try:
        return t(sys.setrecursionlimit, limit), sys.getrecursionlimit()
    finally:
        sys.setrecursionlimit(before)


class Index:
    def __index__(self):
        return 5000


def down(n):
    return 0 if n == 0 else 1 + down(n - 1)


def deeper():
    before = sys.getrecursionlimit()
    sys.setrecursionlimit(5000)
    try:
        return down(50)
    finally:
        sys.setrecursionlimit(before)


def runaway():
    return runaway()


def still_raises():
    before = sys.getrecursionlimit()
    sys.setrecursionlimit(1500)
    try:
        runaway()
    except RecursionError:
        return 'RecursionError'
    finally:
        sys.setrecursionlimit(before)


r = {}
r['the default'] = sys.getrecursionlimit()
for limit in (1000, 1001, 10005, 10 ** 9, 2 ** 31 - 1, Index(), 0, -42,
              'x', 1.5, None, 2 ** 31, 2 ** 40):
    name = 'Index()' if isinstance(limit, Index) else repr(limit)
    r['set ' + name] = set_and_read(limit)
r['set nothing'] = t(sys.setrecursionlimit).partition(':')[0]
r['set two'] = t(sys.setrecursionlimit, 1000, 1).partition(':')[0]
r['by its bound name'] = t(getattr(sys, 'setrecursionlimit'), 1000)
r['a call after raising it'] = deeper()
r['runaway recursion after raising it'] = still_raises()
r['put back'] = sys.getrecursionlimit()

EXPECTED = {
    'the default':
        1000,
    'set 1000':
        (None, 1000),
    'set 1001':
        (None, 1001),
    'set 10005':
        (None, 10005),
    'set 1000000000':
        (None, 1000000000),
    'set 2147483647':
        (None, 2147483647),
    'set Index()':
        (None, 5000),
    'set 0':
        ('ValueError: recursion limit must be greater or equal than 1', 1000),
    'set -42':
        ('ValueError: recursion limit must be greater or equal than 1', 1000),
    "set 'x'":
        ("TypeError: 'str' object cannot be interpreted as an integer", 1000),
    'set 1.5':
        ("TypeError: 'float' object cannot be interpreted as an integer", 1000),
    'set None':
        ("TypeError: 'NoneType' object cannot be interpreted as an integer", 1000),
    'set 2147483648':
        ('OverflowError: Python int too large to convert to C int', 1000),
    'set 1099511627776':
        ('OverflowError: Python int too large to convert to C int', 1000),
    'set nothing':
        'TypeError',
    'set two':
        'TypeError',
    'by its bound name':
        None,
    'a call after raising it':
        50,
    'runaway recursion after raising it':
        'RecursionError',
    'put back':
        1000,
    'a lower limit is refused':
        True,
}


def lower():
    answer = t(sys.setrecursionlimit, 999)
    if sys.implementation.name == 'cpython':
        sys.setrecursionlimit(1000)
        return answer is None
    return (answer or '').startswith('NotImplementedError: sys.setrecursionlimit() '
                                     'cannot set a limit below 1000')


r['a lower limit is refused'] = lower()
EXPECTED['a lower limit is refused'] = True


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')

"""List and tuple == compare their elements with Python's == (#3291).

Two lists or two tuples of the same class used to be compared first with
Smalltalk's structural =, and a True from it was trusted.  That compares the
elements with Smalltalk =, which is not Python's ==: a str is = to a bytes or
bytearray of the same contents, and to a canonically equivalent str under
Unicode comparison, and an element's own __eq__ never runs.  So
``['a'] == [b'a']'' was True, ``('a',) in {(b'a',)}'' found the tuple, and a
list of objects whose __eq__ answers False compared equal.

Also here: tuple.index names the tuple in its miss, as CPython's does.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import sys
import time

r = {}


def err(thunk):
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def etype(thunk):
    """The result, or the exception's type alone: CPython words a
    comparison's RecursionError with the stack size it used."""
    try:
        return thunk()
    except Exception as e:
        return type(e).__name__


# ---- str against bytes and bytearray
r["['a'] == [b'a']"] = err(lambda: ['a'] == [b'a'])
r["[b'a'] == ['a']"] = err(lambda: [b'a'] == ['a'])
r["['a'] != [b'a']"] = err(lambda: ['a'] != [b'a'])
r["('a',) == (b'a',)"] = err(lambda: ('a',) == (b'a',))
r["(b'a',) == ('a',)"] = err(lambda: (b'a',) == ('a',))
r["('a', 1) == (b'a', 1)"] = err(lambda: ('a', 1) == (b'a', 1))
r["['a'] == [bytearray(b'a')]"] = err(lambda: ['a'] == [bytearray(b'a')])
r["['ab'] == [b'ab']"] = err(lambda: ['ab'] == [b'ab'])
r["[''] == [b'']"] = err(lambda: [''] == [b''])
r["['\\xe9'] == [b'\\xe9']"] = err(lambda: ['\xe9'] == [b'\xe9'])
r["[['a']] == [[b'a']]"] = err(lambda: [['a']] == [[b'a']])
r["[{'x': 'a'}] == [{'x': b'a'}]"] = err(lambda: [{'x': 'a'}] == [{'x': b'a'}])

# ---- a tuple holding str or bytes, as a key and as a search value
r["{('a',): 1}.get((b'a',))"] = err(lambda: {('a',): 1}.get((b'a',)))
r["('a',) in {(b'a',)}"] = err(lambda: ('a',) in {(b'a',)})
r["(b'a',) in {('a',)}"] = err(lambda: (b'a',) in {('a',)})
r["('a',) in [(b'a',)]"] = err(lambda: ('a',) in [(b'a',)])
r["[('a',)].count((b'a',))"] = err(lambda: [('a',)].count((b'a',)))
r["[('a',)].index((b'a',))"] = err(lambda: [('a',)].index((b'a',)))

# ---- canonically equivalent strs are distinct strs
r["'\\xe9' == 'e\\u0301'"] = err(lambda: '\xe9' == 'e\u0301')
r["['\\xe9'] == ['e\\u0301']"] = err(lambda: ['\xe9'] == ['e\u0301'])
r["('\\xe9',) == ('e\\u0301',)"] = err(lambda: ('\xe9',) == ('e\u0301',))
r["[['\\xe9']] == [['e\\u0301']]"] = err(lambda: [['\xe9']] == [['e\u0301']])
r["('\\xe9',) in [('e\\u0301',)]"] = err(lambda: ('\xe9',) in [('e\u0301',)])


# ---- an element's own __eq__ runs
class MyList(list):
    def __eq__(self, other):
        return False
    __hash__ = None


class MyTuple(tuple):
    def __eq__(self, other):
        return False

    def __hash__(self):
        return 1


class MyStr(str):
    def __eq__(self, other):
        return False

    def __hash__(self):
        return 1


class P:
    def __init__(self, v):
        self.v = v

    def __eq__(self, other):
        return isinstance(other, P) and self.v == other.v
    __hash__ = None


ml1, ml2 = MyList([1]), MyList([1])
mt1, mt2 = MyTuple((1,)), MyTuple((1,))
ms1, ms2 = MyStr('x'), MyStr('x')
r["[MyList([1])] == [MyList([1])]"] = err(lambda: [ml1] == [ml2])
r["[m] == [m] for one MyList (identity)"] = err(lambda: [ml1] == [ml1])
r["(MyTuple((1,)),) == (MyTuple((1,)),)"] = err(lambda: (mt1,) == (mt2,))
r["[MyStr('x')] == [MyStr('x')]"] = err(lambda: [ms1] == [ms2])
r["(MyStr('x'),) == (MyStr('x'),)"] = err(lambda: (ms1,) == (ms2,))
r["[P(1)] == [P(1)]"] = err(lambda: [P(1)] == [P(1)])
r["[P(1)] == [P(2)]"] = err(lambda: [P(1)] == [P(2)])
r["(P(1), 'a') == (P(1), 'a')"] = err(lambda: (P(1), 'a') == (P(1), 'a'))

calls = []


class R:
    def __init__(self, n):
        self.n = n

    def __eq__(self, other):
        calls.append((self.n, other.n))
        return True
    __hash__ = None


r["[R(1), R(2)] == [R(3), R(4)]"] = err(lambda: [R(1), R(2)] == [R(3), R(4)])
r["... the __eq__ calls, left element first"] = list(calls)


class Bad:
    def __eq__(self, other):
        raise RuntimeError('no')
    __hash__ = None


bad = Bad()
r["[Bad()] == [Bad()] raises"] = err(lambda: [Bad()] == [Bad()])
r["[b] == [b] for one Bad (identity, no call)"] = err(lambda: [bad] == [bad])
r["[MyStr('x')] == ['x']"] = err(lambda: [ms1] == ['x'])
r["['x'] == [MyStr('x')] (the subclass's reflected __eq__ first)"] = err(lambda: ['x'] == [ms1])

# ---- strs held in different representations, and nesting
r["['abc'] == ['abc\\u0100'[:3]]"] = err(lambda: ['abc'] == ['abc\u0100'[:3]])
r["['\\u0100x'] == ['\\u0100' + 'x']"] = err(lambda: ['\u0100x'] == ['\u0100' + 'x'])
r["['\\U0001f600'] == [''.join(['\\U0001f600'])]"] = err(lambda: ['\U0001f600'] == [''.join(['\U0001f600'])])
r["['ab'] == ['abc'] (a prefix is not equal)"] = err(lambda: ['ab'] == ['abc'])


def nested(depth, leaf):
    x = [leaf]
    for _ in range(depth):
        x = [1, (x, 'a')]
    return x


r["two lists nested 40 deep"] = err(lambda: nested(40, 'a') == nested(40, 'a'))
r["two lists nested 40 deep, leaves differ"] = err(lambda: nested(40, 'a') == nested(40, b'a'))
cyc1, cyc2 = [], []
cyc1.append(cyc2)
cyc2.append(cyc1)
r["two lists holding each other"] = etype(lambda: cyc1 == cyc2)
tcyc1, tcyc2 = [], []
tcyc1.append((tcyc2,))
tcyc2.append((tcyc1,))
r["two lists holding each other in tuples"] = etype(lambda: tcyc1 == tcyc2)

# ---- what was already right stays right
r["[1, 2.0, 'x', None] == [1.0, 2, 'x', None]"] = err(lambda: [1, 2.0, 'x', None] == [1.0, 2, 'x', None])
r["[True] == [1]"] = err(lambda: [True] == [1])
r["[0.0] == [-0.0]"] = err(lambda: [0.0] == [-0.0])
r["two computed nans: [x] == [y]"] = err(lambda: [float('inf') - float('inf')] == [float('inf') - float('inf')])
r["n = a nan; [n] == [n]"] = err(lambda: (lambda n: [n] == [n])(float('inf') - float('inf')))
r["[1, 2, 3] == [1, 2, 3]"] = err(lambda: [1, 2, 3] == [1, 2, 3])
r["['a', 'b'] == ['a', 'b']"] = err(lambda: ['a', 'b'] == ['a', 'b'])
r["[b'a'] == [b'a']"] = err(lambda: [b'a'] == [b'a'])
r["[(1, 'x')] == [(1, 'x')]"] = err(lambda: [(1, 'x')] == [(1, 'x')])
r["[[1, [2]]] == [[1, [2]]]"] = err(lambda: [[1, [2]]] == [[1, [2]]])
r["[{'k': [1]}] == [{'k': [1]}]"] = err(lambda: [{'k': [1]}] == [{'k': [1]}])
r["[] == []"] = err(lambda: [] == [])
r["() == ()"] = err(lambda: () == ())
r["[1, 2] == [1, 2, 3]"] = err(lambda: [1, 2] == [1, 2, 3])
r["[1, 2] == [1, 3]"] = err(lambda: [1, 2] == [1, 3])
r["(1, 2) == (1, 2)"] = err(lambda: (1, 2) == (1, 2))
r["time.gmtime(0) == time.gmtime(0)"] = err(lambda: time.gmtime(0) == time.gmtime(0))
r["{(1, 'a'): 1}.get((1, 'a'))"] = err(lambda: {(1, 'a'): 1}.get((1, 'a')))
r["(1, 'a') in {(1, 'a')}"] = err(lambda: (1, 'a') in {(1, 'a')})


# ---- tuple.index names the tuple
class T(tuple):
    pass


class L(list):
    pass


r["(1, 2).index(3)"] = err(lambda: (1, 2).index(3))
r["(1, 2).index(1, 1)"] = err(lambda: (1, 2).index(1, 1))
r["(1, 2).index(2, 0, 1)"] = err(lambda: (1, 2).index(2, 0, 1))
r["T((1,)).index(3)"] = err(lambda: T((1,)).index(3))
r["time.gmtime(0).index(-1)"] = err(lambda: time.gmtime(0).index(-1))
r["(1, 2).index(2)"] = err(lambda: (1, 2).index(2))
r["[1, 2].index(3)"] = err(lambda: [1, 2].index(3))
r["L([1]).index(3)"] = err(lambda: L([1]).index(3))

EXPECTED = {
    "['a'] == [b'a']": False,
    "[b'a'] == ['a']": False,
    "['a'] != [b'a']": True,
    "('a',) == (b'a',)": False,
    "(b'a',) == ('a',)": False,
    "('a', 1) == (b'a', 1)": False,
    "['a'] == [bytearray(b'a')]": False,
    "['ab'] == [b'ab']": False,
    "[''] == [b'']": False,
    "['\\xe9'] == [b'\\xe9']": False,
    "[['a']] == [[b'a']]": False,
    "[{'x': 'a'}] == [{'x': b'a'}]": False,
    "{('a',): 1}.get((b'a',))": None,
    "('a',) in {(b'a',)}": False,
    "(b'a',) in {('a',)}": False,
    "('a',) in [(b'a',)]": False,
    "[('a',)].count((b'a',))": 0,
    "[('a',)].index((b'a',))": 'ValueError: list.index(x): x not in list',
    "'\\xe9' == 'e\\u0301'": False,
    "['\\xe9'] == ['e\\u0301']": False,
    "('\\xe9',) == ('e\\u0301',)": False,
    "[['\\xe9']] == [['e\\u0301']]": False,
    "('\\xe9',) in [('e\\u0301',)]": False,
    '[MyList([1])] == [MyList([1])]': False,
    '[m] == [m] for one MyList (identity)': True,
    '(MyTuple((1,)),) == (MyTuple((1,)),)': False,
    "[MyStr('x')] == [MyStr('x')]": False,
    "(MyStr('x'),) == (MyStr('x'),)": False,
    '[P(1)] == [P(1)]': True,
    '[P(1)] == [P(2)]': False,
    "(P(1), 'a') == (P(1), 'a')": True,
    '[R(1), R(2)] == [R(3), R(4)]': True,
    '... the __eq__ calls, left element first': [(1, 3), (2, 4)],
    '[Bad()] == [Bad()] raises': 'RuntimeError: no',
    '[b] == [b] for one Bad (identity, no call)': True,
    "[MyStr('x')] == ['x']": False,
    "['x'] == [MyStr('x')] (the subclass's reflected __eq__ first)": False,
    "['abc'] == ['abc\\u0100'[:3]]": True,
    "['\\u0100x'] == ['\\u0100' + 'x']": True,
    "['\\U0001f600'] == [''.join(['\\U0001f600'])]": True,
    "['ab'] == ['abc'] (a prefix is not equal)": False,
    'two lists nested 40 deep': True,
    'two lists nested 40 deep, leaves differ': False,
    'two lists holding each other': 'RecursionError',
    'two lists holding each other in tuples': 'RecursionError',
    "[1, 2.0, 'x', None] == [1.0, 2, 'x', None]": True,
    '[True] == [1]': True,
    '[0.0] == [-0.0]': True,
    'two computed nans: [x] == [y]': False,
    'n = a nan; [n] == [n]': True,
    '[1, 2, 3] == [1, 2, 3]': True,
    "['a', 'b'] == ['a', 'b']": True,
    "[b'a'] == [b'a']": True,
    "[(1, 'x')] == [(1, 'x')]": True,
    '[[1, [2]]] == [[1, [2]]]': True,
    "[{'k': [1]}] == [{'k': [1]}]": True,
    '[] == []': True,
    '() == ()': True,
    '[1, 2] == [1, 2, 3]': False,
    '[1, 2] == [1, 3]': False,
    '(1, 2) == (1, 2)': True,
    'time.gmtime(0) == time.gmtime(0)': True,
    "{(1, 'a'): 1}.get((1, 'a'))": 1,
    "(1, 'a') in {(1, 'a')}": True,
    '(1, 2).index(3)': 'ValueError: tuple.index(x): x not in tuple',
    '(1, 2).index(1, 1)': 'ValueError: tuple.index(x): x not in tuple',
    '(1, 2).index(2, 0, 1)': 'ValueError: tuple.index(x): x not in tuple',
    'T((1,)).index(3)': 'ValueError: tuple.index(x): x not in tuple',
    'time.gmtime(0).index(-1)': 'ValueError: tuple.index(x): x not in tuple',
    '(1, 2).index(2)': 1,
    '[1, 2].index(3)': 'ValueError: list.index(x): x not in list',
    'L([1]).index(3)': 'ValueError: list.index(x): x not in list',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)

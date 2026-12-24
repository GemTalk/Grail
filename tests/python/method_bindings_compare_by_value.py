"""A method bound by ``__get__`` compares by value, as every bound method does.

CPython's methods are equal when they are bound to the same object and wrap
the same function.  So ``C.m.__get__(c) == c.m``, a second ``C.m.__get__(c)``
equals the first, and their hashes agree.  Grail has two spellings of a bound
method: the one an attribute read answers, which compared by receiver and
selector, and the one a descriptor's ``__get__`` answers, which defined no
``__eq__`` or ``__hash__`` and so was equal only to itself (#3122).  That
included every read of a function set on a class after it was made
(``C.g = g; c.g == c.g`` was False).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import copy
import functools
import sys

r = {}


class C:
    def m(self):
        pass

    def n(self):
        pass

    @classmethod
    def cm(cls):
        pass


class E(C):
    def m(self):
        pass


class F(C):
    pass


class D:
    def m(self):
        pass


def g(self):
    pass


C.g = g
C.lam = lambda self: 1
c, d, e, f = C(), C(), E(), F()
text = 'ab'


def outcome(thunk):
    try:
        return thunk()
    except Exception as ex:
        return type(ex).__name__


# Each pair is the same method spelled two ways, so each must be equal both
# ways, unequal under != both ways, and hash alike.
SAME = [
    ('C.m.__get__(c)', lambda: C.m.__get__(c), 'c.m', lambda: c.m),
    ('C.m.__get__(c)', lambda: C.m.__get__(c), 'C.m.__get__(c)', lambda: C.m.__get__(c)),
    ('C.m.__get__(f)', lambda: C.m.__get__(f), 'f.m', lambda: f.m),
    ('E.m.__get__(e)', lambda: E.m.__get__(e), 'e.m', lambda: e.m),
    ('c.g', lambda: c.g, 'c.g', lambda: c.g),
    ('c.lam', lambda: c.lam, 'c.lam', lambda: c.lam),
    ("vars(C)['cm'].__get__(c)", lambda: vars(C)['cm'].__get__(c), 'C.cm', lambda: C.cm),
    ("vars(C)['cm'].__get__(None, E)", lambda: vars(C)['cm'].__get__(None, E), 'E.cm', lambda: E.cm),
    ('int.__add__.__get__(1)', lambda: int.__add__.__get__(1), '(1).__add__', lambda: (1).__add__),
    ('str.upper.__get__(text)', lambda: str.upper.__get__(text), 'text.upper', lambda: text.upper),
    ("vars(dict)['fromkeys'].__get__(None, dict)",
     lambda: vars(dict)['fromkeys'].__get__(None, dict), 'dict.fromkeys', lambda: dict.fromkeys),
    ('object.__repr__.__get__(c)', lambda: object.__repr__.__get__(c), 'c.__repr__', lambda: c.__repr__),
    ('object.__eq__.__get__(c)', lambda: object.__eq__.__get__(c), 'c.__eq__', lambda: c.__eq__),
    ('object.__repr__.__get__(c)', lambda: object.__repr__.__get__(c),
     'object.__repr__.__get__(c)', lambda: object.__repr__.__get__(c)),
]

for la, a, lb, b in SAME:
    r[la + ' == ' + lb] = outcome(lambda: a() == b())
    r[lb + ' == ' + la] = outcome(lambda: b() == a())
    r[la + ' != ' + lb] = outcome(lambda: a() != b())
    r[lb + ' != ' + la] = outcome(lambda: b() != a())
    r['hash(%s) == hash(%s)' % (la, lb)] = outcome(lambda: hash(a()) == hash(b()))

# Different methods, or the same method bound to different objects.
DIFFERENT = [
    ('C.m.__get__(c)', lambda: C.m.__get__(c), 'C.m.__get__(d)', lambda: C.m.__get__(d)),
    ('C.m.__get__(c)', lambda: C.m.__get__(c), 'C.n.__get__(c)', lambda: C.n.__get__(c)),
    ('C.m.__get__(c)', lambda: C.m.__get__(c), 'c.n', lambda: c.n),
    ('C.m.__get__(e), E overriding m,', lambda: C.m.__get__(e), 'e.m', lambda: e.m),
    ('D.m.__get__(c), D unrelated,', lambda: D.m.__get__(c), 'c.m', lambda: c.m),
    ('c.g', lambda: c.g, 'd.g', lambda: d.g),
    ('c.g', lambda: c.g, 'c.lam', lambda: c.lam),
    ("vars(C)['cm'].__get__(None, E)", lambda: vars(C)['cm'].__get__(None, E), 'C.cm', lambda: C.cm),
    ('int.__add__.__get__(1)', lambda: int.__add__.__get__(1), '(2).__add__', lambda: (2).__add__),
    ('int.__add__.__get__(1)', lambda: int.__add__.__get__(1), '(1).__sub__', lambda: (1).__sub__),
]

for la, a, lb, b in DIFFERENT:
    r[la + ' == ' + lb] = outcome(lambda: a() == b())
    r[lb + ' == ' + la] = outcome(lambda: b() == a())
    r[la + ' != ' + lb] = outcome(lambda: a() != b())

r['C.m.__get__(c) == 1'] = outcome(lambda: C.m.__get__(c) == 1)
r['C.m.__get__(c) != None'] = outcome(lambda: C.m.__get__(c) != None)
r['C.m.__get__(c) == C.m'] = outcome(lambda: C.m.__get__(c) == C.m)

# What equality and hashing are for: set and dict membership.
r['len({C.m.__get__(c), c.m, C.m.__get__(c)})'] = outcome(lambda: len({C.m.__get__(c), c.m, C.m.__get__(c)}))
r['len({c.g, c.g, c.lam, c.lam})'] = outcome(lambda: len({c.g, c.g, c.lam, c.lam}))
r['{c.m: 1}[C.m.__get__(c)]'] = outcome(lambda: {c.m: 1}[C.m.__get__(c)])
r['{C.m.__get__(c): 1}[c.m]'] = outcome(lambda: {C.m.__get__(c): 1}[c.m])
r['{(1).__add__: 1}[int.__add__.__get__(1)]'] = outcome(lambda: {(1).__add__: 1}[int.__add__.__get__(1)])
r['c.g in [c.g]'] = outcome(lambda: c.g in [c.g])
r['[c.lam].index(c.lam)'] = outcome(lambda: [c.lam].index(c.lam))
r['functools.partial(C.m.__get__(c)).func == c.m'] = outcome(lambda: functools.partial(C.m.__get__(c)).func == c.m)

# A copy reads the method again, off its receiver, so it is equal to a
# binding only if the two spellings compare by value.
r['copy.copy(int.__add__.__get__(1)) == it'] = outcome(
    lambda: copy.copy(int.__add__.__get__(1)) == int.__add__.__get__(1))
r['copy.deepcopy(C.m.__get__(c)) == C.m.__get__(c)'] = outcome(
    lambda: copy.deepcopy(C.m.__get__(c)) == C.m.__get__(c))
r['copy.copy(C.m.__get__(c)) == C.m.__get__(c)'] = outcome(
    lambda: copy.copy(C.m.__get__(c)) == C.m.__get__(c))


EXPECTED = {
    'C.m.__get__(c) == c.m': True,
    'c.m == C.m.__get__(c)': True,
    'C.m.__get__(c) != c.m': False,
    'c.m != C.m.__get__(c)': False,
    'hash(C.m.__get__(c)) == hash(c.m)': True,
    'C.m.__get__(c) == C.m.__get__(c)': True,
    'C.m.__get__(c) != C.m.__get__(c)': False,
    'hash(C.m.__get__(c)) == hash(C.m.__get__(c))': True,
    'C.m.__get__(f) == f.m': True,
    'f.m == C.m.__get__(f)': True,
    'C.m.__get__(f) != f.m': False,
    'f.m != C.m.__get__(f)': False,
    'hash(C.m.__get__(f)) == hash(f.m)': True,
    'E.m.__get__(e) == e.m': True,
    'e.m == E.m.__get__(e)': True,
    'E.m.__get__(e) != e.m': False,
    'e.m != E.m.__get__(e)': False,
    'hash(E.m.__get__(e)) == hash(e.m)': True,
    'c.g == c.g': True,
    'c.g != c.g': False,
    'hash(c.g) == hash(c.g)': True,
    'c.lam == c.lam': True,
    'c.lam != c.lam': False,
    'hash(c.lam) == hash(c.lam)': True,
    "vars(C)['cm'].__get__(c) == C.cm": True,
    "C.cm == vars(C)['cm'].__get__(c)": True,
    "vars(C)['cm'].__get__(c) != C.cm": False,
    "C.cm != vars(C)['cm'].__get__(c)": False,
    "hash(vars(C)['cm'].__get__(c)) == hash(C.cm)": True,
    "vars(C)['cm'].__get__(None, E) == E.cm": True,
    "E.cm == vars(C)['cm'].__get__(None, E)": True,
    "vars(C)['cm'].__get__(None, E) != E.cm": False,
    "E.cm != vars(C)['cm'].__get__(None, E)": False,
    "hash(vars(C)['cm'].__get__(None, E)) == hash(E.cm)": True,
    'int.__add__.__get__(1) == (1).__add__': True,
    '(1).__add__ == int.__add__.__get__(1)': True,
    'int.__add__.__get__(1) != (1).__add__': False,
    '(1).__add__ != int.__add__.__get__(1)': False,
    'hash(int.__add__.__get__(1)) == hash((1).__add__)': True,
    'str.upper.__get__(text) == text.upper': True,
    'text.upper == str.upper.__get__(text)': True,
    'str.upper.__get__(text) != text.upper': False,
    'text.upper != str.upper.__get__(text)': False,
    'hash(str.upper.__get__(text)) == hash(text.upper)': True,
    "vars(dict)['fromkeys'].__get__(None, dict) == dict.fromkeys": True,
    "dict.fromkeys == vars(dict)['fromkeys'].__get__(None, dict)": True,
    "vars(dict)['fromkeys'].__get__(None, dict) != dict.fromkeys": False,
    "dict.fromkeys != vars(dict)['fromkeys'].__get__(None, dict)": False,
    "hash(vars(dict)['fromkeys'].__get__(None, dict)) == hash(dict.fromkeys)": True,
    'object.__repr__.__get__(c) == c.__repr__': True,
    'c.__repr__ == object.__repr__.__get__(c)': True,
    'object.__repr__.__get__(c) != c.__repr__': False,
    'c.__repr__ != object.__repr__.__get__(c)': False,
    'hash(object.__repr__.__get__(c)) == hash(c.__repr__)': True,
    'object.__eq__.__get__(c) == c.__eq__': True,
    'c.__eq__ == object.__eq__.__get__(c)': True,
    'object.__eq__.__get__(c) != c.__eq__': False,
    'c.__eq__ != object.__eq__.__get__(c)': False,
    'hash(object.__eq__.__get__(c)) == hash(c.__eq__)': True,
    'object.__repr__.__get__(c) == object.__repr__.__get__(c)': True,
    'object.__repr__.__get__(c) != object.__repr__.__get__(c)': False,
    'hash(object.__repr__.__get__(c)) == hash(object.__repr__.__get__(c))': True,
    'C.m.__get__(c) == C.m.__get__(d)': False,
    'C.m.__get__(d) == C.m.__get__(c)': False,
    'C.m.__get__(c) != C.m.__get__(d)': True,
    'C.m.__get__(c) == C.n.__get__(c)': False,
    'C.n.__get__(c) == C.m.__get__(c)': False,
    'C.m.__get__(c) != C.n.__get__(c)': True,
    'C.m.__get__(c) == c.n': False,
    'c.n == C.m.__get__(c)': False,
    'C.m.__get__(c) != c.n': True,
    'C.m.__get__(e), E overriding m, == e.m': False,
    'e.m == C.m.__get__(e), E overriding m,': False,
    'C.m.__get__(e), E overriding m, != e.m': True,
    'D.m.__get__(c), D unrelated, == c.m': False,
    'c.m == D.m.__get__(c), D unrelated,': False,
    'D.m.__get__(c), D unrelated, != c.m': True,
    'c.g == d.g': False,
    'd.g == c.g': False,
    'c.g != d.g': True,
    'c.g == c.lam': False,
    'c.lam == c.g': False,
    'c.g != c.lam': True,
    "vars(C)['cm'].__get__(None, E) == C.cm": False,
    "C.cm == vars(C)['cm'].__get__(None, E)": False,
    "vars(C)['cm'].__get__(None, E) != C.cm": True,
    'int.__add__.__get__(1) == (2).__add__': False,
    '(2).__add__ == int.__add__.__get__(1)': False,
    'int.__add__.__get__(1) != (2).__add__': True,
    'int.__add__.__get__(1) == (1).__sub__': False,
    '(1).__sub__ == int.__add__.__get__(1)': False,
    'int.__add__.__get__(1) != (1).__sub__': True,
    'C.m.__get__(c) == 1': False,
    'C.m.__get__(c) != None': True,
    'C.m.__get__(c) == C.m': False,
    'len({C.m.__get__(c), c.m, C.m.__get__(c)})': 1,
    'len({c.g, c.g, c.lam, c.lam})': 2,
    '{c.m: 1}[C.m.__get__(c)]': 1,
    '{C.m.__get__(c): 1}[c.m]': 1,
    '{(1).__add__: 1}[int.__add__.__get__(1)]': 1,
    'c.g in [c.g]': True,
    '[c.lam].index(c.lam)': 0,
    'functools.partial(C.m.__get__(c)).func == c.m': True,
    'copy.copy(int.__add__.__get__(1)) == it': True,
    'copy.deepcopy(C.m.__get__(c)) == C.m.__get__(c)': False,
    'copy.copy(C.m.__get__(c)) == C.m.__get__(c)': True,
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)

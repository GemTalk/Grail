"""Equal methods are equal however they were made, and three TypeErrors name
the right type.

``types.MethodType(f, obj)`` had object's __eq__, so it equalled neither
``obj.f`` nor another MethodType(f, obj): weakref.WeakMethod's method was not
the one it was made from.  ``x in obj`` where obj's __iter__ answers something
that is no iterator ended the program with a Smalltalk error, and a tuple of
lists was refused as a 'list' used as a dict key.

Every value was printed by CPython.
"""

import types


class A:
    def m(self):
        return 'm'

    def other(self):
        return 'other'

    @classmethod
    def c(cls):
        return 'c'


class Equal(A):
    """Equal to every other one: a method compares its object by identity."""

    def __eq__(self, other):
        return True

    def __hash__(self):
        return 1


def function(self):
    return 'function'


M = types.MethodType
a, b = A(), A()
r = {}


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


r['MethodType == the attribute'] = (M(A.m, a) == a.m, a.m == M(A.m, a),
                                    M(a.m.__func__, a) == a.m)
r['MethodType != the attribute'] = (M(A.m, a) != a.m, a.m != M(A.m, a))
r['two of a function'] = (M(function, a) == M(function, a),
                          M(function, a) != M(function, a))
r['another object'] = (M(A.m, b) == a.m, a.m == M(A.m, b), M(A.m, b) != a.m)
r['another function'] = (M(A.other, a) == a.m, M(function, a) == a.m,
                         a.m == M(function, a), a.m != M(function, a))
r['an equal object is another'] = (lambda x, y: (x == y, M(A.m, x) == y.m,
                                                 x.m == y.m))(Equal(), Equal())
r['a classmethod'] = (M(A.__dict__['c'].__func__, A) == A.c,)
r['a builtin'] = (M(len, a) == M(len, a), M(len, a) == M(repr, a))
r['something else'] = (M(A.m, a) == 1, a.m == 1, a.m != 1, a.m == None)
r['something equal to all'] = (a.m == Equal(), a.m != Equal(),
                               M(A.m, a) == Equal())
r['equal methods hash equal'] = (hash(M(A.m, a)) == hash(a.m),
                                 hash(M(function, a)) == hash(M(function, a)))
r['one dict key'] = (len({a.m: 1, M(A.m, a): 2, M(function, a): 3}),
                     {a.m: 1}.get(M(A.m, a)), {M(A.m, a): 1}.get(a.m))
r['they still run'] = (M(A.m, a)(), M(function, a)())


class NoIterator:
    def __iter__(self):
        return NotImplemented


class IntIterator:
    def __iter__(self):
        return 5


class PlainIterator:
    def __iter__(self):
        return A()


def unpack(x):
    p, q = x


def loop(x):
    for _ in x:
        return 'an item'


def delegate(x):
    yield from x


for cls in (NoIterator, IntIterator, PlainIterator):
    r[cls.__name__] = [outcome(lambda: f(cls())) for f in (
        lambda x: 1 in x, lambda x: 1 not in x, iter, list, tuple, set, sorted,
        sum, max, enumerate, dict, ''.join, unpack, loop, lambda x: [*x],
        lambda x: [y for y in x], lambda x: list(y for y in x),
        lambda x: list(map(str, x)), lambda x: list(zip(x)),
        lambda x: [].extend(x), lambda x: list(delegate(x)), lambda x: print(*x))]


class Holds:
    """Hashes something unhashable.  Its message has the module's name."""
    __module__ = 'mod'

    def __hash__(self):
        return hash([])


r['unhashable, by what is used'] = [outcome(f) for f in (
    lambda: {Holds()}, lambda: {Holds(): 1}, lambda: {([],)}, lambda: {([],): 1},
    lambda: {}.get(([],)), lambda: ([],) in {}, lambda: ([],) in set(),
    lambda: set().add(Holds()), lambda: set().discard(Holds()),
    lambda: {[]}, lambda: {}.get([]))]

EXPECTED = {
    'MethodType == the attribute':
        (True, True, True),
    'MethodType != the attribute':
        (False, False),
    'two of a function':
        (True, False),
    'another object':
        (False, False, True),
    'another function':
        (False, False, False, True),
    'an equal object is another':
        (True, False, False),
    'a classmethod':
        (True,),
    'a builtin':
        (True, False),
    'something else':
        (False, False, True, False),
    'something equal to all':
        (True, False, True),
    'equal methods hash equal':
        (True, True),
    'one dict key':
        (2, 1, 1),
    'they still run':
        ('m', 'function'),
    'NoIterator':
        ["TypeError: argument of type 'NoIterator' is not a container or iterable", "TypeError: argument of type 'NoIterator' is not a container or iterable", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", 'TypeError: can only join an iterable', "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'", "TypeError: iter() returned non-iterator of type 'NotImplementedType'"],
    'IntIterator':
        ["TypeError: argument of type 'IntIterator' is not a container or iterable", "TypeError: argument of type 'IntIterator' is not a container or iterable", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", 'TypeError: can only join an iterable', "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'", "TypeError: iter() returned non-iterator of type 'int'"],
    'PlainIterator':
        ["TypeError: argument of type 'PlainIterator' is not a container or iterable", "TypeError: argument of type 'PlainIterator' is not a container or iterable", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", 'TypeError: can only join an iterable', "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'", "TypeError: iter() returned non-iterator of type 'A'"],
    'unhashable, by what is used':
        ["TypeError: cannot use 'mod.Holds' as a set element (unhashable type: 'list')", "TypeError: cannot use 'mod.Holds' as a dict key (unhashable type: 'list')", "TypeError: cannot use 'tuple' as a set element (unhashable type: 'list')", "TypeError: cannot use 'tuple' as a dict key (unhashable type: 'list')", "TypeError: cannot use 'tuple' as a dict key (unhashable type: 'list')", "TypeError: cannot use 'tuple' as a dict key (unhashable type: 'list')", "TypeError: cannot use 'tuple' as a set element (unhashable type: 'list')", "TypeError: cannot use 'mod.Holds' as a set element (unhashable type: 'list')", "TypeError: cannot use 'mod.Holds' as a set element (unhashable type: 'list')", "TypeError: cannot use 'list' as a set element (unhashable type: 'list')", "TypeError: cannot use 'list' as a dict key (unhashable type: 'list')"],
}


def mismatches():
    return ['%s: got %r, CPython has %r' % (k, r.get(k), EXPECTED[k])
            for k in EXPECTED if r.get(k) != EXPECTED[k]]


if __name__ == '__main__':
    for k in EXPECTED:
        if r.get(k) == EXPECTED[k]:
            print('OK  ', k)
        else:
            print('FAIL', k, 'got', repr(r.get(k)), 'want', repr(EXPECTED[k]))

"""A module's function, called after the program has read it as a value.

``g = f'' left f's handle where a call of f looks for a rebound name, and
every later call took the general path: 8 times the time and 6 times the
stack (#3933).  The call now sees that the handle is f's own.  This checks
that it still sees everything else a name can be given.

Every value was printed by CPython.
"""

import functools

r = {}
n = 0


def down():
    global n
    n += 1
    down()


def depth():
    global n
    n = 0
    try:
        down()
    except RecursionError:
        pass
    return n


first = depth()
g = down
r['as deep after a read'] = depth() > first * 0.8


class Body:
    try:
        down()
    except RecursionError:
        pass


r['as deep after a class body'] = depth() > first * 0.8


def one(a):
    return ('one', a)


def call_one(a):
    return one(a)


class Caller:
    def call(self, a):
        return one(a)

    made = one('body')


keep = one
r['read, then called'] = (one(1), call_one(2), Caller().call(3), Caller.made, keep is one)
one = lambda a: ('lambda', a)
r['rebound'] = (one(1), call_one(2), Caller().call(3), keep(4))
one = keep
r['put back'] = (one(1), call_one(2), Caller().call(3))
globals()['one'] = len
r['through globals()'] = (one('abc'), call_one('ab'))
one = 5
try:
    call_one(1)
except TypeError as e:
    r['not callable'] = str(e)
del one
try:
    call_one(1)
except NameError as e:
    r['deleted'] = str(e)
one = keep
r['put back after del'] = (one(1), call_one(2))


def other(a):
    return ('other', a)


one = other
r['another def'] = (one(1), call_one(2), other(3))


def two(a, b):
    return (a, b)


def call_two(*a, **k):
    return two(*a, **k)


def two_with_one():
    return two(1)


h = two
for name, call in (('few', two_with_one), ('many', lambda: two(1, 2, 3)),
                   ('unknown', lambda: two(1, 2, c=3))):
    try:
        call()
    except TypeError as e:
        r['too ' + name] = str(e)
two.__defaults__ = (9,)
r['__defaults__ given'] = (two_with_one(), two(1, 2), call_two(3), two(a=4))
two.__defaults__ = (7, 8)
r['__defaults__ changed'] = (two(), two_with_one(), two(1, 2))
two.__defaults__ = None
try:
    two_with_one()
except TypeError as e:
    r['__defaults__ removed'] = str(e)


def kw(a, *, b=1, **rest):
    return (a, b, rest)


k = kw
r['keywords'] = (kw(1), kw(1, b=2), kw(1, c=3), kw(*[1], **{'b': 4}))
kw.__kwdefaults__ = {'b': 5}
r['__kwdefaults__ changed'] = (kw(1), kw(1, b=2))


def star(*args):
    return args


s = star
star.note = 'kept'
r['an attribute'] = (star(), star(1, 2), star(*'ab'), star.note, star is s)


def order(x):
    return x


def rebinds():
    global order
    order = lambda x: ('rebound', x)
    return 1


o = order
r['rebound by an argument'] = (order(rebinds()), order(2))


@functools.lru_cache
def cached(x):
    return [x]


c = cached
r['decorated'] = (cached(1) is cached(1), cached.cache_info().hits)


def gen(k):
    yield k
    if k:
        yield from gen(k - 1)


gg = gen
r['generator'] = list(gen(3))

EXPECTED = {
    'as deep after a read':
        True,
    'as deep after a class body':
        True,
    'read, then called':
        (('one', 1), ('one', 2), ('one', 3), ('one', 'body'), True),
    'rebound':
        (('lambda', 1), ('lambda', 2), ('lambda', 3), ('one', 4)),
    'put back':
        (('one', 1), ('one', 2), ('one', 3)),
    'through globals()':
        (3, 2),
    'not callable':
        "'int' object is not callable",
    'deleted':
        "name 'one' is not defined",
    'put back after del':
        (('one', 1), ('one', 2)),
    'another def':
        (('other', 1), ('other', 2), ('other', 3)),
    'too few':
        "two() missing 1 required positional argument: 'b'",
    'too many':
        'two() takes 2 positional arguments but 3 were given',
    'too unknown':
        "two() got an unexpected keyword argument 'c'",
    '__defaults__ given':
        ((1, 9), (1, 2), (3, 9), (4, 9)),
    '__defaults__ changed':
        ((7, 8), (1, 8), (1, 2)),
    '__defaults__ removed':
        "two() missing 1 required positional argument: 'b'",
    'keywords':
        ((1, 1, {}), (1, 2, {}), (1, 1, {'c': 3}), (1, 4, {})),
    '__kwdefaults__ changed':
        ((1, 5, {}), (1, 2, {})),
    'an attribute':
        ((), (1, 2), ('a', 'b'), 'kept', True),
    'rebound by an argument':
        (1, ('rebound', 2)),
    'decorated':
        (True, 1),
    'generator':
        [3, 2, 1, 0],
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

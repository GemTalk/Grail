"""A chained comparison's operands live only while the chain runs.

``a < b < c`` evaluates ``b`` once and compares it twice.  CPython holds it
on the value stack between the two comparisons and nowhere else, so once the
chain is done, deleting every name bound to it frees it.  Grail kept it in a
hidden temporary of the function, which lived until the function returned
(#3310): with ``is``, with a rich comparison, when the chain stopped early,
and for a membership test's container, which has a temporary of its own.

Each case binds the operands, runs the chain, deletes the names and asks a
weak reference whether the object is gone.  The rest check that the chain's
VALUE and its evaluation (each operand once, left to right, stopping at the
first false link) are unchanged, including a last comparison whose result is
not a bool and one whose operand raises.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import gc
import sys
import weakref


class C:
    pass


class Ord:
    def __init__(self, n):
        self.n = n

    def __lt__(self, other):
        return self.n < other.n


class Box:
    """A container that a weak reference can watch."""

    def __init__(self, *items):
        self.items = items

    def __contains__(self, x):
        return x in self.items

    def __lt__(self, other):
        return True


class Maybe:
    def __gt__(self, other):
        return 'yes'


def gone(w):
    gc.collect()
    return w() is None


def identity_chain():
    a = C(); b = C(); c = C()
    r = a is b is c
    w = weakref.ref(b)
    del a, b, c
    return r, gone(w)


def identity_chain_true():
    a = C()
    b = a
    r = a is b is a
    w = weakref.ref(a)
    del a, b
    return r, gone(w)


def rich_chain():
    a = Ord(1); b = Ord(2); c = Ord(3)
    r = a < b < c
    w = weakref.ref(b)
    del a, b, c
    return r, gone(w)


def chain_cut_short():
    a = Ord(3); b = Ord(2); c = Ord(1)
    r = a < b < c
    w = weakref.ref(b)
    del a, b, c
    return r, gone(w)


def four_links():
    a = Ord(1); b = Ord(2); c = Ord(3); d = Ord(4)
    r = a < b < c < d
    wb = weakref.ref(b)
    wc = weakref.ref(c)
    del a, b, c, d
    return r, gone(wb), gone(wc)


def four_links_cut_in_the_middle():
    a = Ord(1); b = Ord(2); c = Ord(0); d = Ord(4)
    r = a < b < c < d
    wb = weakref.ref(b)
    wc = weakref.ref(c)
    del a, b, c, d
    return r, gone(wb), gone(wc)


def membership_first():
    box = Box(1)
    r = 1 in box < Box()
    w = weakref.ref(box)
    del box
    return r, gone(w)


def membership_first_cut_short():
    box = Box(1)
    r = 2 in box < Box()
    w = weakref.ref(box)
    del box
    return r, gone(w)


def membership_last():
    a = Ord(1); b = Ord(2)
    box = Box(b)
    r = a < b in box
    w = weakref.ref(b)
    del a, b, box
    return r, gone(w)


def not_in_last():
    a = Ord(1); b = Ord(2)
    box = Box()
    r = a < b not in box
    w = weakref.ref(b)
    del a, b, box
    return r, gone(w)


def membership_middle_and_last():
    item = C()
    inner = Box(item)
    outer = Box(inner)
    r = item in inner in outer
    w = weakref.ref(inner)
    del item, inner, outer
    return r, gone(w)


def chain_in_a_loop():
    refs = []
    for n in range(3):
        a = Ord(n); b = Ord(n + 1); c = Ord(n + 2)
        a < b < c
        refs.append(weakref.ref(b))
        del a, b, c
    return [gone(w) for w in refs]


def chain_in_a_comprehension():
    a = Ord(1); b = Ord(2); c = Ord(3)
    r = [a < b < c for _ in range(2)]
    w = weakref.ref(b)
    del a, b, c
    return r, gone(w)


def chain_in_a_lambda():
    f = lambda x, y, z: x < y < z
    a = Ord(1); b = Ord(2); c = Ord(3)
    r = f(a, b, c)
    w = weakref.ref(b)
    del a, b, c
    return r, gone(w)


def chain_in_a_generator():
    def g():
        a = Ord(1); b = Ord(2); c = Ord(3)
        r = a < b < c
        w = weakref.ref(b)
        del a, b, c
        yield r, gone(w)
        yield 'after'
    return next(g())


def chain_whose_last_operand_raises():
    a = Ord(1); b = Ord(2)
    def boom():
        raise KeyError('boom')
    try:
        a < b < boom()
    except KeyError:
        pass
    w = weakref.ref(b)
    del a, b
    return gone(w)


def _results():
    out = {}
    out['is is'] = identity_chain()
    out['is is, true'] = identity_chain_true()
    out['rich comparison'] = rich_chain()
    out['chain cut short'] = chain_cut_short()
    out['four links'] = four_links()
    out['four links, cut in the middle'] = four_links_cut_in_the_middle()
    out['membership first'] = membership_first()
    out['membership first, cut short'] = membership_first_cut_short()
    out['membership last'] = membership_last()
    out['not in last'] = not_in_last()
    out['membership in the middle and last'] = membership_middle_and_last()
    out['chain in a loop'] = chain_in_a_loop()
    out['chain in a comprehension'] = chain_in_a_comprehension()
    out['chain in a lambda'] = chain_in_a_lambda()
    out['chain in a generator'] = chain_in_a_generator()
    out['last operand raises'] = chain_whose_last_operand_raises()

    seen = []
    def f(n):
        seen.append(n)
        return n
    values = (f(1) < f(2) < f(3), f(1) < f(3) < f(2), f(3) < f(2) < f(1))
    out['values and evaluation order'] = (values, seen)
    out['last result not a bool'] = 1 < 2 < Maybe()
    out['first link false, last not a bool'] = 3 < 2 < Maybe()
    out['membership values'] = (1 in (1, 2) in ((1, 2),), 2 not in (1,) not in ((3,),),
                                1 in (2,) in ((2,),))
    x = 5
    out['module-style chain'] = (0 <= x < 10, 0 <= x < 5, -1 < x == 5 <= 5)
    return out


EXPECTED = {
    'is is': (False, True),
    'is is, true': (True, True),
    'rich comparison': (True, True),
    'chain cut short': (False, True),
    'four links': (True, True, True),
    'four links, cut in the middle': (False, True, True),
    'membership first': (True, True),
    'membership first, cut short': (False, True),
    'membership last': (True, True),
    'not in last': (True, True),
    'membership in the middle and last': (True, True),
    'chain in a loop': [True, True, True],
    'chain in a comprehension': ([True, True], True),
    'chain in a lambda': (True, True),
    'chain in a generator': (True, True),
    'last operand raises': True,
    'values and evaluation order': ((True, False, False), [1, 2, 3, 1, 3, 2, 3, 2]),
    'last result not a bool': 'yes',
    'first link false, last not a bool': False,
    'membership values': (True, True, False),
    'module-style chain': (True, False, True),
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

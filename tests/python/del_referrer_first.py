"""An owner's __del__ runs before that of what it owns, when they die together.

CPython frees an owner first, and only that frees what it held, so the
owner's __del__ finds what it owns intact.  Grail finalizes at a collection,
and ran the finalizers of everything that died together in the order their
watches were set: whenever the owned object was made first -- the Inner of
``Outer(Inner())'', the raw file under a buffered one -- its __del__ had
already run when the owner's did (#3413).

Every check builds its objects inside a function, so they are garbage when
it returns, then collects twice: CPython has run each __del__ by then, at the
moment the last reference went, and Grail at the collection.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import gc
import sys

EXPECTED = {
    'a chain made innermost first runs outermost first': ['a', 'b', 'c'],
    'a cycle runs each __del__ once': 2,
    'an inner made inside the outer is intact for it': (20, 0),
    'an inner made before the outer is intact for it': (20, 0),
    'an owner holding its resources in a dict runs first': (1, 0),
    'an owner holding its resources in a list runs first': (1, 0),
    'an owner holding its resources in a tuple runs first': (1, 0),
}


def _collect():
    gc.collect()
    gc.collect()


class Inner:
    def __init__(self):
        self.closed = False

    def __del__(self):
        self.closed = True


def _inner_made_first():
    seen = []

    class Outer:
        def __init__(self, inner):
            self.inner = inner

        def __del__(self):
            seen.append(self.inner.closed)

    def make():
        for _ in range(20):
            Outer(Inner())

    make()
    _collect()
    return (len(seen), sum(seen))


def _inner_made_inside():
    seen = []

    class Outer:
        def __init__(self):
            self.inner = Inner()

        def __del__(self):
            seen.append(self.inner.closed)

    def make():
        for _ in range(20):
            Outer()

    make()
    _collect()
    return (len(seen), sum(seen))


def _chain():
    order = []

    class Link:
        def __init__(self, name, next=None):
            self.name = name
            self.next = next

        def __del__(self):
            order.append(self.name)

    def make():
        Link('a', Link('b', Link('c')))

    make()
    _collect()
    return order


def _owner_of(wrap):
    seen = []

    class Owner:
        def __init__(self, held):
            self.held = held

        def __del__(self):
            seen.append(sum(1 for each in self._each() if each.closed))

        def _each(self):
            return self.held.values() if isinstance(self.held, dict) else self.held

    def make():
        inners = [Inner() for _ in range(3)]
        Owner(wrap(inners))

    make()
    _collect()
    return (len(seen), sum(seen))


def _cycle():
    ran = []

    class Node:
        def __del__(self):
            ran.append(self)

    def make():
        a = Node()
        b = Node()
        a.other = b
        b.other = a

    make()
    _collect()
    n = len(ran)
    ran.clear()
    return n


CHECKS = [
    ('an inner made before the outer is intact for it', _inner_made_first),
    ('an inner made inside the outer is intact for it', _inner_made_inside),
    ('a chain made innermost first runs outermost first', _chain),
    ('an owner holding its resources in a list runs first',
     lambda: _owner_of(list)),
    ('an owner holding its resources in a tuple runs first',
     lambda: _owner_of(tuple)),
    ('an owner holding its resources in a dict runs first',
     lambda: _owner_of(lambda xs: {i: x for i, x in enumerate(xs)})),
    ('a cycle runs each __del__ once', _cycle),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = check()
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in sorted(_results().items()):
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

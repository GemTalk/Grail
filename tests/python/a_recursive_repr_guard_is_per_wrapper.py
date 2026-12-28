"""The guards that stop a recursive repr() -- reprlib.recursive_repr's, and the
ones collections.deque, defaultdict's factory and ast keep -- as CPython keeps
them: each decorated function guards on its own, a cycle prints the fill value,
and the guard is empty again once the repr returns, even by an exception.

Grail keeps these guards per session (#2939): as closure cells and module or
class attributes they were committed with a deployed class, and every repr()
wrote them.  tests/scripts/runCommittedHandlesTest.gs checks that no write is
left; this fixture checks that the semantics did not change with the storage.
"""
import ast
import collections
import dataclasses
import reprlib


def _results():
    r = {}

    @reprlib.recursive_repr('<F>')
    def f(o):
        return 'f(' + g(o) + ')'

    @reprlib.recursive_repr('<G>')
    def g(o):
        return 'g(' + f(o) + ')'

    class O:
        pass

    o = O()
    r['two wrappers guard the same object apart'] = (f(o), g(o))

    class Node:
        def __init__(self, v):
            self.v = v
            self.kids = []

        @reprlib.recursive_repr()
        def __repr__(self):
            return 'Node(%r, %r)' % (self.v, self.kids)

    n = Node(1)
    n.kids.append(n)
    m = Node(2)
    m.kids.append(n)
    r['a cycle prints the fill value'] = repr(n)
    r['an object reached twice is not a cycle'] = repr([n, n])
    r['a node inside another'] = repr(m)
    r['the guard is empty again after a repr'] = repr(n) == repr(n)

    class Flaky:
        calls = 0

        @reprlib.recursive_repr()
        def __repr__(self):
            Flaky.calls += 1
            if Flaky.calls == 1:
                raise ValueError('first')
            return 'Flaky'

    fl = Flaky()
    try:
        repr(fl)
        first = 'no error'
    except ValueError as e:
        first = str(e)
    r['the guard is emptied by an exception too'] = (first, repr(fl))

    @dataclasses.dataclass
    class D:
        x: object
        y: int = 0

    d = D(None)
    d.x = d
    r['a dataclass cycle'] = repr(d)
    r['dataclass repr is a recursive_repr wrapper'] = hasattr(D.__repr__, '__wrapped__')

    dq = collections.deque([1])
    dq.append(dq)
    r['a deque cycle'] = repr(dq)
    r['a deque inside a deque'] = repr(collections.deque([collections.deque([1])]))

    class Factory:
        dd = None

        def __call__(self):
            return 0

        def __repr__(self):
            return 'Factory(%r)' % (self.dd,)

    fac = Factory()
    dd = collections.defaultdict(fac)
    fac.dd = dd
    r['a defaultdict factory that reprs its dict'] = repr(dd)

    lst = ast.List(elts=[], ctx=ast.Load())
    lst.elts.append(lst)
    r['an ast cycle'] = repr(lst)
    r['an ast node, twice'] = repr(ast.parse('x + 1').body[0]) == repr(ast.parse('x + 1').body[0])
    return r


EXPECTED = {
    'two wrappers guard the same object apart': ('f(g(<F>))', 'g(f(<G>))'),
    'a cycle prints the fill value': 'Node(1, [...])',
    'an object reached twice is not a cycle': '[Node(1, [...]), Node(1, [...])]',
    'a node inside another': 'Node(2, [Node(1, [...])])',
    'the guard is empty again after a repr': True,
    'the guard is emptied by an exception too': ('first', 'Flaky'),
    'a dataclass cycle': "_results.<locals>.D(x=..., y=0)",
    'dataclass repr is a recursive_repr wrapper': True,
    'a deque cycle': 'deque([1, [...]])',
    'a deque inside a deque': 'deque([deque([1])])',
    'a defaultdict factory that reprs its dict': 'defaultdict(Factory(defaultdict(..., {})), {})',
    'an ast cycle': 'List(elts=[List(...)], ctx=Load())',
    'an ast node, twice': True,
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    import sys
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

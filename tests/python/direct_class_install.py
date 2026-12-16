"""Fixture: module-scope classes whose IR defs install DIRECTLY (P4.6b).

A module-scope class's build runs one install statement per IR def,
``importlib ___irInstallDef: #'<id>' on: <cls> check: <n> category: ...'', with
no source literal: the def is built from this session's registration, from the
builder an earlier run of the same statement made (the id cache), or rebuilt
from the module's source by id.  DirectClassInstallTestCase loads this file.

The shapes: plain instance methods (one with a keyword companion); a
@classmethod, a @staticmethod and a property pair; ``Fragile'', whose
``broken'' the test can make fail its IR build (the text generated at install
time is compiled instead, or strict mode raises); and a class statement in a
module-level loop, whose second and third runs find the id cache.  The values
are CPython's (run this file).
"""

r = {}


def record(key, fn):
    try:
        r[key] = repr(fn())
    except Exception as exc:
        r[key] = '%s: %s' % (type(exc).__name__, exc)


class Plain:
    def hello(self, x): return ('hello', x)
    def kw(self, x, y=2): return ('kw', x, y)


class Sides:
    @classmethod
    def make(cls, a): return ('make', cls.__name__, a)
    @staticmethod
    def add(a, b): return a + b
    @property
    def p(self): return getattr(self, '_p', None)
    @p.setter
    def p(self, v): self._p = ('p', v)


class Fragile:
    def broken(self, x): return ('broken', x, self.fine())
    def fine(self): return 'fine'


made = []
for i in range(3):
    class Looped:
        def v(self): return ('v', len(made))
    made.append(Looped)


def _sides():
    s = Sides()
    s.p = 3
    return (Sides.make(1), Sides.add(2, 3), Sides().add(4, 5), s.p)


record('plain', lambda: (Plain().hello(1), Plain().kw(1), Plain().kw(1, y=5)))
record('sides', _sides)
record('fragile', lambda: Fragile().broken(4))
record('looped', lambda: ([c().v() for c in made], len(set(made))))

EXPECTED = {
    'plain': "(('hello', 1), ('kw', 1, 2), ('kw', 1, 5))",
    'sides': "(('make', 'Sides', 1), 5, 9, ('p', 3))",
    'fragile': "('broken', 4, 'fine')",
    'looped': "([('v', 3), ('v', 3), ('v', 3)], 3)",
}


if __name__ == '__main__':
    for k in sorted(EXPECTED):
        actual = r[k]
        print('%-8s %s %s' % (k, 'OK ' if actual == EXPECTED[k] else 'DIFF', actual))

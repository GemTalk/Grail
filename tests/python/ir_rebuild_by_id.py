"""Fixture: class-body defs that IRRebuildByIdTestCase rebuilds by id alone.

A class-method install statement names its def by a deterministic id,
``<module>|<classOffset>|<defOffset>|<name>|<side>''.  When the id was never
registered in the session that runs the statement -- a module-level class
statement run again in a later session -- importlib rebuilds the def from the
module's source by that id (``___irBuilderForId___:check:ifRefused:'', P4.6a),
with no method to compare against: the module's recorded source hash vouches
for a tracked module, the def's own check value (D8) for an untracked one.

The shapes: a module-level class with an instance method, a keyword-form
method, a property pair, a @classmethod and a @staticmethod; a class statement
in a module-level loop, whose second run finds its ids already consumed and
regenerates from this session's first build (the id cache); and a method-local
class, whose ids belong to the enclosing def's build and are refused here
(``memo-id'', P4.6c rebuilds them).  The values are CPython's (run this file).
"""

r = {}


def record(key, fn):
    try:
        r[key] = repr(fn())
    except Exception as exc:
        r[key] = '%s: %s' % (type(exc).__name__, exc)


class Base:
    def plain(self, x): return ('plain', x)
    def kw(self, x, y=2): return ('kw', x, y)
    @property
    def p(self): return self._p
    @p.setter
    def p(self, v): self._p = ('p', v)
    @classmethod
    def cm(cls, a): return ('cm', cls.__name__, a)
    @staticmethod
    def sm(a, b): return ('sm', a, b)


made = []
for i in range(3):
    class Looped:
        def v(self): return ('v', i)
        @classmethod
        def tag(cls): return ('tag', len(made))
    made.append(Looped)


def local(n):
    class Local:
        def m(self): return ('m', n)
    return Local


def _base():
    b = Base()
    b.p = 4
    return (b.plain(1), b.kw(1), b.kw(1, y=5), b.p, Base.cm(3), Base.sm(1, 2))


record('base', _base)
record('looped', lambda: ([c().v() for c in made], [c.tag() for c in made],
                          len(set(made))))
record('local', lambda: (local(1)().m(), local(2)().m()))

EXPECTED = {
    'base': "(('plain', 1), ('kw', 1, 2), ('kw', 1, 5), ('p', 4), ('cm', 'Base', 3), ('sm', 1, 2))",
    'looped': "([('v', 2), ('v', 2), ('v', 2)], [('tag', 3), ('tag', 3), ('tag', 3)], 3)",
    'local': "(('m', 1), ('m', 2))",
}


if __name__ == '__main__':
    for k in sorted(EXPECTED):
        actual = r[k]
        print('%-8s %s %s' % (k, 'OK ' if actual == EXPECTED[k] else 'DIFF', actual))

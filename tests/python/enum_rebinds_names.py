"""Which names an enum body may bind twice (#2653).

EnumDict refuses a second binding of a member, and a member that replaces a
function or descriptor.  A function may be replaced by another function or
descriptor: ``b = deco(b)'', a property and its setter.  Grail refused any name
bound twice, and counted a bare annotation as a binding.

EXPECTED is CPython 3.14's.  A refusal is reported by its type and the text
before the value.
"""

import enum

r = {}


def same(f):
    return f


def check(name, body, answer):
    ns = {'enum': enum, 'same': same}
    try:
        exec('class E(enum.Enum):\n    A = 1\n' + body + '\nanswer = ' + answer, ns)
        r[name] = ns['answer']
    except (TypeError, KeyError) as e:
        r[name] = type(e).__name__, str(e).split(' as ')[0]


DEF = '    def b(self): return 5\n'
MEMBERS = '[m.name for m in E]'
check('a def decorated by assignment', DEF + '    b = same(b)', 'E.A.b()')
check('a def replaced by a def', DEF + '    def b(self): return 6', 'E.A.b()')
check('a def made a staticmethod', DEF + '    b = staticmethod(b)', 'E.A.b(1)')
check('a def made a property', DEF + '    b = property(b)', 'E.A.b')
check('a def and a member', DEF + '    b = 3', MEMBERS)
check('a def and a str member', DEF + '    b = "s"', MEMBERS)
check('a def, a def and a member', DEF + DEF + '    b = 3', MEMBERS)
check('a member and a def', '    b = 3\n' + DEF, MEMBERS)
check('two members', '    b = 3\n    b = 4', MEMBERS)
check('two lambdas', '    b = lambda s: 1\n    b = lambda s: 2', 'E.A.b()')
check(
    'a property with a setter',
    '    @property\n    def b(self): return self._b\n'
    '    @b.setter\n    def b(self, v): self._b = v',
    '(setattr(E.A, "b", 8), E.A.b, %s)' % MEMBERS,
)
check('an annotation before the value', '    b: int\n    b = 4', MEMBERS)
check('an annotation after the value', '    b = 4\n    b: int', MEMBERS)
check('an annotated value and another', '    b: int = 4\n    b = 5', MEMBERS)
check('a name in _ignore_', '    _ignore_ = ["b"]\n    b = 1\n    b = 2', MEMBERS)
check('a private name', '    __b = 1\n    __b = 2', 'E._E__b')
check('a dunder', '    __b__ = 1\n    __b__ = 2', 'E.__b__')
check('a nested class and a member', '    class b: pass\n    b = 3', MEMBERS)


class Planet(enum.Enum):
    mass: float
    EARTH = 5.9
    MARS = 0.6

    def describe(self):
        return self.name.title()

    describe = same(describe)

    @property
    def label(self):
        return self.describe()

    @label.setter
    def label(self, value):
        raise AttributeError(value)


class Annotated(enum.Enum):
    label: str
    name_: int
    RED = 1
    BLUE: int = 2

    def __init__(self, n):
        self.label = 'n%d' % n


r['bare annotations'] = [(m.name, m.value, m.label) for m in Annotated]
r['and no class attribute'] = [hasattr(Annotated, n) for n in ('label', 'name_', 'RED', 'BLUE')]
r['and are kept'] = sorted(Annotated.__annotations__)
r['a class statement'] = [(p.name, p.label) for p in Planet]

from enum import member, nonmember


class Marked(enum.Enum):
    A = 1
    b = nonmember(2)
    c = member(3)
    d = getattr(enum, 'nonmember')(4)

    @nonmember
    class Inner:
        pass


r['member and nonmember'] = [[m.name for m in Marked], Marked.b, Marked.d, Marked.Inner.__name__]

try:
    0 in None
except TypeError as e:
    r['in None'] = str(e)


EXPECTED = {
    'a def decorated by assignment': 5,
    'a def replaced by a def': 6,
    'a def made a staticmethod': 5,
    'a def made a property': 5,
    'a def and a member': ('TypeError', "'b' already defined"),
    'a def and a str member': ('TypeError', "'b' already defined"),
    'a def, a def and a member': ('TypeError', "'b' already defined"),
    'a member and a def': ('TypeError', "'b' already defined"),
    'two members': ('TypeError', "'b' already defined"),
    'two lambdas': 2,
    'a property with a setter': (None, 8, ['A']),
    'an annotation before the value': ['A', 'b'],
    'an annotation after the value': ['A', 'b'],
    'an annotated value and another': ('TypeError', "'b' already defined"),
    'a name in _ignore_': ['A'],
    'a private name': 2,
    'a dunder': 2,
    'a nested class and a member': ('TypeError', "'b' already defined"),
    'bare annotations': [('RED', 1, 'n1'), ('BLUE', 2, 'n2')],
    'and no class attribute': [False, False, True, True],
    'and are kept': ['BLUE', 'label', 'name_'],
    'a class statement': [('EARTH', 'Earth'), ('MARS', 'Mars')],
    'member and nonmember': [['A', 'c'], 2, 4, 'Inner'],
    'in None': "argument of type 'NoneType' is not a container or iterable",
}


def mismatches():
    """The names of the checks whose result is not CPython's."""
    return sorted(
        k for k in set(r) | set(EXPECTED) if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]
    )


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k, 'missing')
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('FAIL %s is not in EXPECTED' % extra)

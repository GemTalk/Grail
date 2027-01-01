"""`x in path.parents`, relative_to and is_relative_to for plain paths and for
subclasses that say what equals what (#3974).

Grail builds only the ancestor that can be equal to x, where CPython builds
each one, so every pair of these paths is compared with CPython's answer.

ancestors_built() is Grail's own check, not CPython's: how many paths one
`in` builds.  PathInParentsTestCase calls it.
"""
import pathlib
from pathlib import Path, PurePath, PurePosixPath, PureWindowsPath

PATHS = ['', '.', '/', 'a', 'a/b', 'a/b/c', '/a', '/a/b', '/a/b/c', '//a/b',
         '//a', '../a', '..', 'a/../b', 'A/B', './c:x', 'c:/x', 'c:/x/y',
         'c:', 'c:x', '//s/h/a/b', '//s/h', './a//b/', 'a/c:b/d', 'a/b/c/']

got = {}


def said(f, *args):
    try:
        return repr(f(*args))
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def ancestors(cls, other_cls):
    """For each path, the others found in its parents."""
    out = {}
    for x in PATHS:
        parents = cls(x).parents
        out[x] = ' '.join(repr(y) for y in PATHS if other_cls(y) in parents)
    return out


for cls in (PurePosixPath, PureWindowsPath):
    for other in (PurePosixPath, PureWindowsPath):
        for x, found in ancestors(cls, other).items():
            got['%s(%r).parents has %s' % (cls.__name__, x, other.__name__)] = found

# The paths a path was made from, and not only parsed ones.
p = PurePosixPath('/a/b') / 'c' / 'd.txt'
got['joined'] = [q in p.parents for q in (p, p.parent, p.parent.parent, p.with_name('c'),
                                          p.parent.with_name('c'), p.with_suffix(''),
                                          PurePosixPath('/a').joinpath('b'))]
w = PureWindowsPath('C:/Dir/File.TXT')
got['case'] = [PureWindowsPath(s) in w.parents for s in ('c:/dir', 'C:/DIR', 'c:/', 'c:', 'd:/')]
got['its own parents'] = [q in p.parents for q in p.parents]
got['Path'] = [Path('/a') in Path('/a/b').parents, PurePosixPath('/a') in Path('/a/b').parents,
               Path('/a/b') in Path('/a/b').parents]

# Anything that is not a path.
for name, x in (('str', '/a'), ('None', None), ('int', 3), ('parents', p.parents)):
    got['not a path: ' + name] = x in p.parents


class Anything:
    def __eq__(self, other):
        return True

    __hash__ = None


got['an object equal to anything'] = Anything() in p.parents
got['an object equal to anything, no parents'] = Anything() in PurePosixPath('a').parents


class Equal(PurePosixPath):
    """Every path of this class equals the ones with the same last part."""

    def __eq__(self, other):
        return isinstance(other, PurePath) and self.name == other.name

    __hash__ = None


got['a subclass says what it equals'] = [Equal(s) in PurePosixPath('/a/b/c').parents
                                         for s in ('b', '/x/y/z/a', 'c', '/')]
got['a path of that subclass'] = [PurePosixPath(s) in Equal('/a/b/c').parents
                                  for s in ('b', '/x/y/z/a', 'c', '/')]


class Shown(PurePosixPath):
    def __str__(self):
        return '/a'


got['a subclass with its own __str__'] = [Shown('q/r/s') in PurePosixPath('/a/b/c').parents,
                                          PurePosixPath('/a') in Shown('q/r/s').parents]


class Made(PurePosixPath):
    """with_segments makes another path than the one asked for."""

    def with_segments(self, *segments):
        return PurePosixPath('made', *segments)


got['a subclass with its own with_segments'] = [PurePosixPath(s) in Made('a/b').parents
                                                for s in ('a', 'made/a', 'made', '.')]
got['a path not made yet'] = said(lambda: PurePosixPath('a') in pathlib._PathParents(None))

for x, y in (('/a/b/c', '/a'), ('/a/b/c', '/a/b/c'), ('/a/b', '/a/c'), ('a/b', 'a'), ('/a', 'a'),
             ('a', 'a/b/c'), ('a/b', '')):
    a, b = PurePosixPath(x), PurePosixPath(y)
    got['%s relative to %s' % (x, y)] = said(a.relative_to, b)
    got['%s relative to %s, walking up' % (x, y)] = said(lambda: a.relative_to(b, walk_up=True))
    got['%s is relative to %s' % (x, y)] = said(a.is_relative_to, b)
got['as strings'] = [said(p.relative_to, '/a'), said(p.is_relative_to, '/b')]


def ancestors_built(depth):
    """How many ancestors one `in` builds for a path of that many parts."""
    built = []
    real = PurePath._from_parsed_parts

    def counted(self, drv, root, tail):
        built.append(tail)
        return real(self, drv, root, tail)

    parents = PurePosixPath('/' + 'x/' * depth).parents
    PurePath._from_parsed_parts = counted
    try:
        found = PurePosixPath('/x') in parents
    finally:
        PurePath._from_parsed_parts = real
    return [found, len(built)]


EXPECTED = {
    "PurePosixPath('').parents has PurePosixPath": '',
    "PurePosixPath('.').parents has PurePosixPath": '',
    "PurePosixPath('/').parents has PurePosixPath": '',
    "PurePosixPath('a').parents has PurePosixPath": "'' '.'",
    "PurePosixPath('a/b').parents has PurePosixPath": "'' '.' 'a'",
    "PurePosixPath('a/b/c').parents has PurePosixPath": "'' '.' 'a' 'a/b' './a//b/'",
    "PurePosixPath('/a').parents has PurePosixPath": "'/'",
    "PurePosixPath('/a/b').parents has PurePosixPath": "'/' '/a'",
    "PurePosixPath('/a/b/c').parents has PurePosixPath": "'/' '/a' '/a/b'",
    "PurePosixPath('//a/b').parents has PurePosixPath": "'//a'",
    "PurePosixPath('//a').parents has PurePosixPath": '',
    "PurePosixPath('../a').parents has PurePosixPath": "'' '.' '..'",
    "PurePosixPath('..').parents has PurePosixPath": "'' '.'",
    "PurePosixPath('a/../b').parents has PurePosixPath": "'' '.' 'a'",
    "PurePosixPath('A/B').parents has PurePosixPath": "'' '.'",
    "PurePosixPath('./c:x').parents has PurePosixPath": "'' '.'",
    "PurePosixPath('c:/x').parents has PurePosixPath": "'' '.' 'c:'",
    "PurePosixPath('c:/x/y').parents has PurePosixPath": "'' '.' 'c:/x' 'c:'",
    "PurePosixPath('c:').parents has PurePosixPath": "'' '.'",
    "PurePosixPath('c:x').parents has PurePosixPath": "'' '.'",
    "PurePosixPath('//s/h/a/b').parents has PurePosixPath": "'//s/h'",
    "PurePosixPath('//s/h').parents has PurePosixPath": '',
    "PurePosixPath('./a//b/').parents has PurePosixPath": "'' '.' 'a'",
    "PurePosixPath('a/c:b/d').parents has PurePosixPath": "'' '.' 'a'",
    "PurePosixPath('a/b/c/').parents has PurePosixPath": "'' '.' 'a' 'a/b' './a//b/'",
    "PurePosixPath('').parents has PureWindowsPath": '',
    "PurePosixPath('.').parents has PureWindowsPath": '',
    "PurePosixPath('/').parents has PureWindowsPath": '',
    "PurePosixPath('a').parents has PureWindowsPath": '',
    "PurePosixPath('a/b').parents has PureWindowsPath": '',
    "PurePosixPath('a/b/c').parents has PureWindowsPath": '',
    "PurePosixPath('/a').parents has PureWindowsPath": '',
    "PurePosixPath('/a/b').parents has PureWindowsPath": '',
    "PurePosixPath('/a/b/c').parents has PureWindowsPath": '',
    "PurePosixPath('//a/b').parents has PureWindowsPath": '',
    "PurePosixPath('//a').parents has PureWindowsPath": '',
    "PurePosixPath('../a').parents has PureWindowsPath": '',
    "PurePosixPath('..').parents has PureWindowsPath": '',
    "PurePosixPath('a/../b').parents has PureWindowsPath": '',
    "PurePosixPath('A/B').parents has PureWindowsPath": '',
    "PurePosixPath('./c:x').parents has PureWindowsPath": '',
    "PurePosixPath('c:/x').parents has PureWindowsPath": '',
    "PurePosixPath('c:/x/y').parents has PureWindowsPath": '',
    "PurePosixPath('c:').parents has PureWindowsPath": '',
    "PurePosixPath('c:x').parents has PureWindowsPath": '',
    "PurePosixPath('//s/h/a/b').parents has PureWindowsPath": '',
    "PurePosixPath('//s/h').parents has PureWindowsPath": '',
    "PurePosixPath('./a//b/').parents has PureWindowsPath": '',
    "PurePosixPath('a/c:b/d').parents has PureWindowsPath": '',
    "PurePosixPath('a/b/c/').parents has PureWindowsPath": '',
    "PureWindowsPath('').parents has PurePosixPath": '',
    "PureWindowsPath('.').parents has PurePosixPath": '',
    "PureWindowsPath('/').parents has PurePosixPath": '',
    "PureWindowsPath('a').parents has PurePosixPath": '',
    "PureWindowsPath('a/b').parents has PurePosixPath": '',
    "PureWindowsPath('a/b/c').parents has PurePosixPath": '',
    "PureWindowsPath('/a').parents has PurePosixPath": '',
    "PureWindowsPath('/a/b').parents has PurePosixPath": '',
    "PureWindowsPath('/a/b/c').parents has PurePosixPath": '',
    "PureWindowsPath('//a/b').parents has PurePosixPath": '',
    "PureWindowsPath('//a').parents has PurePosixPath": '',
    "PureWindowsPath('../a').parents has PurePosixPath": '',
    "PureWindowsPath('..').parents has PurePosixPath": '',
    "PureWindowsPath('a/../b').parents has PurePosixPath": '',
    "PureWindowsPath('A/B').parents has PurePosixPath": '',
    "PureWindowsPath('./c:x').parents has PurePosixPath": '',
    "PureWindowsPath('c:/x').parents has PurePosixPath": '',
    "PureWindowsPath('c:/x/y').parents has PurePosixPath": '',
    "PureWindowsPath('c:').parents has PurePosixPath": '',
    "PureWindowsPath('c:x').parents has PurePosixPath": '',
    "PureWindowsPath('//s/h/a/b').parents has PurePosixPath": '',
    "PureWindowsPath('//s/h').parents has PurePosixPath": '',
    "PureWindowsPath('./a//b/').parents has PurePosixPath": '',
    "PureWindowsPath('a/c:b/d').parents has PurePosixPath": '',
    "PureWindowsPath('a/b/c/').parents has PurePosixPath": '',
    "PureWindowsPath('').parents has PureWindowsPath": '',
    "PureWindowsPath('.').parents has PureWindowsPath": '',
    "PureWindowsPath('/').parents has PureWindowsPath": '',
    "PureWindowsPath('a').parents has PureWindowsPath": "'' '.'",
    "PureWindowsPath('a/b').parents has PureWindowsPath": "'' '.' 'a'",
    "PureWindowsPath('a/b/c').parents has PureWindowsPath": "'' '.' 'a' 'a/b' 'A/B' './a//b/'",
    "PureWindowsPath('/a').parents has PureWindowsPath": "'/'",
    "PureWindowsPath('/a/b').parents has PureWindowsPath": "'/' '/a'",
    "PureWindowsPath('/a/b/c').parents has PureWindowsPath": "'/' '/a' '/a/b'",
    "PureWindowsPath('//a/b').parents has PureWindowsPath": '',
    "PureWindowsPath('//a').parents has PureWindowsPath": '',
    "PureWindowsPath('../a').parents has PureWindowsPath": "'' '.' '..'",
    "PureWindowsPath('..').parents has PureWindowsPath": "'' '.'",
    "PureWindowsPath('a/../b').parents has PureWindowsPath": "'' '.' 'a'",
    "PureWindowsPath('A/B').parents has PureWindowsPath": "'' '.' 'a'",
    "PureWindowsPath('./c:x').parents has PureWindowsPath": "'' '.'",
    "PureWindowsPath('c:/x').parents has PureWindowsPath": '',
    "PureWindowsPath('c:/x/y').parents has PureWindowsPath": "'c:/x'",
    "PureWindowsPath('c:').parents has PureWindowsPath": '',
    "PureWindowsPath('c:x').parents has PureWindowsPath": "'c:'",
    "PureWindowsPath('//s/h/a/b').parents has PureWindowsPath": "'//s/h'",
    "PureWindowsPath('//s/h').parents has PureWindowsPath": '',
    "PureWindowsPath('./a//b/').parents has PureWindowsPath": "'' '.' 'a'",
    "PureWindowsPath('a/c:b/d').parents has PureWindowsPath": "'' '.' 'a'",
    "PureWindowsPath('a/b/c/').parents has PureWindowsPath": "'' '.' 'a' 'a/b' 'A/B' './a//b/'",
    'joined': [False, True, True, False, True, False, True],
    'case': [True, True, True, False, False],
    'its own parents': [True, True, True, True],
    'Path': [True, True, False],
    'not a path: str': False,
    'not a path: None': False,
    'not a path: int': False,
    'not a path: parents': False,
    'an object equal to anything': True,
    'an object equal to anything, no parents': True,
    'a subclass says what it equals': [True, True, False, True],
    'a path of that subclass': [True, True, False, True],
    'a subclass with its own __str__': [True, True],
    'a subclass with its own with_segments': [True, False, False, True],
    'a path not made yet': "AttributeError: 'NoneType' object has no attribute 'drive'",
    '/a/b/c relative to /a': "PurePosixPath('b/c')",
    '/a/b/c relative to /a, walking up': "PurePosixPath('b/c')",
    '/a/b/c is relative to /a': 'True',
    '/a/b/c relative to /a/b/c': "PurePosixPath('.')",
    '/a/b/c relative to /a/b/c, walking up': "PurePosixPath('.')",
    '/a/b/c is relative to /a/b/c': 'True',
    '/a/b relative to /a/c': "ValueError: '/a/b' is not in the subpath of '/a/c'",
    '/a/b relative to /a/c, walking up': "PurePosixPath('../b')",
    '/a/b is relative to /a/c': 'False',
    'a/b relative to a': "PurePosixPath('b')",
    'a/b relative to a, walking up': "PurePosixPath('b')",
    'a/b is relative to a': 'True',
    '/a relative to a': "ValueError: '/a' is not in the subpath of 'a'",
    '/a relative to a, walking up': "ValueError: '/a' and 'a' have different anchors",
    '/a is relative to a': 'False',
    'a relative to a/b/c': "ValueError: 'a' is not in the subpath of 'a/b/c'",
    'a relative to a/b/c, walking up': "PurePosixPath('../..')",
    'a is relative to a/b/c': 'False',
    'a/b relative to ': "PurePosixPath('a/b')",
    'a/b relative to , walking up': "PurePosixPath('a/b')",
    'a/b is relative to ': 'True',
    'as strings': ["PurePosixPath('b/c/d.txt')", 'False'],
}

RESULTS = {k: True if k in EXPECTED and EXPECTED[k] == v else v for k, v in got.items()}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, got.get(k), EXPECTED.get(k))
            for k in sorted(set(got) | set(EXPECTED)) if k not in got or k not in EXPECTED or got[k] != EXPECTED[k]]


if __name__ == '__main__':
    import sys
    if '--emit' in sys.argv:
        print('EXPECTED = {')
        for k, v in got.items():
            print('    %r: %r,' % (k, v))
        print('}')
    else:
        for k, v in RESULTS.items():
            print('OK  ' if v is True else 'FAIL', k, '' if v is True else v)

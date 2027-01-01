"""The code object of a generated ``__annotate__`` function, and its frame (#2567).

CPython evaluates annotations in a function named ``__annotate__``, whose code
is qualified by the scope the def or class stands in (``C.__annotate__``) and
starts at the def's line.  Grail's frame said ``__annotate__`` and line 0, and
the ``__annotate__`` of a def had no ``__code__``.

Not here: the ``__classdict__`` cell of an annotate function in a class body,
which Grail does not report.

Every EXPECTED value is CPython 3.14.8's own answer (``--emit``).
"""

import functools
import inspect
import sys
import traceback

r = {}


def caller():
    c = sys._getframe(1).f_code
    return c.co_name, c.co_qualname, c.co_firstlineno


def same(x):
    return x


def plain(a: caller()): pass
def generic[T](a: caller()): pass
def returns() -> caller(): pass
@same
def decorated(a: caller()): pass
def unannotated(a): pass


class C:
    x: caller()

    def m(self, a: caller()): pass
    def g[T](self, a: caller()): pass

    @same
    @same
    async def co(self, a: caller()): pass

    @staticmethod
    def s(a: caller()): pass

    class Inner:
        y: caller()


@same
@same
class Decorated:
    x: caller()


class Generic[T]:
    x: caller()
    def m(self, a: caller()): pass


def outer():
    def inner(a: caller()): pass

    def deep():
        def deeper(a: caller()): pass
        return deeper

    class Local:
        z: caller()
        def m(self, a: caller()): pass

    global made_global
    def made_global(a: caller()): pass
    return inner, deep(), Local


inner, deeper, Local = outer()
things = {
    'plain': plain, 'generic': generic, 'returns': returns, 'decorated': decorated,
    'C': C, 'C.m': C.m, 'C.g': C.g, 'C.co': C.co, 'C.s': C.s, 'C.Inner': C.Inner,
    'Decorated': Decorated, 'Generic': Generic, 'Generic.m': Generic.m,
    'inner': inner, 'deeper': deeper, 'Local': Local, 'Local.m': Local.m,
    'made_global': made_global}
for key, thing in things.items():
    a = thing.__annotate__
    c = a.__code__
    r[key] = (a.__name__, a.__qualname__, c.co_name, c.co_qualname,
              c.co_firstlineno, c.co_flags, c.co_argcount, c.co_posonlyargcount,
              c.co_kwonlyargcount, c.co_varnames, c.co_nlocals,
              c.co_filename == plain.__code__.co_filename)
    r[key + ', its frame'] = list(thing.__annotations__.values())
    r[key + ', one code'] = a.__code__ is c, thing.__annotate__.__code__ is c

module = {}
exec(compile('x: caller()\ndef f(a: caller()): pass\n', '<made>', 'exec'),
     {'caller': caller, 'out': module}, module)
c = module['__annotate__'].__code__
r['exec, the module'] = c.co_name, c.co_qualname, c.co_firstlineno, c.co_flags, c.co_filename
c = module['f'].__annotate__.__code__
r['exec, a def'] = c.co_name, c.co_qualname, c.co_firstlineno, c.co_flags, c.co_filename

r['signature'] = str(inspect.signature(plain.__annotate__))
r['none'] = unannotated.__annotate__


def frame_is_the_functions():
    seen = []

    def f(a: seen.append(sys._getframe(0).f_code)): pass
    f.__annotations__
    return seen[0] is f.__annotate__.__code__


r['f_code is __code__'] = frame_is_the_functions()


def boom(a: 1 / 0): pass


try:
    boom.__annotations__
except ZeroDivisionError as e:
    last = traceback.extract_tb(e.__traceback__)[-1]
    code = e.__traceback__.tb_next.tb_frame.f_code
    r['traceback'] = (last.name, last.line, code.co_qualname,
                      code is boom.__annotate__.__code__)


@functools.wraps(plain)
def wrapper(*a):
    pass


r['wraps'] = wrapper.__annotate__.__code__ is plain.__annotate__.__code__

EXPECTED = {
    'plain': ('__annotate__', 'plain.__annotate__', '__annotate__', '__annotate__', 31, 3, 1, 1, 0, ('format',), 1, True),
    'plain, its frame': [('__annotate__', '__annotate__', 31)],
    'plain, one code': (True, True),
    'generic': ('__annotate__', 'generic.__annotate__', '__annotate__', '__annotate__', 32, 19, 1, 1, 0, ('format',), 1, True),
    'generic, its frame': [('__annotate__', '__annotate__', 32)],
    'generic, one code': (True, True),
    'returns': ('__annotate__', 'returns.__annotate__', '__annotate__', '__annotate__', 33, 3, 1, 1, 0, ('format',), 1, True),
    'returns, its frame': [('__annotate__', '__annotate__', 33)],
    'returns, one code': (True, True),
    'decorated': ('__annotate__', 'decorated.__annotate__', '__annotate__', '__annotate__', 35, 3, 1, 1, 0, ('format',), 1, True),
    'decorated, its frame': [('__annotate__', '__annotate__', 35)],
    'decorated, one code': (True, True),
    'C': ('__annotate__', 'C.__annotate__', '__annotate__', 'C.__annotate__', 39, 3, 1, 1, 0, ('format',), 1, True),
    'C, its frame': [('__annotate__', 'C.__annotate__', 39)],
    'C, one code': (True, True),
    'C.m': ('__annotate__', 'C.m.__annotate__', '__annotate__', 'C.__annotate__', 42, 3, 1, 1, 0, ('format',), 1, True),
    'C.m, its frame': [('__annotate__', 'C.__annotate__', 42)],
    'C.m, one code': (True, True),
    'C.g': ('__annotate__', 'C.g.__annotate__', '__annotate__', 'C.__annotate__', 43, 19, 1, 1, 0, ('format',), 1, True),
    'C.g, its frame': [('__annotate__', 'C.__annotate__', 43)],
    'C.g, one code': (True, True),
    'C.co': ('__annotate__', 'C.co.__annotate__', '__annotate__', 'C.__annotate__', 47, 3, 1, 1, 0, ('format',), 1, True),
    'C.co, its frame': [('__annotate__', 'C.__annotate__', 47)],
    'C.co, one code': (True, True),
    'C.s': ('__annotate__', 'C.s.__annotate__', '__annotate__', 'C.__annotate__', 50, 3, 1, 1, 0, ('format',), 1, True),
    'C.s, its frame': [('__annotate__', 'C.__annotate__', 50)],
    'C.s, one code': (True, True),
    'C.Inner': ('__annotate__', 'C.Inner.__annotate__', '__annotate__', 'C.Inner.__annotate__', 52, 3, 1, 1, 0, ('format',), 1, True),
    'C.Inner, its frame': [('__annotate__', 'C.Inner.__annotate__', 52)],
    'C.Inner, one code': (True, True),
    'Decorated': ('__annotate__', 'Decorated.__annotate__', '__annotate__', 'Decorated.__annotate__', 56, 3, 1, 1, 0, ('format',), 1, True),
    'Decorated, its frame': [('__annotate__', 'Decorated.__annotate__', 56)],
    'Decorated, one code': (True, True),
    'Generic': ('__annotate__', 'Generic.__annotate__', '__annotate__', 'Generic.__annotate__', 62, 19, 1, 1, 0, ('format',), 1, True),
    'Generic, its frame': [('__annotate__', 'Generic.__annotate__', 62)],
    'Generic, one code': (True, True),
    'Generic.m': ('__annotate__', 'Generic.m.__annotate__', '__annotate__', 'Generic.__annotate__', 64, 19, 1, 1, 0, ('format',), 1, True),
    'Generic.m, its frame': [('__annotate__', 'Generic.__annotate__', 64)],
    'Generic.m, one code': (True, True),
    'inner': ('__annotate__', 'outer.<locals>.inner.__annotate__', '__annotate__', 'outer.<locals>.__annotate__', 68, 19, 1, 1, 0, ('format',), 1, True),
    'inner, its frame': [('__annotate__', 'outer.<locals>.__annotate__', 68)],
    'inner, one code': (True, True),
    'deeper': ('__annotate__', 'outer.<locals>.deep.<locals>.deeper.__annotate__', '__annotate__', 'outer.<locals>.deep.<locals>.__annotate__', 71, 19, 1, 1, 0, ('format',), 1, True),
    'deeper, its frame': [('__annotate__', 'outer.<locals>.deep.<locals>.__annotate__', 71)],
    'deeper, one code': (True, True),
    'Local': ('__annotate__', 'outer.<locals>.Local.__annotate__', '__annotate__', 'outer.<locals>.Local.__annotate__', 74, 19, 1, 1, 0, ('format',), 1, True),
    'Local, its frame': [('__annotate__', 'outer.<locals>.Local.__annotate__', 74)],
    'Local, one code': (True, True),
    'Local.m': ('__annotate__', 'outer.<locals>.Local.m.__annotate__', '__annotate__', 'outer.<locals>.Local.__annotate__', 76, 19, 1, 1, 0, ('format',), 1, True),
    'Local.m, its frame': [('__annotate__', 'outer.<locals>.Local.__annotate__', 76)],
    'Local.m, one code': (True, True),
    'made_global': ('__annotate__', 'made_global.__annotate__', '__annotate__', 'outer.<locals>.__annotate__', 79, 19, 1, 1, 0, ('format',), 1, True),
    'made_global, its frame': [('__annotate__', 'outer.<locals>.__annotate__', 79)],
    'made_global, one code': (True, True),
    'exec, the module': ('__annotate__', '__annotate__', 1, 3, '<made>'),
    'exec, a def': ('__annotate__', '__annotate__', 2, 3, '<made>'),
    'signature': '(format, /)',
    'none': None,
    'f_code is __code__': True,
    'traceback': ('__annotate__', 'def boom(a: 1 / 0): pass', '__annotate__', True),
    'wraps': True,
}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k, v in r.items():
            print('    %r: %r,' % (k, v))
        sys.exit(0)
    for k in EXPECTED:
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))

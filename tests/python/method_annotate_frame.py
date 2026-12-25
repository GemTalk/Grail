"""An error in a METHOD's annotations keeps its ``__annotate__`` frame.

Reading ``C.m.__annotations__`` runs ``C.m.__annotate__``, and CPython gives
that a frame of its own, at the annotation being evaluated, below the frame
that read the annotations.  On Grail's text arm a method's annotate function
is built by a class-side table method, compiled when the class is built, and
that method carried neither the Python marker nor a position map.  The
traceback walk took it for Grail's runtime and pushed no frame for the block
it built, and every frame above it was lost too, up to the handler (#3134).

A nested def's, a module-level def's, a class body's and a module's
annotations were never affected (annotate_frame_name.py).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import traceback


def frames(f):
    """(name, lineno, end_lineno, colno, end_colno) of each traceback frame
    below the caller of f."""
    try:
        f()
        return 'no error'
    except NameError as e:
        return [(fs.name, fs.lineno, fs.end_lineno, fs.colno, fs.end_colno)
                for fs in traceback.extract_tb(e.__traceback__)][1:]


class C:
    def m(self, a: int, b: METHOD_MISSING):
        pass

    def r(self) -> RETURN_MISSING:
        pass

    @classmethod
    def k(cls, a: CLASSMETHOD_MISSING):
        pass

    @staticmethod
    def s(a: STATICMETHOD_MISSING):
        pass

    def multi(self,
              a: int,
              b: SECOND_LINE_MISSING):
        pass

    def own_code(self, a: sys._getframe().f_code.co_name,
                 b: sys._getframe(1).f_code.co_name):
        pass

    def stack(self, a: [fs.name for fs in traceback.extract_stack()][-2:]):
        pass


class Outer:
    class Inner:
        def m(self, a: INNER_MISSING):
            pass


def a_local_class():
    class Local:
        def m(self, a: LOCAL_MISSING):
            pass
    return Local


def caller():
    return C.m.__annotations__


def rendered():
    """The last frame of the traceback as format_tb renders it, from its
    function name on: the source line and its carets."""
    try:
        C.m.__annotations__
    except NameError as e:
        last = traceback.format_tb(e.__traceback__)[-1]
        first, *rest = last.splitlines()
        return [first.rsplit(', ', 1)[1]] + rest


RESULTS = {
    'an instance method': frames(lambda: C.m.__annotations__),
    'a return annotation': frames(lambda: C.r.__annotations__),
    'a classmethod': frames(lambda: C.k.__annotations__),
    'a staticmethod': frames(lambda: C.s.__annotations__),
    'read through an instance': frames(lambda: C().m.__annotations__),
    'the second line of a signature': frames(lambda: C.multi.__annotations__),
    'the caller keeps its frame': frames(caller),
    'a nested class': frames(lambda: Outer.Inner.m.__annotations__),
    'a class built in a function': frames(lambda: a_local_class().m.__annotations__),
    'the frame reads its own code': C.own_code.__annotations__,
    'the stack seen from a method annotation': C.stack.__annotations__,
    'the rendered frame': rendered(),
}


EXPECTED = {
    'an instance method': [('<lambda>', 90, 90, 41, 60), ('__annotate__', 34, 34, 27, 41)],
    'a return annotation': [('<lambda>', 91, 91, 42, 61), ('__annotate__', 37, 37, 19, 33)],
    'a classmethod': [('<lambda>', 92, 92, 36, 55), ('__annotate__', 41, 41, 18, 37)],
    'a staticmethod': [('<lambda>', 93, 93, 37, 56), ('__annotate__', 45, 45, 13, 33)],
    'read through an instance': [('<lambda>', 94, 94, 47, 68), ('__annotate__', 34, 34, 27, 41)],
    'the second line of a signature': [('<lambda>', 95, 95, 53, 76), ('__annotate__', 50, 50, 17, 36)],
    'the caller keeps its frame': [('caller', 75, 75, 11, 30), ('__annotate__', 34, 34, 27, 41)],
    'a nested class': [('<lambda>', 97, 97, 37, 66), ('__annotate__', 63, 63, 23, 36)],
    'a class built in a function': [('<lambda>', 98, 98, 50, 83), ('__annotate__', 69, 69, 23, 36)],
    'the frame reads its own code': {'a': '__annotate__', 'b': '<module>'},
    'the stack seen from a method annotation': {'a': ['<module>', '__annotate__']},
    'the rendered frame': ['in __annotate__', '    def m(self, a: int, b: METHOD_MISSING):', '                           ^^^^^^^^^^^^^^'],
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

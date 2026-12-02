"""Fixture: a decorator runs at its OWN line, and a decorated def's code
object starts at the first decorator (#1406).

CPython reports the line of the decorator being made or called -- in a
traceback through it, and as the caller's f_lineno inside it -- and gives a
decorated def ``co_firstlineno`` = its first decorator's line, which is where
inspect.getsource() starts.  Grail used the def (or class) line for all of
it, and inside a class body the CLASS line.

A class inside a function is checked the same way (#1518): on the IR arm its
body runs in a helper method of its own, CPython's class-body frame, and the
caller's f_lineno inside a decorator there, or on the class, is still the
decorator's own line.  A decorator ON such a class is applied from the frame
the class statement runs in, as CPython applies it, so its caller is the
enclosing def, by name as well as by line (#2387).

Every check is verified against CPython by running the file directly.  Line
numbers are taken relative to a marker line so the checks survive edits.
"""

import sys
import traceback

r = {}
seen = []


def record(key, fn):
    try:
        r[key] = fn()
    except Exception as exc:
        r[key] = 'unexpected %s: %s' % (type(exc).__name__, exc)


def where(x):
    seen.append(sys._getframe(1).f_lineno)
    return x


def boom(x):
    raise ValueError('boom')


def make_boom():
    raise ValueError('making the decorator')


def tb_lines(exc):
    return [fs.lineno for fs in traceback.extract_tb(exc.__traceback__)]


BASE = sys._getframe().f_lineno


@where                                   # BASE + 3
def module_def(): pass


@where                                   # BASE + 7
@where                                   # BASE + 8
def stacked(): pass


@where                                   # BASE + 12
@where                                   # BASE + 13
class StackedClass:
    @where                               # BASE + 15
    def method(self): pass

    @staticmethod
    @where                               # BASE + 19
    def static(): pass

    @where                               # BASE + 22
    @classmethod
    def klass(cls): pass

    @property
    @where                               # BASE + 27
    def prop(self): return 1


def in_function():
    @where                               # BASE + 32
    def inner(): pass

    # A class inside a function (#1518): on the IR arm its body runs in a
    # helper of its own, CPython's class-body frame, and both decorators
    # still see their own line.  More of this shape below, after ``K''.
    @where                               # BASE + 38
    class Local:
        @where                           # BASE + 40
        def m(self): pass
    return inner, Local


_inner, _Local = in_function()


def raising_decorator_call():
    try:
        @boom                            # BASE + 50
        def g(): pass
    except ValueError as e:
        return tb_lines(e)


def raising_decorator_expression():
    try:
        @make_boom()                     # BASE + 58
        def g(): pass
    except ValueError as e:
        return tb_lines(e)


# At module level, so the class is built in the module body on both arms
# (inside a function the IR arm builds it in a helper, as above).
try:
    class K:
        @boom                            # BASE + 68
        def m(self): pass
except ValueError as _e:
    _class_body_lines = tb_lines(_e)


# More classes INSIDE A FUNCTION (#1518), each run on its own by local_lines.
# On the IR arm such a class's body runs in a helper method of its own, which
# is CPython's class-body frame; the text arm runs it in the enclosing def.
# Either way the caller's f_lineno inside a decorator is the decorator's own
# line, as in CPython.  Only LINES are checked here, because a METHOD
# decorator's caller is the class-body frame, which the text arm does not
# have.  The caller of a CLASS decorator is checked by name too, further down.
local_seen = []


def at(x):
    local_seen.append(sys._getframe(1).f_lineno)
    return x


def at_factory(arg):
    """Tagged, so local_factory can be checked by line and not by order: the
    text arm still evaluates a class decorator after the class body (#2257),
    an order method_local_class_ir.py pins on the IR arm."""
    local_seen.append(('make %d' % arg, sys._getframe(1).f_lineno - BASE))

    def apply(x):
        local_seen.append(('apply %d' % arg, sys._getframe(1).f_lineno - BASE))
        return x
    return apply


def local_lines(fn):
    del local_seen[:]
    fn()
    return rel(local_seen)


def local_stacked():
    @at                                  # BASE + 108
    @at                                  # BASE + 109
    class Local:
        @at                              # BASE + 111
        @at                              # BASE + 112
        def m(self): pass


def local_factory():
    @at_factory(1)                       # BASE + 117
    class Local:
        @at_factory(2)                   # BASE + 119
        def m(self): pass


def local_nested_class():
    @at                                  # BASE + 124
    class Outer:
        @at                              # BASE + 126
        class Inner:
            @at                          # BASE + 128
            def m(self): pass

        @at                              # BASE + 131
        def n(self): pass


def class_in_local_method():
    class Outer:
        def meth(self):
            @at                          # BASE + 138
            class Deep:
                @at                      # BASE + 140
                def m(self): pass
    Outer().meth()


# Innermost two lines only, as for K above: the decorator's line and boom's.
def local_raising_method_decorator():
    try:
        class Local:
            @boom                        # BASE + 149
            def m(self): pass
    except ValueError as e:
        return tb_lines(e)


def local_raising_class_decorator():
    try:
        @boom                            # BASE + 157
        class Local:
            pass
    except ValueError as e:
        return tb_lines(e)


# WHO applies a CLASS decorator (#2387): the frame the class statement runs
# in, after the class body's frame has returned -- the enclosing def, at the
# decorator's own line, called from whoever called the def.  Until P4.4p the
# IR arm applied it from inside the class's helper, its class-body frame: the
# caller was a frame named for the class, the def reported its ``class'' line,
# and a raising decorator's traceback had one frame too many.  A class nested
# in another class's body is checked in method_local_class_ir.py instead: its
# decorator runs in the OUTER class's body frame, which the text arm does not
# have.
def who(x):
    f = sys._getframe(1)
    local_seen.append((f.f_code.co_name, f.f_lineno - BASE,
                       f.f_back.f_code.co_name))
    return x


def local_class_decorator_callers():
    @who                                 # BASE + 181
    @who                                 # BASE + 182
    class Local:
        pass


def class_in_local_method_decorator_callers():
    class Outer:
        def meth(self):
            @who                         # BASE + 190
            class Deep:
                pass
    Outer().meth()


def tb_frames(exc):
    return [(fs.name, fs.lineno - BASE)
            for fs in traceback.extract_tb(exc.__traceback__)]


# The whole traceback, names and lines: the def at the decorator's line, then
# the decorator -- no class-body frame, and not the ``class'' line.
def local_raising_class_decorator_frames():
    try:
        @boom                            # BASE + 205
        @who                             # BASE + 206
        class Local:
            pass
    except ValueError as e:
        return tb_frames(e)


# The decorator's caller is the def's own frame, so it sees the def's locals.
def decorator_sees_enclosing_locals():
    seen_names = []

    def peek(cls):
        seen_names.extend(sorted(
            n for n in sys._getframe(1).f_locals if not n.startswith('_')))
        return cls
    a = 1

    @peek
    class Local:
        pass
    return seen_names, a


def rel(lines):
    return [n - BASE if isinstance(n, int) else n for n in lines]


r['decorator_call_lines'] = rel(seen)
record('module_def_firstlineno', lambda: module_def.__code__.co_firstlineno - BASE)
record('stacked_firstlineno', lambda: stacked.__code__.co_firstlineno - BASE)
record('method_firstlineno',
       lambda: StackedClass.method.__code__.co_firstlineno - BASE)
record('nested_firstlineno', lambda: _inner.__code__.co_firstlineno - BASE)
record('local_class_method_firstlineno',
       lambda: _Local.m.__code__.co_firstlineno - BASE)
record('undecorated_firstlineno',
       lambda: tb_lines.__code__.co_firstlineno - BASE)
record('raising_decorator_call', lambda: rel(raising_decorator_call()))
record('raising_decorator_expression',
       lambda: rel(raising_decorator_expression()))
# Only the innermost two lines: CPython also has a frame for the class body
# itself, which Grail does not (the body runs in its enclosing frame).
record('raising_class_body_decorator', lambda: rel(_class_body_lines)[-2:])
record('local_stacked_lines', lambda: local_lines(local_stacked))
record('local_factory_lines', lambda: sorted(local_lines(local_factory)))
record('local_nested_class_lines', lambda: local_lines(local_nested_class))
record('class_in_local_method_lines', lambda: local_lines(class_in_local_method))
record('local_raising_method_decorator',
       lambda: rel(local_raising_method_decorator())[-2:])
record('local_raising_class_decorator',
       lambda: rel(local_raising_class_decorator())[-2:])
record('local_class_decorator_callers',
       lambda: local_lines(local_class_decorator_callers))
record('class_in_local_method_decorator_callers',
       lambda: local_lines(class_in_local_method_decorator_callers))
record('local_raising_class_decorator_frames',
       local_raising_class_decorator_frames)
record('decorator_sees_enclosing_locals', decorator_sees_enclosing_locals)
record('decorated_objects_still_work', lambda: (
    StackedClass.static(), StackedClass.klass() is None, StackedClass().prop,
    type(StackedClass.__dict__['klass']).__name__))

EXPECTED = {'decorated_objects_still_work': (None, True, 1, 'classmethod'),
 'class_in_local_method_lines': [140, 138],
 'class_in_local_method_decorator_callers': [
     ('meth', 190, 'class_in_local_method_decorator_callers')],
 'decorator_call_lines': [3, 8, 7, 15, 19, 22, 27, 13, 12, 32, 40, 38],
 'decorator_sees_enclosing_locals': (['a', 'peek', 'seen_names'], 1),
 'local_class_decorator_callers': [
     ('local_class_decorator_callers', 182, 'local_lines'),
     ('local_class_decorator_callers', 181, 'local_lines')],
 'local_class_method_firstlineno': 40,
 'local_factory_lines': [('apply 1', 117), ('apply 2', 119),
                         ('make 1', 117), ('make 2', 119)],
 'local_nested_class_lines': [128, 126, 131, 124],
 'local_raising_class_decorator': [157, -11],
 'local_raising_class_decorator_frames': [
     ('local_raising_class_decorator_frames', 205), ('boom', -11)],
 'local_raising_method_decorator': [149, -11],
 'local_stacked_lines': [112, 111, 109, 108],
 'method_firstlineno': 15,
 'module_def_firstlineno': 3,
 'nested_firstlineno': 32,
 'raising_class_body_decorator': [68, -11],
 'raising_decorator_call': [50, -11],
 'raising_decorator_expression': [58, -7],
 'stacked_firstlineno': 7,
 'undecorated_firstlineno': -4}

KEYS = sorted(r)

if __name__ == '__main__':
    for key in KEYS:
        ok = EXPECTED is not None and r[key] == EXPECTED.get(key)
        print('%-5s %-38s -> %r' % ('OK' if ok else 'FAIL', key, r[key]))

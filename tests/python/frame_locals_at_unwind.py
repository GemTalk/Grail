"""A frame whose function ended by raising keeps the locals it had at the
raise, as in CPython.

A frame taken with ``sys._getframe()`` or ``inspect.currentframe()`` reads
its locals live while its function runs.  Once the function has ended,
Grail's frame answered the snapshot made when the frame was BUILT, so a
variable bound after the capture was missing: test_inspect's
TestInterpreterStack.test_frame captures a frame, binds ``p = x``, then
divides by zero, and expects ``p`` in the frame's locals afterwards.

The traceback is built at the catch, while the frames that raised are still
on the stack, so that is where each frame a walk handed out is renewed.

A function that RETURNS normally is not covered: its frame still answers
the build-time snapshot, where CPython's answers the locals at the return.
No row here relies on either answer.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import inspect
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def names(frame):
    """The frame's local names and values, sorted, frames left out."""
    return sorted((k, v) for k, v in frame.f_locals.items()
                  if not inspect.isframe(v) and k != 'view')


# test_inspect's shape: capture, bind, raise, catch in the caller.
def eggs(x, y):
    global fr_eggs
    fr_eggs = inspect.currentframe()
    p = x
    q = y / 0


def argue():
    try:
        eggs(11, 14)
    except ZeroDivisionError:
        pass


argue()
args, varargs, varkw, loc = inspect.getargvalues(fr_eggs)
r['a local bound after the capture, then a raise'] = [
    names(fr_eggs), args, varargs, varkw,
    sorted(loc.items()),
    inspect.formatargvalues(args, varargs, varkw, loc)]


# The view was handed out while the function ran, before the raise.
def early_view():
    global fr_early, view_early
    fr_early = sys._getframe()
    a = 1
    view_early = fr_early.f_locals
    seen = sorted(k for k in view_early if k == 'a' or k == 'b')
    b = 2
    raise ValueError(seen)


def caught(f):
    try:
        f()
    except Exception as e:
        return e.args


seen_early = caught(early_view)
r['a view read before the raise'] = [
    seen_early,
    names(fr_early),
    sorted(k for k in view_early if k in ('a', 'b', 'seen'))]


# The caller's frame, reached by f_back, binds a variable after the capture.
def capture_caller():
    return sys._getframe(1)


def middle():
    global fr_middle
    fr_middle = capture_caller()
    late = 'bound later'
    raise KeyError(late)


caught(middle)
r['a caller frame reached by f_back'] = names(fr_middle)


# Recursion: every level's frame keeps its own locals.
rec_frames = []


def rec(n):
    rec_frames.append(sys._getframe())
    mark = n * 10
    if n == 0:
        raise LookupError('bottom')
    rec(n - 1)


caught(lambda: rec(2))
r['recursion: each frame keeps its own'] = [
    [f.f_locals.get('mark') for f in rec_frames],
    [f.f_locals.get('n') for f in rec_frames]]


# A name deleted before the raise is gone from the frame afterwards.
def deleting():
    global fr_del
    fr_del = sys._getframe()
    a = 1
    b = 2
    del a
    raise RuntimeError


caught(deleting)
r['a name deleted before the raise'] = names(fr_del)


# Control: the frame caught its own exception and carried on, so it is still
# running when its locals are read, and reads them live.
def recovering():
    fr = sys._getframe()
    try:
        1 / 0
    except ZeroDivisionError:
        pass
    after = 3
    return names(fr)


r['control: a frame still running reads live'] = recovering()


# Control: the traceback's own frame for the activation says the same.
def tb_frame_of(f):
    try:
        f()
    except Exception as e:
        tb = e.__traceback__
        while tb.tb_next is not None:
            tb = tb.tb_next
        return tb.tb_frame


tb_frame = tb_frame_of(lambda: eggs(3, 4))
r['control: the traceback frame agrees'] = [
    names(tb_frame), names(fr_eggs) == names(tb_frame)]


# Raised two levels below the capture, caught two levels above it.
def deep_raise():
    raise IndexError('deep')


def deep_mid():
    deep_raise()


def deep_top():
    global fr_deep
    fr_deep = sys._getframe()
    first = 1
    deep_mid()


def deep_catch():
    try:
        deep_top()
    except IndexError:
        return 'caught'


r['raised below the frame, caught above it'] = [deep_catch(), names(fr_deep)]


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a caller frame reached by f_back': [('late', 'bound later')],
    'a local bound after the capture, then a raise': [[('p', 11), ('x', 11), ('y', 14)], ['x', 'y'], None, None, [('p', 11), ('x', 11), ('y', 14)], '(x=11, y=14)'],
    'a name deleted before the raise': [('b', 2)],
    'a view read before the raise': [(['a'],), [('a', 1), ('b', 2), ('seen', ['a'])], ['a', 'b', 'seen']],
    'control: a frame still running reads live': [('after', 3)],
    'control: the traceback frame agrees': [[('p', 3), ('x', 3), ('y', 4)], True],
    'raised below the frame, caught above it': ['caught', [('first', 1)]],
    'recursion: each frame keeps its own': [[20, 10, 0], [2, 1, 0]],
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

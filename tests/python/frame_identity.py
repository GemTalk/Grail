"""Fixture: a frame is the same object each time it is reached.

CPython keeps one frame object per activation, so sys._getframe() answers the
same object however often it is asked, f_back is the caller's own frame, and
sys._current_frames() hands out those same objects.  Grail rebuilds frames
from a stack capture on every walk, so each answer was a new object --
test_sys's test_current_frames and test_getframemodulename assert identity.
BaseException class >> ___canonicalFrameChain___:of: now hands out the object
an earlier walk gave the same activation.

Only what CPython and Grail agree on is here.  Where they do not -- two calls
of one function from one place, with no walk in between, share a frame in
Grail -- StackFrameIdentityTestCase pins it.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import inspect
import sys
import threading

r = {}


def asked_twice():
    return [sys._getframe() is sys._getframe(), inspect.currentframe() is sys._getframe()]


r['asked_twice_is_one_frame'] = asked_twice()


def f_back_is_the_callers_frame():
    me = sys._getframe()

    def inner():
        return sys._getframe()

    f = inner()
    return [f.f_back is me, sys._getframe(0).f_back is sys._getframe(1)]


r['f_back_is_the_callers_frame'] = f_back_is_the_callers_frame()


def current_frames_is_getframe():
    return sys._current_frames()[threading.get_ident()] is sys._getframe()


r['current_frames_hands_out_the_same_frame'] = current_frames_is_getframe()


def another_threads_frame():
    seen = []
    ready = threading.Event()
    leave = threading.Event()

    def g456():
        seen.append(sys._getframe())
        ready.set()
        leave.wait()

    t = threading.Thread(target=g456)
    t.start()
    ready.wait()
    try:
        f = sys._current_frames()[t.ident]
        while f is not None and f.f_code.co_name != 'g456':
            f = f.f_back
        return [f is not None, f is seen[0]]
    finally:
        leave.set()
        t.join()


r['another_threads_frame_is_its_own'] = another_threads_frame()


def own_frame():
    return sys._getframe()


def a_returned_call_is_not_the_next():
    # A walk that sees the stack shallower forgets what was deeper: the first
    # call has returned, so the second gets a frame of its own.
    first = own_frame()
    sys._getframe()
    second = own_frame()
    return [first is second, first.f_code is second.f_code]


r['a_returned_call_is_not_the_next'] = a_returned_call_is_not_the_next()


def a_traceback_frames_caller():
    def h():
        try:
            raise ValueError
        except ValueError:
            return sys.exc_info()[2].tb_frame.f_back is sys._getframe(1)
    return h()


r['a_traceback_frames_caller_is_its_frame'] = a_traceback_frames_caller()


def a_walk_reaches_every_frame_once():
    seen = []
    f = sys._getframe()
    i = 0
    while f is not None:
        seen.append(f is sys._getframe(i))
        f = f.f_back
        i += 1
    return all(seen)


r['a_walk_reaches_every_frame_once'] = a_walk_reaches_every_frame_once()

EXPECTED = {
    'asked_twice_is_one_frame': [True, True],
    'f_back_is_the_callers_frame': [True, True],
    'current_frames_hands_out_the_same_frame': True,
    'another_threads_frame_is_its_own': [True, True],
    'a_returned_call_is_not_the_next': [False, True],
    'a_traceback_frames_caller_is_its_frame': True,
    'a_walk_reaches_every_frame_once': True,
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-42s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)

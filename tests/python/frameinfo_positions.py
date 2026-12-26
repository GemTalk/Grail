"""inspect's frame records, with the source line and columns CPython gives.

* inspect.stack() and getouterframes() answered None for every record's
  code_context and index: Grail read no source for a live frame.  CPython
  reads the lines around the frame's line through linecache, as
  getframeinfo() always did here.
* Each record has ``positions``, a dis.Positions: PEP 657's line and column
  range of what the frame is doing -- the call it is making, or for a
  traceback entry the expression that raised.  Grail's were None, and
  dis.Positions did not exist.

A frame's position comes from the block that supplied its line when the call
is inside one -- a try body, a comprehension, a with body -- as the rows
below check, so the columns are those of the call and not of the statement
around it.

test_inspect's TestInterpreterStack.test_stack and test_trace.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import contextlib
import dis
import inspect
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def rec(fi):
    """The parts of a FrameInfo or Traceback record that do not depend on
    where this file is: line, function, source lines, index, positions."""
    pos = fi.positions
    return (fi.lineno, fi.function, fi.code_context, fi.index,
            None if pos is None else tuple(pos))


def mine(records, n):
    """The innermost n records that are frames of this file."""
    return [rec(fi) for fi in records if fi.filename == __file__][:n]


def leaf():
    return inspect.stack()


def leaf_context():
    return inspect.stack(context=3)


def caller():
    return leaf()


def in_try():
    try:
        return caller()
    except ZeroDivisionError:
        pass


def in_comprehension():
    return [caller() for _ in range(1)][0]


def in_with():
    with contextlib.nullcontext():
        return caller()


def in_loop():
    for _ in range(1):
        result = caller()
    return result


def multiline():
    return caller(
    )


def assigned():
    stack = leaf()
    return stack


class Holder:
    def method(self):
        return leaf()


def outer():
    def inner():
        return leaf()
    return inner()


def frames_from_callee():
    # The caller's frame, whose position is its call to this function in
    # both: a frame given to getouterframes() that is still running reports
    # where it is when the record is made, which Grail snapshots earlier.
    return inspect.getouterframes(sys._getframe(1), 1)


def uses_getouterframes():
    return frames_from_callee()


def divide(y):
    q = y / 0


def calls_divide():
    divide(
        1)


def trace_records():
    try:
        calls_divide()
    except ZeroDivisionError:
        return inspect.trace()


def traceback_info():
    try:
        divide(2)
    except ZeroDivisionError:
        tb = sys.exc_info()[2]
        return [rec(inspect.getframeinfo(t)) for t in (tb, tb.tb_next)]


r['dis.Positions: fields'] = outcome(lambda: dis.Positions._fields)
r['dis.Positions: defaults'] = outcome(lambda: tuple(dis.Positions()))
r['dis.Positions: repr'] = outcome(lambda: repr(dis.Positions(1, 2, 3, 4)))
r['dis.Positions: a tuple'] = outcome(lambda: isinstance(dis.Positions(), tuple))

r['stack: two calls'] = outcome(lambda: mine(caller(), 2))
r['stack: a record positions is a dis.Positions'] = outcome(
    lambda: [type(fi.positions).__name__ for fi in caller()[:2]])
r['stack: a record is a FrameInfo'] = outcome(lambda: type(caller()[0]).__name__)
r['stack: the call inside a try'] = outcome(lambda: mine(in_try(), 3))
r['stack: the call inside a comprehension'] = outcome(lambda: mine(in_comprehension(), 3))
r['stack: the call inside a with'] = outcome(lambda: mine(in_with(), 3))
r['stack: the call inside a for'] = outcome(lambda: mine(in_loop(), 3))
r['stack: a call over two lines'] = outcome(lambda: mine(multiline(), 3))
r['stack: a call in an assignment'] = outcome(lambda: mine(assigned(), 2))
r['stack: a method'] = outcome(lambda: mine(Holder().method(), 2))
r['stack: a nested function'] = outcome(lambda: mine(outer(), 3))
r['stack: three lines of context'] = outcome(lambda: mine(leaf_context(), 1))
r['getouterframes: the caller of the frame given'] = outcome(
    lambda: mine(uses_getouterframes(), 1))

r['trace: the raising expression and the calls'] = outcome(lambda: mine(trace_records(), 3))
r['trace: a record is a FrameInfo'] = outcome(lambda: type(trace_records()[0]).__name__)
r['getframeinfo of a traceback'] = outcome(traceback_info)


EXPECTED = {
    'dis.Positions: a tuple': True,
    'dis.Positions: defaults': (None, None, None, None),
    'dis.Positions: fields': ('lineno', 'end_lineno', 'col_offset', 'end_col_offset'),
    'dis.Positions: repr': 'Positions(lineno=1, end_lineno=2, col_offset=3, end_col_offset=4)',
    'getframeinfo of a traceback': [(136, 'traceback_info', ['        divide(2)\n'], 0, (136, 136, 8, 17)), (119, 'divide', ['    q = y / 0\n'], 0, (119, 119, 8, 13))],
    'getouterframes: the caller of the frame given': [(115, 'uses_getouterframes', ['    return frames_from_callee()\n'], 0, (115, 115, 11, 31))],
    'stack: a call in an assignment': [(53, 'leaf', ['    return inspect.stack()\n'], 0, (53, 53, 11, 26)), (92, 'assigned', ['    stack = leaf()\n'], 0, (92, 92, 12, 18))],
    'stack: a call over two lines': [(53, 'leaf', ['    return inspect.stack()\n'], 0, (53, 53, 11, 26)), (61, 'caller', ['    return leaf()\n'], 0, (61, 61, 11, 17)), (87, 'multiline', ['    return caller(\n'], 0, (87, 88, 11, 5))],
    'stack: a method': [(53, 'leaf', ['    return inspect.stack()\n'], 0, (53, 53, 11, 26)), (98, 'method', ['        return leaf()\n'], 0, (98, 98, 15, 21))],
    'stack: a nested function': [(53, 'leaf', ['    return inspect.stack()\n'], 0, (53, 53, 11, 26)), (103, 'inner', ['        return leaf()\n'], 0, (103, 103, 15, 21)), (104, 'outer', ['    return inner()\n'], 0, (104, 104, 11, 18))],
    'stack: a record is a FrameInfo': 'FrameInfo',
    'stack: a record positions is a dis.Positions': ['Positions', 'Positions'],
    'stack: the call inside a comprehension': [(53, 'leaf', ['    return inspect.stack()\n'], 0, (53, 53, 11, 26)), (61, 'caller', ['    return leaf()\n'], 0, (61, 61, 11, 17)), (72, 'in_comprehension', ['    return [caller() for _ in range(1)][0]\n'], 0, (72, 72, 12, 20))],
    'stack: the call inside a for': [(53, 'leaf', ['    return inspect.stack()\n'], 0, (53, 53, 11, 26)), (61, 'caller', ['    return leaf()\n'], 0, (61, 61, 11, 17)), (82, 'in_loop', ['        result = caller()\n'], 0, (82, 82, 17, 25))],
    'stack: the call inside a try': [(53, 'leaf', ['    return inspect.stack()\n'], 0, (53, 53, 11, 26)), (61, 'caller', ['    return leaf()\n'], 0, (61, 61, 11, 17)), (66, 'in_try', ['        return caller()\n'], 0, (66, 66, 15, 23))],
    'stack: the call inside a with': [(53, 'leaf', ['    return inspect.stack()\n'], 0, (53, 53, 11, 26)), (61, 'caller', ['    return leaf()\n'], 0, (61, 61, 11, 17)), (77, 'in_with', ['        return caller()\n'], 0, (77, 77, 15, 23))],
    'stack: three lines of context': [(57, 'leaf_context', ['def leaf_context():\n', '    return inspect.stack(context=3)\n', '\n'], 1, (57, 57, 11, 35))],
    'stack: two calls': [(53, 'leaf', ['    return inspect.stack()\n'], 0, (53, 53, 11, 26)), (61, 'caller', ['    return leaf()\n'], 0, (61, 61, 11, 17))],
    'trace: a record is a FrameInfo': 'FrameInfo',
    'trace: the raising expression and the calls': [(129, 'trace_records', ['        calls_divide()\n'], 0, (129, 129, 8, 22)), (123, 'calls_divide', ['    divide(\n'], 0, (123, 124, 4, 10)), (119, 'divide', ['    q = y / 0\n'], 0, (119, 119, 8, 13))],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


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

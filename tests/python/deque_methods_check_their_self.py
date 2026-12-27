"""A deque method handed a self that is no deque raises CPython's TypeError.

CPython's deque methods are C method descriptors, which check their first
argument before they run: ``deque.append(thing, thing)`` raises ``descriptor
'append' for 'collections.deque' objects doesn't apply to a 'Thing' object''.
test_descr's test_specialized_method_calls_check_types calls it twenty times
in a loop.  Grail's deque is Python code, whose functions take any self, so
the call read a slot of the Thing and raised AttributeError instead.

The checks hand each mutator a plain object and an int, catch the error the
way the CPython test does, check that no AttributeError shows in the
traceback, and check that a deque and a deque subclass still run through the
class and that a real deque's mutators still answer as they did.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import traceback
from collections import deque

EXPECTED = {
    'append': "TypeError: descriptor 'append' for 'collections.deque' objects doesn't apply to a 'Thing' object",
    'appendleft': "TypeError: descriptor 'appendleft' for 'collections.deque' objects doesn't apply to a 'Thing' object",
    'pop': "TypeError: descriptor 'pop' for 'collections.deque' objects doesn't apply to a 'Thing' object",
    'popleft': "TypeError: descriptor 'popleft' for 'collections.deque' objects doesn't apply to a 'Thing' object",
    'extend': "TypeError: descriptor 'extend' for 'collections.deque' objects doesn't apply to a 'Thing' object",
    'extendleft': "TypeError: descriptor 'extendleft' for 'collections.deque' objects doesn't apply to a 'Thing' object",
    'clear': "TypeError: descriptor 'clear' for 'collections.deque' objects doesn't apply to a 'Thing' object",
    'append_to_an_int': "TypeError: descriptor 'append' for 'collections.deque' objects doesn't apply to a 'int' object",
    'twenty_times_as_test_descr_does': 20,
    'caught_by_except_exception': True,
    'no_attributeerror_in_the_traceback': (False, None),
    'a_deque_through_the_class': [0, 1, 2],
    'a_subclass_instance_through_the_class': ('D', [9, 1]),
    'mutators_still_work': ([0, 1, 2, 3, 4, 5], 5, 0, [1, 2, 3, 4], []),
    'empty_pop_still_raises': ['IndexError: pop from an empty deque', 'IndexError: pop from an empty deque'],
    'maxlen_still_drops': ([3, 4, 5], [2, 3, 4]),
    'extend_itself_still_doubles': ([1, 2, 1, 2], [2, 1, 1, 2]),
}


class Thing:
    pass


class D(deque):
    pass


def _outcome(call):
    try:
        call()
        return 'no error'
    except Exception as exc:
        return '%s: %s' % (type(exc).__name__, exc)


def _twenty():
    n = 0
    thing = Thing()
    for i in range(20):
        try:
            deque.append(thing, thing)
        except TypeError:
            n += 1
    return n


def _caught():
    try:
        deque.pop(Thing())
    except Exception:
        return True
    return False


def _traceback_text():
    # What a reader sees.  Not ``exc.__context__'': Grail's TypeError is
    # raised from the handler of the slot read that failed, so it carries
    # that AttributeError as its context -- suppressed, as ``raise ... from
    # None'' does, so the traceback does not print it.
    try:
        deque.append(Thing(), 1)
    except TypeError as exc:
        text = ''.join(traceback.format_exception(exc))
        return ('AttributeError' in text, exc.__cause__)


def _through_the_class():
    d = deque()
    for i in range(3):
        deque.append(d, i)
    return list(d)


def _subclass():
    d = D([9])
    deque.append(d, 1)
    return (type(d).__name__, list(d))


def _mutators():
    d = deque()
    d.extend([1, 2, 3])
    d.appendleft(0)
    d.append(4)
    d.extend([5])
    full = list(d)
    last = d.pop()
    first = d.popleft()
    middle = list(d)
    d.clear()
    return (full, last, first, middle, list(d))


def _empty_pop():
    return [_outcome(lambda: deque().pop()), _outcome(lambda: deque().popleft())]


def _maxlen():
    d = deque([1, 2, 3], maxlen=3)
    d.append(4)
    d.append(5)
    e = deque([3, 4, 5], maxlen=3)
    e.appendleft(2)
    return (list(d), list(e))


def _extend_itself():
    d = deque([1, 2])
    d.extend(d)
    e = deque([1, 2])
    e.extendleft(e)
    return (list(d), list(e))


CHECKS = [
    ('append', lambda: _outcome(lambda: deque.append(Thing(), 1))),
    ('appendleft', lambda: _outcome(lambda: deque.appendleft(Thing(), 1))),
    ('pop', lambda: _outcome(lambda: deque.pop(Thing()))),
    ('popleft', lambda: _outcome(lambda: deque.popleft(Thing()))),
    ('extend', lambda: _outcome(lambda: deque.extend(Thing(), [1]))),
    ('extendleft', lambda: _outcome(lambda: deque.extendleft(Thing(), [1]))),
    ('clear', lambda: _outcome(lambda: deque.clear(Thing()))),
    ('append_to_an_int', lambda: _outcome(lambda: deque.append(1, 2))),
    ('twenty_times_as_test_descr_does', _twenty),
    ('caught_by_except_exception', _caught),
    ('no_attributeerror_in_the_traceback', _traceback_text),
    ('a_deque_through_the_class', _through_the_class),
    ('a_subclass_instance_through_the_class', _subclass),
    ('mutators_still_work', _mutators),
    ('empty_pop_still_raises', _empty_pop),
    ('maxlen_still_drops', _maxlen),
    ('extend_itself_still_doubles', _extend_itself),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = check()
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

"""An exception inside a comprehension is blamed on what raised it.

CPython runs a list, set or dict comprehension inline in its function
(PEP 709), so a failing body, condition or inner iterable gets its own
position in the function's frame, and a function the body calls gets a
frame of its own.  Only the iterator protocol -- getting the iterator and
each step -- is blamed on the clause's iterable, and an unpacking target on
the target.  Grail pushed a frame at the FIRST iterable for every exception
that left a comprehension: the body, a condition and every inner iterable
were blamed on it, the frames of functions the body called were lost, and a
nested comprehension's function had two frames (#3161).

Each result is the frames below the caller's, as (function, first line,
last line, start column, end column), the lines counted from the case's
``def``.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import traceback


class BadIter:
    def __iter__(self):
        raise ValueError('iter')


class BadNext:
    def __iter__(self):
        return self

    def __next__(self):
        raise ValueError('next')


def frames(fn):
    try:
        fn()
    except Exception as e:
        first = fn.__code__.co_firstlineno
        return [(f.name, f.lineno - first, f.end_lineno - first, f.colno, f.end_colno)
                for f in traceback.extract_tb(e.__traceback__)[1:]]
    return 'no exception'


def rendered(fn):
    try:
        fn()
    except Exception as e:
        return traceback.format_tb(e.__traceback__)[-1].splitlines()[1:]
    return 'no exception'


def not_iterable():
    return [x for x in 5]


def iter_raises():
    return [x for x in BadIter()]


def next_raises():
    return [x for x in BadNext()]


def inner_not_iterable():
    return [y for x in [1] for y in x]


def inner_next_raises():
    return [y for x in [1] for y in BadNext()]


def body():
    return [1 / x for x in [0]]


def condition():
    return [x for x in [1] if 1 / 0]


def set_comprehension():
    return {1 / x for x in [0]}


def dict_comprehension_value():
    return {x: 1 / x for x in [0]}


def dict_comprehension_key():
    return {1 / x: x for x in [0]}


def unpacking_target():
    return [a for a, b in [1]]


def too_many_values():
    return [a for a, b in [(1, 2, 3)]]


def too_few_values():
    return [(a, b) for a, b in [(1,)]]


def nested():
    return [[1 / y for y in [0]] for x in [1]]


def across_lines():
    return [
        1 / x
        for x in [0]
    ]


def call_in_body():
    def f(x):
        return 1 / x
    return [f(x) for x in [0]]


def caught_where_it_is_raised():
    try:
        return [x for x in BadIter()]
    except ValueError as e:
        return e


def caught_in_a_nested_def():
    def g():
        try:
            return [x for x in BadIter()]
        except ValueError as e:
            return e
    return g()


def caught(fn):
    """The frames of the exception fn caught and returned, as frames()
    reports them, the lines counted from fn's def.  The function that catches
    is the traceback's first frame, and Grail builds that frame differently
    from one the exception merely passed through: in a nested def, the text arm
    took the whole statement's span (#3161)."""
    first = fn.__code__.co_firstlineno
    e = fn()
    return [(f.name, f.lineno - first, f.end_lineno - first, f.colno, f.end_colno)
            for f in traceback.extract_tb(e.__traceback__)]


CASES = [
    not_iterable,
    iter_raises,
    next_raises,
    inner_not_iterable,
    inner_next_raises,
    body,
    condition,
    set_comprehension,
    dict_comprehension_value,
    dict_comprehension_key,
    unpacking_target,
    too_many_values,
    too_few_values,
    nested,
    across_lines,
    call_in_body,
]

# A generator expression's body runs in a frame of its own, which is #2394
# (its name) and #3171 (its columns).

RESULTS = {fn.__name__: frames(fn) for fn in CASES}

# What the reader sees: the division underlined, not the iterable.
RESULTS['body, rendered'] = rendered(body)

RESULTS['caught where it is raised'] = caught(caught_where_it_is_raised)
RESULTS['caught in a nested def'] = caught(caught_in_a_nested_def)


EXPECTED = {
    'not_iterable': [('not_iterable', 1, 1, 23, 24)],
    'iter_raises': [('iter_raises', 1, 1, 23, 32), ('__iter__', -33, -33, 8, 32)],
    'next_raises': [('next_raises', 1, 1, 23, 32), ('__next__', -29, -29, 8, 32)],
    'inner_not_iterable': [('inner_not_iterable', 1, 1, 36, 37)],
    'inner_next_raises': [('inner_next_raises', 1, 1, 36, 45), ('__next__', -37, -37, 8, 32)],
    'body': [('body', 1, 1, 12, 17)],
    'condition': [('condition', 1, 1, 30, 35)],
    'set_comprehension': [('set_comprehension', 1, 1, 12, 17)],
    'dict_comprehension_value': [('dict_comprehension_value', 1, 1, 15, 20)],
    'dict_comprehension_key': [('dict_comprehension_key', 1, 1, 12, 17)],
    'unpacking_target': [('unpacking_target', 1, 1, 18, 22)],
    'too_many_values': [('too_many_values', 1, 1, 18, 22)],
    'too_few_values': [('too_few_values', 1, 1, 23, 27)],
    'nested': [('nested', 1, 1, 13, 18)],
    'across_lines': [('across_lines', 2, 2, 8, 13)],
    'call_in_body': [('call_in_body', 3, 3, 12, 16), ('f', 2, 2, 15, 20)],
    'body, rendered': ['    return [1 / x for x in [0]]', '            ~~^~~'],
    'caught where it is raised': [('caught_where_it_is_raised', 2, 2, 27, 36), ('__iter__', -98, -98, 8, 32)],
    'caught in a nested def': [('g', 3, 3, 31, 40), ('__iter__', -105, -105, 8, 32)],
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

"""A tuple nested in a for or comprehension target is unpacked as the outer one is.

``for (a, b), c in rows`` runs CPython's UNPACK_SEQUENCE at each level, as an
assignment with the same target does.  So a nested value with too many values
raises ``ValueError: too many values to unpack``, one with too few raises
``not enough values to unpack``, and one that is iterable but not
subscriptable, as an iterator, is unpacked through its iterator.

Grail checked only the outer level of a for statement's or a comprehension's
target, on both codegen arms.  A nested tuple's elements were read off the
outer subscript by index: too many values were silently dropped, too few
raised IndexError, and an iterator raised TypeError (#3277).  An assignment
was right, and is here as the control.

The nested level now has a holder of its own, as an assignment's does, so the
cases below also cover the places a loop target can be stored from inside it:
a module-level and a class-body loop, ``global`` and ``nonlocal`` names, a
generator, ``async for``, and subscript and attribute leaves.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def outcome(fn):
    try:
        return 'ok: ' + repr(fn())
    except Exception as e:            # noqa: BLE001 - the message IS the check
        return type(e).__name__ + ': ' + str(e)


class Pair:
    """Iterable, not subscriptable: unpacking goes through its iterator."""

    def __init__(self, *values):
        self.values = values

    def __iter__(self):
        return iter(self.values)


class Box:
    pass


class AIter:
    def __init__(self, items):
        self.items = list(items)

    def __aiter__(self):
        return self

    async def __anext__(self):
        if not self.items:
            raise StopAsyncIteration
        return self.items.pop(0)


def run(coro):
    try:
        coro.send(None)
    except StopIteration as e:
        return e.value
    raise RuntimeError('the coroutine suspended')


# -- a for statement ---------------------------------------------------------

def for_rows(rows):
    for (a, b), c in rows:
        pass
    return a, b, c


def for_collect(rows):
    out = []
    for (a, b), c in rows:
        out.append((a, b, c))
    return out


def for_error_keeps_previous():
    try:
        for (a, b), c in [((1, 2), 3), ((4, 5, 6), 7)]:
            pass
    except ValueError:
        return a, b, c


def for_earlier_element_stored_first():
    try:
        for c, (a, b) in [(3, (1, 2)), (7, (4, 5, 6))]:
            pass
    except ValueError:
        return a, b, c


def for_two_levels(rows):
    for ((a, b), c), d in rows:
        pass
    return a, b, c, d


def for_siblings(rows):
    for (a, b), (c, d) in rows:
        pass
    return a, b, c, d


def for_list_target(rows):
    for [a, b], c in rows:
        pass
    return a, b, c


def for_star_inside(rows):
    for (a, *b), c in rows:
        pass
    return a, b, c


def for_nested_inside_star(rows):
    for a, *(b, c) in rows:
        pass
    return a, b, c


def for_enumerate_items():
    out = []
    for i, (k, v) in enumerate({'a': 1, 'b': 2}.items()):
        out.append((i, k, v))
    return out


def for_store_leaves():
    d = {}
    o = Box()
    for (d['x'], o.y), c in [((1, 2), 3)]:
        pass
    return d, o.y, c


def for_global():
    global ga, gb
    for (ga, gb), gc in [((5, 6), 7)]:
        pass
    return ga, gb, gc


def for_nonlocal():
    a = b = None

    def inner():
        nonlocal a, b
        for (a, b), c in [((8, 9), 10)]:
            pass
    inner()
    return a, b


def for_in_generator():
    for (a, b), c in [((1, 2), 3), ((4, 5), 6)]:
        yield a + b + c


async def async_for(rows):
    async for (a, b), c in AIter(rows):
        pass
    return a, b, c


try:
    for (ma, mb), mc in [((1, 2), 3)]:
        pass
    MODULE_EXACT = (ma, mb, mc)
except Exception as e:                # noqa: BLE001
    MODULE_EXACT = type(e).__name__ + ': ' + str(e)

try:
    for (ma, mb), mc in [((1, 2, 3), 4)]:
        pass
    MODULE_TOO_MANY = (ma, mb, mc)
except Exception as e:                # noqa: BLE001
    MODULE_TOO_MANY = type(e).__name__ + ': ' + str(e)


class ClassBody:
    for (ca, cb), cc in [((1, 2), 3)]:
        pass


def class_body():
    return ClassBody.ca, ClassBody.cb, ClassBody.cc


# -- comprehensions ----------------------------------------------------------

def comp_store_leaves():
    d = {}
    return [(d, e) for (d['x'], e), f in [((1, 2), 3)]]


async def async_comp(rows):
    return [(a, b, c) async for (a, b), c in AIter(rows)]


def assign():
    (a, b), c = (1, 2, 3), 4
    return a, b, c


CASES = {
    # A for statement.
    'for, nested too many': lambda: for_rows([((1, 2, 3), 4)]),
    'for, nested too few': lambda: for_rows([((1,), 4)]),
    'for, nested exact': lambda: for_rows([((1, 2), 3)]),
    'for, a nested iterator': lambda: for_rows([(iter([1, 2]), 3)]),
    'for, a nested iterator, too many': lambda: for_rows([(iter([1, 2, 3]), 4)]),
    'for, a nested iterable': lambda: for_rows([(Pair(1, 2), 3)]),
    'for, a nested iterable, too few': lambda: for_rows([(Pair(1), 3)]),
    'for, a nested value that is not iterable': lambda: for_rows([(1, 2)]),
    'for, a nested string': lambda: for_rows([('ab', 3)]),
    'for, a nested string, too many': lambda: for_rows([('abc', 3)]),
    'for, a nested dict unpacks its keys': lambda: for_rows([({'x': 1, 'y': 2}, 3)]),
    'for, the outer level still checked': lambda: for_rows([((1, 2), 3, 4)]),
    'for, every item': lambda: for_collect([((1, 2), 3), ((4, 5), 6)]),
    'for, a later item too many': lambda: for_collect([((1, 2), 3), ((4, 5, 6), 7)]),
    'for, an error keeps the previous item bound': for_error_keeps_previous,
    'for, an element before the nested one is stored first': for_earlier_element_stored_first,
    'for, two levels': lambda: for_two_levels([(((1, 2), 3), 4)]),
    'for, two levels, the inner too many': lambda: for_two_levels([(((1, 2, 9), 3), 4)]),
    'for, two levels, the middle too few': lambda: for_two_levels([(((1, 2),), 4)]),
    'for, siblings': lambda: for_siblings([((1, 2), (3, 4))]),
    'for, siblings, the second too few': lambda: for_siblings([((1, 2), (3,))]),
    'for, a nested list target': lambda: for_list_target([(iter('xy'), 1)]),
    'for, a star inside the nested tuple': lambda: for_star_inside([((1, 2, 3), 4)]),
    'for, a star inside the nested tuple, too few': lambda: for_star_inside([((), 4)]),
    'for, a nested tuple inside a star': lambda: for_nested_inside_star([(1, 2, 3)]),
    'for, a nested tuple inside a star, too many': lambda: for_nested_inside_star([(1, 2, 3, 4)]),
    'for, enumerate over items': for_enumerate_items,
    'for, subscript and attribute leaves': for_store_leaves,
    'for, global names': for_global,
    'for, nonlocal names': for_nonlocal,
    'for, in a generator': lambda: list(for_in_generator()),
    'async for, nested too many': lambda: run(async_for([((1, 2, 3), 4)])),
    'async for, a nested iterator': lambda: run(async_for([(iter([1, 2]), 3)])),
    'for, at module level': lambda: MODULE_EXACT,
    'for, at module level, too many': lambda: MODULE_TOO_MANY,
    'for, in a class body': class_body,
    # Comprehensions.
    'list, nested too many': lambda: [a for (a, b), c in [((1, 2, 3), 4)]],
    'list, nested too few': lambda: [a for (a, b), c in [((1,), 4)]],
    'list, a nested iterator': lambda: [(a, b) for (a, b), c in [(iter([1, 2]), 4)]],
    'list, a nested iterable': lambda: [(a, b, c) for (a, b), c in [(Pair(1, 2), 3)]],
    'list, a nested value that is not iterable': lambda: [a for (a, b), c in [(1, 2)]],
    'list, every item': lambda: [(a, b, c) for (a, b), c in [((1, 2), 3), ((4, 5), 6)]],
    'set, nested too many': lambda: {a for (a, b), c in [((1, 2, 3), 4)]},
    'dict, nested too few': lambda: {a: b for (a, b), c in [((1,), 4)]},
    'generator, nested too many': lambda: list(a for (a, b), c in [((1, 2, 3), 4)]),
    'generator, a nested iterator': lambda: list((a, b) for (a, b), c in [(iter([1, 2]), 4)]),
    'list, two levels, the inner too many': lambda: [a for ((a, b), c), d in [(((1, 2, 9), 3), 4)]],
    'list, two levels': lambda: [(a, b, c, d) for ((a, b), c), d in [(((1, 2), 3), 4)]],
    'list, siblings, the second too few': lambda: [a for (a, b), (c, d) in [((1, 2), (3,))]],
    'list, a nested list target': lambda: [(a, b) for [a, b], c in [(iter('xy'), 1)]],
    'list, a star inside the nested tuple': lambda: [(a, b, c) for (a, *b), c in [((1, 2, 3), 4)]],
    'list, a nested tuple inside a star': lambda: [(a, b, c) for a, *(b, c) in [(1, 2, 3)]],
    'list, a nested tuple inside a star, too few': lambda: [a for a, *(b, c) in [(1, 2)]],
    'list, nested in a second clause': lambda: [b for x in [1] for (a, b), c in [((1, 2, 3), 4)]],
    'list, a subscript leaf': comp_store_leaves,
    'async comprehension, nested too few': lambda: run(async_comp([((1,), 4)])),
    'async comprehension, a nested iterator': lambda: run(async_comp([(iter([1, 2]), 3)])),
    # The control.
    'an assignment': assign,
}


RESULTS = {name: outcome(fn) for name, fn in CASES.items()}


EXPECTED = {
    'for, nested too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'for, nested too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'for, nested exact': 'ok: (1, 2, 3)',
    'for, a nested iterator': 'ok: (1, 2, 3)',
    'for, a nested iterator, too many': 'ValueError: too many values to unpack (expected 2)',
    'for, a nested iterable': 'ok: (1, 2, 3)',
    'for, a nested iterable, too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'for, a nested value that is not iterable': 'TypeError: cannot unpack non-iterable int object',
    'for, a nested string': "ok: ('a', 'b', 3)",
    'for, a nested string, too many': 'ValueError: too many values to unpack (expected 2)',
    'for, a nested dict unpacks its keys': "ok: ('x', 'y', 3)",
    'for, the outer level still checked': 'ValueError: too many values to unpack (expected 2, got 3)',
    'for, every item': 'ok: [(1, 2, 3), (4, 5, 6)]',
    'for, a later item too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'for, an error keeps the previous item bound': 'ok: (1, 2, 3)',
    'for, an element before the nested one is stored first': 'ok: (1, 2, 7)',
    'for, two levels': 'ok: (1, 2, 3, 4)',
    'for, two levels, the inner too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'for, two levels, the middle too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'for, siblings': 'ok: (1, 2, 3, 4)',
    'for, siblings, the second too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'for, a nested list target': "ok: ('x', 'y', 1)",
    'for, a star inside the nested tuple': 'ok: (1, [2, 3], 4)',
    'for, a star inside the nested tuple, too few': 'ValueError: not enough values to unpack (expected at least 1, got 0)',
    'for, a nested tuple inside a star': 'ok: (1, 2, 3)',
    'for, a nested tuple inside a star, too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'for, enumerate over items': "ok: [(0, 'a', 1), (1, 'b', 2)]",
    'for, subscript and attribute leaves': "ok: ({'x': 1}, 2, 3)",
    'for, global names': 'ok: (5, 6, 7)',
    'for, nonlocal names': 'ok: (8, 9)',
    'for, in a generator': 'ok: [6, 15]',
    'async for, nested too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'async for, a nested iterator': 'ok: (1, 2, 3)',
    'for, at module level': 'ok: (1, 2, 3)',
    'for, at module level, too many': "ok: 'ValueError: too many values to unpack (expected 2, got 3)'",
    'for, in a class body': 'ok: (1, 2, 3)',
    'list, nested too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'list, nested too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'list, a nested iterator': 'ok: [(1, 2)]',
    'list, a nested iterable': 'ok: [(1, 2, 3)]',
    'list, a nested value that is not iterable': 'TypeError: cannot unpack non-iterable int object',
    'list, every item': 'ok: [(1, 2, 3), (4, 5, 6)]',
    'set, nested too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'dict, nested too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'generator, nested too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'generator, a nested iterator': 'ok: [(1, 2)]',
    'list, two levels, the inner too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'list, two levels': 'ok: [(1, 2, 3, 4)]',
    'list, siblings, the second too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'list, a nested list target': "ok: [('x', 'y')]",
    'list, a star inside the nested tuple': 'ok: [(1, [2, 3], 4)]',
    'list, a nested tuple inside a star': 'ok: [(1, 2, 3)]',
    'list, a nested tuple inside a star, too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'list, nested in a second clause': 'ValueError: too many values to unpack (expected 2, got 3)',
    'list, a subscript leaf': "ok: [({'x': 1}, 2)]",
    'async comprehension, nested too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'async comprehension, a nested iterator': 'ok: [(1, 2, 3)]',
    'an assignment': 'ValueError: too many values to unpack (expected 2, got 3)',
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

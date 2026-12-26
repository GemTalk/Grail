"""A comprehension's unpacking target checks how many values it got.

``[a for a, b in rows]`` unpacks each item as an assignment does, so an item
with too many values raises ``ValueError: too many values to unpack (expected
2, got 3)`` and one with too few raises ``not enough values to unpack``.
Grail's comprehension read each element by index with no count check, on both
codegen arms: it dropped the extra values and ran off the end of a short item
with IndexError (#3170).  A ``for`` statement with the same target was right,
because it runs the assignment's check first (ForAst >> ___unpackCheckArgs___).

A tuple nested inside the target is checked at its outer level only, as in a
``for`` statement: ``[a for (a, b), c in [((1, 2, 3), 4)]]`` still gives
``[1]``.  That is #3277, shared with the statement, so it is not checked here.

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


def for_statement():
    for a, b in [(1, 2, 3)]:
        pass
    return a


CASES = {
    'list, too many': lambda: [a for a, b in [(1, 2, 3)]],
    'list, too few': lambda: [(a, b) for a, b in [(1,)]],
    'list, exact': lambda: [(a, b) for a, b in [(1, 2), (3, 4)]],
    'set, too many': lambda: {a for a, b in [(1, 2, 3)]},
    'dict, too many': lambda: {a: b for a, b in [(1, 2, 3)]},
    'generator, too many': lambda: list(a for a, b in [(1, 2, 3)]),
    'generator, too few': lambda: list((a, b) for a, b in [(1,)]),
    'a later item too many': lambda: [a for a, b in [(1, 2), (3, 4, 5)]],
    'a list target, too many': lambda: [a for [a, b] in [(1, 2, 3)]],
    'starred, too few': lambda: [a for a, *b, c in [(1,)]],
    'starred, empty': lambda: [b for *b, c in [()]],
    'starred, exact minimum': lambda: [(a, b, c) for a, *b, c in [(1, 2)]],
    'nested, outer too many': lambda: [a for (a, b), c in [((1, 2), 3, 4)]],
    'second clause, too many': lambda: [b for x in [1] for a, b in [(1, 2, 3)]],
    'an item that is not iterable': lambda: [a for a, b in [1]],
    'a string item, too many': lambda: [a for a, b in ['abc']],
    'a string item, exact': lambda: [a + b for a, b in ['ab']],
    'a dict item unpacks its keys': lambda: [(a, b) for a, b in [{'x': 1, 'y': 2}]],
    'an iterable item, too many': lambda: [a for a, b in [Pair(1, 2, 3)]],
    'an iterable item, exact': lambda: [(a, b) for a, b in [Pair(1, 2)]],
    'an iterator item, too few': lambda: [a for a, b in [iter([1])]],
    'a for statement agrees': for_statement,
}


RESULTS = {name: outcome(fn) for name, fn in CASES.items()}


EXPECTED = {
    'list, too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'list, too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'list, exact': 'ok: [(1, 2), (3, 4)]',
    'set, too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'dict, too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'generator, too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'generator, too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'a later item too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'a list target, too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'starred, too few': 'ValueError: not enough values to unpack (expected at least 2, got 1)',
    'starred, empty': 'ValueError: not enough values to unpack (expected at least 1, got 0)',
    'starred, exact minimum': 'ok: [(1, [], 2)]',
    'nested, outer too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'second clause, too many': 'ValueError: too many values to unpack (expected 2, got 3)',
    'an item that is not iterable': 'TypeError: cannot unpack non-iterable int object',
    'a string item, too many': 'ValueError: too many values to unpack (expected 2)',
    'a string item, exact': "ok: ['ab']",
    'a dict item unpacks its keys': "ok: [('x', 'y')]",
    'an iterable item, too many': 'ValueError: too many values to unpack (expected 2)',
    'an iterable item, exact': 'ok: [(1, 2)]',
    'an iterator item, too few': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'a for statement agrees': 'ValueError: too many values to unpack (expected 2, got 3)',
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

"""A runaway recursion that makes a C call at each level (#3645).

Python's ``re`` is a C extension, here as in CPython.  When the stack ran out
inside one of its calls, in a callback that makes a tuple or a slice of a
string, the except clause ran with the C frames still in place.  RecursionError
was caught, but the session ended on the way out of the clause, or every later
switch to a generator failed.  So did a C call that a finally, an except clause
or an __exit__ made while the stack was still full.

Each row runs away from ALIGNMENTS different depths, because it takes the right
one to overflow inside the C call.  Then it uses a generator and the same C
function again.

Every expected value is CPython 3.14's.
"""

import re

P = re.compile(r'(a+)(b?)')
M = P.match('aab')
ALIGNMENTS = 25


def groups(n):
    M.groups()
    return groups(n + 1)


def group(n):
    M.group(1)
    return group(n + 1)


def span(n):
    M.span()
    return span(n + 1)


def subscript(n):
    M[2]
    return subscript(n + 1)


def match(n):
    P.match('xaab', 1)
    return match(n + 1)


def no_match(n):
    P.search('ccc')
    return no_match(n + 1)


def findall(n):
    P.findall('aab ab')
    return findall(n + 1)


def finditer(n):
    for m in P.finditer('aab ab'):
        m.end()
    return finditer(n + 1)


def split(n):
    P.split('caabc')
    return split(n + 1)


def sub(n):
    P.sub(r'<\1>', 'aab')
    return sub(n + 1)


def through_the_callback(n):
    return P.sub(lambda m: through_the_callback(n + 1), 'ab')


def callback_uses_the_match(n):
    return P.sub(lambda m: m.group(1) + callback_uses_the_match(n + 1), 'ab')


def in_a_try(n):
    try:
        return M.groups() and in_a_try(n + 1)
    finally:
        M.group()


def in_an_except(n):
    try:
        return in_an_except(n + 1)
    except RecursionError:
        M.group()
        raise


def in_an_exit(n):
    with Uses():
        return in_an_exit(n + 1)


class Uses:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        M.groups()


USES = {
    groups: (lambda: M.groups(), ('aa', 'b')),
    group: (lambda: M.group(1), 'aa'),
    span: (lambda: M.span(), (0, 3)),
    subscript: (lambda: M[2], 'b'),
    match: (lambda: P.match('xaab', 1).span(), (1, 4)),
    no_match: (lambda: P.search('ccc'), None),
    findall: (lambda: P.findall('aab ab'), [('aa', 'b'), ('a', 'b')]),
    finditer: (lambda: [m.end() for m in P.finditer('aab ab')], [3, 6]),
    split: (lambda: P.split('caabc'), ['c', 'aa', 'b', 'c']),
    sub: (lambda: P.sub(r'<\1>', 'aab'), '<aa>'),
    through_the_callback: (lambda: P.sub(lambda m: m[1], 'aab'), 'aa'),
    callback_uses_the_match: (lambda: P.sub(lambda m: m[2], 'aab'), 'b'),
    in_a_try: (lambda: M.group(), 'aab'),
    in_an_except: (lambda: M.group(), 'aab'),
    in_an_exit: (lambda: M.groups(), ('aa', 'b')),
}


def down(k, f, levels):
    levels[0] += 1
    return f(0) if k == 0 else down(k - 1, f, levels)


def limit():
    """How many plain calls fit."""
    levels = [0]
    try:
        down(-1, None, levels)
    except RecursionError:
        pass
    return levels[0]


def numbers():
    yield 1
    yield 2


def alignments(f):
    """How many of the runaways, each from one call deeper, are caught."""
    caught = 0
    for k in range(ALIGNMENTS):
        try:
            down(k, f, [0])
        except RecursionError:
            caught += 1
    return caught


def runaway(f):
    """How many alignments raised RecursionError, and what works after them.

    They start, and are caught, with room for a few hundred calls: a raise costs
    Grail time in proportion to the frames it goes through."""
    caught = down(NEAR, lambda n: alignments(f), [0])
    return caught, list(numbers()), USES[f][0]()


NEAR = max(limit() - 300, 0)
RESULTS = {}
for _f, (_use, _after) in USES.items():
    try:
        _got = runaway(_f)
    except BaseException as e:
        _got = type(e).__name__ + ': ' + str(e)
    _want = (ALIGNMENTS, [1, 2], _after)
    RESULTS[_f.__name__] = (_got == _want) or (
        'got: ' + ascii(_got)[:300] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)

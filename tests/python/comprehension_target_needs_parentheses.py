"""Fixture: a list or set whose items are followed by a comprehension's clauses.

``[b, for x in y]`` and ``[b, c for x in y]`` need parentheses around the
target.  CPython says so once the clauses parse, over the items, or over a
single item and its comma.  Grail gave the hint for two items or more, whether
or not the clauses parsed, and plain invalid syntax for one item and a comma.
"""

r = {}

SOURCES = [
    '[b, for x in y]',
    '{b, for x in y}',
    '[*b, for x in y]',
    '{*b, for x in y}',
    '[(b, c), for x in y]',
    '[b := 1, for x in y]',
    '[b if c else d, for x in y]',
    '[b, async for x in y]',
    '[b, for x in y if z]',
    '[b, for x in y for z in x]',
    'x = [b, for x in y]\n',
    'if {b, for x in y}: pass\n',
    '[b,\n for x in y]',
    '[[b, for x in y], c]',
    '[a, b for x in y]',
    '{a, b for x in y}',
    '[a, b, for x in y]',
    '[a, b, c, for x in y]',
    '{a, *b, for x in y}',
    '[b, for x in y c]',
    '[b, for x in y, c]',
    '[b, for x in y',
    '[b, for]',
    '{b, for x in}',
    '[b, for x in: 1]',
    '[a, b for]',
    '{a, b for x in}',
    '[a, b for x in: 1]',
    '[b, async]',
    '[b, async x]',
    '[b, , for x in y]',
    'z{1: [b, c for',
    'if z{1: [b, for\n',
    'z{1: [b for',
    '[b, for x]',
    '{b, for x y}',
    '[a, b for x]',
    '[b, for 1 in y]',
    '[a, b for f() in y]',
    '[b, for x in (c d)]',
    '(b, for x in y)',
    '(a, b for x in y)',
    '{b: 1, for x in y}',
    '[b, c]',
    '[b,]',
    '{b,}',
    '[b for x in y]',
    '[(b,) for x in y]',
    '{(b, c) for x in y}',
]


def error(source):
    try:
        compile(source, '<s>', 'exec')
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)
    return 'compiles'


for source in SOURCES:
    r[source] = error(source)

HINT = 'did you forget parentheses around the comprehension target?'
NO_IN = "'in' expected after for-loop variables"
PLAIN = 'invalid syntax'

# CPython 3.14's answers.
EXPECTED = {
    '[b, for x in y]': (HINT, 1, 2, 1, 4),
    '{b, for x in y}': (HINT, 1, 2, 1, 4),
    '[*b, for x in y]': (HINT, 1, 2, 1, 5),
    '{*b, for x in y}': (HINT, 1, 2, 1, 5),
    '[(b, c), for x in y]': (HINT, 1, 2, 1, 9),
    '[b := 1, for x in y]': (HINT, 1, 2, 1, 9),
    '[b if c else d, for x in y]': (HINT, 1, 2, 1, 16),
    '[b, async for x in y]': (HINT, 1, 2, 1, 4),
    '[b, for x in y if z]': (HINT, 1, 2, 1, 4),
    '[b, for x in y for z in x]': (HINT, 1, 2, 1, 4),
    'x = [b, for x in y]\n': (HINT, 1, 6, 1, 8),
    'if {b, for x in y}: pass\n': (HINT, 1, 5, 1, 7),
    '[b,\n for x in y]': (HINT, 1, 2, 1, 4),
    '[[b, for x in y], c]': (HINT, 1, 3, 1, 5),
    '[a, b for x in y]': (HINT, 1, 2, 1, 6),
    '{a, b for x in y}': (HINT, 1, 2, 1, 6),
    '[a, b, for x in y]': (HINT, 1, 2, 1, 6),
    '[a, b, c, for x in y]': (HINT, 1, 2, 1, 9),
    '{a, *b, for x in y}': (HINT, 1, 2, 1, 7),
    '[b, for x in y c]': (HINT, 1, 2, 1, 4),
    '[b, for x in y, c]': (HINT, 1, 2, 1, 4),
    '[b, for x in y': ("'[' was never closed", 1, 1, 1, 0),
    '[b, for]': (PLAIN, 1, 5, 1, 8),
    '{b, for x in}': (PLAIN, 1, 5, 1, 8),
    '[b, for x in: 1]': (PLAIN, 1, 5, 1, 8),
    '[a, b for]': (PLAIN, 1, 7, 1, 10),
    '{a, b for x in}': (PLAIN, 1, 7, 1, 10),
    '[a, b for x in: 1]': (PLAIN, 1, 7, 1, 10),
    '[b, async]': (PLAIN, 1, 5, 1, 10),
    '[b, async x]': (PLAIN, 1, 5, 1, 10),
    '[b, , for x in y]': (PLAIN, 1, 5, 1, 6),
    'z{1: [b, c for': (PLAIN, 1, 2, 1, 3),
    'if z{1: [b, for\n': (PLAIN, 1, 5, 1, 6),
    'z{1: [b for': ("'[' was never closed", 1, 6, 1, 0),
    '[b, for x]': (NO_IN, 1, 10, 1, 11),
    '{b, for x y}': (NO_IN, 1, 11, 1, 12),
    '[a, b for x]': (NO_IN, 1, 12, 1, 13),
    '[b, for 1 in y]': ('cannot assign to literal', 1, 9, 1, 10),
    '[a, b for f() in y]': ('cannot assign to function call', 1, 11, 1, 14),
    '[b, for x in (c d)]': ('invalid syntax. Perhaps you forgot a comma?', 1, 15, 1, 18),
    '(b, for x in y)': (PLAIN, 1, 5, 1, 8),
    '(a, b for x in y)': (PLAIN, 1, 7, 1, 10),
    '{b: 1, for x in y}': (PLAIN, 1, 8, 1, 11),
    '[b, c]': 'compiles',
    '[b,]': 'compiles',
    '{b,}': 'compiles',
    '[b for x in y]': 'compiles',
    '[(b,) for x in y]': 'compiles',
    '{(b, c) for x in y}': 'compiles',
}

RESULTS = r


def mismatches():
    return ['%r: got %r, want %r' % (k, r.get(k, '<missing>'), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED))
            if r.get(k, '<missing>') != EXPECTED.get(k)]


if __name__ == '__main__':
    for line in mismatches():
        print(line)
    print('%d checks, %d disagreeing' % (len(r), len(mismatches())))
    print('OK' if not mismatches() else 'FAIL')

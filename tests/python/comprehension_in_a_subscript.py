"""Fixture: a comprehension's clauses after the items of a subscript or a call.

CPython reads ``a[b, c for x in y]`` again from its ``[`` as a comprehension, so
the target needs parentheses there as it does in a list.  Grail gave plain
invalid syntax at the ``for``.
"""

r = {}

SOURCES = [
    'a[b, c for x in y]',
    'a[b, for x in y]',
    'a[b, c, for x in y]',
    'a[b, *c for x in y]',
    'a[*b for x in y]',
    'a[*b, for x in y]',
    'a[b, c for x in y z]',
    'a[b := 1, c for x in y]',
    'x.a[b, c for x in y]',
    'f()[b, c for x in y]',
    'a[0][b, c for x in y]',
    '(a)[b, c for x in y]',
    'f(a[b, c for x in y])',
    '[a[b, c for x in y]]',
    'x = a[b, c for x in y]\n',
    'a[b, c for x in y] = 1\n',
    'if a[b, for x in y]: pass\n',
    'a if c[b, c for x in y]',
    "'s'[b, c for x in y]",
    'a[b, c for x]',
    'a[b, c for 1 in y]',
    'a[b, c for x in (d e)]',
    'a[b, c for x in y',
    'a[b, for x in y\n',
    'a[b, c for]',
    'a[b, c for x in]',
    'a[b, c for x in: 1]',
    'a[b for x in y]',
    'a[(b, c) for x in y]',
    'a[b:c, d for x in y]',
    'a[, b for x in y]',
    'a[b, , for x in y]',
    'a[*b or c, for x in y]',
    'a {*b or c, for x in y}',
    'a[*b or c for x in y]',
    'a[*(b or c), for x in y]',
    'print a[b, c for x in y]',
    'foo a[b, c for x in y]',
    "foo 's'[b, c for x in y]",
    'f(*b for x in y)',
    'f(*b for x in y z)',
    'a[b, c]',
    'a[b,]',
    'a[*b]',
    'a[b:c, d]',
    'a[[x for x in y]]',
    'a[[x for x in y], c]',
    'a[(x for x in y)]',
    'a[b, c] = 1\n',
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
STARRED = 'iterable unpacking cannot be used in comprehension'
NO_IN = "'in' expected after for-loop variables"
PLAIN = 'invalid syntax'

# CPython 3.14's answers.
EXPECTED = {
    'a[b, c for x in y]': (HINT, 1, 3, 1, 7),
    'a[b, for x in y]': (HINT, 1, 3, 1, 5),
    'a[b, c, for x in y]': (HINT, 1, 3, 1, 7),
    'a[b, *c for x in y]': (HINT, 1, 3, 1, 8),
    'a[*b for x in y]': (STARRED, 1, 3, 1, 5),
    'a[*b, for x in y]': (HINT, 1, 3, 1, 6),
    'a[b, c for x in y z]': (HINT, 1, 3, 1, 7),
    'a[b := 1, c for x in y]': (HINT, 1, 3, 1, 12),
    'x.a[b, c for x in y]': (HINT, 1, 5, 1, 9),
    'f()[b, c for x in y]': (HINT, 1, 5, 1, 9),
    'a[0][b, c for x in y]': (HINT, 1, 6, 1, 10),
    '(a)[b, c for x in y]': (HINT, 1, 5, 1, 9),
    'f(a[b, c for x in y])': (HINT, 1, 5, 1, 9),
    '[a[b, c for x in y]]': (HINT, 1, 4, 1, 8),
    'x = a[b, c for x in y]\n': (HINT, 1, 7, 1, 11),
    'a[b, c for x in y] = 1\n': (HINT, 1, 3, 1, 7),
    'if a[b, for x in y]: pass\n': (HINT, 1, 6, 1, 8),
    'a if c[b, c for x in y]': (HINT, 1, 8, 1, 12),
    "'s'[b, c for x in y]": (HINT, 1, 5, 1, 9),
    'a[b, c for x]': (NO_IN, 1, 13, 1, 14),
    'a[b, c for 1 in y]': ('cannot assign to literal', 1, 12, 1, 13),
    'a[b, c for x in (d e)]': ('invalid syntax. Perhaps you forgot a comma?', 1, 18, 1, 21),
    'a[b, c for x in y': ("'[' was never closed", 1, 2, 1, 0),
    'a[b, for x in y\n': ("'[' was never closed", 1, 2, 1, 0),
    'a[b, c for]': (PLAIN, 1, 8, 1, 11),
    'a[b, c for x in]': (PLAIN, 1, 8, 1, 11),
    'a[b, c for x in: 1]': (PLAIN, 1, 8, 1, 11),
    'a[b for x in y]': (PLAIN, 1, 5, 1, 8),
    'a[(b, c) for x in y]': (PLAIN, 1, 10, 1, 13),
    'a[b:c, d for x in y]': (PLAIN, 1, 10, 1, 13),
    'a[, b for x in y]': (PLAIN, 1, 3, 1, 4),
    'a[b, , for x in y]': (PLAIN, 1, 6, 1, 7),
    'a[*b or c, for x in y]': (PLAIN, 1, 12, 1, 15),
    'a {*b or c, for x in y}': (PLAIN, 1, 3, 1, 4),
    'a[*b or c for x in y]': (STARRED, 1, 3, 1, 10),
    'a[*(b or c), for x in y]': (HINT, 1, 3, 1, 13),
    'print a[b, c for x in y]': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 8),
    'foo a[b, c for x in y]': (PLAIN, 1, 5, 1, 6),
    "foo 's'[b, c for x in y]": (HINT, 1, 9, 1, 13),
    'f(*b for x in y)': (STARRED, 1, 3, 1, 5),
    'f(*b for x in y z)': (STARRED, 1, 3, 1, 5),
    'a[b, c]': 'compiles',
    'a[b,]': 'compiles',
    'a[*b]': 'compiles',
    'a[b:c, d]': 'compiles',
    'a[[x for x in y]]': 'compiles',
    'a[[x for x in y], c]': 'compiles',
    'a[(x for x in y)]': 'compiles',
    'a[b, c] = 1\n': 'compiles',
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

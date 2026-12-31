"""Fixture: an ``=`` in a subscript or a match subject, where ``==`` was meant.

CPython hints at it wherever a named expression may stand.  Grail did in a
list, a group or an ``if``, but gave plain invalid syntax for ``a[x = 1]`` and
``match x = 1:``.  A name in its own parentheses, ``if (x) = 1:``, is told that
it cannot be assigned to, not to use ``:=``.
"""

r = {}

SOURCES = [
    'a[x = 1]',
    'a[1, x = 1]',
    'a[x = 1, 2]',
    'a[x = 1:2]',
    'a[x.y = 1]',
    'a[1 = 1]',
    'a[f() = 1]',
    'a[x + 1 = 2]',
    'a[x[0] = 1]',
    'a[(x) = 1]',
    'a.b[x = y]',
    'f()[x = 1]',
    'f(a[x = 1])',
    'y = a[x = 1]\n',
    'a[x = 1] = 2\n',
    'if a[x = 1]: pass\n',
    'a[b[x = 1]]',
    'a[x = 1',
    'a[x = ]',
    'a[x = y = 1]',
    'a[x = not y]',
    'a[1:x = 2]',
    'a[*x = 1]',
    'a[x if y else z = 1]',
    'a[x < y = 1]',
    'a[[x] = 1]',
    'match x = 1:\n case 1: pass\n',
    'match y, x = 1:\n case 1: pass\n',
    'match x = 1, y:\n case 1: pass\n',
    'match x.y = 1:\n case 1: pass\n',
    'match 1 = 1:\n case 1: pass\n',
    'match f() = x:\n case 1: pass\n',
    'match x = 1\n',
    'match x = not y:\n case 1: pass\n',
    'match (x) = 1:\n case 1: pass\n',
    'match (x = 1):\n case 1: pass\n',
    'print b [x = 1]',
    'foo b [x = 1]',
    "foo 's' [x = 1]",
    '[(x) = 1]',
    'if (x) = 1: pass\n',
    '((x) = 1)',
    '[x = 1]',
    'if x = 1: pass\n',
    'a[x == 1]',
    'a[x := 1]',
    'a[f(x=1)]',
    'a[1:2] = 3\n',
    'a[lambda x=1: x]',
    'match[x] = 1\n',
    'match(x).y = 1\n',
    'match = 1\n',
    'match[x] = y = 1\n',
    'match x == 1:\n case 1: pass\n',
    'match f(x=1):\n case 1: pass\n',
]


def error(source):
    try:
        compile(source, '<s>', 'exec')
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)
    return 'compiles'


for source in SOURCES:
    r[source] = error(source)

HINT = "invalid syntax. Maybe you meant '==' or ':=' instead of '='?"


def cannot(what):
    return "cannot assign to %s here. Maybe you meant '==' instead of '='?" % what


PLAIN = 'invalid syntax'

# CPython 3.14's answers.
EXPECTED = {
    'a[x = 1]': (HINT, 1, 3, 1, 8),
    'a[1, x = 1]': (HINT, 1, 6, 1, 11),
    'a[x = 1, 2]': (HINT, 1, 3, 1, 8),
    'a[x = 1:2]': (HINT, 1, 3, 1, 8),
    'a[x.y = 1]': (cannot('attribute'), 1, 3, 1, 6),
    'a[1 = 1]': (cannot('literal'), 1, 3, 1, 4),
    'a[f() = 1]': (cannot('function call'), 1, 3, 1, 6),
    'a[x + 1 = 2]': (cannot('expression'), 1, 3, 1, 8),
    'a[x[0] = 1]': (cannot('subscript'), 1, 3, 1, 7),
    'a[(x) = 1]': (cannot('name'), 1, 4, 1, 5),
    'a.b[x = y]': (HINT, 1, 5, 1, 10),
    'f()[x = 1]': (HINT, 1, 5, 1, 10),
    'f(a[x = 1])': (HINT, 1, 5, 1, 10),
    'y = a[x = 1]\n': (HINT, 1, 7, 1, 12),
    'a[x = 1] = 2\n': (HINT, 1, 3, 1, 8),
    'if a[x = 1]: pass\n': (HINT, 1, 6, 1, 11),
    'a[b[x = 1]]': (HINT, 1, 5, 1, 10),
    'a[x = 1': ("'[' was never closed", 1, 2, 1, 0),
    'a[x = ]': (PLAIN, 1, 5, 1, 6),
    'a[x = y = 1]': (PLAIN, 1, 5, 1, 6),
    'a[x = not y]': (PLAIN, 1, 5, 1, 6),
    'a[1:x = 2]': (PLAIN, 1, 7, 1, 8),
    'a[*x = 1]': ('cannot assign to iterable argument unpacking', 1, 3, 1, 9),
    'a[x if y else z = 1]': (PLAIN, 1, 17, 1, 18),
    'a[x < y = 1]': (PLAIN, 1, 9, 1, 10),
    'a[[x] = 1]': (PLAIN, 1, 7, 1, 8),
    'match x = 1:\n case 1: pass\n': (HINT, 1, 7, 1, 12),
    'match y, x = 1:\n case 1: pass\n': (HINT, 1, 10, 1, 15),
    'match x = 1, y:\n case 1: pass\n': (HINT, 1, 7, 1, 12),
    'match x.y = 1:\n case 1: pass\n': (cannot('attribute'), 1, 7, 1, 10),
    'match 1 = 1:\n case 1: pass\n': (cannot('literal'), 1, 7, 1, 8),
    'match f() = x:\n case 1: pass\n': (cannot('function call'), 1, 7, 1, 10),
    'match x = 1\n': (HINT, 1, 7, 1, 12),
    'match x = not y:\n case 1: pass\n': (PLAIN, 1, 9, 1, 10),
    'match (x) = 1:\n case 1: pass\n': (cannot('name'), 1, 8, 1, 9),
    'match (x = 1):\n case 1: pass\n': (HINT, 1, 8, 1, 13),
    'print b [x = 1]': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 8),
    'foo b [x = 1]': (PLAIN, 1, 5, 1, 6),
    "foo 's' [x = 1]": (HINT, 1, 10, 1, 15),
    '[(x) = 1]': (cannot('name'), 1, 3, 1, 4),
    'if (x) = 1: pass\n': (cannot('name'), 1, 5, 1, 6),
    '((x) = 1)': (cannot('name'), 1, 3, 1, 4),
    '[x = 1]': (HINT, 1, 2, 1, 7),
    'if x = 1: pass\n': (HINT, 1, 4, 1, 9),
    'a[x == 1]': 'compiles',
    'a[x := 1]': 'compiles',
    'a[f(x=1)]': 'compiles',
    'a[1:2] = 3\n': 'compiles',
    'a[lambda x=1: x]': 'compiles',
    'match[x] = 1\n': 'compiles',
    'match(x).y = 1\n': 'compiles',
    'match = 1\n': 'compiles',
    'match[x] = y = 1\n': 'compiles',
    'match x == 1:\n case 1: pass\n': 'compiles',
    'match f(x=1):\n case 1: pass\n': 'compiles',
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

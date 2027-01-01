"""exec'd source that binds a builtin's name and deletes it reads the builtin again (#3678).

A read of a global asks the globals and then the builtins, each time it runs.
EXPECTED is CPython 3.14's answers.  Run this file to compare.
"""


def run(src, *spaces):
    g = {}
    try:
        exec(src, g, *spaces)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)
    return (spaces[0] if spaces else g).get('r')


SOURCES = {
    'value': "len = 5\ndel len\nr = len is __builtins__['len']",
    'call': "len = 5\ndel len\nr = len('abc')",
    'class': "int = 5\ndel int\nr = int('3'), isinstance(3, int), int.__name__",
    'exception': "ValueError = 5\ndel ValueError\ntry: int('x')\nexcept ValueError: r = 'ok'",
    'in a def': "len = 5\ndef f(): return len('abc')\ndel len\nr = f()",
    'under global': "def f():\n  global len\n  len = 5\n  del len\n  return len('ab')\nr = f()",
    'loop name': "for len in (1, 2): pass\ndel len\nr = [len(x) for x in ('a', 'bc')]",
    'base': "dict = 5\ndel dict\nclass A(dict): pass\nr = A(a=1)['a']",
    'before it is bound': "r = len('ab')\nlen = 5",
    'deleted twice': "len = 5\ndel len\ndel len",
    'bound again': "len = 5\ndel len\nlen = lambda s: 'mine'\nr = len('ab')",
    'no builtin': "zz = 5\ndel zz\nr = zz",
}
r = {}
for label, src in SOURCES.items():
    r[label] = run(src)
    r[label + ', with locals'] = run(src, {})

EXPECTED = {
    'value': True,
    'value, with locals': True,
    'call': 3,
    'call, with locals': 3,
    'class': (3, True, 'int'),
    'class, with locals': (3, True, 'int'),
    'exception': 'ok',
    'exception, with locals': 'ok',
    'in a def': 3,
    'in a def, with locals': 3,
    'under global': 2,
    'under global, with locals': 2,
    'loop name': [1, 2],
    'loop name, with locals': [1, 2],
    'base': 1,
    'base, with locals': 1,
    'before it is bound': 2,
    'before it is bound, with locals': 2,
    'deleted twice': "NameError: name 'len' is not defined",
    'deleted twice, with locals': "NameError: name 'len' is not defined",
    'bound again': 'mine',
    'bound again, with locals': 'mine',
    'no builtin': "NameError: name 'zz' is not defined",
    'no builtin, with locals': "NameError: name 'zz' is not defined",
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

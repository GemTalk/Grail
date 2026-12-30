"""A type alias with type parameters is a simple statement: it may follow a
``;`` or stand as a one-line suite (#3542).

``x = 1; type A[T] = list[T]`` was refused as unsupported.  The parser gives an
alias its parameters by rewriting its tokens into CPython's annotation scope,
and did that only for a statement that starts a line.

The sources are strings, so that each check fails alone.  EXPECTED was written
by CPython 3.14.8 (run with --emit).
"""

import sys

RESULTS = {}


def run(name, source, *reads):
    """What each expression in reads gives after source has run."""
    ns = {'__name__': 'aliases'}
    try:
        exec(compile(source, '<fixture>', 'exec'), ns)
        RESULTS[name] = tuple(repr(eval(r, ns)) for r in reads)
    except Exception as e:
        RESULTS[name] = (type(e).__name__, str(e))


def refused(name, source, mode='exec'):
    try:
        compile(source, '<fixture>', mode)
        RESULTS[name] = 'compiled'
    except SyntaxError as e:
        RESULTS[name] = (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


# ------------------------------------------------------------ after a ';'
run('after a semicolon', 'x = 1; type A[T] = list[T]',
    'A', 'A.__type_params__', 'A.__value__', 'A.__module__', 'x')
run('between two statements', 'x = 1; type A[T] = T; y = 2', 'A.__type_params__', 'y')
run('two on one line', 'type A[T] = list[T]; type B[U] = dict[U, A]', 'A.__value__', 'B.__type_params__', 'B.__value__')
run('three on one line', 'x = 1; type A[T] = T; type B[U] = U; type C[V] = V; z = 4',
    '[a.__type_params__ for a in (A, B, C)]', 'z')
run('a plain alias after a generic one', 'x = 1; type A[T] = T; type B = A', 'B.__value__', 'B.__type_params__')
run('a trailing semicolon', 'x = 1; type A[T] = T;\ny = 2', 'A.__type_params__', 'y')
run('a comment after it', 'x = 1; type A[T] = T  # note\ny = 2', 'A.__type_params__', 'y')
run('no newline at the end', 'x = 1; type A[T] = T', 'A.__type_params__')
run('its scope function is not left behind', 'x = 1; type A[T] = T',
    'sorted(k for k in globals() if "generic" in k or "typing" in k)')
run('every kind of parameter', 'x = 1; type A[T: int, U: (int, str), V = str, *Ts = *tuple[()], **P = [int]] = T',
    '[type(p).__name__ for p in A.__type_params__]', '[p.has_default() for p in A.__type_params__]',
    'A.__type_params__[0].__bound__', 'A.__type_params__[1].__constraints__')
run('the value is lazy', 'x = 1; type A[T] = missing',
    '[n for n in ("A", "missing") if n in globals()]')
run('the value names the alias', 'x = 1; type A[T] = list[A[T]]', 'A.__value__')
run('soft keywords as names', 'x = 1; type match[T] = T; type _[U] = match', 'match.__type_params__', '_.__value__')
run('after a match call', 'match = len; match("a"); type A[T] = T', 'A.__type_params__')

# -------------------------------------------------------- one-line suites
run('if', 'x = 1\nif x: type A[T] = int', 'A.__type_params__', 'A[str]')
run('elif and else', 'if 0: pass\nelif 1: type A[T] = int\nelse: type B[T] = int', 'A.__type_params__', '"B" in globals()')
run('else', 'if 0: type A[T] = int\nelse: type B[T] = int', 'B.__type_params__', '"A" in globals()')
run('for', 'seen = []\nfor i in range(3): type A[T] = i; seen.append(A.__value__)', 'seen')
run('while', 'n = 3\nwhile n: n -= 1; type A[T] = n', 'A.__value__')
run('with', 'import contextlib\nwith contextlib.nullcontext(4) as c: type A[T] = c; z = 1', 'A.__value__', 'z')
run('try', 'try: type A[T] = T; 1/0\nexcept ZeroDivisionError: type B[U] = A\nelse: type C[V] = B\nfinally: type D[V] = B',
    'A.__type_params__', 'B.__value__', 'D.__value__', '"C" in globals()')
run('def', 'def f(): type A[T] = T; return A', 'f().__type_params__', 'f().__value__')
run('def with a cell', 'def f(q): type A[T] = dict[T, q]; return A', 'f(int).__value__', 'f(str).__value__')
run('a generic def', 'def f[U](): type A[T] = tuple[T, U]; return A', 'f().__value__')
run('case', 'match 1:\n    case 1: type A[T] = T; y = 5', 'A.__type_params__', 'y')

# ---------------------------------------------------------------- scopes
run('class', 'class C: type A[T] = T; y = 3',
    'C.A.__type_params__', 'C.y', 'sorted(k for k in vars(C) if k[:2] != "__")')
run('class reading its namespace', 'class C:\n    X = int; type A[T] = dict[T, X]; Z = A\n    def g(self): return self.A',
    'C().g().__value__', 'C.Z is C.A')
run('a generic class', 'class C[U]: type A[T] = tuple[T, U]', 'C.A.__value__', 'C.__type_params__')
run('private names', 'class C: type __A[__T] = __T; w = 1',
    'sorted(k for k in vars(C) if "A" in k)', 'C._C__A.__type_params__')
run('global', 'def f():\n    global A; type A[T] = T\nf()', 'A.__type_params__')
run('nonlocal', 'def f():\n    A = 0\n    def g(): nonlocal A; type A[T] = T\n    g(); return A', 'f().__type_params__')

# -------------------------------------------------- errors, as CPython's
refused('no value', 'x = 1; type A[T]\n')
refused('no value in a suite', 'if x: type A[T]\n')
refused('an empty value', 'x = 1; type A[T] =\n')
refused('two expressions', 'if x: type A[T] = b c\n')
refused('subscript target', 'x = 1; type a [b] = c\n')
refused('a second bracket', 'x = 1; type A[T][U] = c\n')
refused('a starred value', 'x = 1; type A[T] = *b\n')
refused('a tuple value', 'class C: type A[T] = b, c\n')
refused('a duplicate parameter', 'x = 1; type A[T, T] = b\n')
refused('a default before none', 'x = 1; type A[T = int, U] = b\n')
refused('yield in the value', 'def f(): type A[T] = (yield)\n')
refused('a walrus in the value', 'x = 1; type A[T] = (y := 1)\n')
refused('if without else', 'if x: type A[T] if b\n')
refused('an error after it', 'x = 1; type A[T] = T; y y\n')
refused('an error on the next line', 'if x: type A[T] = T\ny y\n')
refused('a compound statement after it', 'x = 1; type A[T] = T; class C: pass\n')
refused('two semicolons', 'x = 1; type A[T] = T; ;\n')

# ---------------------------------------------------------- single input
refused('single: after a semicolon', 'x = 1; type A[T] = T\n', 'single')
refused('single: two on one line', 'type A[T] = T; type B[U] = U\n', 'single')
refused('single: three on one line', 'type A[T] = T; type B[U] = U; type C[V] = V; y = 1\n', 'single')
refused('single: a second line', 'x = 1; type A[T] = T\ny = 2\n', 'single')
refused('single: a one-line suite', 'if x: type A[T] = T\n\n', 'single')
refused('single: a suite and a second line', 'if x: type A[T] = T\ny = 2\n', 'single')

EXPECTED = {
    'after a semicolon': ('A', '(T,)', 'list[T]', "'aliases'", '1'),
    'between two statements': ('(T,)', '2'),
    'two on one line': ('list[T]', '(U,)', 'dict[U, A]'),
    'three on one line': ('[(T,), (U,), (V,)]', '4'),
    'a plain alias after a generic one': ('A', '()'),
    'a trailing semicolon': ('(T,)', '2'),
    'a comment after it': ('(T,)', '2'),
    'no newline at the end': ('(T,)',),
    'its scope function is not left behind': ('[]',),
    'every kind of parameter': ("['TypeVar', 'TypeVar', 'TypeVar', 'TypeVarTuple', 'ParamSpec']", '[False, False, True, True, True]', "<class 'int'>", "(<class 'int'>, <class 'str'>)"),
    'the value is lazy': ("['A']",),
    'the value names the alias': ('list[A[T]]',),
    'soft keywords as names': ('(T,)', 'match'),
    'after a match call': ('(T,)',),
    'if': ('(T,)', 'A[str]'),
    'elif and else': ('(T,)', 'False'),
    'else': ('(T,)', 'False'),
    'for': ('[0, 1, 2]',),
    'while': ('0',),
    'with': ('4', '1'),
    'try': ('(T,)', 'A', 'B', 'False'),
    'def': ('(T,)', 'T'),
    'def with a cell': ('dict[T, int]', 'dict[T, str]'),
    'a generic def': ('tuple[T, U]',),
    'case': ('(T,)', '5'),
    'class': ('(T,)', '3', "['A', 'y']"),
    'class reading its namespace': ('dict[T, int]', 'True'),
    'a generic class': ('tuple[T, U]', '(U,)'),
    'private names': ("['_C__A']", '(__T,)'),
    'global': ('(T,)',),
    'nonlocal': ('(T,)',),
    'no value': ('invalid syntax', 1, 17, 1, 18),
    'no value in a suite': ('invalid syntax', 1, 16, 1, 17),
    'an empty value': ('invalid syntax', 1, 19, 1, 20),
    'two expressions': ('invalid syntax', 1, 21, 1, 22),
    'subscript target': 'compiled',
    'a second bracket': ('invalid syntax', 1, 17, 1, 18),
    'a starred value': ('invalid syntax', 1, 20, 1, 21),
    'a tuple value': ('invalid syntax', 1, 23, 1, 24),
    'a duplicate parameter': ("duplicate type parameter 'T'", 1, 18, 1, 19),
    'a default before none': ("non-default type parameter 'U' follows default type parameter", 1, 24, 1, 25),
    'yield in the value': ('yield expression cannot be used within a type alias', 1, 23, 1, 28),
    'a walrus in the value': ('named expression cannot be used within a type alias', 1, 21, 1, 27),
    'if without else': ("expected 'else' after 'if' expression", 1, 12, 1, 21),
    'an error after it': ('invalid syntax', 1, 25, 1, 26),
    'an error on the next line': ('invalid syntax', 2, 3, 2, 4),
    'a compound statement after it': ('invalid syntax', 1, 23, 1, 28),
    'two semicolons': ('invalid syntax', 1, 23, 1, 24),
    'single: after a semicolon': 'compiled',
    'single: two on one line': 'compiled',
    'single: three on one line': 'compiled',
    'single: a second line': ('multiple statements found while compiling a single statement', 1, 21, 1, 22),
    'single: a one-line suite': 'compiled',
    'single: a suite and a second line': ('invalid syntax', 2, 1, 2, 2),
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

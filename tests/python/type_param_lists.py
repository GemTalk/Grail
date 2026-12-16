"""Fixture: a type parameter list is parsed, so what is not one is refused and what is one compiles.

Grail split the list at its commas and at the first ``=``.  A list with nothing
after a star, ``def f[*](): pass``, ended the process, as did ``def f[T:
g(a=1)](): pass``, which is valid.  ``def f[5](): pass``, ``class C[,]: pass``
and ``class C[T.x]: pass`` compiled.  A lambda's own commas and defaults were
taken for the list's, so ``[T: lambda x, y: 1]`` was refused, and so were a
generic function's ``k=lambda a, b: a`` and a generic class's.  A comment line
between a decorator and a generic ``def`` or ``class`` left T undefined.

CPython's answer depends on the statement: a def asks for the ``(`` that should
follow its name, and a class or a type alias is invalid syntax at the token that
does not fit.  An error inside a bound or a default is its own.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

r = {}


def outcome(source):
    """'ok', or the error's message and columns."""
    try:
        compile(source, '<test string>', 'exec')
        return 'ok'
    except SyntaxError as e:
        return e.msg, e.offset, e.end_offset


def three(params):
    return [outcome(form % params) for form in
            ('def f[%s](): pass', 'class C[%s]: pass', 'type A[%s] = int')]


def refused(start, end):
    """What three() answers for a list wrong at those columns of a class."""
    return [("expected '('", 6, 7), ('invalid syntax', start, end), ('invalid syntax', start - 1, end - 1)]


# A list that is not one, and where a class statement is wrong for it.
NOT_LISTS = {
    '**': (11, 12), ',': (9, 10), ', T': (9, 10), 'T,,': (11, 12), '*5': (10, 11), '**5': (11, 12),
    '5': (9, 10), '"s"': (9, 12), 'None': (9, 13), 'if': (9, 11), '(T)': (9, 10), '[T]': (9, 10),
    'T.x': (10, 11), 'T()': (10, 11), 'T + 1': (11, 12), '*T.x': (11, 12), 'T, 5': (12, 13),
    'T:': (11, 12), 'T =': (12, 13), 'T: = int': (12, 13), 'T: int: str': (15, 16), 'T := int': (11, 13),
    '*Ts = **x': (15, 17), '*Ts = * *x': (17, 18), '**P = *x': (15, 16), 'T: *x': (12, 13),
    'T: x := 1': (14, 16), 'T: yield': (12, 17), 'T: 5 +': (15, 16), 'T, T, 5': (15, 16),
    '5, *Ts: int': (9, 10), 'T: x for x in y': (14, 17),
}
r['not_a_list'] = [three(s) for s in NOT_LISTS]
r['a_star_alone'] = [three(s)[:2] for s in ('*', 'T, *', '*, T')]
r['a_bound_has_its_own_error'] = [three(s)[:2] for s in (
    'T: 5 5', 'T = 5 5', 'T: f(5 5)', 'T: x if 1', '*Ts: 5 5', 'T, T: 5 5')]
r['a_variadic_bound_is_covered_whole'] = [three(s) for s in ('*Ts: int, 5', '**P: (int, str) = x')]
r['names_and_defaults_are_checked_last'] = [three(s)[0] for s in (
    'T, *T', 'T = int, *U', 'T = int, U: str', '*Ts = *x, U')]
r['before_the_rest_of_the_statement'] = [outcome(s) for s in (
    'def f[5]: pass', 'def f[*]()\n    pass\n', 'def f[5]():\npass\n', 'class C[5](B, x y): pass',
    'async def f[5](): pass', '@d\ndef f[5](): pass')]
r['an_alias_needs_its_value'] = [outcome(s) for s in (
    'type A[T]', 'type A[T] + 1', 'type A[T] =', 'type A[T] = 5 5', 'type A[T] = *x', 'type A[T] = int; y')]


def value(source):
    """What source binds to r."""
    names = {'__name__': 'type_param_lists_probe'}
    exec(compile(source, '<test string>', 'exec'), names)
    return names['r']


G = 'def g(**k): return tuple(k.items())\n'
r['a_bound_is_any_expression'] = [value(s) for s in (
    G + 'def f[T: g(a=1)](): pass\nr = f.__type_params__[0].__bound__',
    G + 'class C[T: g(a=1, b=2) = g(c=3)]: pass\nt, = C.__type_params__\nr = (t.__bound__, t.__default__)',
    'def f[T: lambda x, y=2: x + y](): pass\nr = f.__type_params__[0].__bound__(1)',
    'type A[T: lambda x, y: 1, U] = lambda a, b: (b, a)\nr = (len(A.__type_params__), A.__value__(1, 2))',
    'def f[T: (lambda x, y: 1)](): pass\nt, = f.__type_params__\nr = (t.__bound__(0, 0), t.__constraints__)',
    'def f[T: ()](): pass\nt, = f.__type_params__\nr = (t.__bound__, t.__constraints__)',
    'def f[T: (int, str) = bool](): pass\nt, = f.__type_params__\nr = (t.__constraints__, t.__default__)')]
r['so_is_a_default_beside_the_list'] = [value(s) for s in (
    'def f[T](k=lambda a, b: a + b): return k(1, 2)\nr = f()',
    'def f[T](k=lambda a, b=2: a + b, *, z=3): return k(1) + z\nr = f()',
    'def f[T](k: lambda a=1, b=2: a = 5): return k\nr = f()',
    'def f[T]() -> lambda a, b: a: return 4\nr = (f(), f.__annotations__["return"](7, 8))',
    'class B:\n    def __init_subclass__(cls, key): cls.key = key\n'
    'class C[T](B, key=lambda a, b: a + b): pass\nr = C.key(1, 2)')]
r['a_comment_may_follow_a_decorator'] = [value(s) for s in (
    'def d(f): return f\n@d\n# comment\n@d\n\n# comment\ndef f[T](x: T) -> T: return x\n'
    'r = (f(3), f.__annotations__["x"] is f.__type_params__[0])',
    'def d(f): return f\n@d\n# comment\nclass C[T]:\n    x: T\nr = C.__annotations__["x"] is C.__type_params__[0]')]
r['a_bound_reads_the_scope_it_is_in'] = [value(s) for s in (
    'def h(a):\n    def f[T: a](): pass\n    a = str\n    return f.__type_params__[0].__bound__\nr = h(int)',
    'def h():\n    def f[T: later](): pass\n    global later\n    later = 3\n    return f.__type_params__[0].__bound__\nr = h()')]

COMMA = 'invalid syntax. Perhaps you forgot a comma?'
ELSE = "expected 'else' after 'if' expression"
EXPECTED = {
    'not_a_list': [refused(*at) for at in NOT_LISTS.values()],
    'a_star_alone': [refused(*at)[:2] for at in ((10, 11), (13, 14), (10, 11))],
    'a_bound_has_its_own_error': [
        [(m, a, b), (m, a + 2, b + 2)] for m, a, b in (
            (COMMA, 10, 13), (COMMA, 11, 14), (COMMA, 12, 15), (ELSE, 10, 16), (COMMA, 12, 15), (COMMA, 13, 16))],
    'a_variadic_bound_is_covered_whole': [
        [(m, a, b), (m, a + 2, b + 2), (m, a + 1, b + 1)] for m, a, b in (
            ('cannot use bound with TypeVarTuple', 10, 15), ('cannot use constraints with ParamSpec', 10, 23))],
    'names_and_defaults_are_checked_last': [
        ("duplicate type parameter 'T'", 10, 12),
        ("non-default type parameter 'U' follows default type parameter", 16, 18),
        ("non-default type parameter 'U' follows default type parameter", 16, 22),
        ("non-default type parameter 'U' follows default type parameter", 17, 18)],
    'before_the_rest_of_the_statement': [
        ("expected '('", 6, 7), ("expected '('", 6, 7), ("expected '('", 6, 7), ('invalid syntax', 9, 10),
        ("expected '('", 12, 13), ("expected '('", 6, 7)],
    'an_alias_needs_its_value': [
        ('invalid syntax', 10, 11), ('invalid syntax', 11, 12), ('invalid syntax', 12, 13),
        ('invalid syntax', 15, 16), ('invalid syntax', 13, 14), 'ok'],
    'a_bound_is_any_expression': [
        (('a', 1),), ((('a', 1), ('b', 2)), (('c', 3),)), 3, (2, (2, 1)), (1, ()), (None, ()), ((int, str), bool)],
    'so_is_a_default_beside_the_list': [3, 6, 5, (4, 7), 3],
    'a_comment_may_follow_a_decorator': [(3, True), True],
    'a_bound_reads_the_scope_it_is_in': [str, 3],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r[key]
        print('%-5s %s' % ('OK' if actual == EXPECTED[key] else 'FAIL', key))
        if actual != EXPECTED[key]:
            for got, want in zip(actual, EXPECTED[key]):
                if got != want:
                    print('      got      %r\n      expected %r' % (got, want))
    print(SUMMARY)

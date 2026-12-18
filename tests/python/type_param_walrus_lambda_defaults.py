"""Fixture: a named expression in a lambda's DEFAULT is refused where the
lambda is written, in a PEP 695 scope or an annotation (#2403).

A lambda's body is a function scope of its own, where a yield, an await or a
named expression is allowed.  Its defaults are not: they are evaluated where
the lambda is written, so ``type X = [lambda v=(w := 1): v for _ in y]``
binds w in the alias's scope from inside a comprehension, which CPython
refuses -- and ``class C[T: lambda v=(w := 1): v]`` is a named expression in
a TypeVar bound.  Grail searched neither and compiled them all.  A walrus in
a lambda's BODY still compiles.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

r = {}


def outcome(source):
    try:
        compile(source, '<test string>', 'exec')
        return 'ok'
    except SyntaxError as e:
        return e.msg, e.offset


r['type_alias_comprehension'] = [outcome(s) for s in (
    'type X = [lambda v=(w := 1): v for _ in y]\n',
    'type X = lambda v=[(w := 1) for _ in y]: v\n',
    'type X = [lambda *, v=(w := 1): v for _ in y]\n')]
r['type_alias'] = [outcome(s) for s in (
    'type X = lambda *, v=(w := 1): v\n',
    'type X = lambda v=(yield): v\n',
    'type X = lambda v=lambda u=(w := 1): u: v\n')]
r['type_param_bounds'] = [outcome(s) for s in (
    'class C[T: [lambda v=(w := 1): v for _ in y]]: pass\n',
    'class C[T: lambda v=(w := 1): v]: pass\n',
    'def f[T: lambda v=(w := 1): v](): pass\n',
    'type X[T: lambda v=(w := 1): v] = int\n',
    'class C[T: (int, lambda v=(w := 1): v)]: pass\n')]
r['type_param_defaults'] = [outcome(s) for s in (
    'class C[T = lambda v=(w := 1): v]: pass\n',
    'class C[*T = lambda v=(w := 1): v]: pass\n',
    'class C[**T = lambda v=(w := 1): v]: pass\n')]
r['generic_class_header'] = [outcome(s) for s in (
    'class C[T](lambda v=(w := 1): v): pass\n',
    'class C[T](lambda *, v=(w := 1): v): pass\n')]
r['annotations'] = [outcome(s) for s in (
    'def f(x: lambda v=(w := 1): v): pass\n',
    'def f(x: lambda v=(yield): v): pass\n',
    'x: lambda v=(w := 1): v\n')]
r['lambda_body_still_compiles'] = [outcome(s) for s in (
    'type X = lambda: (w := 1)\n',
    'type X = [lambda: [lambda v=(w := 1): v for _ in z] for _ in y]\n',
    'class C[T: [lambda: (w := 1) for _ in y]]: pass\n',
    'def f(x: lambda: (w := 1)): pass\n',
    'f = lambda v=(w := 1): v\n')]

COMPREHENSION = 'assignment expression within a comprehension cannot be used in '
NAMED = 'named expression cannot be used within '
EXPECTED = {
    'type_alias_comprehension': [(COMPREHENSION + 'a type alias', 21)] * 2 + [(COMPREHENSION + 'a type alias', 24)],
    'type_alias': [(NAMED + 'a type alias', 23), ('yield expression cannot be used within a type alias', 20),
                   (NAMED + 'a type alias', 29)],
    'type_param_bounds': [(COMPREHENSION + 'a TypeVar bound', 23), (NAMED + 'a TypeVar bound', 22),
                          (NAMED + 'a TypeVar bound', 20), (NAMED + 'a TypeVar bound', 21),
                          (NAMED + 'a TypeVar constraint', 28)],
    'type_param_defaults': [(NAMED + 'a TypeVar default', 23), (NAMED + 'a TypeVarTuple default', 24),
                            (NAMED + 'a ParamSpec default', 25)],
    'generic_class_header': [(NAMED + 'the definition of a generic', 22),
                             (NAMED + 'the definition of a generic', 25)],
    'annotations': [(NAMED + 'an annotation', 20), ('yield expression cannot be used within an annotation', 20),
                    (NAMED + 'an annotation', 14)],
    'lambda_body_still_compiles': ['ok'] * 5,
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r[key]
        print('%-5s %-28s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)

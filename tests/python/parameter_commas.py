"""Fixture: the parameters of a lambda or a def are separated by commas.

Grail took the comma after a parameter when it was there and did not miss it when
it was not, so ``lambda x y: 1`` was a lambda of two arguments and
``def f(*a b, **k m): pass`` compiled.  CPython refuses each at the token that
stands where the comma should be.  After a default or an annotation, inside
brackets, it says ``Perhaps you forgot a comma?`` and marks the two expressions.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

r = {}


def outcome(source):
    """'ok', or the error's message and where it starts and ends."""
    try:
        compile(source, '<test string>', 'exec')
        return 'ok'
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


def in_lambda(parameters):
    return 'lambda ' + parameters + ': 1'


def in_def(parameters):
    return 'def f(' + parameters + '): pass'


def in_method(parameters):
    return 'class C:\n    async def m(' + parameters + '): pass'


SHAPES = (in_lambda, in_def, in_method)

# Each list lacks one comma; the second item is what stands in its place.
MISSING = (
    ('x y', 'y'), ('x y z', 'y'), ('x, y z', 'z'), ('x *a', '*'), ('x **k', '**'),
    ('x /', '/'), ('x / y', '/'), ('x, / y', 'y'), ('x, /, y z', 'z'), ('x, / **k', '**'),
    ('*a b', 'b'), ('*a b=1', 'b'), ('*a **k', '**'), ('*a, b c', 'c'), ('*, b c', 'c'),
    ('**k m', 'm'), ('x y,', 'y'), ('x 5', '5'), ("x 'y'", "'y'"), ('x (y)', '('), ('x.y', '.'),
)


def expected(shape, parameters, token):
    """``invalid syntax`` at the token."""
    source = shape(parameters)
    row = source.count('\n') + 1
    start = source.split('\n')[-1].index(parameters) + parameters.index(token) + 1
    return ('invalid syntax', row, start, row, start + len(token))


r['a_missing_comma'] = [
    (shape.__name__, parameters, outcome(shape(parameters)))
    for shape in SHAPES for parameters, token in MISSING
    if outcome(shape(parameters)) != expected(shape, parameters, token)]

# After a default or an annotation the parser has read an expression, and two
# expressions in a row inside brackets get the hint.  A bare lambda has none.
HINTED = ('x=1 y', 'x=1 5', 'x=1, y=2 z', '*, b=1 c', 'x=1 y=2')
r['the_hint_after_a_default'] = [[outcome(shape(p)) for shape in SHAPES] for p in HINTED]
r['the_hint_after_an_annotation'] = [
    outcome(in_def(p)) for p in ('x: int y', '*a: int b', 'x: int = 1 y')]
r['a_lambda_in_brackets'] = [outcome(s) for s in (
    '(lambda x=1 y: 1)', 'f(lambda x y: 1, 2)', '[lambda *a b: 1]', "f'{(lambda x y: 1)}'")]

r['over_several_lines'] = [outcome(s) for s in (
    in_def('x,\n      y'), in_def('x\n      y'), in_def('x,  # one\n      y  # two\n'),
    in_def('x=1\n      y'), '(lambda x,\n y: 1)', '(lambda x\n y: 1)')]

# The other errors of a parameter list keep their messages and places.
r['an_error_before_it'] = [outcome(in_def(p)) for p in (
    'x, x y', 'x=1, y z', '**k, m n', 'x,, y', ', x')]

LEGAL = ('', 'x', 'x,', 'x, y', 'x, y,', 'x, /', 'x, /,', 'x, /, y', '*a', '*a,', '*a, b',
         '*, b', '*, b,', '*a, b=1, **k', '**k', '**k,', 'x=1', 'x=1, *a', 'x=1, /, y=2, *, z')
r['a_legal_list_compiles'] = [
    (shape.__name__, p, outcome(shape(p))) for shape in SHAPES for p in LEGAL
    if outcome(shape(p)) != 'ok']
r['a_legal_list_binds'] = [
    (lambda x, /, y=2, *a, z, **k: (x, y, a, z, k))(1, z=3, w=4),
    (lambda *, b,: b)(b=5), (lambda * a: a)(1, 2), (lambda x=6 * 7: x)()]

PLAIN = 'invalid syntax'
HINT = 'invalid syntax. Perhaps you forgot a comma?'

EXPECTED = {
    'a_missing_comma': [],
    'the_hint_after_a_default': [
        [(PLAIN, 1, 12, 1, 13), (HINT, 1, 9, 1, 12), (HINT, 2, 19, 2, 22)],
        [(PLAIN, 1, 12, 1, 13), (HINT, 1, 9, 1, 12), (HINT, 2, 19, 2, 22)],
        [(PLAIN, 1, 17, 1, 18), (HINT, 1, 14, 1, 17), (HINT, 2, 24, 2, 27)],
        [(PLAIN, 1, 15, 1, 16), (HINT, 1, 12, 1, 15), (HINT, 2, 22, 2, 25)],
        [(PLAIN, 1, 12, 1, 13), (HINT, 1, 9, 1, 12), (HINT, 2, 19, 2, 22)]],
    'the_hint_after_an_annotation': [
        (HINT, 1, 10, 1, 15), (HINT, 1, 11, 1, 16), (HINT, 1, 16, 1, 19)],
    'a_lambda_in_brackets': [
        (HINT, 1, 11, 1, 14), (PLAIN, 1, 12, 1, 13), (PLAIN, 1, 12, 1, 13),
        ("f-string: expecting a valid expression after '{'", 1, 4, 1, 5)],
    'over_several_lines': [
        'ok', (PLAIN, 2, 7, 2, 8), 'ok', (HINT, 1, 9, 2, 8), 'ok', (PLAIN, 2, 2, 2, 3)],
    'an_error_before_it': [
        (PLAIN, 1, 12, 1, 13), (PLAIN, 1, 14, 1, 15),
        ('arguments cannot follow var-keyword argument', 1, 12, 1, 13),
        (PLAIN, 1, 9, 1, 10), (PLAIN, 1, 7, 1, 8)],
    'a_legal_list_compiles': [],
    'a_legal_list_binds': [(1, 2, (), 3, {'w': 4}), 5, (1, 2), 42],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r[key]
        print('%-5s %-40s' % ('OK' if actual == EXPECTED[key] else 'FAIL', key))
        if actual != EXPECTED[key]:
            print('      got      %r\n      expected %r' % (actual, EXPECTED[key]))
    print(SUMMARY)

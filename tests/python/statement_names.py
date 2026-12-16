"""Fixture: global, nonlocal and a dotted import path take names, nothing else.

Grail's parser read whatever token came next as the name.  ``global 5``,
``global x,``, ``global None`` and a bare ``global`` compiled, as did
``import a.``, ``import a."s"``, ``from a.if import x`` and ``from import x``.
``nonlocal 5`` at module level was refused, but for being at module level.  A
number of more than 1,024 digits after ``global`` ended the process: the text
became a Symbol, and that is the longest one GemStone makes.

CPython finds these while parsing, and a conflict such as ``x = 1; global x``
only afterwards, so a statement with both is invalid syntax.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

r = {}


def outcome(source):
    """'ok', or the error's message and columns, with its line if not the first."""
    try:
        compile(source, '<test string>', 'exec')
        return 'ok'
    except SyntaxError as e:
        columns = (e.msg, e.offset, e.end_offset)
        return columns if e.lineno == 1 else columns + (e.lineno,)


def invalid(start, end, *line):
    return ('invalid syntax', start, end) + line


# What follows the keyword, and the columns of the error after ``global ``.
NOT_NAMES = {
    '': (8, 9), '5': (8, 9), '1.5': (8, 11), '"s"': (8, 11), 'None': (8, 12),
    'if': (8, 10), 'await': (8, 13), '(x)': (8, 9), '*x': (8, 9), '@': (8, 9),
    ', x': (8, 9), '5, x': (8, 9), 'x,': (10, 11), 'x,, y': (10, 11),
    'x, 5': (11, 12), 'x, None': (11, 15), 'x, y, 5': (14, 15), 'x,;': (10, 11),
    '1' * 1100: (8, 1108),
}
r['global_takes_names'] = [outcome('global ' + s) for s in NOT_NAMES]
r['so_does_nonlocal'] = [outcome('nonlocal ' + s) for s in NOT_NAMES]
r['in_a_function_too'] = [outcome('def f():\n ' + k + ' ' + s + '\n return x\n')
                          for k in ('global', 'nonlocal') for s in ('5', 'x, 5', 'x,')]
r['nothing_else_may_follow'] = [outcome('global ' + s) for s in (
    'x y', 'x 5', 'x.y', 'x[0]', 'x = 1', 'x: int', 'x as y')]
r['these_are_names'] = [outcome('global ' + s) for s in (
    'x', 'x, y', 'x;', 'x; y', 'x, \\\n y', 'match', 'case, type', '_', 'é', 'x  # c')]
r['invalid_syntax_comes_before_a_conflict'] = [
    outcome('def f():\n %s\n global x%s\n' % (before, after))
    for before in ('x = 1', 'print(x)', 'x: int') for after in (' 5', ', 5', ',', ' = 1')]
r['import_takes_dotted_names'] = [outcome('import ' + s) for s in (
    'a.', 'a..', 'a."s"', 'a.None', 'a.if', 'a.*', 'a.b.', 'a, b.', 'a.b as c', 'a.match')]
r['from_takes_dotted_names'] = [outcome('from ' + s) for s in (
    'a. import x', 'a.. import x', 'a."s" import x', 'a.None import x', 'a.if import x',
    'a.b.* import x', 'import x', 'a.b import x', '. import x', '... import x', '..a.b import x')]

EXPECTED = {
    'global_takes_names': [invalid(*at) for at in NOT_NAMES.values()],
    'so_does_nonlocal': [invalid(start + 2, end + 2) for start, end in NOT_NAMES.values()],
    'in_a_function_too': [
        invalid(9, 10, 2), invalid(12, 13, 2), invalid(11, 12, 2),
        invalid(11, 12, 2), invalid(14, 15, 2), invalid(13, 14, 2)],
    'nothing_else_may_follow': [
        invalid(10, 11), invalid(10, 11), invalid(9, 10), invalid(9, 10),
        invalid(10, 11), invalid(9, 10), invalid(10, 12)],
    'these_are_names': ['ok'] * 10,
    'invalid_syntax_comes_before_a_conflict': [
        invalid(11, 12, 3), invalid(12, 13, 3), invalid(11, 12, 3), invalid(11, 12, 3)] * 3,
    'import_takes_dotted_names': [
        invalid(10, 11), invalid(10, 11), invalid(10, 13), invalid(10, 14),
        invalid(10, 12), invalid(10, 11), invalid(12, 13), invalid(13, 14), 'ok', 'ok'],
    'from_takes_dotted_names': [
        invalid(9, 15), invalid(8, 9), invalid(8, 11), invalid(8, 12), invalid(8, 10),
        invalid(10, 11), invalid(6, 12), 'ok', 'ok', 'ok', 'ok'],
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

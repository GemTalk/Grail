"""Fixture: ``global x`` after x was used is refused in a module and a class too.

CPython refuses ``global x`` and ``nonlocal x`` once the same scope has x as a
parameter or has read, annotated or bound it (Python/symtable.c).  Grail asked
in functions only, so ``x = 1; global x`` compiled in a module and in a class
body.  In a function it asked the wrong sets of names: ``f(x=1)``, ``import x``,
``y: x`` and ``[x for y in z]`` counted as uses of x and the function was
refused, while ``f'{x}'`` and ``case x.a:`` did not count and it compiled.

CPython finds these after the whole source has parsed, so a syntax error further
down comes first, and ``ast.parse``, which only parses, raises none of them.  Grail's
``ast.parse`` raised every error of the compiler's.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import ast

r = {}


def outcome(source):
    """'ok', or the error's message and where it starts and ends."""
    try:
        compile(source, '<test string>', 'exec')
        return 'ok'
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


def message(source):
    result = outcome(source)
    return result if result == 'ok' else result[0]


def indented(source, by='    '):
    return ''.join(by + line + '\n' for line in source.split('\n'))


def in_module(before, declaration='global x'):
    return before + '\n' + declaration + '\n'


def in_class(before, declaration='global x'):
    return 'class C:\n' + indented(before) + indented(declaration)


def in_function(before, declaration='global x'):
    return 'def f():\n' + indented(before) + indented(declaration)


SCOPES = (in_module, in_class, in_function)
USED = "name 'x' is used prior to global declaration"
BOUND = "name 'x' is assigned to before global declaration"
ANNOTATED = "annotated name 'x' can't be global"

r['where_it_is_reported'] = [outcome(s) for s in (
    'x = 1\nglobal x\n', 'print(x); global y, x; y = 2\n', 'x: int\nif 1: global x, \\\n  y\n',
    in_class('x = 1'), in_class('x: int = 1'), in_class('global x', 'x: int = 1'))]

BINDS = ('x = 1', 'x += 1', 'del x', 'for x in y: pass', 'with y as (x, z): pass', 'def x(): pass',
         'class x: pass', 'try: pass\nexcept y as x: pass', 'match y:\n    case [*x]: pass',
         '(x := 1)', 'type x = int', 'def x[T](): pass')
r['what_binds'] = [[message(scope(s)) for s in BINDS] for scope in SCOPES]

READS = ('x', 'x = x', 'x.a = 1', "f'{x}'", "f'{y:{x}}'", "t'{x}'", 'match y:\n    case x.a: pass',
         'match y:\n    case x(): pass', '[y for y in x]', '[x for x in y]; x', 'x; [x for x in y]',
         'def y(a=x): pass', '@x\ndef y(): pass', 'class y(x): pass', 'y = lambda a=x: a', 'y: int = x')
r['what_reads'] = [[message(scope(s)) for s in READS] for scope in SCOPES]

NEITHER = ('f(x=1)', 'y.x = 1', 'import x', 'import x.y', 'from y import x', 'import y as x', 'y: x',
           'y: x = 1', 'def y(a: x) -> x: pass', '[x for y in z]', '[y for y in z if x]', '[x for x in y]',
           'y = lambda: x', 'y = lambda x: x', 'def y(x): return x', 'class y: x = 1',
           'def y():\n    global x\n    x = 1', 'type y = x', '(x): int', 'global x', "'x'")
r['what_is_neither'] = [[message(scope(s)) for s in NEITHER] for scope in SCOPES]

r['an_annotation_wins_over_the_binding'] = [message(scope('x: int = 1')) for scope in SCOPES]
r['annotating_a_declared_name'] = [message(scope('global x', 'x: int')) for scope in SCOPES]
r['an_inner_scope_is_asked_first'] = [outcome(s) for s in (
    'def f():\n    y = 1\n    global y\nx = 1\nglobal x\n', 'x = 1\nglobal x\ndef f(y):\n    global y\n')]
r['a_statement_is_read_in_order'] = [message(s) for s in (
    'try: pass\nexcept: global x\nelse: x = 1\n', 'try: pass\nexcept: x = 1\nelse: global x\n',
    'for y in z: global x\nelse: x = 1\n', 'while x: global x\n', 'if y: global x\nelif x: pass\n',
    'with y as x: global x\n', 'match y:\n    case x: global x\n', 'for x in y: global x\n')]
r['nonlocal_at_module_level'] = [message(s) for s in (
    'nonlocal x\n', 'x = 1\nnonlocal x\n', 'print(x)\nnonlocal x\n')]

CONFLICTS = ('x = 1\nglobal x\n', in_class('x = 1'), in_function('x = 1'), 'def f(x):\n    global x\n')
r['a_syntax_error_comes_first'] = [outcome(s + '5 5\n') for s in CONFLICTS]
r['other_compile_errors_come_after'] = [message(s) for s in (
    'return\nx = 1\nglobal x\n', 'break\nx = 1\nglobal x\n', 'f(a=1, a=2)\nx = 1\nglobal x\n')]
r['ast_parse_raises_none_of_them'] = [
    [type(node).__name__ for node in ast.parse(s).body]
    for s in CONFLICTS + ('return\n', 'nonlocal x\n', '__debug__ = 1\n')]
outcome('def some_other_source(): pass\n')
r['a_repeated_parameter_is_located'] = outcome('x = 1\ndef f(a, a): pass\n')
r['private_names_are_quoted_as_written'] = [message(in_class(*s)) for s in (
    ('__x = 1', 'global __x'), ('_C__x = 1', 'global __x'), ('__x = 1', 'global _C__x'),
    ('def __x(self): pass', 'global __x'), ('global __x', '__x: int'))]
r['an_underscore_is_a_name'] = [message(s) for s in (
    '_ = 1\nglobal _\n', 'def _(): pass\nglobal _\n', 'print(_)\nglobal _\n', 'global _\n_ = 1\n')]

namespace = {}
exec('global x\nx = 1\nglobal x2\nclass C:\n    global x\n    x = 2\n    y = 3\n', namespace)
r['a_legal_one_still_runs'] = [namespace['x'], namespace['C'].y, hasattr(namespace['C'], 'x')]

EXPECTED = {
    'where_it_is_reported': [
        (BOUND, 2, 1, 2, 9), (USED, 1, 11, 1, 22), (ANNOTATED, 2, 7, 3, 4),
        (BOUND, 3, 5, 3, 13), (ANNOTATED, 3, 5, 3, 13), (ANNOTATED, 3, 5, 3, 15)],
    'what_binds': [[BOUND] * len(BINDS)] * 3,
    'what_reads': [[USED] * len(READS)] * 3,
    'what_is_neither': [['ok'] * len(NEITHER)] * 3,
    'an_annotation_wins_over_the_binding': [ANNOTATED] * 3,
    'annotating_a_declared_name': ['ok', ANNOTATED, ANNOTATED],
    'an_inner_scope_is_asked_first': [
        ("name 'y' is assigned to before global declaration", 3, 5, 3, 13), (BOUND, 2, 1, 2, 9)],
    'a_statement_is_read_in_order': ['ok', BOUND, 'ok', USED, 'ok', BOUND, BOUND, BOUND],
    'nonlocal_at_module_level': [
        'nonlocal declaration not allowed at module level',
        "name 'x' is assigned to before nonlocal declaration",
        "name 'x' is used prior to nonlocal declaration"],
    'a_syntax_error_comes_first': [
        ('invalid syntax', 3, 3, 3, 4), ('invalid syntax', 4, 3, 4, 4),
        ('invalid syntax', 4, 3, 4, 4), ('invalid syntax', 3, 3, 3, 4)],
    'other_compile_errors_come_after': [BOUND] * 3,
    'ast_parse_raises_none_of_them': [
        ['Assign', 'Global'], ['ClassDef'], ['FunctionDef'], ['FunctionDef'], ['Return'], ['Nonlocal'], ['Assign']],
    'a_repeated_parameter_is_located': ("duplicate argument 'a' in function definition", 2, 10, 2, 11),
    'private_names_are_quoted_as_written': [
        "name '__x' is assigned to before global declaration",
        "name '__x' is assigned to before global declaration",
        "name '_C__x' is assigned to before global declaration",
        "name '__x' is assigned to before global declaration",
        "annotated name '__x' can't be global"],
    'an_underscore_is_a_name': [
        "name '_' is assigned to before global declaration",
        "name '_' is assigned to before global declaration",
        "name '_' is used prior to global declaration", 'ok'],
    'a_legal_one_still_runs': [2, 3, False],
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

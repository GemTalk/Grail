"""A single-mode parse answers an Interactive, and compile() checks it.

``ast.parse(s, mode='single')`` and ``compile(s, f, 'single', PyCF_ONLY_AST)``
answer an ``Interactive`` root in CPython, beside ``Module`` for ``exec`` and
``Expression`` for ``eval``.  Grail's parser always builds a module body.  The
eval form was given its Expression root, but the single form was left a
Module, so ``ast.dump`` showed the wrong root and the tree had a
``type_ignores`` that Interactive does not have.

compile() checks a tree's root against the mode: ``expected Interactive node,
got Module``.  Because a single-mode parse answered a Module, Grail had to let
a Module through for ``single``.  So the exec tree compiled in single mode, and
an Interactive compiled in exec mode was not refused either: its source was
recompiled as a module.

CONTROLS are the neighbouring paths, already right: the exec and eval roots
and their refusals, and a single-mode compile of a string.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import contextlib
import io
import sys


def error(fn):
    try:
        r = fn()
    except Exception as e:
        return (type(e).__name__, str(e))
    return type(r).__name__


def shown(code, ns=None):
    """What running code prints: a single-mode code object shows the value
    of each expression statement."""
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        exec(code, {} if ns is None else ns)
    return buf.getvalue()


def _results():
    out = {}
    t = ast.parse('x', mode='single')
    out['parse: root'] = type(t).__name__
    out['parse: an ast.mod'] = isinstance(t, ast.mod)
    out['parse: Interactive fields'] = ast.Interactive._fields
    out['parse: has type_ignores'] = hasattr(t, 'type_ignores')
    out['parse: has a location'] = hasattr(t, 'lineno')
    out['parse: body'] = (type(t.body).__name__, len(t.body), type(t.body[0]).__name__)
    out['parse: statement location'] = (t.body[0].lineno, t.body[0].col_offset)
    out['dump: assignment'] = ast.dump(ast.parse('x = 1', mode='single'))
    out['dump: if'] = ast.dump(ast.parse('if x:\n  pass\n', mode='single'))
    out['dump: for'] = ast.dump(ast.parse('for i in range(3):\n  i\n', mode='single'))
    out['dump: two statements on a line'] = ast.dump(ast.parse('a = 1; b', mode='single'))
    out['walk'] = [type(n).__name__ for n in ast.walk(ast.parse('x = 1', mode='single'))]
    out['unparse'] = ast.unparse(ast.parse('x = 1', mode='single'))
    out['PyCF_ONLY_AST: root'] = type(compile('x', '<fixture>', 'single', ast.PyCF_ONLY_AST)).__name__
    out['optimize=1: root'] = type(ast.parse('x', mode='single', optimize=1)).__name__
    out['optimize=1: folded'] = ast.dump(ast.parse('__debug__', mode='single', optimize=1))
    out['tree as PyCF_ONLY_AST again: root'] = type(
        compile(t, '<fixture>', 'single', ast.PyCF_ONLY_AST)).__name__
    # compiled to code
    out['compiled: shows the value'] = shown(compile(ast.parse('1+1', mode='single'), '<fixture>', 'single'))
    out['compiled: a for shows each value'] = shown(
        compile(ast.parse('for i in range(3):\n  i\n', mode='single'), '<fixture>', 'single'))
    c = compile(ast.parse('y = 3', mode='single'), '<fixture>', 'single')
    out['compiled: code name and file'] = (c.co_name, c.co_filename)
    ns = {}
    out['compiled: an assignment shows nothing'] = shown(c, ns)
    out['compiled: and binds'] = ns.get('y')
    built = ast.fix_missing_locations(ast.Interactive(body=[ast.Expr(ast.Constant(5))]))
    out['compiled: a built tree'] = shown(compile(built, '<fixture>', 'single'))
    changed = ast.parse('z = 1\n', mode='single')
    changed.body[0].value = ast.Constant(7)
    ast.fix_missing_locations(changed)
    ns = {}
    shown(compile(changed, '<fixture>', 'single'), ns)
    out['compiled: a tree changed after the parse'] = ns.get('z')
    # the root is checked
    out['root: Module in single mode'] = error(
        lambda: compile(ast.parse('x'), '<fixture>', 'single'))
    out['root: Interactive in exec mode'] = error(
        lambda: compile(ast.parse('x', mode='single'), '<fixture>', 'exec'))
    out['root: Interactive in eval mode'] = error(
        lambda: compile(ast.parse('x', mode='single'), '<fixture>', 'eval'))
    out['root: Module in single mode, PyCF_ONLY_AST'] = error(
        lambda: compile(ast.parse('x'), '<fixture>', 'single', ast.PyCF_ONLY_AST))
    out['root: Interactive in eval mode, PyCF_ONLY_AST'] = error(
        lambda: compile(ast.parse('x', mode='single'), '<fixture>', 'eval', ast.PyCF_ONLY_AST))
    out['root: Expression in single mode'] = error(
        lambda: compile(ast.parse('x', mode='eval'), '<fixture>', 'single'))
    # controls
    out['control: exec root'] = type(ast.parse('x')).__name__
    out['control: eval root'] = type(ast.parse('x', mode='eval')).__name__
    out['control: exec tree compiled'] = shown(compile(ast.parse('w = 2\nw'), '<fixture>', 'exec'))
    out['control: eval tree compiled'] = eval(compile(ast.parse('3*4', mode='eval'), '<fixture>', 'eval'))
    out['control: Module in eval mode'] = error(
        lambda: compile(ast.parse('x'), '<fixture>', 'eval'))
    out['control: Expression in exec mode'] = error(
        lambda: compile(ast.parse('x', mode='eval'), '<fixture>', 'exec'))
    out['control: a string in single mode'] = shown(compile('2*3', '<fixture>', 'single'))
    return out


EXPECTED = {
    'parse: root': 'Interactive',
    'parse: an ast.mod': True,
    'parse: Interactive fields': ('body',),
    'parse: has type_ignores': False,
    'parse: has a location': False,
    'parse: body': ('list', 1, 'Expr'),
    'parse: statement location': (1, 0),
    'dump: assignment': "Interactive(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1))])",
    'dump: if': "Interactive(body=[If(test=Name(id='x', ctx=Load()), body=[Pass()])])",
    'dump: for': "Interactive(body=[For(target=Name(id='i', ctx=Store()), iter=Call(func=Name(id='range', ctx=Load()), args=[Constant(value=3)]), body=[Expr(value=Name(id='i', ctx=Load()))])])",
    'dump: two statements on a line': "Interactive(body=[Assign(targets=[Name(id='a', ctx=Store())], value=Constant(value=1)), Expr(value=Name(id='b', ctx=Load()))])",
    'walk': ['Interactive', 'Assign', 'Name', 'Constant', 'Store'],
    'unparse': 'x = 1',
    'PyCF_ONLY_AST: root': 'Interactive',
    'optimize=1: root': 'Interactive',
    'optimize=1: folded': 'Interactive(body=[Expr(value=Constant(value=False))])',
    'tree as PyCF_ONLY_AST again: root': 'Interactive',
    'compiled: shows the value': '2\n',
    'compiled: a for shows each value': '0\n1\n2\n',
    'compiled: code name and file': ('<module>', '<fixture>'),
    'compiled: an assignment shows nothing': '',
    'compiled: and binds': 3,
    'compiled: a built tree': '5\n',
    'compiled: a tree changed after the parse': 7,
    'root: Module in single mode': ('TypeError', 'expected Interactive node, got Module'),
    'root: Interactive in exec mode': ('TypeError', 'expected Module node, got Interactive'),
    'root: Interactive in eval mode': ('TypeError', 'expected Expression node, got Interactive'),
    'root: Module in single mode, PyCF_ONLY_AST': ('TypeError', 'expected Interactive node, got Module'),
    'root: Interactive in eval mode, PyCF_ONLY_AST': ('TypeError', 'expected Expression node, got Interactive'),
    'root: Expression in single mode': ('TypeError', 'expected Interactive node, got Expression'),
    'control: exec root': 'Module',
    'control: eval root': 'Expression',
    'control: exec tree compiled': '',
    'control: eval tree compiled': 12,
    'control: Module in eval mode': ('TypeError', 'expected Expression node, got Module'),
    'control: Expression in exec mode': ('TypeError', 'expected Module node, got Expression'),
    'control: a string in single mode': '6\n',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

"""compile(tree, f, mode, flags=PyCF_OPTIMIZED_AST) answers a new tree and checks its root.

CPython converts an AST argument to its C form and back (PyAST_obj2mod, then
PyAST_mod2obj).  So the optimised tree it answers is new in every node, and
the caller's tree is left as it was.  Grail folded ``__debug__`` in the
caller's tree and answered that same tree.  A second compile of the same
tree at another optimize level then found it folded already, to the first
level's value.

obj2mod also checks the root against the mode: ``expected Expression node,
got Module``.  Grail checked it when compiling a tree to code, but not on
this path, so it folded the wrong tree and answered it.

CONTROLS are the neighbouring paths, already right: PyCF_ONLY_AST, which
also answers a new, root-checked tree in 3.14, and an AST compiled to code.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import sys

SRC = 'if __debug__:\n    x = f(1, *a, k=2)\nassert y, "m"\n'


# CPython's parser makes one instance of each context and operator, and
# mod2obj hands those back, so they are the nodes an answer shares.
SINGLETONS = (ast.expr_context, ast.boolop, ast.operator, ast.unaryop, ast.cmpop)


def nodes(tree):
    return [n for n in ast.walk(tree) if not isinstance(n, SINGLETONS)]


def shares_no_node(a, b):
    ids = {id(n) for n in nodes(a)}
    return not any(id(n) in ids for n in nodes(b))


def debug_value(tree):
    test = tree.body[0].test
    return test.value if isinstance(test, ast.Constant) else type(test).__name__


def error(fn):
    try:
        r = fn()
    except Exception as e:
        return (type(e).__name__, str(e))
    return type(r).__name__


def _results():
    out = {}
    t = ast.parse(SRC)
    before = ast.dump(t, include_attributes=True)
    o = compile(t, '<fixture>', 'exec', flags=ast.PyCF_OPTIMIZED_AST)
    out['answer is a Module'] = type(o).__name__
    out['answer is not the argument'] = o is not t
    out['answer shares no node but the singletons'] = shares_no_node(t, o)
    out['argument unchanged'] = ast.dump(t, include_attributes=True) == before
    out['argument still has the Name'] = debug_value(t)
    out['answer folded'] = debug_value(o)
    out['answer keeps the location'] = (o.body[0].test.lineno, o.body[0].test.col_offset,
                                        o.body[0].test.end_lineno, o.body[0].test.end_col_offset)
    out['answer keeps the rest'] = ast.dump(o.body[0].body[0])
    # one tree compiled at each level, in turn
    for level in (-1, 0, 1, 2, 0):
        r = compile(t, '<fixture>', 'exec', flags=ast.PyCF_OPTIMIZED_AST, optimize=level)
        out['optimize=%d folds to' % level] = debug_value(r)
    out['argument unchanged after five'] = ast.dump(t, include_attributes=True) == before
    # a tree changed after the parse keeps the change
    t2 = ast.parse(SRC)
    t2.body[0].body[0].targets[0].id = 'changed'
    o2 = compile(t2, '<fixture>', 'exec', flags=ast.PyCF_OPTIMIZED_AST)
    out['changed tree: answer keeps the change'] = o2.body[0].body[0].targets[0].id
    out['changed tree: argument unchanged'] = debug_value(t2)
    # a built tree
    built = ast.fix_missing_locations(ast.Module(
        body=[ast.Expr(ast.Name('__debug__', ast.Load()))], type_ignores=[]))
    o3 = compile(built, '<fixture>', 'exec', flags=ast.PyCF_OPTIMIZED_AST)
    out['built tree: answer folded'] = ast.dump(o3.body[0].value)
    out['built tree: argument unchanged'] = ast.dump(built.body[0].value)
    # an Expression tree in eval mode
    e = ast.parse('__debug__ and x', mode='eval')
    oe = compile(e, '<fixture>', 'eval', flags=ast.PyCF_OPTIMIZED_AST)
    out['eval: answer'] = ast.dump(oe)
    out['eval: argument unchanged'] = ast.dump(e)
    # the root is checked
    out['root: Module in eval mode'] = error(
        lambda: compile(ast.parse('1'), '<fixture>', 'eval', flags=ast.PyCF_OPTIMIZED_AST))
    out['root: Expression in exec mode'] = error(
        lambda: compile(ast.parse('1', mode='eval'), '<fixture>', 'exec', flags=ast.PyCF_OPTIMIZED_AST))
    out['root: Interactive in exec mode'] = error(
        lambda: compile(ast.Interactive(body=[]), '<fixture>', 'exec', flags=ast.PyCF_OPTIMIZED_AST))
    out['root: Expression in exec mode, optimize=2'] = error(
        lambda: compile(ast.parse('1', mode='eval'), '<fixture>', 'exec',
                        flags=ast.PyCF_OPTIMIZED_AST, optimize=2))
    # controls
    t3 = ast.parse(SRC)
    r3 = compile(t3, '<fixture>', 'exec', flags=ast.PyCF_ONLY_AST)
    out['control: ONLY_AST answers a Module'] = type(r3).__name__
    out['control: ONLY_AST leaves the Name'] = debug_value(r3)
    out['control: ONLY_AST root'] = error(
        lambda: compile(ast.parse('1'), '<fixture>', 'eval', flags=ast.PyCF_ONLY_AST))
    code = compile(ast.parse('z = 6 * 7'), '<fixture>', 'exec')
    ns = {}
    exec(code, ns)
    out['control: compiled to code'] = ns['z']
    out['control: code root'] = error(
        lambda: compile(ast.parse('1'), '<fixture>', 'eval'))
    return out


EXPECTED = {
    'answer is a Module': 'Module',
    'answer is not the argument': True,
    'answer shares no node but the singletons': True,
    'argument unchanged': True,
    'argument still has the Name': 'Name',
    'answer folded': True,
    'answer keeps the location': (1, 3, 1, 12),
    'answer keeps the rest': "Assign(targets=[Name(id='x', ctx=Store())], value=Call(func=Name(id='f', ctx=Load()), args=[Constant(value=1), Starred(value=Name(id='a', ctx=Load()), ctx=Load())], keywords=[keyword(arg='k', value=Constant(value=2))]))",
    'optimize=-1 folds to': True,
    'optimize=0 folds to': True,
    'optimize=1 folds to': False,
    'optimize=2 folds to': False,
    'argument unchanged after five': True,
    'changed tree: answer keeps the change': 'changed',
    'changed tree: argument unchanged': 'Name',
    'built tree: answer folded': 'Constant(value=True)',
    'built tree: argument unchanged': "Name(id='__debug__', ctx=Load())",
    'eval: answer': "Expression(body=BoolOp(op=And(), values=[Constant(value=True), Name(id='x', ctx=Load())]))",
    'eval: argument unchanged': "Expression(body=BoolOp(op=And(), values=[Name(id='__debug__', ctx=Load()), Name(id='x', ctx=Load())]))",
    'root: Module in eval mode': ('TypeError', 'expected Expression node, got Module'),
    'root: Expression in exec mode': ('TypeError', 'expected Module node, got Expression'),
    'root: Interactive in exec mode': ('TypeError', 'expected Module node, got Interactive'),
    'root: Expression in exec mode, optimize=2': ('TypeError', 'expected Module node, got Expression'),
    'control: ONLY_AST answers a Module': 'Module',
    'control: ONLY_AST leaves the Name': 'Name',
    'control: ONLY_AST root': ('TypeError', 'expected Expression node, got Module'),
    'control: compiled to code': 42,
    'control: code root': ('TypeError', 'expected Expression node, got Module'),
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

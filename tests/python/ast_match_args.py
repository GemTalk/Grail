"""ast node classes carry CPython's __match_args__.

Every ast class in CPython has its own ``__match_args__``: () on AST and on
the categories (expr, stmt, ...), and a node's ``_fields`` on the node, so a
class pattern can name the fields by position -- ``case ast.BinOp(left, op,
right):``.  Grail's classes had none, so any such pattern raised ``TypeError:
BinOp() accepts 0 positional sub-patterns (3 given)``.  traceback's caret
anchors are found by exactly such a match (CPython's
_extract_caret_anchors_from_line_segment).

The classes checked are CPython 3.14's, less its deprecated leftovers
(AugLoad, AugStore, ExtSlice, Index, Param, Suite, slice).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import ast
import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


NAMES = '''
AST Add And AnnAssign Assert Assign AsyncFor AsyncFunctionDef AsyncWith
Attribute AugAssign Await BinOp BitAnd BitOr BitXor BoolOp Break Call
ClassDef Compare Constant Continue Del Delete Dict DictComp Div Eq
ExceptHandler Expr Expression FloorDiv For FormattedValue FunctionDef
FunctionType GeneratorExp Global Gt GtE If IfExp Import ImportFrom In
Interactive Interpolation Invert Is IsNot JoinedStr LShift Lambda List
ListComp Load Lt LtE MatMult Match MatchAs MatchClass MatchMapping MatchOr
MatchSequence MatchSingleton MatchStar MatchValue Mod Module Mult Name
NamedExpr Nonlocal Not NotEq NotIn Or ParamSpec Pass Pow RShift Raise
Return Set SetComp Slice Starred Store Sub Subscript TemplateStr Try
TryStar Tuple TypeAlias TypeIgnore TypeVar TypeVarTuple UAdd USub UnaryOp
While With Yield YieldFrom alias arg arguments boolop cmpop comprehension
excepthandler expr expr_context keyword match_case mod operator pattern
stmt type_ignore type_param unaryop withitem
'''.split()


def every_class():
    return {n: getattr(getattr(ast, n), '__match_args__', 'absent')
            for n in NAMES}


def each_class_owns_its_own():
    return sorted(n for n in NAMES
                  if '__match_args__' not in vars(getattr(ast, n)))


def first_statement(source):
    return ast.parse(source).body[0]


def binop():
    match first_statement('a + 1'):
        case ast.Expr(ast.BinOp(left, op, right)):
            return [type(left).__name__, type(op).__name__, type(right).__name__]
    return 'no match'


def call():
    match first_statement('f(x, y=2)'):
        case ast.Expr(ast.Call(ast.Name(name), args, keywords)):
            return [name, len(args), [k.arg for k in keywords]]
    return 'no match'


def subscript_and_attribute():
    match first_statement('d.items[0]'):
        case ast.Expr(ast.Subscript(ast.Attribute(ast.Name(base), attr), index)):
            return [base, attr, index.value]
    return 'no match'


def assignment():
    match first_statement('x = y = 3'):
        case ast.Assign([ast.Name(a), ast.Name(b)], ast.Constant(value)):
            return [a, b, value]
    return 'no match'


def a_hand_built_node():
    node = ast.BinOp(ast.Name('a'), ast.Add(), ast.Constant(1))
    match node:
        case ast.BinOp(ast.Name(name), ast.Add(), ast.Constant(value)):
            return [name, value]
    return 'no match'


def a_category_takes_no_positional_pattern():
    match first_statement('pass'):
        case ast.stmt(x):
            return 'matched %r' % (x,)
    return 'no match'


def too_many_sub_patterns():
    match first_statement('name'):
        case ast.Expr(ast.Name(a, b, c)):
            return 'matched'
    return 'no match'


def keyword_patterns_still_work():
    match first_statement('n = 1'):
        case ast.Assign(targets=[ast.Name(id=name)], value=ast.Constant(value=v)):
            return [name, v]
    return 'no match'


CASES = [
    every_class,
    each_class_owns_its_own,
    binop,
    call,
    subscript_and_attribute,
    assignment,
    a_hand_built_node,
    a_category_takes_no_positional_pattern,
    too_many_sub_patterns,
    keyword_patterns_still_work,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'every_class': {'AST': (), 'Add': (), 'And': (), 'AnnAssign': ('target', 'annotation', 'value', 'simple'), 'Assert': ('test', 'msg'), 'Assign': ('targets', 'value', 'type_comment'), 'AsyncFor': ('target', 'iter', 'body', 'orelse', 'type_comment'), 'AsyncFunctionDef': ('name', 'args', 'body', 'decorator_list', 'returns', 'type_comment', 'type_params'), 'AsyncWith': ('items', 'body', 'type_comment'), 'Attribute': ('value', 'attr', 'ctx'), 'AugAssign': ('target', 'op', 'value'), 'Await': ('value',), 'BinOp': ('left', 'op', 'right'), 'BitAnd': (), 'BitOr': (), 'BitXor': (), 'BoolOp': ('op', 'values'), 'Break': (), 'Call': ('func', 'args', 'keywords'), 'ClassDef': ('name', 'bases', 'keywords', 'body', 'decorator_list', 'type_params'), 'Compare': ('left', 'ops', 'comparators'), 'Constant': ('value', 'kind'), 'Continue': (), 'Del': (), 'Delete': ('targets',), 'Dict': ('keys', 'values'), 'DictComp': ('key', 'value', 'generators'), 'Div': (), 'Eq': (), 'ExceptHandler': ('type', 'name', 'body'), 'Expr': ('value',), 'Expression': ('body',), 'FloorDiv': (), 'For': ('target', 'iter', 'body', 'orelse', 'type_comment'), 'FormattedValue': ('value', 'conversion', 'format_spec'), 'FunctionDef': ('name', 'args', 'body', 'decorator_list', 'returns', 'type_comment', 'type_params'), 'FunctionType': ('argtypes', 'returns'), 'GeneratorExp': ('elt', 'generators'), 'Global': ('names',), 'Gt': (), 'GtE': (), 'If': ('test', 'body', 'orelse'), 'IfExp': ('test', 'body', 'orelse'), 'Import': ('names',), 'ImportFrom': ('module', 'names', 'level'), 'In': (), 'Interactive': ('body',), 'Interpolation': ('value', 'str', 'conversion', 'format_spec'), 'Invert': (), 'Is': (), 'IsNot': (), 'JoinedStr': ('values',), 'LShift': (), 'Lambda': ('args', 'body'), 'List': ('elts', 'ctx'), 'ListComp': ('elt', 'generators'), 'Load': (), 'Lt': (), 'LtE': (), 'MatMult': (), 'Match': ('subject', 'cases'), 'MatchAs': ('pattern', 'name'), 'MatchClass': ('cls', 'patterns', 'kwd_attrs', 'kwd_patterns'), 'MatchMapping': ('keys', 'patterns', 'rest'), 'MatchOr': ('patterns',), 'MatchSequence': ('patterns',), 'MatchSingleton': ('value',), 'MatchStar': ('name',), 'MatchValue': ('value',), 'Mod': (), 'Module': ('body', 'type_ignores'), 'Mult': (), 'Name': ('id', 'ctx'), 'NamedExpr': ('target', 'value'), 'Nonlocal': ('names',), 'Not': (), 'NotEq': (), 'NotIn': (), 'Or': (), 'ParamSpec': ('name', 'default_value'), 'Pass': (), 'Pow': (), 'RShift': (), 'Raise': ('exc', 'cause'), 'Return': ('value',), 'Set': ('elts',), 'SetComp': ('elt', 'generators'), 'Slice': ('lower', 'upper', 'step'), 'Starred': ('value', 'ctx'), 'Store': (), 'Sub': (), 'Subscript': ('value', 'slice', 'ctx'), 'TemplateStr': ('values',), 'Try': ('body', 'handlers', 'orelse', 'finalbody'), 'TryStar': ('body', 'handlers', 'orelse', 'finalbody'), 'Tuple': ('elts', 'ctx'), 'TypeAlias': ('name', 'type_params', 'value'), 'TypeIgnore': ('lineno', 'tag'), 'TypeVar': ('name', 'bound', 'default_value'), 'TypeVarTuple': ('name', 'default_value'), 'UAdd': (), 'USub': (), 'UnaryOp': ('op', 'operand'), 'While': ('test', 'body', 'orelse'), 'With': ('items', 'body', 'type_comment'), 'Yield': ('value',), 'YieldFrom': ('value',), 'alias': ('name', 'asname'), 'arg': ('arg', 'annotation', 'type_comment'), 'arguments': ('posonlyargs', 'args', 'vararg', 'kwonlyargs', 'kw_defaults', 'kwarg', 'defaults'), 'boolop': (), 'cmpop': (), 'comprehension': ('target', 'iter', 'ifs', 'is_async'), 'excepthandler': (), 'expr': (), 'expr_context': (), 'keyword': ('arg', 'value'), 'match_case': ('pattern', 'guard', 'body'), 'mod': (), 'operator': (), 'pattern': (), 'stmt': (), 'type_ignore': (), 'type_param': (), 'unaryop': (), 'withitem': ('context_expr', 'optional_vars')},
    'each_class_owns_its_own': [],
    'binop': ['Name', 'Add', 'Constant'],
    'call': ['f', 1, ['y']],
    'subscript_and_attribute': ['d', 'items', 0],
    'assignment': ['x', 'y', 3],
    'a_hand_built_node': ['a', 1],
    'a_category_takes_no_positional_pattern': 'raised TypeError: stmt() accepts 0 positional sub-patterns (1 given)',
    'too_many_sub_patterns': 'raised TypeError: Name() accepts 2 positional sub-patterns (3 given)',
    'keyword_patterns_still_work': ['n', 1],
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

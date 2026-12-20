"""repr() of an AST node stops three nodes deep, as CPython 3.14's does.

CPython 3.14 (ast_repr_max_depth in Python/Python-ast.c) shows three levels
of nodes and then ``Name(...)``.  A list or tuple field shows its first and
last items only, ``[first, ..., last]``, and a node met again inside its own
repr shows as ``List(...)``.  Every field in ``type(node)._fields`` is read,
so a node missing a required field raises AttributeError.

Grail's repr printed the whole tree, every item of every list, and left out
any field the node lacked.  So ``repr(ast.parse('x'))`` read ``ctx=Load()``
where CPython reads ``ctx=Load(...)``, a big tree printed as a page, and a
node containing itself recursed until the stack ran out.

The cycle guard is per thread, as CPython's Py_ReprEnter is: a repr of the
same node in another thread is not a recursion.

CONTROLS are what the change must leave alone: ast.dump, str(), and the
values a field holds that are not nodes.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import sys
import threading
import warnings


def r(make):
    try:
        return repr(make())
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class My(ast.Name):
    pass


class Renamed(ast.Name):
    pass


Renamed.__name__ = 'NewName'


class NoFields(ast.AST):
    pass


class Pair(ast.AST):
    _fields = ['p', 'q']


class L(list):
    pass


class T(tuple):
    pass


class Boom:
    def __repr__(self):
        raise ValueError('no repr')


class OtherThread:
    """A value whose repr asks another thread for the repr of its node."""

    def __init__(self):
        self.node = None
        self.started = False

    def __repr__(self):
        if self.started:
            return 'inner'
        self.started = True
        box = []
        t = threading.Thread(target=lambda: box.append(repr(self.node)))
        t.start()
        t.join()
        return '<%s>' % box[0]


def _results():
    out = {}
    # three levels of nodes, then Name(...)
    out['parse x'] = r(lambda: ast.parse('x'))
    out['expression root'] = r(lambda: ast.parse('x', mode='eval'))
    out['annotated assign'] = r(lambda: ast.parse('x: int = 1'))
    out['function'] = r(lambda: ast.parse('def f(a, *, b=1): return [x for x in y if x]'))
    out['class with a type parameter'] = r(lambda: ast.parse('class C[T]: pass').body[0])
    out['f-string'] = r(lambda: ast.parse('f"a{b!r:>{w}}"').body[0].value)
    out['four Constants deep'] = r(lambda: ast.Constant(ast.Constant(ast.Constant(ast.Constant(1)))))
    out['a node at depth one'] = r(lambda: ast.parse('x', mode='eval').body.ctx)
    # a list or tuple shows its first and last items
    out['four arguments'] = r(lambda: ast.parse('f(a, b, c, d)'))
    out['three statements'] = r(lambda: ast.parse('a = 1\nb = 2\nc = 3'))
    out['two statements'] = r(lambda: ast.parse('a = 1\nb = 2'))
    out['import of two names'] = r(lambda: ast.parse('import a.b as c, d'))
    out['empty list fields'] = r(lambda: ast.Call(ast.Name('f'), [], []))
    out['empty tuple value'] = r(lambda: ast.Constant(()))
    out['one-item tuple value'] = r(lambda: ast.Constant((1,)))
    out['three-item tuple value'] = r(lambda: ast.Constant((1, 2, 3)))
    out['two-item list value'] = r(lambda: ast.Constant([1, 2]))
    out['five-item list value'] = r(lambda: ast.Constant(list(range(5))))
    out['three-node Tuple'] = r(lambda: ast.Tuple([ast.Constant(1), ast.Constant(2),
                                                   ast.Constant(3)], ast.Load()))
    out['a node in a list value'] = r(lambda: ast.Constant([ast.Name('a'), 2, 3]))
    out['a node in a nested list starts again'] = r(lambda: ast.Constant([[ast.Name('a')]]))
    out['one-node tuple value'] = r(lambda: ast.Constant((ast.Name('a'),)))
    out['two-node tuple value'] = r(lambda: ast.Constant((ast.Name('a'), ast.Name('b'))))
    out['list subclass'] = r(lambda: ast.Constant(L([1, 2, 3])))
    out['tuple subclass'] = r(lambda: ast.Constant(T((1, 2, 3))))
    out['tuple field of nodes'] = r(lambda: Pair(p=1, q=(ast.Pass(), ast.Pass())))
    out['repr of a list of nodes'] = r(lambda: ast.parse('x').body)
    # every field is read
    with warnings.catch_warnings():
        # 3.14 warns that 3.15 will refuse the missing argument
        warnings.simplefilter('ignore', DeprecationWarning)
        out['missing required field'] = r(lambda: ast.Name())
    out['optional fields read None'] = r(lambda: ast.arguments())
    out['MatchSingleton None'] = r(lambda: ast.MatchSingleton(None))
    out['no fields: Load'] = r(lambda: ast.Load())
    out['no fields: Pass'] = r(lambda: ast.Pass())
    out['no fields: user class'] = r(lambda: NoFields())
    out['user subclass'] = r(lambda: My('q', ast.Load()))
    out['renamed subclass'] = r(lambda: Renamed('q'))
    n = ast.Name('x')
    n._fields = ('zz',)
    out['an instance _fields is not read'] = r(lambda: n)
    out['Constant values'] = [r(lambda: ast.Constant(v)) for v in (1j, b'x', ..., 's', None)]
    # a node met again shows as Name(...)
    a = ast.List([], ast.Load())
    a.elts.append(a)
    out['list containing itself'] = r(lambda: a)
    b = ast.List([], ast.Load())
    c = ast.List([b], ast.Load())
    b.elts.append(c)
    out['two lists containing each other'] = r(lambda: b)
    out['a list holding the cycle twice'] = r(lambda: [b, b])
    other = OtherThread()
    t = ast.Constant(other)
    other.node = t
    out['another thread is not a recursion'] = r(lambda: t)
    bad = ast.Constant(Boom())
    out['a field whose repr raises'] = r(lambda: bad)
    bad.value = 1
    out['the guard is gone after it raised'] = r(lambda: bad)
    # controls
    out['dump'] = ast.dump(ast.parse('f(a, b, c, d)'))
    out['dump indented'] = ast.dump(ast.parse('x = [1, 2, 3]'), indent=1)
    tree = ast.parse('a = 1\nb = 2\nc = 3')
    out['str is repr'] = str(tree) == repr(tree)
    return out


EXPECTED = {
    'parse x': "Module(body=[Expr(value=Name(id='x', ctx=Load(...)))], type_ignores=[])",
    'expression root': "Expression(body=Name(id='x', ctx=Load()))",
    'annotated assign': "Module(body=[AnnAssign(target=Name(id='x', ctx=Store(...)), annotation=Name(id='int', ctx=Load(...)), value=Constant(value=1, kind=None), simple=1)], type_ignores=[])",
    'function': "Module(body=[FunctionDef(name='f', args=arguments(posonlyargs=[], args=[arg(...)], vararg=None, kwonlyargs=[arg(...)], kw_defaults=[Constant(...)], kwarg=None, defaults=[]), body=[Return(value=ListComp(...))], decorator_list=[], returns=None, type_comment=None, type_params=[])], type_ignores=[])",
    'class with a type parameter': "ClassDef(name='C', bases=[], keywords=[], body=[Pass()], decorator_list=[], type_params=[TypeVar(name='T', bound=None, default_value=None)])",
    'f-string': "JoinedStr(values=[Constant(value='a', kind=None), FormattedValue(value=Name(id='b', ctx=Load(...)), conversion=114, format_spec=JoinedStr(values=[Constant(...), FormattedValue(...)]))])",
    'four Constants deep': 'Constant(value=Constant(value=Constant(value=Constant(...), kind=None), kind=None), kind=None)',
    'a node at depth one': 'Load()',
    'four arguments': 'Module(body=[Expr(value=Call(func=Name(...), args=[Name(...), ..., Name(...)], keywords=[]))], type_ignores=[])',
    'three statements': "Module(body=[Assign(targets=[Name(id='a', ctx=Store(...))], value=Constant(value=1, kind=None), type_comment=None), ..., Assign(targets=[Name(id='c', ctx=Store(...))], value=Constant(value=3, kind=None), type_comment=None)], type_ignores=[])",
    'two statements': "Module(body=[Assign(targets=[Name(id='a', ctx=Store(...))], value=Constant(value=1, kind=None), type_comment=None), Assign(targets=[Name(id='b', ctx=Store(...))], value=Constant(value=2, kind=None), type_comment=None)], type_ignores=[])",
    'import of two names': "Module(body=[Import(names=[alias(name='a.b', asname='c'), alias(name='d', asname=None)])], type_ignores=[])",
    'empty list fields': "Call(func=Name(id='f', ctx=Load()), args=[], keywords=[])",
    'empty tuple value': 'Constant(value=(), kind=None)',
    'one-item tuple value': 'Constant(value=(1), kind=None)',
    'three-item tuple value': 'Constant(value=(1, ..., 3), kind=None)',
    'two-item list value': 'Constant(value=[1, 2], kind=None)',
    'five-item list value': 'Constant(value=[0, ..., 4], kind=None)',
    'three-node Tuple': 'Tuple(elts=[Constant(value=1, kind=None), ..., Constant(value=3, kind=None)], ctx=Load())',
    'a node in a list value': "Constant(value=[Name(id='a', ctx=Load()), ..., 3], kind=None)",
    'a node in a nested list starts again': "Constant(value=[[Name(id='a', ctx=Load())]], kind=None)",
    'one-node tuple value': "Constant(value=(Name(id='a', ctx=Load())), kind=None)",
    'two-node tuple value': "Constant(value=(Name(id='a', ctx=Load()), Name(id='b', ctx=Load())), kind=None)",
    'list subclass': 'Constant(value=[1, ..., 3], kind=None)',
    'tuple subclass': 'Constant(value=(1, ..., 3), kind=None)',
    'tuple field of nodes': 'Pair(p=1, q=(Pass(), Pass()))',
    'repr of a list of nodes': "[Expr(value=Name(id='x', ctx=Load()))]",
    'missing required field': "AttributeError: 'Name' object has no attribute 'id'",
    'optional fields read None': 'arguments(posonlyargs=[], args=[], vararg=None, kwonlyargs=[], kw_defaults=[], kwarg=None, defaults=[])',
    'MatchSingleton None': 'MatchSingleton(value=None)',
    'no fields: Load': 'Load()',
    'no fields: Pass': 'Pass()',
    'no fields: user class': 'NoFields()',
    'user subclass': "My(id='q', ctx=Load())",
    'renamed subclass': "NewName(id='q', ctx=Load())",
    'an instance _fields is not read': "Name(id='x', ctx=Load())",
    'Constant values': ['Constant(value=1j, kind=None)', "Constant(value=b'x', kind=None)", 'Constant(value=Ellipsis, kind=None)', "Constant(value='s', kind=None)", 'Constant(value=None, kind=None)'],
    'list containing itself': 'List(elts=[List(...)], ctx=Load())',
    'two lists containing each other': 'List(elts=[List(elts=[List(...)], ctx=Load())], ctx=Load())',
    'a list holding the cycle twice': '[List(elts=[List(elts=[List(...)], ctx=Load())], ctx=Load()), List(elts=[List(elts=[List(...)], ctx=Load())], ctx=Load())]',
    'another thread is not a recursion': 'Constant(value=<Constant(value=inner, kind=None)>, kind=None)',
    'a field whose repr raises': 'ValueError: no repr',
    'the guard is gone after it raised': 'Constant(value=1, kind=None)',
    'dump': "Module(body=[Expr(value=Call(func=Name(id='f', ctx=Load()), args=[Name(id='a', ctx=Load()), Name(id='b', ctx=Load()), Name(id='c', ctx=Load()), Name(id='d', ctx=Load())]))])",
    'dump indented': "Module(\n body=[\n  Assign(\n   targets=[\n    Name(id='x', ctx=Store())],\n   value=List(\n    elts=[\n     Constant(value=1),\n     Constant(value=2),\n     Constant(value=3)],\n    ctx=Load()))])",
    'str is repr': True,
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

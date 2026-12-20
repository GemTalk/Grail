"""An annotation that is never evaluated makes no closure cell.

In ``def foo(): outer = 1; def bar(): inner: outer = 1``, CPython does not
make bar a closure over foo's outer.  The annotation of a variable in a
function body is never evaluated, and under ``from __future__ import
annotations`` no annotation is.  Grail counted every name an annotation
reads as a read of the scope, so bar had ``__closure__`` set, ``('outer',)``
as its co_freevars and outer in its locals() (test_future_stmt's
test_annotations_symbol_table_pass).

Without the future import, CPython's symbol table still walks a function's
variable annotation, in a block of its own, so a name read in a scope
nested inside the annotation does count: a lambda's body, and a
comprehension's element, conditions and later iterables -- though not its
first iterable, which is evaluated around it.  An annotation that IS
evaluated (a parameter's, a return's, a class body's) keeps its reads, and
so does the value and the target of the annotated assignment.

Each case is run with and without the future import.  For each it records
whether bar has a closure, bar's co_freevars and bar's locals().  The second
group checks that the annotations which are evaluated still see the
enclosing function's variables.

Not checked: co_cellvars, which Grail's code objects do not have (#1698).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import types

FUTURE = 'from __future__ import annotations\n'

TEMPLATE = """{future}def foo():
    outer = int
    z = ()
    ns = types.SimpleNamespace()
    d = {{}}
    def bar():
{body}
        return sorted(locals())
    return bar
"""

CASES = {
    'name': 'inner: outer = 1',
    'no value': 'inner: outer',
    'subscript': 'inner: list[outer] = 1',
    'call': 'inner: outer() = 1',
    'value reads': 'inner: int = outer',
    'lambda body': 'inner: (lambda: outer) = 1',
    'lambda default': 'inner: (lambda a=outer: a) = 1',
    'comprehension first iterable': 'inner: [y for y in outer] = 1',
    'comprehension element': 'inner: [outer for y in z] = 1',
    'comprehension condition': 'inner: [y for y in z if outer] = 1',
    'comprehension later iterable': 'inner: [y for y in z for w in outer] = 1',
    'comprehension target attribute': 'inner: [y for outer.a in z] = 1',
    'comprehension binds it': 'inner: [outer for outer in z] = 1',
    'dict comprehension': 'inner: {k: outer for k in z} = 1',
    'generator expression': 'inner: (outer for y in z) = 1',
    'nested comprehension element': 'inner: [[outer for w in y] for y in z] = 1',
    'nested comprehension first iterable': 'inner: [[w for w in outer] for y in z] = 1',
    'lambda in comprehension': 'inner: [lambda: outer for y in z] = 1',
    'attribute target': 'ns.attr: outer = 1',
    'subscript target': 'd[outer]: int = 1',
    'parenthesized target': '(inner): outer = 1',
    'inside if': 'if z is not None:\n    inner: outer = 1',
    'inside loop': 'for i in range(1):\n    inner: outer = 1',
    'class body': 'class C:\n    v: outer',
}


def shape(future, body):
    ns = {'types': types}
    lines = ''.join('        ' + line + '\n' for line in body.split('\n'))
    exec(TEMPLATE.format(future=future, body=lines.rstrip('\n')), ns)
    bar = ns['foo']()
    return (bar.__closure__ is None, bar.__code__.co_freevars, bar())


def names(annotations):
    return {k: getattr(v, '__name__', v) for k, v in annotations.items()}


EVALUATED = """{future}def foo():
    outer = int
    def mid():
        def bar(a: outer) -> outer: pass
        class C:
            v: outer
        return bar, C
    return mid
"""


def evaluated(future):
    ns = {}
    exec(EVALUATED.format(future=future), ns)
    mid = ns['foo']()
    bar, cls = mid()
    return (mid.__closure__ is None, mid.__code__.co_freevars,
            names(bar.__annotations__), names(cls.__annotations__))


def unevaluated():
    def bar():
        inner: no_such_name = 1
        other: no_such_name
        return inner
    return bar()


def _results():
    out = {}
    for prefix, future in (('', ''), ('future ', FUTURE)):
        for name, body in CASES.items():
            out[prefix + name] = shape(future, body)
        out[prefix + 'evaluated annotations'] = evaluated(future)
    out['unevaluated name'] = unevaluated()
    return out


EXPECTED = {
    'name': (True, (), ['inner']),
    'no value': (True, (), []),
    'subscript': (True, (), ['inner']),
    'call': (True, (), ['inner']),
    'value reads': (False, ('outer',), ['inner', 'outer']),
    'lambda body': (False, ('outer',), ['inner', 'outer']),
    'lambda default': (True, (), ['inner']),
    'comprehension first iterable': (True, (), ['inner']),
    'comprehension element': (False, ('outer',), ['inner', 'outer']),
    'comprehension condition': (False, ('outer',), ['inner', 'outer']),
    'comprehension later iterable': (False, ('outer',), ['inner', 'outer']),
    'comprehension target attribute': (False, ('outer',), ['inner', 'outer']),
    'comprehension binds it': (True, (), ['inner']),
    'dict comprehension': (False, ('outer',), ['inner', 'outer']),
    'generator expression': (False, ('outer',), ['inner', 'outer']),
    'nested comprehension element': (False, ('outer',), ['inner', 'outer']),
    'nested comprehension first iterable': (False, ('outer',), ['inner', 'outer']),
    'lambda in comprehension': (False, ('outer',), ['inner', 'outer']),
    'attribute target': (False, ('ns',), ['ns']),
    'subscript target': (False, ('d', 'outer'), ['d', 'outer']),
    'parenthesized target': (True, (), ['inner']),
    'inside if': (False, ('z',), ['inner', 'z']),
    'inside loop': (True, (), ['i', 'inner']),
    'class body': (False, ('outer',), ['C', 'outer']),
    'evaluated annotations': (False, ('outer',), {'a': 'int', 'return': 'int'}, {'v': 'int'}),
    'future name': (True, (), ['inner']),
    'future no value': (True, (), []),
    'future subscript': (True, (), ['inner']),
    'future call': (True, (), ['inner']),
    'future value reads': (False, ('outer',), ['inner', 'outer']),
    'future lambda body': (True, (), ['inner']),
    'future lambda default': (True, (), ['inner']),
    'future comprehension first iterable': (True, (), ['inner']),
    'future comprehension element': (True, (), ['inner']),
    'future comprehension condition': (True, (), ['inner']),
    'future comprehension later iterable': (True, (), ['inner']),
    'future comprehension target attribute': (True, (), ['inner']),
    'future comprehension binds it': (True, (), ['inner']),
    'future dict comprehension': (True, (), ['inner']),
    'future generator expression': (True, (), ['inner']),
    'future nested comprehension element': (True, (), ['inner']),
    'future nested comprehension first iterable': (True, (), ['inner']),
    'future lambda in comprehension': (True, (), ['inner']),
    'future attribute target': (False, ('ns',), ['ns']),
    'future subscript target': (False, ('d', 'outer'), ['d', 'outer']),
    'future parenthesized target': (True, (), ['inner']),
    'future inside if': (False, ('z',), ['inner', 'z']),
    'future inside loop': (True, (), ['i', 'inner']),
    'future class body': (True, (), ['C']),
    'future evaluated annotations': (True, (), {'a': 'outer', 'return': 'outer'}, {'v': 'outer'}),
    'unevaluated name': 1,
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

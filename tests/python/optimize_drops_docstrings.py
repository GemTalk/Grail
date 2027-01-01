"""Docstrings and the optimize level (issue #3877).  compile(..., optimize=2)
drops every docstring, as ``python -OO`` does: a module's, a function's, and
also a class's and a method's, which Grail kept.

Run with --emit to print EXPECTED from CPython.
"""
import sys

r = {}


SOURCES = {
    'module': ('"doc"\nx = 1\n', '__doc__'),
    'function': ('def f():\n    "doc"\n    return 1\n', '(f.__doc__, f())'),
    'nested function': ('def f():\n    def g():\n        "doc"\n    return g\n', 'f().__doc__'),
    'class': ('class C:\n    "doc"\n    x = 1\n', '(C.__doc__, C().__doc__, C.x)'),
    'class with only a docstring': ('class C:\n    "doc"\n', 'C.__doc__'),
    'class without one': ('class C:\n    x = 1\n', 'C.__doc__'),
    'assigned __doc__': ('class C:\n    __doc__ = "doc"\n', 'C.__doc__'),
    'assigned after a docstring': ('class C:\n    "doc"\n    __doc__ = "other"\n', 'C.__doc__'),
    'method': ('class C:\n    def m(self):\n        "doc"\n        return 1\n',
               '(C.m.__doc__, C().m.__doc__, C().m())'),
    'static and class methods': (
        'class C:\n    @staticmethod\n    def s():\n        "s"\n'
        '    @classmethod\n    def c(cls):\n        "c"\n', '(C.s.__doc__, C.c.__doc__)'),
    'property': ('class C:\n    @property\n    def p(self):\n        "doc"\n        return 1\n',
                 '(C.p.__doc__, C().p)'),
    'async method and generator': (
        'class C:\n    async def a(self):\n        "a"\n    def g(self):\n        "g"\n        yield 1\n',
        '(C.a.__doc__, C.g.__doc__, list(C().g()))'),
    'nested class': ('class C:\n    "c"\n    class D:\n        "d"\n        def m(self):\n            "m"\n',
                     '(C.__doc__, C.D.__doc__, C.D.m.__doc__)'),
    'class in a function': ('def f():\n    class C:\n        "c"\n        def m(self):\n            "m"\n    return C\n',
                            '(f().__doc__, f().m.__doc__)'),
    'subclass of a documented class': (
        'class B:\n    "b"\n    def m(self):\n        "m"\nclass C(B):\n    def m(self):\n        pass\n',
        '(B.__doc__, C.__doc__, C.m.__doc__)'),
    'decorated method': ('def d(f): return f\nclass C:\n    @d\n    def m(self):\n        "doc"\n', 'C.m.__doc__'),
    'method in an if': ('class C:\n    if True:\n        def m(self):\n            "doc"\n', 'C.m.__doc__'),
    'lambda and f-string are no docstring': ('class C:\n    f"doc"\n    def m(self):\n        f"doc"\n',
                                             '(C.__doc__, C.m.__doc__)'),
    'an imported module keeps its docstrings': (
        'import zz_optimize_docs as m\n', '(m.__doc__, m.f.__doc__, m.C.__doc__, m.C.m.__doc__)'),
    'dataclass': ('import dataclasses\n@dataclasses.dataclass\nclass C:\n    "doc"\n    x: int = 1\n',
                  '(C.__doc__, C().x)'),
}

MODULE = '"mod"\ndef f():\n    "f"\nclass C:\n    "c"\n    def m(self):\n        "m"\n'


def observe(source, expression, level):
    # The expression runs outside the compile, at the interpreter's level.
    namespace = {'__name__': 'optimized'}
    try:
        exec(compile(source, '<s>', 'exec', optimize=level), namespace)
        return eval(expression, namespace)
    except Exception as e:
        return type(e).__name__


def run():
    import importlib
    import os
    import shutil
    import tempfile
    folder = tempfile.mkdtemp()
    with open(os.path.join(folder, 'zz_optimize_docs.py'), 'w') as f:
        f.write(MODULE)
    sys.path.insert(0, folder)
    importlib.invalidate_caches()
    try:
        for name, (source, expression) in SOURCES.items():
            for level in (-1, 0, 1, 2):
                sys.modules.pop('zz_optimize_docs', None)
                r['%s, %d' % (name, level)] = observe(source, expression, level)
    finally:
        sys.path.remove(folder)
        sys.modules.pop('zz_optimize_docs', None)
        shutil.rmtree(folder)
    # compile() of a tree drops them too.
    import ast
    tree = ast.parse('class C:\n    "c"\n    def m(self):\n        "m"\n')
    for level in (-1, 2):
        namespace = {'__name__': 'optimized'}
        exec(compile(tree, '<s>', 'exec', optimize=level), namespace)
        r['a tree, %d' % level] = (namespace['C'].__doc__, namespace['C'].m.__doc__)
    r['the tree keeps them'] = ast.get_docstring(tree.body[0])


run()

EXPECTED = {
    'module, -1': 'doc',
    'module, 0': 'doc',
    'module, 1': 'doc',
    'module, 2': "Built-in functions, types, exceptions, and other objects.\n\nThis module provides direct access to all 'built-in'\nidentifiers of Python; for example, builtins.len is\nthe full name for the built-in function len().\n\nThis module is not normally accessed explicitly by most\napplications, but can be useful in modules that provide\nobjects with the same name as a built-in value, but in\nwhich the built-in of that name is also needed.",
    'function, -1': ('doc', 1),
    'function, 0': ('doc', 1),
    'function, 1': ('doc', 1),
    'function, 2': (None, 1),
    'nested function, -1': 'doc',
    'nested function, 0': 'doc',
    'nested function, 1': 'doc',
    'nested function, 2': None,
    'class, -1': ('doc', 'doc', 1),
    'class, 0': ('doc', 'doc', 1),
    'class, 1': ('doc', 'doc', 1),
    'class, 2': (None, None, 1),
    'class with only a docstring, -1': 'doc',
    'class with only a docstring, 0': 'doc',
    'class with only a docstring, 1': 'doc',
    'class with only a docstring, 2': None,
    'class without one, -1': None,
    'class without one, 0': None,
    'class without one, 1': None,
    'class without one, 2': None,
    'assigned __doc__, -1': 'doc',
    'assigned __doc__, 0': 'doc',
    'assigned __doc__, 1': 'doc',
    'assigned __doc__, 2': 'doc',
    'assigned after a docstring, -1': 'other',
    'assigned after a docstring, 0': 'other',
    'assigned after a docstring, 1': 'other',
    'assigned after a docstring, 2': 'other',
    'method, -1': ('doc', 'doc', 1),
    'method, 0': ('doc', 'doc', 1),
    'method, 1': ('doc', 'doc', 1),
    'method, 2': (None, None, 1),
    'static and class methods, -1': ('s', 'c'),
    'static and class methods, 0': ('s', 'c'),
    'static and class methods, 1': ('s', 'c'),
    'static and class methods, 2': (None, None),
    'property, -1': ('doc', 1),
    'property, 0': ('doc', 1),
    'property, 1': ('doc', 1),
    'property, 2': (None, 1),
    'async method and generator, -1': ('a', 'g', [1]),
    'async method and generator, 0': ('a', 'g', [1]),
    'async method and generator, 1': ('a', 'g', [1]),
    'async method and generator, 2': (None, None, [1]),
    'nested class, -1': ('c', 'd', 'm'),
    'nested class, 0': ('c', 'd', 'm'),
    'nested class, 1': ('c', 'd', 'm'),
    'nested class, 2': (None, None, None),
    'class in a function, -1': ('c', 'm'),
    'class in a function, 0': ('c', 'm'),
    'class in a function, 1': ('c', 'm'),
    'class in a function, 2': (None, None),
    'subclass of a documented class, -1': ('b', None, None),
    'subclass of a documented class, 0': ('b', None, None),
    'subclass of a documented class, 1': ('b', None, None),
    'subclass of a documented class, 2': (None, None, None),
    'decorated method, -1': 'doc',
    'decorated method, 0': 'doc',
    'decorated method, 1': 'doc',
    'decorated method, 2': None,
    'method in an if, -1': 'doc',
    'method in an if, 0': 'doc',
    'method in an if, 1': 'doc',
    'method in an if, 2': None,
    'lambda and f-string are no docstring, -1': (None, None),
    'lambda and f-string are no docstring, 0': (None, None),
    'lambda and f-string are no docstring, 1': (None, None),
    'lambda and f-string are no docstring, 2': (None, None),
    'an imported module keeps its docstrings, -1': ('mod', 'f', 'c', 'm'),
    'an imported module keeps its docstrings, 0': ('mod', 'f', 'c', 'm'),
    'an imported module keeps its docstrings, 1': ('mod', 'f', 'c', 'm'),
    'an imported module keeps its docstrings, 2': ('mod', 'f', 'c', 'm'),
    'dataclass, -1': ('doc', 1),
    'dataclass, 0': ('doc', 1),
    'dataclass, 1': ('doc', 1),
    'dataclass, 2': ('C(x: int = 1)', 1),
    'a tree, -1': ('c', 'm'),
    'a tree, 2': (None, None),
    'the tree keeps them': 'c',
}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k, v in r.items():
            print('    %r: %r,' % (k, v))
        sys.exit(0)
    for k in EXPECTED:
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))

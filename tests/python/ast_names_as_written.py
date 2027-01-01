"""ast.parse answers a class body's private names as written (issue #3467).
CPython mangles ``__x`` to ``_C__x`` only as it compiles, so the tree, and
ast.unparse of it, have the source's own spelling.

Run with --emit to print EXPECTED from CPython.
"""
import ast
import sys

r = {}

STATEMENTS = (
    '__v = 1',
    '__v: int = 1',
    '__v',
    '__v += 1',
    'del __v',
    'import __m',
    'import __m, __d.x',
    'import __d.x as __e',
    'from __x import __y as __z, __w',
    'from __x import __y',
    'def __f(self, __a): return __b',
    'def f(self, __a=__d, *__b, __c, __k=1, **__e): pass',
    'f(__a=1)',
    'self.__x = __y.__z',
    'class __D(__B, metaclass=__M): __q = 1',
    'global __g',
    'def f():\n    global __g\n    nonlocal_ = __g',
    'def f():\n    __n = 1\n    def g():\n      nonlocal __n\n      __n = 2',
    'lambda __a, *__b: __a',
    '[__a for __a in __b if __c]',
    '(__w := 1)',
    'for __i in __j: pass',
    'with __a as __b: pass',
    'try: pass\nexcept __E as __e: __e',
    '@__d\ndef f(): pass',
    'f"{__a} {__b!r:{__c}}"',
    '__a__ = __b_ = _c',
    'match __a:\n  case __B(__c, __d=__e): pass\n  case {"a": __x, **__r}: pass\n  case [__y, *__s]: pass\n  case __z: pass',
    'type __T = __U',
    'def f[__T](a: __T) -> __T: pass',
    'class G[__T](__T): x: __T',
    'async def __f(__a): await __a',
    '_C__v = 1',
    'print(_C__v, __v)',
    'x = lambda: __a',
    'assert __a, __b',
    'raise __a from __b',
    'return_ = yield_ = __a',
    't"{__a}"',
)

# The statement inside each of these.
AROUND = (
    'class _C:\n%s',
    'class C:\n class D:\n%s\n __o = 1',
    'def h():\n class C:\n%s',
)


def indented(statement, by):
    return '\n'.join(' ' * by + line for line in statement.split('\n'))


def names(tree):
    """Every identifier in the tree, by node and field."""
    found = []
    for node in ast.walk(tree):
        for field in ('id', 'arg', 'name', 'asname', 'attr', 'module', 'rest', 'names'):
            value = getattr(node, field, None)
            if isinstance(value, str) or (field == 'names' and isinstance(node, (ast.Global, ast.Nonlocal))):
                found.append((type(node).__name__, field, value))
    return found


for statement in STATEMENTS:
    for index, around in enumerate(AROUND):
        source = around % indented(statement, 2)
        r['%d %s' % (index, statement)] = names(ast.parse(source))

# What the tree's names are for: source again, and code.
SOURCE = '''class _C:
    __v = 1
    def __f(self, __a=2):
        return __a, self.__v, _C__w
    def g(self):
        return self.__f()
_C__w = 3
value = _C().g()
'''
r['unparse'] = ast.unparse(ast.parse(SOURCE))


def compiled(tree):
    namespace = {}
    exec(compile(tree, '<s>', 'exec'), namespace)
    return namespace['value'], sorted(n for n in vars(namespace['_C']) if 'C__' in n)


r['compile the source'] = compiled(SOURCE)
r['compile the tree'] = compiled(ast.parse(SOURCE))
r['compile the unparsed tree'] = compiled(ast.unparse(ast.parse(SOURCE)))

EXPECTED = {
    '0 __v = 1': [('ClassDef', 'name', '_C'), ('Name', 'id', '__v')],
    '1 __v = 1': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__v')],
    '2 __v = 1': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__v')],
    '0 __v: int = 1': [('ClassDef', 'name', '_C'), ('Name', 'id', '__v'), ('Name', 'id', 'int')],
    '1 __v: int = 1': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__v'), ('Name', 'id', 'int')],
    '2 __v: int = 1': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__v'), ('Name', 'id', 'int')],
    '0 __v': [('ClassDef', 'name', '_C'), ('Name', 'id', '__v')],
    '1 __v': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__v')],
    '2 __v': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__v')],
    '0 __v += 1': [('ClassDef', 'name', '_C'), ('Name', 'id', '__v')],
    '1 __v += 1': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__v')],
    '2 __v += 1': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__v')],
    '0 del __v': [('ClassDef', 'name', '_C'), ('Name', 'id', '__v')],
    '1 del __v': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__v')],
    '2 del __v': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__v')],
    '0 import __m': [('ClassDef', 'name', '_C'), ('alias', 'name', '__m')],
    '1 import __m': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('alias', 'name', '__m')],
    '2 import __m': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('alias', 'name', '__m')],
    '0 import __m, __d.x': [('ClassDef', 'name', '_C'), ('alias', 'name', '__m'), ('alias', 'name', '__d.x')],
    '1 import __m, __d.x': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('alias', 'name', '__m'), ('alias', 'name', '__d.x')],
    '2 import __m, __d.x': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('alias', 'name', '__m'), ('alias', 'name', '__d.x')],
    '0 import __d.x as __e': [('ClassDef', 'name', '_C'), ('alias', 'name', '__d.x'), ('alias', 'asname', '__e')],
    '1 import __d.x as __e': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('alias', 'name', '__d.x'), ('alias', 'asname', '__e')],
    '2 import __d.x as __e': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('alias', 'name', '__d.x'), ('alias', 'asname', '__e')],
    '0 from __x import __y as __z, __w': [('ClassDef', 'name', '_C'), ('ImportFrom', 'module', '__x'), ('alias', 'name', '__y'), ('alias', 'asname', '__z'), ('alias', 'name', '__w')],
    '1 from __x import __y as __z, __w': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('ImportFrom', 'module', '__x'), ('Name', 'id', '__o'), ('alias', 'name', '__y'), ('alias', 'asname', '__z'), ('alias', 'name', '__w')],
    '2 from __x import __y as __z, __w': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('ImportFrom', 'module', '__x'), ('alias', 'name', '__y'), ('alias', 'asname', '__z'), ('alias', 'name', '__w')],
    '0 from __x import __y': [('ClassDef', 'name', '_C'), ('ImportFrom', 'module', '__x'), ('alias', 'name', '__y')],
    '1 from __x import __y': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('ImportFrom', 'module', '__x'), ('Name', 'id', '__o'), ('alias', 'name', '__y')],
    '2 from __x import __y': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('ImportFrom', 'module', '__x'), ('alias', 'name', '__y')],
    '0 def __f(self, __a): return __b': [('ClassDef', 'name', '_C'), ('FunctionDef', 'name', '__f'), ('arg', 'arg', 'self'), ('arg', 'arg', '__a'), ('Name', 'id', '__b')],
    '1 def __f(self, __a): return __b': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('FunctionDef', 'name', '__f'), ('Name', 'id', '__o'), ('arg', 'arg', 'self'), ('arg', 'arg', '__a'), ('Name', 'id', '__b')],
    '2 def __f(self, __a): return __b': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('FunctionDef', 'name', '__f'), ('arg', 'arg', 'self'), ('arg', 'arg', '__a'), ('Name', 'id', '__b')],
    '0 def f(self, __a=__d, *__b, __c, __k=1, **__e): pass': [('ClassDef', 'name', '_C'), ('FunctionDef', 'name', 'f'), ('arg', 'arg', 'self'), ('arg', 'arg', '__a'), ('arg', 'arg', '__b'), ('arg', 'arg', '__c'), ('arg', 'arg', '__k'), ('arg', 'arg', '__e'), ('Name', 'id', '__d')],
    '1 def f(self, __a=__d, *__b, __c, __k=1, **__e): pass': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('FunctionDef', 'name', 'f'), ('Name', 'id', '__o'), ('arg', 'arg', 'self'), ('arg', 'arg', '__a'), ('arg', 'arg', '__b'), ('arg', 'arg', '__c'), ('arg', 'arg', '__k'), ('arg', 'arg', '__e'), ('Name', 'id', '__d')],
    '2 def f(self, __a=__d, *__b, __c, __k=1, **__e): pass': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('FunctionDef', 'name', 'f'), ('arg', 'arg', 'self'), ('arg', 'arg', '__a'), ('arg', 'arg', '__b'), ('arg', 'arg', '__c'), ('arg', 'arg', '__k'), ('arg', 'arg', '__e'), ('Name', 'id', '__d')],
    '0 f(__a=1)': [('ClassDef', 'name', '_C'), ('Name', 'id', 'f'), ('keyword', 'arg', '__a')],
    '1 f(__a=1)': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', 'f'), ('keyword', 'arg', '__a')],
    '2 f(__a=1)': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', 'f'), ('keyword', 'arg', '__a')],
    '0 self.__x = __y.__z': [('ClassDef', 'name', '_C'), ('Attribute', 'attr', '__x'), ('Attribute', 'attr', '__z'), ('Name', 'id', 'self'), ('Name', 'id', '__y')],
    '1 self.__x = __y.__z': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Attribute', 'attr', '__x'), ('Attribute', 'attr', '__z'), ('Name', 'id', 'self'), ('Name', 'id', '__y')],
    '2 self.__x = __y.__z': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Attribute', 'attr', '__x'), ('Attribute', 'attr', '__z'), ('Name', 'id', 'self'), ('Name', 'id', '__y')],
    '0 class __D(__B, metaclass=__M): __q = 1': [('ClassDef', 'name', '_C'), ('ClassDef', 'name', '__D'), ('Name', 'id', '__B'), ('keyword', 'arg', 'metaclass'), ('Name', 'id', '__M'), ('Name', 'id', '__q')],
    '1 class __D(__B, metaclass=__M): __q = 1': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('ClassDef', 'name', '__D'), ('Name', 'id', '__o'), ('Name', 'id', '__B'), ('keyword', 'arg', 'metaclass'), ('Name', 'id', '__M'), ('Name', 'id', '__q')],
    '2 class __D(__B, metaclass=__M): __q = 1': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('ClassDef', 'name', '__D'), ('Name', 'id', '__B'), ('keyword', 'arg', 'metaclass'), ('Name', 'id', '__M'), ('Name', 'id', '__q')],
    '0 global __g': [('ClassDef', 'name', '_C'), ('Global', 'names', ['__g'])],
    '1 global __g': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Global', 'names', ['__g']), ('Name', 'id', '__o')],
    '2 global __g': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Global', 'names', ['__g'])],
    '0 def f():\n    global __g\n    nonlocal_ = __g': [('ClassDef', 'name', '_C'), ('FunctionDef', 'name', 'f'), ('Global', 'names', ['__g']), ('Name', 'id', 'nonlocal_'), ('Name', 'id', '__g')],
    '1 def f():\n    global __g\n    nonlocal_ = __g': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('FunctionDef', 'name', 'f'), ('Name', 'id', '__o'), ('Global', 'names', ['__g']), ('Name', 'id', 'nonlocal_'), ('Name', 'id', '__g')],
    '2 def f():\n    global __g\n    nonlocal_ = __g': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('FunctionDef', 'name', 'f'), ('Global', 'names', ['__g']), ('Name', 'id', 'nonlocal_'), ('Name', 'id', '__g')],
    '0 def f():\n    __n = 1\n    def g():\n      nonlocal __n\n      __n = 2': [('ClassDef', 'name', '_C'), ('FunctionDef', 'name', 'f'), ('FunctionDef', 'name', 'g'), ('Name', 'id', '__n'), ('Nonlocal', 'names', ['__n']), ('Name', 'id', '__n')],
    '1 def f():\n    __n = 1\n    def g():\n      nonlocal __n\n      __n = 2': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('FunctionDef', 'name', 'f'), ('Name', 'id', '__o'), ('FunctionDef', 'name', 'g'), ('Name', 'id', '__n'), ('Nonlocal', 'names', ['__n']), ('Name', 'id', '__n')],
    '2 def f():\n    __n = 1\n    def g():\n      nonlocal __n\n      __n = 2': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('FunctionDef', 'name', 'f'), ('FunctionDef', 'name', 'g'), ('Name', 'id', '__n'), ('Nonlocal', 'names', ['__n']), ('Name', 'id', '__n')],
    '0 lambda __a, *__b: __a': [('ClassDef', 'name', '_C'), ('Name', 'id', '__a'), ('arg', 'arg', '__a'), ('arg', 'arg', '__b')],
    '1 lambda __a, *__b: __a': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__a'), ('arg', 'arg', '__a'), ('arg', 'arg', '__b')],
    '2 lambda __a, *__b: __a': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__a'), ('arg', 'arg', '__a'), ('arg', 'arg', '__b')],
    '0 [__a for __a in __b if __c]': [('ClassDef', 'name', '_C'), ('Name', 'id', '__a'), ('Name', 'id', '__a'), ('Name', 'id', '__b'), ('Name', 'id', '__c')],
    '1 [__a for __a in __b if __c]': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__a'), ('Name', 'id', '__a'), ('Name', 'id', '__b'), ('Name', 'id', '__c')],
    '2 [__a for __a in __b if __c]': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__a'), ('Name', 'id', '__a'), ('Name', 'id', '__b'), ('Name', 'id', '__c')],
    '0 (__w := 1)': [('ClassDef', 'name', '_C'), ('Name', 'id', '__w')],
    '1 (__w := 1)': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__w')],
    '2 (__w := 1)': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__w')],
    '0 for __i in __j: pass': [('ClassDef', 'name', '_C'), ('Name', 'id', '__i'), ('Name', 'id', '__j')],
    '1 for __i in __j: pass': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__i'), ('Name', 'id', '__j')],
    '2 for __i in __j: pass': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__i'), ('Name', 'id', '__j')],
    '0 with __a as __b: pass': [('ClassDef', 'name', '_C'), ('Name', 'id', '__a'), ('Name', 'id', '__b')],
    '1 with __a as __b: pass': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__a'), ('Name', 'id', '__b')],
    '2 with __a as __b: pass': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__a'), ('Name', 'id', '__b')],
    '0 try: pass\nexcept __E as __e: __e': [('ClassDef', 'name', '_C'), ('ExceptHandler', 'name', '__e'), ('Name', 'id', '__E'), ('Name', 'id', '__e')],
    '1 try: pass\nexcept __E as __e: __e': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('ExceptHandler', 'name', '__e'), ('Name', 'id', '__E'), ('Name', 'id', '__e')],
    '2 try: pass\nexcept __E as __e: __e': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('ExceptHandler', 'name', '__e'), ('Name', 'id', '__E'), ('Name', 'id', '__e')],
    '0 @__d\ndef f(): pass': [('ClassDef', 'name', '_C'), ('FunctionDef', 'name', 'f'), ('Name', 'id', '__d')],
    '1 @__d\ndef f(): pass': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('FunctionDef', 'name', 'f'), ('Name', 'id', '__o'), ('Name', 'id', '__d')],
    '2 @__d\ndef f(): pass': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('FunctionDef', 'name', 'f'), ('Name', 'id', '__d')],
    '0 f"{__a} {__b!r:{__c}}"': [('ClassDef', 'name', '_C'), ('Name', 'id', '__a'), ('Name', 'id', '__b'), ('Name', 'id', '__c')],
    '1 f"{__a} {__b!r:{__c}}"': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__a'), ('Name', 'id', '__b'), ('Name', 'id', '__c')],
    '2 f"{__a} {__b!r:{__c}}"': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__a'), ('Name', 'id', '__b'), ('Name', 'id', '__c')],
    '0 __a__ = __b_ = _c': [('ClassDef', 'name', '_C'), ('Name', 'id', '__a__'), ('Name', 'id', '__b_'), ('Name', 'id', '_c')],
    '1 __a__ = __b_ = _c': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__a__'), ('Name', 'id', '__b_'), ('Name', 'id', '_c')],
    '2 __a__ = __b_ = _c': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__a__'), ('Name', 'id', '__b_'), ('Name', 'id', '_c')],
    '0 match __a:\n  case __B(__c, __d=__e): pass\n  case {"a": __x, **__r}: pass\n  case [__y, *__s]: pass\n  case __z: pass': [('ClassDef', 'name', '_C'), ('Name', 'id', '__a'), ('MatchMapping', 'rest', '__r'), ('MatchAs', 'name', '__z'), ('Name', 'id', '__B'), ('MatchAs', 'name', '__c'), ('MatchAs', 'name', '__e'), ('MatchAs', 'name', '__x'), ('MatchAs', 'name', '__y'), ('MatchStar', 'name', '__s')],
    '1 match __a:\n  case __B(__c, __d=__e): pass\n  case {"a": __x, **__r}: pass\n  case [__y, *__s]: pass\n  case __z: pass': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__a'), ('MatchMapping', 'rest', '__r'), ('MatchAs', 'name', '__z'), ('Name', 'id', '__B'), ('MatchAs', 'name', '__c'), ('MatchAs', 'name', '__e'), ('MatchAs', 'name', '__x'), ('MatchAs', 'name', '__y'), ('MatchStar', 'name', '__s')],
    '2 match __a:\n  case __B(__c, __d=__e): pass\n  case {"a": __x, **__r}: pass\n  case [__y, *__s]: pass\n  case __z: pass': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__a'), ('MatchMapping', 'rest', '__r'), ('MatchAs', 'name', '__z'), ('Name', 'id', '__B'), ('MatchAs', 'name', '__c'), ('MatchAs', 'name', '__e'), ('MatchAs', 'name', '__x'), ('MatchAs', 'name', '__y'), ('MatchStar', 'name', '__s')],
    '0 type __T = __U': [('ClassDef', 'name', '_C'), ('Name', 'id', '__T'), ('Name', 'id', '__U')],
    '1 type __T = __U': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__T'), ('Name', 'id', '__U')],
    '2 type __T = __U': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__T'), ('Name', 'id', '__U')],
    '0 def f[__T](a: __T) -> __T: pass': [('ClassDef', 'name', '_C'), ('FunctionDef', 'name', 'f'), ('Name', 'id', '__T'), ('TypeVar', 'name', '__T'), ('arg', 'arg', 'a'), ('Name', 'id', '__T')],
    '1 def f[__T](a: __T) -> __T: pass': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('FunctionDef', 'name', 'f'), ('Name', 'id', '__o'), ('Name', 'id', '__T'), ('TypeVar', 'name', '__T'), ('arg', 'arg', 'a'), ('Name', 'id', '__T')],
    '2 def f[__T](a: __T) -> __T: pass': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('FunctionDef', 'name', 'f'), ('Name', 'id', '__T'), ('TypeVar', 'name', '__T'), ('arg', 'arg', 'a'), ('Name', 'id', '__T')],
    '0 class G[__T](__T): x: __T': [('ClassDef', 'name', '_C'), ('ClassDef', 'name', 'G'), ('Name', 'id', '__T'), ('TypeVar', 'name', '__T'), ('Name', 'id', 'x'), ('Name', 'id', '__T')],
    '1 class G[__T](__T): x: __T': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('ClassDef', 'name', 'G'), ('Name', 'id', '__o'), ('Name', 'id', '__T'), ('TypeVar', 'name', '__T'), ('Name', 'id', 'x'), ('Name', 'id', '__T')],
    '2 class G[__T](__T): x: __T': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'G'), ('Name', 'id', '__T'), ('TypeVar', 'name', '__T'), ('Name', 'id', 'x'), ('Name', 'id', '__T')],
    '0 async def __f(__a): await __a': [('ClassDef', 'name', '_C'), ('AsyncFunctionDef', 'name', '__f'), ('arg', 'arg', '__a'), ('Name', 'id', '__a')],
    '1 async def __f(__a): await __a': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('AsyncFunctionDef', 'name', '__f'), ('Name', 'id', '__o'), ('arg', 'arg', '__a'), ('Name', 'id', '__a')],
    '2 async def __f(__a): await __a': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('AsyncFunctionDef', 'name', '__f'), ('arg', 'arg', '__a'), ('Name', 'id', '__a')],
    '0 _C__v = 1': [('ClassDef', 'name', '_C'), ('Name', 'id', '_C__v')],
    '1 _C__v = 1': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '_C__v')],
    '2 _C__v = 1': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '_C__v')],
    '0 print(_C__v, __v)': [('ClassDef', 'name', '_C'), ('Name', 'id', 'print'), ('Name', 'id', '_C__v'), ('Name', 'id', '__v')],
    '1 print(_C__v, __v)': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', 'print'), ('Name', 'id', '_C__v'), ('Name', 'id', '__v')],
    '2 print(_C__v, __v)': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', 'print'), ('Name', 'id', '_C__v'), ('Name', 'id', '__v')],
    '0 x = lambda: __a': [('ClassDef', 'name', '_C'), ('Name', 'id', 'x'), ('Name', 'id', '__a')],
    '1 x = lambda: __a': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', 'x'), ('Name', 'id', '__a')],
    '2 x = lambda: __a': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', 'x'), ('Name', 'id', '__a')],
    '0 assert __a, __b': [('ClassDef', 'name', '_C'), ('Name', 'id', '__a'), ('Name', 'id', '__b')],
    '1 assert __a, __b': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__a'), ('Name', 'id', '__b')],
    '2 assert __a, __b': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__a'), ('Name', 'id', '__b')],
    '0 raise __a from __b': [('ClassDef', 'name', '_C'), ('Name', 'id', '__a'), ('Name', 'id', '__b')],
    '1 raise __a from __b': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__a'), ('Name', 'id', '__b')],
    '2 raise __a from __b': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__a'), ('Name', 'id', '__b')],
    '0 return_ = yield_ = __a': [('ClassDef', 'name', '_C'), ('Name', 'id', 'return_'), ('Name', 'id', 'yield_'), ('Name', 'id', '__a')],
    '1 return_ = yield_ = __a': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', 'return_'), ('Name', 'id', 'yield_'), ('Name', 'id', '__a')],
    '2 return_ = yield_ = __a': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', 'return_'), ('Name', 'id', 'yield_'), ('Name', 'id', '__a')],
    '0 t"{__a}"': [('ClassDef', 'name', '_C'), ('Name', 'id', '__a')],
    '1 t"{__a}"': [('ClassDef', 'name', 'C'), ('ClassDef', 'name', 'D'), ('Name', 'id', '__o'), ('Name', 'id', '__a')],
    '2 t"{__a}"': [('FunctionDef', 'name', 'h'), ('ClassDef', 'name', 'C'), ('Name', 'id', '__a')],
    'unparse': 'class _C:\n    __v = 1\n\n    def __f(self, __a=2):\n        return (__a, self.__v, _C__w)\n\n    def g(self):\n        return self.__f()\n_C__w = 3\nvalue = _C().g()',
    'compile the source': ((2, 1, 3), ['_C__f', '_C__v']),
    'compile the tree': ((2, 1, 3), ['_C__f', '_C__v']),
    'compile the unparsed tree': ((2, 1, 3), ['_C__f', '_C__v']),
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

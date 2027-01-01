"""``m.f(x)'' calls what the name f is bound to in m, also after m itself bound
the name again or deleted it (#4044).

A call of a module's function can compile to a send that runs the def, and a
store made by the module's own code did not redirect it, while ``m.f'' read into
a variable first gave the new value.  Every kind of statement that binds a name
is here, at the top of the module and in a function that declares it global.

Verified by running this file with CPython.
"""
import importlib
import os
import shutil
import sys
import tempfile

RESULTS = {}
FOLDER = tempfile.mkdtemp()
NAMES = iter(range(1000))


def write(source, name=None):
    name = name or 'zz_rebinds_%d' % next(NAMES)
    path = os.path.join(FOLDER, name + '.py')
    with open(path, 'w') as f:
        f.write(source)
    return name, path


def load(source):
    name, _ = write(source)
    sys.path.insert(0, FOLDER)
    try:
        importlib.invalidate_caches()
        return importlib.import_module(name)
    finally:
        sys.path.remove(FOLDER)


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = (type(e).__name__, str(e))
    RESULTS[name] = (type(got) is type(expected) and got == expected) or ascii(got)


def answer(m, op):
    try:
        got = op()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e).replace(m.__name__, 'M')
    return got


def calls(m):
    """The call as it is usually written, the function read first, and the
    module's own bare call."""
    def read_first():
        f = m.f
        return f(1)
    return [answer(m, lambda: m.f(1)), answer(m, lambda: m.f(a=1)), answer(m, read_first),
            answer(m, lambda: m.own(1))]


OWN = '''
def own(x): return f(x)
'''
DEF = '''
def f(a): return 'def', a
''' + OWN
WAS = [('def', 1)] * 4


def both(name, statement, expected):
    """statement at the top of the module, and in a function that is called after
    the def has been."""
    def top():
        return calls(load(DEF + statement))

    def in_function():
        m = load(DEF + '\ndef change():\n    global f\n' + ''.join(
            '    ' + line + '\n' for line in statement.strip('\n').split('\n')))
        before = [calls(m) for _ in range(3)][-1]
        m.change()
        return before, [calls(m) for _ in range(3)][-1]

    check(name, top, expected)
    check(name + '_in_function', in_function, (WAS, expected))


def new(tag):
    return [(tag, 1)] * 4


both('assign', "f = lambda a: ('assign', a)", new('assign'))
both('wrap', "def deco(g): return lambda a: ('wrap', g(a))\nf = deco(f)", [('wrap', ('def', 1))] * 4)
both('chain', "f = g = lambda a: ('chain', a)", new('chain'))
both('unpack', "(x, [f, *y]) = 1, [lambda a: ('unpack', a), 2]", new('unpack'))
both('starred', "x, *f = 1, 2, 3", ["TypeError: 'list' object is not callable"] * 4)
both('for_target', "for f in [lambda a: ('for', a)]: pass", new('for'))
both('for_unpack', "for i, f in [(1, lambda a: ('for', a))]: pass", new('for'))
both('with_target', "import contextlib\nwith contextlib.nullcontext(lambda a: ('with', a)) as f: pass", new('with'))
both('walrus', "(f := lambda a: ('walrus', a))", new('walrus'))
both('walrus_in_condition', "if (f := lambda a: ('walrus', a)): pass", new('walrus'))
both('walrus_in_comprehension', "[(f := g) for g in [lambda a: ('walrus', a)]]", new('walrus'))
both('import_as', "import operator\noperator.zz_f = lambda a: ('import', a)\nfrom operator import zz_f as f\ndel operator.zz_f",
     new('import'))
both('import_module', "import os.path as f", ["TypeError: 'module' object is not callable"] * 4)
both('class_statement', "class f:\n    def __new__(cls, a): return 'class', a", new('class'))
both('in_if', "if True:\n    f = lambda a: ('if', a)", new('if'))
both('in_try', "try:\n    1 / 0\nexcept ZeroDivisionError:\n    f = lambda a: ('try', a)\nfinally:\n    pass", new('try'))
both('in_while', "while True:\n    f = lambda a: ('while', a)\n    break", new('while'))
both('match_capture', "match (lambda a: ('match', a)):\n    case f: pass", new('match'))
both('match_as', "match [lambda a: ('match', a)]:\n    case [_ as f]: pass", new('match'))
both('match_star', "match [1, 2]:\n    case [1, *f]: pass", ["TypeError: 'list' object is not callable"] * 4)
both('match_rest', "match {1: 2}:\n    case {**f}: pass", ["TypeError: 'dict' object is not callable"] * 4)
both('type_alias', "type f = int", ["TypeError: 'typing.TypeAliasType' object is not callable"] * 4)
both('none', "f = None", ["TypeError: 'NoneType' object is not callable"] * 4)
GONE = ["AttributeError: module 'M' has no attribute 'f'"] * 3 + ["NameError: name 'f' is not defined"]
both('deleted', "del f", GONE)
both('except_name', "try:\n    1 / 0\nexcept ZeroDivisionError as f:\n    pass", GONE)
both('deleted_and_bound', "del f\nf = lambda a: ('again', a)", new('again'))
both('augmented', "class C:\n    def __radd__(self, g): return lambda a: ('augmented', g(a))\nf += C()",
     [('augmented', ('def', 1))] * 4)


def nested_def():
    m = load(DEF + '''
def change():
    global f
    def f(a): return 'nested', a
''')
    before = calls(m)
    m.change()
    return before, calls(m)


check('nested_def', nested_def, (WAS, new('nested')))


def nested_decorated_def():
    m = load(DEF + '''
def deco(g): return lambda a: ('deco', g(a))
def change():
    global f
    @deco
    def f(a): return 'nested', a
''')
    before = calls(m)
    m.change()
    return before, calls(m)


check('nested_decorated_def', nested_decorated_def, (WAS, [('deco', ('nested', 1))] * 4))


def global_in_a_class():
    m = load(DEF + '''
class C:
    def change(self):
        def inner():
            global f
            f = lambda a: ('inner', a)
        inner()
''')
    before = calls(m)
    m.C().change()
    return before, calls(m)


check('global_in_a_class', global_in_a_class, (WAS, new('inner')))


def global_in_a_class_body():
    return calls(load(DEF + '''
class C:
    global f
    f = lambda a: ('body', a)
'''))


check('global_in_a_class_body', global_in_a_class_body, new('body'))


def star_import():
    name, _ = write("def f(a): return 'star', a\n")
    return calls(load(DEF + 'from %s import *\n' % name))


check('star_import', star_import, new('star'))


def star_import_of_a_dynamic_name():
    """A name that only running the other module shows it has."""
    name, _ = write("globals().update(f=lambda a: ('star', a))\n")
    return calls(load(DEF + 'from %s import *\n' % name))


check('star_import_of_a_dynamic_name', star_import_of_a_dynamic_name, new('star'))


def globals_store():
    m = load(DEF + "\ndef change(g): globals()['f'] = g\n")
    before = calls(m)
    m.change(lambda a: ('globals', a))
    return before, calls(m)


check('globals_store', globals_store, (WAS, new('globals')))


def bound_before_the_def():
    """The def is the last word, and the module sees each in turn."""
    m = load('''
f = lambda a: ('before', a)
seen = [f(1)]
def f(a): return 'def', a
seen.append(f(1))
''' + OWN)
    return m.seen, calls(m)


check('bound_before_the_def', bound_before_the_def, ([('before', 1), ('def', 1)], WAS))


def two_defs():
    m = load('''
def f(a): return 'first', a
first = f
f = None
def f(a): return 'def', a
''' + OWN)
    return m.first(1), calls(m)


check('two_defs', two_defs, (('first', 1), WAS))


def def_in_an_if():
    """A later def in an if, taken or not."""
    source = DEF + '''
if %s:
    def f(a): return 'if', a
'''
    return calls(load(source % True)), calls(load(source % False))


check('def_in_an_if', def_in_an_if, (new('if'), WAS))


def not_taken():
    """The store is there and never runs."""
    m = load(DEF + '''
if not f:
    f = None
def change():
    global f
    f = None
''')
    return [calls(m) for _ in range(3)][-1]


check('not_taken', not_taken, WAS)


def put_back():
    m = load(DEF + '''
saved = f
def change(g):
    global f
    f = g
''')
    got = [m.f(1)]
    m.change(lambda a: ('new', a))
    got.append(m.f(1))
    m.change(m.saved)
    got.append(m.f(1))
    m.f = lambda a: ('outside', a)
    got.append(m.f(1))
    m.change(m.saved)
    got.append(m.f(1))
    return got, m.f is m.saved


check('put_back', put_back, ([('def', 1), ('new', 1), ('def', 1), ('outside', 1), ('def', 1)], True))


def switches_itself():
    """A function that replaces itself when it is first called."""
    m = load('''
def f(a):
    global f
    f = lambda a: ('quick', a)
    return 'slow', a
''' + OWN)
    return [m.f(i) for i in range(3)], calls(m)


check('switches_itself', switches_itself, ([('slow', 0), ('quick', 1), ('quick', 2)], new('quick')))


def rebound_by_an_argument():
    """The function is loaded before its arguments are evaluated."""
    m = load(DEF + """
was = f
def swap(x):
    global f
    f = lambda a: ('new', a)
    return x
def back():
    global f
    f = was
def in_def(): return f(swap(1)), f(2)
def in_def_by_keyword(): return f(a=swap(1)), f(a=2)
class C:
    def method(self): return f(swap(1)), f(2)
    def method_by_keyword(self): return f(a=swap(1)), f(a=2)
in_body = [(f(swap(1)), f(2))]
back()
""")
    got = list(m.in_body)
    for call in (m.in_def, m.in_def_by_keyword, m.C().method, m.C().method_by_keyword) * 2:
        got.append(call())
        m.back()
    return got


check('rebound_by_an_argument', rebound_by_an_argument, [(('def', 1), ('new', 2))] * 9)


def recursive():
    """Each call of itself asks again."""
    m = load("""
def f(n):
    global f
    if n == 2:
        f = lambda n: ['new', n]
    return [n] + (f(n - 1) if n else [])
def g(n, step=1): return n if n <= 0 else g(n - step)
g_was = g
def change():
    global g
    g = None
""")
    return m.f(4), m.f(4), m.g(50), m.g(50, step=5)


check('recursive', recursive, ([4, 3, 2, 'new', 1], ['new', 4], 0, 0))


def closures():
    """What the def makes stays as it was made."""
    m = load("""
def f(a):
    "doc of f"
    def inner(b): return a, b
    return inner
kept = f
made = f(1)
def change():
    global f
    f = None
class Box[T: int]:
    pass
""")
    m.change()
    return (m.made(2), m.kept(3)(4), m.made.__qualname__, m.kept.__doc__, m.kept.__code__.co_name,
            m.Box.__type_params__[0].__bound__ is int, hasattr(m, '___generic_parameters_of_Box___'))


check('closures', closures, ((1, 2), (3, 4), 'f.<locals>.inner', 'doc of f', 'f', True, False))


def traceback_names():
    import traceback
    m = load("""
def f(a): return a.nope
f_was = f
def own(a): return f(a)
def change():
    global f
    f = lambda a: f_was(a)
""")
    got = []
    for _ in range(2):
        for call in (lambda: m.f(1), lambda: m.own(1)):
            try:
                call()
            except AttributeError as e:
                got.append([(t.name, t.line) for t in traceback.extract_tb(e.__traceback__)][1:])
        m.change()
    return got


F, L, O = ('f', 'def f(a): return a.nope'), ('<lambda>', 'f = lambda a: f_was(a)'), ('own', 'def own(a): return f(a)')
check('traceback_names', traceback_names, [[('<lambda>', 'for call in (lambda: m.f(1), lambda: m.own(1)):'), F],
      [('<lambda>', 'for call in (lambda: m.f(1), lambda: m.own(1)):'), O, F],
      [('<lambda>', 'for call in (lambda: m.f(1), lambda: m.own(1)):'), L, F],
      [('<lambda>', 'for call in (lambda: m.f(1), lambda: m.own(1)):'), O, L, F]])


def other_shapes():
    """Each way of passing arguments, before and after."""
    m = load('''
def none(): return 'none'
def dflt(a, b=2): return a, b
def both(a, *b, c=3, **k): return a, b, c, k
def deco(g): return lambda *a, **k: ('new', g(*a, **k))
def change():
    global none, dflt, both
    none = deco(none); dflt = deco(dflt); both = deco(both)
''')

    def ask():
        return [m.none(), m.dflt(1), m.dflt(1, 5), m.dflt(1, b=6), m.both(1), m.both(1, 2, 3, c=4, z=5),
                m.both(*[1, 2], **{'c': 6})]
    before = ask()
    m.change()
    return before, ask() == [('new', each) for each in before]


check('other_shapes', other_shapes, (
    ['none', (1, 2), (1, 5), (1, 6), (1, (), 3, {}), (1, (2, 3), 4, {'z': 5}), (1, (2,), 6, {})], True))


def reloaded():
    name, path = write(DEF + "\ndef deco(g): return lambda a: ('one', g(a))\nf = deco(f)\n")
    sys.path.insert(0, FOLDER)
    try:
        importlib.invalidate_caches()
        m = importlib.import_module(name)
        first = calls(m)
        write(DEF, name)
        os.utime(path, (2e9, 2e9))
        m = importlib.reload(m)
        second = calls(m)
        write(DEF + "\nf = lambda a: ('three', a)\n", name)
        os.utime(path, (2.1e9, 2.1e9))
        return first, second, calls(importlib.reload(m))
    finally:
        sys.path.remove(FOLDER)


check('reloaded', reloaded, ([('one', ('def', 1))] * 4, WAS, new('three')))


def edited_and_reloaded(source, change, edited):
    """calls(m) after the module is changed from outside, edited and reloaded."""
    name, path = write(source)
    sys.path.insert(0, FOLDER)
    try:
        importlib.invalidate_caches()
        m = importlib.import_module(name)
        m.f(1)
        change(m)
        first = calls(m)
        write(edited, name)
        os.utime(path, (2e9, 2e9))
        return first, calls(importlib.reload(m)), calls(m)
    finally:
        sys.path.remove(FOLDER)


SECOND = DEF.replace("'def'", "'second'")
check('reload_after_a_store_from_outside', lambda: edited_and_reloaded(
    DEF, lambda m: setattr(m, 'f', lambda a: ('outside', a)), SECOND),
    (new('outside'), new('second'), new('second')))
check('reload_after_a_decorated_def', lambda: edited_and_reloaded(
    "def deco(g): return lambda a: ('deco', g(a))\n@deco" + DEF, lambda m: None, SECOND),
    ([('deco', ('def', 1))] * 4, new('second'), new('second')))
check('reload_to_another_shape', lambda: edited_and_reloaded(
    DEF, lambda m: setattr(m, 'f', lambda a: ('outside', a)), SECOND.replace('(a)', '(a, *b)', 1)),
    (new('outside'), new('second'), new('second')))
check('reload_without_the_def', lambda: edited_and_reloaded(
    DEF, lambda m: setattr(m, 'f', lambda a: ('outside', a)), OWN),
    (new('outside'), new('outside'), new('outside')))


def stdlib_module_stored_reloaded_stored():
    """Stores on a stdlib module are this session's; a reload kept the first
    one's home and lost what reads it, so no later store was seen."""
    import colorsys
    def both(name): return getattr(colorsys, name), vars(colorsys)[name]
    try:
        colorsys.rgb_to_hsv = lambda *a: 'first'
        got = [colorsys.rgb_to_hsv(1, 1, 1)]
        importlib.reload(colorsys)
        got.append(colorsys.rgb_to_hsv(1, 1, 1))
        colorsys.rgb_to_hsv, colorsys.ONE_SIXTH, colorsys.added = lambda *a: 'second', 6, 7
        return got + [colorsys.rgb_to_hsv(1, 1, 1), both('ONE_SIXTH'), both('added')]
    finally:
        vars(colorsys).pop('added', None)
        importlib.reload(colorsys)


check('stdlib_module_stored_reloaded_stored', stdlib_module_stored_reloaded_stored,
      ['first', (0.0, 0.0, 1), 'second', (6, 6), (7, 7)])

shutil.rmtree(FOLDER, ignore_errors=True)


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK ' + name if got is True else 'FAIL %s %s' % (name, got))

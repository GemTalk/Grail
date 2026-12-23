"""``ast`` reports ``_`` where the source wrote ``_``.

``_`` is no Smalltalk identifier, so Grail's parser renames it at every
mention: ``___unused___``, and a numbered ``___unusedN___`` after a second
``def _`` or ``class _``.  The AST export mapped only the first spelling back,
so ``ast.parse`` named a second def ``___unused2___``, read it back the same
way in ``Name.id``, gave a ``f(_=1)`` keyword the arg ``___unused___``, and
``ast.unparse`` wrote those names out as source.  pyclbr reads source with
``ast``, so test_pyclbr's test_cases looked for ``___unused2___`` on the module
(#3049).

A string constant that happens to spell the same thing is not a name, and
stays as written.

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


FIELDS = ('name', 'id', 'arg', 'asname', 'attr')


def identifiers(src):
    out = []
    for node in ast.walk(ast.parse(src)):
        for field in FIELDS:
            v = getattr(node, field, None)
            if isinstance(v, str):
                out.append((type(node).__name__, field, v))
        names = getattr(node, 'names', None)
        if isinstance(names, list):
            for v in names:
                if isinstance(v, str):
                    out.append((type(node).__name__, 'names', v))
    return sorted(out)


def second_def():
    return identifiers("def _(): pass\ndef _(): pass\n")


def class_after_a_def():
    return identifiers("def _(): pass\nclass _: pass\n")


def a_read_after_the_second_def():
    return identifiers("def _(): pass\ndef _(): pass\nx = _\n")


def keyword_argument():
    return identifiers("f(_=1)\n")


def methods_and_a_parameter():
    return identifiers(
        "class C:\n"
        "    def _(self, _=1):\n"
        "        return _\n"
        "    def _(self): pass\n")


def nonlocal_names():
    return identifiers(
        "def f():\n"
        "    def _(): pass\n"
        "    def _(): pass\n"
        "    def g():\n"
        "        nonlocal _\n"
        "        return _\n"
        "    return g\n")


def global_names():
    return identifiers(
        "def _(): pass\n"
        "def _(): pass\n"
        "def h():\n"
        "    global _\n"
        "    return _\n")


def import_as():
    return identifiers("def _(): pass\ndef _(): pass\nimport os as _\nimport sys as _\n")


def except_as():
    return identifiers("def _(): pass\ndef _(): pass\ntry: pass\nexcept E as _: pass\n")


def attribute():
    return identifiers("def _(): pass\ndef _(): pass\ny = obj._\n")


def unparse_round_trip():
    return ast.unparse(ast.parse("def _(): pass\ndef _(): pass\nx = _\nf(_=1)\n"))


def compile_a_parsed_tree():
    # A keyword spelled _ is not asked for here: at run time it reaches the
    # callee as ___unused___ whether or not ast is involved (#2806).
    tree = ast.parse(
        "def _(): return 1\n"
        "def _(): return 2\n"
        "x = _()\n")
    ns = {}
    exec(compile(tree, '<tree>', 'exec'), ns)
    return ns['x'], sorted(k for k in ns if not k.startswith('__'))


def a_string_constant_is_kept():
    tree = ast.parse("def _(): pass\ndef _(): pass\ns = '___unused2___'\nt = '___unused___'\n")
    return [n.value for n in ast.walk(tree) if isinstance(n, ast.Constant)]


CASES = [
    second_def,
    class_after_a_def,
    a_read_after_the_second_def,
    keyword_argument,
    methods_and_a_parameter,
    nonlocal_names,
    global_names,
    import_as,
    except_as,
    attribute,
    unparse_round_trip,
    compile_a_parsed_tree,
    a_string_constant_is_kept,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'second_def': [('FunctionDef', 'name', '_'), ('FunctionDef', 'name', '_')],
    'class_after_a_def': [('ClassDef', 'name', '_'), ('FunctionDef', 'name', '_')],
    'a_read_after_the_second_def': [('FunctionDef', 'name', '_'), ('FunctionDef', 'name', '_'), ('Name', 'id', '_'), ('Name', 'id', 'x')],
    'keyword_argument': [('Name', 'id', 'f'), ('keyword', 'arg', '_')],
    'methods_and_a_parameter': [('ClassDef', 'name', 'C'), ('FunctionDef', 'name', '_'), ('FunctionDef', 'name', '_'), ('Name', 'id', '_'), ('arg', 'arg', '_'), ('arg', 'arg', 'self'), ('arg', 'arg', 'self')],
    'nonlocal_names': [('FunctionDef', 'name', '_'), ('FunctionDef', 'name', '_'), ('FunctionDef', 'name', 'f'), ('FunctionDef', 'name', 'g'), ('Name', 'id', '_'), ('Name', 'id', 'g'), ('Nonlocal', 'names', '_')],
    'global_names': [('FunctionDef', 'name', '_'), ('FunctionDef', 'name', '_'), ('FunctionDef', 'name', 'h'), ('Global', 'names', '_'), ('Name', 'id', '_')],
    'import_as': [('FunctionDef', 'name', '_'), ('FunctionDef', 'name', '_'), ('alias', 'asname', '_'), ('alias', 'asname', '_'), ('alias', 'name', 'os'), ('alias', 'name', 'sys')],
    'except_as': [('ExceptHandler', 'name', '_'), ('FunctionDef', 'name', '_'), ('FunctionDef', 'name', '_'), ('Name', 'id', 'E')],
    'attribute': [('Attribute', 'attr', '_'), ('FunctionDef', 'name', '_'), ('FunctionDef', 'name', '_'), ('Name', 'id', 'obj'), ('Name', 'id', 'y')],
    'unparse_round_trip': 'def _():\n    pass\n\ndef _():\n    pass\nx = _\nf(_=1)',
    'compile_a_parsed_tree': (2, ['_', 'x']),
    'a_string_constant_is_kept': ['___unused2___', '___unused___'],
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

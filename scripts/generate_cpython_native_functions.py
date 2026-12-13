#!/usr/bin/env python3
"""Regenerate ``Object class >> ___cpythonNativeStdlibFunctions___`` (environment 1)
in src/Grail-Kernel-PyEnv/Object.extension.st: for each top-level module of
Grail's stdlib that CPython also has, the module-level defs that are NOT Python
functions in CPython.

A function stored in a class body binds to the instance it is read through; a
builtin does not.  Grail implements in Python much that CPython implements in C
-- ``operator.add``, ``heapq.heappush``, ``threading.Lock`` -- so ``concat_path =
operator.add`` in a class body must not bind, though Grail's operator.add is a
function.  Object >> ___grailMayStandInForABuiltin___: asks this table which of
a module's functions are builtins in CPython, so the rest -- ``__getstate__ =
dataclasses._dataclass_getstate`` -- bind as they do there.

For each ``src/python/stdlib/<module>.py`` named in
scripts/cpython_314_stdlib_modules.txt, the module is imported in THIS CPython
and every top-level ``def`` of Grail's source is looked up in it, under its own
name and under each plain alias Grail's source gives it: a def reached under
a name that is not a ``types.FunctionType`` there (a builtin function, a bound
method, a special form, a class) is kept.  A module CPython cannot import is left out,
and Grail treats every function of a module the table does not list as
possibly native, as it did before the table existed.

Run with the SAME CPython version Grail vendors (3.14.x), isolated so the
stdlib imported is CPython's own:
    python3.14 -I scripts/generate_cpython_native_functions.py
"""
import ast
import contextlib
import importlib
import io
import os
import sys
import types
import warnings

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from tonel_methods import Method, set_methods  # noqa: E402

TONEL = os.path.join(HERE, "..", "src", "Grail-Kernel-PyEnv", "Object.extension.st")
STDLIB = os.path.join(HERE, "..", "src", "python", "stdlib")
MODULES = os.path.join(HERE, "cpython_314_stdlib_modules.txt")

# Modules whose import does something (opens a browser, prints, needs a
# display) or that exist only on Windows.
SKIP = {'antigravity', 'this', 'idlelib', 'tkinter', 'turtle', 'turtledemo', '__phello__',
        '_tkinter', 'pydoc_data', 'ensurepip', 'venv', '_pyrepl', 'msvcrt', 'winreg',
        'winsound', '_winapi', 'nt', '_wmi', '_overlapped'}


def cpython_modules():
    return {line.strip() for line in open(MODULES)
            if line.strip() and not line.startswith('#')} - SKIP


def module_level(statements):
    """The module-level statements, through the compound statements that do
    not open a scope -- ``try: from _pickle import ... except ImportError:
    dumps = _dumps'' binds at module level."""
    for node in statements:
        yield node
        if isinstance(node, (ast.If, ast.Try, ast.With, ast.For, ast.While)):
            for field in ('body', 'orelse', 'finalbody'):
                yield from module_level(getattr(node, field, []))
            for handler in getattr(node, 'handlers', []):
                yield from module_level(handler.body)


def grail_defs(module):
    """{def name: the names it is reachable under} for a top-level module's
    module-level defs, or None when Grail has no such file.  A def is reached
    under its own name and under every plain alias -- ``dumps = _dumps'',
    ``dump, dumps = _dump, _dumps'' -- and a function object cannot tell which
    name it was read by, so each of them counts."""
    path = os.path.join(STDLIB, module + '.py')
    if not os.path.isfile(path):
        return None
    with open(path, encoding='utf-8') as f:
        tree = ast.parse(f.read())
    statements = list(module_level(tree.body))
    defs = {node.name: {node.name} for node in statements
            if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef))}
    for node in statements:
        if not isinstance(node, ast.Assign):
            continue
        for target in node.targets:
            pairs = []
            if isinstance(target, ast.Name) and isinstance(node.value, ast.Name):
                pairs = [(target, node.value)]
            elif (isinstance(target, ast.Tuple) and isinstance(node.value, ast.Tuple)
                    and len(target.elts) == len(node.value.elts)):
                pairs = zip(target.elts, node.value.elts)
            for name, value in pairs:
                if (isinstance(name, ast.Name) and isinstance(value, ast.Name)
                        and value.id in defs):
                    defs[value.id].add(name.id)
    return defs


def native_functions():
    table = {}
    for module in sorted(cpython_modules()):
        defs = grail_defs(module)
        if not defs:
            continue
        try:
            with contextlib.redirect_stdout(io.StringIO()), \
                    contextlib.redirect_stderr(io.StringIO()):
                cpython = importlib.import_module(module)
        except BaseException:
            continue
        table[module] = sorted(name for name, reached in defs.items()
                               if any(hasattr(cpython, each)
                                      and not isinstance(getattr(cpython, each), types.FunctionType)
                                      for each in reached))
    return table


def main():
    warnings.simplefilter('ignore')
    table = native_functions()
    count = sum(len(names) for names in table.values())
    lines = ["___cpythonNativeStdlibFunctions___",
             "\t\"Each top-level module of Grail's stdlib that CPython has, with the",
             "\tmodule-level defs that are not Python functions there -- a builtin, a",
             "\tbound method, a special form.  %d names in %d modules; a module with none"
             % (count, sum(1 for names in table.values() if names)),
             "\tis listed with an empty array, so that it is known.  See",
             "\t___grailMayStandInForABuiltin___:.",
             "",
             "\tGENERATED by scripts/generate_cpython_native_functions.py from CPython %d.%d.%d --"
             % sys.version_info[:3],
             "\tdo not edit by hand.\"",
             "",
             "\t^ #("]
    for module, names in table.items():
        lines.append("\t\t'%s' #(%s)" % (module, ''.join(" '%s'" % n for n in names) + (' ' if names else '')))
    lines[-1] += " )"
    set_methods(TONEL, "Object", [
        Method(meta=True, category="Grail-Convenience Methods - Attribute",
               source="\n".join(lines) + "\n")])
    print("wrote %d names in %d modules into %s" % (count, len(table), os.path.relpath(TONEL)))


if __name__ == "__main__":
    main()

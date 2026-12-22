"""``exec(src, globals())`` made by code that is itself running under an
``exec`` runs in the outer exec's namespace, as CPython's does.

Inside ``exec(outer, g)``, ``globals()`` is g, so an inner
``exec(src, globals())`` binds into g, and the outer source sees what it bound,
by name and through ``globals()``.  Grail answered a view of the outer doit's
scope there, and an exec handed that view ran in a scope of its own: what the
inner source bound never reached the outer source or g, and a deletion raised
a Smalltalk error (#2962).  The same view handed to ``eval`` (a walrus) or as
exec's locals lost its bindings the same way.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import types


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def run(src, *namespaces):
    """Run src under exec, and answer what it left in each namespace, without
    the ``__builtins__`` exec puts in the globals."""
    exec(src, *namespaces)
    return [{k: v for k, v in sorted(ns.items()) if k != '__builtins__'}
            for ns in namespaces]


def module_run(src):
    m = types.ModuleType('exec_globals_inside_exec_m')
    exec(src, m.__dict__)
    return {k: v for k, v in sorted(vars(m).items())
            if not k.startswith('__')}


RESULTS = {}

RESULTS['read by name'] = observe(lambda: run(
    "exec('inner = 1', globals())\n"
    "r = inner\n", {}))

RESULTS['read through globals()'] = observe(lambda: run(
    "exec('inner = 1', globals())\n"
    "r = globals().get('inner')\n", {}))

RESULTS['a rebinding'] = observe(lambda: run(
    "x = 1\n"
    "exec('x = 2', globals())\n"
    "r = x\n", {}))

RESULTS['a deletion'] = observe(lambda: run(
    "z = 1\n"
    "exec('del z', globals())\n"
    "r = 'z' in globals()\n", {}))

RESULTS['a def reads a later outer binding'] = observe(lambda: run(
    "exec('def f():\\n    return y\\n', globals())\n"
    "y = 2\n"
    "r = f()\n"
    "del f\n", {}))

RESULTS['an outer def reads an inner binding'] = observe(lambda: run(
    "def g():\n"
    "    return inner\n"
    "exec('inner = 3', globals())\n"
    "r = g()\n"
    "del g\n", {}))

RESULTS['from a function the outer exec defined'] = observe(lambda: run(
    "def h():\n"
    "    exec('q = 5', globals())\n"
    "h()\n"
    "r = q\n"
    "del h\n", {}))

RESULTS['nested twice'] = observe(lambda: run(
    "exec(\"exec('deep = 4', globals())\", globals())\n"
    "r = deep\n", {}))

RESULTS['a copy is not the namespace'] = observe(lambda: run(
    "exec('c = 1', dict(globals()))\n"
    "r = 'c' in globals()\n", {}))

RESULTS['an import'] = observe(lambda: run(
    "exec('import types as t', globals())\n"
    "r = t.__name__\n"
    "del t\n", {}))

RESULTS['a global statement in a def the inner exec made'] = observe(lambda: run(
    "exec('def setter():\\n    global s\\n    s = 7\\n', globals())\n"
    "setter()\n"
    "r = s\n"
    "del setter\n", {}))

RESULTS['a walrus in eval'] = observe(lambda: run(
    "eval('(w := 3)', globals())\n"
    "r = w\n", {}))

RESULTS['globals() as the locals'] = observe(lambda: run(
    "exec('v = 8', {}, globals())\n"
    "r = v\n", {}))

RESULTS['two in a row'] = observe(lambda: run(
    "exec('a = 1', globals())\n"
    "exec('b = a + 1', globals())\n"
    "r = (a, b)\n", {}))

RESULTS['a code object'] = observe(lambda: run(
    "c = compile('a = 5', '<s>', 'exec')\n"
    "exec(c, globals())\n"
    "r = a\n"
    "del c\n", {}))


def raising():
    g = {}
    try:
        exec("exec('e1 = 1\\nraise ValueError', globals())\n", g)
    except ValueError:
        pass
    return {k: v for k, v in g.items() if k != '__builtins__'}


RESULTS['an exception leaving the inner exec'] = observe(raising)


def in_eval():
    g = {}
    value = eval("exec('k = 2', globals()) or k", g)
    return value, {k: v for k, v in g.items() if k != '__builtins__'}


RESULTS['inside an eval'] = observe(in_eval)

RESULTS['a module dict as the outer globals'] = observe(lambda: module_run(
    "exec('inner = 6', globals())\n"
    "r = inner\n"))

RESULTS['a deletion, a module dict as the outer globals'] = observe(lambda: module_run(
    "z = 1\n"
    "exec('del z', globals())\n"
    "r = 'z' in globals()\n"))


EXPECTED = {
    'read by name': [{'inner': 1, 'r': 1}],
    'read through globals()': [{'inner': 1, 'r': 1}],
    'a rebinding': [{'r': 2, 'x': 2}],
    'a deletion': [{'r': False}],
    'a def reads a later outer binding': [{'r': 2, 'y': 2}],
    'an outer def reads an inner binding': [{'inner': 3, 'r': 3}],
    'from a function the outer exec defined': [{'q': 5, 'r': 5}],
    'nested twice': [{'deep': 4, 'r': 4}],
    'a copy is not the namespace': [{'r': False}],
    'an import': [{'r': 'types'}],
    'a global statement in a def the inner exec made': [{'r': 7, 's': 7}],
    'a walrus in eval': [{'r': 3, 'w': 3}],
    'globals() as the locals': [{'r': 8, 'v': 8}],
    'two in a row': [{'a': 1, 'b': 2, 'r': (1, 2)}],
    'a code object': [{'a': 5, 'r': 5}],
    'an exception leaving the inner exec': {'e1': 1},
    'inside an eval': (2, {'k': 2}),
    'a module dict as the outer globals': {'inner': 6, 'r': 6},
    'a deletion, a module dict as the outer globals': {'r': False},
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

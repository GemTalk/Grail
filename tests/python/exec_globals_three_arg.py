"""``globals()`` inside ``exec(src, g, l)`` is ``g`` itself, as in CPython.

With a separate locals mapping, Grail runs the source in one scope that lays
the locals over the globals, and gave globals() a copy of g made when the call
began, so that it would not show the locals.  Nothing wrote that copy back.
A second ``exec(src, globals())`` inside the first bound into it, and neither
g nor the outer source ever saw the binding; ``globals()['x'] = 5`` was lost
the same way (#3007).  globals() is now g, and a free name in the outer
source that the scope lacks is read from g.

Two neighbours are not checked here.  The two-argument form has
exec_globals_are_the_namespace.py.  A name the scope was SEEDED with from g still reads that value after
``globals()['x'] = 9`` rewrites it during the exec.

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


RESULTS = {}


def inner_exec_then_name():
    g, l = {}, {}
    exec("exec('inner = 1', globals())\nr = inner\n", g, l)
    return g.get('inner'), l


RESULTS['an inner exec into globals(), then the name'] = observe(inner_exec_then_name)


def inner_exec_then_get():
    g, l = {}, {}
    exec("exec('inner = 1', globals())\nr = globals().get('inner')\n", g, l)
    return g.get('inner'), l


RESULTS['an inner exec into globals(), then globals().get'] = observe(inner_exec_then_get)


def identity():
    g, l = {}, {}
    g['me'] = g
    exec("r = globals() is me", g, l)
    return l['r']


RESULTS['globals() is g'] = observe(identity)


def store_then_name():
    g, l = {}, {}
    exec("globals()['x'] = 5\nr = x", g, l)
    return g.get('x'), l.get('r')


RESULTS['a store through globals(), then the name'] = observe(store_then_name)


def keys():
    g, l = {'a': 1}, {}
    exec("g2 = globals()\nr = sorted(k for k in g2 if not k.startswith('__'))", g, l)
    return l['r']


RESULTS['the keys of globals()'] = observe(keys)


def locals_not_in_globals():
    g, l = {'a': 1}, {'b': 2}
    exec("r = ('b' in globals(), 'a' in globals())", g, l)
    return l['r']


RESULTS['a locals entry is not in globals()'] = observe(locals_not_in_globals)


def global_statement():
    g, l = {}, {}
    exec("global y\ny = 3\nr = globals().get('y')", g, l)
    return g.get('y'), l.get('r')


RESULTS['a global statement, then globals()'] = observe(global_statement)


def local_binding():
    g, l = {}, {}
    exec("x = 1\nr = 'x' in globals()", g, l)
    return l.get('r'), 'x' in g


RESULTS['a binding the source makes is not in globals()'] = observe(local_binding)


def def_globals():
    g, l = {}, {}
    exec("def f(): return globals()\nr = f() is globals()", g, l)
    return l.get('r')


RESULTS["a def's globals() is the source's"] = observe(def_globals)


def delete():
    g, l = {}, {}
    exec("globals()['z'] = 7\ndel globals()['z']\nr = 'z' in globals()", g, l)
    return l.get('r'), 'z' in g


RESULTS['a delete through globals()'] = observe(delete)


def module_name():
    g, l = {'__name__': 'mymod'}, {}
    exec("class C: pass\ndef f(): pass\nr = (C.__module__, f.__module__)", g, l)
    return l['r']


RESULTS["__module__ comes from the globals' __name__"] = observe(module_name)


def module_dict():
    m = types.ModuleType('exec_globals_three_arg_m')
    sys.modules[m.__name__] = m
    try:
        l = {}
        exec("import sys\n"
             "r = globals() is sys.modules['exec_globals_three_arg_m'].__dict__\n"
             "globals()['b'] = 2\n"
             "n = __name__", m.__dict__, l)
        return l['r'], m.b, l['n']
    finally:
        del sys.modules[m.__name__]


RESULTS["a module's __dict__ as the globals"] = observe(module_dict)


def store_then_global_read():
    g, l = {}, {}
    exec("globals()['y'] = 5\nglobal y\nr = y", g, l)
    return l.get('r'), g.get('y')


RESULTS['a store through globals(), then a global read'] = observe(store_then_global_read)


def eval_identity():
    g = {}
    g['me'] = g
    return eval("globals() is me", g, {})


RESULTS['eval: globals() is g'] = observe(eval_identity)


def later_writes():
    g, l = {}, {}
    exec("d = globals()\n", g, l)
    g['later'] = 1
    return 'later' in l['d']


RESULTS['globals() sees a later write to g'] = observe(later_writes)


def dict_subclass():
    class D(dict):
        pass
    g, l = D(), {}
    exec("r = type(globals()).__name__\nglobals()['q'] = 1", g, l)
    return l['r'], g.get('q')


RESULTS['a dict subclass as the globals'] = observe(dict_subclass)


def def_reads_store():
    g, l = {}, {}
    exec("def f():\n    return x\nglobals()['x'] = 4\nr = f()", g, l)
    return l['r']


RESULTS['a def reads a global stored through globals()'] = observe(def_reads_store)


def builtins_key():
    g, l = {}, {}
    exec("r = sorted(k for k in globals())", g, l)
    return l['r']


RESULTS['globals() holds __builtins__'] = observe(builtins_key)

EXPECTED = {
    'an inner exec into globals(), then the name': (1, {'r': 1}),
    'an inner exec into globals(), then globals().get': (1, {'r': 1}),
    'globals() is g': True,
    'a store through globals(), then the name': (5, 5),
    'the keys of globals()': ['a'],
    'a locals entry is not in globals()': (False, True),
    'a global statement, then globals()': (3, 3),
    'a binding the source makes is not in globals()': (False, False),
    "a def's globals() is the source's": True,
    'a delete through globals()': (False, False),
    "__module__ comes from the globals' __name__": ('mymod', 'mymod'),
    "a module's __dict__ as the globals": (True, 2, 'exec_globals_three_arg_m'),
    'a store through globals(), then a global read': (5, 5),
    'eval: globals() is g': True,
    'globals() sees a later write to g': True,
    'a dict subclass as the globals': ('D', 1),
    'a def reads a global stored through globals()': 4,
    'globals() holds __builtins__': ['__builtins__'],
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

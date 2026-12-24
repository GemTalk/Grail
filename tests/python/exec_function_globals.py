"""A function exec() or eval() makes has the globals mapping it was handed as
``__globals__``.

CPython's ``f.__globals__`` is the dict the code ran in, so ``exec(src, ns)``
gives every def and lambda in src ``ns`` itself, and so do the methods of a
class src defines. typing.get_type_hints and annotationlib evaluate string
annotations there (test_future_stmt's
test_get_type_hints_on_func_with_variadic_arg).

In Grail a function exec() made had no ``__globals__`` at all, on both arms
(#2783). A method of a class it made answered the exec's internal scope, a
SymbolDictionary: not ``ns``, the wrong type, and blind to anything the caller
added to ``ns`` afterwards. Now each def site an exec compiles is stamped with
the mapping, and that mapping is brought up to date with what the running exec
has bound so far before it is answered.

Bringing it up to date wrote the exec's bindings back over whatever the
caller had done to the dict since the exec returned: after ``ns['x'] = 2``,
merely reading ``ns['f'].__globals__`` put the old x back, a replaced
``__builtins__`` came back as the real builtins, and a deleted name came back
(#3150). Only what the scope bound since it last matched the dict is written
now, which the ``a_later_*`` checks and the two that follow them pin.

Each check builds its own namespaces, so ``--emit``'s second call of
``_results()`` sees the same thing. Every EXPECTED value was produced by
running this file under CPython 3.14 (``--emit``), not written by hand.
"""

import sys


def plain_def():
    ns = {}
    exec('def f(): pass', ns)
    return ns['f'].__globals__ is ns


def plain_lambda():
    ns = {}
    exec('g = lambda: 0', ns)
    return ns['g'].__globals__ is ns


def nested_def():
    ns = {}
    exec('def outer():\n    def inner(): pass\n    return inner\n', ns)
    return ns['outer']().__globals__ is ns


def class_methods():
    ns = {}
    exec('class K:\n'
         '    def m(self):\n'
         '        def inner(): pass\n'
         '        return inner\n'
         '    if True:\n'
         '        def cond(self): pass\n'
         '    lam = lambda self: 0\n', ns)
    k = ns['K']
    return [k.m.__globals__ is ns, k().m.__globals__ is ns,
            k().m().__globals__ is ns, k.cond.__globals__ is ns,
            k.lam.__globals__ is ns]


def three_argument_exec():
    g, l = {}, {}
    exec('def f(): pass', g, l)
    return [l['f'].__globals__ is g, 'f' in g]


def dict_subclass():
    class D(dict):
        pass
    d = D()
    exec('def f(): pass', d)
    return [d['f'].__globals__ is d, type(d['f'].__globals__).__name__]


def eval_lambda():
    e = {'z': 4}
    f = eval('lambda: z', e)
    return [f.__globals__ is e, f()]


def one_code_object_two_dicts():
    code = compile('def f(): return y', '<fixture>', 'exec')
    a, b = {'y': 'a'}, {'y': 'b'}
    exec(code, a)
    exec(code, b)
    return [a['f'].__globals__ is a, b['f'].__globals__ is b, a['f'](), b['f']()]


def hints_during_the_exec():
    ns = {}
    exec('from __future__ import annotations\n'
         'class StarredC: pass\n'
         'class C:\n'
         '    def __iter__(self):\n'
         '        yield StarredC()\n'
         'c = C()\n'
         'def f(*args: *c): pass\n'
         'import typing\n'
         'hints = typing.get_type_hints(f)\n', ns)
    return type(ns['hints']['args']).__name__


def bound_so_far_identity():
    ns = {}
    ns['ns_id'] = ns
    exec('a = 1\n'
         'def f(): pass\n'
         'seen = (f.__globals__ is ns_id, "a" in f.__globals__)\n', ns)
    return ns['seen']


def hints_after_a_later_binding():
    ns = {}
    exec('from __future__ import annotations\n'
         'def f(x: Later) -> Later: pass\n', ns)
    ns['Later'] = int
    import typing
    return sorted((k, v.__name__) for k, v in typing.get_type_hints(ns['f']).items())


def method_hints_after_a_later_binding():
    ns = {}
    exec('from __future__ import annotations\n'
         'class K:\n'
         '    def m(self, x: Later): pass\n', ns)
    ns['Later'] = str
    import typing
    return sorted((k, v.__name__) for k, v in typing.get_type_hints(ns['K'].m).items())


def keys_after_the_exec():
    ns = {}
    exec('a = 1\n'
         'def f(): pass\n'
         'probe = f.__globals__\n'
         'b = 2\n', ns)
    return sorted(k for k in ns if k != '__builtins__')


def a_later_store_survives_a_read():
    ns = {}
    exec('x = 1\ndef f():\n    return x\n', ns)
    ns['x'] = 2
    ns['f'].__globals__
    return ns['x']


def a_later_builtins_survives_a_read():
    ns = {}
    exec('def f(): pass\n', ns)
    ns['__builtins__'] = {'len': 7}
    ns['f'].__globals__
    return ns['__builtins__']


def a_later_delete_survives_a_read():
    ns = {}
    exec('x = 1\ndef f(): pass\n', ns)
    del ns['x']
    ns['f'].__globals__
    return 'x' in ns


def a_global_write_then_a_later_store():
    ns = {}
    exec('x = 1\ndef f():\n    global x\n    x = 5\n', ns)
    ns['f']()
    first = ns['f'].__globals__['x']
    ns['x'] = 7
    return [first, ns['f'].__globals__['x']]


def rebound_to_the_earlier_value_in_a_second_exec():
    ns = {}
    exec('x = 1', ns)
    ns['x'] = 2
    exec('x = 1\ndef f(): pass\nseen = f.__globals__["x"]\n', ns)
    return ns['seen']


def _results():
    out = {}
    checks = {
        'plain_def': plain_def,
        'plain_lambda': plain_lambda,
        'nested_def': nested_def,
        'class_methods': class_methods,
        'three_argument_exec': three_argument_exec,
        'dict_subclass': dict_subclass,
        'eval_lambda': eval_lambda,
        'one_code_object_two_dicts': one_code_object_two_dicts,
        'hints_during_the_exec': hints_during_the_exec,
        'bound_so_far_identity': bound_so_far_identity,
        'hints_after_a_later_binding': hints_after_a_later_binding,
        'method_hints_after_a_later_binding': method_hints_after_a_later_binding,
        'keys_after_the_exec': keys_after_the_exec,
        'a_later_store_survives_a_read': a_later_store_survives_a_read,
        'a_later_builtins_survives_a_read': a_later_builtins_survives_a_read,
        'a_later_delete_survives_a_read': a_later_delete_survives_a_read,
        'a_global_write_then_a_later_store': a_global_write_then_a_later_store,
        'rebound_to_the_earlier_value_in_a_second_exec':
            rebound_to_the_earlier_value_in_a_second_exec,
    }
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'plain_def': True,
    'plain_lambda': True,
    'nested_def': True,
    'class_methods': [True, True, True, True, True],
    'three_argument_exec': [True, False],
    'dict_subclass': [True, 'D'],
    'eval_lambda': [True, 4],
    'one_code_object_two_dicts': [True, True, 'a', 'b'],
    'hints_during_the_exec': 'StarredC',
    'bound_so_far_identity': (True, True),
    'hints_after_a_later_binding': [('return', 'int'), ('x', 'int')],
    'method_hints_after_a_later_binding': [('x', 'str')],
    'keys_after_the_exec': ['a', 'b', 'f', 'probe'],
    'a_later_store_survives_a_read': 2,
    'a_later_builtins_survives_a_read': {'len': 7},
    'a_later_delete_survives_a_read': False,
    'a_global_write_then_a_later_store': [5, 7],
    'rebound_to_the_earlier_value_in_a_second_exec': 1,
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

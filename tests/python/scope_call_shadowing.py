"""Fixture (#2374): a binding named ``globals'', ``locals'', ``vars'' or
``dir'' shadows the builtin, and a call of it calls the binding.

CPython has no ``globals()'' form: the compiler loads the NAME, as for any
call, and only the builtin function itself reads the calling frame.  Grail
rewrites a bare no-argument call of each of the four at compile time, so the
rewrite has to stand down wherever the name is not the builtin:

  * a local, parameter, import, def or class of a def or lambda, an enclosing
    def's binding (a closure, ``nonlocal'' too), and a comprehension target:
    known at compile time, an ordinary call;
  * a class-body binding, once the class body has bound it;
  * a MODULE global, which comes and goes at run time -- before it is bound,
    after ``del'', bound by a def's ``global'' declaration, or through the
    module's namespace by no statement at all.  The builtin is called whenever
    the module does not hold the name at the moment of the call.

Where the name is not bound, the builtin's answer is unchanged, and
``builtins.locals()'' / ``builtins.globals()'' still read the caller.  The
module-level and class-body shapes are scope_call_shadowing_body.py.

Both arms (IR, and GRAIL_IR_CODEGEN=0) must agree with CPython.
"""
import builtins
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
BODY = 'scope_call_shadowing_body'
MODDEF = 'scope_call_shadowing_moddef'


def kind(v):
    if isinstance(v, dict):
        if v.get('__name__') == __name__:
            return 'module-ns'
        return ('dict', sorted(k for k in v if not k.startswith('_')))
    if isinstance(v, list):
        if '__name__' in v:
            return 'module-dir'
        return ('list', sorted(x for x in v if not x.startswith('_')))
    return v


def summarize(v):
    # A wrong answer is often a namespace that holds the results themselves;
    # keep it printable.
    if isinstance(v, tuple):
        return tuple(summarize(x) for x in v)
    if isinstance(v, dict):
        return kind(v)
    if isinstance(v, list):
        if all(isinstance(x, str) for x in v):
            return 'module-dir' if '__name__' in v else v
        return [summarize(x) for x in v]
    if v is None or isinstance(v, (str, int)):
        return v
    return '<%s>' % type(v).__name__


def guarded(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__


# Function scope.

def def_locals():
    globals = lambda: 'g-local'
    locals = lambda: 'l-local'
    vars = lambda: 'v-local'
    dir = lambda: 'd-local'
    return (globals(), locals(), vars(), dir())


def def_params(globals, locals, vars, dir):
    return (globals(), locals(), vars(), dir())


def def_import():
    from os import getpid as dir
    from os import getcwd as globals
    return (type(dir()).__name__, type(globals()).__name__)


def def_def_and_class():
    def vars():
        return 'v-def'

    class locals:
        def __new__(cls):
            return 'l-class'
    return (vars(), locals())


def def_closure():
    dir = lambda: 'd-outer'

    def inner():
        return dir()
    return inner()


def def_nonlocal():
    globals = lambda: 'g-first'

    def inner():
        nonlocal globals
        globals = lambda: 'g-second'
    inner()
    return globals()


def def_unbound_local():
    try:
        dir()
    except UnboundLocalError:
        return 'UnboundLocalError'
    dir = 1


def def_deleted_local():
    locals = lambda: 'l'
    del locals
    try:
        return locals()
    except UnboundLocalError:
        return 'UnboundLocalError'


def def_for_with_except():
    for vars in [lambda: 'v-for']:
        pass
    try:
        raise KeyError
    except KeyError as dir:
        got = type(guarded(lambda: dir)).__name__
    return (vars(), got)


def def_comprehension_target():
    return [dir() for dir in [lambda: 'c-target']]


def def_comprehension_outer():
    vars = lambda: 'v-outer'
    return [vars() for x in [1]]


def def_lambda_param():
    return (lambda dir: dir())(lambda: 'lam-param')


def def_lambda_closure():
    locals = lambda: 'l-closure'
    return (lambda: locals())()


def def_class_body_sees_local():
    globals = lambda: 'g-enclosing'

    class K:
        g = globals()
    return K.g


def def_class_body_binds():
    class K:
        globals = lambda: 'g-mine'
        g = globals()
        dir = lambda: ['d-mine']
        d = dir()
    return (K.g, K.d)


def def_walrus():
    (dir := (lambda: 'd-walrus'))
    return dir()


def def_match():
    match (lambda: 'v-match'):
        case vars:
            return vars()


# The builtins, where nothing binds the name.

def def_not_shadowed():
    here = 1
    return (kind(globals()), kind(locals()), kind(vars()), kind(dir()))


def def_builtins_attribute():
    here = 1
    return (kind(builtins.globals()), kind(builtins.locals()))


def def_builtins_alias():
    locals = builtins.locals
    here = 1
    return kind(locals())


def def_builtins_values():
    # dir() and vars() with no argument, called as values (#2374 relies on them
    # for a module def named dir called before it is bound).
    here = 1
    d = dir
    v = vars
    return (kind(builtins.dir()), kind(builtins.vars()), kind(d()), kind(v()))


def def_global_alias():
    g = globals
    here = 1
    return kind(g())


def lambda_not_shadowed():
    return (lambda p: (kind(locals()), kind(dir())))(1)


def comprehension_not_shadowed():
    return [kind(locals()) for p in [1]]


r = {}
for fn in (def_locals, def_import, def_def_and_class, def_closure, def_nonlocal,
           def_unbound_local, def_deleted_local, def_for_with_except,
           def_comprehension_target, def_comprehension_outer, def_lambda_param,
           def_lambda_closure, def_class_body_sees_local, def_class_body_binds,
           def_walrus, def_match, def_not_shadowed, def_builtins_attribute,
           def_builtins_alias, def_builtins_values, def_global_alias, lambda_not_shadowed,
           comprehension_not_shadowed):
    r[fn.__name__] = summarize(guarded(fn))
r['def_params'] = summarize(guarded(lambda: def_params(
    lambda: 'g-param', lambda: 'l-param', lambda: 'v-param', lambda: 'd-param')))

for name, prefix in ((BODY, 'module.'), (MODDEF, 'moddef.')):
    sys.modules.pop(name, None)
    try:
        body = __import__(name)
        for key, value in body.R.items():
            r[prefix + key] = summarize(value)
    except Exception as e:
        r[prefix + 'import'] = '%s: %s' % (type(e).__name__, e)
    finally:
        sys.modules.pop(name, None)

EXPECTED = {
    'def_locals': ('g-local', 'l-local', 'v-local', 'd-local'),
    'def_params': ('g-param', 'l-param', 'v-param', 'd-param'),
    'def_import': ('int', 'str'),
    'def_def_and_class': ('v-def', 'l-class'),
    'def_closure': 'd-outer',
    'def_nonlocal': 'g-second',
    'def_unbound_local': 'UnboundLocalError',
    'def_deleted_local': 'UnboundLocalError',
    'def_for_with_except': ('v-for', 'KeyError'),
    'def_comprehension_target': ['c-target'],
    'def_comprehension_outer': ['v-outer'],
    'def_lambda_param': 'lam-param',
    'def_lambda_closure': 'l-closure',
    'def_class_body_sees_local': 'g-enclosing',
    'def_class_body_binds': ('g-mine', ['d-mine']),
    'def_walrus': 'd-walrus',
    'def_match': 'v-match',
    'def_not_shadowed': ('module-ns', ('dict', ['here']), ('dict', ['here']),
                         ('list', ['here'])),
    'def_builtins_attribute': ('module-ns', ('dict', ['here'])),
    'def_builtins_alias': ('dict', ['here', 'locals']),
    'def_global_alias': 'module-ns',
    'lambda_not_shadowed': (('dict', ['p']), ('list', ['p'])),
    'comprehension_not_shadowed': [('dict', ['p'])],
    'module.module_unbound': ('module-ns', 'module-ns', 'module-ns', 'module-dir'),
    'module.def_unbound': ('module-ns', ('dict', ['here']), ('dict', ['here']),
                           ('list', ['here'])),
    'module.class_unbound': ('module-ns', ('dict', ['a']), ('dict', ['a']), ('list', ['a'])),
    'module.module_bound': ('g-module', 'int', 'v-module', 'module-dir'),
    'module.def_bound': ('g-module', 'int', 'v-module', ('list', ['here'])),
    'module.class_bound': ('g-module', 'int', 'v-module', ('list', [])),
    'module.class_over_module': ('g-module', 'g-class'),
    'module.module_deleted': ('module-ns', 'module-ns', 'module-ns', 'module-dir'),
    'module.def_deleted': ('module-ns', ('dict', ['here']), ('dict', ['here']),
                           ('list', ['here'])),
    'module.global_decl_unbound': ('dict', ['inner']),
    'module.global_decl_rebind': 'l-global',
    'module.global_decl_module': 'l-global',
    'module.global_decl_def': 'l-global',
    'module.dynamic_def': 'v-dynamic',
    'module.dynamic_module': 'v-dynamic',
    'module.dynamic_deleted': ('dict', ['here']),
    'module.class_binds': (['d-class'], 'g-class', 'l-class', 'v-class'),
    'module.class_binds_later': ('dict', []),
    'module.class_method_skips_class': ('dict', ['self']),
    'module.class_comprehension_skips_class': [('dict', ['x'])],
    'module.class_comprehension_target': ['target'],
    'module.class_lambda_skips_class': ('dict', []),
    'module.class_eval_with_shadows': 6,
    'module.module_comprehension_target': ['c-target'],
    'module.module_lambda_param': 'lam-param',
    'module.module_lambda_default': 'lam-default',
    'module.module_lambda_unbound': ('dict', []),
    'moddef.module_def_before': 'module-dir',
    'moddef.def_module_def_before': ('list', ['here']),
    'moddef.module_def_after': 'd-def',
    'moddef.def_module_def_after': 'd-def',
    'moddef.class_module_def_after': 'd-def',
    'def_builtins_values': (('list', ['d', 'here', 'v']), ('dict', ['d', 'here', 'v']),
                            ('list', ['d', 'here', 'v']), ('dict', ['d', 'here', 'v'])),
}

# KNOWN GAPS, held apart from EXPECTED: CPython's answers, which Grail does not
# give yet, for reasons other than #2374.
#   module.module_comprehension_unbound  vars() in a module-level comprehension
#                      lists the module's globals beside the targets (#2396).
#   moddef.class_module_def_before  dir() in a class body, in a module whose
#                      def named dir has not run yet: the call is the module's
#                      (a method of the module), which hands it to the builtin's
#                      value, and that reads the frame.  On the IR arm the class
#                      body's frame answers the class namespace (#2410), so it
#                      agrees there; the text arm has no class-body frame (P6).
#   module.class_def_named  a class-body def named like a builtin does not shadow
#                      it in a class-body call (``def len'' too): the builtin
#                      fast path's shadow test reads class attributes only.
KNOWN = {
    'module.module_comprehension_unbound': [('dict', ['x'])],
    'module.class_def_named': 'd-method',
    'moddef.class_module_def_before': ('list', ['b']),
}
KNOWN_ACTUAL = {k: r.pop(k, '<missing>') for k in KNOWN}
KNOWN_DISAGREEING = sorted(k for k in KNOWN if KNOWN_ACTUAL[k] != KNOWN[k])

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-44s -> %.160r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    for key in KNOWN:
        print('%-5s %-44s -> %.160r' % ('OK' if KNOWN_ACTUAL[key] == KNOWN[key] else 'FAIL',
                                    key, KNOWN_ACTUAL[key]))
    for key in sorted(set(r) - set(EXPECTED)):
        print('FAIL  %-44s -> %.160r (unexpected key)' % (key, r[key]))
    print(SUMMARY)

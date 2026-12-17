# Module body for scope_call_shadowing.py (#2374): module-level and
# class-body shapes, where the binding of ``globals'', ``locals'', ``vars''
# and ``dir'' is a module global that comes and goes at run time.
#
# Results go into R; the fixture compares them with CPython's.  kind() reduces
# a namespace to something comparable across implementations.

R = {}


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


def four_in_def():
    here = 1
    return (kind(globals()), kind(locals()), kind(vars()), kind(dir()))


# 1. Nothing binds the four yet: the builtins, at module level and in a def.
R['module_unbound'] = (kind(globals()), kind(locals()), kind(vars()), kind(dir()))
R['def_unbound'] = four_in_def()


class BeforeBinding:
    a = 1
    seen = (kind(globals()), kind(locals()), kind(vars()), kind(dir()))


R['class_unbound'] = BeforeBinding.seen

# 2. The module binds three of them, three different ways.  A def named dir is
# scope_call_shadowing_moddef.py: a module def is a method of the module, so it
# changes how every call of the name is compiled, and a name the module both
# assigns and defs is called as the def before the def statement runs, once
# the assignment is deleted -- a separate defect.
globals = lambda: 'g-module'


class vars:
    def __new__(cls):
        return 'v-module'


from os import getpid as locals

R['module_bound'] = (globals(), type(locals()).__name__, vars(), kind(dir()))
R['def_bound'] = (lambda t: (t[0], type(t[1]).__name__, t[2], t[3]))(four_in_def())


class AfterBinding:
    seen = (globals(), type(locals()).__name__, vars(), kind(dir()))


R['class_bound'] = AfterBinding.seen


class ClassOverModule:
    # The class's own binding wins over the module's, once it is bound.
    before = globals()
    globals = lambda: 'g-class'
    after = globals()


R['class_over_module'] = (ClassOverModule.before, ClassOverModule.after)

# 3. del: the builtins come back.
del globals, locals, vars
R['module_deleted'] = (kind(globals()), kind(locals()), kind(vars()), kind(dir()))
R['def_deleted'] = four_in_def()


# 4. ``global locals'' in a def, which then binds it for the whole module.
def rebind_locals():
    global locals
    locals = lambda: 'l-global'
    return locals()


def reads_global_decl():
    global vars
    inner = 2
    return kind(vars())


R['global_decl_unbound'] = reads_global_decl()
R['global_decl_rebind'] = rebind_locals()
R['global_decl_module'] = locals()
R['global_decl_def'] = four_in_def()[1]
del locals

# 5. A binding made through the module's namespace at run time, which no
# statement of this module names.
globals()['vars'] = lambda: 'v-dynamic'
R['dynamic_def'] = four_in_def()[2]
R['dynamic_module'] = vars()
del globals()['vars']
R['dynamic_deleted'] = four_in_def()[2]

# 6. Class bodies.
class ClassBinds:
    dir = lambda: ['d-class']
    l = dir()
    globals = lambda: 'g-class'
    g = globals()
    locals = lambda: 'l-class'
    lo = locals()
    vars = lambda: 'v-class'
    v = vars()


R['class_binds'] = (ClassBinds.l, ClassBinds.g, ClassBinds.lo, ClassBinds.v)


class ClassBindsLater:
    early = kind(vars())
    vars = lambda: 'later'


R['class_binds_later'] = ClassBindsLater.early


class ClassDefNamed:
    def dir():
        return 'd-method'
    r = dir()


R['class_def_named'] = ClassDefNamed.r


class ClassEvalExecBinds:
    # #2408: a class attribute named eval or exec is called as the attribute;
    # before it is bound, the bare call reads the class namespace (#2341).
    a = 2
    early = eval('a + 1')
    eval = lambda s: 'e-class'
    exec = lambda s: 'x-class'
    r = (eval('1'), exec('pass'))


R['class_eval_exec_binds'] = (ClassEvalExecBinds.early, ClassEvalExecBinds.r)


class ClassMethodSkipsClass:
    vars = lambda: 'class'

    def m(self):
        return kind(vars())


R['class_method_skips_class'] = ClassMethodSkipsClass().m()


class ClassComprehensionSkipsClass:
    locals = lambda: 'class'
    r = [kind(locals()) for x in [1]]


R['class_comprehension_skips_class'] = ClassComprehensionSkipsClass.r


class ClassComprehensionTarget:
    r = [dir() for dir in [lambda: 'target']]


R['class_comprehension_target'] = ClassComprehensionTarget.r


class ClassLambdaSkipsClass:
    vars = lambda: 'class'
    f = lambda: kind(vars())


R['class_lambda_skips_class'] = ClassLambdaSkipsClass.f()


class ClassEvalWithShadows:
    # A bare eval() reads the frame's own globals and locals, whatever the
    # class has bound to those names.
    globals = lambda: 'g-class'
    locals = lambda: 'l-class'
    x = 5
    r = eval('x + 1')


R['class_eval_with_shadows'] = ClassEvalWithShadows.r

# 7. Comprehensions and lambdas at module level.
R['module_comprehension_target'] = [dir() for dir in [lambda: 'c-target']]
R['module_comprehension_unbound'] = [kind(vars()) for x in [1]]
R['module_lambda_param'] = (lambda dir: dir())(lambda: 'lam-param')
R['module_lambda_default'] = (lambda locals=lambda: 'lam-default': locals())()
R['module_lambda_unbound'] = (lambda: kind(vars()))()
R['module_eval_comprehension_target'] = [eval('1') for eval in [lambda s: 'e-target']]
R['module_eval_lambda_param'] = (lambda exec: exec('pass'))(lambda s: 'x-lam-param')


# 8. A module global named eval or exec (#2408): a def, a lambda, a
# comprehension and a class body call it while the module holds it, and the
# builtin, reading their own scope, when it does not.
def evals_in_def():
    here = 4
    return (eval('here + 1'), [eval('t') for t in ['t-comp']])


evals_in_lambda = lambda here=6: eval('here + 1')


class EvalBeforeModuleBinding:
    here = 8
    r = eval('here + 1')


R['eval_module_unbound'] = (evals_in_def(), evals_in_lambda(),
                            EvalBeforeModuleBinding.r)
eval = lambda s: 'e-module'


class EvalAfterModuleBinding:
    here = 8
    r = eval('here + 1')


R['eval_module_bound'] = (evals_in_def(), evals_in_lambda(),
                          EvalAfterModuleBinding.r)
del eval
R['eval_module_deleted'] = (evals_in_def(), evals_in_lambda())


# 9. A class-body def, @staticmethod, method alias or nested class named like
# a builtin is called as the class's binding once its statement has run, and
# the builtin before it (#2409).
class ClassDefsNamedLikeBuiltins:
    before = len([1])

    def len(x):
        return 'mine'
    r = len([1])

    @staticmethod
    def max(*a):
        return 'static'
    m = max(1, 2)

    def _abs(x):
        return 'alias'
    abs = _abs
    a = abs(-1)

    class min:
        def __new__(cls, *a):
            return 'nested-class'
    n = min(1, 2)


R['class_defs_named_like_builtins'] = (
    ClassDefsNamedLikeBuiltins.before, ClassDefsNamedLikeBuiltins.r,
    ClassDefsNamedLikeBuiltins.m, ClassDefsNamedLikeBuiltins.a,
    ClassDefsNamedLikeBuiltins.n)


# 10. A class body that binds a builtin's name in a loop, ``if'', ``try'',
# ``with'' or a walrus reads and calls its binding (#2505), and the builtin
# when the binding did not run.
class WalrusBinds:
    y = (len := 7) + 1
    x = len


class ForBinds:
    for len in (lambda s: 'l-for',):
        pass
    x = len('ab')


class IfBinds:
    if True:
        len = 11
    x = len


class IfDoesNotBind:
    if False:
        len = 11
    x = len('abc')


class TryBinds:
    try:
        len = 12
    except Exception:
        pass
    x = len


class WithBinds:
    import contextlib
    with contextlib.nullcontext(13) as len:
        pass
    x = len


R['class_conditional_binds'] = (WalrusBinds.x, ForBinds.x, IfBinds.x,
                                IfDoesNotBind.x, TryBinds.x, WithBinds.x)


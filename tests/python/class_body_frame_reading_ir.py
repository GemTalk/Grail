"""Fixture: the frame-reading shapes of a class body (plan P3.7b), each checked
with the class at MODULE level (``m_'') and inside a def (``l_'', a method-local
class, which the IR arm builds through a helper of its own).  Every expectation
is CPython 3.14's, verified by running this file directly; the IR arm,
``GRAIL_IR_CLASS_HELPER=0'' and ``GRAIL_IR_CODEGEN=0'' all agree with it.

* ``dir_*'': ``dir()'' in a class body is the sorted names the body has bound
  so far (the class's ``__module__'' / ``__qualname__'' left out, #2346), in an
  ``if'', in a def default; ``dir(obj)'' is the ordinary call.
* ``globals_*'': ``globals()'' in a class body, as an ``eval'' / ``exec''
  argument, stored through, in a comprehension, a default, a nested class.
* ``comp_*'' / ``setcomp_*'' / ``dictcomp_*'': ``locals()'', ``vars()'' and
  ``dir()'' in a comprehension of a class body see the comprehension's own
  targets, nested comprehensions' too, and the first iterable the class body.
* ``lambda_walrus*'': a walrus in a class-body lambda binds the lambda's frame,
  not the class -- in a comprehension in the lambda, a nested lambda, a cell,
  a default, a decorator, an ``if'', a nested class.
* ``lambda_yield*'': a class-body lambda with a ``yield'' is a generator.
* ``super_*'': ``super'' as a value, an explicit ``super(C, obj)'' call, and a
  class ``super'' the enclosing def binds, read from the body, a default, a
  decorator, a lambda, an ``if'' and a comprehension.
* ``class*'' / ``classdict*'': ``__class__'' and ``__classdict__'' in a lambda
  or generator expression of a default, a decorator, an annotation, an ``if'' or
  a loop are the class's own cells; bare in the body, a default or a decorator,
  ``__class__'' is the enclosing class's cell or a NameError.

Not checked here (Grail differs from CPython on every arm, for reasons outside
P3.7b): a genexp's ``.0'' and a free variable in a class-body comprehension's
locals(); a binding named ``dir'' / ``globals'', ``super'' or ``__class__'' in
the body, read by a value or a default (a decorator reads it);
``super()'' directly in a module-level class body; ``__class__'' in the default
of a def in a class-body ``if'' / ``try'' and in an annotation.
"""

r = {}


def record(key, fn):
    try:
        r[key] = fn()
    except Exception as exc:
        r[key] = '%s: %s' % (type(exc).__name__, exc)


class B:
    def hi(self):
        return 'B'


def keep(x):
    def d(f):
        f.k = x
        return f
    return d


# ---- dir_body ----
class C:
    b = 2
    a = 1
    l = dir()
record('m_dir_body', lambda: [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')])


def l_dir_body():
    class C:
        b = 2
        a = 1
        l = dir()
    return [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')]


record('l_dir_body', l_dir_body)

# ---- dir_body_after_def ----
class C:
    def m(self):
        pass
    l = dir()
record('m_dir_body_after_def', lambda: [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')])


def l_dir_body_after_def():
    class C:
        def m(self):
            pass
        l = dir()
    return [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')]


record('l_dir_body_after_def', l_dir_body_after_def)

# ---- dir_body_in_if ----
class C:
    a = 1
    if a:
        l = dir()
record('m_dir_body_in_if', lambda: [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')])


def l_dir_body_in_if():
    class C:
        a = 1
        if a:
            l = dir()
    return [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')]


record('l_dir_body_in_if', l_dir_body_in_if)

# ---- dir_body_expr ----
class C:
    a = 1
    n = len(dir()) > 0
    k = 'a' in dir()
record('m_dir_body_expr', lambda: (C.n, C.k))


def l_dir_body_expr():
    class C:
        a = 1
        n = len(dir()) > 0
        k = 'a' in dir()
    return (C.n, C.k)


record('l_dir_body_expr', l_dir_body_expr)

# ---- dir_body_arg ----
class C:
    n = 'real' in dir(int)
record('m_dir_body_arg', lambda: C.n)


def l_dir_body_arg():
    class C:
        n = 'real' in dir(int)
    return C.n


record('l_dir_body_arg', l_dir_body_arg)

# ---- dir_body_before_any ----
class C:
    l = dir()
record('m_dir_body_before_any', lambda: [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')])


def l_dir_body_before_any():
    class C:
        l = dir()
    return [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')]


record('l_dir_body_before_any', l_dir_body_before_any)

# ---- dir_body_reads_later ----
class C:
    l = dir()
    a = 1
record('m_dir_body_reads_later', lambda: [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')])


def l_dir_body_reads_later():
    class C:
        l = dir()
        a = 1
    return [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')]


record('l_dir_body_reads_later', l_dir_body_reads_later)

# ---- globals_body ----
class C:
    g = globals()
record('m_globals_body', lambda: (C.g is globals(), 'make' in C.g or 'C' in C.g))


def l_globals_body():
    class C:
        g = globals()
    return (C.g is globals(), 'make' in C.g or 'C' in C.g)


record('l_globals_body', l_globals_body)

# ---- globals_eval_both ----
class C:
    a = 1
    b = eval('a + 1', globals(), locals())
record('m_globals_eval_both', lambda: C.b)


def l_globals_eval_both():
    class C:
        a = 1
        b = eval('a + 1', globals(), locals())
    return C.b


record('l_globals_eval_both', l_globals_eval_both)

# ---- globals_eval_one ----
G = 41
class C:
    b = eval('G + 1', globals())
record('m_globals_eval_one', lambda: C.b)


def l_globals_eval_one():
    class C:
        b = eval('G + 1', globals())
    return C.b


record('l_globals_eval_one', l_globals_eval_one)

# ---- globals_store ----
class C:
    globals()['G2'] = 5
record('m_globals_store', lambda: G2)


def l_globals_store():
    class C:
        globals()['G2'] = 5
    return G2


record('l_globals_store', l_globals_store)

# ---- globals_subscript_read ----
G = 41
class C:
    v = globals()['G']
record('m_globals_subscript_read', lambda: C.v)


def l_globals_subscript_read():
    class C:
        v = globals()['G']
    return C.v


record('l_globals_subscript_read', l_globals_subscript_read)

# ---- globals_in_comp ----
class C:
    l = [globals() is gg for gg in [globals()]]
record('m_globals_in_comp', lambda: C.l)


def l_globals_in_comp():
    class C:
        l = [globals() is gg for gg in [globals()]]
    return C.l


record('l_globals_in_comp', l_globals_in_comp)

# ---- globals_def_default ----
class C:
    def m(self, g=globals()):
        return g
record('m_globals_def_default', lambda: C().m() is globals())


def l_globals_def_default():
    class C:
        def m(self, g=globals()):
            return g
    return C().m() is globals()


record('l_globals_def_default', l_globals_def_default)

# ---- globals_exec_both ----
class C:
    exec('c = 3', globals(), locals())
record('m_globals_exec_both', lambda: getattr(C, 'c', 'MISSING'))


def l_globals_exec_both():
    class C:
        exec('c = 3', globals(), locals())
    return getattr(C, 'c', 'MISSING')


record('l_globals_exec_both', l_globals_exec_both)

# ---- globals_nested_class ----
class C:
    class D:
        g = globals()
record('m_globals_nested_class', lambda: C.D.g is globals())


def l_globals_nested_class():
    class C:
        class D:
            g = globals()
    return C.D.g is globals()


record('l_globals_nested_class', l_globals_nested_class)

# ---- comp_locals ----
class C:
    a = 1
    l = [sorted(locals()) for x in range(1)]
record('m_comp_locals', lambda: C.l)


def l_comp_locals():
    class C:
        a = 1
        l = [sorted(locals()) for x in range(1)]
    return C.l


record('l_comp_locals', l_comp_locals)

# ---- comp_vars ----
class C:
    a = 1
    l = [sorted(vars()) for x in range(1)]
record('m_comp_vars', lambda: C.l)


def l_comp_vars():
    class C:
        a = 1
        l = [sorted(vars()) for x in range(1)]
    return C.l


record('l_comp_vars', l_comp_vars)

# ---- comp_dir ----
class C:
    a = 1
    l = [dir() for x in range(1)]
record('m_comp_dir', lambda: C.l)


def l_comp_dir():
    class C:
        a = 1
        l = [dir() for x in range(1)]
    return C.l


record('l_comp_dir', l_comp_dir)

# ---- setcomp_locals ----
class C:
    l = {tuple(sorted(locals())) for x in range(1)}
record('m_setcomp_locals', lambda: C.l)


def l_setcomp_locals():
    class C:
        l = {tuple(sorted(locals())) for x in range(1)}
    return C.l


record('l_setcomp_locals', l_setcomp_locals)

# ---- dictcomp_locals ----
class C:
    l = {x: sorted(locals()) for x in range(1)}
record('m_dictcomp_locals', lambda: C.l)


def l_dictcomp_locals():
    class C:
        l = {x: sorted(locals()) for x in range(1)}
    return C.l


record('l_dictcomp_locals', l_dictcomp_locals)

# ---- comp_nested_locals ----
class C:
    l = [[sorted(locals()) for y in range(1)] for x in range(1)]
record('m_comp_nested_locals', lambda: C.l)


def l_comp_nested_locals():
    class C:
        l = [[sorted(locals()) for y in range(1)] for x in range(1)]
    return C.l


record('l_comp_nested_locals', l_comp_nested_locals)

# ---- comp_two_for_locals ----
class C:
    l = [sorted(locals()) for x in range(1) for y in range(1)]
record('m_comp_two_for_locals', lambda: C.l)


def l_comp_two_for_locals():
    class C:
        l = [sorted(locals()) for x in range(1) for y in range(1)]
    return C.l


record('l_comp_two_for_locals', l_comp_two_for_locals)

# ---- comp_locals_values ----
class C:
    l = [locals()['x'] for x in range(3)]
record('m_comp_locals_values', lambda: C.l)


def l_comp_locals_values():
    class C:
        l = [locals()['x'] for x in range(3)]
    return C.l


record('l_comp_locals_values', l_comp_locals_values)

# ---- comp_locals_filter ----
class C:
    l = [x for x in range(4) if 'x' in locals()]
record('m_comp_locals_filter', lambda: C.l)


def l_comp_locals_filter():
    class C:
        l = [x for x in range(4) if 'x' in locals()]
    return C.l


record('l_comp_locals_filter', l_comp_locals_filter)

# ---- comp_locals_first_iter ----
class C:
    a = [1, 2]
    l = [x for x in sorted(locals())]
record('m_comp_locals_first_iter', lambda: [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')])


def l_comp_locals_first_iter():
    class C:
        a = [1, 2]
        l = [x for x in sorted(locals())]
    return [n for n in C.l if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')]


record('l_comp_locals_first_iter', l_comp_locals_first_iter)

# ---- lambda_walrus ----
class C:
    f = staticmethod(lambda: (y := 3) + y)
record('m_lambda_walrus', lambda: (C.f(), hasattr(C, 'y')))


def l_lambda_walrus():
    class C:
        f = staticmethod(lambda: (y := 3) + y)
    return (C.f(), hasattr(C, 'y'))


record('l_lambda_walrus', l_lambda_walrus)

# ---- lambda_walrus_param ----
class C:
    f = staticmethod(lambda q: (z := q * 2) + z)
record('m_lambda_walrus_param', lambda: (C.f(5), hasattr(C, 'z')))


def l_lambda_walrus_param():
    class C:
        f = staticmethod(lambda q: (z := q * 2) + z)
    return (C.f(5), hasattr(C, 'z'))


record('l_lambda_walrus_param', l_lambda_walrus_param)

# ---- lambda_walrus_in_comp ----
class C:
    f = staticmethod(lambda: [(w := i) for i in range(3)] + [w])
record('m_lambda_walrus_in_comp', lambda: (C.f(), hasattr(C, 'w')))


def l_lambda_walrus_in_comp():
    class C:
        f = staticmethod(lambda: [(w := i) for i in range(3)] + [w])
    return (C.f(), hasattr(C, 'w'))


record('l_lambda_walrus_in_comp', l_lambda_walrus_in_comp)

# ---- lambda_walrus_nested ----
class C:
    f = staticmethod(lambda: (lambda: (u := 4) * u)())
record('m_lambda_walrus_nested', lambda: C.f())


def l_lambda_walrus_nested():
    class C:
        f = staticmethod(lambda: (lambda: (u := 4) * u)())
    return C.f()


record('l_lambda_walrus_nested', l_lambda_walrus_nested)

# ---- lambda_walrus_cell ----
class C:
    f = staticmethod(lambda: ((t := 2), (lambda: t * 10)())[1])
record('m_lambda_walrus_cell', lambda: C.f())


def l_lambda_walrus_cell():
    class C:
        f = staticmethod(lambda: ((t := 2), (lambda: t * 10)())[1])
    return C.f()


record('l_lambda_walrus_cell', l_lambda_walrus_cell)

# ---- lambda_walrus_shadows_class ----
class C:
    y = 'cls'
    f = staticmethod(lambda: ((y := 'lam'), y)[1])
record('m_lambda_walrus_shadows_class', lambda: (C.f(), C.y))


def l_lambda_walrus_shadows_class():
    class C:
        y = 'cls'
        f = staticmethod(lambda: ((y := 'lam'), y)[1])
    return (C.f(), C.y)


record('l_lambda_walrus_shadows_class', l_lambda_walrus_shadows_class)

# ---- lambda_walrus_global_name ----
G = 41
class C:
    f = staticmethod(lambda: (G := 7))
record('m_lambda_walrus_global_name', lambda: (C.f(), G))


def l_lambda_walrus_global_name():
    class C:
        f = staticmethod(lambda: (G := 7))
    return (C.f(), G)


record('l_lambda_walrus_global_name', l_lambda_walrus_global_name)

# ---- lambda_walrus_locals ----
class C:
    f = staticmethod(lambda: ((y := 1), sorted(locals()))[1])
record('m_lambda_walrus_locals', lambda: C.f())


def l_lambda_walrus_locals():
    class C:
        f = staticmethod(lambda: ((y := 1), sorted(locals()))[1])
    return C.f()


record('l_lambda_walrus_locals', l_lambda_walrus_locals)

# ---- lambda_walrus_method_default ----
class C:
    def m(self, f=lambda: (y := 5) + 1):
        return f()
record('m_lambda_walrus_method_default', lambda: C().m())


def l_lambda_walrus_method_default():
    class C:
        def m(self, f=lambda: (y := 5) + 1):
            return f()
    return C().m()


record('l_lambda_walrus_method_default', l_lambda_walrus_method_default)

# ---- lambda_walrus_in_body_comp ----
class C:
    l = [(lambda: (y := i) + 1)() for i in range(2)]
record('m_lambda_walrus_in_body_comp', lambda: C.l)


def l_lambda_walrus_in_body_comp():
    class C:
        l = [(lambda: (y := i) + 1)() for i in range(2)]
    return C.l


record('l_lambda_walrus_in_body_comp', l_lambda_walrus_in_body_comp)

# ---- lambda_walrus_default_of_lambda ----
class C:
    f = staticmethod(lambda k=(lambda: (y := 2))(): k)
record('m_lambda_walrus_default_of_lambda', lambda: C.f())


def l_lambda_walrus_default_of_lambda():
    class C:
        f = staticmethod(lambda k=(lambda: (y := 2))(): k)
    return C.f()


record('l_lambda_walrus_default_of_lambda', l_lambda_walrus_default_of_lambda)

# ---- lambda_walrus_nested_class ----
class C:
    class D:
        f = staticmethod(lambda: (y := 6))
record('m_lambda_walrus_nested_class', lambda: C.D.f())


def l_lambda_walrus_nested_class():
    class C:
        class D:
            f = staticmethod(lambda: (y := 6))
    return C.D.f()


record('l_lambda_walrus_nested_class', l_lambda_walrus_nested_class)

# ---- lambda_walrus_in_if ----
class C:
    if True:
        f = staticmethod(lambda: (y := 8))
record('m_lambda_walrus_in_if', lambda: C.f())


def l_lambda_walrus_in_if():
    class C:
        if True:
            f = staticmethod(lambda: (y := 8))
    return C.f()


record('l_lambda_walrus_in_if', l_lambda_walrus_in_if)

# ---- lambda_walrus_decorator ----
class C:
    @(lambda f: (g := f))
    def m(self):
        return 'm'
record('m_lambda_walrus_decorator', lambda: C().m())


def l_lambda_walrus_decorator():
    class C:
        @(lambda f: (g := f))
        def m(self):
            return 'm'
    return C().m()


record('l_lambda_walrus_decorator', l_lambda_walrus_decorator)

# ---- lambda_yield ----
class C:
    g = staticmethod(lambda: (yield 1))
record('m_lambda_yield', lambda: list(C.g()))


def l_lambda_yield():
    class C:
        g = staticmethod(lambda: (yield 1))
    return list(C.g())


record('l_lambda_yield', l_lambda_yield)

# ---- lambda_yield_from ----
class C:
    g = staticmethod(lambda: (yield from range(3)))
record('m_lambda_yield_from', lambda: list(C.g()))


def l_lambda_yield_from():
    class C:
        g = staticmethod(lambda: (yield from range(3)))
    return list(C.g())


record('l_lambda_yield_from', l_lambda_yield_from)

# ---- lambda_yield_param ----
class C:
    g = staticmethod(lambda x: (yield x))
record('m_lambda_yield_param', lambda: list(C.g(9)))


def l_lambda_yield_param():
    class C:
        g = staticmethod(lambda x: (yield x))
    return list(C.g(9))


record('l_lambda_yield_param', l_lambda_yield_param)

# ---- lambda_yield_send ----
class C:
    g = staticmethod(lambda: ((yield 1), (yield 2)))
record('m_lambda_yield_send', lambda: (lambda it: (next(it), it.send('a'), next(it, 'end')))(C.g()))


def l_lambda_yield_send():
    class C:
        g = staticmethod(lambda: ((yield 1), (yield 2)))
    return (lambda it: (next(it), it.send('a'), next(it, 'end')))(C.g())


record('l_lambda_yield_send', l_lambda_yield_send)

# ---- lambda_yield_method ----
class C:
    g = lambda self: (yield self.__class__.__name__)
record('m_lambda_yield_method', lambda: list(C().g()))


def l_lambda_yield_method():
    class C:
        g = lambda self: (yield self.__class__.__name__)
    return list(C().g())


record('l_lambda_yield_method', l_lambda_yield_method)

# ---- lambda_yield_nested ----
class C:
    g = staticmethod(lambda: list((lambda: (yield 2))()))
record('m_lambda_yield_nested', lambda: C.g())


def l_lambda_yield_nested():
    class C:
        g = staticmethod(lambda: list((lambda: (yield 2))()))
    return C.g()


record('l_lambda_yield_nested', l_lambda_yield_nested)

# ---- lambda_yield_method_default ----
class C:
    def m(self, g=lambda: (yield 3)):
        return list(g())
record('m_lambda_yield_method_default', lambda: C().m())


def l_lambda_yield_method_default():
    class C:
        def m(self, g=lambda: (yield 3)):
            return list(g())
    return C().m()


record('l_lambda_yield_method_default', l_lambda_yield_method_default)

# ---- lambda_yield_return_value ----
class C:
    g = staticmethod(lambda: (yield))
record('m_lambda_yield_return_value', lambda: (lambda it: (next(it), next(it, 'end')))(C.g()))


def l_lambda_yield_return_value():
    class C:
        g = staticmethod(lambda: (yield))
    return (lambda it: (next(it), next(it, 'end')))(C.g())


record('l_lambda_yield_return_value', l_lambda_yield_return_value)

# ---- super_value ----
class C:
    s = super
record('m_super_value', lambda: C.s is super)


def l_super_value():
    class C:
        s = super
    return C.s is super


record('l_super_value', l_super_value)

# ---- super_attr ----
class C:
    n = super.__name__
record('m_super_attr', lambda: C.n)


def l_super_attr():
    class C:
        n = super.__name__
    return C.n


record('l_super_attr', l_super_attr)

# ---- super_isinstance ----
class C:
    t = isinstance(super, type)
record('m_super_isinstance', lambda: C.t)


def l_super_isinstance():
    class C:
        t = isinstance(super, type)
    return C.t


record('l_super_isinstance', l_super_isinstance)

# ---- super_explicit_call ----
class D(B):
    pass
class C:
    h = super(D, D()).hi()
record('m_super_explicit_call', lambda: C.h)


def l_super_explicit_call():
    class D(B):
        pass
    class C:
        h = super(D, D()).hi()
    return C.h


record('l_super_explicit_call', l_super_explicit_call)

# ---- super_local_class ----

def l_super_local_class():
    class super:
        msg = 'quite super'
    class C:
        borrowed = super.msg
    return C.borrowed


record('l_super_local_class', l_super_local_class)

# ---- super_in_comp ----
class C:
    l = [super is s for s in [super]]
record('m_super_in_comp', lambda: C.l)


def l_super_in_comp():
    class C:
        l = [super is s for s in [super]]
    return C.l


record('l_super_in_comp', l_super_in_comp)

# ---- super_def_default ----
class C:
    def m(self, s=super):
        return s is super
record('m_super_def_default', lambda: C().m())


def l_super_def_default():
    class C:
        def m(self, s=super):
            return s is super
    return C().m()


record('l_super_def_default', l_super_def_default)

# ---- super_decorator ----
def keep(x):
    def d(f):
        f.k = x
        return f
    return d
class C:
    @keep(super)
    def m(self):
        return 1
record('m_super_decorator', lambda: C.m.k is super)


def l_super_decorator():
    def keep(x):
        def d(f):
            f.k = x
            return f
        return d
    class C:
        @keep(super)
        def m(self):
            return 1
    return C.m.k is super


record('l_super_decorator', l_super_decorator)

# ---- classdict_body ----
class C:
    try:
        d = __classdict__
    except NameError as e:
        d = 'NameError'
record('m_classdict_body', lambda: C.d)


def l_classdict_body():
    class C:
        try:
            d = __classdict__
        except NameError as e:
            d = 'NameError'
    return C.d


record('l_classdict_body', l_classdict_body)

# ---- class_body_read ----
class C:
    try:
        d = __class__
    except NameError as e:
        d = 'NameError'
record('m_class_body_read', lambda: C.d)


def l_class_body_read():
    class C:
        try:
            d = __class__
        except NameError as e:
            d = 'NameError'
    return C.d


record('l_class_body_read', l_class_body_read)

# ---- classcell_lambda_method_default ----
class C:
    def m(self, f=lambda: __class__):
        return f()
record('m_classcell_lambda_method_default', lambda: C().m() is C)


def l_classcell_lambda_method_default():
    class C:
        def m(self, f=lambda: __class__):
            return f()
    return C().m() is C


record('l_classcell_lambda_method_default', l_classcell_lambda_method_default)

# ---- classcell_lambda_method_default_nested ----
class C:
    def m(self, f=lambda: (lambda: __class__)()):
        return f()
record('m_classcell_lambda_method_default_nested', lambda: C().m() is C)


def l_classcell_lambda_method_default_nested():
    class C:
        def m(self, f=lambda: (lambda: __class__)()):
            return f()
    return C().m() is C


record('l_classcell_lambda_method_default_nested', l_classcell_lambda_method_default_nested)

# ---- classcell_lambda_decorator ----
def keep(x):
    def d(f):
        f.k = x
        return f
    return d
class C:
    @keep(lambda: __class__)
    def m(self):
        return 1
record('m_classcell_lambda_decorator', lambda: C.m.k() is C)


def l_classcell_lambda_decorator():
    def keep(x):
        def d(f):
            f.k = x
            return f
        return d
    class C:
        @keep(lambda: __class__)
        def m(self):
            return 1
    return C.m.k() is C


record('l_classcell_lambda_decorator', l_classcell_lambda_decorator)

# ---- classcell_lambda_method_kwdefault ----
class C:
    def m(self, *, f=lambda: __class__):
        return f()
record('m_classcell_lambda_method_kwdefault', lambda: C().m() is C)


def l_classcell_lambda_method_kwdefault():
    class C:
        def m(self, *, f=lambda: __class__):
            return f()
    return C().m() is C


record('l_classcell_lambda_method_kwdefault', l_classcell_lambda_method_kwdefault)

# ---- classcell_lambda_classmethod_default ----
class C:
    @classmethod
    def m(cls, f=lambda: __class__.__name__):
        return f()
record('m_classcell_lambda_classmethod_default', lambda: C.m())


def l_classcell_lambda_classmethod_default():
    class C:
        @classmethod
        def m(cls, f=lambda: __class__.__name__):
            return f()
    return C.m()


record('l_classcell_lambda_classmethod_default', l_classcell_lambda_classmethod_default)

# ---- classcell_lambda_default_and_method ----
class C:
    def m(self, f=lambda: __class__):
        return (f(), __class__)
record('m_classcell_lambda_default_and_method', lambda: (lambda t: (t[0] is C, t[1] is C))(C().m()))


def l_classcell_lambda_default_and_method():
    class C:
        def m(self, f=lambda: __class__):
            return (f(), __class__)
    return (lambda t: (t[0] is C, t[1] is C))(C().m())


record('l_classcell_lambda_default_and_method', l_classcell_lambda_default_and_method)

# ---- classdict_lambda_method_default ----
class C:
    a = 1
    def m(self, f=lambda: __classdict__):
        return f()
record('m_classdict_lambda_method_default', lambda: (lambda r: r if isinstance(r, str) else 'a' in r)(C().m()))


def l_classdict_lambda_method_default():
    class C:
        a = 1
        def m(self, f=lambda: __classdict__):
            return f()
    return (lambda r: r if isinstance(r, str) else 'a' in r)(C().m())


record('l_classdict_lambda_method_default', l_classdict_lambda_method_default)

# ---- classcell_lambda_in_if ----
class C:
    if True:
        f = staticmethod(lambda: __class__)
record('m_classcell_lambda_in_if', lambda: C.f() is C)


def l_classcell_lambda_in_if():
    class C:
        if True:
            f = staticmethod(lambda: __class__)
    return C.f() is C


record('l_classcell_lambda_in_if', l_classcell_lambda_in_if)

# ---- classcell_lambda_in_for ----
class C:
    for i in range(1):
        f = staticmethod(lambda: __class__)
record('m_classcell_lambda_in_for', lambda: C.f() is C)


def l_classcell_lambda_in_for():
    class C:
        for i in range(1):
            f = staticmethod(lambda: __class__)
    return C.f() is C


record('l_classcell_lambda_in_for', l_classcell_lambda_in_for)

# ---- classcell_lambda_annotation ----
class C:
    x: (lambda: __class__) = 1
record('m_classcell_lambda_annotation', lambda: C.__annotations__['x']() is C)


def l_classcell_lambda_annotation():
    class C:
        x: (lambda: __class__) = 1
    return C.__annotations__['x']() is C


record('l_classcell_lambda_annotation', l_classcell_lambda_annotation)

# ---- class_bare_in_if ----
class C:
    if True:
        try:
            d = __class__
        except NameError:
            d = 'NameError'
record('m_class_bare_in_if', lambda: C.d)


def l_class_bare_in_if():
    class C:
        if True:
            try:
                d = __class__
            except NameError:
                d = 'NameError'
    return C.d


record('l_class_bare_in_if', l_class_bare_in_if)

# ---- super_value_in_if ----
class C:
    if True:
        s = super
record('m_super_value_in_if', lambda: C.s is super)


def l_super_value_in_if():
    class C:
        if True:
            s = super
    return C.s is super


record('l_super_value_in_if', l_super_value_in_if)

# ---- super_value_annotation ----
class C:
    x: super = 1
record('m_super_value_annotation', lambda: C.__annotations__['x'] is super)


def l_super_value_annotation():
    class C:
        x: super = 1
    return C.__annotations__['x'] is super


record('l_super_value_annotation', l_super_value_annotation)

# ---- super_value_in_lambda ----
class C:
    f = staticmethod(lambda: super)
record('m_super_value_in_lambda', lambda: C.f() is super)


def l_super_value_in_lambda():
    class C:
        f = staticmethod(lambda: super)
    return C.f() is super


record('l_super_value_in_lambda', l_super_value_in_lambda)

# ---- super_value_nested_class ----
class C:
    class D:
        s = super
record('m_super_value_nested_class', lambda: C.D.s is super)


def l_super_value_nested_class():
    class C:
        class D:
            s = super
    return C.D.s is super


record('l_super_value_nested_class', l_super_value_nested_class)

# ---- super_local_default ----

def l_super_local_default():
    class super:
        msg = 'quite super'
        @staticmethod
        def deco(f):
            f.t = 'tagged'
            return f
    class C:
        def m(self, k=super.msg):
            return k
    return C().m()


record('l_super_local_default', l_super_local_default)

# ---- super_local_decorator ----

def l_super_local_decorator():
    class super:
        msg = 'quite super'
        @staticmethod
        def deco(f):
            f.t = 'tagged'
            return f
    class C:
        @super.deco
        def m(self):
            return 1
    return C.m.t


record('l_super_local_decorator', l_super_local_decorator)

# ---- super_local_lambda ----

def l_super_local_lambda():
    class super:
        msg = 'quite super'
        @staticmethod
        def deco(f):
            f.t = 'tagged'
            return f
    class C:
        f = staticmethod(lambda: super.msg)
    return C.f()


record('l_super_local_lambda', l_super_local_lambda)

# ---- super_local_in_if ----

def l_super_local_in_if():
    class super:
        msg = 'quite super'
        @staticmethod
        def deco(f):
            f.t = 'tagged'
            return f
    class C:
        if True:
            b = super.msg
    return C.b


record('l_super_local_in_if', l_super_local_in_if)

# ---- super_local_in_comp ----

def l_super_local_in_comp():
    class super:
        msg = 'quite super'
        @staticmethod
        def deco(f):
            f.t = 'tagged'
            return f
    class C:
        l = [super.msg for i in range(1)]
    return C.l


record('l_super_local_in_comp', l_super_local_in_comp)

# ---- lambda_walrus_if_def_default ----
class C:
    if True:
        def m(self, f=lambda: (y := 9)):
            return f()
record('m_lambda_walrus_if_def_default', lambda: C().m())


def l_lambda_walrus_if_def_default():
    class C:
        if True:
            def m(self, f=lambda: (y := 9)):
                return f()
    return C().m()


record('l_lambda_walrus_if_def_default', l_lambda_walrus_if_def_default)

# ---- dir_in_if_def_default ----
class C:
    a = 1
    if True:
        def m(self, d=dir()):
            return d
record('m_dir_in_if_def_default', lambda: [n for n in C().m() if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')])


def l_dir_in_if_def_default():
    class C:
        a = 1
        if True:
            def m(self, d=dir()):
                return d
    return [n for n in C().m() if n not in ('__module__', '__qualname__', '__firstlineno__', '__static_attributes__')]


record('l_dir_in_if_def_default', l_dir_in_if_def_default)

# ---- class_bare_decorator ----
try:
    class C:
        @keep(__class__)
        def m(self):
            return 1
    res = C.m.k
except NameError:
    res = 'NameError'
record('m_class_bare_decorator', lambda: res)


def l_class_bare_decorator():
    try:
        class C:
            @keep(__class__)
            def m(self):
                return 1
        res = C.m.k
    except NameError:
        res = 'NameError'
    return res


record('l_class_bare_decorator', l_class_bare_decorator)

# ---- classdict_bare_decorator ----
try:
    class C:
        @keep(__classdict__)
        def m(self):
            return 1
    res = C.m.k
except NameError:
    res = 'NameError'
record('m_classdict_bare_decorator', lambda: res)


def l_classdict_bare_decorator():
    try:
        class C:
            @keep(__classdict__)
            def m(self):
                return 1
        res = C.m.k
    except NameError:
        res = 'NameError'
    return res


record('l_classdict_bare_decorator', l_classdict_bare_decorator)

# ---- class_bare_plain_default ----
try:
    class C:
        def m(self, c=__class__):
            return c
    res = C().m()
except NameError:
    res = 'NameError'
record('m_class_bare_plain_default', lambda: res)


def l_class_bare_plain_default():
    try:
        class C:
            def m(self, c=__class__):
                return c
        res = C().m()
    except NameError:
        res = 'NameError'
    return res


record('l_class_bare_plain_default', l_class_bare_plain_default)

# ---- classdict_bare_default ----
try:
    class C:
        def m(self, c=__classdict__):
            return c
    res = C().m()
except NameError:
    res = 'NameError'
record('m_classdict_bare_default', lambda: res)


def l_classdict_bare_default():
    try:
        class C:
            def m(self, c=__classdict__):
                return c
        res = C().m()
    except NameError:
        res = 'NameError'
    return res


record('l_classdict_bare_default', l_classdict_bare_default)

# ---- class_bare_nested_class ----
try:
    class C:
        class D:
            c = __class__
    res = C.D.c
except NameError:
    res = 'NameError'
record('m_class_bare_nested_class', lambda: res)


def l_class_bare_nested_class():
    try:
        class C:
            class D:
                c = __class__
        res = C.D.c
    except NameError:
        res = 'NameError'
    return res


record('l_class_bare_nested_class', l_class_bare_nested_class)

# ---- class_bare_in_for ----
class C:
    for i in range(1):
        try:
            d = __class__
        except NameError:
            d = 'NameError'
record('m_class_bare_in_for', lambda: C.d)


def l_class_bare_in_for():
    class C:
        for i in range(1):
            try:
                d = __class__
            except NameError:
                d = 'NameError'
    return C.d


record('l_class_bare_in_for', l_class_bare_in_for)

# ---- classcell_genexp_default ----
class C:
    def m(self, g=(__class__ for i in range(1))):
        return next(g)
record('m_classcell_genexp_default', lambda: C().m() is C)


def l_classcell_genexp_default():
    class C:
        def m(self, g=(__class__ for i in range(1))):
            return next(g)
    return C().m() is C


record('l_classcell_genexp_default', l_classcell_genexp_default)

# ---- super_lambda_call_default ----
class D(B):
    def m(self, f=lambda self: super().hi()):
        return f(self)
record('m_super_lambda_call_default', lambda: D().m())


def l_super_lambda_call_default():
    class D(B):
        def m(self, f=lambda self: super().hi()):
            return f(self)
    return D().m()


record('l_super_lambda_call_default', l_super_lambda_call_default)

# ---- class_bound_decorator ----
class C:
    __class__ = 5
    @keep(__class__)
    def m(self):
        return 1
record('m_class_bound_decorator', lambda: C.m.k)


def l_class_bound_decorator():
    class C:
        __class__ = 5
        @keep(__class__)
        def m(self):
            return 1
    return C.m.k


record('l_class_bound_decorator', l_class_bound_decorator)

# ---- class_bare_decorator_enclosing ----
class Host:
    def run(self):
        class C:
            @keep(__class__)
            def m(self):
                return 1
        return C.m.k is Host
record('m_class_bare_decorator_enclosing', lambda: Host().run())


def l_class_bare_decorator_enclosing():
    class Host:
        def run(self):
            class C:
                @keep(__class__)
                def m(self):
                    return 1
            return C.m.k is Host
    return Host().run()


record('l_class_bare_decorator_enclosing', l_class_bare_decorator_enclosing)


EXPECTED = {
    'l_class_bare_decorator': 'NameError',
    'l_class_bare_decorator_enclosing': True,
    'l_class_bare_in_for': 'NameError',
    'l_class_bare_in_if': 'NameError',
    'l_class_bare_nested_class': 'NameError',
    'l_class_bare_plain_default': 'NameError',
    'l_class_body_read': 'NameError',
    'l_class_bound_decorator': 5,
    'l_classcell_genexp_default': True,
    'l_classcell_lambda_annotation': True,
    'l_classcell_lambda_classmethod_default': 'C',
    'l_classcell_lambda_decorator': True,
    'l_classcell_lambda_default_and_method': (True, True),
    'l_classcell_lambda_in_for': True,
    'l_classcell_lambda_in_if': True,
    'l_classcell_lambda_method_default': True,
    'l_classcell_lambda_method_default_nested': True,
    'l_classcell_lambda_method_kwdefault': True,
    'l_classdict_bare_decorator': 'NameError',
    'l_classdict_bare_default': 'NameError',
    'l_classdict_body': 'NameError',
    'l_classdict_lambda_method_default': True,
    'l_comp_dir': [['x']],
    'l_comp_locals': [['x']],
    'l_comp_locals_filter': [0, 1, 2, 3],
    'l_comp_locals_first_iter': ['a'],
    'l_comp_locals_values': [0, 1, 2],
    'l_comp_nested_locals': [[['x', 'y']]],
    'l_comp_two_for_locals': [['x', 'y']],
    'l_comp_vars': [['x']],
    'l_dictcomp_locals': {0: ['x']},
    'l_dir_body': ['a', 'b'],
    'l_dir_body_after_def': ['m'],
    'l_dir_body_arg': True,
    'l_dir_body_before_any': [],
    'l_dir_body_expr': (True, True),
    'l_dir_body_in_if': ['a'],
    'l_dir_body_reads_later': [],
    'l_dir_in_if_def_default': ['a'],
    'l_globals_body': (True, True),
    'l_globals_def_default': True,
    'l_globals_eval_both': 2,
    'l_globals_eval_one': 42,
    'l_globals_exec_both': 3,
    'l_globals_in_comp': [True],
    'l_globals_nested_class': True,
    'l_globals_store': 5,
    'l_globals_subscript_read': 41,
    'l_lambda_walrus': (6, False),
    'l_lambda_walrus_cell': 20,
    'l_lambda_walrus_decorator': 'm',
    'l_lambda_walrus_default_of_lambda': 2,
    'l_lambda_walrus_global_name': (7, 41),
    'l_lambda_walrus_if_def_default': 9,
    'l_lambda_walrus_in_body_comp': [1, 2],
    'l_lambda_walrus_in_comp': ([0, 1, 2, 2], False),
    'l_lambda_walrus_in_if': 8,
    'l_lambda_walrus_locals': ['y'],
    'l_lambda_walrus_method_default': 6,
    'l_lambda_walrus_nested': 16,
    'l_lambda_walrus_nested_class': 6,
    'l_lambda_walrus_param': (20, False),
    'l_lambda_walrus_shadows_class': ('lam', 'cls'),
    'l_lambda_yield': [1],
    'l_lambda_yield_from': [0, 1, 2],
    'l_lambda_yield_method': ['C'],
    'l_lambda_yield_method_default': [3],
    'l_lambda_yield_nested': [2],
    'l_lambda_yield_param': [9],
    'l_lambda_yield_return_value': (None, 'end'),
    'l_lambda_yield_send': (1, 2, 'end'),
    'l_setcomp_locals': {('x',)},
    'l_super_attr': 'super',
    'l_super_decorator': True,
    'l_super_def_default': True,
    'l_super_explicit_call': 'B',
    'l_super_in_comp': [True],
    'l_super_isinstance': True,
    'l_super_lambda_call_default': 'B',
    'l_super_local_class': 'quite super',
    'l_super_local_decorator': 'tagged',
    'l_super_local_default': 'quite super',
    'l_super_local_in_comp': ['quite super'],
    'l_super_local_in_if': 'quite super',
    'l_super_local_lambda': 'quite super',
    'l_super_value': True,
    'l_super_value_annotation': True,
    'l_super_value_in_if': True,
    'l_super_value_in_lambda': True,
    'l_super_value_nested_class': True,
    'm_class_bare_decorator': 'NameError',
    'm_class_bare_decorator_enclosing': True,
    'm_class_bare_in_for': 'NameError',
    'm_class_bare_in_if': 'NameError',
    'm_class_bare_nested_class': 'NameError',
    'm_class_bare_plain_default': 'NameError',
    'm_class_body_read': 'NameError',
    'm_class_bound_decorator': 5,
    'm_classcell_genexp_default': True,
    'm_classcell_lambda_annotation': True,
    'm_classcell_lambda_classmethod_default': 'C',
    'm_classcell_lambda_decorator': True,
    'm_classcell_lambda_default_and_method': (True, True),
    'm_classcell_lambda_in_for': True,
    'm_classcell_lambda_in_if': True,
    'm_classcell_lambda_method_default': True,
    'm_classcell_lambda_method_default_nested': True,
    'm_classcell_lambda_method_kwdefault': True,
    'm_classdict_bare_decorator': 'NameError',
    'm_classdict_bare_default': 'NameError',
    'm_classdict_body': 'NameError',
    'm_classdict_lambda_method_default': True,
    'm_comp_dir': [['x']],
    'm_comp_locals': [['x']],
    'm_comp_locals_filter': [0, 1, 2, 3],
    'm_comp_locals_first_iter': ['a'],
    'm_comp_locals_values': [0, 1, 2],
    'm_comp_nested_locals': [[['x', 'y']]],
    'm_comp_two_for_locals': [['x', 'y']],
    'm_comp_vars': [['x']],
    'm_dictcomp_locals': {0: ['x']},
    'm_dir_body': ['a', 'b'],
    'm_dir_body_after_def': ['m'],
    'm_dir_body_arg': True,
    'm_dir_body_before_any': [],
    'm_dir_body_expr': (True, True),
    'm_dir_body_in_if': ['a'],
    'm_dir_body_reads_later': [],
    'm_dir_in_if_def_default': ['a'],
    'm_globals_body': (True, True),
    'm_globals_def_default': True,
    'm_globals_eval_both': 2,
    'm_globals_eval_one': 42,
    'm_globals_exec_both': 3,
    'm_globals_in_comp': [True],
    'm_globals_nested_class': True,
    'm_globals_store': 5,
    'm_globals_subscript_read': 41,
    'm_lambda_walrus': (6, False),
    'm_lambda_walrus_cell': 20,
    'm_lambda_walrus_decorator': 'm',
    'm_lambda_walrus_default_of_lambda': 2,
    'm_lambda_walrus_global_name': (7, 41),
    'm_lambda_walrus_if_def_default': 9,
    'm_lambda_walrus_in_body_comp': [1, 2],
    'm_lambda_walrus_in_comp': ([0, 1, 2, 2], False),
    'm_lambda_walrus_in_if': 8,
    'm_lambda_walrus_locals': ['y'],
    'm_lambda_walrus_method_default': 6,
    'm_lambda_walrus_nested': 16,
    'm_lambda_walrus_nested_class': 6,
    'm_lambda_walrus_param': (20, False),
    'm_lambda_walrus_shadows_class': ('lam', 'cls'),
    'm_lambda_yield': [1],
    'm_lambda_yield_from': [0, 1, 2],
    'm_lambda_yield_method': ['C'],
    'm_lambda_yield_method_default': [3],
    'm_lambda_yield_nested': [2],
    'm_lambda_yield_param': [9],
    'm_lambda_yield_return_value': (None, 'end'),
    'm_lambda_yield_send': (1, 2, 'end'),
    'm_setcomp_locals': {('x',)},
    'm_super_attr': 'super',
    'm_super_decorator': True,
    'm_super_def_default': True,
    'm_super_explicit_call': 'B',
    'm_super_in_comp': [True],
    'm_super_isinstance': True,
    'm_super_lambda_call_default': 'B',
    'm_super_value': True,
    'm_super_value_annotation': True,
    'm_super_value_in_if': True,
    'm_super_value_in_lambda': True,
    'm_super_value_nested_class': True,
}


KEYS = sorted(EXPECTED)


def disagreements():
    """The checks that disagree with CPython, as printable lines (read by
    ClassBodyFrameReadingIRTestCase)."""
    bad = ['%s: %r, CPython %r' % (k, r.get(k, '<missing>'), EXPECTED[k])
           for k in KEYS if r.get(k, '<missing>') != EXPECTED[k]]
    return bad + ['%s is not in EXPECTED' % k for k in sorted(set(r) - set(EXPECTED))]


if __name__ == '__main__':
    for key in KEYS:
        print('%-5s %-40s -> %r' % ('OK' if r.get(key, '<missing>') == EXPECTED[key] else 'FAIL', key, r.get(key, '<missing>')))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-5s %-40s is not in EXPECTED' % ('FAIL', extra))

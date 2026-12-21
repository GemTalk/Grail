"""A method's co_freevars and __closure__ name the variables it closes over.

A method of a class defined in a function closes over the function's locals
it reads, and CPython lists each of them in ``m.__code__.co_freevars`` --
merged with ``__class__`` when the method uses ``super()`` or ``__class__``
-- and gives it a cell in ``m.__closure__``, in the same order.  ``locals()``
in the method includes them too.

Grail's walk for a def's free variables stopped at the class body, so a
method reported none: co_freevars was empty or just ``('__class__',)``,
__closure__ held at most the class cell, and ``locals()`` left the variable
out (#2665).  A def nested in such a method also lost the names it reached
past the class.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def shown(value):
    if isinstance(value, type):
        return value.__name__
    if type(value).__name__ == 'TypeVar':
        return 'TypeVar ' + value.__name__
    return value


def cells(f):
    """(co_freevars, the cells' contents) -- None when __closure__ is None."""
    closure = f.__closure__
    if closure is None:
        return f.__code__.co_freevars, None
    out = []
    for cell in closure:
        try:
            out.append(shown(cell.cell_contents))
        except ValueError:
            out.append('<empty>')
    return f.__code__.co_freevars, out


def _make():
    v = 1
    w = 2

    class K:
        def reads(self):
            return v

        def reads_two(self):
            return v + w

        def zero_arg_super(self):
            return super().__init__

        def dunder_class(self):
            return __class__

        def super_and_a_local(self):
            super()
            return v

        @staticmethod
        def static():
            return w

        @classmethod
        def klass(cls):
            return v

        def nested(self):
            def inner():
                return w
            return inner

        in_lambda = lambda self: v

        def reads_nothing(self):
            return 1

        def locals_of_reader(self):
            v
            return sorted(locals())

        def locals_of_nested(self):
            def inner():
                return w, sorted(locals())
            return inner()

        def locals_of_writer(self):
            nonlocal v
            v = 10
            return sorted(locals())

    return K


K = _make()


class Top:
    def zero_arg_super(self):
        return super().__init__

    def plain(self):
        return 1


def method_reads_a_function_local():
    return cells(K.reads)


def method_reads_two_function_locals():
    return cells(K.reads_two)


def zero_arg_super_is_the_class_cell():
    return cells(K.zero_arg_super), cells(K.dunder_class)


def super_and_a_local_are_merged_in_order():
    return cells(K.super_and_a_local)


def staticmethod_and_classmethod():
    return cells(K.static), cells(K.__dict__['klass'].__func__)


def a_lambda_in_the_class_body():
    return cells(K.in_lambda)


def a_def_nested_in_a_method():
    return cells(K.nested), cells(K().nested())


def a_method_that_closes_over_nothing():
    return cells(K.reads_nothing)


def a_module_level_class():
    return cells(Top.zero_arg_super), cells(Top.plain)


def locals_in_a_method():
    # A class of its own: locals_of_writer rebinds v, which every other
    # check reads.
    k = _make()()
    return k.locals_of_reader(), k.locals_of_nested(), k.locals_of_writer()


def the_function_still_lists_its_cellvars():
    return K.reads.__code__.co_cellvars, _make.__code__.co_cellvars


def a_binding_assigned_after_the_class():
    class C:
        def m(self):
            return late
    before = cells(C.m)
    late = 5
    return before, cells(C.m)


def a_deleted_binding_is_an_empty_cell():
    gone = 1

    class C:
        def m(self):
            return gone
    del gone
    return cells(C.m)


def a_nonlocal_write_is_seen_through_the_cell():
    v = 1

    class C:
        def bump(self):
            nonlocal v
            v += 10
    C().bump()
    return cells(C.bump), v


def writing_the_cell_of_an_assigned_variable():
    v = 1

    class C:
        def m(self):
            return v

        def set(self, x):
            nonlocal v
            v = x
    C.m.__closure__[0].cell_contents = 42
    first = (v, C().m())
    C.set.__closure__[0].cell_contents = 7
    return first, v, C().m()


def a_generic_class_method_closes_over_its_type_parameter():
    class G[T]:
        def m(self) -> None:
            return T

        def n(self):
            return 1
    return cells(G.m), cells(G.n)


def a_conditional_def_in_a_local_class():
    def make(flag):
        v = 'cv'

        class C:
            if flag:
                def m(self):
                    return v
            else:
                def m(self):
                    return 0
        return cells(C.m)
    return make(True), make(False)


def an_inherited_method_keeps_its_own_cells():
    def make(base, v):
        class C(base):
            def m(self):
                return v
        return C
    a = make(object, 'a')
    b = make(a, 'b')
    return cells(a.m), cells(b.m), cells(b().m)


def a_class_in_a_class_in_a_function():
    v = 7

    class Outer:
        class Inner:
            def m(self):
                return v
    return cells(Outer.Inner.m)


GLOBAL = 'glob'


def a_global_is_not_free():
    v = 1

    class C:
        x = 3

        def m(self):
            return GLOBAL
    return cells(C.m)


def through_an_instance():
    v = 1
    w = 2

    class C:
        def m(self):
            return v

        @staticmethod
        def s():
            return w
    c = C()
    return cells(c.m), cells(c.s), c.m.__closure__ == C.m.__closure__


def a_code_swap_checks_the_free_variable_count():
    v = 1

    class C:
        def m(self):
            return v

    def plain(self):
        return 2
    try:
        plain.__code__ = C.m.__code__
        return 'swapped'
    except ValueError as e:
        return str(e)


def parameters_of_the_function_are_free():
    def make(p, *a, k=3, **kw):
        class C:
            def m(self):
                return p, a, k, kw
        return cells(C.m)
    return make(1, 2, k=4, z=5)


def a_comprehension_in_a_method():
    v = [1, 2]

    class C:
        def m(self):
            return [x + y for x in v for y in v]
    return cells(C.m), C().m()


CHECKS = (
    method_reads_a_function_local, method_reads_two_function_locals,
    zero_arg_super_is_the_class_cell, super_and_a_local_are_merged_in_order,
    staticmethod_and_classmethod, a_lambda_in_the_class_body,
    a_def_nested_in_a_method, a_method_that_closes_over_nothing,
    a_module_level_class, locals_in_a_method,
    the_function_still_lists_its_cellvars,
    a_binding_assigned_after_the_class, a_deleted_binding_is_an_empty_cell,
    a_nonlocal_write_is_seen_through_the_cell,
    writing_the_cell_of_an_assigned_variable,
    a_generic_class_method_closes_over_its_type_parameter,
    a_conditional_def_in_a_local_class,
    an_inherited_method_keeps_its_own_cells,
    a_class_in_a_class_in_a_function, a_global_is_not_free,
    through_an_instance, a_code_swap_checks_the_free_variable_count,
    parameters_of_the_function_are_free, a_comprehension_in_a_method)


def _results():
    out = {}
    for f in CHECKS:
        try:
            out[f.__name__] = f()
        except Exception as e:
            out[f.__name__] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'method_reads_a_function_local': (('v',), [1]),
    'method_reads_two_function_locals': (('v', 'w'), [1, 2]),
    'zero_arg_super_is_the_class_cell': ((('__class__',), ['K']), (('__class__',), ['K'])),
    'super_and_a_local_are_merged_in_order': (('__class__', 'v'), ['K', 1]),
    'staticmethod_and_classmethod': ((('w',), [2]), (('v',), [1])),
    'a_lambda_in_the_class_body': (('v',), [1]),
    'a_def_nested_in_a_method': ((('w',), [2]), (('w',), [2])),
    'a_method_that_closes_over_nothing': ((), None),
    'a_module_level_class': ((('__class__',), ['Top']), ((), None)),
    'locals_in_a_method': (['self', 'v'], (2, ['w']), ['self', 'v']),
    'the_function_still_lists_its_cellvars': ((), ('v', 'w')),
    'a_binding_assigned_after_the_class': ((('late',), ['<empty>']), (('late',), [5])),
    'a_deleted_binding_is_an_empty_cell': (('gone',), ['<empty>']),
    'a_nonlocal_write_is_seen_through_the_cell': ((('v',), [11]), 11),
    'writing_the_cell_of_an_assigned_variable': ((42, 42), 7, 7),
    'a_generic_class_method_closes_over_its_type_parameter': ((('T',), ['TypeVar T']), ((), None)),
    'a_conditional_def_in_a_local_class': ((('v',), ['cv']), ((), None)),
    'an_inherited_method_keeps_its_own_cells': ((('v',), ['a']), (('v',), ['b']), (('v',), ['b'])),
    'a_class_in_a_class_in_a_function': (('v',), [7]),
    'a_global_is_not_free': ((), None),
    'through_an_instance': ((('v',), [1]), (('w',), [2]), True),
    'a_code_swap_checks_the_free_variable_count': 'plain() requires a code object with 0 free vars, not 1',
    'parameters_of_the_function_are_free': (('a', 'k', 'kw', 'p'), [(2,), 4, {'z': 5}, 1]),
    'a_comprehension_in_a_method': ((('v',), [[1, 2]]), [2, 3, 3, 4]),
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

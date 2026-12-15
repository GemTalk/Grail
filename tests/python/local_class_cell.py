"""Fixture: zero-argument super() and ``__class__'' in methods of METHOD-LOCAL
classes -- in a function, or in another class's body -- read the class the
class statement built, whatever the decorators answer, while the class's NAME
follows them.  The method-local twin of module_class_cell_ir.py (#2388).

Grail read both through one cell, keyed by the class's name, which follows the
name: a decorator's result is assigned to the variable the cell reads, and the
class statement then stored the cell on that result too.  So a decorator that
returns a subclass W gave the class's own methods W for ``__class__``, and a
zero-argument super() in them, run on a W instance, reached the very method it
was called from and recursed until RecursionError.

Every check is CPython 3.14's answer.
"""

from dataclasses import dataclass


class Base:
    def hello(self):
        return 'Base'


def subclassing(cls):
    """A class decorator that answers a SUBCLASS of the class it is given."""
    class W(cls):
        def hello(self):
            return 'W+' + super().hello()
    return W


def recording(log):
    """A class decorator that records the class it is given and answers it."""
    def deco(cls):
        log.append(cls)
        return cls
    return deco


def attempt(fn):
    try:
        return fn()
    except BaseException as e:
        return type(e).__name__


def _decorated_by_a_subclass():
    log = []

    @subclassing
    @recording(log)
    class L(Base):
        def hello(self):
            return 'L>' + super().hello()

        def cls(self):
            return __class__

        def name(self):
            return L
    return log[0], L


_Original, _Wrapped = _decorated_by_a_subclass()


def a_subclassing_decorator_keeps_zero_arg_super_working():
    return attempt(lambda: _Wrapped().hello()) == 'W+L>Base'


def a_subclassing_decorator_leaves_dunder_class_the_original():
    return _Wrapped().cls() is _Original


def the_class_name_follows_the_decorator():
    return _Wrapped().name() is _Wrapped


def the_decorated_result_is_the_subclass():
    return _Wrapped is not _Original and _Wrapped.__bases__ == (_Original,)


def _same_name_twice():
    class B:
        def who(self):
            return __class__
    first = B

    class B(B):
        def who_too(self):
            return __class__
    return first, B


_FirstB, _SecondB = _same_name_twice()


def class_b_of_b_each_reads_its_own_class():
    return _SecondB().who() is _FirstB and _SecondB().who_too() is _SecondB


class _Outer:
    @subclassing
    class Inner(Base):
        def hello(self):
            return 'I>' + super().hello()

        def cls(self):
            return __class__


def a_class_nested_in_a_class_body_keeps_zero_arg_super_working():
    return attempt(lambda: _Outer.Inner().hello()) == 'W+I>Base'


def a_class_nested_in_a_class_body_reads_its_own_class():
    return _Outer.Inner().cls() is _Outer.Inner.__bases__[0]


def _seen_during_construction():
    seen = []

    class Meta(type):
        def __init__(cls, name, bases, ns):
            super().__init__(name, bases, ns)
            seen.append(cls.probe())

    class K(metaclass=Meta):
        @classmethod
        def probe(cls):
            return __class__
    return seen[0], K


def a_method_run_by_the_metaclass_reads_the_class_being_built():
    seen, k = _seen_during_construction()
    return seen is k


def _delayed():
    namespace = None

    class Meta(type):
        def __new__(mcls, name, bases, ns):
            nonlocal namespace
            namespace = ns
            return None

    class A(metaclass=Meta):
        @staticmethod
        def f():
            return __class__
    B = type('B', (), namespace)
    return A, B


def a_metaclass_answering_none_leaves_dunder_class_to_type():
    a, b = _delayed()
    return a is None and b.f() is b


def _slots_from_existing():
    class A:
        def cls(self):
            return __class__

        def name(self):
            return A
    return A, dataclass(slots=True)(A)


_ManualA, _ManualB = _slots_from_existing()


def a_slots_class_built_from_an_existing_one_reads_itself():
    return _ManualB().cls() is _ManualB


def its_methods_still_read_the_enclosing_name():
    return _ManualB().name() is _ManualA


CHECKS = [
    a_subclassing_decorator_keeps_zero_arg_super_working,
    a_subclassing_decorator_leaves_dunder_class_the_original,
    the_class_name_follows_the_decorator,
    the_decorated_result_is_the_subclass,
    class_b_of_b_each_reads_its_own_class,
    a_class_nested_in_a_class_body_keeps_zero_arg_super_working,
    a_class_nested_in_a_class_body_reads_its_own_class,
    a_method_run_by_the_metaclass_reads_the_class_being_built,
    a_metaclass_answering_none_leaves_dunder_class_to_type,
    a_slots_class_built_from_an_existing_one_reads_itself,
    its_methods_still_read_the_enclosing_name,
]


def results():
    return {fn.__name__: attempt(fn) is True for fn in CHECKS}


if __name__ == '__main__':
    for fn in CHECKS:
        print('%-4s %s' % ('OK' if attempt(fn) is True else 'FAIL', fn.__name__))

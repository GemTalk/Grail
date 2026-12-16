"""Fixture: singledispatch's register() reads annotations as values, and takes unions.

Plain ``@g.register`` parsed the SOURCE TEXT of the first annotation and looked
the names up among Grail's own classes.  ``x: MyClass`` was a TypeError (an
unresolved forward reference), ``x: MyClass | None`` was registered under its
text and never matched, and a local class named ``int`` registered the built-in
one.  ``g.register(A | B)`` was a TypeError, ``func=`` was dropped, and a handler
that shares its name with a built-in class was taken for the class.  Every check
holds under CPython 3.14.
"""

import collections.abc
import functools
import types
import typing
from typing import Annotated, Optional, Union

r = {}


class A:
    pass


class SubA(A):
    pass


class B:
    class Inner:
        pass


class Meta(type):
    pass


class WithMeta(metaclass=Meta):
    pass


class Shape(typing.Protocol):
    def area(self): ...


Number = int | float
Alias = A


def chosen(register, *classes):
    """What register(g, handler) makes g choose for each class."""
    g = functools.singledispatch(lambda value: 'default')
    handler = register(g)
    return ['handler' if g.dispatch(cls) is handler else 'default' for cls in classes]


def annotated(function, *classes):
    return chosen(lambda g: g.register(function), *classes)


def refused(call):
    """The TypeError a call raises, without the address in a function's repr."""
    try:
        call()
    except TypeError as e:
        return str(e).partition(', owner=')[0].partition(' at 0x')[0]
    return 'accepted'


def refused_annotation(function):
    return refused(lambda: functools.singledispatch(lambda value: None).register(function))


# --- plain @g.register on an annotated function ------------------------------

def own_class(x: A): pass
def own_class_quoted(x: 'A'): pass
def nested_class(x: B.Inner): pass
def nested_class_quoted(x: 'B.Inner'): pass
def own_metaclass(x: WithMeta): pass
def own_protocol(x: Shape): pass
def aliased(x: Alias): pass
def annotated_alias(x: Annotated[A, 'a note']): pass
def dotted(x: types.SimpleNamespace): pass


r['an_annotation_naming_a_class'] = [
    annotated(own_class, A, SubA, B), annotated(own_class_quoted, A, B),
    annotated(nested_class, B.Inner, B), annotated(nested_class_quoted, B.Inner, B),
    annotated(own_metaclass, WithMeta, A), annotated(own_protocol, Shape, A),
    annotated(aliased, A, B), annotated(annotated_alias, A, B),
    annotated(dotted, types.SimpleNamespace, A)]


def own_union(x: A | B): pass
def own_union_quoted(x: 'A | B'): pass
def own_or_none(x: A | None): pass
def own_optional(x: Optional[A]): pass
def own_typing_union(x: Union[A, int]): pass
def aliased_union(x: Number): pass
def dotted_union(x: types.BuiltinFunctionType | types.MethodType): pass
def abc_union(x: collections.abc.Mapping | collections.abc.Set): pass
def annotated_union(x: Annotated[A | B, 'a note']): pass


r['an_annotation_naming_a_union'] = [
    annotated(own_union, A, SubA, B, int), annotated(own_union_quoted, A, B, int),
    annotated(own_or_none, A, type(None), B), annotated(own_optional, A, type(None), B),
    annotated(own_typing_union, A, int, B), annotated(aliased_union, int, float, str),
    annotated(dotted_union, types.BuiltinFunctionType, types.MethodType, types.FunctionType),
    annotated(abc_union, dict, set, list), annotated(annotated_union, A, B, int)]


def local_names():
    """An annotation is evaluated where the function was written."""
    class Local:
        pass

    class Other:
        pass

    def one(x: Local): pass
    def either(x: Local | Other): pass

    builtin_int = int

    def shadowing():
        class int:
            pass

        def handler(x: int): pass
        return annotated(handler, int, builtin_int)

    return [annotated(one, Local, Other), annotated(either, Local, Other, A), shadowing()]


r['local_names'] = local_names()


def second_undefined(x: A, y: undefined = None): pass   # noqa: F821
def only_the_second(x, y: A): pass
def only_the_return(x) -> A: pass
def none(x: None): pass


r['which_annotation'] = [
    annotated(second_undefined, A, B), annotated(only_the_second, A, B),
    annotated(only_the_return, A, B), annotated(none, type(None), A)]


def wrapped(function):
    @functools.wraps(function)
    def wrapper(*args):
        return function(*args)
    return wrapper


class Holder:
    def method(self, x: A): pass

    @staticmethod
    def static(x: A): pass


def annotate_assigned(x): pass


annotate_assigned.__annotate__ = lambda format: {'x': A}

r['other_callables'] = [
    annotated(wrapped(own_class), A, B), annotated(Holder.method, A, B),
    annotated(Holder.static, A, B), annotated(Holder.__dict__['static'], A, B),
    annotated(annotate_assigned, A, B)]


def generic(x: list[int]): pass
def generic_member(x: int | list[int]): pass
def typing_special(x: typing.Callable): pass
def number(x: 42): pass
def undefined_name(x: undefined): pass   # noqa: F821
def undefined_member(x: int | undefined): pass   # noqa: F821
def undefined_quoted(x: 'undefined'): pass   # noqa: F821
def unannotated(x): pass


r['a_refused_annotation'] = [refused_annotation(f) for f in (
    generic, generic_member, typing_special, number,
    undefined_name, undefined_member, undefined_quoted, unannotated)]


# --- g.register(a class or a union) ------------------------------------------

def handler(x): pass


r['a_union_argument'] = [
    chosen(lambda g: g.register(A | B)(handler), A, SubA, B, int),
    chosen(lambda g: g.register(A | B, handler), A, B, int),
    chosen(lambda g: g.register(Optional[A], handler), A, type(None), B),
    chosen(lambda g: g.register(Union[int, str])(handler), int, str, A)]

r['a_refused_argument'] = [
    refused(lambda cls=cls: functools.singledispatch(handler).register(cls, *rest))
    for cls in (int | list[int], list[int], None, 'A', (int, str)) for rest in ((), (handler,))]


def a_refused_union_registers_nothing():
    g = functools.singledispatch(lambda value: 'default')
    refused(lambda: g.register(int | list[int], lambda value: 'int'))
    return g(1)


r['a_refused_union_registers_nothing'] = a_refused_union_registers_nothing()


def the_last_registration_wins():
    g = functools.singledispatch(lambda value: 'default')
    seen = [g(B())]
    for name in ('union', 'class', 'union again'):
        g.register(B if name == 'class' else A | B, lambda value, name=name: name)
        seen.append((g(A()), g(B())))
    return seen


r['the_last_registration_wins'] = the_last_registration_wins()

r['keywords'] = [
    chosen(lambda g: g.register(A, func=handler), A, B),
    chosen(lambda g: g.register(cls=A, func=handler), A, B),
    chosen(lambda g: g.register(cls=A | B)(f=handler), A, B),
    chosen(lambda g: g.register(A, None)(handler), A, B),
    chosen(lambda g: g.register(cls=own_class), A, B)]


def raises_type_error(call):
    try:
        call()
    except TypeError:
        return True
    return False


r['wrong_arguments'] = [
    raises_type_error(lambda: functools.singledispatch(handler).register(*args, **kw))
    for args, kw in (((), {}), ((A, handler, 3), {}), ((A,), {'method': handler}))
] + [raises_type_error(lambda: functools.singledispatch(handler).register(A)())]


def a_handler_named_like_a_class():
    def complex(x: A): pass
    return annotated(complex, A, builtin_complex)


builtin_complex = complex


def complex(x: A): pass


r['a_handler_named_like_a_class'] = [
    annotated(complex, A, builtin_complex), a_handler_named_like_a_class()]


# --- singledispatchmethod ----------------------------------------------------

class Methods:
    class Inner:
        pass

    @functools.singledispatchmethod
    def kind(self, x):
        return 'default'

    @kind.register
    def _(self, x: A):
        return 'A'

    @kind.register
    def _(self, x: B | int):
        return 'B or int'

    @kind.register
    def _(self, x: Inner):
        return 'Inner'

    @kind.register(str | bytes)
    def _(self, x):
        return 'text'

    @functools.singledispatchmethod
    @classmethod
    def class_kind(cls, x):
        return 'default'

    @class_kind.register
    @classmethod
    def _(cls, x: A | B):
        return cls.__name__

    @functools.singledispatchmethod
    @staticmethod
    def static_kind(x):
        return 'default'

    @static_kind.register
    @staticmethod
    def _(x: A | B):
        return 'A or B'


Methods.kind.register(list | dict, method=lambda self, x: 'container')
Methods.kind.register(cls=float, method=lambda self, x: 'float')

r['singledispatchmethod'] = [Methods().kind(v) for v in (
    A(), SubA(), B(), 1, Methods.Inner(), 's', b's', [], {}, 1.5, None)]
r['singledispatchmethod_on_the_class'] = [
    [Methods.class_kind(v) for v in (A(), B(), 1)], [Methods().class_kind(v) for v in (A(), B(), 1)],
    [Methods.static_kind(v) for v in (A(), B(), 1)], [Methods().static_kind(v) for v in (A(), B(), 1)]]

H, D = 'handler', 'default'
USE = 'Use either `@register(some_class)` or plain `@register` on an annotated function.'
EXPECTED = {
    'an_annotation_naming_a_class': [[H, H, D]] + [[H, D]] * 8,
    'an_annotation_naming_a_union': [[H, H, H, D]] + [[H, H, D]] * 8,
    'local_names': [[H, D], [H, H, D], [H, D]],
    'which_annotation': [[H, D]] * 4,
    'other_callables': [[H, D]] * 5,
    'a_refused_annotation': [
        "Invalid annotation for 'x'. list[int] is not a class.",
        "Invalid annotation for 'x'. int | list[int] not all arguments are classes.",
        "Invalid annotation for 'x'. typing.Callable is not a class.",
        "Invalid annotation for 'x'. 42 is not a class.",
        "Invalid annotation for 'x'. ForwardRef('undefined'",
        "Invalid annotation for 'x'. ForwardRef('int | undefined'",
        "Invalid annotation for 'x'. ForwardRef('undefined') is an unresolved forward reference.",
        'Invalid first argument to `register()`: <function unannotated'],
    'a_union_argument': [[H, H, H, D], [H, H, D], [H, H, D], [H, H, D]],
    'a_refused_argument': [
        text for shown in ('int | list[int]', 'list[int]', 'None', "'A'", "(<class 'int'>, <class 'str'>)")
        for text in ('Invalid first argument to `register()`: %s. %s' % (shown, USE),
                     'Invalid first argument to `register()`. %s is not a class or union type.' % shown)],
    'a_refused_union_registers_nothing': 'default',
    'the_last_registration_wins': [
        'default', ('union', 'union'), ('union', 'class'), ('union again', 'union again')],
    'keywords': [[H, D], [H, D], [H, H], [H, D], [H, D]],
    'wrong_arguments': [True] * 4,
    'a_handler_named_like_a_class': [[H, D]] * 2,
    'singledispatchmethod': ['A', 'A', 'B or int', 'B or int', 'Inner', 'text', 'text',
                             'container', 'container', 'float', 'default'],
    'singledispatchmethod_on_the_class': [['Methods', 'Methods', 'default']] * 2
                                         + [['A or B', 'A or B', 'default']] * 2,
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-38s -> %s' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, ascii(actual)))
    print(SUMMARY)

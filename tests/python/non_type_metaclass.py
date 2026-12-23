"""A class statement whose metaclass is no subclass of type -- a function,
or a class such as ``class Meta(int)'' -- calls it with the bases as written,
whether or not they are classes, and binds the name to whatever it answers.

CPython's __build_class__ only CALLS such a metaclass:
``Meta(name, bases, ns, **kwds)''.  When the metaclass is a class it first
asks _PyType_CalculateMetaclass, so each base's type must be related to it.
Grail built a class before any metaclass ran, so a base that was no class was
``cannot subclass a non-class base'', and a class that was no type was
ignored outright: the statement built an ordinary class from its bases
(test_class testClassWithExtCall).

Grail's vendored jinja2 and django stub their metaclasses as plain classes
that cannot build a class.  They say so with ``__grail_metaclass_stub__'' and
are still ignored; the last case checks that.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


class Meta(int):
    def __init__(*args, **kwargs):
        pass

    def __new__(cls, name, bases, attrs, **kwargs):
        return bases, kwargs


class StrMeta(str):
    def __new__(cls, name, bases, attrs):
        return 'StrMeta', bases


def show(bases):
    return tuple(b.__name__ if isinstance(b, type) else b for b in bases)


def fmeta(name, bases, ns, **kw):
    return name, show(bases), kw


class Factory:
    def __new__(cls, name, bases, ns):
        return type(name, bases, dict(ns))


class Preparing:
    @classmethod
    def __prepare__(cls, name, bases, **kw):
        return {'prepared': kw}

    def __new__(cls, name, bases, ns, **kw):
        return sorted(k for k in ns if not k.startswith('__'))


INITS = []


class IntInstance(int):
    """A metaclass whose __new__ answers an instance of itself: CPython
    calls __init__ on it, with the same arguments."""
    def __new__(cls, name, bases, ns):
        return int.__new__(cls, len(bases))

    def __init__(self, name, bases, ns):
        INITS.append(('init', name, bases))


class NotInstance(int):
    """One whose __new__ answers something else: no __init__."""
    def __new__(cls, name, bases, ns):
        return [name]

    def __init__(self, *args):
        INITS.append('never')


class Base:
    pass


class Stub:
    __grail_metaclass_stub__ = True


def keyword_splat_no_bases():
    d = {'metaclass': Meta}
    class A(**d): pass
    return A


def int_bases_with_splat():
    d = {'metaclass': Meta}
    class A(0, 1, 2, 3, 4, 5, 6, 7, **d): pass
    return A


def starred_bases_splat_and_keyword():
    d = {'metaclass': Meta}
    class A(0, *range(1, 8), **d, foo='bar'): pass
    return A


def int_bases_with_keyword():
    class A(1, 2, metaclass=Meta, flag=True): pass
    return A


def function_with_int_bases():
    class A(1, 2, metaclass=fmeta): pass
    return A


def function_with_class_then_int():
    class A(object, 5, metaclass=fmeta): pass
    return A


def function_with_int_then_class():
    class A(5, object, metaclass=fmeta): pass
    return A


def function_by_splat_with_keyword():
    class A(*[1, 2], **{'metaclass': fmeta, 'z': 9}): pass
    return A


def prepare_on_a_plain_class():
    class A(metaclass=Preparing, k=2):
        y = 3
    return A


def init_runs_on_an_instance():
    del INITS[:]
    class A(1, 2, metaclass=IntInstance): pass
    return type(A).__name__, int(A), INITS[:]


def init_skipped_on_a_non_instance():
    del INITS[:]
    class A(metaclass=NotInstance): pass
    return A, INITS[:]


def conflict_plain_class_over_object():
    class A(object, metaclass=Meta): pass
    return A


def conflict_str_subclass_over_an_int():
    class A(1, metaclass=StrMeta): pass
    return A


def conflict_plain_factory_over_a_class():
    class A(Base, metaclass=Factory): pass
    return A


def type_metaclass_with_an_int_base():
    class M(type): pass
    try:
        class A(5, metaclass=M): pass
    except TypeError:
        return 'TypeError'
    return 'built'


def type_metaclass_still_builds():
    class M(type): pass
    class A(Base, metaclass=M):
        x = 1
    return type(A).__name__, A.__name__, A.__bases__ == (Base,), A().x


def type_base_listed_second():
    # Grail's issubclass(Meta2, type) is False: type is not Meta2's first
    # base.  It must still build the class, not be called.
    class Meta2(Base, type):
        pass
    class D(object, metaclass=Meta2):
        x = 2
    return type(D).__name__, D.__name__, D.x


def stub_is_ignored():
    if sys.implementation.name != 'grail':
        # CPython calls it: Stub('A', (Base,), ns) is refused by object.
        return 'ignored'
    class A(Base, metaclass=Stub):
        x = 1
    return 'ignored' if (isinstance(A, type) and A.x == 1
                         and issubclass(A, Base)) else repr(A)


CASES = [
    keyword_splat_no_bases,
    int_bases_with_splat,
    starred_bases_splat_and_keyword,
    int_bases_with_keyword,
    function_with_int_bases,
    function_with_class_then_int,
    function_with_int_then_class,
    function_by_splat_with_keyword,
    prepare_on_a_plain_class,
    init_runs_on_an_instance,
    init_skipped_on_a_non_instance,
    conflict_plain_class_over_object,
    conflict_str_subclass_over_an_int,
    conflict_plain_factory_over_a_class,
    type_metaclass_with_an_int_base,
    type_metaclass_still_builds,
    type_base_listed_second,
    stub_is_ignored,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'keyword_splat_no_bases': ((), {}),
    'int_bases_with_splat': ((0, 1, 2, 3, 4, 5, 6, 7), {}),
    'starred_bases_splat_and_keyword': ((0, 1, 2, 3, 4, 5, 6, 7), {'foo': 'bar'}),
    'int_bases_with_keyword': ((1, 2), {'flag': True}),
    'function_with_int_bases': ('A', (1, 2), {}),
    'function_with_class_then_int': ('A', ('object', 5), {}),
    'function_with_int_then_class': ('A', (5, 'object'), {}),
    'function_by_splat_with_keyword': ('A', (1, 2), {'z': 9}),
    'prepare_on_a_plain_class': ['prepared', 'y'],
    'init_runs_on_an_instance': ('IntInstance', 2, [('init', 'A', (1, 2))]),
    'init_skipped_on_a_non_instance': (['A'], []),
    'conflict_plain_class_over_object': 'raised TypeError: metaclass conflict: the metaclass of a derived class must be a (non-strict) subclass of the metaclasses of all its bases',
    'conflict_str_subclass_over_an_int': 'raised TypeError: metaclass conflict: the metaclass of a derived class must be a (non-strict) subclass of the metaclasses of all its bases',
    'conflict_plain_factory_over_a_class': 'raised TypeError: metaclass conflict: the metaclass of a derived class must be a (non-strict) subclass of the metaclasses of all its bases',
    'type_metaclass_with_an_int_base': 'TypeError',
    'type_metaclass_still_builds': ('M', 'A', True, 1),
    'type_base_listed_second': ('Meta2', 'D', 2),
    'stub_is_ignored': 'ignored',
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

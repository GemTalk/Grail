"""A class statement with no ``metaclass='' whose first base is not a class
takes that base's type as its metaclass, and calls it.

CPython's __build_class__ takes ``type(bases[0])'' as the metaclass.  When
that is a class it lifts it to the most derived metaclass of every base
(_PyType_CalculateMetaclass), refusing a conflict, and then calls the winner:
``class C(a)'' over an instance ``a'' of a plain class NotMeta is
``NotMeta('C', (a,), ns)'', __prepare__ and all.  Grail refused every such
statement with ``cannot subclass a non-class base (NotMeta)''
(test_descr ClassPropertiesAndMethods.test_metaclass, #3039).

A built-in winner is still refused: ``class X(f)'' over a function, or
``class X(0)'', is a TypeError in both, in different words, so those cases
compare only the exception's type.  So does ``class D(c, metaclass=type)''
over an instance c, which CPython calls a metaclass conflict and Grail
refuses as a base that is no class.

The metaclass is handed the bases as written when one of them is no class,
with the keyword as without it: a sole base was handed as ``(object,)''.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def error_type(f):
    try:
        f()
    except Exception as e:
        return type(e).__name__
    return 'no error'


LOG = []


class ANotMeta:
    def __new__(mcls, *args, **kwargs):
        LOG.append(('new', 'ANotMeta', args[:1]))
        return super().__new__(mcls)

    @classmethod
    def __prepare__(mcls, name, bases):
        LOG.append(('prepare', 'ANotMeta', name))
        return {}


class BNotMeta(ANotMeta):
    def __new__(mcls, *args, **kwargs):
        LOG.append(('new', 'BNotMeta', args[:1]))
        return super().__new__(mcls)

    @classmethod
    def __prepare__(mcls, name, bases):
        LOG.append(('prepare', 'BNotMeta', name))
        return super().__prepare__(name, bases)


class A(metaclass=ANotMeta):
    pass


class B(metaclass=BNotMeta):
    pass


class C(A, B):
    pass


def logged(f):
    del LOG[:]
    result = f()
    return result, list(LOG)


def show(bases):
    return tuple(type(b).__name__ for b in bases)


class Recorder:
    """Answers what it was called with, instead of an instance."""

    def __new__(mcls, name, bases, ns):
        return ('Recorder', name, show(bases), ns.get('x'), ns.get('__qualname__'))


class Initialised:
    def __new__(mcls, *args):
        return super().__new__(mcls)

    def __init__(self, name, bases, ns):
        self.seen = (name, show(bases), sorted(k for k in ns if not k.startswith('__')))


class Stub:
    __grail_metaclass_stub__ = True


def plain_function():
    pass


def sole_instance_base():
    def build():
        class D(A):
            pass
        return type(D).__name__
    return logged(build)


def two_instance_bases_lifted():
    def build():
        class E(A, B):
            pass
        return type(E).__name__
    return logged(build)


def two_instance_bases_reversed():
    def build():
        class E(B, A):
            pass
        return type(E).__name__
    return logged(build)


def object_instance_first_is_lifted():
    def build():
        class F(object(), C):
            pass
        return type(F).__name__
    return logged(build)


def object_instance_second():
    def build():
        class F(C, object()):
            pass
        return type(F).__name__
    return logged(build)


def conflict_with_an_int_after():
    class X(C, int()):
        pass


def conflict_with_an_int_first():
    class X(int(), C):
        pass


def keyword_type_over_an_instance():
    # CPython says ``metaclass conflict''; Grail refuses the base first.
    def build():
        class D(C, metaclass=type):
            pass
    return error_type(build)


def keyword_function_with_a_sole_int_base():
    def fmeta(name, bases, ns):
        return name, bases

    class K(5, metaclass=fmeta):
        pass
    return K


def explicit_keyword_is_lifted():
    def build():
        class E(C, metaclass=ANotMeta):
            pass
        return type(E).__name__
    return logged(build)


def recorder_sees_bases_and_namespace():
    inst = object.__new__(Recorder)

    class K(inst, object()):
        x = 42
    return K


def init_runs_with_the_header():
    inst = object.__new__(Initialised)

    class K(inst):
        y = 1

        def m(self):
            pass
    return type(K).__name__, K.seen


def result_used_as_a_base_again():
    def build():
        class G(C):
            pass

        class H(G):
            pass
        return type(H).__name__
    return logged(build)


def function_base_still_refused():
    def build():
        class X(plain_function):
            pass
    return error_type(build)


def int_base_still_refused():
    def build():
        class X(0):
            pass
    return error_type(build)


def three_argument_type_still_refuses():
    return error_type(lambda: type('X', (C,), {}))


def stub_instance_base_refused():
    def build():
        class X(Stub()):
            pass
    return error_type(build)


def class_base_unchanged():
    class K(dict):
        pass

    class L(K, object):
        pass
    return type(K) is type, type(L) is type, L.__mro__[1] is K


CASES = [
    sole_instance_base,
    two_instance_bases_lifted,
    two_instance_bases_reversed,
    object_instance_first_is_lifted,
    object_instance_second,
    conflict_with_an_int_after,
    conflict_with_an_int_first,
    keyword_type_over_an_instance,
    keyword_function_with_a_sole_int_base,
    explicit_keyword_is_lifted,
    recorder_sees_bases_and_namespace,
    init_runs_with_the_header,
    result_used_as_a_base_again,
    function_base_still_refused,
    int_base_still_refused,
    three_argument_type_still_refuses,
    stub_instance_base_refused,
    class_base_unchanged,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'sole_instance_base': ('ANotMeta', [('prepare', 'ANotMeta', 'D'), ('new', 'ANotMeta', ('D',))]),
    'two_instance_bases_lifted': ('BNotMeta', [('prepare', 'BNotMeta', 'E'), ('prepare', 'ANotMeta', 'E'), ('new', 'BNotMeta', ('E',)), ('new', 'ANotMeta', ())]),
    'two_instance_bases_reversed': ('BNotMeta', [('prepare', 'BNotMeta', 'E'), ('prepare', 'ANotMeta', 'E'), ('new', 'BNotMeta', ('E',)), ('new', 'ANotMeta', ())]),
    'object_instance_first_is_lifted': ('BNotMeta', [('prepare', 'BNotMeta', 'F'), ('prepare', 'ANotMeta', 'F'), ('new', 'BNotMeta', ('F',)), ('new', 'ANotMeta', ())]),
    'object_instance_second': ('BNotMeta', [('prepare', 'BNotMeta', 'F'), ('prepare', 'ANotMeta', 'F'), ('new', 'BNotMeta', ('F',)), ('new', 'ANotMeta', ())]),
    'conflict_with_an_int_after': 'raised TypeError: metaclass conflict: the metaclass of a derived class must be a (non-strict) subclass of the metaclasses of all its bases',
    'conflict_with_an_int_first': 'raised TypeError: metaclass conflict: the metaclass of a derived class must be a (non-strict) subclass of the metaclasses of all its bases',
    'keyword_type_over_an_instance': 'TypeError',
    'keyword_function_with_a_sole_int_base': ('K', (5,)),
    'explicit_keyword_is_lifted': ('BNotMeta', [('prepare', 'BNotMeta', 'E'), ('prepare', 'ANotMeta', 'E'), ('new', 'BNotMeta', ('E',)), ('new', 'ANotMeta', ())]),
    'recorder_sees_bases_and_namespace': ('Recorder', 'K', ('Recorder', 'object'), 42, 'recorder_sees_bases_and_namespace.<locals>.K'),
    'init_runs_with_the_header': ('Initialised', ('K', ('Initialised',), ['m', 'y'])),
    'result_used_as_a_base_again': ('BNotMeta', [('prepare', 'BNotMeta', 'G'), ('prepare', 'ANotMeta', 'G'), ('new', 'BNotMeta', ('G',)), ('new', 'ANotMeta', ()), ('prepare', 'BNotMeta', 'H'), ('prepare', 'ANotMeta', 'H'), ('new', 'BNotMeta', ('H',)), ('new', 'ANotMeta', ())]),
    'function_base_still_refused': 'TypeError',
    'int_base_still_refused': 'TypeError',
    'three_argument_type_still_refuses': 'TypeError',
    'stub_instance_base_refused': 'TypeError',
    'class_base_unchanged': (True, True, True),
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

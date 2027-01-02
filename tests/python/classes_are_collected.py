"""Classes made at run time are freed by gc.collect() (#3308, #3370).

Each check is (name, function); the function answers what CPython answers.
FREED: nothing refers to the class any more.  KEPT: something still does, so it
must survive the collection whole -- its MRO, its subclasses list, its order.
"""
import abc
import dataclasses
import enum
import gc
import sys
import traceback
import weakref


def _freed(make):
    ref = weakref.ref(make())
    gc.collect()
    return ref() is None


def plain():
    class C:
        pass
    return C


def by_type():
    return type('C', (), {'x': 1})


def method_ran():
    class C:
        def m(self):
            return 1
    C().m()
    return C


def with_super():
    class B:
        def __init__(self):
            self.b = 1

    class C(B):
        def __init__(self):
            super().__init__()
            self.c = 2

        def __eq__(self, other):
            return True

        def __hash__(self):
            return 1
    c = C()
    c == c, hash(c), repr(c), isinstance(c, B), C.__mro__, B.__subclasses__()
    return C


def multiple_inheritance():
    class A:
        def a(self):
            return 1

    class B:
        def b(self):
            return 2

    class C(A, B):
        pass
    C().a(), C().b()
    return C


def mixin_from_the_library():
    class C(list, abc.ABC):
        pass
    C([1]).append(2)
    return C


def with_slots():
    class C:
        __slots__ = ('p',)
    c = C()
    c.p = 1
    c.p
    return C


def with_attributes():
    class C:
        n = 0

        @property
        def p(self):
            return 1

        @classmethod
        def k(cls):
            return cls

        @staticmethod
        def s():
            return 1
    C.n = 5
    C.new = 6
    c = C()
    c.p, C.k(), C.s(), c.n, dir(C), C.__dict__['n']
    return C


def list_subclass():
    class C(list):
        pass
    C([1]).append(2)
    return C


def int_subclass():
    class C(int):
        pass
    C(3) + 1
    return C


def exception():
    class C(Exception):
        pass
    try:
        raise C('a')
    except C:
        pass
    return C


def enumeration():
    class C(enum.Enum):
        A = 1
    C.A, C(1), list(C)
    return C


def abstract():
    class C(abc.ABC):
        @abc.abstractmethod
        def m(self):
            pass
    issubclass(int, C)
    return C


def dataclass():
    @dataclasses.dataclass
    class C:
        x: int = 1
    C(2) == C(2)
    return C


def with_metaclass():
    class M(type):
        def __call__(cls, *args):
            return super().__call__(*args)

    class C(metaclass=M):
        pass
    C()
    return C


def self_reference():
    class C:
        pass
    C.me = C
    C.one = C()
    return C


def method_attributes_read():
    class C:
        def m(self, a: int = 1):
            return a
    f = C.m
    f.__name__, f.__qualname__, f.__code__, f.__defaults__, f.__annotations__
    return repr(f) and C


def method_attribute_missing():
    class C:
        def m(self):
            return 1
    hasattr(C.m, '__wrapped__'), hasattr(C().m, '__wrapped__')
    return C


def type_parameters_read():
    class C:
        def m[T](self, a: T) -> T:
            return a
    C.m.__type_params__, C.m.__annotations__
    return C


def generic_method():
    class C:
        def m[T](self, a: T) -> T:
            return a
    return C


def method_with_a_function_in_it():
    class C:
        def m(self):
            def inner(a: int = 1):
                return a
            return inner.__name__, inner.__code__, inner()
    C().m()
    return C


def method_in_a_traceback():
    class C:
        def m(self):
            try:
                raise ValueError
            except ValueError as e:
                return e.__traceback__.tb_frame.f_code.co_name
    C().m()
    return C


def method_in_a_frame_walk():
    class C:
        def m(self):
            return sys._getframe().f_lineno
    C().m()
    return C


def method_called_in_a_walk_and_a_traceback():
    class C:
        def walked(self):
            f = sys._getframe()
            return f.f_code.co_name, f.f_back.f_code.co_qualname, f.f_locals

        def m(self):
            try:
                self.walked()
                raise ValueError
            except ValueError as e:
                return [f.f_code.co_name for f, line in traceback.walk_tb(e.__traceback__)]
    C().m()
    return C


def method_in_a_formatted_traceback():
    class C:
        def m(self):
            try:
                raise ValueError
            except ValueError as e:
                return traceback.format_exception(e)
    C().m()
    return C


def descriptors_cleared():
    class C:
        pass
    sys._clear_type_descriptors(C)
    return C


def replaced_by_a_slots_dataclass():
    @dataclasses.dataclass(slots=True)
    class C:
        x: int = 1
    C(2) == C(2)
    return C


MAKERS = [plain, by_type, method_ran, with_super, multiple_inheritance,
          mixin_from_the_library, with_slots, with_attributes, list_subclass,
          int_subclass, exception, enumeration, abstract, dataclass,
          with_metaclass, self_reference, method_attributes_read,
          method_attribute_missing, type_parameters_read, generic_method,
          method_with_a_function_in_it,
          method_in_a_traceback, method_in_a_frame_walk,
          method_called_in_a_walk_and_a_traceback,
          method_in_a_formatted_traceback,
          descriptors_cleared,
          replaced_by_a_slots_dataclass]


def subclasses_forget_it():
    class P:
        pass

    class A(P):
        pass

    class B(P):
        pass

    class C(P):
        pass
    before = [c.__name__ for c in P.__subclasses__()]
    del B
    gc.collect()
    return before, [c.__name__ for c in P.__subclasses__()]


def subclasses_keep_their_order():
    class P:
        pass
    made = [type('K%d' % i, (P,), {}) for i in range(8)]
    del made[5], made[2]
    gc.collect()
    return [c.__name__ for c in P.__subclasses__()]


def a_slots_dataclass_replaces_the_class():
    class P:
        pass

    def make():
        @dataclasses.dataclass(slots=True)
        class C(P):
            x: int
        return C

    def make_frozen():
        @dataclasses.dataclass(frozen=True, slots=True)
        class C(P):
            x: int
        return C
    made = make(), make_frozen()
    gc.collect()
    return [c in made for c in P.__subclasses__()], made[1](4).x


def function_outlives_its_class():
    def make():
        class C:
            def m(self):
                def inner(a: int = 1, *, b=2):
                    'doc'
                    return a + b
                return inner
        return C().m()
    f = make()
    code = f.__code__
    gc.collect()
    gc.collect()
    return (f.__name__, f.__qualname__, f.__doc__, f.__defaults__, f.__kwdefaults__,
            f.__annotations__, f.__code__ is code, f(), f(5, b=6))


def survivor_keeps_its_methods_records():
    class C:
        def m(self, a: int = 1):
            'doc'
            return a
    before = C.m.__code__, C.m.__annotations__, C.m.__qualname__
    gc.collect()
    after = C.m.__code__, C.m.__annotations__, C.m.__qualname__
    return before[0] is after[0], before == after, C.m.__doc__, C().m()


def walks_agree_before_and_after():
    """What a walk finds out about a method again is what it found before."""
    class C:
        def m(self):
            try:
                raise ValueError
            except ValueError as e:
                t = e.__traceback__.tb_frame
            f = sys._getframe()
            return f.f_code, t.f_code, f.f_code.co_qualname, f.f_back.f_code

    def call():
        return C().m()
    before = call()
    gc.collect()
    after = call()
    return ([a is b for a, b in zip(before, after)], before[0] is C.m.__code__,
            before[0] is before[1], before[3] is call.__code__, after[2])


def survivor_is_whole():
    class A:
        def who(self):
            return 'A'

    class B:
        def who(self):
            return 'B'

        def only_b(self):
            return 'b'

    class C(A, B):
        extra = 3

        def who(self):
            return 'C' + super().who()
    c = C()
    before = (c.who(), c.only_b(), C.extra)
    del A
    gc.collect()
    B.later = 7
    C.added = 8
    return (before == (c.who(), c.only_b(), C.extra), c.who(), c.later, c.added,
            [k.__name__ for k in C.__mro__], isinstance(c, B),
            [k.__name__ for k in B.__subclasses__()])


def base_reached_only_through_a_subclass():
    class A:
        def a(self):
            return 'a'

    class B:
        def b(self):
            return 'b'

    class C(A, B):
        pass
    ref = weakref.ref(B)
    del A, B
    gc.collect()
    return ref() is not None, C().b(), ref().__name__


def instance_keeps_its_class():
    c = method_ran()()
    ref = weakref.ref(type(c))
    gc.collect()
    alive = ref() is type(c)
    result = c.m()
    del c
    gc.collect()
    return alive, result, ref() is None


def method_keeps_its_class():
    m = method_ran()().m
    gc.collect()
    return m(), type(m.__self__).__name__


def del_runs_with_its_class_whole():
    log = []

    def make():
        class A:
            tag = 'A'

        class B:
            def name(self):
                return 'B'

        class C(A, B):
            def __del__(self):
                log.append((type(self).__name__, self.tag, self.name(),
                            [k.__name__ for k in type(self).__mro__]))
        c = C()
        c.me = c
        return weakref.ref(C)
    ref = make()
    gc.collect()
    gc.collect()
    return log, ref() is None


def callback_runs_with_the_classes_back():
    class P:
        pass

    class A(P):
        pass

    class Mix:
        def mixed(self):
            return 'mixed'

    class Both(P, Mix):
        pass
    log = []

    def note(ref):
        log.append((ref() is None, Both().mixed(),
                    [c.__name__ for c in P.__subclasses__()]))
    ref = weakref.ref(A, note)
    del A
    gc.collect()
    return log


def collect_from_a_method_of_the_class():
    class C:
        def m(self):
            gc.collect()
            return type(self).__name__, self.n()

        def n(self):
            return 'n'
    return C().m()


def collect_in_a_class_body():
    class A:
        def a(self):
            return 1

    class C(A):
        gc.collect()

        def m(self):
            return super().a()
    return C().m(), [k.__name__ for k in C.__mro__]


def enum_survives():
    class Colour(enum.Enum):
        RED = 1
        BLUE = 2
    gc.collect()
    return Colour(1).name, Colour['BLUE'].value, [c.name for c in Colour]


def abc_registration_survives():
    class Base(abc.ABC):
        pass

    class Other:
        pass
    Base.register(Other)
    gc.collect()
    return issubclass(Other, Base), isinstance(Other(), Base), issubclass(int, Base)


def exec_namespace_goes_with_its_class():
    """A class exec() makes keeps its namespace only while it lives (#3370)."""
    def freed(source):
        ns = {}
        exec(source, ns)
        refs = weakref.ref(ns['C']), weakref.ref(ns['c'])
        del ns
        gc.collect()
        return [r() is None for r in refs]
    return [freed('class C: pass\nc = C()'),
            freed('class C:\n def m(self): return 1\nc = C()'),
            freed('class C:\n def __init__(self): self.x = 1\nc = C()')]


CHECKS = [('freed: ' + make.__name__, lambda make=make: _freed(make), True)
          for make in MAKERS]
CHECKS += [
    ('subclasses forget it', subclasses_forget_it,
     (['A', 'B', 'C'], ['A', 'C'])),
    ('subclasses keep their order', subclasses_keep_their_order,
     ['K0', 'K1', 'K3', 'K4', 'K6', 'K7']),
    ('a slots dataclass replaces the class', a_slots_dataclass_replaces_the_class,
     ([True, True], 4)),
    ('a function outlives its class', function_outlives_its_class,
     ('inner', 'function_outlives_its_class.<locals>.make.<locals>.C.m.<locals>.inner',
      'doc', (1,), {'b': 2}, {'a': int}, True, 3, 11)),
    ('a survivor keeps its methods\' records', survivor_keeps_its_methods_records,
     (True, True, 'doc', 1)),
    ('walks agree before and after', walks_agree_before_and_after,
     ([True] * 4, True, True, True, 'walks_agree_before_and_after.<locals>.C.m')),
    ('survivor is whole', survivor_is_whole,
     (True, 'CA', 7, 8, ['C', 'A', 'B', 'object'], True, ['C'])),
    ('base reached only through a subclass', base_reached_only_through_a_subclass,
     (True, 'b', 'B')),
    ('an instance keeps its class', instance_keeps_its_class, (True, 1, True)),
    ('a bound method keeps its class', method_keeps_its_class, (1, 'C')),
    ('__del__ runs with its class whole', del_runs_with_its_class_whole,
     ([('C', 'A', 'B', ['C', 'A', 'B', 'object'])], True)),
    ('a callback runs with the classes back', callback_runs_with_the_classes_back,
     [(True, 'mixed', ['Both'])]),
    ('collect from a method of the class', collect_from_a_method_of_the_class,
     ('C', 'n')),
    ('collect in a class body', collect_in_a_class_body,
     (1, ['C', 'A', 'object'])),
    ('an enum survives', enum_survives, ('RED', 2, ['RED', 'BLUE'])),
    ('an ABC registration survives', abc_registration_survives,
     (True, True, False)),
    ('an exec namespace goes with its class', exec_namespace_goes_with_its_class,
     [[True, True]] * 3),
]


def _run(check):
    try:
        return check()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


# What the checks are; mismatches() runs them.  Not in the module body, where
# Grail keeps a class type() makes: while a module is first imported, such a
# class is entered in the repository's class registry, so that the module can be
# stored there.
RESULTS = [name for name, check, expected in CHECKS]


def rows():
    return [(name, _run(check), expected) for name, check, expected in CHECKS]


def mismatches():
    return ['%s: got %r, expected %r' % row for row in rows() if row[1] != row[2]]


if __name__ == '__main__':
    for name, got, expected in rows():
        if got == expected:
            print('OK  ', name)
        else:
            print('FAIL', name, 'got', repr(got), 'expected', repr(expected))

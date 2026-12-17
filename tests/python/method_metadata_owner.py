# What a method reports about itself comes from the class that DEFINES it.
#
# A class-body def compiles to a Smalltalk method, so its annotations, defaults,
# type parameters, receiver name and the rest are kept in per-class tables, each
# listing only the defs that have the thing.  A reader that found no entry went
# on to the base class, so an override without annotations reported its base's:
#
#     class Base:
#         def m(self, x: int = 1) -> str: ...
#     class Sub(Base):
#         def m(self, x): ...
#
#     Sub.m.__annotations__           {'x': int, 'return': str}   CPython {}
#     inspect.signature(Sub.m)        (self, x: int) -> str       CPython (self, x)
#
# EXPECTED holds CPython 3.14's answers, not Grail's.

import inspect
import pydoc
import typing

r = {}


def names(annotations):
    return {k: getattr(v, '__name__', v) for k, v in annotations.items()}


def described(f):
    "Everything the tables feed, short enough to read in a failure."
    return (str(inspect.signature(f)), names(f.__annotations__), f.__annotate__ is None,
            f.__defaults__, f.__kwdefaults__, len(f.__type_params__), f.__doc__,
            f.__qualname__, f.__code__.co_qualname, f.__closure__ is None)


# --- an override that has none of what its base has

class Base:
    def m(self, x: int = 1, *, k: str = 'a') -> str:
        "Doc of Base.m."

    def generic[T](self, x: T) -> T:
        "Doc of generic."

    @classmethod
    def c(cls, x: int = 1) -> str:
        "Doc of Base.c."

    @staticmethod
    def s(x: int = 1) -> str:
        "Doc of Base.s."

    def inherited(self, x: int = 1) -> str:
        "Doc of inherited."

    def reads_class(self):
        return __class__

    def __call__(self, x: int = 1) -> str:
        "Doc of __call__."


class Sub(Base):
    def m(self, x, *, k):
        pass

    def generic(self, x):
        pass

    @classmethod
    def c(cls, x):
        pass

    @staticmethod
    def s(x):
        pass

    def reads_class(self):
        return None

    def __call__(self, x):
        pass

    # A class body can read a def it has just made.
    seen_in_the_body = (dict(m.__annotations__), m.__defaults__, generic.__type_params__)


class SubSub(Sub):
    pass


for cls in (Base, Sub, SubSub):
    for name in ('m', 'generic', 'c', 's', 'inherited', 'reads_class', '__call__'):
        r['%s.%s' % (cls.__name__, name)] = described(getattr(cls, name))
        r['%s().%s' % (cls.__name__, name)] = described(getattr(cls(), name))
r['seen_in_the_body'] = Sub.seen_in_the_body
r['get_type_hints'] = (typing.get_type_hints(Sub.m), typing.get_type_hints(Sub().m))
r['help'] = [line for line in pydoc.plain(pydoc.render_doc(Sub.m)).splitlines()[2:] if line]


# --- several bases: the class the MRO finds first

class Left:
    def only_left(self):
        pass

    def both(self, x):
        pass


class Right:
    def only_right(self, x: int = 5) -> int:
        "Doc of only_right."

    def both(self, x: int = 5) -> int:
        "Doc of Right.both."

    @classmethod
    def c(cls, x: int = 5) -> int:
        "Doc of Right.c."


class Two(Left, Right):
    pass


class Top:
    def m(self, a: int = 1) -> int:
        "Doc of Top.m."

    @staticmethod
    def s(a: int = 1) -> int:
        "Doc of Top.s."


class ViaLeft(Top):
    pass


class ViaRight(Top):
    def m(self, a, z: str = 'z') -> str:
        "Doc of ViaRight.m."

    @staticmethod
    def s(a, z):
        pass


class Diamond(ViaLeft, ViaRight):
    pass


for cls, attrs in ((Two, ('only_right', 'both', 'c')), (Diamond, ('m', 's'))):
    for name in attrs:
        r['%s.%s' % (cls.__name__, name)] = described(getattr(cls, name))
        r['%s().%s' % (cls.__name__, name)] = described(getattr(cls(), name))


# --- two defs of one name in one body: the last is the method

class Twice:
    def m(self, x: int = 1) -> str:
        "The first m."

    def m(self, x):
        pass


r['Twice.m'] = described(Twice.m)


# --- a property's getter, setter and deleter are three functions

class Accessors:
    @property
    def p(self) -> int:
        "The getter."

    @p.setter
    def p(this, value: str = 'q'):
        "The setter."

    @p.deleter
    def p(that) -> None:
        "The deleter."

    @property
    def plain(self):
        pass

    @plain.setter
    def plain(self, value: bytes) -> None:
        pass


def frame_of(function, *args):
    "The code and the locals reported for the frame in which function raises."
    try:
        function(*args)
    except ZeroDivisionError as error:
        frame = error.__traceback__.tb_next.tb_frame
        return (frame.f_code.co_qualname, sorted(frame.f_locals),
                frame.f_lineno - frame.f_code.co_firstlineno)


class Raises:
    def m(me):
        1 / 0

    @property
    def p(getting):
        return 1

    @p.setter
    def p(setting, value):
        1 / 0


class RaisesToo(Raises):
    def m(other):
        1 / 0


class RaisesMerged(Left, RaisesToo):
    pass


for name in ('p', 'plain'):
    for part in ('fget', 'fset', 'fdel'):
        function = getattr(Accessors.__dict__[name], part)
        if function is not None:
            r['Accessors.%s.%s' % (name, part)] = described(function)
r['property_doc'] = (Accessors.p.__doc__, Accessors.plain.__doc__)
r['frames'] = [frame_of(Raises().m), frame_of(RaisesToo().m), frame_of(RaisesMerged().m),
               frame_of(Raises.__dict__['p'].fset, Raises(), 1)]


# --- a private name: its handle is looked up mangled

class Private:
    def __m(self, x: int = 1) -> int:
        "Doc of __m."

    @classmethod
    def __c(cls, x: int = 1) -> int:
        "Doc of __c."

    def bound(self):
        return self.__m, self.__c


r['private'] = [described(f) for f in (Private._Private__m, *Private().bound())]


# --- static, instance and receiverless defs overriding one another

class Kinds:
    @staticmethod
    def was_static(x):
        pass

    def was_receiverless():
        return 'no receiver'


class Kinds2(Kinds):
    def was_static(self, x):
        pass

    def was_receiverless(self):
        return 'a receiver'


def error_of(function, *args):
    try:
        return function(*args)
    except TypeError as error:
        return str(error)


r['receiverless'] = (error_of(Kinds.was_receiverless), error_of(Kinds2.was_receiverless))
r['Kinds2.was_static'] = described(Kinds2.was_static)


# --- writing __defaults__ reaches the function that was read, and no other

class Written:
    def m(self, a=1, *, k=2):
        return a, k

    def n(self, a=1):
        return a


class WrittenSub(Written):
    def n(self, a):
        return a


class WrittenTwo(Left, Written):
    pass


WrittenSub.n.__defaults__ = (7,)
r['write_to_an_override'] = (WrittenSub().n(), Written().n(),
                             WrittenSub.n.__defaults__, Written.n.__defaults__)
WrittenTwo.m.__defaults__ = (10,)
r['write_through_a_second_base'] = (Written().m(), Written.m.__defaults__,
                                    WrittenTwo.m.__defaults__)


# --- after ``del Sub.m'' the inherited method is described as itself

class Deleted(Base):
    def m(self, q):
        "Doc of Deleted.m."


class DeletedSub(Deleted):
    pass


taken_before = Deleted().m
del Deleted.m
r['deleted'] = [described(f) for f in (Deleted.m, Deleted().m, DeletedSub().m)]
r['deleted_but_held'] = described(taken_before)


# --- and a built-in type keeps its own docstrings

class DeletedFromDict(dict):
    def pop(self, key):
        "Doc of DeletedFromDict.pop."


del DeletedFromDict.pop
r['deleted_over_a_builtin'] = [m.__doc__ == dict.pop.__doc__ and m.__doc__.startswith('D.pop(')
                               for m in (DeletedFromDict.pop, DeletedFromDict().pop, {}.pop)]


EXPECTED = {
    'Base.m':
        ("(self, x: int = 1, *, k: str = 'a') -> str", {'x': 'int', 'k': 'str', 'return': 'str'},
         False, (1,), {'k': 'a'}, 0, 'Doc of Base.m.', 'Base.m', 'Base.m', True),
    'Base().m':
        ("(x: int = 1, *, k: str = 'a') -> str", {'x': 'int', 'k': 'str', 'return': 'str'}, False,
         (1,), {'k': 'a'}, 0, 'Doc of Base.m.', 'Base.m', 'Base.m', True),
    'Base.generic':
        ('(self, x: T) -> T', {'x': 'T', 'return': 'T'}, False, None, None, 1, 'Doc of generic.',
         'Base.generic', 'Base.generic', True),
    'Base().generic':
        ('(x: T) -> T', {'x': 'T', 'return': 'T'}, False, None, None, 1, 'Doc of generic.',
         'Base.generic', 'Base.generic', True),
    'Base.c':
        ('(x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of Base.c.', 'Base.c', 'Base.c', True),
    'Base().c':
        ('(x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of Base.c.', 'Base.c', 'Base.c', True),
    'Base.s':
        ('(x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of Base.s.', 'Base.s', 'Base.s', True),
    'Base().s':
        ('(x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of Base.s.', 'Base.s', 'Base.s', True),
    'Base.inherited':
        ('(self, x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of inherited.', 'Base.inherited', 'Base.inherited', True),
    'Base().inherited':
        ('(x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of inherited.', 'Base.inherited', 'Base.inherited', True),
    'Base.reads_class':
        ('(self)', {}, True, None, None, 0, None, 'Base.reads_class', 'Base.reads_class', False),
    'Base().reads_class':
        ('()', {}, True, None, None, 0, None, 'Base.reads_class', 'Base.reads_class', False),
    'Base.__call__':
        ('(self, x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of __call__.', 'Base.__call__', 'Base.__call__', True),
    'Base().__call__':
        ('(x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of __call__.', 'Base.__call__', 'Base.__call__', True),
    'Sub.m': ('(self, x, *, k)', {}, True, None, None, 0, None, 'Sub.m', 'Sub.m', True),
    'Sub().m': ('(x, *, k)', {}, True, None, None, 0, None, 'Sub.m', 'Sub.m', True),
    'Sub.generic': ('(self, x)', {}, True, None, None, 0, None, 'Sub.generic', 'Sub.generic', True),
    'Sub().generic': ('(x)', {}, True, None, None, 0, None, 'Sub.generic', 'Sub.generic', True),
    'Sub.c': ('(x)', {}, True, None, None, 0, None, 'Sub.c', 'Sub.c', True),
    'Sub().c': ('(x)', {}, True, None, None, 0, None, 'Sub.c', 'Sub.c', True),
    'Sub.s': ('(x)', {}, True, None, None, 0, None, 'Sub.s', 'Sub.s', True),
    'Sub().s': ('(x)', {}, True, None, None, 0, None, 'Sub.s', 'Sub.s', True),
    'Sub.inherited':
        ('(self, x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of inherited.', 'Base.inherited', 'Base.inherited', True),
    'Sub().inherited':
        ('(x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of inherited.', 'Base.inherited', 'Base.inherited', True),
    'Sub.reads_class':
        ('(self)', {}, True, None, None, 0, None, 'Sub.reads_class', 'Sub.reads_class', True),
    'Sub().reads_class':
        ('()', {}, True, None, None, 0, None, 'Sub.reads_class', 'Sub.reads_class', True),
    'Sub.__call__':
        ('(self, x)', {}, True, None, None, 0, None, 'Sub.__call__', 'Sub.__call__', True),
    'Sub().__call__': ('(x)', {}, True, None, None, 0, None, 'Sub.__call__', 'Sub.__call__', True),
    'SubSub.m': ('(self, x, *, k)', {}, True, None, None, 0, None, 'Sub.m', 'Sub.m', True),
    'SubSub().m': ('(x, *, k)', {}, True, None, None, 0, None, 'Sub.m', 'Sub.m', True),
    'SubSub.generic':
        ('(self, x)', {}, True, None, None, 0, None, 'Sub.generic', 'Sub.generic', True),
    'SubSub().generic': ('(x)', {}, True, None, None, 0, None, 'Sub.generic', 'Sub.generic', True),
    'SubSub.c': ('(x)', {}, True, None, None, 0, None, 'Sub.c', 'Sub.c', True),
    'SubSub().c': ('(x)', {}, True, None, None, 0, None, 'Sub.c', 'Sub.c', True),
    'SubSub.s': ('(x)', {}, True, None, None, 0, None, 'Sub.s', 'Sub.s', True),
    'SubSub().s': ('(x)', {}, True, None, None, 0, None, 'Sub.s', 'Sub.s', True),
    'SubSub.inherited':
        ('(self, x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of inherited.', 'Base.inherited', 'Base.inherited', True),
    'SubSub().inherited':
        ('(x: int = 1) -> str', {'x': 'int', 'return': 'str'}, False, (1,), None, 0,
         'Doc of inherited.', 'Base.inherited', 'Base.inherited', True),
    'SubSub.reads_class':
        ('(self)', {}, True, None, None, 0, None, 'Sub.reads_class', 'Sub.reads_class', True),
    'SubSub().reads_class':
        ('()', {}, True, None, None, 0, None, 'Sub.reads_class', 'Sub.reads_class', True),
    'SubSub.__call__':
        ('(self, x)', {}, True, None, None, 0, None, 'Sub.__call__', 'Sub.__call__', True),
    'SubSub().__call__':
        ('(x)', {}, True, None, None, 0, None, 'Sub.__call__', 'Sub.__call__', True),
    'seen_in_the_body': ({}, None, ()),
    'get_type_hints': ({}, {}),
    'help': ['m(self, x, *, k)', '    Doc of Base.m.'],
    'Two.only_right':
        ('(self, x: int = 5) -> int', {'x': 'int', 'return': 'int'}, False, (5,), None, 0,
         'Doc of only_right.', 'Right.only_right', 'Right.only_right', True),
    'Two().only_right':
        ('(x: int = 5) -> int', {'x': 'int', 'return': 'int'}, False, (5,), None, 0,
         'Doc of only_right.', 'Right.only_right', 'Right.only_right', True),
    'Two.both': ('(self, x)', {}, True, None, None, 0, None, 'Left.both', 'Left.both', True),
    'Two().both': ('(x)', {}, True, None, None, 0, None, 'Left.both', 'Left.both', True),
    'Two.c':
        ('(x: int = 5) -> int', {'x': 'int', 'return': 'int'}, False, (5,), None, 0,
         'Doc of Right.c.', 'Right.c', 'Right.c', True),
    'Two().c':
        ('(x: int = 5) -> int', {'x': 'int', 'return': 'int'}, False, (5,), None, 0,
         'Doc of Right.c.', 'Right.c', 'Right.c', True),
    'Diamond.m':
        ("(self, a, z: str = 'z') -> str", {'z': 'str', 'return': 'str'}, False, ('z',), None, 0,
         'Doc of ViaRight.m.', 'ViaRight.m', 'ViaRight.m', True),
    'Diamond().m':
        ("(a, z: str = 'z') -> str", {'z': 'str', 'return': 'str'}, False, ('z',), None, 0,
         'Doc of ViaRight.m.', 'ViaRight.m', 'ViaRight.m', True),
    'Diamond.s': ('(a, z)', {}, True, None, None, 0, None, 'ViaRight.s', 'ViaRight.s', True),
    'Diamond().s': ('(a, z)', {}, True, None, None, 0, None, 'ViaRight.s', 'ViaRight.s', True),
    'Twice.m': ('(self, x)', {}, True, None, None, 0, None, 'Twice.m', 'Twice.m', True),
    'Accessors.p.fget':
        ('(self) -> int', {'return': 'int'}, False, None, None, 0, 'The getter.', 'Accessors.p',
         'Accessors.p', True),
    'Accessors.p.fset':
        ("(this, value: str = 'q')", {'value': 'str'}, False, ('q',), None, 0, 'The setter.',
         'Accessors.p', 'Accessors.p', True),
    'Accessors.p.fdel':
        ('(that) -> None', {'return': None}, False, None, None, 0, 'The deleter.', 'Accessors.p',
         'Accessors.p', True),
    'Accessors.plain.fget':
        ('(self)', {}, True, None, None, 0, None, 'Accessors.plain', 'Accessors.plain', True),
    'Accessors.plain.fset':
        ('(self, value: bytes) -> None', {'value': 'bytes', 'return': None}, False, None, None, 0,
         None, 'Accessors.plain', 'Accessors.plain', True),
    'property_doc': ('The getter.', None),
    'frames':
        [('Raises.m', ['me'], 1), ('RaisesToo.m', ['other'], 1), ('RaisesToo.m', ['other'], 1),
         ('Raises.p', ['setting', 'value'], 2)],
    'private':
        [('(self, x: int = 1) -> int', {'x': 'int', 'return': 'int'}, False, (1,), None, 0,
          'Doc of __m.', 'Private.__m', 'Private.__m', True),
         ('(x: int = 1) -> int', {'x': 'int', 'return': 'int'}, False, (1,), None, 0, 'Doc of __m.',
          'Private.__m', 'Private.__m', True),
         ('(x: int = 1) -> int', {'x': 'int', 'return': 'int'}, False, (1,), None, 0, 'Doc of __c.',
          'Private.__c', 'Private.__c', True)],
    'receiverless':
        ('no receiver', "Kinds2.was_receiverless() missing 1 required positional argument: 'self'"),
    'Kinds2.was_static':
        ('(self, x)', {}, True, None, None, 0, None, 'Kinds2.was_static', 'Kinds2.was_static', True),
    'write_to_an_override': (7, 1, (7,), (1,)),
    'write_through_a_second_base': ((10, 2), (10,), (10,)),
    'deleted':
        [("(self, x: int = 1, *, k: str = 'a') -> str", {'x': 'int', 'k': 'str', 'return': 'str'},
          False, (1,), {'k': 'a'}, 0, 'Doc of Base.m.', 'Base.m', 'Base.m', True),
         ("(x: int = 1, *, k: str = 'a') -> str", {'x': 'int', 'k': 'str', 'return': 'str'}, False,
          (1,), {'k': 'a'}, 0, 'Doc of Base.m.', 'Base.m', 'Base.m', True),
         ("(x: int = 1, *, k: str = 'a') -> str", {'x': 'int', 'k': 'str', 'return': 'str'}, False,
          (1,), {'k': 'a'}, 0, 'Doc of Base.m.', 'Base.m', 'Base.m', True)],
    'deleted_but_held':
        ('(q)', {}, True, None, None, 0, 'Doc of Deleted.m.', 'Deleted.m', 'Deleted.m', True),
    'deleted_over_a_builtin': [True, True, True],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-32s -> %s' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, ascii(actual)))
    print(SUMMARY)

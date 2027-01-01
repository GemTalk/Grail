"""The module after an edit that changes what the subscripts say, and some bases.

SubscriptedBaseRebuildTestCase loads v1.py, makes an instance of each class,
writes this file in its place and loads it under the same name, as an edit or
an install does.  Each class the test names must be the one it was, and every
class must be described as this source describes it.  EXPECTED is CPython's
answer for this file alone.
"""

import collections.abc
import dataclasses
import typing

T = typing.TypeVar("T")
U = typing.TypeVar("U")
calls = []


class Base:
    pass


class Also(Exception):
    pass


class Mixin:
    def mixed(self):
        return "mixed"


class Gives:
    """A base that is no class: __mro_entries__ says what stands for it."""

    def __init__(self, *classes):
        self.classes = classes

    def __mro_entries__(self, bases):
        calls.append(len(self.classes))
        return self.classes


def tagged(cls):
    cls.tags = getattr(cls, "tags", 0) + 1
    return cls


class Meta(type):
    pass


class Stack(typing.Generic[T, U]):
    def answer(self):
        return "new"


class Table(dict[int, U]):
    def answer(self):
        return "new"


class Below(Table):
    def answer(self):
        return "new"


class Row(list[T]):
    def answer(self):
        return "new"


class View(collections.abc.Sized):
    def __len__(self):
        return 0

    def answer(self):
        return "new"


class Keys(collections.abc.Mapping[T, int]):
    def __getitem__(self, key):
        raise KeyError(key)

    def __iter__(self):
        return iter(())

    def __len__(self):
        return 0

    def answer(self):
        return "new"


class Pair(typing.Tuple[U, T]):
    def answer(self):
        return "new"


class New[A, B]:
    def answer(self):
        return "new"


@dataclasses.dataclass
class Data[A, B]:
    """A decorator that stores on the finished class."""

    held: int = 2

    def answer(self):
        return "new"


@tagged
@tagged
class Tagged[A, B](Base):
    def answer(self):
        return "new"


class Metaed[A, B](metaclass=Meta):
    seen = 2

    def who(self):
        return __class__.__name__, A.__name__

    def answer(self):
        return "new"


class Child[A, B](New[A, B]):
    def answer(self):
        return super().answer()


class Leaf(New[int, str]):
    def answer(self):
        return "new"


if True:
    class Inner[A, B](list[A]):
        def answer(self):
            return "new"


class Twice[A]:
    def answer(self):
        return "first"


FirstTwice = Twice


class Twice[A, B]:
    def answer(self):
        return "new"


class One(Gives(Base)):
    def answer(self):
        return "new"


class Two(Gives(Base, Mixin)):
    def answer(self):
        return "new"


class Nothing(Gives()):
    def answer(self):
        return "new"


class Second(Base, typing.Generic[U]):
    def answer(self):
        return "new"


class First(typing.Generic[T, U], Base):
    def answer(self):
        return "new"


class Gains(dict[str, int]):
    def answer(self):
        return "new"


class Loses(dict):
    def answer(self):
        return "new"


class Fewer(Gives(Base)):
    def answer(self):
        return "new"


class Plainer(Base):
    def answer(self):
        return "new"


class Untupled(tuple):
    def answer(self):
        return "new"


class Err(ValueError):
    def answer(self):
        return "new"


class More(Gives(Base, Mixin)):
    def answer(self):
        return "new"


def answer(self):
    return "new"


Made = type("Made", (Base,), {"answer": answer})


class Proto(typing.Protocol[T, U]):
    def answer(self):
        return "new"


class Speaks(Proto[int, str]):
    def answer(self):
        return "new"


class Named(typing.NamedTuple):
    """NamedTuple is a function with an __mro_entries__; the class it names is
    not the superclass of the one its metaclass builds.  So too TypedDict."""

    first: int = 1

    def answer(self):
        return "new"


class Typed(typing.TypedDict):
    first: int


NAMES = ["Stack", "Table", "Below", "Row", "View", "Keys", "Pair", "New",
         "One", "Two", "Nothing", "Second", "First", "Gains", "Loses",
         "Speaks", "Fewer", "Plainer", "Untupled", "Err", "More", "Made",
         "Data", "Tagged", "Metaed", "Child", "Leaf", "Inner", "Twice"]


def describe():
    out = {}
    for name in NAMES:
        cls = globals()[name]
        out[name] = [
            [b.__name__ for b in cls.__bases__],
            [b.__name__ for b in cls.__mro__],
            [b.__name__ if isinstance(b, type)
             else "Gives" if isinstance(b, Gives)
             else repr(b).replace(__name__ + ".", "")
             for b in cls.__dict__.get("__orig_bases__", ())],
            repr(getattr(cls, "__parameters__", None)),
            repr(cls.__type_params__),
            cls().answer(),
        ]
    out["calls"] = list(calls)
    try:
        raise Err
    except Also:
        out["Err is caught as"] = "Also"
    except ValueError:
        out["Err is caught as"] = "ValueError"
    out["Proto"] = [[b.__name__ for b in Proto.__bases__], repr(Proto.__parameters__)]
    out["Named"] = [Named().answer(), repr(Named())]
    out["Typed"] = [Typed(first=1), list(Typed.__annotations__)]
    out["dropped"] = hasattr(Stack, "dropped")
    out["Data"].append([repr(Data(3)).replace(__name__ + ".", ""), Data(3) == Data(3)])
    out["Tagged"].append(Tagged.tags)
    out["Metaed"].append([type(Metaed).__name__, Metaed.seen, Metaed().who()])
    out["Twice"].append([FirstTwice is Twice, FirstTwice().answer()])
    return out


EXPECTED = {
    'Stack': [['Generic'],
              ['Stack', 'Generic', 'object'],
              ['typing.Generic[~T, ~U]'],
              '(~T, ~U)',
              '()',
              'new'],
    'Table': [['dict'],
              ['Table', 'dict', 'object'],
              ['dict[int, ~U]'],
              'None',
              '()',
              'new'],
    'Below': [['Table'],
              ['Below', 'Table', 'dict', 'object'],
              [],
              'None',
              '()',
              'new'],
    'Row': [['list'],
            ['Row', 'list', 'object'],
            ['list[~T]'],
            'None',
            '()',
            'new'],
    'View': [['Sized'], ['View', 'Sized', 'object'], [], 'None', '()', 'new'],
    'Keys': [['Mapping'],
             ['Keys',
              'Mapping',
              'Collection',
              'Sized',
              'Iterable',
              'Container',
              'object'],
             ['collections.abc.Mapping[~T, int]'],
             'None',
             '()',
             'new'],
    'Pair': [['tuple', 'Generic'],
             ['Pair', 'tuple', 'Generic', 'object'],
             ['typing.Tuple[~U, ~T]'],
             '(~U, ~T)',
             '()',
             'new'],
    'New': [['Generic'],
            ['New', 'Generic', 'object'],
            ['typing.Generic[A, B]'],
            '(A, B)',
            '(A, B)',
            'new'],
    'One': [['Base'], ['One', 'Base', 'object'], ['Gives'], 'None', '()', 'new'],
    'Two': [['Base', 'Mixin'],
            ['Two', 'Base', 'Mixin', 'object'],
            ['Gives'],
            'None',
            '()',
            'new'],
    'Nothing': [['object'],
                ['Nothing', 'object'],
                ['Gives'],
                'None',
                '()',
                'new'],
    'Second': [['Base', 'Generic'],
               ['Second', 'Base', 'Generic', 'object'],
               ['Base', 'typing.Generic[~U]'],
               '(~U,)',
               '()',
               'new'],
    'First': [['Generic', 'Base'],
              ['First', 'Generic', 'Base', 'object'],
              ['typing.Generic[~T, ~U]', 'Base'],
              '(~T, ~U)',
              '()',
              'new'],
    'Gains': [['dict'],
              ['Gains', 'dict', 'object'],
              ['dict[str, int]'],
              'None',
              '()',
              'new'],
    'Loses': [['dict'], ['Loses', 'dict', 'object'], [], 'None', '()', 'new'],
    'Speaks': [['Proto'],
               ['Speaks', 'Proto', 'Protocol', 'Generic', 'object'],
               ['Proto[int, str]'],
               '()',
               '()',
               'new'],
    'Fewer': [['Base'],
              ['Fewer', 'Base', 'object'],
              ['Gives'],
              'None',
              '()',
              'new'],
    'Plainer': [['Base'],
                ['Plainer', 'Base', 'object'],
                [],
                'None',
                '()',
                'new'],
    'Untupled': [['tuple'],
                 ['Untupled', 'tuple', 'object'],
                 [],
                 'None',
                 '()',
                 'new'],
    'Err': [['ValueError'],
            ['Err', 'ValueError', 'Exception', 'BaseException', 'object'],
            [],
            'None',
            '()',
            'new'],
    'More': [['Base', 'Mixin'],
             ['More', 'Base', 'Mixin', 'object'],
             ['Gives'],
             'None',
             '()',
             'new'],
    'Made': [['Base'], ['Made', 'Base', 'object'], [], 'None', '()', 'new'],
    'Data': [['Generic'],
             ['Data', 'Generic', 'object'],
             ['typing.Generic[A, B]'],
             '(A, B)',
             '(A, B)',
             'new',
             ['Data(held=3)', True]],
    'Tagged': [['Base', 'Generic'],
               ['Tagged', 'Base', 'Generic', 'object'],
               ['Base', 'typing.Generic[A, B]'],
               '(A, B)',
               '(A, B)',
               'new',
               2],
    'Metaed': [['Generic'],
               ['Metaed', 'Generic', 'object'],
               ['typing.Generic[A, B]'],
               '(A, B)',
               '(A, B)',
               'new',
               ['Meta', 2, ('Metaed', 'A')]],
    'Child': [['New', 'Generic'],
              ['Child', 'New', 'Generic', 'object'],
              ['New[A, B]', 'typing.Generic[A, B]'],
              '(A, B)',
              '(A, B)',
              'new'],
    'Leaf': [['New'],
             ['Leaf', 'New', 'Generic', 'object'],
             ['New[int, str]'],
             '()',
             '()',
             'new'],
    'Inner': [['list', 'Generic'],
              ['Inner', 'list', 'Generic', 'object'],
              ['list[A]', 'typing.Generic[A, B]'],
              '(A, B)',
              '(A, B)',
              'new'],
    'Twice': [['Generic'],
              ['Twice', 'Generic', 'object'],
              ['typing.Generic[A, B]'],
              '(A, B)',
              '(A, B)',
              'new',
              [False, 'first']],
    'calls': [1, 2, 0, 1, 2],
    'Err is caught as': 'ValueError',
    'Proto': [['Protocol'], '(~T, ~U)'],
    'Named': ['new', 'Named(first=1)'],
    'Typed': [{'first': 1}, ['first']],
    'dropped': False,
}


def mismatches():
    got = describe()
    return ["%s: got %r, want %r" % (k, got.get(k), EXPECTED.get(k))
            for k in {**EXPECTED, **got} if got.get(k) != EXPECTED.get(k)]


if __name__ == "__main__":
    for line in mismatches():
        print(line)
    print("OK" if not mismatches() else "FAIL")

"""The module before the edit: see v2.py."""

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


class Stack(typing.Generic[T]):
    dropped = 1

    def answer(self):
        return "old"


class Table(dict[str, T]):
    def answer(self):
        return "old"


class Below(Table):
    def answer(self):
        return "old"


class Row(list[int]):
    def answer(self):
        return "old"


class View(collections.abc.Sized):
    def __len__(self):
        return 0

    def answer(self):
        return "old"


class Keys(collections.abc.Mapping[str, int]):
    def __getitem__(self, key):
        raise KeyError(key)

    def __iter__(self):
        return iter(())

    def __len__(self):
        return 0

    def answer(self):
        return "old"


class Pair(typing.Tuple[T, U]):
    def answer(self):
        return "old"


class New[A]:
    def answer(self):
        return "old"


@dataclasses.dataclass
class Data[A]:
    """A decorator that stores on the finished class."""

    held: int = 1

    def answer(self):
        return "old"


@tagged
@tagged
class Tagged[A](Base):
    def answer(self):
        return "old"


class Metaed[A](metaclass=Meta):
    seen = 1

    def who(self):
        return __class__.__name__, A.__name__

    def answer(self):
        return "old"


class Child[A](New[A]):
    def answer(self):
        return super().answer()


class Leaf(New[int]):
    def answer(self):
        return "old"


if True:
    class Inner[A](list[A]):
        def answer(self):
            return "old"


class Twice[A]:
    def answer(self):
        return "first"


FirstTwice = Twice


class Twice[A]:
    def answer(self):
        return "old"


class One(Gives(Base)):
    def answer(self):
        return "old"


class Two(Gives(Base, Mixin)):
    def answer(self):
        return "old"


class Nothing(Gives()):
    def answer(self):
        return "old"


class Second(Base, typing.Generic[T]):
    def answer(self):
        return "old"


class First(typing.Generic[T], Base):
    def answer(self):
        return "old"


class Gains(dict):
    def answer(self):
        return "old"


class Loses(dict[str, int]):
    def answer(self):
        return "old"


class Fewer(Gives(Base, Mixin)):
    def answer(self):
        return "old"


class Plainer(Base, Mixin):
    def answer(self):
        return "old"


class Untupled(typing.Tuple[T]):
    def answer(self):
        return "old"


class Err(ValueError, Also):
    def answer(self):
        return "old"


class More(Gives(Base)):
    def answer(self):
        return "old"


def answer(self):
    return "old"


Made = type("Made", (Base, Mixin), {"answer": answer})


class Proto(typing.Protocol[T]):
    def answer(self):
        return "old"


class Speaks(Proto[int]):
    def answer(self):
        return "old"


class Named(typing.NamedTuple):
    """NamedTuple is a function with an __mro_entries__; the class it names is
    not the superclass of the one its metaclass builds.  So too TypedDict."""

    first: int = 1

    def answer(self):
        return "old"


class Typed(typing.TypedDict):
    first: int


NAMES = ["Stack", "Table", "Below", "Row", "View", "Keys", "Pair", "New",
         "One", "Two", "Nothing", "Second", "First", "Gains", "Loses",
         "Speaks", "Fewer", "Plainer", "Untupled", "Err", "More", "Made",
         "Data", "Tagged", "Metaed", "Child", "Leaf", "Inner", "Twice"]

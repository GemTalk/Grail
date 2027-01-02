"""Fixture: methods merged from a secondary base that is a nested or a local class.

Grail copies a secondary base's methods onto the class by generating them again,
from Python source when what built them is no longer cached.  The defs of a class
nested in a class body, and of a class made in a function, belong to the
enclosing statement, and were not found there: a large program that had filled
the cache (SQLAlchemy's Comparator classes) got a TypeError from the class
statement.  The expected values are CPython's.
"""

from typing import Generic, TypeVar

T = TypeVar('T')


class Base:
    class Comparator(Generic[T]):
        def adapt(self, a, b):
            return 'base', a, b


class Joined(Base):
    class Comparator(Base.Comparator[T]):
        def adapt(self, a, b=1):
            if a == b:
                return 'same'
            return super().adapt(a, b)

        @classmethod
        def made(cls):
            return cls.__name__

        @staticmethod
        def plain(*args, k=2):
            return args, k

        class Deep:
            def deep(self):
                return __class__.__qualname__


class Indexed(Base):
    class Comparator(Base.Comparator[T]):
        def __getitem__(self, i):
            return 'item', i


class Both(Indexed, Joined):
    class Comparator(Indexed.Comparator[int], Joined.Comparator[int]):
        pass


class First:
    pass


class DeepSecond(First, Joined.Comparator.Deep):
    pass


def local():
    class A:
        def one(self):
            return 'one'

    class B:
        def two(self, x=3):
            return __class__.__name__, x

    class C(A, B):
        pass

    return C


class Maker:
    def make(self):
        class M:
            def three(self):
                return 'three', type(self).__name__

        class C(First, M):
            pass

        return C


CHECKS = [
    ('nested', lambda: Both.Comparator().adapt(1), 'same'),
    ('nested_super', lambda: Both.Comparator().adapt(1, 2), ('base', 1, 2)),
    ('nested_first_base', lambda: Both.Comparator()[3], ('item', 3)),
    ('nested_classmethod', lambda: Both.Comparator.made(), 'Comparator'),
    ('nested_staticmethod', lambda: Both.Comparator.plain(1, k=4), ((1,), 4)),
    ('nested_twice', lambda: DeepSecond().deep(), 'Joined.Comparator.Deep'),
    ('local', lambda: local()().two(), ('B', 3)),
    ('local_again', lambda: local()().two(5), ('B', 5)),
    ('local_in_a_method', lambda: Maker().make()().three(), ('three', 'C')),
]


def run_checks():
    """[(name, ok, actual)] for every check."""
    out = []
    for name, fn, expected in CHECKS:
        try:
            actual = fn()
        except Exception as e:
            actual = '%s: %s' % (type(e).__name__, e)
        out.append((name, actual == expected, actual))
    return out


if __name__ == '__main__':
    for name, ok, actual in run_checks():
        print('%s %s %r' % ('OK  ' if ok else 'FAIL', name, actual))

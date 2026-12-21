"""A module whose annotations PEP 649 keeps behind __annotate__."""

import functools

a: int = 1
b: Later
c: list[Later] = []
d: 'str'


def helper():
    return a


class Later:
    def plain(self, x: int, *rest: str, flag: bool = False, **kw: float) -> 'Later':
        return self

    @classmethod
    def make(cls, n: Later) -> Later:
        return cls()

    @staticmethod
    def static(s: str) -> int:
        return len(s)

    @property
    def prop(self) -> Alias:
        return 1

    @prop.setter
    def prop(self, v: Alias) -> None:
        pass

    @functools.cache
    def cached(self, k: int) -> Later:
        return self

    def holder(self, z: int):
        class Inner:
            def m(self, y: Later, w: z.__class__) -> Inner:
                return self
        return Inner


Alias = int

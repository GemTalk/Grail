"""The same module under PEP 563."""

from __future__ import annotations

a: int = 1
b: Later
c: list[Later] = []


class Later:
    def plain(self, x: int, *rest: str, **kw: float) -> Later:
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

    def holder(self):
        class Inner:
            def m(self, y: Later) -> Inner:
                return self
        return Inner

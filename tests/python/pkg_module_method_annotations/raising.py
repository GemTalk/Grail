"""Annotations that raise when evaluated, read only when asked for."""

ok: int = 1
bad: undefined_name


class C:
    def m(self, p: also_undefined) -> int:
        return 1

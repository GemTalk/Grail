"""A class inside a hashable container is hashed as hash() hashes it.

The class's own ``__hash__`` describes its instances, so a class with
``__hash__ = None`` is still hashable itself, and so is a container holding it.
"""

import functools
import types
import typing

T = typing.TypeVar('T')


class Unhashable:
    __hash__ = None


class OwnHash:
    def __hash__(self):
        return 3


class OnlyEq:
    def __eq__(self, other):
        return True


class Meta(type):
    def __hash__(cls):
        return 77


class WithMeta(metaclass=Meta):
    __hash__ = None


class NoHashMeta(type):
    __hash__ = None


class WithNoHashMeta(metaclass=NoHashMeta):
    pass


class Subscriptable:
    __class_getitem__ = classmethod(types.GenericAlias)
    __hash__ = None


class SubscriptableOwnHash:
    __class_getitem__ = classmethod(types.GenericAlias)

    def __hash__(self):
        return 3


class TypingGeneric(typing.Generic[T]):
    def __hash__(self):
        return 3


@functools.lru_cache
def cached(x):
    return x


def outcome(function):
    try:
        return function()
    except Exception as e:
        return type(e).__name__


def same(make):
    """Two equal values built apart hash alike, and one finds the other."""

    def run():
        a, b = make(), make()
        return [hash(a) == hash(b), {a: 'found'}.get(b), b in {a}]

    return outcome(run)


r = {}
for cls in (Unhashable, OwnHash, OnlyEq, WithMeta, WithNoHashMeta, list, dict, set):
    name = cls.__name__
    r[name + ' tuple'] = same(lambda: (cls, 1))
    r[name + ' frozenset'] = same(lambda: frozenset([cls, 1]))
    r[name + ' slice start'] = same(lambda: slice(cls, None))
    r[name + ' slice stop'] = same(lambda: slice(cls))
    r[name + ' slice step'] = same(lambda: slice(None, None, cls))
    r[name + ' union'] = same(lambda: cls | None)
    r[name + ' alias origin'] = same(lambda: types.GenericAlias(cls, (int,)))
    r[name + ' alias argument'] = same(lambda: list[cls])
    r[name + ' typing.List'] = same(lambda: typing.List[cls])
    r[name + ' lru_cache'] = outcome(lambda: cached(frozenset([cls])) == frozenset([cls]))
for cls in (Subscriptable, SubscriptableOwnHash, TypingGeneric):
    r[cls.__name__ + ' subscripted'] = same(lambda: cls[int])
    r[cls.__name__ + ' in Optional'] = same(lambda: typing.Optional[cls[int]])

r['unhashable instance in a frozenset'] = outcome(lambda: frozenset([Unhashable()]))
r['unhashable instance in a tuple'] = outcome(lambda: hash((Unhashable(),)))
r['unhashable instance in a slice'] = outcome(lambda: hash(slice(Unhashable())))
r['instance hash still used'] = [
    hash((OwnHash(),)) == hash((3,)),
    hash(slice(OwnHash())) == hash(slice(3)),
]

# CPython 3.14.
EXPECTED = {
    'Unhashable tuple': [True, 'found', True],
    'Unhashable frozenset': [True, 'found', True],
    'Unhashable slice start': [True, 'found', True],
    'Unhashable slice stop': [True, 'found', True],
    'Unhashable slice step': [True, 'found', True],
    'Unhashable union': [True, 'found', True],
    'Unhashable alias origin': [True, 'found', True],
    'Unhashable alias argument': [True, 'found', True],
    'Unhashable typing.List': [True, 'found', True],
    'Unhashable lru_cache': True,
    'OwnHash tuple': [True, 'found', True],
    'OwnHash frozenset': [True, 'found', True],
    'OwnHash slice start': [True, 'found', True],
    'OwnHash slice stop': [True, 'found', True],
    'OwnHash slice step': [True, 'found', True],
    'OwnHash union': [True, 'found', True],
    'OwnHash alias origin': [True, 'found', True],
    'OwnHash alias argument': [True, 'found', True],
    'OwnHash typing.List': [True, 'found', True],
    'OwnHash lru_cache': True,
    'OnlyEq tuple': [True, 'found', True],
    'OnlyEq frozenset': [True, 'found', True],
    'OnlyEq slice start': [True, 'found', True],
    'OnlyEq slice stop': [True, 'found', True],
    'OnlyEq slice step': [True, 'found', True],
    'OnlyEq union': [True, 'found', True],
    'OnlyEq alias origin': [True, 'found', True],
    'OnlyEq alias argument': [True, 'found', True],
    'OnlyEq typing.List': [True, 'found', True],
    'OnlyEq lru_cache': True,
    'WithMeta tuple': [True, 'found', True],
    'WithMeta frozenset': [True, 'found', True],
    'WithMeta slice start': [True, 'found', True],
    'WithMeta slice stop': [True, 'found', True],
    'WithMeta slice step': [True, 'found', True],
    'WithMeta union': [True, 'found', True],
    'WithMeta alias origin': [True, 'found', True],
    'WithMeta alias argument': [True, 'found', True],
    'WithMeta typing.List': [True, 'found', True],
    'WithMeta lru_cache': True,
    'WithNoHashMeta tuple': 'TypeError',
    'WithNoHashMeta frozenset': 'TypeError',
    'WithNoHashMeta slice start': 'TypeError',
    'WithNoHashMeta slice stop': 'TypeError',
    'WithNoHashMeta slice step': 'TypeError',
    'WithNoHashMeta union': 'TypeError',
    'WithNoHashMeta alias origin': 'TypeError',
    'WithNoHashMeta alias argument': 'TypeError',
    'WithNoHashMeta typing.List': 'TypeError',
    'WithNoHashMeta lru_cache': 'TypeError',
    'list tuple': [True, 'found', True],
    'list frozenset': [True, 'found', True],
    'list slice start': [True, 'found', True],
    'list slice stop': [True, 'found', True],
    'list slice step': [True, 'found', True],
    'list union': [True, 'found', True],
    'list alias origin': [True, 'found', True],
    'list alias argument': [True, 'found', True],
    'list typing.List': [True, 'found', True],
    'list lru_cache': True,
    'dict tuple': [True, 'found', True],
    'dict frozenset': [True, 'found', True],
    'dict slice start': [True, 'found', True],
    'dict slice stop': [True, 'found', True],
    'dict slice step': [True, 'found', True],
    'dict union': [True, 'found', True],
    'dict alias origin': [True, 'found', True],
    'dict alias argument': [True, 'found', True],
    'dict typing.List': [True, 'found', True],
    'dict lru_cache': True,
    'set tuple': [True, 'found', True],
    'set frozenset': [True, 'found', True],
    'set slice start': [True, 'found', True],
    'set slice stop': [True, 'found', True],
    'set slice step': [True, 'found', True],
    'set union': [True, 'found', True],
    'set alias origin': [True, 'found', True],
    'set alias argument': [True, 'found', True],
    'set typing.List': [True, 'found', True],
    'set lru_cache': True,
    'Subscriptable subscripted': [True, 'found', True],
    'Subscriptable in Optional': [True, 'found', True],
    'SubscriptableOwnHash subscripted': [True, 'found', True],
    'SubscriptableOwnHash in Optional': [True, 'found', True],
    'TypingGeneric subscripted': [True, 'found', True],
    'TypingGeneric in Optional': [True, 'found', True],
    'unhashable instance in a frozenset': 'TypeError',
    'unhashable instance in a tuple': 'TypeError',
    'unhashable instance in a slice': 'TypeError',
    'instance hash still used': [True, True],
}


def mismatches():
    """The names of the checks whose result is not CPython's."""
    return sorted(
        k for k in set(r) | set(EXPECTED) if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]
    )


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k, 'missing')
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('FAIL %s is not in EXPECTED' % extra)

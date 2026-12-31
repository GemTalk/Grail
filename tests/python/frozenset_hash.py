"""The hash of a frozenset: CPython's own values, spread out, and Set._hash's."""
import itertools
from collections.abc import Set

RESULTS = []


def check(name, got, want):
    RESULTS.append((name, got, want))


# An int's hash does not depend on the process, so neither do these.
for elements, want in [
        ((), 133146708735736),
        ((1,), -558064481276695278),
        ((1, 2), -1826646154956904602),
        ((-5, 1152921504606846999), 758060229570653400),
        ((-1,), 6776983852052281967), ((-2,), 6776983852052281967), ((2 ** 61 - 1, 2 ** 200), 1318412598165701276),
        ((1.5, 2 + 3j, True), -2072685037276817896), (range(100), 4411996150312757951)]:
    check('hash of %r' % (elements,), hash(frozenset(elements)), want)

subsets = [frozenset(c) for r in range(11) for c in itertools.combinations(range(10), r)]
check('every subset has its own', len(set(map(hash, subsets))), 1024)
check('order does not matter', hash(frozenset([3, 1, 2])) == hash(frozenset([2, 3, 1])), True)
nested = frozenset(subsets[:5])
check('nested', hash(nested) == hash(frozenset(reversed(subsets[:5]))), True)


class Mine(Set):
    def __init__(self, values):
        self.values = list(values)

    def __contains__(self, value):
        return value in self.values

    def __iter__(self):
        return iter(self.values)

    def __len__(self):
        return len(self.values)

    __hash__ = Set._hash


for values in ([], [1], [1, 2], ['a', 'b', None], range(20), [(1, 2), frozenset([3])]):
    check('Set._hash of %r' % (values,), hash(Mine(values)) == hash(frozenset(values)), True)
check('a dict finds one by the other', {frozenset('ab'): 1}.get(Mine('ba')), 1)
check('a set finds a set', {1, 2} in {frozenset([1, 2])}, True)


class Sub(frozenset):
    pass


check('a subclass', hash(Sub([1, 2])), -1826646154956904602)


class Collides:
    def __hash__(self):
        return 7


check('equal hashes in one set', hash(frozenset([Collides(), Collides()])), 399283329322573)
check('an operator result', hash(frozenset([1, 2, 3]) & {1, 2}), -1826646154956904602)


class Fixed(frozenset):
    def __hash__(self):
        return 11


check('an element with a hash of its own', hash(frozenset([Fixed([1]), 2])) == hash(frozenset([11, 2])), True)

# Each frozenset here holds all those before it, so hashing every element
# again at each level would take 2**40 steps.
levels = [frozenset()]
for _ in range(40):
    levels.append(frozenset(levels))
check('nested 40 deep', hash(levels[-1]), 420010168918644461)
check('a copy of a nested one', hash(frozenset(set(levels[-1]))) == hash(levels[-1]), True)


def mismatches():
    return ['%s: got %r, want %r' % r for r in RESULTS if r[1] != r[2]]


if __name__ == '__main__':
    for name, got, want in RESULTS:
        ok = got == want
        print('OK  ' if ok else 'FAIL', name, '' if ok else (got, want))

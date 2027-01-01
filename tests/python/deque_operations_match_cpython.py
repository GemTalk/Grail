"""collections.deque answers, and refuses, what CPython's does (#4076).

Each statement runs on a deque without a limit and on a full one, with ten
arguments, and the check holds what it raised or answered and what the deque
held afterwards.  Then: an element whose methods change the deque, iterators over
a deque that changes, subclasses, and copied iterators.

Compared with CPython 3.14: run this file with either.
"""

import copy
import pickle
from collections import OrderedDict, deque

r = {}


class Index:
    def __init__(self, n=1):
        self.n = n

    def __index__(self):
        return self.n


ARGUMENTS = (0, 2, -3, 7, Index(2), 1.5, 'x', None, slice(0, 2), 2 ** 70)
STATEMENTS = (
    'r = d[a]', 'd[a] = 9', 'del d[a]', 'd.insert(a, 9)', 'd.rotate(a)',
    'r = d * a', 'r = a * d', 'd *= a', 'r = d + a', 'd += a', 'd.remove(a)',
    'r = d.index(a)', 'r = d.index(3, a)', 'r = d.index(1, 0, a)', 'r = d.count(a)',
    'r = a in d', 'r = deque([1, 2, 3, 4], a)', 'r = deque(a)', 'd.extend(a)',
    'd.extendleft(a)', 'd.append(a)', 'd.appendleft(a)', 'd.__init__([5, 6], a)',
    'r = d == a', 'r = d < a')


def outcome(f, *args):
    try:
        return repr(f(*args))
    except (Exception, MemoryError) as e:
        return '%s: %s' % (type(e).__name__, e)


def after(statement, argument, maxlen):
    names = {'d': deque([1, 2, 3], maxlen), 'a': argument, 'deque': deque}
    try:
        exec(statement, names)
        answer = repr(names['r']) if 'r' in names else 'done'
    except Exception as e:
        answer = '%s: %s' % (type(e).__name__, e)
    return answer, repr(names['d']).replace('deque', '')


for statement in STATEMENTS:
    # An object's repr has its address, so it is not put in the deque.
    given = [a for a in ARGUMENTS
             if not (isinstance(a, Index) and 'append' in statement)]
    for maxlen in (None, 3):
        r['%s, maxlen %s' % (statement, maxlen)] = [
            after(statement, a, maxlen) for a in given]


# -- elements that change the deque ------------------------------------------

armed = None


class Element:
    def __init__(self, n):
        self.n = n

    def hit(self):
        global armed
        if armed:
            change, armed = armed, None
            change()

    def __repr__(self):
        self.hit()
        return 'v%d' % self.n

    def __eq__(self, other):
        self.hit()
        return isinstance(other, Element) and self.n == other.n

    def __lt__(self, other):
        self.hit()
        return self.n < other.n

    def __deepcopy__(self, memo):
        self.hit()
        return self

    def __index__(self):
        self.hit()
        return 1


def elements():
    return deque(Element(i) for i in range(4))


WALKS = {
    'repr': repr,
    '==': lambda d: d == elements(),
    'reflected ==': lambda d: elements() == d,
    '!=': lambda d: d != elements(),
    '<': lambda d: d < elements(),
    '>=': lambda d: d >= elements(),
    'in': lambda d: Element(9) in d,
    'index': lambda d: d.index(Element(3)),
    'count': lambda d: d.count(Element(3)),
    'remove': lambda d: d.remove(Element(3)),
    'remove the first': lambda d: d.remove(Element(0)),
    'deepcopy': lambda d: len(copy.deepcopy(d)),
    'getitem': lambda d: d[Element(0)].n,
    'insert': lambda d: d.insert(Element(0), Element(8)),
    'rotate': lambda d: d.rotate(Element(0)),
    '*': lambda d: len(d * Element(0)),
}
for how in ('clear', 'pop', 'append'):
    for name, walk in WALKS.items():
        d = elements()
        armed = (lambda d=d: d.append(Element(7))) if how == 'append' else getattr(d, how)
        answer = outcome(walk, d)
        armed = None
        r['%s while %s runs' % (name, how)] = answer, len(d)


# -- iterators ---------------------------------------------------------------

CHANGES = (
    'd.append(1)', 'd.pop()', 'd.rotate(0)', 'd.rotate(1)', 'd.reverse()',
    'd[0] = 5', 'del d[0]', 'd.insert(1, 5)', 'd.extend([])', 'd.extend([1])',
    'd.clear()', 'd.remove(1)', 'd *= 1', 'd *= 2', 'd += []', 'd.count(1)')
for statement in CHANGES:
    answers = []
    for walk in (iter, reversed):
        d = deque([1, 2, 3])
        it = walk(d)
        next(it)
        exec(statement)
        answers.append((outcome(next, it), outcome(list, it), it.__length_hint__()))
    r['an iterator after ' + statement] = answers


def advanced(walk, n):
    it = walk(deque([1, 2, 3]))
    for _ in range(n):
        next(it)
    return it


r['a copied iterator'] = [
    (advanced(walk, n).__reduce__()[1], list(copy.copy(advanced(walk, n))))
    for walk in (iter, reversed) for n in range(4)]
r['a pickled iterator'] = list(pickle.loads(pickle.dumps(advanced(iter, 1))))
Forward, Backward = type(iter(deque())), type(reversed(deque()))
r['an iterator made by its class'] = [
    outcome(lambda a=a, c=c: list(c(*a)))
    for c in (Forward, Backward)
    for a in ((deque([1, 2, 3]),), (deque([1, 2, 3]), 1), (deque([1, 2, 3]), 9),
              (deque([1, 2, 3]), -1), (5,), ([1],))]


# -- subclasses --------------------------------------------------------------

class Named(deque):
    pass


class Limited(deque):
    def __init__(self, items=(), maxlen=None):
        super().__init__(items, 2)


class Doubling(deque):
    def append(self, item):
        super().append(item * 2)


class Reflected:
    def __rmul__(self, other):
        return 'rmul'

    def __radd__(self, other):
        return 'radd'


named = Named([1, 2])
named.label = 'a'
r['a subclass keeps its type'] = [
    repr(f()) for f in (lambda: named * 2, lambda: 2 * named, lambda: named + named,
                        named.copy, lambda: Limited([1, 2, 3]) * 2,
                        lambda: Limited([1, 2, 3]) + deque([9]))]
r['attributes of a copy'] = [
    hasattr(f(named), 'label') for f in (copy.copy, Named.copy, copy.deepcopy)]
r["a subclass's append is its own"] = [
    repr(f()) for f in (lambda: Doubling([1, 2]), lambda: Doubling([1]) * 2,
                        Doubling([1]).copy)]
r['an operation the other class has'] = (
    deque([1]) * Reflected(), deque([1]) + Reflected())
nan = float('nan')
r['elements compare by identity first'] = (
    deque([nan]) == deque([nan]), deque([nan]) != deque([nan]), deque([nan]) < deque([nan]))
r['sizes'] = (deque([1]) < deque([1, 2]), deque([1, 2]) <= deque([1]),
              deque([1]) >= deque([1, 2]), deque([1]) != deque([1, 2]))


# deque's iterator and OrderedDict's repr read the object, not what a subclass
# says its size and its elements are (#3662).
class Changed:
    def __repr__(self):
        return 'S:' + super().__repr__()

    def __iter__(self):
        return iter([('S', x) for x in super().__iter__()])

    def __len__(self):
        return super().__len__() + 100


class ChangedDeque(Changed, deque):
    pass


class ChangedOrderedDict(Changed, OrderedDict):
    pass


class KeysChanged(OrderedDict):
    def keys(self):
        return list(super().keys())[1:]


r["a subclass's __iter__ and __len__"] = (
    list(ChangedDeque([1, 2])), repr(ChangedOrderedDict(k=1)),
    repr(ChangedOrderedDict()), repr(KeysChanged(a=1, b=2)),
    repr(OrderedDict(a=1)), repr(OrderedDict()))
r['docs'] = [getattr(deque, name).__doc__ for name in (
    'append', 'extendleft', 'index', 'insert', 'popleft', 'rotate', 'maxlen')]


EXPECTED = {
    'r = d[a], maxlen None':
        [('1', '([1, 2, 3])'), ('3', '([1, 2, 3])'), ('1', '([1, 2, 3])'), ('IndexError: deque index out of range', '([1, 2, 3])'), ('3', '([1, 2, 3])'), ("TypeError: sequence index must be integer, not 'float'", '([1, 2, 3])'), ("TypeError: sequence index must be integer, not 'str'", '([1, 2, 3])'), ("TypeError: sequence index must be integer, not 'NoneType'", '([1, 2, 3])'), ("TypeError: sequence index must be integer, not 'slice'", '([1, 2, 3])'), ("IndexError: cannot fit 'int' into an index-sized integer", '([1, 2, 3])')],
    'r = d[a], maxlen 3':
        [('1', '([1, 2, 3], maxlen=3)'), ('3', '([1, 2, 3], maxlen=3)'), ('1', '([1, 2, 3], maxlen=3)'), ('IndexError: deque index out of range', '([1, 2, 3], maxlen=3)'), ('3', '([1, 2, 3], maxlen=3)'), ("TypeError: sequence index must be integer, not 'float'", '([1, 2, 3], maxlen=3)'), ("TypeError: sequence index must be integer, not 'str'", '([1, 2, 3], maxlen=3)'), ("TypeError: sequence index must be integer, not 'NoneType'", '([1, 2, 3], maxlen=3)'), ("TypeError: sequence index must be integer, not 'slice'", '([1, 2, 3], maxlen=3)'), ("IndexError: cannot fit 'int' into an index-sized integer", '([1, 2, 3], maxlen=3)')],
    'd[a] = 9, maxlen None':
        [('done', '([9, 2, 3])'), ('done', '([1, 2, 9])'), ('done', '([9, 2, 3])'), ('IndexError: deque index out of range', '([1, 2, 3])'), ('done', '([1, 2, 9])'), ("TypeError: sequence index must be integer, not 'float'", '([1, 2, 3])'), ("TypeError: sequence index must be integer, not 'str'", '([1, 2, 3])'), ("TypeError: sequence index must be integer, not 'NoneType'", '([1, 2, 3])'), ("TypeError: sequence index must be integer, not 'slice'", '([1, 2, 3])'), ("IndexError: cannot fit 'int' into an index-sized integer", '([1, 2, 3])')],
    'd[a] = 9, maxlen 3':
        [('done', '([9, 2, 3], maxlen=3)'), ('done', '([1, 2, 9], maxlen=3)'), ('done', '([9, 2, 3], maxlen=3)'), ('IndexError: deque index out of range', '([1, 2, 3], maxlen=3)'), ('done', '([1, 2, 9], maxlen=3)'), ("TypeError: sequence index must be integer, not 'float'", '([1, 2, 3], maxlen=3)'), ("TypeError: sequence index must be integer, not 'str'", '([1, 2, 3], maxlen=3)'), ("TypeError: sequence index must be integer, not 'NoneType'", '([1, 2, 3], maxlen=3)'), ("TypeError: sequence index must be integer, not 'slice'", '([1, 2, 3], maxlen=3)'), ("IndexError: cannot fit 'int' into an index-sized integer", '([1, 2, 3], maxlen=3)')],
    'del d[a], maxlen None':
        [('done', '([2, 3])'), ('done', '([1, 2])'), ('done', '([2, 3])'), ('IndexError: deque index out of range', '([1, 2, 3])'), ('done', '([1, 2])'), ("TypeError: sequence index must be integer, not 'float'", '([1, 2, 3])'), ("TypeError: sequence index must be integer, not 'str'", '([1, 2, 3])'), ("TypeError: sequence index must be integer, not 'NoneType'", '([1, 2, 3])'), ("TypeError: sequence index must be integer, not 'slice'", '([1, 2, 3])'), ("IndexError: cannot fit 'int' into an index-sized integer", '([1, 2, 3])')],
    'del d[a], maxlen 3':
        [('done', '([2, 3], maxlen=3)'), ('done', '([1, 2], maxlen=3)'), ('done', '([2, 3], maxlen=3)'), ('IndexError: deque index out of range', '([1, 2, 3], maxlen=3)'), ('done', '([1, 2], maxlen=3)'), ("TypeError: sequence index must be integer, not 'float'", '([1, 2, 3], maxlen=3)'), ("TypeError: sequence index must be integer, not 'str'", '([1, 2, 3], maxlen=3)'), ("TypeError: sequence index must be integer, not 'NoneType'", '([1, 2, 3], maxlen=3)'), ("TypeError: sequence index must be integer, not 'slice'", '([1, 2, 3], maxlen=3)'), ("IndexError: cannot fit 'int' into an index-sized integer", '([1, 2, 3], maxlen=3)')],
    'd.insert(a, 9), maxlen None':
        [('done', '([9, 1, 2, 3])'), ('done', '([1, 2, 9, 3])'), ('done', '([9, 1, 2, 3])'), ('done', '([1, 2, 3, 9])'), ('done', '([1, 2, 9, 3])'), ("TypeError: 'float' object cannot be interpreted as an integer", '([1, 2, 3])'), ("TypeError: 'str' object cannot be interpreted as an integer", '([1, 2, 3])'), ("TypeError: 'NoneType' object cannot be interpreted as an integer", '([1, 2, 3])'), ("TypeError: 'slice' object cannot be interpreted as an integer", '([1, 2, 3])'), ('OverflowError: Python int too large to convert to C ssize_t', '([1, 2, 3])')],
    'd.insert(a, 9), maxlen 3':
        [('IndexError: deque already at its maximum size', '([1, 2, 3], maxlen=3)'), ('IndexError: deque already at its maximum size', '([1, 2, 3], maxlen=3)'), ('IndexError: deque already at its maximum size', '([1, 2, 3], maxlen=3)'), ('IndexError: deque already at its maximum size', '([1, 2, 3], maxlen=3)'), ('IndexError: deque already at its maximum size', '([1, 2, 3], maxlen=3)'), ("TypeError: 'float' object cannot be interpreted as an integer", '([1, 2, 3], maxlen=3)'), ("TypeError: 'str' object cannot be interpreted as an integer", '([1, 2, 3], maxlen=3)'), ("TypeError: 'NoneType' object cannot be interpreted as an integer", '([1, 2, 3], maxlen=3)'), ("TypeError: 'slice' object cannot be interpreted as an integer", '([1, 2, 3], maxlen=3)'), ('OverflowError: Python int too large to convert to C ssize_t', '([1, 2, 3], maxlen=3)')],
    'd.rotate(a), maxlen None':
        [('done', '([1, 2, 3])'), ('done', '([2, 3, 1])'), ('done', '([1, 2, 3])'), ('done', '([3, 1, 2])'), ('done', '([2, 3, 1])'), ("TypeError: 'float' object cannot be interpreted as an integer", '([1, 2, 3])'), ("TypeError: 'str' object cannot be interpreted as an integer", '([1, 2, 3])'), ("TypeError: 'NoneType' object cannot be interpreted as an integer", '([1, 2, 3])'), ("TypeError: 'slice' object cannot be interpreted as an integer", '([1, 2, 3])'), ('OverflowError: Python int too large to convert to C ssize_t', '([1, 2, 3])')],
    'd.rotate(a), maxlen 3':
        [('done', '([1, 2, 3], maxlen=3)'), ('done', '([2, 3, 1], maxlen=3)'), ('done', '([1, 2, 3], maxlen=3)'), ('done', '([3, 1, 2], maxlen=3)'), ('done', '([2, 3, 1], maxlen=3)'), ("TypeError: 'float' object cannot be interpreted as an integer", '([1, 2, 3], maxlen=3)'), ("TypeError: 'str' object cannot be interpreted as an integer", '([1, 2, 3], maxlen=3)'), ("TypeError: 'NoneType' object cannot be interpreted as an integer", '([1, 2, 3], maxlen=3)'), ("TypeError: 'slice' object cannot be interpreted as an integer", '([1, 2, 3], maxlen=3)'), ('OverflowError: Python int too large to convert to C ssize_t', '([1, 2, 3], maxlen=3)')],
    'r = d * a, maxlen None':
        [('deque([])', '([1, 2, 3])'), ('deque([1, 2, 3, 1, 2, 3])', '([1, 2, 3])'), ('deque([])', '([1, 2, 3])'), ('deque([1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3])', '([1, 2, 3])'), ('deque([1, 2, 3, 1, 2, 3])', '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'float'", '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'str'", '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'NoneType'", '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'slice'", '([1, 2, 3])'), ("OverflowError: cannot fit 'int' into an index-sized integer", '([1, 2, 3])')],
    'r = d * a, maxlen 3':
        [('deque([], maxlen=3)', '([1, 2, 3], maxlen=3)'), ('deque([1, 2, 3], maxlen=3)', '([1, 2, 3], maxlen=3)'), ('deque([], maxlen=3)', '([1, 2, 3], maxlen=3)'), ('deque([1, 2, 3], maxlen=3)', '([1, 2, 3], maxlen=3)'), ('deque([1, 2, 3], maxlen=3)', '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'float'", '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'str'", '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'NoneType'", '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'slice'", '([1, 2, 3], maxlen=3)'), ("OverflowError: cannot fit 'int' into an index-sized integer", '([1, 2, 3], maxlen=3)')],
    'r = a * d, maxlen None':
        [('deque([])', '([1, 2, 3])'), ('deque([1, 2, 3, 1, 2, 3])', '([1, 2, 3])'), ('deque([])', '([1, 2, 3])'), ('deque([1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3])', '([1, 2, 3])'), ('deque([1, 2, 3, 1, 2, 3])', '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'float'", '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'collections.deque'", '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'NoneType'", '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'slice'", '([1, 2, 3])'), ("OverflowError: cannot fit 'int' into an index-sized integer", '([1, 2, 3])')],
    'r = a * d, maxlen 3':
        [('deque([], maxlen=3)', '([1, 2, 3], maxlen=3)'), ('deque([1, 2, 3], maxlen=3)', '([1, 2, 3], maxlen=3)'), ('deque([], maxlen=3)', '([1, 2, 3], maxlen=3)'), ('deque([1, 2, 3], maxlen=3)', '([1, 2, 3], maxlen=3)'), ('deque([1, 2, 3], maxlen=3)', '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'float'", '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'collections.deque'", '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'NoneType'", '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'slice'", '([1, 2, 3], maxlen=3)'), ("OverflowError: cannot fit 'int' into an index-sized integer", '([1, 2, 3], maxlen=3)')],
    'd *= a, maxlen None':
        [('done', '([])'), ('done', '([1, 2, 3, 1, 2, 3])'), ('done', '([])'), ('done', '([1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3])'), ('done', '([1, 2, 3, 1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'float'", '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'str'", '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'NoneType'", '([1, 2, 3])'), ("TypeError: can't multiply sequence by non-int of type 'slice'", '([1, 2, 3])'), ("OverflowError: cannot fit 'int' into an index-sized integer", '([1, 2, 3])')],
    'd *= a, maxlen 3':
        [('done', '([], maxlen=3)'), ('done', '([1, 2, 3], maxlen=3)'), ('done', '([], maxlen=3)'), ('done', '([1, 2, 3], maxlen=3)'), ('done', '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'float'", '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'str'", '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'NoneType'", '([1, 2, 3], maxlen=3)'), ("TypeError: can't multiply sequence by non-int of type 'slice'", '([1, 2, 3], maxlen=3)'), ("OverflowError: cannot fit 'int' into an index-sized integer", '([1, 2, 3], maxlen=3)')],
    'r = d + a, maxlen None':
        [('TypeError: can only concatenate deque (not "int") to deque', '([1, 2, 3])'), ('TypeError: can only concatenate deque (not "int") to deque', '([1, 2, 3])'), ('TypeError: can only concatenate deque (not "int") to deque', '([1, 2, 3])'), ('TypeError: can only concatenate deque (not "int") to deque', '([1, 2, 3])'), ('TypeError: can only concatenate deque (not "Index") to deque', '([1, 2, 3])'), ('TypeError: can only concatenate deque (not "float") to deque', '([1, 2, 3])'), ('TypeError: can only concatenate deque (not "str") to deque', '([1, 2, 3])'), ('TypeError: can only concatenate deque (not "NoneType") to deque', '([1, 2, 3])'), ('TypeError: can only concatenate deque (not "slice") to deque', '([1, 2, 3])'), ('TypeError: can only concatenate deque (not "int") to deque', '([1, 2, 3])')],
    'r = d + a, maxlen 3':
        [('TypeError: can only concatenate deque (not "int") to deque', '([1, 2, 3], maxlen=3)'), ('TypeError: can only concatenate deque (not "int") to deque', '([1, 2, 3], maxlen=3)'), ('TypeError: can only concatenate deque (not "int") to deque', '([1, 2, 3], maxlen=3)'), ('TypeError: can only concatenate deque (not "int") to deque', '([1, 2, 3], maxlen=3)'), ('TypeError: can only concatenate deque (not "Index") to deque', '([1, 2, 3], maxlen=3)'), ('TypeError: can only concatenate deque (not "float") to deque', '([1, 2, 3], maxlen=3)'), ('TypeError: can only concatenate deque (not "str") to deque', '([1, 2, 3], maxlen=3)'), ('TypeError: can only concatenate deque (not "NoneType") to deque', '([1, 2, 3], maxlen=3)'), ('TypeError: can only concatenate deque (not "slice") to deque', '([1, 2, 3], maxlen=3)'), ('TypeError: can only concatenate deque (not "int") to deque', '([1, 2, 3], maxlen=3)')],
    'd += a, maxlen None':
        [("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'Index' object is not iterable", '([1, 2, 3])'), ("TypeError: 'float' object is not iterable", '([1, 2, 3])'), ('done', "([1, 2, 3, 'x'])"), ("TypeError: 'NoneType' object is not iterable", '([1, 2, 3])'), ("TypeError: 'slice' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])')],
    'd += a, maxlen 3':
        [("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'Index' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'float' object is not iterable", '([1, 2, 3], maxlen=3)'), ('done', "([2, 3, 'x'], maxlen=3)"), ("TypeError: 'NoneType' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'slice' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)')],
    'd.remove(a), maxlen None':
        [('ValueError: deque.remove(x): x not in deque', '([1, 2, 3])'), ('done', '([1, 3])'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3])')],
    'd.remove(a), maxlen 3':
        [('ValueError: deque.remove(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('done', '([1, 3], maxlen=3)'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.remove(x): x not in deque', '([1, 2, 3], maxlen=3)')],
    'r = d.index(a), maxlen None':
        [('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('1', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])')],
    'r = d.index(a), maxlen 3':
        [('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('1', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)')],
    'r = d.index(3, a), maxlen None':
        [('2', '([1, 2, 3])'), ('2', '([1, 2, 3])'), ('2', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('2', '([1, 2, 3])'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3])'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3])'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3])'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])')],
    'r = d.index(3, a), maxlen 3':
        [('2', '([1, 2, 3], maxlen=3)'), ('2', '([1, 2, 3], maxlen=3)'), ('2', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('2', '([1, 2, 3], maxlen=3)'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3], maxlen=3)'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3], maxlen=3)'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3], maxlen=3)'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)')],
    'r = d.index(1, 0, a), maxlen None':
        [('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('0', '([1, 2, 3])'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3])'), ('0', '([1, 2, 3])'), ('0', '([1, 2, 3])'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3])'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3])'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3])'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3])'), ('0', '([1, 2, 3])')],
    'r = d.index(1, 0, a), maxlen 3':
        [('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)'), ('ValueError: deque.index(x): x not in deque', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3], maxlen=3)'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3], maxlen=3)'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3], maxlen=3)'), ('TypeError: slice indices must be integers or have an __index__ method', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)')],
    'r = d.count(a), maxlen None':
        [('0', '([1, 2, 3])'), ('1', '([1, 2, 3])'), ('0', '([1, 2, 3])'), ('0', '([1, 2, 3])'), ('0', '([1, 2, 3])'), ('0', '([1, 2, 3])'), ('0', '([1, 2, 3])'), ('0', '([1, 2, 3])'), ('0', '([1, 2, 3])'), ('0', '([1, 2, 3])')],
    'r = d.count(a), maxlen 3':
        [('0', '([1, 2, 3], maxlen=3)'), ('1', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)'), ('0', '([1, 2, 3], maxlen=3)')],
    'r = a in d, maxlen None':
        [('False', '([1, 2, 3])'), ('True', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])')],
    'r = a in d, maxlen 3':
        [('False', '([1, 2, 3], maxlen=3)'), ('True', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)')],
    'r = deque([1, 2, 3, 4], a), maxlen None':
        [('deque([], maxlen=0)', '([1, 2, 3])'), ('deque([3, 4], maxlen=2)', '([1, 2, 3])'), ('ValueError: maxlen must be non-negative', '([1, 2, 3])'), ('deque([1, 2, 3, 4], maxlen=7)', '([1, 2, 3])'), ('TypeError: an integer is required', '([1, 2, 3])'), ('TypeError: an integer is required', '([1, 2, 3])'), ('TypeError: an integer is required', '([1, 2, 3])'), ('deque([1, 2, 3, 4])', '([1, 2, 3])'), ('TypeError: an integer is required', '([1, 2, 3])'), ('OverflowError: Python int too large to convert to C ssize_t', '([1, 2, 3])')],
    'r = deque([1, 2, 3, 4], a), maxlen 3':
        [('deque([], maxlen=0)', '([1, 2, 3], maxlen=3)'), ('deque([3, 4], maxlen=2)', '([1, 2, 3], maxlen=3)'), ('ValueError: maxlen must be non-negative', '([1, 2, 3], maxlen=3)'), ('deque([1, 2, 3, 4], maxlen=7)', '([1, 2, 3], maxlen=3)'), ('TypeError: an integer is required', '([1, 2, 3], maxlen=3)'), ('TypeError: an integer is required', '([1, 2, 3], maxlen=3)'), ('TypeError: an integer is required', '([1, 2, 3], maxlen=3)'), ('deque([1, 2, 3, 4])', '([1, 2, 3], maxlen=3)'), ('TypeError: an integer is required', '([1, 2, 3], maxlen=3)'), ('OverflowError: Python int too large to convert to C ssize_t', '([1, 2, 3], maxlen=3)')],
    'r = deque(a), maxlen None':
        [("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'Index' object is not iterable", '([1, 2, 3])'), ("TypeError: 'float' object is not iterable", '([1, 2, 3])'), ("deque(['x'])", '([1, 2, 3])'), ("TypeError: 'NoneType' object is not iterable", '([1, 2, 3])'), ("TypeError: 'slice' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])')],
    'r = deque(a), maxlen 3':
        [("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'Index' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'float' object is not iterable", '([1, 2, 3], maxlen=3)'), ("deque(['x'])", '([1, 2, 3], maxlen=3)'), ("TypeError: 'NoneType' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'slice' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)')],
    'd.extend(a), maxlen None':
        [("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'Index' object is not iterable", '([1, 2, 3])'), ("TypeError: 'float' object is not iterable", '([1, 2, 3])'), ('done', "([1, 2, 3, 'x'])"), ("TypeError: 'NoneType' object is not iterable", '([1, 2, 3])'), ("TypeError: 'slice' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])')],
    'd.extend(a), maxlen 3':
        [("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'Index' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'float' object is not iterable", '([1, 2, 3], maxlen=3)'), ('done', "([2, 3, 'x'], maxlen=3)"), ("TypeError: 'NoneType' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'slice' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)')],
    'd.extendleft(a), maxlen None':
        [("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])'), ("TypeError: 'Index' object is not iterable", '([1, 2, 3])'), ("TypeError: 'float' object is not iterable", '([1, 2, 3])'), ('done', "(['x', 1, 2, 3])"), ("TypeError: 'NoneType' object is not iterable", '([1, 2, 3])'), ("TypeError: 'slice' object is not iterable", '([1, 2, 3])'), ("TypeError: 'int' object is not iterable", '([1, 2, 3])')],
    'd.extendleft(a), maxlen 3':
        [("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'Index' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'float' object is not iterable", '([1, 2, 3], maxlen=3)'), ('done', "(['x', 1, 2], maxlen=3)"), ("TypeError: 'NoneType' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'slice' object is not iterable", '([1, 2, 3], maxlen=3)'), ("TypeError: 'int' object is not iterable", '([1, 2, 3], maxlen=3)')],
    'd.append(a), maxlen None':
        [('done', '([1, 2, 3, 0])'), ('done', '([1, 2, 3, 2])'), ('done', '([1, 2, 3, -3])'), ('done', '([1, 2, 3, 7])'), ('done', '([1, 2, 3, 1.5])'), ('done', "([1, 2, 3, 'x'])"), ('done', '([1, 2, 3, None])'), ('done', '([1, 2, 3, slice(0, 2, None)])'), ('done', '([1, 2, 3, 1180591620717411303424])')],
    'd.append(a), maxlen 3':
        [('done', '([2, 3, 0], maxlen=3)'), ('done', '([2, 3, 2], maxlen=3)'), ('done', '([2, 3, -3], maxlen=3)'), ('done', '([2, 3, 7], maxlen=3)'), ('done', '([2, 3, 1.5], maxlen=3)'), ('done', "([2, 3, 'x'], maxlen=3)"), ('done', '([2, 3, None], maxlen=3)'), ('done', '([2, 3, slice(0, 2, None)], maxlen=3)'), ('done', '([2, 3, 1180591620717411303424], maxlen=3)')],
    'd.appendleft(a), maxlen None':
        [('done', '([0, 1, 2, 3])'), ('done', '([2, 1, 2, 3])'), ('done', '([-3, 1, 2, 3])'), ('done', '([7, 1, 2, 3])'), ('done', '([1.5, 1, 2, 3])'), ('done', "(['x', 1, 2, 3])"), ('done', '([None, 1, 2, 3])'), ('done', '([slice(0, 2, None), 1, 2, 3])'), ('done', '([1180591620717411303424, 1, 2, 3])')],
    'd.appendleft(a), maxlen 3':
        [('done', '([0, 1, 2], maxlen=3)'), ('done', '([2, 1, 2], maxlen=3)'), ('done', '([-3, 1, 2], maxlen=3)'), ('done', '([7, 1, 2], maxlen=3)'), ('done', '([1.5, 1, 2], maxlen=3)'), ('done', "(['x', 1, 2], maxlen=3)"), ('done', '([None, 1, 2], maxlen=3)'), ('done', '([slice(0, 2, None), 1, 2], maxlen=3)'), ('done', '([1180591620717411303424, 1, 2], maxlen=3)')],
    'd.__init__([5, 6], a), maxlen None':
        [('done', '([], maxlen=0)'), ('done', '([5, 6], maxlen=2)'), ('ValueError: maxlen must be non-negative', '([1, 2, 3])'), ('done', '([5, 6], maxlen=7)'), ('TypeError: an integer is required', '([1, 2, 3])'), ('TypeError: an integer is required', '([1, 2, 3])'), ('TypeError: an integer is required', '([1, 2, 3])'), ('done', '([5, 6])'), ('TypeError: an integer is required', '([1, 2, 3])'), ('OverflowError: Python int too large to convert to C ssize_t', '([1, 2, 3])')],
    'd.__init__([5, 6], a), maxlen 3':
        [('done', '([], maxlen=0)'), ('done', '([5, 6], maxlen=2)'), ('ValueError: maxlen must be non-negative', '([1, 2, 3], maxlen=3)'), ('done', '([5, 6], maxlen=7)'), ('TypeError: an integer is required', '([1, 2, 3], maxlen=3)'), ('TypeError: an integer is required', '([1, 2, 3], maxlen=3)'), ('TypeError: an integer is required', '([1, 2, 3], maxlen=3)'), ('done', '([5, 6])'), ('TypeError: an integer is required', '([1, 2, 3], maxlen=3)'), ('OverflowError: Python int too large to convert to C ssize_t', '([1, 2, 3], maxlen=3)')],
    'r = d == a, maxlen None':
        [('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])'), ('False', '([1, 2, 3])')],
    'r = d == a, maxlen 3':
        [('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)'), ('False', '([1, 2, 3], maxlen=3)')],
    'r = d < a, maxlen None':
        [("TypeError: '<' not supported between instances of 'collections.deque' and 'int'", '([1, 2, 3])'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'int'", '([1, 2, 3])'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'int'", '([1, 2, 3])'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'int'", '([1, 2, 3])'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'Index'", '([1, 2, 3])'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'float'", '([1, 2, 3])'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'str'", '([1, 2, 3])'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'NoneType'", '([1, 2, 3])'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'slice'", '([1, 2, 3])'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'int'", '([1, 2, 3])')],
    'r = d < a, maxlen 3':
        [("TypeError: '<' not supported between instances of 'collections.deque' and 'int'", '([1, 2, 3], maxlen=3)'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'int'", '([1, 2, 3], maxlen=3)'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'int'", '([1, 2, 3], maxlen=3)'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'int'", '([1, 2, 3], maxlen=3)'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'Index'", '([1, 2, 3], maxlen=3)'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'float'", '([1, 2, 3], maxlen=3)'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'str'", '([1, 2, 3], maxlen=3)'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'NoneType'", '([1, 2, 3], maxlen=3)'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'slice'", '([1, 2, 3], maxlen=3)'), ("TypeError: '<' not supported between instances of 'collections.deque' and 'int'", '([1, 2, 3], maxlen=3)')],
    'repr while clear runs':
        ("'deque([v0, v1, v2, v3])'", 0),
    '== while clear runs':
        ('RuntimeError: deque mutated during iteration', 0),
    'reflected == while clear runs':
        ('RuntimeError: deque mutated during iteration', 0),
    '!= while clear runs':
        ('RuntimeError: deque mutated during iteration', 0),
    '< while clear runs':
        ('RuntimeError: deque mutated during iteration', 0),
    '>= while clear runs':
        ('RuntimeError: deque mutated during iteration', 0),
    'in while clear runs':
        ('RuntimeError: deque mutated during iteration', 0),
    'index while clear runs':
        ('RuntimeError: deque mutated during iteration', 0),
    'count while clear runs':
        ('RuntimeError: deque mutated during iteration', 0),
    'remove while clear runs':
        ('IndexError: deque mutated during iteration', 0),
    'remove the first while clear runs':
        ('IndexError: deque mutated during iteration', 0),
    'deepcopy while clear runs':
        ('RuntimeError: deque mutated during iteration', 0),
    'getitem while clear runs':
        ('IndexError: deque index out of range', 0),
    'insert while clear runs':
        ('None', 1),
    'rotate while clear runs':
        ('None', 0),
    '* while clear runs':
        ('0', 0),
    'repr while pop runs':
        ("'deque([v0, v1, v2, v3])'", 3),
    '== while pop runs':
        ('RuntimeError: deque mutated during iteration', 3),
    'reflected == while pop runs':
        ('RuntimeError: deque mutated during iteration', 3),
    '!= while pop runs':
        ('RuntimeError: deque mutated during iteration', 3),
    '< while pop runs':
        ('RuntimeError: deque mutated during iteration', 3),
    '>= while pop runs':
        ('RuntimeError: deque mutated during iteration', 3),
    'in while pop runs':
        ('RuntimeError: deque mutated during iteration', 3),
    'index while pop runs':
        ('RuntimeError: deque mutated during iteration', 3),
    'count while pop runs':
        ('RuntimeError: deque mutated during iteration', 3),
    'remove while pop runs':
        ('IndexError: deque mutated during iteration', 3),
    'remove the first while pop runs':
        ('IndexError: deque mutated during iteration', 3),
    'deepcopy while pop runs':
        ('RuntimeError: deque mutated during iteration', 3),
    'getitem while pop runs':
        ('1', 3),
    'insert while pop runs':
        ('None', 4),
    'rotate while pop runs':
        ('None', 3),
    '* while pop runs':
        ('3', 3),
    'repr while append runs':
        ("'deque([v0, v1, v2, v3])'", 5),
    '== while append runs':
        ('RuntimeError: deque mutated during iteration', 5),
    'reflected == while append runs':
        ('RuntimeError: deque mutated during iteration', 5),
    '!= while append runs':
        ('RuntimeError: deque mutated during iteration', 5),
    '< while append runs':
        ('RuntimeError: deque mutated during iteration', 5),
    '>= while append runs':
        ('RuntimeError: deque mutated during iteration', 5),
    'in while append runs':
        ('RuntimeError: deque mutated during iteration', 5),
    'index while append runs':
        ('RuntimeError: deque mutated during iteration', 5),
    'count while append runs':
        ('RuntimeError: deque mutated during iteration', 5),
    'remove while append runs':
        ('IndexError: deque mutated during iteration', 5),
    'remove the first while append runs':
        ('IndexError: deque mutated during iteration', 5),
    'deepcopy while append runs':
        ('RuntimeError: deque mutated during iteration', 5),
    'getitem while append runs':
        ('1', 5),
    'insert while append runs':
        ('None', 6),
    'rotate while append runs':
        ('None', 5),
    '* while append runs':
        ('5', 5),
    'an iterator after d.append(1)':
        [('RuntimeError: deque mutated during iteration', 'RuntimeError: deque mutated during iteration', 0), ('RuntimeError: deque mutated during iteration', '[]', 0)],
    'an iterator after d.pop()':
        [('RuntimeError: deque mutated during iteration', 'RuntimeError: deque mutated during iteration', 0), ('RuntimeError: deque mutated during iteration', '[]', 0)],
    'an iterator after d.rotate(0)':
        [('RuntimeError: deque mutated during iteration', 'RuntimeError: deque mutated during iteration', 0), ('RuntimeError: deque mutated during iteration', '[]', 0)],
    'an iterator after d.rotate(1)':
        [('RuntimeError: deque mutated during iteration', 'RuntimeError: deque mutated during iteration', 0), ('RuntimeError: deque mutated during iteration', '[]', 0)],
    'an iterator after d.reverse()':
        [('2', '[1]', 0), ('2', '[3]', 0)],
    'an iterator after d[0] = 5':
        [('2', '[3]', 0), ('2', '[5]', 0)],
    'an iterator after del d[0]':
        [('RuntimeError: deque mutated during iteration', 'RuntimeError: deque mutated during iteration', 0), ('RuntimeError: deque mutated during iteration', '[]', 0)],
    'an iterator after d.insert(1, 5)':
        [('RuntimeError: deque mutated during iteration', 'RuntimeError: deque mutated during iteration', 0), ('RuntimeError: deque mutated during iteration', '[]', 0)],
    'an iterator after d.extend([])':
        [('2', '[3]', 0), ('2', '[1]', 0)],
    'an iterator after d.extend([1])':
        [('RuntimeError: deque mutated during iteration', 'RuntimeError: deque mutated during iteration', 0), ('RuntimeError: deque mutated during iteration', '[]', 0)],
    'an iterator after d.clear()':
        [('RuntimeError: deque mutated during iteration', 'RuntimeError: deque mutated during iteration', 0), ('RuntimeError: deque mutated during iteration', '[]', 0)],
    'an iterator after d.remove(1)':
        [('RuntimeError: deque mutated during iteration', 'RuntimeError: deque mutated during iteration', 0), ('RuntimeError: deque mutated during iteration', '[]', 0)],
    'an iterator after d *= 1':
        [('2', '[3]', 0), ('2', '[1]', 0)],
    'an iterator after d *= 2':
        [('RuntimeError: deque mutated during iteration', 'RuntimeError: deque mutated during iteration', 0), ('RuntimeError: deque mutated during iteration', '[]', 0)],
    'an iterator after d += []':
        [('2', '[3]', 0), ('2', '[1]', 0)],
    'an iterator after d.count(1)':
        [('2', '[3]', 0), ('2', '[1]', 0)],
    'a copied iterator':
        [((deque([1, 2, 3]), 0), [1, 2, 3]), ((deque([1, 2, 3]), 1), [2, 3]), ((deque([1, 2, 3]), 2), [3]), ((deque([1, 2, 3]), 3), []), ((deque([1, 2, 3]), 0), [3, 2, 1]), ((deque([1, 2, 3]), 1), [2, 1]), ((deque([1, 2, 3]), 2), [1]), ((deque([1, 2, 3]), 3), [])],
    'a pickled iterator':
        [2, 3],
    'an iterator made by its class':
        ['[1, 2, 3]', '[2, 3]', '[]', '[1, 2, 3]', 'TypeError: argument 1 must be collections.deque, not int', 'TypeError: argument 1 must be collections.deque, not list', '[3, 2, 1]', '[2, 1]', '[]', '[3, 2, 1]', 'TypeError: argument 1 must be collections.deque, not int', 'TypeError: argument 1 must be collections.deque, not list'],
    'a subclass keeps its type':
        ['Named([1, 2, 1, 2])', 'Named([1, 2, 1, 2])', 'Named([1, 2, 1, 2])', 'Named([1, 2])', 'Limited([2, 3], maxlen=2)', 'Limited([3, 9], maxlen=2)'],
    'attributes of a copy':
        [False, False, True],
    "a subclass's append is its own":
        ['Doubling([1, 2])', 'Doubling([1, 1])', 'Doubling([1])'],
    'an operation the other class has':
        ('rmul', 'radd'),
    'elements compare by identity first':
        (True, False, False),
    'sizes':
        (True, False, False, True),
    "a subclass's __iter__ and __len__":
        ([('S', 1), ('S', 2)], "S:ChangedOrderedDict({'k': 1})", 'S:ChangedOrderedDict()', "KeysChanged({'b': 2})", "OrderedDict({'a': 1})", 'OrderedDict()'),
    'docs':
        ['Add an element to the right side of the deque.', 'Extend the left side of the deque with elements from the iterable.', 'Return first index of value.\n\nRaises ValueError if the value is not present.', 'Insert value before index.', 'Remove and return the leftmost element.', 'Rotate the deque n steps to the right.  If n is negative, rotates left.', 'maximum size of a deque or None if unbounded'],
}


def mismatches():
    return [(k, r.get(k), v) for k, v in EXPECTED.items() if r.get(k) != v] + [k for k in r if k not in EXPECTED]


if __name__ == '__main__':
    import sys
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

"""A ``__slots__`` entry named for a special method is used by the implicit
protocol, as CPython's member descriptor makes it.

    class P:
        __slots__ = '__call__'
    p = P()
    p.__call__ = lambda x: x
    p(1)            # 1: the type's member descriptor finds the stored lambda

CPython looks an implicit special method up on the TYPE, finds the slot's
member descriptor there, and calls what its ``__get__`` answers -- the value
the instance stored, unbound.  Grail's implicit lookups never counted a slot,
so ``p(1)`` raised "'P' object is not callable", and len(), iter(), bool(), a
subscript, ``in`` and repr() ignored theirs (#3167).

An attribute that is NOT a declared slot -- ``self.__call__ = f`` in an
ordinary class -- is still not called, as in CPython.

test_inspect's test_signature_on_callable_objects: its MemberDescriptorType
subtest.

Not covered, because Grail still differs: an UNSET slot counts as absent.  So a
call, len() and a subscript raise the protocol's TypeError where CPython's
descriptor raises AttributeError, and callable() of an instance whose
``__call__`` slot is unset is False where CPython's is True.  The unset cases
that agree -- bool(), iter() and ``in`` -- are checked below.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import inspect
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


class P:
    __slots__ = '__call__'


p = P()
p.__call__ = lambda *a: ('called', a)
r['__call__: called with the arguments alone'] = outcome(lambda: p(1, 2))
r['__call__: callable()'] = callable(p)
r['__call__: the slot reads back'] = outcome(lambda: p.__call__(3))

one = P()
one.__call__ = lambda a: a
r['__call__: signature of the instance'] = outcome(lambda: str(inspect.signature(one)))


class Q:
    __slots__ = ('__len__', '__iter__', '__bool__', '__getitem__',
                 '__contains__', '__repr__', '__str__')


unset = Q()
r['unset: bool() is True'] = outcome(lambda: bool(unset))
r['unset: iter() refuses'] = outcome(lambda: iter(unset))
r['unset: in refuses'] = outcome(lambda: 1 in unset)
r['unset: repr() is the default'] = outcome(lambda: repr(unset).startswith('<'))

q = Q()
q.__len__ = lambda: 7
q.__iter__ = lambda: iter([1, 2])
q.__bool__ = lambda: False
q.__getitem__ = lambda i: i * 10
q.__contains__ = lambda x: x == 3
q.__repr__ = lambda: 'QQ'
q.__str__ = lambda: 'SS'
r['set: len()'] = outcome(lambda: len(q))
r['set: list()'] = outcome(lambda: list(q))
r['set: bool()'] = outcome(lambda: bool(q))
r['set: subscript'] = outcome(lambda: q[4])
r['set: in'] = outcome(lambda: [3 in q, 4 in q])
r['set: repr()'] = outcome(lambda: repr(q))
r['set: str()'] = outcome(lambda: str(q))

q.__len__ = None
r['set to None: len() refuses'] = outcome(lambda: len(q))


class Sub(Q):
    __slots__ = ()


s = Sub()
s.__len__ = lambda: 3
r['inherited slot: len()'] = outcome(lambda: len(s))


class Overrides(Q):
    __slots__ = ()

    def __len__(self):
        return 5


o = Overrides()
# The method shadows the slot for ``o.__len__ = ...``, so store through
# the base's member descriptor.
Q.__dict__['__len__'].__set__(o, lambda: 99)
r['a subclass method wins over the slot'] = outcome(lambda: len(o))


class NotASlot:
    def __init__(self):
        self.__call__ = lambda: 'instance attribute'
        self.__len__ = lambda: 1


n = NotASlot()
r['instance attribute: not called'] = outcome(lambda: n())
r['instance attribute: not callable()'] = callable(n)
r['instance attribute: no len()'] = outcome(lambda: len(n))

EXPECTED = {
    '__call__: callable()': True,
    '__call__: called with the arguments alone': ('called', (1, 2)),
    '__call__: signature of the instance': '(a)',
    '__call__: the slot reads back': ('called', (3,)),
    'a subclass method wins over the slot': 5,
    'inherited slot: len()': 3,
    'instance attribute: no len()': 'TypeError',
    'instance attribute: not callable()': False,
    'instance attribute: not called': 'TypeError',
    'set to None: len() refuses': 'TypeError',
    'set: bool()': False,
    'set: in': [True, False],
    'set: len()': 7,
    'set: list()': [1, 2],
    'set: repr()': 'QQ',
    'set: str()': 'SS',
    'set: subscript': 40,
    'unset: bool() is True': True,
    'unset: in refuses': 'TypeError',
    'unset: iter() refuses': 'TypeError',
    'unset: repr() is the default': True,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

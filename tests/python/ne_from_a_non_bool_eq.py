"""``a != b'' when an __eq__ answers something other than a bool.

CPython's default __ne__ (object.__ne__) calls __eq__ and negates the TRUTH of
what it answers, as ``not'' would: 'yes' makes ``!='' False, 0 makes it True,
and a __bool__ that raises propagates.  Grail sent Smalltalk #not to the
answer itself, so with ``def __eq__(self, o): return 'yes''', ``E() != 1''
ended the session in an uncatchable MessageNotUnderstood: no except clause,
not even ``except BaseException'', saw it.  An __eq__ that builds something
rather than answering a bool is what array types and ORMs write.

Two more shapes were the same mistake:

* A BUILT-IN type's own ``!='' -- list, tuple, bytes, bytearray, set,
  frozenset, dict, complex, date, datetime, time, timedelta, and deque,
  OrderedDict and array, which are Python in Grail and C in CPython -- is that
  type's own comparison in CPython, never a subclass's __eq__.  Grail's called
  the subclass's __eq__ and negated it (the same crash), and a dict subclass's
  handed the answer back un-negated.  Counter's __ne__ is Python in CPython
  too, so a subclass's __eq__ IS what it negates.
* An int or float on the LEFT (``1 != E()''): int's comparison declines a
  Python object with its own __eq__, so the operator asks E's reflected
  __ne__ -- E's own when it has one.  Grail negated E's __eq__ instead.

Every expectation here is CPython 3.14's.
"""

import array
import collections
import datetime
import operator

RESULTS = {}


def outcome(thunk):
    try:
        return thunk()
    except Exception as e:
        return ('raises', type(e).__name__, str(e))


def check(name, thunk, want):
    got = outcome(thunk)
    RESULTS[name] = True if got == want else 'got: ' + repr(got)[:200]


class Truthy:
    def __bool__(self):
        return True


class Falsy:
    def __bool__(self):
        return False


class Ambiguous:
    def __bool__(self):
        raise ValueError('the truth value is ambiguous')


class Empty:
    def __len__(self):
        return 0


ANSWERS = [('str', 'yes'), ('empty_str', ''), ('one', 1), ('zero', 0),
           ('list', [1]), ('empty_list', []), ('none', None),
           ('truthy', Truthy()), ('falsy', Falsy()), ('ambiguous', Ambiguous()),
           ('empty_len', Empty()), ('zero_float', 0.0), ('tuple', (0,))]


def truth(answer):
    return outcome(lambda: bool(answer))


def negated(answer):
    return outcome(lambda: not answer)


# ------------------------------------------------- the default __ne__

for label, answer in ANSWERS:
    class E:
        def __eq__(self, other, answer=answer):
            return answer

    class Sub(E):
        pass

    class Plain:
        pass

    class Assigned:
        pass
    Assigned.__eq__ = lambda self, other, answer=answer: answer

    class Varargs:
        def __eq__(self, *args, answer=answer):
            return answer

    no, yes = negated(answer), truth(answer)
    for case, thunk in [
            ('E() != 1', lambda: E() != 1),
            ('1 != E()', lambda: 1 != E()),
            ('1.5 != E()', lambda: 1.5 != E()),
            ('True != E()', lambda: True != E()),
            ("'s' != E()", lambda: 's' != E()),
            ('object() != E()', lambda: object() != E()),
            ('E() != E()', lambda: E() != E()),
            ('E() != Sub()', lambda: E() != Sub()),
            ('Plain() != E()', lambda: Plain() != E()),
            ('E() != Plain()', lambda: E() != Plain()),
            ('E().__ne__(1)', lambda: E().__ne__(1)),
            ('object.__ne__(E(), 1)', lambda: object.__ne__(E(), 1)),
            ('operator.ne(E(), 1)', lambda: operator.ne(E(), 1)),
            ('an assigned __eq__', lambda: Assigned() != 1),
            ('a varargs __eq__', lambda: Varargs() != 1),
            ('[E()] != [1]', lambda: [E()] != [1]),
            ]:
        check(f'{label}: {case}', thunk, no)
    for case, thunk in [
            ('not (E() != 1)', lambda: not (E() != 1)),
            ('E() in [1]', lambda: E() in [1]),
            ('1 in [E()]', lambda: 1 in [E()]),
            ('[E()] == [1]', lambda: [E()] == [1]),
            ('(E(),) == (1,)', lambda: (E(),) == (1,)),
            ]:
        check(f'{label}: {case}', thunk, yes)
    check(f'{label}: [E()].count(1)', lambda: [E()].count(1),
          outcome(lambda: 1 if answer else 0))
    check(f'{label}: if E() != 1', lambda: 'differ' if E() != 1 else 'same',
          outcome(lambda: 'same' if answer else 'differ'))


# ------------------------------------- an operand's own reflected __ne__

class OwnNe:
    def __eq__(self, other):
        return 'EQ'

    def __ne__(self, other):
        return 'NE'


for case, left in [('int', 1), ('float', 1.5), ('bool', True), ('list', [1]),
                   ('tuple', (1,)), ('str', 's'), ('dict', {}), ('complex', 1j),
                   ('None', None)]:
    check(f'{case} != OwnNe() is its __ne__', lambda: left != OwnNe(), 'NE')
    check(f'{case} == OwnNe() is its __eq__', lambda: left == OwnNe(), 'EQ')
check('int.__ne__ declines OwnNe', lambda: (1).__ne__(OwnNe()), NotImplemented)
check('float.__ne__ declines OwnNe', lambda: (1.5).__ne__(OwnNe()), NotImplemented)
check('int.__ne__ declines a complex', lambda: (1).__ne__(1j), NotImplemented)
check('1 != 1j', lambda: 1 != 1j, True)
check('1 != (1+0j)', lambda: 1 != (1 + 0j), False)
check('1.5 != 1.5', lambda: 1.5 != 1.5, False)
check('1 != True', lambda: 1 != True, False)


# --------------------------- a built-in's own != under a subclass's __eq__

D = datetime
BUILTINS = [
    ('list', list, [1], [2]),
    ('tuple', tuple, (1,), (2,)),
    ('dict', dict, {1: 2}, {1: 3}),
    ('set', set, {1}, {2}),
    ('frozenset', frozenset, {1}, {2}),
    ('bytes', bytes, b'a', b'b'),
    ('bytearray', bytearray, b'a', b'b'),
    ('complex', complex, 1j, 2j),
    ('int', int, 1, 2),
    ('float', float, 1.5, 2.5),
    ('str', str, 'a', 'b'),
    ('date', None, (D.date, (2020, 1, 1)), D.date(2020, 1, 2)),
    ('datetime', None, (D.datetime, (2020, 1, 1, 5)), D.datetime(2020, 1, 1, 6)),
    ('time', None, (D.time, (5,)), D.time(6)),
    ('timedelta', None, (D.timedelta, (1,)), D.timedelta(2)),
    ('deque', collections.deque, [1], collections.deque([2])),
    ('OrderedDict', collections.OrderedDict, {1: 2}, collections.OrderedDict({1: 3})),
    ('defaultdict', None, (collections.defaultdict, (None, {1: 2})),
     collections.defaultdict(None, {1: 3})),
    ('array', None, (array.array, ('i', [1])), array.array('i', [2])),
]

for label, answer in [('str', 'yes'), ('zero', 0), ('ambiguous', Ambiguous())]:
    for name, base, init, other in BUILTINS:
        if base is None:
            base, args = init
        else:
            args = (init,)
        made_by = {}

        class X(base):
            def __eq__(self, other, answer=answer):
                return answer
        made_by['class'] = X
        made_by['type()'] = type('X', (base,),
                                 {'__eq__': lambda self, other, answer=answer: answer})
        for how, X in made_by.items():
            tag = f'{label}: {name} subclass ({how})'
            check(f'{tag}: X != other', lambda: X(*args) != other, True)
            check(f'{tag}: other != X', lambda: other != X(*args), True)
            check(f'{tag}: X != X', lambda: X(*args) != X(*args), False)
            check(f'{tag}: X != base', lambda: X(*args) != base(*args), False)
            check(f'{tag}: X.__ne__(other)', lambda: X(*args).__ne__(other), True)
            check(f'{tag}: X == other', lambda: X(*args) == other, answer)

    # Counter's __ne__ is Python in CPython too: ``not self == other''.
    class C(collections.Counter):
        def __eq__(self, other, answer=answer):
            return answer
    check(f'{label}: Counter subclass negates its __eq__',
          lambda: C('a') != collections.Counter('b'), negated(answer))


class Ordered(collections.OrderedDict):
    def __eq__(self, other):
        return 'yes'


check('OrderedDict != is order-sensitive',
      lambda: collections.OrderedDict([(1, 1), (2, 2)]) != collections.OrderedDict([(2, 2), (1, 1)]),
      True)
check('an OrderedDict subclass keeps the order-sensitive !=',
      lambda: Ordered([(1, 1), (2, 2)]) != collections.OrderedDict([(2, 2), (1, 1)]),
      True)
check('dict != ignores order',
      lambda: {1: 1, 2: 2} != {2: 2, 1: 1}, False)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

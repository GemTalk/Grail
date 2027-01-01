"""A subclass whose operator answers NotImplemented, with an instance of the
built-in it derives from on the right.

CPython then asks the built-in's own operator, whose slot takes the two in
either order: ``Counter(a=2) | {'a': 1}`` is ``{'a': 1}``.  The + and * of a
sequence are no such slots, and stay refused.

Every check is compared with CPython's answer (EXPECTED, printed by
``python3 -I declined_operator_falls_to_the_builtin.py --emit``).
"""
import datetime
import operator
from collections import Counter, OrderedDict, defaultdict

r = {}


def check(name, f):
    try:
        value = f()
        if isinstance(value, (set, frozenset)):
            value = type(value).__name__, sorted(value)
        r[name] = repr(value)
    except Exception as e:
        r[name] = '%s: %s' % (type(e).__name__, e)


def declining(base, *names):
    return type('D' + base.__name__, (base,), {n: lambda self, other: NotImplemented for n in names})


OPERATORS = {'|': operator.or_, '&': operator.and_, '^': operator.xor, '-': operator.sub, '+': operator.add,
             '*': operator.mul, '/': operator.truediv, '%': operator.mod, '**': operator.pow}
NAMES = {'|': '__or__', '&': '__and__', '^': '__xor__', '-': '__sub__', '+': '__add__',
         '*': '__mul__', '/': '__truediv__', '%': '__mod__', '**': '__pow__'}

for base, ops, mine, theirs in [
    (dict, '|', {'a': 2, 'b': 3}, {'a': 1}),
    (set, '|&^-', {1, 2}, {2, 3}),
    (frozenset, '|&^-', {1, 2}, frozenset({2, 3})),
    (complex, '+-*/', 1, 2j),
    (int, '|&^-+*', 6, 3),
    (float, '-+*/', 6.0, 1.5),
    (str, '%', 'a%s', 'b'),
    (bytes, '%', b'a%s', b'b'),
    (list, '+', [1], [2]),
    (tuple, '+', (1,), (2,)),
    (str, '+', 'a', 'b'),
    (bytes, '+', b'a', b'b'),
    (bytearray, '+', b'a', bytearray(b'b')),
]:
    cls = declining(base, *(NAMES[op] for op in ops))
    for op in ops:
        label = '%s %s' % (base.__name__, op)
        check(label + ' base', lambda: OPERATORS[op](cls(mine), base(theirs)))
        check(label + ' itself', lambda: OPERATORS[op](cls(mine), cls(theirs)))
        check(label + ' from the left', lambda: OPERATORS[op](base(mine), cls(theirs)))
        check(label + ' object', lambda: OPERATORS[op](cls(mine), None))

Dstr = declining(str, '__mod__')
check("str.__rmod__ of a subclass", lambda: 'b'.__rmod__(Dstr('a%s')))
check("a subclass's __rmod__ of a subclass", lambda: Dstr('b').__rmod__(Dstr('a%s')))
check('str.__rmod__ of an int', lambda: 'b'.__rmod__(5))

check('Counter | dict', lambda: Counter(a=2, b=3) | {'a': 1})
check('dict | Counter', lambda: {'a': 1} | Counter(a=2, b=3))
check('Counter | its own', lambda: Counter(a=2, b=3) | Counter(a=5))
check('Counter | OrderedDict', lambda: Counter(a=2) | OrderedDict(a=1))
check('Counter | defaultdict', lambda: Counter(a=2) | defaultdict(int, a=1))
check('Counter & dict', lambda: Counter(a=2) & {'a': 1})
check('Counter + dict', lambda: Counter(a=2) + {'a': 1})
check('Counter - dict', lambda: Counter(a=2) - {'a': 1})
check('Counter | list', lambda: Counter(a=2) | [('a', 1)])
check('called directly', lambda: Counter(a=2).__or__({'a': 1}))


class Both(dict):
    def __or__(self, other):
        return NotImplemented

    def __ror__(self, other):
        return 'Both.__ror__'


check('both | dict', lambda: Both(a=1) | {'b': 2})
check('dict | both', lambda: {'b': 2} | Both(a=1))
check('both | both', lambda: Both(a=1) | Both(b=2))


class Between(dict):
    def __or__(self, other):
        return 'Between.__or__'


class Below(Between):
    def __or__(self, other):
        return NotImplemented


check('two levels | dict', lambda: Below(a=1) | {'b': 2})
check('two levels | the middle', lambda: Below(a=1) | Between(b=2))
D = declining(datetime.date, '__sub__')
check('date - date', lambda: D(2027, 1, 3) - datetime.date(2027, 1, 1))

EXPECTED = {
    'dict | base':
        "{'a': 1, 'b': 3}",
    'dict | itself':
        "TypeError: unsupported operand type(s) for |: 'Ddict' and 'Ddict'",
    'dict | from the left':
        "{'a': 1, 'b': 3}",
    'dict | object':
        "TypeError: unsupported operand type(s) for |: 'Ddict' and 'NoneType'",
    'set | base':
        "('set', [1, 2, 3])",
    'set | itself':
        "TypeError: unsupported operand type(s) for |: 'Dset' and 'Dset'",
    'set | from the left':
        "('set', [1, 2, 3])",
    'set | object':
        "TypeError: unsupported operand type(s) for |: 'Dset' and 'NoneType'",
    'set & base':
        "('set', [2])",
    'set & itself':
        "TypeError: unsupported operand type(s) for &: 'Dset' and 'Dset'",
    'set & from the left':
        "('set', [2])",
    'set & object':
        "TypeError: unsupported operand type(s) for &: 'Dset' and 'NoneType'",
    'set ^ base':
        "('set', [1, 3])",
    'set ^ itself':
        "TypeError: unsupported operand type(s) for ^: 'Dset' and 'Dset'",
    'set ^ from the left':
        "('set', [1, 3])",
    'set ^ object':
        "TypeError: unsupported operand type(s) for ^: 'Dset' and 'NoneType'",
    'set - base':
        "('set', [1])",
    'set - itself':
        "TypeError: unsupported operand type(s) for -: 'Dset' and 'Dset'",
    'set - from the left':
        "('set', [1])",
    'set - object':
        "TypeError: unsupported operand type(s) for -: 'Dset' and 'NoneType'",
    'frozenset | base':
        "('frozenset', [1, 2, 3])",
    'frozenset | itself':
        "TypeError: unsupported operand type(s) for |: 'Dfrozenset' and 'Dfrozenset'",
    'frozenset | from the left':
        "('frozenset', [1, 2, 3])",
    'frozenset | object':
        "TypeError: unsupported operand type(s) for |: 'Dfrozenset' and 'NoneType'",
    'frozenset & base':
        "('frozenset', [2])",
    'frozenset & itself':
        "TypeError: unsupported operand type(s) for &: 'Dfrozenset' and 'Dfrozenset'",
    'frozenset & from the left':
        "('frozenset', [2])",
    'frozenset & object':
        "TypeError: unsupported operand type(s) for &: 'Dfrozenset' and 'NoneType'",
    'frozenset ^ base':
        "('frozenset', [1, 3])",
    'frozenset ^ itself':
        "TypeError: unsupported operand type(s) for ^: 'Dfrozenset' and 'Dfrozenset'",
    'frozenset ^ from the left':
        "('frozenset', [1, 3])",
    'frozenset ^ object':
        "TypeError: unsupported operand type(s) for ^: 'Dfrozenset' and 'NoneType'",
    'frozenset - base':
        "('frozenset', [1])",
    'frozenset - itself':
        "TypeError: unsupported operand type(s) for -: 'Dfrozenset' and 'Dfrozenset'",
    'frozenset - from the left':
        "('frozenset', [1])",
    'frozenset - object':
        "TypeError: unsupported operand type(s) for -: 'Dfrozenset' and 'NoneType'",
    'complex + base':
        '(1+2j)',
    'complex + itself':
        "TypeError: unsupported operand type(s) for +: 'Dcomplex' and 'Dcomplex'",
    'complex + from the left':
        '(1+2j)',
    'complex + object':
        "TypeError: unsupported operand type(s) for +: 'Dcomplex' and 'NoneType'",
    'complex - base':
        '(1-2j)',
    'complex - itself':
        "TypeError: unsupported operand type(s) for -: 'Dcomplex' and 'Dcomplex'",
    'complex - from the left':
        '(1-2j)',
    'complex - object':
        "TypeError: unsupported operand type(s) for -: 'Dcomplex' and 'NoneType'",
    'complex * base':
        '2j',
    'complex * itself':
        "TypeError: unsupported operand type(s) for *: 'Dcomplex' and 'Dcomplex'",
    'complex * from the left':
        '2j',
    'complex * object':
        "TypeError: unsupported operand type(s) for *: 'Dcomplex' and 'NoneType'",
    'complex / base':
        '-0.5j',
    'complex / itself':
        "TypeError: unsupported operand type(s) for /: 'Dcomplex' and 'Dcomplex'",
    'complex / from the left':
        '-0.5j',
    'complex / object':
        "TypeError: unsupported operand type(s) for /: 'Dcomplex' and 'NoneType'",
    'int | base':
        '7',
    'int | itself':
        "TypeError: unsupported operand type(s) for |: 'Dint' and 'Dint'",
    'int | from the left':
        '7',
    'int | object':
        "TypeError: unsupported operand type(s) for |: 'Dint' and 'NoneType'",
    'int & base':
        '2',
    'int & itself':
        "TypeError: unsupported operand type(s) for &: 'Dint' and 'Dint'",
    'int & from the left':
        '2',
    'int & object':
        "TypeError: unsupported operand type(s) for &: 'Dint' and 'NoneType'",
    'int ^ base':
        '5',
    'int ^ itself':
        "TypeError: unsupported operand type(s) for ^: 'Dint' and 'Dint'",
    'int ^ from the left':
        '5',
    'int ^ object':
        "TypeError: unsupported operand type(s) for ^: 'Dint' and 'NoneType'",
    'int - base':
        '3',
    'int - itself':
        "TypeError: unsupported operand type(s) for -: 'Dint' and 'Dint'",
    'int - from the left':
        '3',
    'int - object':
        "TypeError: unsupported operand type(s) for -: 'Dint' and 'NoneType'",
    'int + base':
        '9',
    'int + itself':
        "TypeError: unsupported operand type(s) for +: 'Dint' and 'Dint'",
    'int + from the left':
        '9',
    'int + object':
        "TypeError: unsupported operand type(s) for +: 'Dint' and 'NoneType'",
    'int * base':
        '18',
    'int * itself':
        "TypeError: unsupported operand type(s) for *: 'Dint' and 'Dint'",
    'int * from the left':
        '18',
    'int * object':
        "TypeError: unsupported operand type(s) for *: 'Dint' and 'NoneType'",
    'float - base':
        '4.5',
    'float - itself':
        "TypeError: unsupported operand type(s) for -: 'Dfloat' and 'Dfloat'",
    'float - from the left':
        '4.5',
    'float - object':
        "TypeError: unsupported operand type(s) for -: 'Dfloat' and 'NoneType'",
    'float + base':
        '7.5',
    'float + itself':
        "TypeError: unsupported operand type(s) for +: 'Dfloat' and 'Dfloat'",
    'float + from the left':
        '7.5',
    'float + object':
        "TypeError: unsupported operand type(s) for +: 'Dfloat' and 'NoneType'",
    'float * base':
        '9.0',
    'float * itself':
        "TypeError: unsupported operand type(s) for *: 'Dfloat' and 'Dfloat'",
    'float * from the left':
        '9.0',
    'float * object':
        "TypeError: unsupported operand type(s) for *: 'Dfloat' and 'NoneType'",
    'float / base':
        '4.0',
    'float / itself':
        "TypeError: unsupported operand type(s) for /: 'Dfloat' and 'Dfloat'",
    'float / from the left':
        '4.0',
    'float / object':
        "TypeError: unsupported operand type(s) for /: 'Dfloat' and 'NoneType'",
    'str % base':
        "'ab'",
    'str % itself':
        "TypeError: unsupported operand type(s) for %: 'Dstr' and 'Dstr'",
    'str % from the left':
        "'ab'",
    'str % object':
        "TypeError: unsupported operand type(s) for %: 'Dstr' and 'NoneType'",
    'bytes % base':
        "b'ab'",
    'bytes % itself':
        "TypeError: unsupported operand type(s) for %: 'Dbytes' and 'Dbytes'",
    'bytes % from the left':
        "b'ab'",
    'bytes % object':
        "TypeError: unsupported operand type(s) for %: 'Dbytes' and 'NoneType'",
    'list + base':
        "TypeError: unsupported operand type(s) for +: 'Dlist' and 'list'",
    'list + itself':
        "TypeError: unsupported operand type(s) for +: 'Dlist' and 'Dlist'",
    'list + from the left':
        '[1, 2]',
    'list + object':
        "TypeError: unsupported operand type(s) for +: 'Dlist' and 'NoneType'",
    'tuple + base':
        "TypeError: unsupported operand type(s) for +: 'Dtuple' and 'tuple'",
    'tuple + itself':
        "TypeError: unsupported operand type(s) for +: 'Dtuple' and 'Dtuple'",
    'tuple + from the left':
        '(1, 2)',
    'tuple + object':
        "TypeError: unsupported operand type(s) for +: 'Dtuple' and 'NoneType'",
    'str + base':
        "TypeError: unsupported operand type(s) for +: 'Dstr' and 'str'",
    'str + itself':
        "TypeError: unsupported operand type(s) for +: 'Dstr' and 'Dstr'",
    'str + from the left':
        "'ab'",
    'str + object':
        "TypeError: unsupported operand type(s) for +: 'Dstr' and 'NoneType'",
    'bytes + base':
        "TypeError: unsupported operand type(s) for +: 'Dbytes' and 'bytes'",
    'bytes + itself':
        "TypeError: unsupported operand type(s) for +: 'Dbytes' and 'Dbytes'",
    'bytes + from the left':
        "b'ab'",
    'bytes + object':
        "TypeError: unsupported operand type(s) for +: 'Dbytes' and 'NoneType'",
    'bytearray + base':
        "TypeError: unsupported operand type(s) for +: 'Dbytearray' and 'bytearray'",
    'bytearray + itself':
        "TypeError: unsupported operand type(s) for +: 'Dbytearray' and 'Dbytearray'",
    'bytearray + from the left':
        "bytearray(b'ab')",
    'bytearray + object':
        "TypeError: unsupported operand type(s) for +: 'Dbytearray' and 'NoneType'",
    'str.__rmod__ of a subclass':
        "'ab'",
    "a subclass's __rmod__ of a subclass":
        "'ab'",
    'str.__rmod__ of an int':
        'NotImplemented',
    'Counter | dict':
        "{'a': 1, 'b': 3}",
    'dict | Counter':
        "{'a': 2, 'b': 3}",
    'Counter | its own':
        "Counter({'a': 5, 'b': 3})",
    'Counter | OrderedDict':
        "OrderedDict({'a': 1})",
    'Counter | defaultdict':
        "defaultdict(<class 'int'>, {'a': 1})",
    'Counter & dict':
        "TypeError: unsupported operand type(s) for &: 'Counter' and 'dict'",
    'Counter + dict':
        "TypeError: unsupported operand type(s) for +: 'Counter' and 'dict'",
    'Counter - dict':
        "TypeError: unsupported operand type(s) for -: 'Counter' and 'dict'",
    'Counter | list':
        "TypeError: unsupported operand type(s) for |: 'Counter' and 'list'",
    'called directly':
        'NotImplemented',
    'both | dict':
        "{'a': 1, 'b': 2}",
    'dict | both':
        "'Both.__ror__'",
    'both | both':
        "TypeError: unsupported operand type(s) for |: 'Both' and 'Both'",
    'two levels | dict':
        "{'a': 1, 'b': 2}",
    'two levels | the middle':
        "{'a': 1, 'b': 2}",
    'date - date':
        'datetime.timedelta(days=2)',
}


def mismatches():
    return [(k, EXPECTED.get(k), r.get(k)) for k in sorted({*EXPECTED, *r})
            if EXPECTED.get(k) != r.get(k)]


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

"""bool's methods inherited from int are int's, and take any int (#3543, #3125).

``bool.bit_length`` IS ``int.bit_length`` in CPython: bool inherits it.  Grail's
bool is Smalltalk's Boolean, which is no Integer and implements int's methods
itself, so a read off bool answered a handle of bool's own.  Its __qualname__
read 'bool.bit_length' (#3125), ``bool.bit_length(5)`` ran Boolean's code on 5
and ended the program on an error no except catches, and bool's slot wrappers
refused an int.  The other way round, ``int.__add__(True, 1)`` ran Integer's
code on a Boolean and ended the program too, and ``int.conjugate(True)``
answered True where CPython answers 1.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type and message."""
    try:
        return f()
    except Exception as e:
        return [type(e).__name__, str(e)]


def check(label, f):
    r[label] = outcome(f)


def each(owner, calls):
    """owner.name(*args) for each (name, args) of calls, as plain values."""
    out = []
    for name, args in calls:
        def call(name=name, args=args):
            v = getattr(owner, name)(*args)
            return [type(v).__name__, v]
        out.append(outcome(call))
    return out


INHERITED = ['bit_length', 'to_bytes', 'conjugate', 'as_integer_ratio',
             'is_integer', 'bit_count', '__add__', '__lt__', '__eq__',
             '__neg__', '__int__', '__index__', '__hash__', '__round__',
             '__getnewargs__', '__float__', '__bool__', '__format__']
OWN = ['__and__', '__or__', '__xor__', '__rand__', '__ror__', '__rxor__',
       '__invert__', '__repr__']


def int_calls(x):
    """Every inherited name with receiver x and arguments that suit it."""
    extra = {'__add__': (1,), '__lt__': (6,), '__eq__': (x,),
             '__format__': ('d',)}
    return [(n, (x,) + extra.get(n, ())) for n in INHERITED] + [
        ('__divmod__', (x, 2)), ('__pow__', (x, 2)), ('__truediv__', (x, 2)),
        ('__format__', (x, '')), ('__format__', (x, '>3'))]


def own_calls(x):
    """bool's own names with receiver x."""
    return [(n, (x,) if n in ('__invert__', '__repr__') else (x, 3))
            for n in OWN] + [('__and__', (x, True)), ('__or__', (x, True))]


check("bool's inherited int methods take an int", lambda:
      each(bool, int_calls(5)))
check("bool's inherited int methods take a bool", lambda:
      each(bool, int_calls(True)))
check("int's methods take a bool", lambda:
      each(int, int_calls(True) + int_calls(False)[:6]))
check("int's versions of bool's own methods take a bool", lambda:
      each(int, own_calls(True) + own_calls(False)[:3]))
check("bool's own methods refuse an int", lambda:
      each(bool, own_calls(5)))
check("bool's own methods take a bool", lambda:
      each(bool, [c for c in own_calls(True) if c[0] != '__invert__']))
check("bool's inherited methods are int's", lambda:
      [[getattr(bool, n).__qualname__, getattr(bool, n).__objclass__.__name__,
        repr(getattr(bool, n)), getattr(bool, n) == getattr(int, n),
        getattr(bool, n) is getattr(int, n)] for n in INHERITED])
check("bool's own methods are bool's", lambda:
      [[getattr(bool, n).__qualname__, getattr(bool, n).__objclass__.__name__,
        getattr(bool, n) == getattr(int, n)] for n in OWN])
check("a bool method reduces to its owner", lambda:
      [[f.__name__, c.__name__, n] for f, (c, n) in
       [getattr(bool, m).__reduce__() for m in ('__add__', 'bit_length', '__and__')]])
check("bool's data, class methods and object's names", lambda:
      [repr(bool.real), repr(bool.numerator), bool.from_bytes(b'\x01', 'big'),
       type(bool.from_bytes(b'\x01', 'big')).__name__,
       bool.__str__ is object.__str__, bool.__init__ is object.__init__,
       sorted(k for k in bool.__dict__ if k != '__doc__')])
check('bound methods of a bool are unchanged', lambda:
      [True.bit_length(), True.__add__(1), True + 1, True & True, False | 2,
       repr(True), format(True), format(True, 'd'), True.conjugate(),
       type(True.conjugate()).__name__, (5).bit_length()])


EXPECTED = {
    "bool's inherited int methods take an int": [['int', 3], ['bytes', b'\x05'], ['int', 5], ['tuple', (5, 1)], ['bool', True], ['int', 2], ['int', 6], ['bool', True], ['bool', True], ['int', -5], ['int', 5], ['int', 5], ['int', 5], ['int', 5], ['tuple', (5,)], ['float', 5.0], ['bool', True], ['str', '5'], ['tuple', (2, 1)], ['int', 25], ['float', 2.5], ['str', '5'], ['str', '  5']],
    "bool's inherited int methods take a bool": [['int', 1], ['bytes', b'\x01'], ['int', 1], ['tuple', (1, 1)], ['bool', True], ['int', 1], ['int', 2], ['bool', True], ['bool', True], ['int', -1], ['int', 1], ['int', 1], ['int', 1], ['int', 1], ['tuple', (1,)], ['float', 1.0], ['bool', True], ['str', '1'], ['tuple', (0, 1)], ['int', 1], ['float', 0.5], ['str', 'True'], ['str', '  1']],
    "int's methods take a bool": [['int', 1], ['bytes', b'\x01'], ['int', 1], ['tuple', (1, 1)], ['bool', True], ['int', 1], ['int', 2], ['bool', True], ['bool', True], ['int', -1], ['int', 1], ['int', 1], ['int', 1], ['int', 1], ['tuple', (1,)], ['float', 1.0], ['bool', True], ['str', '1'], ['tuple', (0, 1)], ['int', 1], ['float', 0.5], ['str', 'True'], ['str', '  1'], ['int', 0], ['bytes', b'\x00'], ['int', 0], ['tuple', (0, 1)], ['bool', True], ['int', 0]],
    "int's versions of bool's own methods take a bool": [['int', 1], ['int', 3], ['int', 2], ['int', 1], ['int', 3], ['int', 2], ['int', -2], ['str', '1'], ['int', 1], ['int', 1], ['int', 0], ['int', 3], ['int', 3]],
    "bool's own methods refuse an int": [['TypeError', "descriptor '__and__' requires a 'bool' object but received a 'int'"], ['TypeError', "descriptor '__or__' requires a 'bool' object but received a 'int'"], ['TypeError', "descriptor '__xor__' requires a 'bool' object but received a 'int'"], ['TypeError', "descriptor '__rand__' requires a 'bool' object but received a 'int'"], ['TypeError', "descriptor '__ror__' requires a 'bool' object but received a 'int'"], ['TypeError', "descriptor '__rxor__' requires a 'bool' object but received a 'int'"], ['TypeError', "descriptor '__invert__' requires a 'bool' object but received a 'int'"], ['TypeError', "descriptor '__repr__' requires a 'bool' object but received a 'int'"], ['TypeError', "descriptor '__and__' requires a 'bool' object but received a 'int'"], ['TypeError', "descriptor '__or__' requires a 'bool' object but received a 'int'"]],
    "bool's own methods take a bool": [['int', 1], ['int', 3], ['int', 2], ['int', 1], ['int', 3], ['int', 2], ['str', 'True'], ['bool', True], ['bool', True]],
    "bool's inherited methods are int's": [['int.bit_length', 'int', "<method 'bit_length' of 'int' objects>", True, True], ['int.to_bytes', 'int', "<method 'to_bytes' of 'int' objects>", True, True], ['int.conjugate', 'int', "<method 'conjugate' of 'int' objects>", True, True], ['int.as_integer_ratio', 'int', "<method 'as_integer_ratio' of 'int' objects>", True, True], ['int.is_integer', 'int', "<method 'is_integer' of 'int' objects>", True, True], ['int.bit_count', 'int', "<method 'bit_count' of 'int' objects>", True, True], ['int.__add__', 'int', "<slot wrapper '__add__' of 'int' objects>", True, True], ['int.__lt__', 'int', "<slot wrapper '__lt__' of 'int' objects>", True, True], ['int.__eq__', 'int', "<slot wrapper '__eq__' of 'int' objects>", True, True], ['int.__neg__', 'int', "<slot wrapper '__neg__' of 'int' objects>", True, True], ['int.__int__', 'int', "<slot wrapper '__int__' of 'int' objects>", True, True], ['int.__index__', 'int', "<slot wrapper '__index__' of 'int' objects>", True, True], ['int.__hash__', 'int', "<slot wrapper '__hash__' of 'int' objects>", True, True], ['int.__round__', 'int', "<method '__round__' of 'int' objects>", True, True], ['int.__getnewargs__', 'int', "<method '__getnewargs__' of 'int' objects>", True, True], ['int.__float__', 'int', "<slot wrapper '__float__' of 'int' objects>", True, True], ['int.__bool__', 'int', "<slot wrapper '__bool__' of 'int' objects>", True, True], ['int.__format__', 'int', "<method '__format__' of 'int' objects>", True, True]],
    "bool's own methods are bool's": [['bool.__and__', 'bool', False], ['bool.__or__', 'bool', False], ['bool.__xor__', 'bool', False], ['bool.__rand__', 'bool', False], ['bool.__ror__', 'bool', False], ['bool.__rxor__', 'bool', False], ['bool.__invert__', 'bool', False], ['bool.__repr__', 'bool', False]],
    'a bool method reduces to its owner': [['getattr', 'int', '__add__'], ['getattr', 'int', 'bit_length'], ['getattr', 'bool', '__and__']],
    "bool's data, class methods and object's names": ["<attribute 'real' of 'int' objects>", "<attribute 'numerator' of 'int' objects>", True, 'bool', True, True, ['__and__', '__invert__', '__new__', '__or__', '__rand__', '__repr__', '__ror__', '__rxor__', '__xor__']],
    'bound methods of a bool are unchanged': [1, 2, 2, True, 2, 'True', 'True', '1', 1, 'int', 3],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)

"""The truth of a built-in value, and of a subclass that redefines it.

Grail answers ``bool(x)``, ``if x:`` and ``not x`` for an exact int, float,
str, list, tuple, dict or bytes straight from the value, without asking the
class for __bool__ and __len__: Python cannot give those types either method.
These checks pin what that must keep: every built-in's empty and non-empty
values, the float edge cases, the operand that ``and`` / ``or`` answer, loops
that run until a container is empty, and a subclass's own __bool__ or __len__,
which must still decide.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

_VALUES = [0, 1, -1, 2 ** 70, -(2 ** 70), 0.0, -0.0, 1.5, float('nan'),
           float('inf'), float('-inf'), '', 'a', ' ', '\x00', 'caf\u00e9',
           '\u4e2d', '\U0001f600', [], [0], [[]], (), (0,), ((),), {}, {0: 0},
           b'', b'\x00', bytearray(), bytearray(b'x'), set(), {0}, frozenset(),
           frozenset({0}), range(0), range(1), 0j, 1j, None, True, False]


def check_builtin_values():
    out = []
    for v in _VALUES:
        out.append([bool(v), not v, 't' if v else 'f'])
    return out


def check_and_or_answer_operands():
    pairs = [([], 'x'), ('a', 0), ({}, ()), (0.0, 5), ('', []), ([1], ''),
             ((), {}), (b'', b'y'), (2 ** 70, 0), (0, -0.0)]
    out = []
    for a, b in pairs:
        out.append([repr(a or b), repr(a and b)])
    return out


def check_loops_until_empty():
    q = [1, 2, 3]
    pops = 0
    while q:
        q.pop()
        pops += 1
    s = 'abcd'
    cuts = 0
    while s:
        s = s[1:]
        cuts += 1
    d = {1: 1, 2: 2}
    items = 0
    while d:
        d.popitem()
        items += 1
    n = 5
    steps = 0
    while n:
        n -= 1
        steps += 1
    x = 1.0
    halvings = 0
    while x and halvings < 2000:
        x /= 2
        halvings += 1
    return [pops, cuts, items, steps, halvings]


class _NoLenList(list):
    def __len__(self):
        return 0


class _FalseStr(str):
    def __bool__(self):
        return False


class _FalseInt(int):
    def __bool__(self):
        return False


class _TrueZeroFloat(float):
    def __bool__(self):
        return True


class _EmptyDict(dict):
    def __len__(self):
        return 0


class _FalseTuple(tuple):
    def __bool__(self):
        return False


class _OneBytes(bytes):
    def __len__(self):
        return 1


class _PlainList(list):
    pass


class _PlainStr(str):
    pass


def check_subclass_overrides_decide():
    values = [_NoLenList([1, 2]), _FalseStr('text'), _FalseInt(7),
              _TrueZeroFloat(0.0), _EmptyDict({1: 2}), _FalseTuple((1,)),
              _OneBytes(b''), _PlainList(), _PlainList([0]), _PlainStr(''),
              _PlainStr('x')]
    return [[type(v).__name__, bool(v), not v, 't' if v else 'f'] for v in values]


def check_bad_answers_raise():
    class BoolIsInt:
        def __bool__(self):
            return 1

    class LenIsNegative:
        def __len__(self):
            return -1

    class LenIsStr:
        def __len__(self):
            return 'x'

    out = []
    for cls in (BoolIsInt, LenIsNegative, LenIsStr):
        try:
            out.append(bool(cls()))
        except (TypeError, ValueError) as e:
            out.append('%s: %s' % (type(e).__name__, e))
    return out


class _Index:
    def __index__(self):
        return 3


def check_len_and_bool_read_len_alike():
    # bool(x) reads __len__ through the slot len(x) uses, so the two agree:
    # an index counts (a bool, an __index__ object), anything else is the
    # TypeError, a negative one the ValueError, a huge one the OverflowError.
    import operator
    out = []
    for answer in ('x', 2.0, None, -1, 1 << 63, -(1 << 70), True, False,
                   _Index(), 0, 4):
        class Sized:
            def __len__(self, _answer=answer):
                return _answer
        row = []
        for f in (len, bool, operator.length_hint):
            try:
                row.append(f(Sized()))
            except (TypeError, ValueError, OverflowError) as e:
                row.append('%s: %s' % (type(e).__name__, e))
        out.append(row)
    return out


def check_types_are_true():
    return [bool(t) for t in (int, float, str, list, tuple, dict, bytes, bool, type(None))]


def _results():
    checks = {
        'builtin_values': check_builtin_values,
        'and_or_answer_operands': check_and_or_answer_operands,
        'loops_until_empty': check_loops_until_empty,
        'subclass_overrides_decide': check_subclass_overrides_decide,
        'bad_answers_raise': check_bad_answers_raise,
        'len_and_bool_read_len_alike': check_len_and_bool_read_len_alike,
        'types_are_true': check_types_are_true,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'builtin_values': [[False, True, 'f'], [True, False, 't'], [True, False, 't'], [True, False, 't'], [True, False, 't'], [False, True, 'f'], [False, True, 'f'], [True, False, 't'], [True, False, 't'], [True, False, 't'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [True, False, 't'], [True, False, 't'], [True, False, 't'], [True, False, 't'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [False, True, 'f'], [True, False, 't'], [False, True, 'f']],
    'and_or_answer_operands': [["'x'", '[]'], ["'a'", '0'], ['()', '{}'], ['5', '0.0'], ['[]', "''"], ['[1]', "''"], ['{}', '()'], ["b'y'", "b''"], ['1180591620717411303424', '0'], ['-0.0', '0']],
    'loops_until_empty': [3, 4, 2, 5, 1075],
    'subclass_overrides_decide': [['_NoLenList', False, True, 'f'], ['_FalseStr', False, True, 'f'], ['_FalseInt', False, True, 'f'], ['_TrueZeroFloat', True, False, 't'], ['_EmptyDict', False, True, 'f'], ['_FalseTuple', False, True, 'f'], ['_OneBytes', True, False, 't'], ['_PlainList', False, True, 'f'], ['_PlainList', True, False, 't'], ['_PlainStr', False, True, 'f'], ['_PlainStr', True, False, 't']],
    'bad_answers_raise': ['TypeError: __bool__ should return bool, returned int', 'ValueError: __len__() should return >= 0', "TypeError: 'str' object cannot be interpreted as an integer"],
    'len_and_bool_read_len_alike': [["TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'str' object cannot be interpreted as an integer", 0], ["TypeError: 'float' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", 0], ["TypeError: 'NoneType' object cannot be interpreted as an integer", "TypeError: 'NoneType' object cannot be interpreted as an integer", 0], ['ValueError: __len__() should return >= 0', 'ValueError: __len__() should return >= 0', 'ValueError: __len__() should return >= 0'], ["OverflowError: cannot fit 'int' into an index-sized integer", "OverflowError: cannot fit 'int' into an index-sized integer", "OverflowError: cannot fit 'int' into an index-sized integer"], ['ValueError: __len__() should return >= 0', 'ValueError: __len__() should return >= 0', 'ValueError: __len__() should return >= 0'], [1, True, 1], [0, False, 0], [3, True, 3], [0, False, 0], [4, True, 4]],
    'types_are_true': [True, True, True, True, True, True, True, True, True],
}

_OUT = _results()

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _OUT.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _OUT.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

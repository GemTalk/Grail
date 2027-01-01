"""An instance of an int, float or str subclass keeps its number or text apart
from a Python attribute named ``value`` (#3943).

Every expected answer is CPython 3.14's.
"""
import copy
import enum
import http
import pickle

r = {}


def outcome(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__


class I(int):
    def __init__(self, v):
        self.value = v * 2


class F(float):
    def __init__(self, v):
        self.value = 'set'


class S(str):
    def __init__(self, v):
        self.value = [v]


class PlainI(int):
    pass


class PlainF(float):
    pass


class PlainS(str):
    pass


class Slotted(float):
    __slots__ = ('value',)


class WithProperty(int):
    @property
    def value(self):
        return 'property %d' % self


class WithClassAttribute(str):
    value = 'from the class'


i = I(3)
r['int: number'] = (int(i), i + 1, 1 + i, i == 3, hash(i) == hash(3), repr(i), str(i))
r['int: attribute'] = (i.value, vars(i))
r['int: format and index'] = ('%d' % i, format(i, '03d'), [0, 1, 2, 3][i], bin(i))
f = F(1.5)
r['float: number'] = (float(f), f + 1, f * 2, f == 1.5, repr(f), format(f, '.2f'))
r['float: attribute'] = (f.value, vars(f))
s = S('abc')
r['str: text'] = (str(s), s + 'd', s == 'abc', len(s), s.upper(), s[1], repr(s), '%s' % s, ''.join([s, s]))
r['str: attribute'] = (s.value, vars(s))

for name, obj in (('int', PlainI(5)), ('float', PlainF(2.5)), ('str', PlainS('xy'))):
    before = (hasattr(obj, 'value'), outcome(getattr, obj, 'value'), vars(obj))
    obj.value = 'mine'
    after = (obj.value, repr(obj), vars(obj))
    del obj.value
    r[name + ': set and deleted'] = (before, after, hasattr(obj, 'value'), repr(obj), vars(obj))
    r[name + ': delete again'] = outcome(delattr, obj, 'value')

p = PlainI(7)
p.value = None
r['None as the attribute'] = (p.value, int(p), vars(p))
sl = Slotted(9.5)
r['slot named value'] = (outcome(getattr, sl, 'value'), float(sl))
sl.value = 1
r['slot named value, set'] = (sl.value, float(sl))
r['property named value'] = (WithProperty(4).value, int(WithProperty(4)))
r['class attribute named value'] = (WithClassAttribute('t').value, str(WithClassAttribute('t')))

for name, obj in (('int', i), ('float', f), ('str', s)):
    for how, copied in (('copy', copy.copy(obj)), ('deepcopy', copy.deepcopy(obj))):
        r['%s: %s' % (name, how)] = (repr(copied), copied.value, type(copied) is type(obj), vars(copied))
    for protocol in (0, 2, 5):
        copied = pickle.loads(pickle.dumps(obj, protocol))
        r['%s: pickle %d' % (name, protocol)] = (repr(copied), copied.value, vars(copied))
    r[name + ': state'] = obj.__getstate__()


class PlainB(bytes):
    pass


class NoDict(str):
    __slots__ = ()


r['vars of a plain value'] = [outcome(vars, x) for x in (1, 1.5, 'a', b'a', None, True, NoDict('a'))]
b = PlainB(b'xy')
b.value = 1
r['vars of a bytes subclass'] = (vars(b), bytes(b))
vars(b)['other'] = 2
r['vars is the __dict__'] = (b.other, vars(b) == b.__dict__)

class N(enum.IntEnum):
    A = 1
    B = 2


class Perm(enum.IntFlag):
    R = 4
    W = 2


class Word(enum.StrEnum):
    HI = 'hi'


r['IntEnum'] = (N.A.value, N.A + 1, repr(N(2)), int(N.B), N.B == 2, N.B.numerator)
r['IntFlag'] = ((Perm.R | Perm.W).value, int(Perm.R | Perm.W),
                 repr(Perm.R | PlainI(2)), repr(Perm.R | I(2)), repr(1 | Perm.R))
r['StrEnum'] = (Word.HI.value, Word.HI + '!', len(Word.HI))
r['HTTPStatus'] = (http.HTTPStatus.OK.value, http.HTTPStatus.OK + 1, http.HTTPStatus.OK.phrase)
r['encoding argument'] = 'a'.encode(S('utf-8'))

EXPECTED = {
    'int: number':
        (3, 4, 4, True, True, '3', '3'),
    'int: attribute':
        (6, {'value': 6}),
    'int: format and index':
        ('3', '003', 3, '0b11'),
    'float: number':
        (1.5, 2.5, 3.0, True, '1.5', '1.50'),
    'float: attribute':
        ('set', {'value': 'set'}),
    'str: text':
        ('abc', 'abcd', True, 3, 'ABC', 'b', "'abc'", 'abc', 'abcabc'),
    'str: attribute':
        (['abc'], {'value': ['abc']}),
    'int: set and deleted':
        ((False, 'AttributeError', {}), ('mine', '5', {}), False, '5', {}),
    'int: delete again':
        'AttributeError',
    'float: set and deleted':
        ((False, 'AttributeError', {}), ('mine', '2.5', {}), False, '2.5', {}),
    'float: delete again':
        'AttributeError',
    'str: set and deleted':
        ((False, 'AttributeError', {}), ('mine', "'xy'", {}), False, "'xy'", {}),
    'str: delete again':
        'AttributeError',
    'None as the attribute':
        (None, 7, {'value': None}),
    'slot named value':
        ('AttributeError', 9.5),
    'slot named value, set':
        (1, 9.5),
    'property named value':
        ('property 4', 4),
    'class attribute named value':
        ('from the class', 't'),
    'int: copy':
        ('3', 6, True, {'value': 6}),
    'int: deepcopy':
        ('3', 6, True, {'value': 6}),
    'int: pickle 0':
        ('3', 6, {'value': 6}),
    'int: pickle 2':
        ('3', 6, {'value': 6}),
    'int: pickle 5':
        ('3', 6, {'value': 6}),
    'int: state':
        {'value': 6},
    'float: copy':
        ('1.5', 'set', True, {'value': 'set'}),
    'float: deepcopy':
        ('1.5', 'set', True, {'value': 'set'}),
    'float: pickle 0':
        ('1.5', 'set', {'value': 'set'}),
    'float: pickle 2':
        ('1.5', 'set', {'value': 'set'}),
    'float: pickle 5':
        ('1.5', 'set', {'value': 'set'}),
    'float: state':
        {'value': 'set'},
    'str: copy':
        ("'abc'", ['abc'], True, {'value': ['abc']}),
    'str: deepcopy':
        ("'abc'", ['abc'], True, {'value': ['abc']}),
    'str: pickle 0':
        ("'abc'", ['abc'], {'value': ['abc']}),
    'str: pickle 2':
        ("'abc'", ['abc'], {'value': ['abc']}),
    'str: pickle 5':
        ("'abc'", ['abc'], {'value': ['abc']}),
    'str: state':
        {'value': ['abc']},
    'vars of a plain value':
        ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'TypeError', 'TypeError', 'TypeError'],
    'vars of a bytes subclass':
        ({'value': 1, 'other': 2}, b'xy'),
    'vars is the __dict__':
        (2, True),
    'IntEnum':
        (1, 2, '<N.B: 2>', 2, True, 2),
    'IntFlag':
        (6, 6, '<Perm.R|W: 6>', '<Perm.R|W: 6>', '<Perm.R|1: 5>'),
    'StrEnum':
        ('hi', 'hi!', 2),
    'HTTPStatus':
        (200, 201, 'OK'),
    'encoding argument':
        b'a',
}


def mismatches():
    return ['%s: %r, CPython %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


if __name__ == '__main__':
    for k in sorted(set(r) | set(EXPECTED)):
        print('OK  ' if r.get(k) == EXPECTED.get(k) else 'FAIL', k)
    for line in mismatches():
        print(line)

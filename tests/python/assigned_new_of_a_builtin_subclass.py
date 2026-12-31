"""Calling a class whose ``__new__`` was assigned rather than defined (#3763).

CPython calls whatever ``__new__`` the class has, however it got there:
``def __new__`` in the body, ``__new__ = f`` in the body, or ``C.__new__ = f``
afterwards.  For a direct subclass of str, bytes, bytearray, tuple or dict,
Grail called the built-in's own ``__new__`` instead of an assigned one.

Expected values are CPython 3.14's.
"""


def outcome(function):
    try:
        return function()
    except Exception as error:
        return '%s: %s' % (type(error).__name__, error)


def make_tuple(cls, *args):
    return tuple.__new__(cls, args)


class BodyTuple(tuple):
    __new__ = make_tuple


class BodyTupleChild(BodyTuple):
    pass


class LaterTuple(tuple):
    pass


class LaterTupleChild(LaterTuple):
    pass


before = LaterTuple('ab')
LaterTuple.__new__ = make_tuple


class StaticTuple(tuple):
    __new__ = staticmethod(make_tuple)


class InitTuple(tuple):
    __new__ = make_tuple

    def __init__(self, *args):
        self.seen = args


class KeywordTuple(tuple):
    __new__ = lambda cls, *args, **kwargs: tuple.__new__(cls, sorted(kwargs))


class Str(str):
    __new__ = lambda cls, *args: str.__new__(cls, '<%s>' % (args,))


class LaterStr(str):
    pass


LaterStr.__new__ = lambda cls, value: str.__new__(cls, value * 2)


class Bytes(bytes):
    __new__ = lambda cls, *args: bytes.__new__(cls, args)


class ByteArray(bytearray):
    __new__ = lambda cls, *args: bytearray.__new__(cls)

    def __init__(self, *args):
        self.extend(args)


class Dict(dict):
    def __init__(self, *args):
        self['init'] = args


def make_dict(cls, *args):
    made = dict.__new__(cls)
    made['new'] = args
    return made


Dict.__new__ = make_dict


class PlainDict(dict):
    __new__ = make_dict


class NotAnInstance(tuple):
    __new__ = lambda cls, *args: 'something else'

    def __init__(self, *args):
        raise AssertionError('__init__ ran')


class ReadInTheBody(tuple):
    __new__ = make_tuple
    alias = __new__
    first = __new__ = make_tuple


class Int(int):
    __new__ = lambda cls, *args: int.__new__(cls, 7)


class List(list):
    __new__ = lambda cls, *args: list.__new__(cls)


class CallsSuper(tuple):
    __new__ = lambda cls, *args: super(CallsSuper, cls).__new__(cls, args)


class Restored(tuple):
    __new__ = make_tuple


Restored.__new__ = tuple.__new__


class Deleted(tuple):
    pass


Deleted.__new__ = make_tuple
del Deleted.__new__


RESULTS = {}


def check(name, function):
    RESULTS[name] = outcome(function)


check('tuple, in the body', lambda: BodyTuple(1, 2))
check('tuple, in the body, type', lambda: type(BodyTuple(1, 2)) is BodyTuple)
check('tuple, in the body, inherited', lambda: BodyTupleChild(3))
check('tuple, before it is assigned', lambda: before)
check('tuple, assigned later', lambda: LaterTuple(1, 2))
check('tuple, assigned later, no arguments', lambda: LaterTuple())
check('tuple, assigned later, inherited', lambda: LaterTupleChild(4, 5))
check('tuple, staticmethod', lambda: StaticTuple(6, 7))
check('tuple, then __init__', lambda: InitTuple(8, 9).seen)
check('tuple, keywords', lambda: KeywordTuple(b=1, a=2))
check('str, in the body', lambda: str(Str(1, 2)))
check('str, assigned later', lambda: str(LaterStr('ab')))
check('str, wrong number of arguments', lambda: outcome(LaterStr).split(':')[0])
check('bytes, in the body', lambda: bytes(Bytes(65, 66)))
check('bytearray, then __init__', lambda: bytes(ByteArray(65, 66)))
check('dict, then __init__', lambda: sorted(Dict(1).items()))
check('dict, then dict.__init__', lambda: sorted(PlainDict({'a': 1}).items(), key=str))
check('read in the body', lambda: (ReadInTheBody.alias is make_tuple,
                                   ReadInTheBody.first is make_tuple, ReadInTheBody(1, 2)))
check('read off the class', lambda: (BodyTuple.__new__ is make_tuple, '__new__' in BodyTuple.__dict__,
                                     BodyTupleChild.__new__ is make_tuple,
                                     '__new__' in BodyTupleChild.__dict__))
check('called through the class', lambda: BodyTuple.__new__(BodyTupleChild, 1, 2))
check('int, in the body', lambda: (Int(3) + 0, type(Int(3)) is Int))
check('list, in the body', lambda: list(List('ab')))
check('super', lambda: CallsSuper(1, 2))
check('not an instance', lambda: NotAnInstance(1))
check('the built-in one assigned back', lambda: Restored('ab'))
check('deleted again', lambda: Deleted('ab'))

EXPECTED = {
    'tuple, in the body':
        (1, 2),
    'tuple, in the body, type':
        True,
    'tuple, in the body, inherited':
        (3,),
    'tuple, before it is assigned':
        ('a', 'b'),
    'tuple, assigned later':
        (1, 2),
    'tuple, assigned later, no arguments':
        (),
    'tuple, assigned later, inherited':
        (4, 5),
    'tuple, staticmethod':
        (6, 7),
    'tuple, then __init__':
        (8, 9),
    'tuple, keywords':
        ('a', 'b'),
    'str, in the body':
        '<(1, 2)>',
    'str, assigned later':
        'abab',
    'str, wrong number of arguments':
        'TypeError',
    'bytes, in the body':
        b'AB',
    'bytearray, then __init__':
        b'AB',
    'dict, then __init__':
        [('init', (1,)), ('new', (1,))],
    'dict, then dict.__init__':
        [('a', 1), ('new', ({'a': 1},))],
    'read in the body':
        (True, True, (1, 2)),
    'read off the class':
        (True, True, True, False),
    'called through the class':
        (1, 2),
    'int, in the body':
        (7, True),
    'list, in the body':
        ['a', 'b'],
    'super':
        (1, 2),
    'not an instance':
        'something else',
    'the built-in one assigned back':
        ('a', 'b'),
    'deleted again':
        ('a', 'b'),
}


def mismatches():
    return ['%s: got %r, not %r' % (key, RESULTS.get(key), value)
            for key, value in EXPECTED.items() if RESULTS.get(key) != value]


if __name__ == '__main__':
    for key in EXPECTED:
        print('OK  ' if RESULTS.get(key) == EXPECTED[key] else 'FAIL', key)

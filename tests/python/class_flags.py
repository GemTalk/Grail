"""type.__flags__ (#3755): the bits that say something about a class, and
ABCMeta's refusal of a class that is both a sequence and a mapping."""
import abc
import collections.abc
import enum
import inspect
import types

SEQUENCE = 1 << 5
MAPPING = 1 << 6
IMMUTABLE = 1 << 8
HEAP = 1 << 9
BASE = 1 << 10
READY = 1 << 12
ABSTRACT = 1 << 20
MATCH_SELF = 1 << 22
LONG, LIST, TUPLE, BYTES, STR, DICT, EXC, TYPE = (1 << n for n in range(24, 32))
NAMES = {
    SEQUENCE: 'sequence', MAPPING: 'mapping', IMMUTABLE: 'immutable', HEAP: 'heap',
    BASE: 'base', READY: 'ready', ABSTRACT: 'abstract', MATCH_SELF: 'match-self',
    LONG: 'int', LIST: 'list', TUPLE: 'tuple', BYTES: 'bytes', STR: 'str',
    DICT: 'dict', EXC: 'exception', TYPE: 'type'}


def bits(cls):
    """The names of the bits above that cls has."""
    flags = cls.__flags__
    return ' '.join(name for bit, name in NAMES.items() if flags & bit)


def outcome(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


class Plain:
    pass


class Slotted:
    __slots__ = ()


class IntSub(int):
    pass


class ListSub(list):
    pass


class DictSub(dict):
    pass


class Error(Exception):
    pass


class Meta(type):
    pass


class Colour(enum.Enum):
    RED = 1


class Abstract(abc.ABC):
    @abc.abstractmethod
    def f(self):
        pass


class Concrete(Abstract):
    def f(self):
        pass


class Seq(collections.abc.Sequence):
    def __getitem__(self, i):
        raise IndexError

    def __len__(self):
        return 0


class Registered:
    pass


collections.abc.Mapping.register(Registered)


class Named:
    __flags__ = 'mine'


def both():
    class Both(collections.abc.Collection):
        __abc_tpflags__ = (collections.abc.Sequence.__flags__
                           | collections.abc.Mapping.__flags__)


r = {}
for cls in (object, int, bool, float, complex, str, bytes, bytearray, list, tuple,
            dict, set, frozenset, range, memoryview, slice, type, type(None),
            types.MappingProxyType, types.FunctionType, types.MethodType,
            types.BuiltinFunctionType, types.GetSetDescriptorType, property, BaseException,
            ValueError, Plain, Slotted, IntSub, ListSub, DictSub, Error, Meta,
            Colour, Abstract, Concrete, Seq, Registered):
    r[cls.__name__] = bits(cls)
r['both'] = outcome(both)
r['an_instance_has_none'] = outcome(lambda: Plain().__flags__)
r['getattr'] = getattr(Plain, '__fla' + 'gs__') == Plain.__flags__
r['hasattr'] = hasattr(Plain, '__flags__')
r['a_class_body_name_is_the_instances'] = (
    bits(Named), Named().__flags__, Named.__dict__['__flags__'])
r['read_only'] = outcome(lambda: setattr(Plain, '__flags__', 1))
r['no_delete'] = outcome(lambda: delattr(Plain, '__flags__'))
r['dir_of_type'] = '__flags__' in dir(type), '__flags__' in dir(Plain)
r['isabstract'] = [inspect.isabstract(c) for c in (Abstract, Concrete, Seq, int)]

EXPECTED = {
    'object': 'immutable base ready',
    'int': 'immutable base ready match-self int',
    'bool': 'immutable ready match-self int',
    'float': 'immutable base ready match-self',
    'complex': 'immutable base ready',
    'str': 'immutable base ready match-self str',
    'bytes': 'immutable base ready match-self bytes',
    'bytearray': 'immutable base ready match-self',
    'list': 'sequence immutable base ready match-self list',
    'tuple': 'sequence immutable base ready match-self tuple',
    'dict': 'mapping immutable base ready match-self dict',
    'set': 'immutable base ready match-self',
    'frozenset': 'immutable base ready match-self',
    'range': 'sequence immutable ready',
    'memoryview': 'sequence immutable ready',
    'slice': 'immutable ready',
    'type': 'immutable base ready type',
    'NoneType': 'immutable ready',
    'mappingproxy': 'mapping immutable ready',
    'function': 'immutable ready',
    'method': 'immutable ready',
    'builtin_function_or_method': 'immutable ready',
    'getset_descriptor': 'immutable ready',
    'property': 'immutable base ready',
    'BaseException': 'immutable base ready exception',
    'ValueError': 'immutable base ready exception',
    'Plain': 'heap base ready',
    'Slotted': 'heap base ready',
    'IntSub': 'heap base ready match-self int',
    'ListSub': 'sequence heap base ready match-self list',
    'DictSub': 'mapping heap base ready match-self dict',
    'Error': 'heap base ready exception',
    'Meta': 'heap base ready type',
    'Colour': 'heap base ready',
    'Abstract': 'heap base ready abstract',
    'Concrete': 'heap base ready',
    'Seq': 'sequence heap base ready',
    'Registered': 'mapping heap base ready',
    'both': 'TypeError: __abc_tpflags__ cannot be both Py_TPFLAGS_SEQUENCE and Py_TPFLAGS_MAPPING',
    'an_instance_has_none': "AttributeError: 'Plain' object has no attribute '__flags__'",
    'getattr': True,
    'hasattr': True,
    'a_class_body_name_is_the_instances': ('heap base ready', 'mine', 'mine'),
    'read_only': 'AttributeError: readonly attribute',
    'no_delete': 'AttributeError: readonly attribute',
    'dir_of_type': (True, False),
    'isabstract': [True, False, False, False],
}

RESULTS = r


def mismatches():
    return ['%s: %r, not %r' % (k, r.get(k), v) for k, v in EXPECTED.items() if r.get(k) != v]


def main():
    bad = {m.partition(':')[0] for m in mismatches()}
    for k in EXPECTED:
        print(('FAIL  ' if k in bad else 'OK    ') + k + ' -> ' + repr(r.get(k)))
    print(len(EXPECTED), 'checks,', len(bad), 'disagreeing, keys match:', set(r) == set(EXPECTED))


if __name__ == '__main__':
    main()

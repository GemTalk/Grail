"""A builtin type's method refuses a class as its first argument (#3292).

``list.append(C, 1)`` is CPython's TypeError ``descriptor 'append' for
'list' objects doesn't apply to a 'type' object``.  Grail refused an instance
of the wrong type, but a class got past the check and ran list's method on
the class itself, which died on its first instance-only send with a
MessageNotUnderstood that no ``except`` could catch.

A class is still a fine receiver wherever it is an instance of the type in
Python's sense: object's and type's methods, a metaclass's own method on its
class, EnumType's and ABCMeta's, a builtin's __new__, whose first argument
is the class to make (abc's abstractstaticmethod reaches staticmethod.__new__
that way), and the other dunders about the class itself: ``set[int]`` runs
set's __class_getitem__ on set.  Those checks come second, with
classmethods, staticmethods and a plain function in a class body, which take
a class without being asked to check it.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import abc
import collections
import enum
import sys
import types


class C:
    pass


class L(list):
    pass


class Thing:
    pass


class M(type):
    def f(cls):
        return 'M.f ' + cls.__name__


class D(metaclass=M):
    pass


class Color(enum.Enum):
    RED = 1
    GREEN = 2


class A(abc.ABC):
    pass


class B:
    pass


class SetSub(set):
    pass


class SM(staticmethod):
    pass



class DictSub(dict):
    pass


def _refusal(fn):
    try:
        fn()
    except TypeError as e:
        return str(e)
    return 'no error'


# A builtin type's method with a class as its first argument.
REFUSALS = {
    'list_append_a_class': lambda: list.append(C, 1),
    'list_append_a_builtin_class': lambda: list.append(str, 1),
    'list_pop': lambda: list.pop(C),
    'list_sort': lambda: list.sort(C),
    'list_sort_with_a_keyword': lambda: list.sort(C, key=None),
    'list_copy_of_list_itself': lambda: list.copy(list),
    'list_len_slot_wrapper': lambda: list.__len__(C),
    'dict_clear': lambda: dict.clear(C),
    'dict_get': lambda: dict.get(C, 1),
    'dict_keys_of_dict_itself': lambda: dict.keys(dict),
    'set_add': lambda: set.add(C, 1),
    'str_upper': lambda: str.upper(C),
    'str_join_of_str_itself': lambda: str.join(str, []),
    'int_bit_length': lambda: int.bit_length(C),
    'float_hex_of_float_itself': lambda: float.hex(float),
    'bytes_hex': lambda: bytes.hex(C),
    'tuple_count': lambda: tuple.count(C, 1),
    'base_exception_with_traceback': lambda: BaseException.with_traceback(C, None),
}


def _caught_by_except_exception():
    try:
        list.append(C, 1)
    except Exception as e:
        return type(e).__name__
    return 'no error'


def _instance_and_subclass_instance():
    a = []
    list.append(a, 1)
    s = L()
    list.append(s, 2)
    return [a, list(s)]


def _wrong_instances_still_refused():
    return [_refusal(lambda: list.append(3, 1)),
            _refusal(lambda: list.sort(Thing()))]


# A class as the receiver where CPython takes it.
ACCEPTED = {
    'object_str': lambda: object.__str__(C).startswith("<class '"),
    'object_format': lambda: object.__format__(C, '') == str(C),
    'object_hash': lambda: object.__hash__(C) == hash(C),
    'object_eq': lambda: object.__eq__(C, C),
    'object_ne': lambda: object.__ne__(C, int),
    'object_getattribute': lambda: object.__getattribute__(C, '__name__'),
    'object_dir': lambda: '__module__' in object.__dir__(C),
    'object_sizeof': lambda: type(object.__sizeof__(C)).__name__,
    'object_subclasshook': lambda: object.__subclasshook__(C),
    'object_new': lambda: type(object.__new__(C)).__name__,
    'type_repr': lambda: type.__repr__(C).startswith("<class '"),
    'type_mro': lambda: [k.__name__ for k in type.mro(C)],
    'type_subclasses': lambda: type.__subclasses__(C),
    'type_instancecheck': lambda: type.__instancecheck__(C, C()),
    'type_subclasscheck': lambda: type.__subclasscheck__(C, C),
    'type_or': lambda: repr(type.__or__(C, int)).endswith('int'),
    'type_call': lambda: type(type.__call__(C)).__name__,
    'type_dir': lambda: '__module__' in type.__dir__(C),
    'type_getattribute': lambda: type.__getattribute__(C, '__name__'),
    'type_prepare': lambda: dict(type.__prepare__('X', ())),
    'metaclass_method': lambda: M.f(D),
    'metaclass_mro': lambda: [k.__name__ for k in M.mro(D)],
    'super_of_a_metaclass': lambda: [k.__name__ for k in super(M, D).mro()],
    'enumtype_len': lambda: enum.EnumType.__len__(Color),
    'enumtype_iter': lambda: [m.name for m in enum.EnumType.__iter__(Color)],
    'enumtype_contains': lambda: enum.EnumType.__contains__(Color, Color.RED),
    'enumtype_getitem': lambda: enum.EnumType.__getitem__(Color, 'GREEN').name,
    'abcmeta_register': lambda: abc.ABCMeta.register(A, B).__name__,
    'abcmeta_instancecheck': lambda: abc.ABCMeta.__instancecheck__(A, B()),
    'abcmeta_subclasscheck': lambda: abc.ABCMeta.__subclasscheck__(A, B),
    'classmethod_dict_fromkeys': lambda: dict.fromkeys('ab'),
    'classmethod_int_from_bytes': lambda: int.from_bytes(b'\x01\x00', 'little'),
    'classmethod_ordereddict_fromkeys':
        lambda: list(collections.OrderedDict.fromkeys('ab')),
    'staticmethod_str_maketrans': lambda: str.maketrans('a', 'b'),
    'staticmethod_bytes_fromhex': lambda: bytes.fromhex('6162'),
    'int_new': lambda: int.__new__(int, 5),
    'list_class_getitem': lambda: repr(list.__class_getitem__(int)),
    'set_class_getitem': lambda: repr(set.__class_getitem__(int)),
    'subscripted_builtins': lambda: [repr(t[int]) for t in (
        set, frozenset, enumerate, staticmethod, classmethod,
        types.MappingProxyType, memoryview, list, dict, tuple)],
    'subscripted_set_subclass': lambda: repr(SetSub[int]).rpartition('.')[2],
    'set_subclasshook': lambda: set.__subclasshook__(int) is NotImplemented,
    'set_init_subclass': lambda: set.__init_subclass__(),
    'base_exception_new': lambda: type(BaseException.__new__(ValueError)).__name__,
    'abstractstaticmethod': lambda: type(abc.abstractstaticmethod(lambda: None)).__name__,
    'staticmethod_new_of_a_subclass':
        lambda: type(staticmethod.__new__(SM, len)).__name__,
    'staticmethod_subclass_called': lambda: type(SM(len)).__name__,
    'dict_new_of_a_subclass': lambda: type(dict.__new__(DictSub)).__name__,
    'class_body_function_given_a_class':
        lambda: type('K', (), {'h': lambda x: x.__name__}).h(C),
}


def _results():
    out = {}
    for name, fn in REFUSALS.items():
        out['refuses_' + name] = _refusal(fn)
    for name, check in [
            ('caught_by_except_exception', _caught_by_except_exception),
            ('instance_and_subclass_instance', _instance_and_subclass_instance),
            ('wrong_instances_still_refused', _wrong_instances_still_refused)]:
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    for name, fn in ACCEPTED.items():
        try:
            out['accepts_' + name] = fn()
        except Exception as e:
            out['accepts_' + name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'refuses_list_append_a_class': "descriptor 'append' for 'list' objects doesn't apply to a 'type' object",
    'refuses_list_append_a_builtin_class': "descriptor 'append' for 'list' objects doesn't apply to a 'type' object",
    'refuses_list_pop': "descriptor 'pop' for 'list' objects doesn't apply to a 'type' object",
    'refuses_list_sort': "descriptor 'sort' for 'list' objects doesn't apply to a 'type' object",
    'refuses_list_sort_with_a_keyword': "descriptor 'sort' for 'list' objects doesn't apply to a 'type' object",
    'refuses_list_copy_of_list_itself': "descriptor 'copy' for 'list' objects doesn't apply to a 'type' object",
    'refuses_list_len_slot_wrapper': "descriptor '__len__' requires a 'list' object but received a 'type'",
    'refuses_dict_clear': "descriptor 'clear' for 'dict' objects doesn't apply to a 'type' object",
    'refuses_dict_get': "descriptor 'get' for 'dict' objects doesn't apply to a 'type' object",
    'refuses_dict_keys_of_dict_itself': "descriptor 'keys' for 'dict' objects doesn't apply to a 'type' object",
    'refuses_set_add': "descriptor 'add' for 'set' objects doesn't apply to a 'type' object",
    'refuses_str_upper': "descriptor 'upper' for 'str' objects doesn't apply to a 'type' object",
    'refuses_str_join_of_str_itself': "descriptor 'join' for 'str' objects doesn't apply to a 'type' object",
    'refuses_int_bit_length': "descriptor 'bit_length' for 'int' objects doesn't apply to a 'type' object",
    'refuses_float_hex_of_float_itself': "descriptor 'hex' for 'float' objects doesn't apply to a 'type' object",
    'refuses_bytes_hex': "descriptor 'hex' for 'bytes' objects doesn't apply to a 'type' object",
    'refuses_tuple_count': "descriptor 'count' for 'tuple' objects doesn't apply to a 'type' object",
    'refuses_base_exception_with_traceback': "descriptor 'with_traceback' for 'BaseException' objects doesn't apply to a 'type' object",
    'caught_by_except_exception': 'TypeError',
    'instance_and_subclass_instance': [[1], [2]],
    'wrong_instances_still_refused': ["descriptor 'append' for 'list' objects doesn't apply to a 'int' object", "descriptor 'sort' for 'list' objects doesn't apply to a 'Thing' object"],
    'accepts_object_str': True,
    'accepts_object_format': True,
    'accepts_object_hash': True,
    'accepts_object_eq': True,
    'accepts_object_ne': NotImplemented,
    'accepts_object_getattribute': 'C',
    'accepts_object_dir': True,
    'accepts_object_sizeof': 'int',
    'accepts_object_subclasshook': NotImplemented,
    'accepts_object_new': 'C',
    'accepts_type_repr': True,
    'accepts_type_mro': ['C', 'object'],
    'accepts_type_subclasses': [],
    'accepts_type_instancecheck': True,
    'accepts_type_subclasscheck': True,
    'accepts_type_or': True,
    'accepts_type_call': 'C',
    'accepts_type_dir': True,
    'accepts_type_getattribute': 'C',
    'accepts_type_prepare': {},
    'accepts_metaclass_method': 'M.f D',
    'accepts_metaclass_mro': ['D', 'object'],
    'accepts_super_of_a_metaclass': ['D', 'object'],
    'accepts_enumtype_len': 2,
    'accepts_enumtype_iter': ['RED', 'GREEN'],
    'accepts_enumtype_contains': True,
    'accepts_enumtype_getitem': 'GREEN',
    'accepts_abcmeta_register': 'B',
    'accepts_abcmeta_instancecheck': True,
    'accepts_abcmeta_subclasscheck': True,
    'accepts_classmethod_dict_fromkeys': {'a': None, 'b': None},
    'accepts_classmethod_int_from_bytes': 1,
    'accepts_classmethod_ordereddict_fromkeys': ['a', 'b'],
    'accepts_staticmethod_str_maketrans': {97: 98},
    'accepts_staticmethod_bytes_fromhex': b'ab',
    'accepts_int_new': 5,
    'accepts_list_class_getitem': 'list[int]',
    'accepts_set_class_getitem': 'set[int]',
    'accepts_subscripted_builtins': ['set[int]', 'frozenset[int]', 'enumerate[int]', 'staticmethod[int]', 'classmethod[int]', 'mappingproxy[int]', 'memoryview[int]', 'list[int]', 'dict[int]', 'tuple[int]'],
    'accepts_subscripted_set_subclass': 'SetSub[int]',
    'accepts_set_subclasshook': True,
    'accepts_set_init_subclass': None,
    'accepts_base_exception_new': 'ValueError',
    'accepts_abstractstaticmethod': 'abstractstaticmethod',
    'accepts_staticmethod_new_of_a_subclass': 'SM',
    'accepts_staticmethod_subclass_called': 'SM',
    'accepts_dict_new_of_a_subclass': 'DictSub',
    'accepts_class_body_function_given_a_class': 'C',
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

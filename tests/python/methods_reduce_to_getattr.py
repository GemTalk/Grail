"""A method reduces to ``(getattr, (owner, name))``, so copy and pickle
rebuild it by reading it again.

CPython reduces a method descriptor (``str.upper``), a slot wrapper
(``object.__init__``), a method-wrapper (``(1).__add__``), a builtin bound
to an object or a class (``[].append``, ``dict.fromkeys``, ``int.__new__``)
and a bound method (``c.m``) to ``(getattr, (owner, name))``.  The owner is
the type that defines a descriptor, and the receiver of anything bound.  A
builtin bound to its module (``len``) reduces to its name.

Grail answered NotImplemented for every one of them (#3093).  pickle.py
rebuilt the reduction itself, but copy.copy and copy.deepcopy built a blank
instance of the reported type instead: ``copy.copy(str.upper)`` was a
``<method_descriptor object>`` that could not be called.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import copy
import math
import pickle
import re
import sys

r = {}


class C:
    def m(self):
        pass

    @classmethod
    def cm(cls):
        pass


class S(str):
    pass


class L(list):
    pass


c = C()
lst = [1]
text = 'xy'


def outcome(thunk):
    try:
        return thunk()
    except Exception as e:
        return type(e).__name__


def reduction(rv, owner):
    """The reduction, with its callable and its owner compared by IDENTITY:
    a type that only prints as the owner would pickle as another object."""
    if not isinstance(rv, tuple):
        return rv
    return (len(rv), rv[0] is getattr, len(rv[1]), rv[1][0] is owner, rv[1][1])


def bare(text):
    return re.sub(r' at 0x[0-9a-fA-F]+', '', text)


# (label, object, owner)
DESCRIPTORS = [
    ('str.upper', str.upper, str),
    ('list.append', list.append, list),
    ('dict.get', dict.get, dict),
    ('set.add', set.add, set),
    ('bytes.decode', bytes.decode, bytes),
    ('int.bit_length', int.bit_length, int),
    ('float.hex', float.hex, float),
    ('tuple.index', tuple.index, tuple),
    ('frozenset.union', frozenset.union, frozenset),
    ('bytearray.append', bytearray.append, bytearray),
    ('complex.conjugate', complex.conjugate, complex),
    ("str.__dict__['upper']", str.__dict__['upper'], str),
    ('S.upper', S.upper, str),
    ('L.append', L.append, list),
    ('int.__add__', int.__add__, int),
    ('list.__len__', list.__len__, list),
    ('object.__repr__', object.__repr__, object),
    ('object.__init__', object.__init__, object),
    ('str.__getitem__', str.__getitem__, str),
    ('S.__len__', S.__len__, str),
    ('C.__init__', C.__init__, object),
    ('C.__repr__', C.__repr__, object),
    ('type.__call__', type.__call__, type),
    ('dict.fromkeys', dict.fromkeys, dict),
    ('int.from_bytes', int.from_bytes, int),
    ('bytes.fromhex', bytes.fromhex, bytes),
    ('str.maketrans', str.maketrans, str),
    ('int.__new__', int.__new__, int),
    ('str.__new__', str.__new__, str),
    ('list.__new__', list.__new__, list),
    ('object.__new__', object.__new__, object),
    ('C.__new__', C.__new__, object),
    ('S.__new__', S.__new__, str),
]

BOUND = [
    ('(1).__add__', (1).__add__, 1),
    ('lst.__len__', lst.__len__, lst),
    ('c.__repr__', c.__repr__, c),
    ('lst.append', lst.append, lst),
    ('(1).bit_length', (1).bit_length, 1),
    ('text.join', text.join, text),
]

# Python methods, and bindings made through a descriptor's __get__.  copy
# answers a new bound method for each in CPython and the same one in Grail,
# whose copy keeps a bound method atomic, so only equality is compared.
METHODS = [
    ('c.m', c.m, c),
    ('C.cm', C.cm, C),
    ('C.m.__get__(c)', C.m.__get__(c), c),
    ("str.upper.__get__(text)", str.upper.__get__(text), text),
    ("vars(dict)['fromkeys'].__get__(None, dict)",
     vars(dict)['fromkeys'].__get__(None, dict), dict),
]

# Reduced only.  A copy of this method-wrapper is ``(1).__add__``, read off
# the receiver, and Grail's binding is not equal to that (#3122).
REDUCED_ONLY = [
    ('int.__add__.__get__(1)', int.__add__.__get__(1), 1),
]

MODULE_BUILTINS = [
    ('len', len),
    ('getattr', getattr),
    ('sorted', sorted),
    ('math.sqrt', math.sqrt),
]

for label, o, owner in DESCRIPTORS + BOUND + METHODS:
    r['__reduce_ex__(4) of ' + label] = outcome(lambda: reduction(o.__reduce_ex__(4), owner))
    r['__reduce__ of ' + label] = outcome(lambda: reduction(o.__reduce__(), owner))
    r['every protocol reduces ' + label + ' alike'] = outcome(
        lambda: all(o.__reduce_ex__(p) == o.__reduce__() for p in range(6)))
    r['copy.copy(%s) == it' % label] = outcome(lambda: copy.copy(o) == o)
    r['copy.deepcopy(%s) == it' % label] = outcome(lambda: copy.deepcopy(o) == o)
    r['type of copy.copy(%s)' % label] = outcome(lambda: type(copy.copy(o)) is type(o))

for label, o, owner in REDUCED_ONLY:
    r['__reduce_ex__(4) of ' + label] = outcome(lambda: reduction(o.__reduce_ex__(4), owner))
    r['__reduce__ of ' + label] = outcome(lambda: reduction(o.__reduce__(), owner))
    r['every protocol reduces ' + label + ' alike'] = outcome(
        lambda: all(o.__reduce_ex__(p) == o.__reduce__() for p in range(6)))

for label, o, owner in DESCRIPTORS + BOUND:
    r['copy.copy(%s) is it' % label] = outcome(lambda: copy.copy(o) is o)
    r['copy.deepcopy(%s) is it' % label] = outcome(lambda: copy.deepcopy(o) is o)

for label, o in MODULE_BUILTINS:
    r['__reduce_ex__(4) of ' + label] = outcome(lambda: o.__reduce_ex__(4))
    r['__reduce__ of ' + label] = outcome(lambda: o.__reduce__())
    r['copy.copy(%s) is it' % label] = outcome(lambda: copy.copy(o) is o)

# A pickle round trip for everything whose owner pickles by reference.  A
# receiver that is a fresh object (lst, c, text) comes back as another one,
# and a method bound to another object is not equal, in either.
for label, o, owner in DESCRIPTORS + BOUND[:1] + BOUND[4:5] + METHODS[1:2]:
    r['pickle round trip of ' + label] = outcome(
        lambda: [pickle.loads(pickle.dumps(o, p)) == o for p in range(6)])
for label, o in MODULE_BUILTINS:
    r['pickle round trip of ' + label] = outcome(
        lambda: [pickle.loads(pickle.dumps(o, p)) is o for p in range(6)])
r['pickle of str.upper reads getattr'] = outcome(
    lambda: [b'getattr' in pickle.dumps(str.upper, p) for p in range(6)])
r['pickle of (1).__add__ reads getattr'] = outcome(
    lambda: [b'getattr' in pickle.dumps((1).__add__, p) for p in range(6)])

# The copies are the methods, not blank instances of their types: the
# issue's own examples.
r['repr of copy.copy(str.upper)'] = outcome(lambda: repr(copy.copy(str.upper)))
r['repr of copy.copy(object.__init__)'] = outcome(lambda: repr(copy.copy(object.__init__)))
r['repr of copy.copy(text.__add__)'] = outcome(lambda: bare(repr(copy.copy(text.__add__))))
r['copy.copy(str.upper)(text)'] = outcome(lambda: copy.copy(str.upper)(text))
r['copy.deepcopy(str.upper)(text)'] = outcome(lambda: copy.deepcopy(str.upper)(text))
r['copy.copy(text.__add__)("z")'] = outcome(lambda: copy.copy(text.__add__)('z'))
r['copy.copy((1).__add__)(2)'] = outcome(lambda: copy.copy((1).__add__)(2))
r['copy.copy(int.__add__)(1, 2)'] = outcome(lambda: copy.copy(int.__add__)(1, 2))
r['copy.copy(text.__add__).__self__ is text'] = outcome(lambda: copy.copy(text.__add__).__self__ is text)
r['copy.deepcopy(lst.__len__).__self__ == lst'] = outcome(lambda: copy.deepcopy(lst.__len__).__self__ == lst)
r['copy.deepcopy(lst.__len__).__self__ is lst'] = outcome(lambda: copy.deepcopy(lst.__len__).__self__ is lst)

# A classmethod_descriptor still refuses, as CPython's does.
r["copy.copy(vars(dict)['fromkeys'])"] = outcome(lambda: copy.copy(vars(dict)['fromkeys']))
r["vars(dict)['fromkeys'].__reduce_ex__(4)"] = outcome(lambda: vars(dict)['fromkeys'].__reduce_ex__(4))


EXPECTED = {
    '__reduce_ex__(4) of str.upper': (2, True, 2, True, 'upper'),
    '__reduce__ of str.upper': (2, True, 2, True, 'upper'),
    'every protocol reduces str.upper alike': True,
    'copy.copy(str.upper) == it': True,
    'copy.deepcopy(str.upper) == it': True,
    'type of copy.copy(str.upper)': True,
    '__reduce_ex__(4) of list.append': (2, True, 2, True, 'append'),
    '__reduce__ of list.append': (2, True, 2, True, 'append'),
    'every protocol reduces list.append alike': True,
    'copy.copy(list.append) == it': True,
    'copy.deepcopy(list.append) == it': True,
    'type of copy.copy(list.append)': True,
    '__reduce_ex__(4) of dict.get': (2, True, 2, True, 'get'),
    '__reduce__ of dict.get': (2, True, 2, True, 'get'),
    'every protocol reduces dict.get alike': True,
    'copy.copy(dict.get) == it': True,
    'copy.deepcopy(dict.get) == it': True,
    'type of copy.copy(dict.get)': True,
    '__reduce_ex__(4) of set.add': (2, True, 2, True, 'add'),
    '__reduce__ of set.add': (2, True, 2, True, 'add'),
    'every protocol reduces set.add alike': True,
    'copy.copy(set.add) == it': True,
    'copy.deepcopy(set.add) == it': True,
    'type of copy.copy(set.add)': True,
    '__reduce_ex__(4) of bytes.decode': (2, True, 2, True, 'decode'),
    '__reduce__ of bytes.decode': (2, True, 2, True, 'decode'),
    'every protocol reduces bytes.decode alike': True,
    'copy.copy(bytes.decode) == it': True,
    'copy.deepcopy(bytes.decode) == it': True,
    'type of copy.copy(bytes.decode)': True,
    '__reduce_ex__(4) of int.bit_length': (2, True, 2, True, 'bit_length'),
    '__reduce__ of int.bit_length': (2, True, 2, True, 'bit_length'),
    'every protocol reduces int.bit_length alike': True,
    'copy.copy(int.bit_length) == it': True,
    'copy.deepcopy(int.bit_length) == it': True,
    'type of copy.copy(int.bit_length)': True,
    '__reduce_ex__(4) of float.hex': (2, True, 2, True, 'hex'),
    '__reduce__ of float.hex': (2, True, 2, True, 'hex'),
    'every protocol reduces float.hex alike': True,
    'copy.copy(float.hex) == it': True,
    'copy.deepcopy(float.hex) == it': True,
    'type of copy.copy(float.hex)': True,
    '__reduce_ex__(4) of tuple.index': (2, True, 2, True, 'index'),
    '__reduce__ of tuple.index': (2, True, 2, True, 'index'),
    'every protocol reduces tuple.index alike': True,
    'copy.copy(tuple.index) == it': True,
    'copy.deepcopy(tuple.index) == it': True,
    'type of copy.copy(tuple.index)': True,
    '__reduce_ex__(4) of frozenset.union': (2, True, 2, True, 'union'),
    '__reduce__ of frozenset.union': (2, True, 2, True, 'union'),
    'every protocol reduces frozenset.union alike': True,
    'copy.copy(frozenset.union) == it': True,
    'copy.deepcopy(frozenset.union) == it': True,
    'type of copy.copy(frozenset.union)': True,
    '__reduce_ex__(4) of bytearray.append': (2, True, 2, True, 'append'),
    '__reduce__ of bytearray.append': (2, True, 2, True, 'append'),
    'every protocol reduces bytearray.append alike': True,
    'copy.copy(bytearray.append) == it': True,
    'copy.deepcopy(bytearray.append) == it': True,
    'type of copy.copy(bytearray.append)': True,
    '__reduce_ex__(4) of complex.conjugate': (2, True, 2, True, 'conjugate'),
    '__reduce__ of complex.conjugate': (2, True, 2, True, 'conjugate'),
    'every protocol reduces complex.conjugate alike': True,
    'copy.copy(complex.conjugate) == it': True,
    'copy.deepcopy(complex.conjugate) == it': True,
    'type of copy.copy(complex.conjugate)': True,
    "__reduce_ex__(4) of str.__dict__['upper']": (2, True, 2, True, 'upper'),
    "__reduce__ of str.__dict__['upper']": (2, True, 2, True, 'upper'),
    "every protocol reduces str.__dict__['upper'] alike": True,
    "copy.copy(str.__dict__['upper']) == it": True,
    "copy.deepcopy(str.__dict__['upper']) == it": True,
    "type of copy.copy(str.__dict__['upper'])": True,
    '__reduce_ex__(4) of S.upper': (2, True, 2, True, 'upper'),
    '__reduce__ of S.upper': (2, True, 2, True, 'upper'),
    'every protocol reduces S.upper alike': True,
    'copy.copy(S.upper) == it': True,
    'copy.deepcopy(S.upper) == it': True,
    'type of copy.copy(S.upper)': True,
    '__reduce_ex__(4) of L.append': (2, True, 2, True, 'append'),
    '__reduce__ of L.append': (2, True, 2, True, 'append'),
    'every protocol reduces L.append alike': True,
    'copy.copy(L.append) == it': True,
    'copy.deepcopy(L.append) == it': True,
    'type of copy.copy(L.append)': True,
    '__reduce_ex__(4) of int.__add__': (2, True, 2, True, '__add__'),
    '__reduce__ of int.__add__': (2, True, 2, True, '__add__'),
    'every protocol reduces int.__add__ alike': True,
    'copy.copy(int.__add__) == it': True,
    'copy.deepcopy(int.__add__) == it': True,
    'type of copy.copy(int.__add__)': True,
    '__reduce_ex__(4) of list.__len__': (2, True, 2, True, '__len__'),
    '__reduce__ of list.__len__': (2, True, 2, True, '__len__'),
    'every protocol reduces list.__len__ alike': True,
    'copy.copy(list.__len__) == it': True,
    'copy.deepcopy(list.__len__) == it': True,
    'type of copy.copy(list.__len__)': True,
    '__reduce_ex__(4) of object.__repr__': (2, True, 2, True, '__repr__'),
    '__reduce__ of object.__repr__': (2, True, 2, True, '__repr__'),
    'every protocol reduces object.__repr__ alike': True,
    'copy.copy(object.__repr__) == it': True,
    'copy.deepcopy(object.__repr__) == it': True,
    'type of copy.copy(object.__repr__)': True,
    '__reduce_ex__(4) of object.__init__': (2, True, 2, True, '__init__'),
    '__reduce__ of object.__init__': (2, True, 2, True, '__init__'),
    'every protocol reduces object.__init__ alike': True,
    'copy.copy(object.__init__) == it': True,
    'copy.deepcopy(object.__init__) == it': True,
    'type of copy.copy(object.__init__)': True,
    '__reduce_ex__(4) of str.__getitem__': (2, True, 2, True, '__getitem__'),
    '__reduce__ of str.__getitem__': (2, True, 2, True, '__getitem__'),
    'every protocol reduces str.__getitem__ alike': True,
    'copy.copy(str.__getitem__) == it': True,
    'copy.deepcopy(str.__getitem__) == it': True,
    'type of copy.copy(str.__getitem__)': True,
    '__reduce_ex__(4) of S.__len__': (2, True, 2, True, '__len__'),
    '__reduce__ of S.__len__': (2, True, 2, True, '__len__'),
    'every protocol reduces S.__len__ alike': True,
    'copy.copy(S.__len__) == it': True,
    'copy.deepcopy(S.__len__) == it': True,
    'type of copy.copy(S.__len__)': True,
    '__reduce_ex__(4) of C.__init__': (2, True, 2, True, '__init__'),
    '__reduce__ of C.__init__': (2, True, 2, True, '__init__'),
    'every protocol reduces C.__init__ alike': True,
    'copy.copy(C.__init__) == it': True,
    'copy.deepcopy(C.__init__) == it': True,
    'type of copy.copy(C.__init__)': True,
    '__reduce_ex__(4) of C.__repr__': (2, True, 2, True, '__repr__'),
    '__reduce__ of C.__repr__': (2, True, 2, True, '__repr__'),
    'every protocol reduces C.__repr__ alike': True,
    'copy.copy(C.__repr__) == it': True,
    'copy.deepcopy(C.__repr__) == it': True,
    'type of copy.copy(C.__repr__)': True,
    '__reduce_ex__(4) of type.__call__': (2, True, 2, True, '__call__'),
    '__reduce__ of type.__call__': (2, True, 2, True, '__call__'),
    'every protocol reduces type.__call__ alike': True,
    'copy.copy(type.__call__) == it': True,
    'copy.deepcopy(type.__call__) == it': True,
    'type of copy.copy(type.__call__)': True,
    '__reduce_ex__(4) of dict.fromkeys': (2, True, 2, True, 'fromkeys'),
    '__reduce__ of dict.fromkeys': (2, True, 2, True, 'fromkeys'),
    'every protocol reduces dict.fromkeys alike': True,
    'copy.copy(dict.fromkeys) == it': True,
    'copy.deepcopy(dict.fromkeys) == it': True,
    'type of copy.copy(dict.fromkeys)': True,
    '__reduce_ex__(4) of int.from_bytes': (2, True, 2, True, 'from_bytes'),
    '__reduce__ of int.from_bytes': (2, True, 2, True, 'from_bytes'),
    'every protocol reduces int.from_bytes alike': True,
    'copy.copy(int.from_bytes) == it': True,
    'copy.deepcopy(int.from_bytes) == it': True,
    'type of copy.copy(int.from_bytes)': True,
    '__reduce_ex__(4) of bytes.fromhex': (2, True, 2, True, 'fromhex'),
    '__reduce__ of bytes.fromhex': (2, True, 2, True, 'fromhex'),
    'every protocol reduces bytes.fromhex alike': True,
    'copy.copy(bytes.fromhex) == it': True,
    'copy.deepcopy(bytes.fromhex) == it': True,
    'type of copy.copy(bytes.fromhex)': True,
    '__reduce_ex__(4) of str.maketrans': (2, True, 2, True, 'maketrans'),
    '__reduce__ of str.maketrans': (2, True, 2, True, 'maketrans'),
    'every protocol reduces str.maketrans alike': True,
    'copy.copy(str.maketrans) == it': True,
    'copy.deepcopy(str.maketrans) == it': True,
    'type of copy.copy(str.maketrans)': True,
    '__reduce_ex__(4) of int.__new__': (2, True, 2, True, '__new__'),
    '__reduce__ of int.__new__': (2, True, 2, True, '__new__'),
    'every protocol reduces int.__new__ alike': True,
    'copy.copy(int.__new__) == it': True,
    'copy.deepcopy(int.__new__) == it': True,
    'type of copy.copy(int.__new__)': True,
    '__reduce_ex__(4) of str.__new__': (2, True, 2, True, '__new__'),
    '__reduce__ of str.__new__': (2, True, 2, True, '__new__'),
    'every protocol reduces str.__new__ alike': True,
    'copy.copy(str.__new__) == it': True,
    'copy.deepcopy(str.__new__) == it': True,
    'type of copy.copy(str.__new__)': True,
    '__reduce_ex__(4) of list.__new__': (2, True, 2, True, '__new__'),
    '__reduce__ of list.__new__': (2, True, 2, True, '__new__'),
    'every protocol reduces list.__new__ alike': True,
    'copy.copy(list.__new__) == it': True,
    'copy.deepcopy(list.__new__) == it': True,
    'type of copy.copy(list.__new__)': True,
    '__reduce_ex__(4) of object.__new__': (2, True, 2, True, '__new__'),
    '__reduce__ of object.__new__': (2, True, 2, True, '__new__'),
    'every protocol reduces object.__new__ alike': True,
    'copy.copy(object.__new__) == it': True,
    'copy.deepcopy(object.__new__) == it': True,
    'type of copy.copy(object.__new__)': True,
    '__reduce_ex__(4) of C.__new__': (2, True, 2, True, '__new__'),
    '__reduce__ of C.__new__': (2, True, 2, True, '__new__'),
    'every protocol reduces C.__new__ alike': True,
    'copy.copy(C.__new__) == it': True,
    'copy.deepcopy(C.__new__) == it': True,
    'type of copy.copy(C.__new__)': True,
    '__reduce_ex__(4) of S.__new__': (2, True, 2, True, '__new__'),
    '__reduce__ of S.__new__': (2, True, 2, True, '__new__'),
    'every protocol reduces S.__new__ alike': True,
    'copy.copy(S.__new__) == it': True,
    'copy.deepcopy(S.__new__) == it': True,
    'type of copy.copy(S.__new__)': True,
    '__reduce_ex__(4) of (1).__add__': (2, True, 2, True, '__add__'),
    '__reduce__ of (1).__add__': (2, True, 2, True, '__add__'),
    'every protocol reduces (1).__add__ alike': True,
    'copy.copy((1).__add__) == it': True,
    'copy.deepcopy((1).__add__) == it': True,
    'type of copy.copy((1).__add__)': True,
    '__reduce_ex__(4) of lst.__len__': (2, True, 2, True, '__len__'),
    '__reduce__ of lst.__len__': (2, True, 2, True, '__len__'),
    'every protocol reduces lst.__len__ alike': True,
    'copy.copy(lst.__len__) == it': True,
    'copy.deepcopy(lst.__len__) == it': False,
    'type of copy.copy(lst.__len__)': True,
    '__reduce_ex__(4) of c.__repr__': (2, True, 2, True, '__repr__'),
    '__reduce__ of c.__repr__': (2, True, 2, True, '__repr__'),
    'every protocol reduces c.__repr__ alike': True,
    'copy.copy(c.__repr__) == it': True,
    'copy.deepcopy(c.__repr__) == it': False,
    'type of copy.copy(c.__repr__)': True,
    '__reduce_ex__(4) of lst.append': (2, True, 2, True, 'append'),
    '__reduce__ of lst.append': (2, True, 2, True, 'append'),
    'every protocol reduces lst.append alike': True,
    'copy.copy(lst.append) == it': True,
    'copy.deepcopy(lst.append) == it': True,
    'type of copy.copy(lst.append)': True,
    '__reduce_ex__(4) of (1).bit_length': (2, True, 2, True, 'bit_length'),
    '__reduce__ of (1).bit_length': (2, True, 2, True, 'bit_length'),
    'every protocol reduces (1).bit_length alike': True,
    'copy.copy((1).bit_length) == it': True,
    'copy.deepcopy((1).bit_length) == it': True,
    'type of copy.copy((1).bit_length)': True,
    '__reduce_ex__(4) of text.join': (2, True, 2, True, 'join'),
    '__reduce__ of text.join': (2, True, 2, True, 'join'),
    'every protocol reduces text.join alike': True,
    'copy.copy(text.join) == it': True,
    'copy.deepcopy(text.join) == it': True,
    'type of copy.copy(text.join)': True,
    '__reduce_ex__(4) of c.m': (2, True, 2, True, 'm'),
    '__reduce__ of c.m': (2, True, 2, True, 'm'),
    'every protocol reduces c.m alike': True,
    'copy.copy(c.m) == it': True,
    'copy.deepcopy(c.m) == it': False,
    'type of copy.copy(c.m)': True,
    '__reduce_ex__(4) of C.cm': (2, True, 2, True, 'cm'),
    '__reduce__ of C.cm': (2, True, 2, True, 'cm'),
    'every protocol reduces C.cm alike': True,
    'copy.copy(C.cm) == it': True,
    'copy.deepcopy(C.cm) == it': True,
    'type of copy.copy(C.cm)': True,
    '__reduce_ex__(4) of C.m.__get__(c)': (2, True, 2, True, 'm'),
    '__reduce__ of C.m.__get__(c)': (2, True, 2, True, 'm'),
    'every protocol reduces C.m.__get__(c) alike': True,
    'copy.copy(C.m.__get__(c)) == it': True,
    'copy.deepcopy(C.m.__get__(c)) == it': False,
    'type of copy.copy(C.m.__get__(c))': True,
    '__reduce_ex__(4) of str.upper.__get__(text)': (2, True, 2, True, 'upper'),
    '__reduce__ of str.upper.__get__(text)': (2, True, 2, True, 'upper'),
    'every protocol reduces str.upper.__get__(text) alike': True,
    'copy.copy(str.upper.__get__(text)) == it': True,
    'copy.deepcopy(str.upper.__get__(text)) == it': True,
    'type of copy.copy(str.upper.__get__(text))': True,
    "__reduce_ex__(4) of vars(dict)['fromkeys'].__get__(None, dict)": (2, True, 2, True, 'fromkeys'),
    "__reduce__ of vars(dict)['fromkeys'].__get__(None, dict)": (2, True, 2, True, 'fromkeys'),
    "every protocol reduces vars(dict)['fromkeys'].__get__(None, dict) alike": True,
    "copy.copy(vars(dict)['fromkeys'].__get__(None, dict)) == it": True,
    "copy.deepcopy(vars(dict)['fromkeys'].__get__(None, dict)) == it": True,
    "type of copy.copy(vars(dict)['fromkeys'].__get__(None, dict))": True,
    '__reduce_ex__(4) of int.__add__.__get__(1)': (2, True, 2, True, '__add__'),
    '__reduce__ of int.__add__.__get__(1)': (2, True, 2, True, '__add__'),
    'every protocol reduces int.__add__.__get__(1) alike': True,
    'copy.copy(str.upper) is it': True,
    'copy.deepcopy(str.upper) is it': True,
    'copy.copy(list.append) is it': True,
    'copy.deepcopy(list.append) is it': True,
    'copy.copy(dict.get) is it': True,
    'copy.deepcopy(dict.get) is it': True,
    'copy.copy(set.add) is it': True,
    'copy.deepcopy(set.add) is it': True,
    'copy.copy(bytes.decode) is it': True,
    'copy.deepcopy(bytes.decode) is it': True,
    'copy.copy(int.bit_length) is it': True,
    'copy.deepcopy(int.bit_length) is it': True,
    'copy.copy(float.hex) is it': True,
    'copy.deepcopy(float.hex) is it': True,
    'copy.copy(tuple.index) is it': True,
    'copy.deepcopy(tuple.index) is it': True,
    'copy.copy(frozenset.union) is it': True,
    'copy.deepcopy(frozenset.union) is it': True,
    'copy.copy(bytearray.append) is it': True,
    'copy.deepcopy(bytearray.append) is it': True,
    'copy.copy(complex.conjugate) is it': True,
    'copy.deepcopy(complex.conjugate) is it': True,
    "copy.copy(str.__dict__['upper']) is it": True,
    "copy.deepcopy(str.__dict__['upper']) is it": True,
    'copy.copy(S.upper) is it': True,
    'copy.deepcopy(S.upper) is it': True,
    'copy.copy(L.append) is it': True,
    'copy.deepcopy(L.append) is it': True,
    'copy.copy(int.__add__) is it': True,
    'copy.deepcopy(int.__add__) is it': True,
    'copy.copy(list.__len__) is it': True,
    'copy.deepcopy(list.__len__) is it': True,
    'copy.copy(object.__repr__) is it': True,
    'copy.deepcopy(object.__repr__) is it': True,
    'copy.copy(object.__init__) is it': True,
    'copy.deepcopy(object.__init__) is it': True,
    'copy.copy(str.__getitem__) is it': True,
    'copy.deepcopy(str.__getitem__) is it': True,
    'copy.copy(S.__len__) is it': True,
    'copy.deepcopy(S.__len__) is it': True,
    'copy.copy(C.__init__) is it': True,
    'copy.deepcopy(C.__init__) is it': True,
    'copy.copy(C.__repr__) is it': True,
    'copy.deepcopy(C.__repr__) is it': True,
    'copy.copy(type.__call__) is it': True,
    'copy.deepcopy(type.__call__) is it': True,
    'copy.copy(dict.fromkeys) is it': True,
    'copy.deepcopy(dict.fromkeys) is it': True,
    'copy.copy(int.from_bytes) is it': True,
    'copy.deepcopy(int.from_bytes) is it': True,
    'copy.copy(bytes.fromhex) is it': True,
    'copy.deepcopy(bytes.fromhex) is it': True,
    'copy.copy(str.maketrans) is it': True,
    'copy.deepcopy(str.maketrans) is it': True,
    'copy.copy(int.__new__) is it': True,
    'copy.deepcopy(int.__new__) is it': True,
    'copy.copy(str.__new__) is it': True,
    'copy.deepcopy(str.__new__) is it': True,
    'copy.copy(list.__new__) is it': True,
    'copy.deepcopy(list.__new__) is it': True,
    'copy.copy(object.__new__) is it': True,
    'copy.deepcopy(object.__new__) is it': True,
    'copy.copy(C.__new__) is it': True,
    'copy.deepcopy(C.__new__) is it': True,
    'copy.copy(S.__new__) is it': True,
    'copy.deepcopy(S.__new__) is it': True,
    'copy.copy((1).__add__) is it': False,
    'copy.deepcopy((1).__add__) is it': False,
    'copy.copy(lst.__len__) is it': False,
    'copy.deepcopy(lst.__len__) is it': False,
    'copy.copy(c.__repr__) is it': False,
    'copy.deepcopy(c.__repr__) is it': False,
    'copy.copy(lst.append) is it': True,
    'copy.deepcopy(lst.append) is it': True,
    'copy.copy((1).bit_length) is it': True,
    'copy.deepcopy((1).bit_length) is it': True,
    'copy.copy(text.join) is it': True,
    'copy.deepcopy(text.join) is it': True,
    '__reduce_ex__(4) of len': 'len',
    '__reduce__ of len': 'len',
    'copy.copy(len) is it': True,
    '__reduce_ex__(4) of getattr': 'getattr',
    '__reduce__ of getattr': 'getattr',
    'copy.copy(getattr) is it': True,
    '__reduce_ex__(4) of sorted': 'sorted',
    '__reduce__ of sorted': 'sorted',
    'copy.copy(sorted) is it': True,
    '__reduce_ex__(4) of math.sqrt': 'sqrt',
    '__reduce__ of math.sqrt': 'sqrt',
    'copy.copy(math.sqrt) is it': True,
    'pickle round trip of str.upper': [True, True, True, True, True, True],
    'pickle round trip of list.append': [True, True, True, True, True, True],
    'pickle round trip of dict.get': [True, True, True, True, True, True],
    'pickle round trip of set.add': [True, True, True, True, True, True],
    'pickle round trip of bytes.decode': [True, True, True, True, True, True],
    'pickle round trip of int.bit_length': [True, True, True, True, True, True],
    'pickle round trip of float.hex': [True, True, True, True, True, True],
    'pickle round trip of tuple.index': [True, True, True, True, True, True],
    'pickle round trip of frozenset.union': [True, True, True, True, True, True],
    'pickle round trip of bytearray.append': [True, True, True, True, True, True],
    'pickle round trip of complex.conjugate': [True, True, True, True, True, True],
    "pickle round trip of str.__dict__['upper']": [True, True, True, True, True, True],
    'pickle round trip of S.upper': [True, True, True, True, True, True],
    'pickle round trip of L.append': [True, True, True, True, True, True],
    'pickle round trip of int.__add__': [True, True, True, True, True, True],
    'pickle round trip of list.__len__': [True, True, True, True, True, True],
    'pickle round trip of object.__repr__': [True, True, True, True, True, True],
    'pickle round trip of object.__init__': [True, True, True, True, True, True],
    'pickle round trip of str.__getitem__': [True, True, True, True, True, True],
    'pickle round trip of S.__len__': [True, True, True, True, True, True],
    'pickle round trip of C.__init__': [True, True, True, True, True, True],
    'pickle round trip of C.__repr__': [True, True, True, True, True, True],
    'pickle round trip of type.__call__': [True, True, True, True, True, True],
    'pickle round trip of dict.fromkeys': [True, True, True, True, True, True],
    'pickle round trip of int.from_bytes': [True, True, True, True, True, True],
    'pickle round trip of bytes.fromhex': [True, True, True, True, True, True],
    'pickle round trip of str.maketrans': [True, True, True, True, True, True],
    'pickle round trip of int.__new__': [True, True, True, True, True, True],
    'pickle round trip of str.__new__': [True, True, True, True, True, True],
    'pickle round trip of list.__new__': [True, True, True, True, True, True],
    'pickle round trip of object.__new__': [True, True, True, True, True, True],
    'pickle round trip of C.__new__': [True, True, True, True, True, True],
    'pickle round trip of S.__new__': [True, True, True, True, True, True],
    'pickle round trip of (1).__add__': [True, True, True, True, True, True],
    'pickle round trip of (1).bit_length': [True, True, True, True, True, True],
    'pickle round trip of C.cm': [True, True, True, True, True, True],
    'pickle round trip of len': [True, True, True, True, True, True],
    'pickle round trip of getattr': [True, True, True, True, True, True],
    'pickle round trip of sorted': [True, True, True, True, True, True],
    'pickle round trip of math.sqrt': [True, True, True, True, True, True],
    'pickle of str.upper reads getattr': [True, True, True, True, True, True],
    'pickle of (1).__add__ reads getattr': [True, True, True, True, True, True],
    'repr of copy.copy(str.upper)': "<method 'upper' of 'str' objects>",
    'repr of copy.copy(object.__init__)': "<slot wrapper '__init__' of 'object' objects>",
    'repr of copy.copy(text.__add__)': "<method-wrapper '__add__' of str object>",
    'copy.copy(str.upper)(text)': 'XY',
    'copy.deepcopy(str.upper)(text)': 'XY',
    'copy.copy(text.__add__)("z")': 'xyz',
    'copy.copy((1).__add__)(2)': 3,
    'copy.copy(int.__add__)(1, 2)': 3,
    'copy.copy(text.__add__).__self__ is text': True,
    'copy.deepcopy(lst.__len__).__self__ == lst': True,
    'copy.deepcopy(lst.__len__).__self__ is lst': False,
    "copy.copy(vars(dict)['fromkeys'])": 'TypeError',
    "vars(dict)['fromkeys'].__reduce_ex__(4)": 'TypeError',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)

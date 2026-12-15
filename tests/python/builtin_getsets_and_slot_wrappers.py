"""Fixture: the descriptors builtin types keep in their __dict__ are of
CPython's kinds, and a builtin method taken from the wrong class refuses.

Grail answered float.real and complex.real as method_descriptors with no
docstring, FileIO.closed as a function, and type.__dict__ had no
'__qualname__' to set through; deleted a class's __qualname__ with an
AttributeError and let ``str.__name__ = 'x'`` reach an uncatchable
doesNotUnderstand; quietly ignored ``__eq__ = str.__eq__`` in an int
subclass, falling back to int's own; and never kept a classmethod's or
staticmethod's __annotations__ and __annotate__ in its __dict__.  These are
test_descr's test_qualname, test_descrdoc, test_wrong_class_slot_wrapper and
test_classmethod_staticmethod_annotations.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import enum
import _io

r = {}


def outcome(call):
    try:
        result = call()
        return 'ok' if result is None else result
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def kind(call):
    try:
        call()
        return 'ok'
    except Exception as e:
        return type(e).__name__


# --- the kinds and docstrings of builtin data descriptors -------------------

def entry(cls, name):
    d = cls.__dict__[name]
    return [type(d).__name__, d.__doc__, d is getattr(cls, name),
            d.__objclass__ is cls, d.__name__]


r['number_parts_are_data_descriptors'] = [
    entry(complex, 'real'), entry(complex, 'imag'),
    entry(float, 'real'), entry(float, 'imag'),
    entry(int, 'real'), entry(int, 'imag'),
    entry(int, 'numerator'), entry(int, 'denominator'),
]

r['fileio_attributes_are_getsets'] = [
    entry(_io.FileIO, 'closed'), entry(_io.FileIO, 'closefd'),
    entry(_io.FileIO, 'mode'), entry(_io.FileIO, '_blksize'),
]


class MyInt(int):
    pass


class MyComplex(complex):
    pass


r['instances_still_read_values'] = [
    (1.5).real, (1.5).imag, (7).numerator, (7).denominator, True.real,
    (2 + 3j).real, (2 + 3j).imag, MyInt(4).real, MyComplex(1, 2).imag,
    int.real is bool.real, MyInt.real is int.real,
    complex.real.__get__(5j), float.real.__get__(2.5), int.numerator.__get__(9),
]

r['builtin_data_descriptors_refuse_stores'] = [
    outcome(lambda: setattr(1.5, 'real', 2)),
    outcome(lambda: float.real.__set__(1.5, 2)),
    outcome(lambda: float.real.__set__('x', 1)),
    outcome(lambda: float.real.__delete__('x')),
    outcome(lambda: int.numerator.__set__(3, 1)),
    outcome(lambda: setattr(2j, 'real', 1)),
    outcome(lambda: complex.real.__set__(2j, 1)),
    outcome(lambda: complex.real.__set__('x', 1)),
]

with _io.FileIO(__file__, 'r') as f:
    r['fileio_attributes_refuse_stores'] = [
        kind(lambda: setattr(f, 'closed', True)),
        kind(lambda: setattr(f, 'mode', 'w')),
        kind(lambda: setattr(f, '_blksize', 1)),
        f.closed, f.mode,
    ]


# --- type's own getsets: __name__, __qualname__, __module__, __doc__ --------

def type_getsets():
    rows = []
    for name in ('__name__', '__qualname__', '__module__', '__doc__'):
        d = type.__dict__[name]
        rows.append([type(d).__name__, d.__objclass__ is type, d.__name__])
    return rows


r['type_dict_holds_getsets'] = type_getsets()


def qualname_through_the_getset():
    class X:
        pass
    d = type.__dict__['__qualname__']
    d.__set__(X, 'Oink')
    rows = [X.__qualname__, X.__name__, d.__get__(X)]
    rows.append(outcome(lambda: d.__set__(str, 'Oink')))
    rows.append(outcome(lambda: d.__set__(X, 3)))
    rows.append(outcome(lambda: d.__get__(5)))
    type.__dict__['__name__'].__set__(X, 'Renamed')
    rows.append([X.__name__, X.__qualname__])
    return rows


r['qualname_is_set_through_the_getset'] = qualname_through_the_getset()


def special_names_refuse_deletion():
    class Y:
        """doc"""
    return [outcome(lambda: delattr(Y, name))
            for name in ('__qualname__', '__name__', '__module__', '__doc__',
                         '__bases__', '__type_params__')]


r['special_names_refuse_deletion'] = special_names_refuse_deletion()

r['builtin_type_names_refuse_stores'] = [
    outcome(lambda: setattr(str, '__name__', 'x')),
    outcome(lambda: setattr(str, '__qualname__', 'x')),
    outcome(lambda: setattr(int, '__module__', 'x')),
    outcome(lambda: delattr(str, '__qualname__')),
    str.__name__, str.__qualname__,
]


# --- a builtin method taken from the wrong class ---------------------------

class WrongEq(int):
    __eq__ = str.__eq__
    __add__ = str.__add__


class WrongFloatEq(float):
    __eq__ = str.__eq__


class WrongStrEq(str):
    __eq__ = int.__eq__


r['a_wrong_class_slot_wrapper_refuses'] = [
    kind(lambda: WrongEq() == WrongEq()),
    kind(lambda: WrongEq() == 0),
    kind(lambda: 0 == WrongEq()),
    kind(lambda: WrongEq() + WrongEq()),
    kind(lambda: WrongEq().__eq__(WrongEq())),
    kind(lambda: WrongFloatEq() == WrongFloatEq()),
    kind(lambda: WrongStrEq() == WrongStrEq()),
    outcome(lambda: str.__eq__(WrongEq(), WrongEq())),
]


class OddEq(int):
    def __eq__(self, other):
        return 'odd'


class OddFloatEq(float):
    def __eq__(self, other):
        return 'odd'


class OddStrEq(str):
    def __eq__(self, other):
        return 'odd'


class Small(enum.IntEnum):
    X = 1
    Y = 2


class Letter(enum.StrEnum):
    P = 'p'


# int's, float's and str's __ne__ compare the values themselves: they never
# consult a __eq__ the subclass replaced.
r['ne_never_consults_a_replaced_eq'] = [
    WrongEq() != WrongEq(), WrongEq(2) != WrongEq(3), WrongEq() != 1,
    WrongFloatEq() != WrongFloatEq(), WrongStrEq() != WrongStrEq(),
    OddEq() != OddEq(), OddEq() != 1, OddEq(3) != 3, OddEq() == 1,
    OddFloatEq() != 1.0, OddStrEq() != 'x', OddStrEq('x') != 'x',
    Small.X != 1, Small.X != Small.Y, Letter.P != 'p', Letter.P != 'q',
]


# --- classmethod and staticmethod keep what they read in their __dict__ ----

def wrapper_annotations(deco):
    @deco
    def annotated(cls) -> int:
        pass

    @deco
    def unannotated(cls):
        pass

    # Nothing is kept before the first read, so there is nothing to delete.
    rows = [kind(lambda: delattr(unannotated, '__annotations__'))]
    for method in (annotated, unannotated):
        original = dict(method.__wrapped__.__annotations__)
        row = ['__annotations__' in method.__dict__,
               method.__annotations__ == original,
               '__annotations__' in method.__dict__]
        method.__annotations__ = {'a': 'b'}
        row += [method.__annotations__, method.__wrapped__.__annotations__ == original]
        del method.__annotations__
        row.append(method.__annotations__ == original)
        original_annotate = method.__wrapped__.__annotate__
        row += ['__annotate__' in method.__dict__,
                method.__annotate__ is original_annotate,
                '__annotate__' in method.__dict__]
        replacement = lambda: {'annotations': 1}
        method.__annotate__ = replacement
        row += [method.__annotate__ is replacement,
                method.__wrapped__.__annotate__ is original_annotate]
        del method.__annotate__
        row.append(method.__annotate__ is original_annotate)
        rows.append(row)
    return rows


r['wrapper_annotations_are_kept'] = [
    wrapper_annotations(classmethod), wrapper_annotations(staticmethod)]


EXPECTED = {
    'number_parts_are_data_descriptors':
        [['member_descriptor',
          'the real part of a complex number',
          True,
          True,
          'real'],
         ['member_descriptor',
          'the imaginary part of a complex number',
          True,
          True,
          'imag'],
         ['getset_descriptor',
          'the real part of a complex number',
          True,
          True,
          'real'],
         ['getset_descriptor',
          'the imaginary part of a complex number',
          True,
          True,
          'imag'],
         ['getset_descriptor',
          'the real part of a complex number',
          True,
          True,
          'real'],
         ['getset_descriptor',
          'the imaginary part of a complex number',
          True,
          True,
          'imag'],
         ['getset_descriptor',
          'the numerator of a rational number in lowest terms',
          True,
          True,
          'numerator'],
         ['getset_descriptor',
          'the denominator of a rational number in lowest terms',
          True,
          True,
          'denominator']],
    'fileio_attributes_are_getsets':
        [['getset_descriptor',
          'True if the file is closed',
          True,
          True,
          'closed'],
         ['getset_descriptor',
          'True if the file descriptor will be closed by close().',
          True,
          True,
          'closefd'],
         ['getset_descriptor',
          'String giving the file mode',
          True,
          True,
          'mode'],
         ['getset_descriptor',
          'Stat st_blksize if available',
          True,
          True,
          '_blksize']],
    'instances_still_read_values':
        [1.5, 0.0, 7, 1, 1, 2.0, 3.0, 4, 2.0, True, True, 0.0, 2.5, 9],
    'builtin_data_descriptors_refuse_stores':
        ["AttributeError: attribute 'real' of 'float' objects is not "
         'writable',
         "AttributeError: attribute 'real' of 'float' objects is not "
         'writable',
         "TypeError: descriptor 'real' for 'float' objects doesn't apply to "
         "a 'str' object",
         "TypeError: descriptor 'real' for 'float' objects doesn't apply to "
         "a 'str' object",
         "AttributeError: attribute 'numerator' of 'int' objects is not "
         'writable',
         'AttributeError: readonly attribute',
         'AttributeError: readonly attribute',
         "TypeError: descriptor 'real' for 'complex' objects doesn't apply "
         "to a 'str' object"],
    'fileio_attributes_refuse_stores':
        ['AttributeError', 'AttributeError', 'AttributeError', False, 'rb'],
    'type_dict_holds_getsets':
        [['getset_descriptor', True, '__name__'],
         ['getset_descriptor', True, '__qualname__'],
         ['getset_descriptor', True, '__module__'],
         ['getset_descriptor', True, '__doc__']],
    'qualname_is_set_through_the_getset':
        ['Oink',
         'X',
         'Oink',
         "TypeError: cannot set '__qualname__' attribute of immutable type "
         "'str'",
         "TypeError: can only assign string to X.__qualname__, not 'int'",
         "TypeError: descriptor '__qualname__' for 'type' objects doesn't "
         "apply to a 'int' object",
         ['Renamed', 'Oink']],
    'special_names_refuse_deletion':
        ["TypeError: cannot delete '__qualname__' attribute of immutable "
         "type 'Y'",
         "TypeError: cannot delete '__name__' attribute of immutable type "
         "'Y'",
         "TypeError: cannot delete '__module__' attribute of immutable type "
         "'Y'",
         "TypeError: cannot delete '__doc__' attribute of immutable type 'Y'",
         "TypeError: cannot delete '__bases__' attribute of immutable type "
         "'Y'",
         "TypeError: cannot delete '__type_params__' attribute of immutable "
         "type 'Y'"],
    'builtin_type_names_refuse_stores':
        ["TypeError: cannot set '__name__' attribute of immutable type 'str'",
         "TypeError: cannot set '__qualname__' attribute of immutable type "
         "'str'",
         "TypeError: cannot set '__module__' attribute of immutable type "
         "'int'",
         "TypeError: cannot set '__qualname__' attribute of immutable type "
         "'str'",
         'str',
         'str'],
    'a_wrong_class_slot_wrapper_refuses':
        ['TypeError',
         'TypeError',
         'TypeError',
         'TypeError',
         'TypeError',
         'TypeError',
         'TypeError',
         "TypeError: descriptor '__eq__' requires a 'str' object but "
         "received a 'WrongEq'"],
    'ne_never_consults_a_replaced_eq':
        [False,
         True,
         True,
         False,
         False,
         False,
         True,
         False,
         'odd',
         True,
         True,
         False,
         False,
         True,
         False,
         True],
    'wrapper_annotations_are_kept':
        [['AttributeError',
          [False,
           True,
           True,
           {'a': 'b'},
           True,
           True,
           False,
           True,
           True,
           True,
           True,
           True],
          [False,
           True,
           True,
           {'a': 'b'},
           True,
           True,
           False,
           True,
           True,
           True,
           True,
           True]],
         ['AttributeError',
          [False,
           True,
           True,
           {'a': 'b'},
           True,
           True,
           False,
           True,
           True,
           True,
           True,
           True],
          [False,
           True,
           True,
           {'a': 'b'},
           True,
           True,
           False,
           True,
           True,
           True,
           True,
           True]]],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-52s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)

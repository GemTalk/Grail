"""__slots__ bound by something other than a plain assignment (#3717).

In an ``if``, a loop, a ``try`` or a ``with``, by ``+=``, by an unpack or a chained
assignment: CPython reads __slots__ out of the namespace once the body has run,
so how it got there makes no difference.  Grail looked only at plain assignments
at the top of the body, and any other class took every attribute.
"""

import contextlib

names = ('a', 'b')
RESULTS = []


def check(name, got, expected):
    RESULTS.append((name, got, expected))


def outcome(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def shape(cls, *slots):
    """What an instance keeps, what it refuses, and what the class shows."""
    return outcome(lambda: _shape(cls, *slots))


def _shape(cls, *slots):
    o = cls()
    for i, s in enumerate(slots):
        setattr(o, s, i)
    try:
        o.store_other()
        extra = 'took other'
    except AttributeError:
        extra = 'refused other'
    return (hasattr(o, '__dict__'), extra, [getattr(o, s) for s in slots],
            [type(cls.__dict__.get(s)).__name__ for s in slots])


STRICT = (False, 'refused other', [0, 1], ['member_descriptor'] * 2)
OPEN = (True, 'took other', [0, 1], ['member_descriptor'] * 2)
NONE = (True, 'took other', [0, 1], ['NoneType'] * 2)


class If:
    if names:
        __slots__ = names

    def store_other(self):
        self.other = 1


class IfLiteral:
    if names:
        __slots__ = ('a', 'b')

    def store_other(self):
        self.other = 1


class IfFalse:
    if not names:
        __slots__ = names

    def store_other(self):
        self.other = 1


class Else:
    if not names:
        __slots__ = ('c',)
    else:
        __slots__ = ('a', 'b')

    def store_other(self):
        self.other = 1


class Nested:
    if names:
        if names[0]:
            __slots__ = ['a', 'b']

    def store_other(self):
        self.other = 1


class For:
    for __slots__ in [('c',), ('a', 'b')]:
        pass

    def store_other(self):
        self.other = 1


class While:
    n = 0
    while n < 1:
        __slots__ = ('a', 'b')
        n += 1

    def store_other(self):
        self.other = 1


class Try:
    try:
        __slots__ = undefined_name
    except NameError:
        __slots__ = ('a', 'b')

    def store_other(self):
        self.other = 1


class With:
    with contextlib.nullcontext(('a', 'b')) as __slots__:
        pass

    def store_other(self):
        self.other = 1


class Added:
    __slots__ = ('a',)
    __slots__ += ('b',)

    def store_other(self):
        self.other = 1


class AddedInIf:
    __slots__ = ('a',)
    if names:
        __slots__ += ('b',)

    def store_other(self):
        self.other = 1


class NotAdded:
    __slots__ = ('a', 'b')
    if not names:
        __slots__ += ('c',)

    def store_other(self):
        self.other = 1


class Replaced:
    __slots__ = ('c',)
    if names:
        __slots__ = ('a', 'b')

    def store_other(self):
        self.other = 1


class Chained:
    other_name = __slots__ = ('a', 'b')

    def store_other(self):
        self.other = 1


class Unpacked:
    __slots__, k = ('a', 'b'), 1

    def store_other(self):
        self.other = 1


class Walrus:
    (__slots__ := ('a', 'b'))

    def store_other(self):
        self.other = 1


class Deleted:
    __slots__ = ('a', 'b')
    del __slots__

    def store_other(self):
        self.other = 1


class Dict:
    if names:
        __slots__ = ('a', 'b', '__dict__')

    def store_other(self):
        self.other = 1


for cls in (If, IfLiteral, Else, Nested, For, While, Try, With, Added, AddedInIf,
            NotAdded, Replaced, Chained, Unpacked, Walrus):
    check(cls.__name__, shape(cls, 'a', 'b'), STRICT)
for cls in (IfFalse, Deleted):
    check(cls.__name__, shape(cls, 'a', 'b'), NONE)
check('Dict', shape(Dict, 'a', 'b'), OPEN)
check('the value is kept', (If.__slots__, IfLiteral.__slots__, Added.__slots__,
                            AddedInIf.__slots__, Chained.other_name, Unpacked.k),
      (names, names, names, names, names, 1))
check('no value is kept', (hasattr(IfFalse, '__slots__'), hasattr(Deleted, '__slots__')),
      (False, False))
check('a name dropped on the way', hasattr(Replaced(), 'c'), False)


class Base:
    __slots__ = ('p',)


class OverSlots(Base):
    if names:
        __slots__ = ('a', 'b')

    def store_other(self):
        self.other = 1


class OverSlotsNot(Base):
    if not names:
        __slots__ = ('a', 'b')

    def store_other(self):
        self.other = 1


class Plain:
    pass


class OverPlain(Plain):
    if names:
        __slots__ = ('a', 'b')

    def store_other(self):
        self.other = 1


class Under(If):
    def store_other(self):
        self.other = 1


check('over a slotted base', shape(OverSlots, 'a', 'b'), STRICT)
check('over a slotted base, not run', shape(OverSlotsNot, 'a', 'b'), NONE)
check("the base's names are the base's", 'p' in OverSlotsNot.__dict__, False)
check('over a plain base', shape(OverPlain, 'a', 'b'), OPEN)
check('a subclass', (hasattr(Under(), '__dict__'), 'a' in Under.__dict__), (True, False))


class SetsInInit:
    if names:
        __slots__ = ('a', 'b')

    def __init__(self, a, b):
        self.a = a
        self.b = b

    def total(self):
        self.a += 1
        return self.a + self.b


class InitSetsOther:
    if names:
        __slots__ = ('a', 'b')

    def __init__(self):
        self.a = 1
        self.q = 2


check('methods use the slots', outcome(lambda: SetsInInit(1, 2).total()), 4)
check('__init__ is refused too', outcome(InitSetsOther),
      "AttributeError: 'InitSetsOther' object has no attribute 'q' and no __dict__ "
      "for setting new attributes")
# CPython names the class in full, except in __main__.
check('unset', outcome(lambda: If().a).replace(__name__ + '.', ''),
      "AttributeError: 'If' object has no attribute 'a'")


def made(flag):
    class Local:
        if flag:
            __slots__ = ('a', 'b')

        def store_other(self):
            self.other = 1
    return Local


check('in a function, taken', shape(made(True), 'a', 'b'), STRICT)
check('in a function, not taken', shape(made(False), 'a', 'b'), NONE)
check('in a function, taken again', shape(made(True), 'a', 'b'), STRICT)


def refuse(slots):
    class C:
        if True:
            __slots__ = slots
        a = 1
    return 'accepted'


check('not strings', outcome(lambda: refuse([1])),
      "TypeError: __slots__ items must be strings, not 'int'")
check('conflict', outcome(lambda: refuse(names)),
      "ValueError: 'a' in __slots__ conflicts with class variable")


def conflict_in_block():
    class C:
        __slots__ = ('a',)
        if True:
            a = 1
    return 'accepted'


check('conflict in a block', outcome(conflict_in_block),
      "ValueError: 'a' in __slots__ conflicts with class variable")


def deleted_before_the_end():
    class C:
        __slots__ = ('a',)
        a = 1
        del a
    return hasattr(C(), '__dict__'), hasattr(C(), 'a')


def deleted_and_bound_again():
    class C:
        __slots__ = ('a',)
        a = 1
        del a
        a = 2
    return 'accepted'


def taken_by_a_def():
    class C:
        __slots__ = ('a',)
        a = 1

        def a(self):
            pass
    return 'accepted'


def not_bound_in_block():
    class C:
        __slots__ = ('a',)
        if False:
            a = 1
    return [type(C.__dict__['a']).__name__]


def named(name):
    class C:
        __slots__ = (name,)
    return 'accepted'


check('a name the body deletes', outcome(deleted_before_the_end), (False, False))
check('deleted, then bound again', outcome(deleted_and_bound_again),
      "ValueError: 'a' in __slots__ conflicts with class variable")
check('a def takes the name', outcome(taken_by_a_def),
      "ValueError: 'a' in __slots__ conflicts with class variable")
check('a block that does not run', outcome(not_bound_in_block), ['member_descriptor'])
check('__module__', outcome(lambda: named('__module__')),
      "ValueError: '__module__' in __slots__ conflicts with class variable")
check('__qualname__', outcome(lambda: named('__qualname__')), 'accepted')


def mismatches():
    return [r for r in RESULTS if r[1] != r[2]]


if __name__ == '__main__':
    for name, got, expected in RESULTS:
        ok = got == expected
        print('OK  ' if ok else 'FAIL', name, '' if ok else (got, expected))
